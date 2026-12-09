//
//  ActivityRecorderTests.swift
//  ThawabForGodTests
//

import Foundation
import os
import Testing
@testable import ThawabForGod

/// Every activity ever written, in order.
///
/// Safety invariant for `@unchecked Sendable`: `writes` is only ever touched under `lock`. The
/// protocol it witnesses is `nonisolated`, so no actor could witness it instead.
nonisolated final class SpyRecentActivityRepository: RecentActivityRepositoring, @unchecked Sendable {
    private let lock = NSLock()
    private var log: [RecentActivity] = []

    var writes: [RecentActivity] { lock.withLock { log } }

    func recent() async throws -> [RecentActivity] {
        lock.withLock { log }
    }

    func record(_ activity: RecentActivity) async throws {
        lock.withLock { log.append(activity) }
    }
}

/// Windows a test opens and closes by hand, in place of `Task.sleep`.
///
/// Every `sleep` suspends until `closeAll()`, whatever duration it was asked for — which is what
/// lets a test say "the taps were seconds apart" without spending the seconds.
nonisolated final class ManualWindows: Sendable {
    private struct State {
        var opened = 0
        var waiting: [CheckedContinuation<Void, Never>] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    /// How many windows have been opened, closed or not.
    var opened: Int { state.withLock { $0.opened } }

    func sleep(_ duration: Duration) async throws {
        await withCheckedContinuation { continuation in
            state.withLock { state in
                state.opened += 1
                state.waiting.append(continuation)
            }
        }
    }

    func closeAll() {
        let waiting = state.withLock { state in
            defer { state.waiting = [] }
            return state.waiting
        }
        for continuation in waiting { continuation.resume() }
    }
}

/// The throttle, which is the only reason this type exists: a hundred-count dhikr must be a
/// handful of writes, not a hundred.
@MainActor
struct ActivityRecorderTests {

    private let when = Date(timeIntervalSince1970: 1_000_000)

    private func makeRecorder(
        interval: Duration = .milliseconds(10)
    ) -> (ActivityRecorder, SpyRecentActivityRepository) {
        let repository = SpyRecentActivityRepository()
        let recorder = ActivityRecorder(
            useCase: RecentActivityUseCase(repository: repository),
            interval: interval
        )
        return (recorder, repository)
    }

    private func makeRecorder(
        windows: ManualWindows
    ) -> (ActivityRecorder, SpyRecentActivityRepository) {
        let repository = SpyRecentActivityRepository()
        let recorder = ActivityRecorder(
            useCase: RecentActivityUseCase(repository: repository),
            sleep: { try await windows.sleep($0) }
        )
        return (recorder, repository)
    }

    private func tasbih(_ count: Int) -> RecentActivity {
        .tasbih(dhikrID: "subhanallah", count: count, of: 100, at: when)
    }

    @Test(.timeLimit(.minutes(1)))
    func aRecordedActivityLandsShortly() async {
        let (recorder, repository) = makeRecorder()

        recorder.record(.tasbih(dhikrID: "subhanallah", count: 1, of: 33, at: when))

        while repository.writes.isEmpty {
            await Task.yield()
        }

        #expect(repository.writes.count == 1)
    }

    /// A burst of taps is one write, of the last value — which is the only one that matters.
    @Test(.timeLimit(.minutes(1)))
    func aBurstCollapsesIntoTheLastValue() async {
        let (recorder, repository) = makeRecorder(interval: .milliseconds(60))

        for count in 1...20 {
            recorder.record(.tasbih(dhikrID: "subhanallah", count: count, of: 33, at: when))
        }

        await recorder.flush()

        #expect(repository.writes.count == 1)
        #expect(repository.writes.first?.progressValue == 20)
    }

    /// The case the debounce this replaced got wrong: taps spaced the way recitation spaces them,
    /// further apart than any debounce worth having, still share one write per window. Between the
    /// records below the window never closes, which is a session of taps inside one interval.
    @Test(.timeLimit(.minutes(1)))
    func spacedRecordsInsideOneWindowAreOneWrite() async {
        let windows = ManualWindows()
        let (recorder, repository) = makeRecorder(windows: windows)

        for count in 1...5 {
            recorder.record(tasbih(count))
            for _ in 0..<5 { await Task.yield() }
        }

        #expect(windows.opened == 1)
        #expect(repository.writes.isEmpty)

        windows.closeAll()
        while repository.writes.isEmpty {
            await Task.yield()
        }

        #expect(repository.writes.map(\.progressValue) == [5])
    }

    /// A record after a window has closed opens the next one, so a long session is a write per
    /// interval and the last value still lands.
    @Test(.timeLimit(.minutes(1)))
    func aRecordAfterAWindowClosesOpensTheNext() async {
        let windows = ManualWindows()
        let (recorder, repository) = makeRecorder(windows: windows)

        recorder.record(tasbih(1))
        recorder.record(tasbih(2))
        while windows.opened < 1 { await Task.yield() }
        windows.closeAll()
        while repository.writes.isEmpty { await Task.yield() }

        recorder.record(tasbih(3))
        recorder.record(tasbih(4))
        while windows.opened < 2 { await Task.yield() }
        #expect(repository.writes.map(\.progressValue) == [2])

        windows.closeAll()
        while repository.writes.count < 2 { await Task.yield() }

        #expect(repository.writes.map(\.progressValue) == [2, 4])
    }

    /// Leaving the screen mid-window writes the newest value at once, and the window that was
    /// open does not write it a second time when it closes.
    @Test(.timeLimit(.minutes(1)))
    func flushingMidWindowWritesOnceAndClosesTheWindow() async {
        let windows = ManualWindows()
        let (recorder, repository) = makeRecorder(windows: windows)

        recorder.record(tasbih(7))
        recorder.record(tasbih(8))
        while windows.opened < 1 { await Task.yield() }
        await recorder.flush()

        #expect(repository.writes.map(\.progressValue) == [8])

        windows.closeAll()
        for _ in 0..<20 { await Task.yield() }

        #expect(repository.writes.map(\.progressValue) == [8])
    }

    /// One pending write *per kind*: a tasbih tap must not cancel an adhkar count that was
    /// waiting to land.
    @Test(.timeLimit(.minutes(1)))
    func onePendingWritePerKind() async {
        let (recorder, repository) = makeRecorder(interval: .milliseconds(60))

        recorder.record(.adhkar(categoryID: "morning-evening", completed: 7, of: 28, at: when))
        recorder.record(.tasbih(dhikrID: "subhanallah", count: 33, of: 33, at: when))

        await recorder.flush()

        #expect(Set(repository.writes.map(\.kind)) == [.adhkar, .tasbih])
    }

    /// Leaving a screen straight after the last tap is exactly when the delay would lose it.
    @Test(.timeLimit(.minutes(1)))
    func flushingWritesWhatIsStillWaiting() async {
        let (recorder, repository) = makeRecorder(interval: .seconds(30))

        recorder.record(.adhkar(categoryID: "sleep", completed: 3, of: 28, at: when))
        #expect(repository.writes.isEmpty)

        await recorder.flush()

        #expect(repository.writes.map(\.progressValue) == [3])
    }

    @Test(.timeLimit(.minutes(1)))
    func flushingWithNothingWaitingWritesNothing() async {
        let (recorder, repository) = makeRecorder()

        await recorder.flush()

        #expect(repository.writes.isEmpty)
    }

    /// The write is a side effect of doing something else, so a store that cannot take it must
    /// not surface anywhere — see `RecentActivityUseCase`.
    @Test(.timeLimit(.minutes(1)))
    func aFailedWriteIsSwallowed() async {
        nonisolated final class FailingRepository: RecentActivityRepositoring, @unchecked Sendable {
            func recent() async throws -> [RecentActivity] { throw StubError() }
            func record(_ activity: RecentActivity) async throws { throw StubError() }
        }

        let recorder = ActivityRecorder(
            useCase: RecentActivityUseCase(repository: FailingRepository()),
            interval: .milliseconds(1)
        )

        recorder.record(.tasbih(dhikrID: "subhanallah", count: 1, of: 33, at: when))
        await recorder.flush()
    }
}
