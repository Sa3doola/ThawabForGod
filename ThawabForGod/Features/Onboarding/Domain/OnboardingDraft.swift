//
//  OnboardingDraft.swift
//  ThawabForGod
//

import Foundation

/// Every choice the first run can make, and which of them the reader actually made (plan D5).
///
/// Each field is optional and `nil` until set, and every setter records its field in `touched`.
/// That set is the whole point: `CompleteOnboardingUseCase` writes a touched field and nothing
/// else, because a stored preference outranks the device forever, and a reader who never touched
/// the digits must go on following the device's.
///
/// A plain value, like `OnboardingState` around it, so a test can assert exactly what was chosen.
nonisolated struct OnboardingDraft: Equatable, Sendable {
    enum Field: Hashable, Sendable, CaseIterable {
        case numberSystem
        case clockFormat
        case appearance
        case accent
        case appIcon
        /// Coordinates, from the device, a city or typed by hand.
        case location
        case method
        case madhab
        case reminders
        case launchAtLogin
    }

    private(set) var numberSystem: NumberSystem?
    private(set) var clockFormat: ClockFormat?
    private(set) var appearance: AppearanceOverride?
    private(set) var accent: AccentPalette?
    private(set) var appIcon: AppIconChoice?
    private(set) var coordinates: Coordinates?
    /// The city the coordinates came from, when they came from the offline list — so the picker
    /// can show its choice again, and the summary can name it.
    private(set) var city: OfflineCity?
    private(set) var method: PrayerCalculationMethod?
    private(set) var madhab: AsrMadhab?
    /// Only the prayers whose switch was moved: a reader who turned Fajr off has said nothing
    /// about Isha, and Isha's key must stay unset.
    private(set) var reminders: [Prayer: Bool] = [:]
    private(set) var launchAtLogin: Bool?

    private(set) var touched: Set<Field> = []

    init() {}

    mutating func set(numberSystem: NumberSystem) {
        self.numberSystem = numberSystem
        touched.insert(.numberSystem)
    }

    mutating func set(clockFormat: ClockFormat) {
        self.clockFormat = clockFormat
        touched.insert(.clockFormat)
    }

    mutating func set(appearance: AppearanceOverride) {
        self.appearance = appearance
        touched.insert(.appearance)
    }

    mutating func set(accent: AccentPalette) {
        self.accent = accent
        touched.insert(.accent)
    }

    mutating func set(appIcon: AppIconChoice) {
        self.appIcon = appIcon
        touched.insert(.appIcon)
    }

    /// Coordinates from the device or typed by hand. Forgets any city, which they replace.
    mutating func set(coordinates: Coordinates) {
        self.coordinates = coordinates
        self.city = nil
        touched.insert(.location)
    }

    mutating func set(city: OfflineCity) {
        self.coordinates = city.coordinates
        self.city = city
        touched.insert(.location)
    }

    mutating func set(method: PrayerCalculationMethod) {
        self.method = method
        touched.insert(.method)
    }

    mutating func set(madhab: AsrMadhab) {
        self.madhab = madhab
        touched.insert(.madhab)
    }

    mutating func set(reminder isEnabled: Bool, for prayer: Prayer) {
        reminders[prayer] = isEnabled
        touched.insert(.reminders)
    }

    mutating func set(launchAtLogin: Bool) {
        self.launchAtLogin = launchAtLogin
        touched.insert(.launchAtLogin)
    }
}
