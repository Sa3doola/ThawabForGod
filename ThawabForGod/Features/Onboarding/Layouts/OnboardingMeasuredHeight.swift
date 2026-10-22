//
//  OnboardingMeasuredHeight.swift
//  ThawabForGod
//

import SwiftUI

extension View {
    /// Writes this view's height into `height` whenever it changes.
    ///
    /// The kit used `onGeometryChange`, which is iOS 18; this is the iOS 17 form of the same
    /// thing — a clear background that reads its own size.
    func onboardingMeasuredHeight(_ height: Binding<CGFloat>) -> some View {
        background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { height.wrappedValue = proxy.size.height }
                    .onChange(of: proxy.size.height) { _, newHeight in
                        height.wrappedValue = newHeight
                    }
            }
        }
    }
}
