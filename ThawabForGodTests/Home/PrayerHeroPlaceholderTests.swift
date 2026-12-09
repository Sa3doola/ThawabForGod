//
//  PrayerHeroPlaceholderTests.swift
//  ThawabForGodTests
//

#if os(iOS) && DEBUG
import CoreGraphics // CGFloat; MEMBER_IMPORT_VISIBILITY means it is not re-exported
import SwiftUI
import Testing
import UIKit
@testable import ThawabForGod

/// The loading hero is exactly as tall as the ready one (PLAN §3.8, T11; REVIEW-R2 finding 3), so
/// nothing below the hero moves when the day finishes computing.
///
/// Measured, not reasoned about: each phase is hosted at a width and a type size and asked for its
/// height. The placeholder this replaced sat on fixed minimum heights that matched the ready card
/// at none of these — far too short at AX5, too tall at wide.
@MainActor
struct PrayerHeroPlaceholderTests {

    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let width: CGFloat
        let typeSize: DynamicTypeSize
        var testDescription: String { name }
    }

    @Test(arguments: [
        Case(name: "compact", width: 390, typeSize: .large),
        Case(name: "medium", width: 700, typeSize: .large),
        Case(name: "wide", width: 1_100, typeSize: .large),
        Case(name: "AX5 compact", width: 390, typeSize: .accessibility5),
        Case(name: "AX5 at a wide width", width: 1_100, typeSize: .accessibility5),
    ])
    func theLoadingHeroIsTheReadyHerosHeight(_ sample: Case) throws {
        let (ready, _, readyStore) = HomePreviewMatrix.model()
        let (loading, _, loadingStore) = HomePreviewMatrix.model(moment: .loading)
        guard case .ready(let state) = ready.phase else {
            Issue.record("The ready model has no day")
            return
        }
        #expect(loading.phase == .loading)

        let readyHeight = height(
            of: NextPrayerCard(viewModel: ready, state: state, open: {}), store: readyStore, sample
        )
        let loadingHeight = height(of: PrayerHeroPlaceholder(viewModel: loading), store: loadingStore, sample)

        #expect(readyHeight > 200, "The ready hero did not lay out: \(readyHeight)")
        #expect(abs(loadingHeight - readyHeight) < 0.5, "loading \(loadingHeight) ≠ ready \(readyHeight)")
    }

    /// The ready hero is one height all day: which prayer is next changes the eyebrow's symbol and
    /// which strip tile is filled and semibold, and neither may move the sections below it. This is
    /// what makes the placeholder's invented day a fair stand-in for the real one.
    @Test(arguments: [
        Case(name: "compact", width: 390, typeSize: .large),
        Case(name: "wide", width: 1_100, typeSize: .large),
        Case(name: "AX5 compact", width: 390, typeSize: .accessibility5),
    ])
    func theReadyHeroIsOneHeightWhicheverPrayerIsNext(_ sample: Case) throws {
        let (ready, _, store) = HomePreviewMatrix.model()
        guard case .ready(let state) = ready.phase else {
            Issue.record("The ready model has no day")
            return
        }

        let times = state.schedule.times
        let heights = times.indices.map { index in
            let next = NextPrayerState(
                schedule: state.schedule,
                currentPrayer: index > 0 ? times[index - 1].prayer : nil,
                upcoming: UpcomingPrayer(time: times[index], isTomorrow: false),
                previous: nil,
                timeZone: state.timeZone
            )
            return height(of: NextPrayerCard(viewModel: ready, state: next, open: {}), store: store, sample)
        }

        let spread = (heights.max() ?? 0) - (heights.min() ?? 0)
        #expect(spread < 0.5, "heights by next prayer: \(heights)")
    }

    /// The hero's height at `sample`'s width and type size, with the width class Home would
    /// measure there.
    private func height(of hero: some View, store: InMemorySettingsStore, _ sample: Case) -> CGFloat {
        let localization = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: .english
        )
        let widthClass = AppBreakpoint.homeWidthClass(
            width: sample.width, isAccessibilitySize: sample.typeSize.isAccessibilitySize
        )
        let root = hero
            .frame(width: sample.width)
            .environment(\.homeWidthClass, widthClass)
            .environment(\.dynamicTypeSize, sample.typeSize)
            .themed(ThemeManager(settingsStore: store))
            .localized(localization)

        let host = UIHostingController(rootView: root)
        return host.sizeThatFits(in: CGSize(width: sample.width, height: .greatestFiniteMagnitude)).height
    }
}
#endif
