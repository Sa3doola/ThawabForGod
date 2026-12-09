//
//  ActivityRecorder.swift
//  ThawabForGod
//

import Foundation

/// Records where the user got to, without writing on every tap.
///
/// The three features that report activity report it at very different rates: the Quran once per
/// verse the reader stops on, the adhkar once per recitation counted, the tasbih once per tap.
/// Left alone, a hundred-count dhikr would be a hundred SwiftData saves for one number that only
/// the last value of ever matters.
///
/// So each kind gets one pending value, replaced whenever a newer one arrives, and **at most one
/// write per `interval`**: the first record opens a window, every record inside it only replaces
/// the value, and the window's end writes whatever is newest. `flush()` writes anything still
/// waiting — a screen being left is exactly when the last value matters and exactly when the
/// window would lose it.
///
/// **A window rather than a debounce, because of how a dhikr is said.** A debounce writes once the
/// records *stop* for its delay, and recitation never stops for long enough to matter and never
/// runs fast enough to be merged: at a phrase every second or so, a 400 ms debounce fired between
/// every pair of taps and a hundred-count session was still a hundred fetch-and-save transactions.
/// A window caps the rate whatever the rhythm.
///
/// One recorder shared by the three view models, with a pending write *per kind*, so a tasbih tap
/// cannot cancel an adhkar count that was waiting to land.
@MainActor
final class ActivityRecorder {
    private let useCase: RecentActivityUseCase
    private let interval: Duration
    private let sleep: @Sendable (Duration) async throws -> Void

    private var pending: [ActivityKind: RecentActivity] = [:]
    private var tasks: [ActivityKind: Task<Void, Never>] = [:]

    /// The store write for each kind that has left `pending` but not yet finished. `write(_:)`
    /// takes the entry out of `pending` before it awaits the save, so without this a `flush()`
    /// arriving mid-save would find nothing waiting and return while the write was still going.
    private var saving: [ActivityKind: Task<Void, Never>] = [:]

    /// - Parameters:
    ///   - interval: the longest a recorded value waits before it is written, and so the shortest
    ///     gap between two writes of one kind. Five seconds because the timed write is only the
    ///     backstop: every screen that records also flushes on the way out, and Home — the one
    ///     reader — is not on screen while a dhikr is being counted. What the interval bounds is
    ///     what a process killed mid-session loses from the chip, and five seconds of progress is
    ///     a number nobody would notice, against a fifth of the writes a hundred-count dhikr made.
    ///   - sleep: how a window waits. Injected so a test can hold a window open and close it on
    ///     demand instead of racing the real clock.
    init(
        useCase: RecentActivityUseCase,
        interval: Duration = .seconds(5),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.useCase = useCase
        self.interval = interval
        self.sleep = sleep
    }

    func record(_ activity: RecentActivity) {
        pending[activity.kind] = activity

        // A window already open will write this value when it closes.
        guard tasks[activity.kind] == nil else { return }

        tasks[activity.kind] = Task { [weak self, sleep, interval] in
            guard (try? await sleep(interval)) != nil, !Task.isCancelled, let self else { return }
            await write(activity.kind)
        }
    }

    /// Writes everything still waiting. Driven from a screen's `onDisappear`.
    func flush() async {
        for kind in Array(pending.keys) {
            tasks[kind]?.cancel()
            tasks[kind] = nil
            await write(kind)
        }

        // Writes the timer had already started: not in `pending` any more, but not on disk yet.
        for save in Array(saving.values) {
            await save.value
        }
    }

    private func write(_ kind: ActivityKind) async {
        guard let activity = pending.removeValue(forKey: kind) else { return }

        tasks[kind] = nil

        // Behind any earlier save of the same kind, so two writes cannot land out of order.
        let earlier = saving[kind]
        let save = Task { [useCase] in
            await earlier?.value
            await useCase.record(activity)
        }
        saving[kind] = save

        await save.value

        if saving[kind] == save { saving[kind] = nil }
    }
}
