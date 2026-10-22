//
//  OnboardingDevice.swift
//  ThawabForGod
//

import SwiftUI

/// The hardware a tour's screenshots were taken on, which is also the mockup they are drawn in.
///
/// **Content by device, layout by width (K5).** The kit chose both from the idiom, so an iPad in
/// Slide Over got the iPad layout squeezed into a phone's width. Here the idiom picks only *which
/// screenshots* — an iPad's screens look like an iPad's at any window size — and the layout is
/// chosen by `horizontalSizeClass`. An iPad in Slide Over therefore draws the phone layout with
/// an iPad in it, which is what it is.
nonisolated enum OnboardingDevice: Sendable {
    case phone
    case pad
    case mac

    /// The device this process runs on. `DeviceKind` holds the one idiom check, so the kit has
    /// no `#if` of its own.
    @MainActor static var current: OnboardingDevice {
        if DeviceKind.isMac { return .mac }
        return DeviceKind.isPhone ? .phone : .pad
    }

    /// The catalog's name for this device.
    var platform: OnboardingPlatform {
        switch self {
        case .phone: .phone
        case .pad: .pad
        case .mac: .mac
        }
    }

    /// The screen's corner radius, as a fraction of its width.
    var cornerRatio: CGFloat {
        switch self {
        case .phone: 0.14
        case .pad: 0.03
        case .mac: 0.006
        }
    }

    /// The bezel's thickness, as a fraction of the screen's width.
    var bezelRatio: CGFloat {
        switch self {
        case .phone: 0.03
        case .pad: 0.025
        case .mac: 0.002
        }
    }
}

extension OnboardingConfiguration {
    func screenAspectRatio(for device: OnboardingDevice) -> CGFloat {
        switch device {
        case .phone: phoneScreenAspectRatio
        case .pad: padScreenAspectRatio
        case .mac: macScreenAspectRatio
        }
    }
}

/// The tour's pages for each device. Screenshots differ per device, so each gets its own list.
struct OnboardingContent<Page: OnboardingFlowPage> {
    var phone: [Page]
    var pad: [Page]
    var mac: [Page]

    func pages(for device: OnboardingDevice) -> [Page] {
        switch device {
        case .phone: phone
        case .pad: pad
        case .mac: mac
        }
    }
}
