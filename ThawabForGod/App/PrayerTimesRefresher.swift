//
//  PrayerTimesRefresher.swift
//  ThawabForGod
//

import Foundation

/// The one place the things computed from the prayer settings are rebuilt, in order: the pending
/// reminders, **then** the widgets, then the next background top-up (PLAN §3.3, steps 4–6).
///
/// Five triggers reach it: an apply from the Prayer Settings sheet, launch, a return to the
/// foreground, a language change (notification text is resolved when a reminder is scheduled),
/// and the background task. It replaces `RootView.refillReminders()`, which each trigger used to
/// call on its own.
///
/// **One run at a time, and at most one waiting.** A request made while a run is in flight does
/// not start a second one beside it; it is folded into a single run that starts when the current
/// one ends and reads the inputs fresh. However many requests arrive during a run (an apply, a
/// foreground and a background wake at once), that is at most two runs, and the second one sees
/// the final values. This is the counter pair below: `requested` counts requests, and a run
/// covers every request made before it started.
///
/// The widgets reload **after** the reminders because both are drawn from the same inputs, and a
/// widget redrawn ahead of the refill could show a reminder state the refill then changes. The
/// refill's outcome also says *whether* they need to: a refresh that found nothing changed reloads
/// none of them (`ReminderRefreshOutcome`).
@MainActor
final class PrayerTimesRefresher: PrayerTimesRefreshing {

    private let notifications: any NotificationService
    private let widgets: any WidgetRefreshing
    private let scheduleNextRefresh: () -> Void

    private var requested = 0
    private var completed = 0
    private var loop: Task<Void, Never>?

    /// - Parameter scheduleNextRefresh: books the next background top-up. iOS's
    ///   `BackgroundRefreshScheduler.scheduleNextRefresh`; a no-op on the Mac.
    init(
        notifications: any NotificationService,
        widgets: any WidgetRefreshing,
        scheduleNextRefresh: @escaping () -> Void
    ) {
        self.notifications = notifications
        self.widgets = widgets
        self.scheduleNextRefresh = scheduleNextRefresh
    }

    func refresh() async {
        requested += 1

        let loop = self.loop ?? startLoop()
        // The loop does not end until every request made before it checks is covered, this one
        // included, so one wait is enough.
        await loop.value
    }

    /// Stops the run in flight and drops any waiting one. For the background task's expiration
    /// handler: the system is about to suspend the app, and work past that point is lost anyway.
    func cancel() {
        loop?.cancel()
    }

    private func startLoop() -> Task<Void, Never> {
        let loop = Task { await drain() }
        self.loop = loop
        return loop
    }

    private func drain() async {
        while completed < requested {
            guard !Task.isCancelled else {
                completed = requested
                break
            }

            // Everything asked for up to now is answered by this run, because it reads its inputs
            // after this line.
            let covered = requested
            await run()
            completed = covered
        }
        loop = nil
    }

    private func run() async {
        let outcome = await notifications.refreshSchedule()
        guard !Task.isCancelled else { return }

        reloadWidgets(after: outcome)
        scheduleNextRefresh()
    }

    /// Only what the refill says changed. A reload is not free even though WidgetKit coalesces
    /// it — each one re-runs a provider in the extension and spends from its daily budget — and
    /// a refresh runs on every return to the foreground, most of which change nothing.
    ///
    /// The Quran kinds are left out of a schedule change because they read none of it, and
    /// `QuranWidgetPublisher` reloads them by kind when what they do read changes. They are
    /// reloaded on `.rebuilt`, which is where the language, the digits and the accent they are
    /// drawn in can have moved.
    private func reloadWidgets(after outcome: ReminderRefreshOutcome) {
        switch outcome {
        case .unchanged:
            break
        case .rescheduled:
            for kind in PrayerWidgetKind.all {
                widgets.reload(kind: kind)
            }
        case .rebuilt:
            widgets.reloadAll()
        }
    }
}
