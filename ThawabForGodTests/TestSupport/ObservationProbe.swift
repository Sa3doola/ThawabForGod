//
//  ObservationProbe.swift
//  ThawabForGodTests
//

import Foundation
import Observation
import os

/// Whether anything an `@Observable` object's reader depends on has been written since the probe
/// was set up — the question "would this redraw?" asked without a screen.
///
/// `withObservationTracking` reports a *write*, not a change of value: an `@Observable` setter
/// notifies whether or not the new value equals the old one. That is exactly what these tests
/// need to catch, because a reload that reassigns equal values still redraws everything that
/// read them.
///
/// One-shot, as `withObservationTracking` is: the first write sets `fired` and nothing after it
/// is seen.
///
/// Safety: the only mutable state is the lock's own, so the type is `Sendable` without
/// `@unchecked`.
nonisolated final class ObservationProbe: Sendable {
    private let state = OSAllocatedUnfairLock(initialState: false)

    var fired: Bool { state.withLock { $0 } }

    /// - Parameter read: touches the properties the probe should watch, as a view's body would.
    @MainActor
    init<Subject: AnyObject>(_ subject: Subject, reading read: (Subject) -> Void) {
        withObservationTracking {
            read(subject)
        } onChange: { [state] in
            state.withLock { $0 = true }
        }
    }
}
