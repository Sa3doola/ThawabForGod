//
//  HomeCoordinatorView.swift
//  ThawabForGod
//

import SwiftUI

/// Hosts Home inside its navigation stack, binding the stack to the coordinator.
///
/// The three screens this tab can reach are pushed from here rather than from `HomeView`, which
/// stays a leaf that renders what it is given. All of them go into *this* stack rather than into
/// one of their own — nesting `NavigationStack`s breaks the back gesture and the toolbar both.
/// Each feature's list pushes its own second level into this same stack for the same reason.
///
/// Home's own toolbar belongs to `HomeView`, while this host owns pushes and the settings sheet.
struct HomeCoordinatorView: View {
    @Bindable var coordinator: HomeCoordinator
    let viewModel: HomeViewModel
    let qiblaCoordinator: QiblaCoordinator
    let qiblaViewModel: QiblaViewModel
    let tasbihCoordinator: TasbihCoordinator
    let tasbihViewModel: TasbihViewModel
    let namesCoordinator: NamesCoordinator
    let namesViewModel: NamesViewModel

    /// Where a tap on one of Home's sections goes — which may be another tab entirely. Handed
    /// down from the composition root rather than resolved here; see `AppRoute`.
    let open: (AppRoute) -> Void

    /// The arranging screen, which is Home's own rather than another tab's.
    let customizationViewModel: HomeCustomizationViewModel

    let todayPrayerTimesViewModel: TodayPrayerTimesViewModel
    let makePrayerMonthViewModel: () -> PrayerMonthViewModel
    let makePrayerSettingsViewModel: () -> PrayerSettingsViewModel
    let makeLocationPickerViewModel: (PrayerSettingsViewModel) -> LocationPickerViewModel
    let notificationService: any NotificationService

    let calendarViewModel: HijriCalendarViewModel
    let moonDetailViewModel: MoonDetailViewModel

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            HomeView(
                viewModel: viewModel,
                open: open,
                showPrayerTimes: { coordinator.show(.todayPrayerTimes) },
                customize: { coordinator.show(.customize) },
                showPrayerSettings: { coordinator.isShowingPrayerSettings = true },
                calendar: calendarViewModel
            )
                .navigationDestination(for: HomeCoordinator.Destination.self, destination: destination)
        }
        .sheet(isPresented: $coordinator.isShowingPrayerSettings) {
            prayerSettingsSheet
        }
    }

    private var prayerSettingsSheet: some View {
        let settings = makePrayerSettingsViewModel()
        return PrayerSettingsSheet(
            viewModel: settings,
            locationPicker: makeLocationPickerViewModel(settings),
            notificationService: notificationService
        )
    }

    @ViewBuilder
    private func destination(_ destination: HomeCoordinator.Destination) -> some View {
        Group {
            switch destination {
            case .qibla:
                QiblaView(viewModel: qiblaViewModel, coordinator: qiblaCoordinator)

            case .tasbih:
                TasbihPresetListView(viewModel: tasbihViewModel, coordinator: tasbihCoordinator)

            case .names:
                NamesGridView(viewModel: namesViewModel, coordinator: namesCoordinator)

            case .customize:
                HomeCustomizationView(viewModel: customizationViewModel)

            case .hijriCalendar:
                HijriCalendarView(
                    viewModel: calendarViewModel,
                    showMoon: { coordinator.show(.moonDetail) },
                    showOccasionsYear: { coordinator.show(.occasionsYear) }
                )

            case .moonDetail:
                MoonDetailView(viewModel: moonDetailViewModel, showScene: { coordinator.show(.moonScene) })

            case .moonScene:
                MoonSceneView(viewModel: moonDetailViewModel)

            case .occasionsYear:
                OccasionsYearView(viewModel: calendarViewModel)

            case .todayPrayerTimes:
                TodayPrayerTimesView(
                    viewModel: todayPrayerTimesViewModel,
                    showSettings: { coordinator.isShowingPrayerSettings = true },
                    showCalendar: { coordinator.show(.prayerMonth) }
                )

            case .prayerMonth:
                PrayerMonthView(viewModel: makePrayerMonthViewModel())
            }
        }
        #if os(iOS)
        // An editor-style pushed toolbar uses the compact back affordance, so the greeting
        // never becomes the back label on Today, Qibla, Customize, or the calendar.
        .toolbarRole(.editor)
        #endif
    }
}
