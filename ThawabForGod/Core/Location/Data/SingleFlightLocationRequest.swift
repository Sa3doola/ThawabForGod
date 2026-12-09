//
//  SingleFlightLocationRequest.swift
//  ThawabForGod
//

import Foundation

/// The bookkeeping behind `CoreLocationService.currentCoordinates()`: one reading in flight at a
/// time, shared by everybody who asks while it is out, and a recent answer reused outright.
///
/// **Why single-flight.** At launch Home's `.task` and the `PrayerTimesRefresher` both ask for a
/// fix within milliseconds of each other. With one continuation slot, the second ask failed the
/// first as "superseded" and started a reading of its own, so one of the two silently fell back
/// to a stored position while a perfectly good fix was on its way. Now every caller waits on the
/// same reading and every caller gets its answer.
///
/// **Why a freshness window.** Home asks on every reappearance — a pop back from Today, a tab
/// switch, every sidebar switch on the Mac — and a position read a minute ago is still the answer.
/// Five minutes because nothing that reads this can see the difference inside it: the app asks
/// CoreLocation for a kilometre, prayer times move a few seconds per kilometre and are shown to
/// the minute, and even at motorway speed five minutes is under ten kilometres. The Qibla shares
/// the window on the same argument — its needle follows the live heading, and the position only
/// sets the bearing, which ten kilometres moves by a fraction of a degree anywhere more than a
/// few hundred kilometres from Makkah. A failure is never reused; the next caller asks again.
///
/// Free of CoreLocation, which is what lets it be tested on its own: the reading is started by a
/// closure the caller passes, and finished by `finish(with:)` from the delegate.
@MainActor
final class SingleFlightLocationRequest {
    /// How long a fix is reused without asking again. See the type's documentation.
    nonisolated static let freshness: TimeInterval = 5 * 60

    private let clock: any ClockService
    private let freshness: TimeInterval

    /// Everybody waiting on the reading in flight, keyed so one of them can leave — its task was
    /// cancelled — without disturbing the rest.
    private var waiters: [UUID: CheckedContinuation<Coordinates, Error>] = [:]

    /// Whether a reading has been started and not yet finished. Kept apart from `waiters`
    /// because the reading outlives a waiter that cancels: a new caller joins it rather than
    /// starting a second one.
    private(set) var isInFlight = false

    /// How many callers are waiting on the reading in flight. Read by tests, which cannot
    /// otherwise tell a caller that has joined from one that has not been scheduled yet.
    var waitingCount: Int { waiters.count }

    private var lastFix: (coordinates: Coordinates, receivedAt: Date)?

    init(clock: any ClockService = SystemClockService(), freshness: TimeInterval = SingleFlightLocationRequest.freshness) {
        self.clock = clock
        self.freshness = freshness
    }

    /// The last fix if it is fresh; otherwise the answer to the reading in flight, starting one
    /// with `start` only if none is.
    ///
    /// Cancelling the calling task resumes that caller alone, with `CancellationError`. The
    /// reading carries on for everybody else, and its answer is still delivered to
    /// `finish(with:)` — which is where the caller records it.
    func coordinates(start: () -> Void) async throws -> Coordinates {
        if let lastFix, clock.now.timeIntervalSince(lastFix.receivedAt) < freshness {
            return lastFix.coordinates
        }

        let id = UUID()

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                // Cancelled before getting here: the handler below has already run and found
                // nothing to resume, so this is the only place the continuation can be answered.
                guard !Task.isCancelled else {
                    continuation.resume(throwing: CancellationError())
                    return
                }

                waiters[id] = continuation

                if !isInFlight {
                    isInFlight = true
                    start()
                }
            }
        } onCancel: {
            // The handler runs on whatever thread cancelled the task, so it hops onto the main
            // actor to touch `waiters`. If the reading has already answered this waiter by then,
            // there is nothing left under `id` and this does nothing — never a second resume.
            Task { @MainActor in
                self.cancelWaiter(id)
            }
        }
    }

    /// Answers everybody waiting on the reading in flight, and remembers a success for the
    /// freshness window.
    func finish(with result: Result<Coordinates, Error>) {
        isInFlight = false

        if case .success(let coordinates) = result {
            lastFix = (coordinates, clock.now)
        }

        let answered = waiters.values
        waiters.removeAll()

        for waiter in answered {
            waiter.resume(with: result)
        }
    }

    private func cancelWaiter(_ id: UUID) {
        waiters.removeValue(forKey: id)?.resume(throwing: CancellationError())
    }
}
