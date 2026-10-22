//
//  OnboardingSystemSettings+Platform.swift
//  ThawabForGod
//

import SwiftUI
#if os(iOS)
import UIKit // `openSettingsURLString`; MEMBER_IMPORT_VISIBILITY means SwiftUI does not re-export it
#endif

/// Where the language lives on each platform — the same two places Settings → Language sends the
/// reader (`LanguageFormatSettingsView`).
enum OnboardingSystemSettings {
    /// iOS: this app's own page in Settings, Language included. macOS: Language & Region, where
    /// applications are listed together.
    static var languageURL: URL? {
        #if os(iOS)
        URL(string: UIApplication.openSettingsURLString)
        #else
        URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension")
        #endif
    }

    /// Whether the sheet spells out the path. The Mac has no per-app page, so the reader still has
    /// to find Noor in the Applications list once there.
    static var explainsPath: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }
}
