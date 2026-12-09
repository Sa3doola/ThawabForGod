//
//  PrayerSettingsSheet.swift
//  ThawabForGod
//

import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Edits one draft. Permission actions change system state; all prayer choices wait for Done.
struct PrayerSettingsSheet: View {
    @State private var viewModel: PrayerSettingsViewModel
    @State private var locationPicker: LocationPickerViewModel
    let notificationService: any NotificationService

    init(
        viewModel: PrayerSettingsViewModel,
        locationPicker: LocationPickerViewModel,
        notificationService: any NotificationService
    ) {
        _viewModel = State(initialValue: viewModel)
        _locationPicker = State(initialValue: locationPicker)
        self.notificationService = notificationService
    }

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    @State private var notificationAuthorization: NotificationAuthorization?
    @State private var isApplying = false

    var body: some View {
        NavigationStack {
            Form {
                locationSection
                calculationSection
                adjustmentSection
                notificationSection
                restoreSection
            }
            .formStyle(.grouped)
            .navigationTitle(l10n.string(.prayerSettingsTitle))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(l10n.string(.cancelAction)) {
                        viewModel.dismiss()
                        dismiss()
                    }
                    .disabled(isApplying)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(l10n.string(.doneAction)) { finishDone() }
                        .disabled(isApplying)
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 480, idealWidth: 560, minHeight: 550, idealHeight: 680)
        #endif
        .interactiveDismissDisabled(isApplying)
        .onDisappear { viewModel.dismiss() }
        .task { await revalidate() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await revalidate() } }
        }
        .confirmationDialog(
            l10n.string(.prayerSettingsRestoreConfirm),
            isPresented: $viewModel.isConfirmingRestore,
            titleVisibility: .visible
        ) {
            Button(l10n.string(.prayerSettingsRestore), role: .destructive) {
                finishRestore()
            }
        }
    }

    private var locationSection: some View {
        Section(l10n.string(.prayerSettingsLocationSection)) {
            LocationPermissionStatusRow(authorization: locationPicker.authorization)
            if locationPicker.showsDeniedWarning {
                Label(l10n.string(.locationDeniedAutomaticWarning), systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(theme.warning)
            }
            NavigationLink {
                LocationPickerView(viewModel: locationPicker)
            } label: {
                LabeledContent(l10n.string(.prayerSettingsPlaceLabel)) {
                    Text(locationName)
                        .foregroundStyle(theme.textSecondary)
                }
            }
        }
    }

    private var locationName: String {
        switch viewModel.draft.location {
        case .automatic: l10n.string(.prayerSettingsCurrentLocation)
        case .manual(let place): place.name ?? l10n.string(.prayerSettingsPinnedLocation)
        }
    }

    private var calculationSection: some View {
        Section(l10n.string(.prayerSettingsCalculationSection)) {
            Picker(l10n.string(.methodLabel), selection: methodBinding) {
                ForEach(PrayerCalculationMethod.allCases) { method in
                    Text(l10n.string(method.labelKey)).tag(method)
                }
            }
            Picker(l10n.string(.asrMethodLabel), selection: madhabBinding) {
                ForEach(AsrMadhab.allCases) { madhab in
                    Text(l10n.string(madhab.labelKey)).tag(madhab)
                }
            }
        }
    }

    private var adjustmentSection: some View {
        let schedule = viewModel.previewSchedule
        return Section(l10n.string(.adjustmentsSection)) {
            ForEach(PrayerTimeAdjustments.adjustable) { prayer in
                AdjustmentRow(
                    prayer: prayer,
                    minutes: adjustmentBinding(for: prayer),
                    previewTime: schedule?.time(for: prayer),
                    timeZone: previewTimeZone
                )
            }
        }
    }

    private var previewTimeZone: TimeZone {
        switch viewModel.draft.location {
        case .automatic: .autoupdatingCurrent
        case .manual(let place): place.timeZone ?? .autoupdatingCurrent
        }
    }

    private var notificationSection: some View {
        Section(l10n.string(.notificationsSection)) {
            switch notificationAuthorization {
            case .authorized:
                Label(l10n.string(.notificationsOn), systemImage: "bell.fill")
                    .foregroundStyle(theme.textSecondary)
                ForEach(PrayerTimeAdjustments.adjustable) { prayer in
                    Toggle(l10n.string(prayer.labelKey), isOn: reminderBinding(for: prayer))
                }
            case .denied:
                Label(l10n.string(.notificationsOff), systemImage: "bell.slash")
                    .foregroundStyle(theme.textSecondary)
                Button(l10n.string(.openSystemSettings)) {
                    if let url = notificationSettingsURL { openURL(url) }
                }
            case .notDetermined:
                Label(l10n.string(.notificationsOff), systemImage: "bell.slash")
                    .foregroundStyle(theme.textSecondary)
                Button(l10n.string(.allowNotifications)) {
                    Task { notificationAuthorization = await notificationService.requestAuthorization() }
                }
            case nil:
                ProgressView()
            }
        }
    }

    private var restoreSection: some View {
        Section {
            Button(role: .destructive) {
                viewModel.requestRestore()
            } label: {
                Text(l10n.string(.prayerSettingsRestore))
                    .foregroundStyle(theme.danger)
            }
            .disabled(isApplying)
        }
    }

    private var notificationSettingsURL: URL? {
        #if os(iOS)
        URL(string: UIApplication.openNotificationSettingsURLString)
        #else
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        #endif
    }

    private var methodBinding: Binding<PrayerCalculationMethod> {
        Binding(get: { viewModel.draft.calculation.method }, set: { viewModel.select(method: $0) })
    }

    private var madhabBinding: Binding<AsrMadhab> {
        Binding(get: { viewModel.draft.calculation.madhab }, set: { viewModel.select(madhab: $0) })
    }

    private func adjustmentBinding(for prayer: Prayer) -> Binding<Int> {
        Binding(
            get: { viewModel.draft.calculation.adjustments.minutes(for: prayer) },
            set: { viewModel.setAdjustment($0, for: prayer) }
        )
    }

    private func reminderBinding(for prayer: Prayer) -> Binding<Bool> {
        Binding(
            get: { viewModel.draft.reminders.contains(prayer) },
            set: { viewModel.setReminder($0, for: prayer) }
        )
    }

    private func revalidate() async {
        locationPicker.revalidate()
        notificationAuthorization = await notificationService.authorizationStatus()
    }

    private func finishDone() {
        guard !isApplying else { return }
        isApplying = true
        _ = viewModel.requestDone()
        dismiss()
    }

    private func finishRestore() {
        guard !isApplying else { return }
        isApplying = true
        _ = viewModel.confirmRestore()
        dismiss()
    }
}

private struct AdjustmentRow: View {
    let prayer: Prayer
    @Binding var minutes: Int
    let previewTime: Date?
    let timeZone: TimeZone

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        Stepper(value: $minutes, in: PrayerTimeAdjustments.range, step: 1) {
            VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                Text(l10n.string(prayer.labelKey))
                HStack(spacing: AppSpacing.sm) {
                    Text(l10n.string(.adjustmentMinutes, l10n.string(minutes)))
                    if let previewTime {
                        Text(l10n.timeString(previewTime, in: timeZone))
                            .monospacedDigit()
                    }
                }
                .appFont(.caption)
                .foregroundStyle(theme.textSecondary)
            }
        }
    }
}

#if DEBUG
@MainActor
private enum PrayerSettingsSheetPreview {
    static func view(
        location: LocationAuthorization,
        notifications: NotificationAuthorization,
        arabic: Bool = false
    ) -> some View {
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
            ),
            todaysSchedule: { draft in
                let day = Calendar.gregorian(in: .gmt).date(from: DateComponents(year: 2026, month: 6, day: 15))!
                let hours: [(Prayer, Int)] = [
                    (.fajr, 5), (.sunrise, 6), (.dhuhr, 12),
                    (.asr, 15), (.maghrib, 18), (.isha, 20)
                ]
                return PrayerSchedule(day: day, times: hours.map { prayer, hour in
                    PrayerTime(
                        prayer: prayer,
                        date: day.addingTimeInterval(TimeInterval(hour * 60 + draft.calculation.adjustments.minutes(for: prayer)) * 60)
                    )
                })
            }
        )
        settings.setAdjustment(2, for: .asr)
        let picker = LocationPickerViewModel(
            settings: settings,
            locationService: Location(authorization: location),
            reachability: Reachability(),
            resolver: Resolver(),
            cities: BundledOfflineCityRepository(),
            language: arabic ? .arabic : .english
        )
        let l10n = LocalizationManager(
            settingsStore: store,
            numberFormatting: LocaleNumberFormattingService(),
            timeFormatting: LocaleTimeFormattingService(),
            language: arabic ? .arabic : .english
        )
        if arabic { l10n.select(numberSystem: .arabicIndic) }

        return PrayerSettingsSheet(
            viewModel: settings,
            locationPicker: picker,
            notificationService: Notifications(status: notifications)
        )
        .themed(ThemeManager(settingsStore: store))
        .localized(l10n)
        .environment(\.locale, Locale(identifier: arabic ? "ar" : "en"))
        .environment(\.layoutDirection, arabic ? .rightToLeft : .leftToRight)
    }

    private final class Refresher: PrayerTimesRefreshing {
        func refresh() async {}
    }

    private final class Location: LocationService {
        let authorization: LocationAuthorization
        init(authorization: LocationAuthorization) { self.authorization = authorization }
        func currentCoordinates() async throws -> Coordinates { .makkah }
        func requestWhenInUseAuthorization() async -> LocationAuthorization { authorization }
    }

    private final class Reachability: NetworkReachability {
        let isOnline = true
    }

    private struct Resolver: PlaceNameResolving {
        func placeName(for coordinates: Coordinates) async -> String? { nil }
    }

    private final class Notifications: NotificationService {
        let status: NotificationAuthorization
        init(status: NotificationAuthorization) { self.status = status }
        func authorizationStatus() async -> NotificationAuthorization { status }
        func requestAuthorization() async -> NotificationAuthorization { status }
        func refreshSchedule() async -> ReminderRefreshOutcome { .unchanged }
        func cancelAll() async {}
    }
}

#Preview("Location and reminders allowed") {
    PrayerSettingsSheetPreview.view(location: .authorized, notifications: .authorized)
}

#Preview("Permission not determined") {
    PrayerSettingsSheetPreview.view(location: .notDetermined, notifications: .notDetermined)
}

#Preview("Denied, Arabic-Indic digits") {
    PrayerSettingsSheetPreview.view(location: .denied, notifications: .denied, arabic: true)
}
#endif
