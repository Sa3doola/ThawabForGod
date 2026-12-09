//
//  SingleFlightLocationRequestTests.swift
//  ThawabForGodTests
//

import Foundation
import Testing
@testable import ThawabForGod

/// The bookkeeping behind `CoreLocationService.currentCoordinates()`, tested on its own because
/// `CLLocationManager` cannot be injected: the "reading" here is a counter the test increments,
/// and the delegate's answer is a `finish(with:)` the test calls.
@MainActor
struct SingleFlightLocationRequestTests {

    private let london = Coordinates(latitude: 51.5074, longitude: -0.1278)

    /// The launch race: Home and the reminder refresh ask within milliseconds of each other.
    /// Both get the one reading, and CoreLocation is asked once.
    @Test(.timeLimit(.minutes(1)))
    func callersWhoAskAtOnceShareOneReading() async throws {
        let request = SingleFlightLocationRequest(clock: TestClock(.now))
        let starts = StartCounter()

        let first = Task { try await request.coordinates { starts.count += 1 } }
        let second = Task { try await request.coordinates { starts.count += 1 } }
        while request.waitingCount < 2 {
            await Task.yield()
        }

        request.finish(with: .success(london))

        #expect(try await first.value == london)
        #expect(try await second.value == london)
        #expect(starts.count == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func aFailureReachesEveryCallerAndIsNotReused() async throws {
        let request = SingleFlightLocationRequest(clock: TestClock(.now))
        let starts = StartCounter()

        let first = Task { try await request.coordinates { starts.count += 1 } }
        let second = Task { try await request.coordinates { starts.count += 1 } }
        while request.waitingCount < 2 {
            await Task.yield()
        }

        request.finish(with: .failure(LocationError.unavailable("denied by the test")))

        await #expect(throws: LocationError.self) { try await first.value }
        await #expect(throws: LocationError.self) { try await second.value }

        // The next caller asks again rather than being handed the failure.
        let third = Task { try await request.coordinates { starts.count += 1 } }
        while request.waitingCount < 1 {
            await Task.yield()
        }
        #expect(starts.count == 2)

        request.finish(with: .success(london))
        #expect(try await third.value == london)
    }

    /// Inside the window a recent fix is the answer and nothing is started; past it, a new
    /// reading is.
    @Test(.timeLimit(.minutes(1)))
    func aRecentFixIsReusedUntilItGoesStale() async throws {
        let clock = TestClock(.now)
        let request = SingleFlightLocationRequest(clock: clock)
        let starts = StartCounter()

        let first = Task { try await request.coordinates { starts.count += 1 } }
        while request.waitingCount < 1 {
            await Task.yield()
        }
        request.finish(with: .success(london))
        #expect(try await first.value == london)

        clock.advance(by: SingleFlightLocationRequest.freshness - 1)
        let reused = try await request.coordinates { starts.count += 1 }
        #expect(reused == london)
        #expect(starts.count == 1)
        #expect(request.isInFlight == false)

        clock.advance(by: 2)
        let stale = Task { try await request.coordinates { starts.count += 1 } }
        while request.waitingCount < 1 {
            await Task.yield()
        }
        #expect(starts.count == 2)

        request.finish(with: .success(.makkah))
        #expect(try await stale.value == .makkah)
    }

    /// A screen that goes away mid-reading leaves on its own: its caller is answered with
    /// `CancellationError` at once, and everybody else still gets the reading.
    @Test(.timeLimit(.minutes(1)))
    func cancellingOneCallerLeavesTheOthersWaiting() async throws {
        let request = SingleFlightLocationRequest(clock: TestClock(.now))
        let starts = StartCounter()

        let leaving = Task { try await request.coordinates { starts.count += 1 } }
        let staying = Task { try await request.coordinates { starts.count += 1 } }
        while request.waitingCount < 2 {
            await Task.yield()
        }

        leaving.cancel()
        await #expect(throws: CancellationError.self) { try await leaving.value }
        #expect(request.waitingCount == 1)
        #expect(request.isInFlight)

        // A caller arriving now joins the reading still out rather than starting another.
        let joining = Task { try await request.coordinates { starts.count += 1 } }
        while request.waitingCount < 2 {
            await Task.yield()
        }
        #expect(starts.count == 1)

        request.finish(with: .success(london))
        #expect(try await staying.value == london)
        #expect(try await joining.value == london)
    }

    /// Already cancelled before asking: answered at once, with nothing left behind to resume.
    @Test(.timeLimit(.minutes(1)))
    func aCallerCancelledBeforeAskingIsAnsweredAtOnce() async {
        let request = SingleFlightLocationRequest(clock: TestClock(.now))

        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await request.coordinates {}
        }

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(request.waitingCount == 0)
    }
}

/// How many readings were started. A class rather than a captured `var`, which a `Task` may not
/// mutate; main-actor, like the request whose closure increments it.
@MainActor
private final class StartCounter {
    var count = 0
}
