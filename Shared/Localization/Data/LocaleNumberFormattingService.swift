//
//  LocaleNumberFormattingService.swift
//  ThawabForGod
//

import Foundation

/// `NumberFormatter`-backed digits, one formatter per numbering system.
///
/// Safety invariant for `@unchecked Sendable`: every formatter is fully configured before anyone
/// can reach it and never mutated afterwards. Foundation documents `NumberFormatter` as safe for
/// concurrent *formatting* under that condition. The integer formatters are built in `init`; a
/// decimal formatter is built on first use, in full, while `decimalLock` is held, and only then
/// put in the cache that lock guards. Building them once matters — a tasbih counter formats on
/// every tap, and the Qibla compass formats its bearing on every heading sample.
nonisolated final class LocaleNumberFormattingService: NumberFormattingService, @unchecked Sendable {
    private let groupedFormatters: [NumberSystem: NumberFormatter]

    /// For numbers that name rather than count — years, page numbers — where a thousands
    /// separator is simply wrong.
    private let ungroupedFormatters: [NumberSystem: NumberFormatter]

    /// Decimals, one formatter per digit system and digit count. Built on demand: the count is
    /// the caller's, so the set cannot be listed up front — but in practice it is one or two
    /// (a bearing's single decimal, a coordinate's three).
    private struct DecimalKey: Hashable {
        let system: NumberSystem
        let fractionDigits: Int
    }

    private let decimalLock = NSLock()
    private var decimalFormatters: [DecimalKey: NumberFormatter] = [:]

    init() {
        self.groupedFormatters = Self.integerFormatters(grouped: true)
        self.ungroupedFormatters = Self.integerFormatters(grouped: false)
    }

    private static func integerFormatters(grouped: Bool) -> [NumberSystem: NumberFormatter] {
        var formatters: [NumberSystem: NumberFormatter] = [:]

        for system in NumberSystem.allCases {
            let formatter = NumberFormatter()
            formatter.locale = Locale(identifier: system.localeIdentifier)
            formatter.numberStyle = .decimal
            formatter.maximumFractionDigits = 0
            formatter.usesGroupingSeparator = grouped
            formatters[system] = formatter
        }

        return formatters
    }

    func string(from value: Int, grouped: Bool, system: NumberSystem) -> String {
        let formatters = grouped ? groupedFormatters : ungroupedFormatters

        guard let formatter = formatters[system],
              let formatted = formatter.string(from: NSNumber(value: value)) else {
            return String(value)
        }
        return formatted
    }

    func string(from value: Double, fractionDigits: Int, system: NumberSystem) -> String {
        // One formatter per digit count rather than one shared and re-set per call: mutating a
        // formatter another thread may be formatting with would break the invariant above.
        let formatter = decimalFormatter(for: DecimalKey(system: system, fractionDigits: fractionDigits))
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    /// The cached formatter for `key`, built in full under the lock the first time it is asked for.
    private func decimalFormatter(for key: DecimalKey) -> NumberFormatter {
        decimalLock.withLock {
            if let cached = decimalFormatters[key] { return cached }

            let formatter = NumberFormatter()
            formatter.locale = Locale(identifier: key.system.localeIdentifier)
            formatter.numberStyle = .decimal
            formatter.minimumFractionDigits = key.fractionDigits
            formatter.maximumFractionDigits = key.fractionDigits

            decimalFormatters[key] = formatter
            return formatter
        }
    }
}
