//
//  LocationPickerView.swift
//  ThawabForGod
//

import SwiftUI

/// The location picker (PLAN §3.2, T11): the map where the device allows it, the bundled cities
/// where it does not, swapped live.
///
/// The swap needs nothing from this view. `mode` reads authorization and reachability, both
/// observable, so the body re-runs when either changes. The view's one job is the foreground: the
/// reader can change location access in the Settings app and come back, and `revalidate()` is
/// what asks the system again.
struct LocationPickerView: View {
    let viewModel: LocationPickerViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch viewModel.mode {
            case .map:
                MapLocationPicker(viewModel: viewModel)
            case .list:
                OfflineCityList(viewModel: viewModel)
            }
        }
        .navigationTitle(l10n.string(.prayerSettingsLocationSection))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                viewModel.revalidate()
            }
        }
    }
}

/// Location access on or off, a line both modes start with (§3.2: "status always").
struct LocationPermissionStatusRow: View {
    let authorization: LocationAuthorization

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        let isOn = authorization == .authorized

        Label {
            Text(l10n.string(isOn ? .locationPermissionOn : .locationPermissionOff))
                .appFont(.subheadline)
                .foregroundStyle(theme.textSecondary)
        } icon: {
            Image(systemName: isOn ? "location.fill" : "location.slash")
                .foregroundStyle(isOn ? theme.success : theme.textSecondary)
        }
    }
}

// MARK: - Previews

#if DEBUG
/// Self-contained stand-ins, so every state can be drawn without CoreLocation or a network.
@MainActor
enum LocationPickerPreview {

    static func viewModel(
        authorization: LocationAuthorization,
        isOnline: Bool,
        location: PrayerLocation = .automatic
    ) -> LocationPickerViewModel {
        let store = InMemorySettingsStore()
        let repository = SettingsStorePrayerSettingsRepository(store: store)
        let settings = PrayerSettingsViewModel(
            repository: repository,
            apply: ApplyPrayerSettingsUseCase(
                repository: repository,
                calculation: CalculationSettings(config: store.effectiveCalculationConfig(), settingsStore: store),
                reminders: ReminderPreferences(settingsStore: store),
                reloadScreens: {},
                refresher: Refresher()
            )
        )
        settings.select(location: location)

        return LocationPickerViewModel(
            settings: settings,
            locationService: Location(authorization: authorization),
            reachability: Reachability(isOnline: isOnline),
            resolver: Resolver(),
            cities: BundledOfflineCityRepository(),
            language: .english,
            locale: Locale(identifier: "en_EG")
        )
    }

    static func environment<Content: View>(_ content: Content, language: String = "en") -> some View {
        let store = InMemorySettingsStore()
        return content
            .themed(ThemeManager(settingsStore: store))
            .localized(
                LocalizationManager(
                    settingsStore: store,
                    numberFormatting: LocaleNumberFormattingService(),
                    timeFormatting: LocaleTimeFormattingService()
                )
            )
            .environment(\.locale, Locale(identifier: language))
            .environment(\.layoutDirection, language == "ar" ? .rightToLeft : .leftToRight)
    }

    private final class Refresher: PrayerTimesRefreshing {
        func refresh() async {}
    }

    private final class Location: LocationService {
        let authorization: LocationAuthorization
        init(authorization: LocationAuthorization) { self.authorization = authorization }
        func requestWhenInUseAuthorization() async -> LocationAuthorization { authorization }
        func currentCoordinates() async throws -> Coordinates { .makkah }
    }

    private final class Reachability: NetworkReachability {
        let isOnline: Bool
        init(isOnline: Bool) { self.isOnline = isOnline }
    }

    private struct Resolver: PlaceNameResolving {
        func placeName(for coordinates: Coordinates) async -> String? { nil }
    }
}

#Preview("Online, authorized: map") {
    NavigationStack {
        LocationPickerView(viewModel: LocationPickerPreview.viewModel(authorization: .authorized, isOnline: true))
    }
    .modifier(LocationPickerPreviewEnvironment())
}

#Preview("Denied, automatic: list with warning") {
    NavigationStack {
        LocationPickerView(viewModel: LocationPickerPreview.viewModel(authorization: .denied, isOnline: true))
    }
    .modifier(LocationPickerPreviewEnvironment())
}

#Preview("Offline, city picked") {
    let cairo = BundledOfflineCityRepository().city(id: OfflineCityIDs.cairo)
    let location: PrayerLocation = cairo.map {
        .manual(ManualPlace(coordinates: $0.coordinates, name: $0.nameEN, cityID: $0.id, timeZoneID: $0.timeZoneID))
    } ?? .automatic

    NavigationStack {
        LocationPickerView(
            viewModel: LocationPickerPreview.viewModel(authorization: .authorized, isOnline: false, location: location)
        )
    }
    .modifier(LocationPickerPreviewEnvironment())
}

#Preview("Arabic, not determined") {
    NavigationStack {
        LocationPickerView(viewModel: LocationPickerPreview.viewModel(authorization: .notDetermined, isOnline: false))
    }
    .modifier(LocationPickerPreviewEnvironment(language: "ar"))
}

private struct LocationPickerPreviewEnvironment: ViewModifier {
    var language = "en"

    func body(content: Content) -> some View {
        LocationPickerPreview.environment(content, language: language)
    }
}
#endif
