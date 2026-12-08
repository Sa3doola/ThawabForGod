//
//  MainSplitView.swift
//  ThawabForGod
//

import SwiftUI

/// The wide arrangement: the sections down a sidebar, the chosen one filling the detail column.
///
/// This is what the Mac always gets and what an iPad gets at regular width. It is the same set of
/// sections the tab bar shows, in the same order, drawn from the same `AppTab.visible` — only the
/// arrangement differs, which is why `AppSectionView` holds the content and these two files hold
/// nothing but their own shape.
///
/// **Two columns, not three.** A third column would mean each section handing its list to the
/// sidebar's neighbour and keeping only its leaf — a different navigation model per section,
/// since Home has no list to give, the Quran is a Library with a reader pushed over it and the hadith have two levels. The detail
/// column keeps each section's own `NavigationStack` instead, so a push means the same thing at
/// every width and the iPad and the iPhone stay one app rather than two.
///
/// The selection is the router's, not a `@State` here. That is what lets the iPad rotate — or a
/// Split View widen — without the user landing somewhere they did not choose: `MainInterfaceView`
/// swaps this view for `MainTabView` and the selection is still where they left it.
struct MainSplitView: View {
    let container: AppContainer

    @Environment(LocalizationManager.self) private var l10n

    /// Owned here rather than on the router because it is genuinely view state: which columns are
    /// showing is a property of *this* arrangement, and the tab bar has no opinion about it.
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    /// The last window width seen, so a resize can tell whether it *crossed* the sidebar's line
    /// (`AppBreakpoint.sidebarVisibilityChange`). `nil` until the first measurement.
    @State private var windowWidth: CGFloat?

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(AppTab.visible, id: \.self, selection: selection) { tab in
                Label(l10n.string(tab.titleKey), systemImage: tab.symbol)
                    .tag(tab)
                    .accessibilityIdentifier("app.sidebar.\(tab.rawValue)")
            }
            .navigationTitle(l10n.string(.appName))
            .navigationSplitViewColumnWidth(
                min: AppBreakpoint.sidebarMinimum,
                ideal: AppBreakpoint.sidebarIdeal,
                max: AppBreakpoint.sidebarMaximum
            )
        } detail: {
            AppSectionView(container: container, tab: container.router.selectedTab)
        }
        // The detail column keeps one navigation controller and adopts whichever stack it is shown.
        // A fresh identity on the *detail* is not enough: the controller outlives it, so a screen
        // pushed in one section (a Hadith book) leaves the next section's stack on a blank page, and
        // a path of another type crashes it (see `Binding.navigationPath()`). The identity is on the
        // whole split view so the column is rebuilt with it. Nothing is lost — every path lives on
        // its coordinator — and the only view state here, the column visibility, is above the id.
        .id(container.router.selectedTab)
        // `.balanced` rather than the default `.prominentDetail`: the sidebar is four or five
        // rows the reader picks from, not a panel that should shove the page aside to appear.
        .navigationSplitViewStyle(.balanced)
        // The window, measured **outside** the split view and above its `.id`, so the
        // measurement neither depends on the column it decides nor resets with a section switch.
        // Its width is the scene's on iPad and the Duo and the window's content width on the Mac.
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
            applySidebarDefault(forWindowWidth: width)
        }
    }

    /// Starts the sidebar hidden below a 700-point window and shown above it, re-applying that
    /// only when the window crosses the line — so the reader's own open or close survives every
    /// other resize. The system's sidebar button is never removed, so a hidden sidebar is always
    /// one tap away. Paths live on the coordinators, so toggling a column loses no place.
    private func applySidebarDefault(forWindowWidth width: CGFloat) {
        defer { windowWidth = width }

        guard let show = AppBreakpoint.sidebarVisibilityChange(from: windowWidth, to: width) else {
            return
        }
        columnVisibility = show ? .all : .detailOnly
    }

    /// The router's selection, as the optional binding a single-selection `List` asks for.
    ///
    /// A `nil` write is dropped rather than stored. macOS lets a click land in the empty space
    /// below the rows and clears the selection; the router has no "no section" to represent, and
    /// an empty detail column is not a place the reader asked to be.
    private var selection: Binding<AppTab?> {
        Binding(
            get: { container.router.selectedTab },
            set: { if let tab = $0 { container.router.selectedTab = tab } }
        )
    }
}
