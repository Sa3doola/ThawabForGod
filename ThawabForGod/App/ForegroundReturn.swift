//
//  ForegroundReturn.swift
//  ThawabForGod
//

import SwiftUI

/// Decides which arrivals at `.active` are a *return* to the app — the ones worth refilling the
/// reminders and republishing the widgets for.
///
/// **Not every arrival is one.** On iOS a scene passes through `.inactive` and back for a pull of
/// Notification Center or Control Center, a peek at the app switcher, a system alert, a Face ID
/// prompt — and each of those used to run the whole refresh: a location fix, thirty-six
/// notification requests and a reload of every widget, to arrive back at the window that was
/// already there. The app has been away only if it reached `.background`, so that is the phase
/// that arms the next arrival.
///
/// **The Mac is the exception.** A Mac window stays `.active` even when it is not frontmost, so
/// its phase changes are rarer and coarser — a minimised or hidden window — and it has no
/// background task to top the window up either. There, any phase that is not `.active` counts as
/// having left, which is what the trigger did on both platforms before.
///
/// The first arrival is not a return: the launch's own refresh is `RootView`'s `.task`, and
/// running a second one beside it was a second full pass on every cold launch.
struct ForegroundReturn {
    private let awayPhases: Set<ScenePhase>
    private var hasBeenAway = false

    init(awayPhases: Set<ScenePhase>) {
        self.awayPhases = awayPhases
    }

    /// The rule for the platform this is running on.
    static var current: ForegroundReturn {
        #if os(macOS)
        ForegroundReturn(awayPhases: [.inactive, .background])
        #else
        ForegroundReturn(awayPhases: [.background])
        #endif
    }

    /// Records `phase`, and answers whether it completes a return.
    mutating func observe(_ phase: ScenePhase) -> Bool {
        if phase == .active {
            defer { hasBeenAway = false }
            return hasBeenAway
        }

        if awayPhases.contains(phase) {
            hasBeenAway = true
        }
        return false
    }
}
