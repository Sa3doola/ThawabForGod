//
//  SidebarDefaultTests.swift
//  ThawabForGodTests
//

import CoreGraphics // CGFloat; MEMBER_IMPORT_VISIBILITY means it is not re-exported
import Testing
@testable import ThawabForGod

/// The split view's sidebar default (Home redesign D2): hidden below a 700-point window, shown at
/// and above it, and re-applied only when the window **crosses** that line.
struct SidebarDefaultTests {

    // MARK: The rule

    /// The ideal sidebar plus the narrowest medium Home column — not a free-standing number.
    @Test func theLineIsTheIdealSidebarPlusAPairOfCards() {
        #expect(AppBreakpoint.sidebarIdeal + AppBreakpoint.cardsPair == 700)
    }

    @Test(arguments: [
        (626.0, false), // the unfolded Duo, short reading: Home would get a phone's 406
        (699.0, false),
        (700.0, true),
        (720.0, true),  // the Mac at its minimum window
        (744.0, true),  // iPad mini, portrait
        (890.0, true)   // the unfolded Duo, long reading
    ])
    func theSidebarStartsVisibleOnlyFromSevenHundredPoints(window: CGFloat, visible: Bool) {
        #expect(AppBreakpoint.sidebarStartsVisible(windowWidth: window) == visible)
    }

    // MARK: The crossing

    /// The first measurement always applies the default — there is no choice yet to preserve.
    @Test(arguments: [626.0, 699.0, 700.0, 720.0, 744.0, 890.0])
    func theFirstMeasurementAppliesTheDefault(window: CGFloat) {
        #expect(
            AppBreakpoint.sidebarVisibilityChange(from: nil, to: window)
                == AppBreakpoint.sidebarStartsVisible(windowWidth: window)
        )
    }

    @Test func crossingDownwardHidesTheSidebar() {
        #expect(AppBreakpoint.sidebarVisibilityChange(from: 890, to: 626) == false)
        #expect(AppBreakpoint.sidebarVisibilityChange(from: 700, to: 699) == false)
    }

    @Test func crossingUpwardShowsTheSidebar() {
        #expect(AppBreakpoint.sidebarVisibilityChange(from: 626, to: 890) == true)
        #expect(AppBreakpoint.sidebarVisibilityChange(from: 699, to: 700) == true)
    }

    /// A resize that stays on one side leaves the reader's choice alone — whatever it was.
    @Test(arguments: [
        (626.0, 699.0), (699.0, 626.0),
        (700.0, 720.0), (720.0, 744.0), (744.0, 890.0), (890.0, 700.0)
    ])
    func aResizeThatDoesNotCrossChangesNothing(from previous: CGFloat, to current: CGFloat) {
        #expect(AppBreakpoint.sidebarVisibilityChange(from: previous, to: current) == nil)
    }

    /// The whole sequence a reader can produce: the default, then their own choice, then a run of
    /// resizes. Their choice survives until a crossing, and only a crossing.
    @Test func theReadersChoiceSurvivesUntilTheWindowCrossesTheLine() {
        var visible = true
        var last: CGFloat?

        func resize(to width: CGFloat) {
            if let change = AppBreakpoint.sidebarVisibilityChange(from: last, to: width) {
                visible = change
            }
            last = width
        }

        resize(to: 626)
        #expect(!visible, "starts hidden on the unfolded Duo")

        visible = true // the reader opens it
        resize(to: 660)
        resize(to: 699)
        #expect(visible, "their open survives resizes under the line")

        resize(to: 744)
        #expect(visible)

        visible = false // the reader closes it above the line
        resize(to: 890)
        resize(to: 720)
        #expect(!visible, "their close survives resizes over the line")

        resize(to: 626)
        #expect(!visible)
        resize(to: 890)
        #expect(visible, "crossing upward re-applies the default")
    }
}
