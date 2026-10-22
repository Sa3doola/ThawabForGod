//
//  OnboardingFlow+Platform.swift
//  ThawabForGod
//

import SwiftUI

extension View {
    /// Pages the flow with a horizontal swipe on iOS. The Mac has no swipe here — a trackpad
    /// drag on a window background moves the window — so it pages with the arrow keys instead,
    /// and this is a pass-through.
    ///
    /// `forward` and `backward` are in reading order: in Arabic a leftward swipe goes back.
    func onboardingSwipe(
        isEnabled: Bool,
        layoutDirection: LayoutDirection,
        forward: @escaping () -> Void,
        backward: @escaping () -> Void
    ) -> some View {
        #if os(iOS)
        simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    let dx = value.translation.width * (layoutDirection == .rightToLeft ? -1 : 1)
                    // Ignore drags that are mostly vertical.
                    guard abs(dx) > 60, abs(dx) > abs(value.translation.height) else { return }
                    if dx < 0 { forward() } else { backward() }
                },
            isEnabled: isEnabled
        )
        #else
        self
        #endif
    }
}
