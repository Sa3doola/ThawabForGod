//
//  LocaleTimeFormattingService.swift
//  ThawabForGod
//

import Foundation

/// `DateFormatter`-backed clock times, one formatter per language/digit pairing.
///
/// Safety invariant for `@unchecked Sendable`: every formatter is fully configured before anyone
/// can reach it and never mutated afterwards. Foundation documents `DateFormatter` and
/// `NumberFormatter` as safe for concurrent *formatting* under exactly that condition. Each one
/// is built on first use, in full, while `lock` is held, and only then put in a cache; the lock
/// guards the two dictionaries and nothing else, so the formatting itself runs outside it.
///
/// Built once and kept, because a running countdown reformats a screenful of times every second.
/// Built *lazily*, because there are some thirty possible formatters and a session uses a handful
/// — one language, one digit system, one clock choice. Building every pairing up front cost the
/// app a few dozen ICU pattern lookups before its first frame, and every preview and test that
/// makes one of these paid the same.
nonisolated final class LocaleTimeFormattingService: TimeFormattingService, @unchecked Sendable {

    /// Everything a date formatter can be asked for. Each case is one recipe in `makeFormatter`.
    private enum DateKey: Hashable {
        /// A clock time in the device's zone. Every language, digit and clock pairing is
        /// reachable — twelve in all.
        case time(AppLanguage, NumberSystem, ClockFormat)
        /// A calendar date, which needs no clock choice — four rather than twelve.
        case date(AppLanguage, NumberSystem)
        /// The same four again, abbreviated and yearless — see `shortDateString(from:language:system:)`.
        case shortDate(AppLanguage, NumberSystem)
        /// Very short weekday names, one formatter per language — the strip's seven letters.
        case weekday(AppLanguage)
        /// A place's zone, when it is not the device's (PLAN D6). Most readers never pick a
        /// distant city, and those who do pick one at a time.
        case zoned(ZonedKind, AppLanguage, NumberSystem, zoneIdentifier: String)
    }

    private enum ZonedKind: Hashable {
        case time(ClockFormat)
        case date
        case month
    }

    /// The parts of a countdown, per numbering system. Padding by hand would mean prepending a
    /// Latin `"0"` in front of Arabic-Indic digits.
    private enum NumberKey: Hashable {
        /// Two digits, zero-padded.
        case padded(NumberSystem)
        /// The leading component — unpadded, so it reads `9:05`, not `09:05`.
        case plain(NumberSystem)
    }

    private let lock = NSLock()
    private var dateFormatters: [DateKey: DateFormatter] = [:]
    private var numberFormatters: [NumberKey: NumberFormatter] = [:]

    init() {}

    // MARK: - The cache

    /// The cached formatter for `key`, built in full under the lock the first time it is asked
    /// for. `zone` is read only by a `.zoned` key, whose identifier it is.
    private func formatter(for key: DateKey, zone: TimeZone = .autoupdatingCurrent) -> DateFormatter {
        lock.withLock {
            if let cached = dateFormatters[key] { return cached }
            let formatter = Self.makeFormatter(for: key, zone: zone)
            dateFormatters[key] = formatter
            return formatter
        }
    }

    private func formatter(for key: NumberKey) -> NumberFormatter {
        lock.withLock {
            if let cached = numberFormatters[key] { return cached }
            let formatter = Self.makeFormatter(for: key)
            numberFormatters[key] = formatter
            return formatter
        }
    }

    private static func locale(_ language: AppLanguage, _ system: NumberSystem) -> Locale {
        Locale(identifier: "\(language.rawValue)@numbers=\(system.numberingSystemTag)")
    }

    /// One formatter, configured completely. The setters run in the order they always have, so
    /// the output is byte-for-byte what the formatters built up front used to produce.
    private static func makeFormatter(for key: DateKey, zone: TimeZone) -> DateFormatter {
        let formatter = DateFormatter()

        switch key {
        case let .time(language, system, clock):
            formatter.locale = locale(language, system)
            // `autoupdatingCurrent`, not `current`: the app can outlive a flight, and prayer
            // times are meaningless in the departure city's zone.
            formatter.timeZone = .autoupdatingCurrent
            // A template rather than a fixed pattern, so the order of the parts and the
            // position of the AM/PM marker follow the locale even when the hour cycle is the
            // user's choice rather than the region's.
            formatter.setLocalizedDateFormatFromTemplate(clock.dateFormatTemplate)

        case let .date(language, system):
            formatter.locale = locale(language, system)
            formatter.timeZone = .autoupdatingCurrent
            // Gregorian explicitly, not whatever the locale carries — see the protocol.
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.setLocalizedDateFormatFromTemplate("dMMMMy")

        case let .shortDate(language, system):
            formatter.locale = locale(language, system)
            formatter.timeZone = .autoupdatingCurrent
            formatter.calendar = Calendar(identifier: .gregorian)
            // `dMMM` — abbreviated month, no year. The template is what puts the day and the
            // month in the order the language wants, which is not the same in both.
            formatter.setLocalizedDateFormatFromTemplate("dMMM")

        case let .weekday(language):
            formatter.locale = Locale(identifier: language.rawValue)
            formatter.timeZone = .autoupdatingCurrent
            formatter.calendar = Calendar(identifier: .gregorian)
            // `EEEEE` is the *narrow* weekday — one letter in English, one in Arabic. `EEE`
            // would be "Mon", which is three times the width the strip has for it.
            formatter.setLocalizedDateFormatFromTemplate("EEEEE")

        case let .zoned(kind, language, system, _):
            formatter.locale = locale(language, system)

            switch kind {
            case .time(let clock):
                // The same template as the device-zone formatters, so only the clock differs.
                formatter.setLocalizedDateFormatFromTemplate(clock.dateFormatTemplate)
            case .date:
                formatter.calendar = .gregorian(in: zone)
                formatter.setLocalizedDateFormatFromTemplate("dMMMMy")
            case .month:
                formatter.calendar = .gregorian(in: zone)
                formatter.setLocalizedDateFormatFromTemplate("LLLL")
            }

            // Last, so nothing set above can hand the formatter a different zone.
            formatter.timeZone = zone
        }

        return formatter
    }

    private static func makeFormatter(for key: NumberKey) -> NumberFormatter {
        let (system, minimumIntegerDigits) = switch key {
        case .padded(let system): (system, 2)
        case .plain(let system): (system, 1)
        }

        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: system.localeIdentifier)
        formatter.numberStyle = .none
        formatter.minimumIntegerDigits = minimumIntegerDigits
        // A countdown is a clock reading, not a quantity: `1:05:00`, never `1:05:000`.
        formatter.usesGroupingSeparator = false
        return formatter
    }

    // MARK: - TimeFormattingService

    func calendarNumberString(_ value: Int, system: NumberSystem) -> String {
        formatter(for: .plain(system)).string(from: NSNumber(value: value)) ?? ""
    }

    func monthName(_ date: Date, in timeZone: TimeZone, language: AppLanguage) -> String {
        let key = DateKey.zoned(.month, language, .latin, zoneIdentifier: timeZone.identifier)
        return formatter(for: key, zone: timeZone).string(from: date)
    }

    func timeString(
        from date: Date,
        language: AppLanguage,
        system: NumberSystem,
        clock: ClockFormat
    ) -> String {
        formatter(for: .time(language, system, clock)).string(from: date)
    }

    func timeString(
        from date: Date,
        language: AppLanguage,
        system: NumberSystem,
        clock: ClockFormat,
        timeZone: TimeZone
    ) -> String {
        // The device's own zone goes through the `autoupdatingCurrent` formatters, so an
        // automatic place formats exactly as it always has.
        guard !Self.isDeviceZone(timeZone) else {
            return timeString(from: date, language: language, system: system, clock: clock)
        }

        let key = DateKey.zoned(.time(clock), language, system, zoneIdentifier: timeZone.identifier)
        return formatter(for: key, zone: timeZone).string(from: date)
    }

    func dateString(from date: Date, language: AppLanguage, system: NumberSystem) -> String {
        formatter(for: .date(language, system)).string(from: date)
    }

    func dateString(
        from date: Date,
        language: AppLanguage,
        system: NumberSystem,
        timeZone: TimeZone
    ) -> String {
        guard !Self.isDeviceZone(timeZone) else {
            return dateString(from: date, language: language, system: system)
        }

        let key = DateKey.zoned(.date, language, system, zoneIdentifier: timeZone.identifier)
        return formatter(for: key, zone: timeZone).string(from: date)
    }

    private static func isDeviceZone(_ timeZone: TimeZone) -> Bool {
        timeZone.identifier == TimeZone.autoupdatingCurrent.identifier
    }

    func shortDateString(from date: Date, language: AppLanguage, system: NumberSystem) -> String {
        formatter(for: .shortDate(language, system)).string(from: date)
    }

    func weekdayString(from date: Date, language: AppLanguage) -> String {
        formatter(for: .weekday(language)).string(from: date)
    }

    func countdownString(from interval: TimeInterval, system: NumberSystem) -> String {
        let total = Int(max(0, interval).rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        // Below an hour the hours component is noise, so it is dropped and minutes lead.
        let components = hours > 0
            ? [plain(hours, system), padded(minutes, system), padded(seconds, system)]
            : [plain(minutes, system), padded(seconds, system)]

        return Self.isolatedLeftToRight(components.joined(separator: ":"))
    }

    func briefCountdownString(from interval: TimeInterval, system: NumberSystem) -> String {
        let total = Int(max(0, interval).rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        // Above the hour the leading figure is hours and the second is minutes; inside it the
        // pair shifts down to minutes and seconds. Two components either way, which is what
        // holds the slot still — the transition happens once, at the boundary, and the label
        // narrows by at most one character when the hours figure was two digits.
        let components = hours > 0
            ? [plain(hours, system), padded(minutes, system)]
            : [plain(minutes, system), padded(seconds, system)]

        return Self.isolatedLeftToRight(components.joined(separator: ":"))
    }

    /// Wraps a clock reading so the bidirectional algorithm leaves its parts in order.
    ///
    /// Without this, `6:06:57` rendered inside an Arabic screen comes out as `٦:٠ ٦:٥٧` —
    /// two colons make the run ambiguous, and the surrounding right-to-left paragraph
    /// reorders the groups. A duration is read left to right in both languages, so it is
    /// isolated rather than left to inherit the paragraph's direction. The digits themselves
    /// are unaffected and still follow the user's choice.
    private static func isolatedLeftToRight(_ string: String) -> String {
        "\u{2066}\(string)\u{2069}" // LEFT-TO-RIGHT ISOLATE … POP DIRECTIONAL ISOLATE
    }

    private func plain(_ value: Int, _ system: NumberSystem) -> String {
        formatter(for: .plain(system)).string(from: NSNumber(value: value)) ?? String(value)
    }

    private func padded(_ value: Int, _ system: NumberSystem) -> String {
        formatter(for: .padded(system)).string(from: NSNumber(value: value)) ?? String(format: "%02d", value)
    }
}
