//
//  HomeFlowPlan.swift
//  ThawabForGod
//

import Foundation

/// Every decision `HomeFlowLayout` makes, as pure functions — so the layout can be tested without
/// building a view, and so the layout itself is only measuring and placing.
///
/// Three questions live here:
///
/// 1. **Which children share a row or a column** (`blocks(for:in:)`), from each child's span and
///    Home's width class.
/// 2. **Where the two columns divide** (`columnSplit(...)`), which is an even split unless a
///    folding display's hinge runs through Home and can carry the gutter.
/// 3. **Where the reader's place goes when the section it was on disappears**
///    (`anchor(_:from:to:)`), for the scroll position that survives a resize.
///
/// Nothing here reorders anything. The flow is always the user's arrangement read top to bottom,
/// which is also VoiceOver's order: children are placed in source order whatever the class.
nonisolated enum HomeFlowPlan {

    /// One horizontal band of the flow.
    enum Block: Equatable, Sendable {
        /// One child across the whole width.
        case full(Int)
        /// Two adjacent `half` children side by side, top-aligned and drawn at one height
        /// (medium). Equal height is what makes two short cards read as a pair.
        case pair(Int, Int)
        /// A run of `half` children dealt alternately into two independent columns (wide). Each
        /// column stacks at its own pace, so a short card beside a long one does not sit above a
        /// band of nothing.
        case columns(leading: [Int], trailing: [Int])
    }

    /// The flow's bands, for children with these spans, in this width class.
    ///
    /// - **Compact**: every child is `full`, whatever its span says.
    /// - **Medium**: two `half` children pair **only when they are adjacent**. A `half` with a
    ///   `full` on each side keeps the whole width rather than leaving a hole beside it — the
    ///   user's order is never changed to manufacture a pair.
    /// - **Wide**: each run of consecutive `half` children is dealt by index, first to the
    ///   leading column, second to the trailing, and so on. Stable: the same arrangement always
    ///   deals the same way, so nothing moves between redraws.
    static func blocks(for spans: [HomeSectionSpan], in widthClass: HomeWidthClass) -> [Block] {
        switch widthClass {
        case .compact:
            return spans.indices.map(Block.full)

        case .medium:
            var blocks: [Block] = []
            var index = spans.startIndex
            while index < spans.endIndex {
                let next = index + 1
                if spans[index] == .half, next < spans.endIndex, spans[next] == .half {
                    blocks.append(.pair(index, next))
                    index += 2
                } else {
                    blocks.append(.full(index))
                    index += 1
                }
            }
            return blocks

        case .wide:
            var blocks: [Block] = []
            var run: [Int] = []

            func closeRun() {
                guard !run.isEmpty else { return }
                if run.count == 1 {
                    // One half on its own is a card with an empty column beside it; it spans.
                    blocks.append(.full(run[0]))
                } else {
                    let dealt = run.enumerated()
                    blocks.append(.columns(
                        leading: dealt.filter { $0.offset.isMultiple(of: 2) }.map(\.element),
                        trailing: dealt.filter { !$0.offset.isMultiple(of: 2) }.map(\.element)
                    ))
                }
                run = []
            }

            for (index, span) in spans.enumerated() {
                if span == .half {
                    run.append(index)
                } else {
                    closeRun()
                    blocks.append(.full(index))
                }
            }
            closeRun()
            return blocks
        }
    }

    // MARK: Spacing and measure

    /// The gap between cards, and between bands: `lg` up to medium, `xl` at wide (PLAN §3.2).
    static func cardGap(_ widthClass: HomeWidthClass) -> CGFloat {
        widthClass == .wide ? AppSpacing.xl : AppSpacing.lg
    }

    /// The widest the flow may grow before it centres instead, or `nil` for no cap.
    ///
    /// At an accessibility size the flow is one column capped at `contentMeasure` and centred, at
    /// every width (§3.8): a single column of enormous text a whole iPad wide is a line the eye
    /// cannot get back from. At wide width the two columns cap at `fourColumn`. Below that there is
    /// no cap — compact and medium widths are already narrower than either.
    static func maximumContentWidth(_ widthClass: HomeWidthClass, isAccessibilitySize: Bool) -> CGFloat? {
        if isAccessibilitySize { return AppBreakpoint.contentMeasure }
        return widthClass == .wide ? AppBreakpoint.fourColumn : nil
    }

    // MARK: The fold

    /// A folding display's hinge, in Home's own coordinates: measured from Home's leading edge,
    /// which in a right-to-left layout is its right edge. See `FoldGeometry`.
    struct Hinge: Equatable, Sendable {
        /// The hinge's centre, from Home's leading edge.
        let center: CGFloat
        /// The hinge's width. Only a hinge with a width (the book pose) is ever passed in.
        let width: CGFloat
    }

    /// How two side-by-side columns divide the content width.
    struct ColumnSplit: Equatable, Sendable {
        let leading: CGFloat
        let gap: CGFloat
        let trailing: CGFloat
    }

    /// Where the two columns divide: evenly, or with the gutter over a hinge.
    ///
    /// - Parameters:
    ///   - contentWidth: the width the flow is laid out in.
    ///   - leadingInset: how far the flow's leading edge is from Home's (the page margin, plus any
    ///     centring), so a hinge measured in Home's space can be read in the flow's.
    ///   - gap: the ordinary gap between two cards.
    ///   - hinge: the hinge, if the display has one and it is active.
    ///
    /// The gutter goes over the hinge, at least `gap` wide, **unless** the hinge falls outside the
    /// flow (the sidebar is showing and the hinge runs through it) or either column would come out
    /// narrower than half of `AppBreakpoint.cardsPair` — a card that narrow is truncation, and the
    /// even split is the better answer. Either way the reader gets two columns; only where they
    /// divide changes.
    static func columnSplit(
        contentWidth: CGFloat,
        leadingInset: CGFloat,
        gap: CGFloat,
        hinge: Hinge?
    ) -> ColumnSplit {
        let even = ColumnSplit(
            leading: max(0, (contentWidth - gap) / 2),
            gap: gap,
            trailing: max(0, (contentWidth - gap) / 2)
        )
        guard let hinge else { return even }

        let gutter = max(gap, hinge.width)
        let center = hinge.center - leadingInset
        let leading = center - gutter / 2
        let trailing = contentWidth - center - gutter / 2
        let narrowest = AppBreakpoint.cardsPair / 2

        guard leading >= narrowest, trailing >= narrowest else { return even }
        return ColumnSplit(leading: leading, gap: gutter, trailing: trailing)
    }

    // MARK: The reader's place

    /// Where the scroll position goes when the section it was anchored to stops being drawn.
    ///
    /// Unchanged while the anchor is still on screen (or is the date row, which is always there).
    /// Otherwise the **next** renderable section in the user's order, then the **previous** one,
    /// and as a last resort the hero, which is pinned and never disappears.
    ///
    /// - Parameters:
    ///   - anchor: the current scroll anchor, or `nil` (the top of the page).
    ///   - previous: the sections that were drawn, in order, before the change.
    ///   - current: the sections drawn now.
    static func anchor(
        _ anchor: HomeScrollAnchor?,
        from previous: [HomeSectionKind],
        to current: [HomeSectionKind]
    ) -> HomeScrollAnchor? {
        guard case .section(let kind) = anchor, !current.contains(kind) else { return anchor }

        let drawn = Set(current)
        if let position = previous.firstIndex(of: kind) {
            if let after = previous[(position + 1)...].first(where: drawn.contains) {
                return .section(after)
            }
            if let before = previous[..<position].last(where: drawn.contains) {
                return .section(before)
            }
        }
        return .section(.pinned)
    }
}

/// The identity of each scroll target on Home: the date row, then one per section — the hero
/// included, as `.section(.nextPrayer)`.
///
/// One type for both because `scrollPosition(id:)` binds a single `Hashable`; the date row's case
/// stands for the plan's `"header"` ID and each section's for its `HomeSectionKind`.
nonisolated enum HomeScrollAnchor: Hashable, Sendable {
    case header
    case section(HomeSectionKind)
}
