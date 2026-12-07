//
//  BackgroundRefreshScheduler.swift
//  ThawabForGod
//

#if os(iOS)
import BackgroundTasks
import Foundation

/// Registers and submits the background task that refills the reminder window while the app
/// is not open.
///
/// The foreground triggers only run while the app is open. A week of reminders absorbs an
/// ordinary gap between launches, but a phone left untouched for longer runs the window dry; so
/// every refresh also books a `BGAppRefreshTaskRequest`, and the system wakes the app to refill
/// again even if it is never opened. **The system may never do so** (Background App Refresh off,
/// Low Power Mode, a force-quit app), which is why every plan ends in the window-ending notice:
/// see `PrayerReminderPlanner.windowEnd(after:)`.
///
/// iOS only. Background App Refresh is not a concept `macOS` shares this way, and there is
/// nothing for a Mac build to register.
///
/// **Two keys in `ThawabForGod/Info.plist` make it run, and both are required.** The project
/// generates its Info.plist (`GENERATE_INFOPLIST_FILE = YES`) and merges that source file into it.
/// `BGTaskSchedulerPermittedIdentifiers` must list `Self.taskIdentifier`, or `register` returns
/// `false` (asserted in DEBUG). `UIBackgroundModes` must contain `fetch`, or the request is
/// accepted and the task simply never runs, which is how this scheduler went unexercised before
/// PLAN T5. `BackgroundModesTests` reads the *built* plist for both.
///
/// To exercise it on a device: run from Xcode, background the app, pause in the debugger and run
/// `e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.Sa3dola.ThawabForGod.refreshReminders"]`,
/// then resume. The simulator does not run background tasks.
@MainActor
final class BackgroundRefreshScheduler {
    /// Namespaced under the bundle identifier, the way `PrayerReminder`'s own stable
    /// identifiers are — this is the string that must match Xcode's permitted-identifiers list.
    static let taskIdentifier = "com.Sa3dola.ThawabForGod.refreshReminders"

    private let refresh: () async -> Void
    private let cancelRefresh: () -> Void

    /// - Parameters:
    ///   - refresh: the composition root's `PrayerTimesRefresher.refresh()`, so a background
    ///     wake joins the same serialized chain as an apply and a foreground (PLAN §3.3) rather
    ///     than refilling beside them.
    ///   - cancelRefresh: stops that chain when the system expires the task.
    init(refresh: @escaping () async -> Void, cancelRefresh: @escaping () -> Void) {
        self.refresh = refresh
        self.cancelRefresh = cancelRefresh
    }

    /// The scheduler the launch handler runs. Published by `AppContainer`, read when a task fires.
    ///
    /// Registration and the instance are separate on purpose. The system wants the handler
    /// registered before launch finishes, and the container that owns this scheduler may not be
    /// built by then, so the handler looks the scheduler up when a task arrives instead of
    /// capturing one.
    private(set) static var current: BackgroundRefreshScheduler?

    /// Publishes `scheduler` as the one the launch handler runs. Only the composition root calls
    /// this, and it skips the call in tests so a test's container is never the target of the
    /// host app's handler.
    static func makeCurrent(_ scheduler: BackgroundRefreshScheduler) {
        current = scheduler
    }

    /// Registers the launch handler. Called once, from
    /// `AppDelegate.application(_:didFinishLaunchingWithOptions:)`, which is the window the
    /// system documents: `BGTaskScheduler` requires every launch handler to be registered before
    /// the end of `applicationDidFinishLaunching`, and fatals on any later one.
    ///
    /// It must not depend on when `AppContainer` is built. With the current toolchain the
    /// container can be built as late as the first scene's connection, which was observed to fall
    /// after launch had finished, and registering from there was an intermittent launch crash.
    ///
    /// The block captures nothing. It runs on a queue of the system's choosing, so it hops to the
    /// main actor and reads `current` there. It is `@Sendable` because the SDK does not say so
    /// for it: written inside a main-actor function, an unannotated closure is taken to be
    /// main-actor code as well, which is untrue of a block the system calls on its own queue.
    static func registerLaunchHandler() {
        // `false` means the identifier is missing from `BGTaskSchedulerPermittedIdentifiers`.
        let registered = BGTaskScheduler.shared.register(
            forTaskWithIdentifier: taskIdentifier,
            using: nil
        ) { @Sendable task in
            guard let appRefreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            Task { @MainActor in
                // No container has published a scheduler, for instance a background launch that
                // connected no scene. The work did not happen, so say so rather than leave the
                // task open, but book the next attempt first so the chain does not end here.
                guard let scheduler = BackgroundRefreshScheduler.current else {
                    BackgroundRefreshScheduler.scheduleNextRefresh()
                    appRefreshTask.setTaskCompleted(success: false)
                    return
                }
                await scheduler.run(appRefreshTask)
            }
        }
        assert(
            registered,
            "Could not register \(taskIdentifier): add it to BGTaskSchedulerPermittedIdentifiers."
        )
    }

    /// The instance form, kept because `run(_:)` calls it on a scheduler. It
    /// delegates because the launch handler needs to book a refresh when no instance exists.
    func scheduleNextRefresh() {
        Self.scheduleNextRefresh()
    }

    /// Submits the next request. Idempotent — the system replaces any pending request under the
    /// same identifier — so it can be called after every refill, as `PrayerTimesRefresher` does,
    /// without worrying about doubling up.
    static func scheduleNextRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: Self.taskIdentifier)
        // A day out. The rolling window has a week of headroom, so nothing is gained by asking
        // more often — and the system only ever honours this as a lower bound anyway, waking the
        // app when it judges the moment worth the battery.
        request.earliestBeginDate = Date(timeIntervalSinceNow: 24 * 60 * 60)

        // Can fail — too many pending requests, or the system declining for its own reasons —
        // and there is nothing more useful to do about it than let the existing pending
        // request, if any, stand.
        try? BGTaskScheduler.shared.submit(request)
    }

    private func run(_ task: BGAppRefreshTask) async {
        // Requested again immediately, before the work starts: if the system terminates the
        // app mid-refresh, the next window is still on the books rather than lost with it.
        scheduleNextRefresh()

        let workTask = Task { await refresh() }
        // `@Sendable` for the reason the launch block is: the system may call this on a thread
        // of its own, and an unannotated closure here would be inferred main-actor code. The
        // chain itself is the refresher's, so it is cancelled there, on the main actor.
        // A strong capture: the scheduler lives as long as the container, and a main-actor class
        // is `Sendable`, where a weak `var` capture is not.
        task.expirationHandler = { @Sendable [self] in
            workTask.cancel()
            Task { @MainActor in self.cancelRefresh() }
        }

        await workTask.value
        task.setTaskCompleted(success: !workTask.isCancelled)
    }
}
#endif
