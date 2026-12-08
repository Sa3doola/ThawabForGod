//
//  HomeFlowLayout.swift
//  ThawabForGod
//

import SwiftUI

/// Home's whole page below the navigation title: the date row, the hero, and the user's sections,
/// arranged by width class.
///
/// **One layout for every width**, replacing the three branches `HomeView` used to switch between
/// (a stack, a stack of pairs, and a two-column board). Every decision — which children pair,
/// which share a column, where the columns divide — is `HomeFlowPlan`'s, so this type only
/// measures and places. Each child says how wide it wants to be with `.homeSpan(_:)`.
///
/// **Source order is reading order.** Children are placed in the order they are declared, at every
/// width. The old board read column one and then column two — 1, 3, 5, 2, 4. Placement alone does
/// not set VoiceOver's order, though: SwiftUI orders loose elements by position, which at wide
/// read a short right-hand card before the taller left-hand one beside it. `HomeView` therefore
/// makes each child a container ranked by its place (`homeReadingPosition`), and T13's UI test
/// holds the order on an iPhone upright and an iPad in landscape.
///
/// **Identity survives a class change.** The layout's *type* is the same at every width; only its
/// properties change, so SwiftUI keeps every child — a card is moved, never rebuilt, and the
/// countdown's numeric transition does not flash on a resize. (`AnyLayout` would also preserve
/// identity across two layout types, but there is only one here, so there is nothing to erase.)
/// It is not lazy, which is fine for fewer than ten children.
///
/// **Scroll position.** `HomeView` puts `.scrollTargetLayout()` on this container and binds
/// `.scrollPosition(id:anchor: .top)` to a `HomeScrollAnchor`, the ID every direct child carries
/// (`.header`, then `.section(kind)` for the hero and each section). That is the mechanism that
/// shipped (PLAN §3.7 rule 4). T13's rotation test passes with it on an iPad on iOS 18.6, the
/// oldest runtime installed here; iOS 17 itself is unchecked. If it ever fails to register a custom
/// layout's children as scroll targets, the documented fallback is a `ScrollViewReader` calling
/// `scrollTo(anchor, anchor: .top)` from `onChange(of: widthClass)`.
///
/// Layout runs in left-to-right coordinates and SwiftUI mirrors the result in a right-to-left
/// environment, so "leading" here is the leading edge in both directions — which is also how
/// `FoldGeometry` measures a hinge.
nonisolated struct HomeFlowLayout: Layout {
    /// Decides pairing (medium) and dealing (wide); compact is one column.
    var widthClass: HomeWidthClass

    /// The gap between bands, and between two cards side by side unless a hinge widens it.
    var spacing: CGFloat

    /// A folding display's hinge, **in this layout's own coordinates** (measured from its leading
    /// edge), or `nil`. Two side-by-side columns put their gutter over it when they can; see
    /// `HomeFlowPlan.columnSplit`. The split is worked out here, against the width actually
    /// proposed, rather than handed in, so it can never be for a different width than the one
    /// being laid out.
    var hinge: HomeFlowPlan.Hinge?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let frames = frames(width: width, subviews: subviews)
        let height = frames.map(\.maxY).max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = frames(width: bounds.width, subviews: subviews)
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    /// Every child's frame, in the order the children are declared.
    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let spans = subviews.map { $0[HomeSpanKey.self] }
        let columns = HomeFlowPlan.columnSplit(
            contentWidth: width, leadingInset: 0, gap: spacing, hinge: hinge
        )
        let trailingX = columns.leading + columns.gap

        var frames = Array(repeating: CGRect.zero, count: subviews.count)
        var y: CGFloat = 0

        for (position, block) in HomeFlowPlan.blocks(for: spans, in: widthClass).enumerated() {
            if position > 0 { y += spacing }

            switch block {
            case .full(let index):
                let height = Self.height(of: subviews[index], width: width)
                frames[index] = CGRect(x: 0, y: y, width: width, height: height)
                y += height

            case .pair(let first, let second):
                // Measured at their own widths, then both drawn at the taller height, so the pair
                // ends on one line.
                let height = max(
                    Self.height(of: subviews[first], width: columns.leading),
                    Self.height(of: subviews[second], width: columns.trailing)
                )
                frames[first] = CGRect(x: 0, y: y, width: columns.leading, height: height)
                frames[second] = CGRect(x: trailingX, y: y, width: columns.trailing, height: height)
                y += height

            case .columns(let leading, let trailing):
                let leadingBottom = stack(leading, x: 0, width: columns.leading, top: y,
                                          subviews: subviews, into: &frames)
                let trailingBottom = stack(trailing, x: trailingX, width: columns.trailing, top: y,
                                           subviews: subviews, into: &frames)
                y = max(leadingBottom, trailingBottom)
            }
        }

        return frames
    }

    /// One column of a wide run, each child at its own height. Returns where the column ends.
    private func stack(
        _ indices: [Int],
        x: CGFloat,
        width: CGFloat,
        top: CGFloat,
        subviews: Subviews,
        into frames: inout [CGRect]
    ) -> CGFloat {
        var y = top
        for (position, index) in indices.enumerated() {
            if position > 0 { y += spacing }
            let height = Self.height(of: subviews[index], width: width)
            frames[index] = CGRect(x: x, y: y, width: width, height: height)
            y += height
        }
        return y
    }

    /// A child's height at a given width: its ideal height, never the scroll view's.
    private static func height(of subview: LayoutSubview, width: CGFloat) -> CGFloat {
        subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
    }
}

/// The span a child of `HomeFlowLayout` asks for. `full` when unsaid, so a child that forgets is
/// drawn whole rather than squeezed into half a column.
nonisolated struct HomeSpanKey: LayoutValueKey {
    static let defaultValue: HomeSectionSpan = .full
}

extension View {
    /// How much of `HomeFlowLayout`'s width this child takes — see `HomeSectionKind.span(in:)`.
    func homeSpan(_ span: HomeSectionSpan) -> some View {
        layoutValue(key: HomeSpanKey.self, value: span)
    }
}
