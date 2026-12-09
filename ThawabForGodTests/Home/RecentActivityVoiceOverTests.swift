//
//  RecentActivityVoiceOverTests.swift
//  ThawabForGodTests
//

#if os(iOS)
import Darwin // dlopen, dlsym
import Foundation
import SwiftUI
import Testing
import UIKit
@testable import ThawabForGod

/// Recent activity as VoiceOver walks it (REVIEW-A finding 2): each card is **one** element —
/// kind and place as the label, the count as the value, the button trait — and nothing inside it
/// is read on its own, the ring's `ProgressView` included.
///
/// Read from the UIAccessibility tree of a hosted section, which is the tree VoiceOver moves
/// through. XCUITest's tree is not: it lists a combined element's children, the hidden ones too,
/// so it cannot say whether VoiceOver stops on them.
///
/// **SwiftUI builds that tree only when accessibility is on in the process**, and in a unit-test
/// host it is off, so the suite turns it on first — the way snapshot-testing libraries such as
/// AccessibilitySnapshot do, through `libAccessibility`'s `_AXSApplicationAccessibilitySetEnabled`.
/// Test-only; nothing in the app calls it.
@MainActor
struct RecentActivityVoiceOverTests {

    init() throws {
        try #require(Self.accessibilityEnabled, "could not turn accessibility on in the test host")
    }

    private static let accessibilityEnabled: Bool = {
        guard
            let handle = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW),
            let symbol = dlsym(handle, "_AXSApplicationAccessibilitySetEnabled")
        else { return false }
        typealias SetEnabled = @convention(c) (Bool) -> Void
        unsafeBitCast(symbol, to: SetEnabled.self)(true)
        return true
    }()

    private struct Element {
        let label: String
        let value: String
        let traits: UIAccessibilityTraits
    }

    private let items = [
        HomeViewModel.RecentActivityItem(
            activity: RecentActivity(kind: .adhkar, subject: "morning", progressValue: 8, progressTotal: 24, occurredAt: .distantPast),
            subject: "Morning and evening"
        ),
        HomeViewModel.RecentActivityItem(
            activity: RecentActivity(kind: .tasbih, subject: "subhanallah", progressValue: 3, progressTotal: 33, occurredAt: .distantPast),
            subject: nil
        ),
    ]

    @Test(arguments: [HomeWidthClass.compact, .medium, .wide])
    func eachCardIsOneElementReadOnce(widthClass: HomeWidthClass) throws {
        let l10n = LocalizationManager(
            settingsStore: InMemorySettingsStore(),
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .english
        )
        let elements = accessibilityElements(of: RecentActivitySection(items: items, open: { _ in }), widthClass: widthClass, l10n: l10n)
        let buttons = elements.filter { $0.traits.contains(.button) }

        #expect(buttons.count == items.count, "cards as VoiceOver sees them: \(elements.map(\.label))")

        for item in items {
            let label = RecentActivityAccessibility.label(for: item, l10n: l10n)
            let value = try #require(RecentActivityAccessibility.value(for: item, l10n: l10n))

            let card = buttons.filter { $0.label == label }
            #expect(card.count == 1, "\(label): \(buttons.map(\.label))")
            #expect(card.first?.value == value, "\(label)'s value")

            // The count is said once in the whole section: as this card's value, nowhere else.
            let mentions = elements.filter { $0.label.contains(value) || $0.value.contains(value) }
            #expect(mentions.count == 1, "\(value) is read \(mentions.count) times: \(mentions.map { "\($0.label) / \($0.value)" })")
        }

        // The ring is not an element of its own.
        #expect(!elements.contains { $0.traits.contains(.updatesFrequently) || ($0.label.isEmpty && !$0.value.isEmpty) })
    }

    // MARK: Hosting

    private func accessibilityElements(of view: some View, widthClass: HomeWidthClass, l10n: LocalizationManager) -> [Element] {
        let width: CGFloat = switch widthClass {
        case .compact: 390
        case .medium: 700
        case .wide: 540
        }
        let store = InMemorySettingsStore()
        let root = view
            .frame(width: width)
            .environment(\.homeWidthClass, widthClass)
            .themed(ThemeManager(settingsStore: store))
            .localized(l10n)

        let host = UIHostingController(rootView: root)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 600))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        defer { window.isHidden = true }
        // SwiftUI publishes its accessibility nodes after an update, not during layout; give it
        // a few turns of the run loop until the cards are there.
        var found = collect(host.view)
        let deadline = Date().addingTimeInterval(2)
        while found.filter({ $0.traits.contains(.button) }).count < items.count, Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            found = collect(host.view)
        }
        return found
    }

    /// A depth-first walk that stops at each element, as VoiceOver does: an element's children are
    /// never visited.
    private func collect(_ object: Any) -> [Element] {
        guard let object = object as? NSObject else { return [] }
        if object.isAccessibilityElement {
            return [Element(
                label: object.accessibilityLabel ?? "",
                value: object.accessibilityValue ?? "",
                traits: object.accessibilityTraits
            )]
        }
        var children: [Any] = object.accessibilityElements ?? []
        if children.isEmpty {
            let count = object.accessibilityElementCount()
            if count != NSNotFound, count > 0 {
                children = (0..<count).compactMap { object.accessibilityElement(at: $0) }
            }
        }
        if children.isEmpty, let view = object as? UIView {
            children = view.subviews
        }
        return children.flatMap(collect)
    }
}
#endif
