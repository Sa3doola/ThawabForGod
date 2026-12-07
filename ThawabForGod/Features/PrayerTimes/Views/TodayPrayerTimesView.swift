//
//  TodayPrayerTimesView.swift
//  ThawabForGod
//

import SwiftUI

/// Today's six times and, when available, the two divisions of tonight.
struct TodayPrayerTimesView: View {
    let viewModel: TodayPrayerTimesViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: AppSpacing.xs) {
                    Text(l10n.dateString(viewModel.day, in: viewModel.timeZone))
                        .appFont(.title3, weight: .semibold)
                        .foregroundStyle(theme.textPrimary)

                    Text(HijriDateLabel.text(for: viewModel.hijriDate, l10n: l10n))
                        .appFont(.subheadline)
                        .foregroundStyle(theme.textSecondary)

                    if let placeName = viewModel.placeName {
                        Text(placeName)
                            .appFont(.subheadline)
                            .foregroundStyle(theme.textSecondary)
                    }

                    if viewModel.timeZone.secondsFromGMT(for: viewModel.day)
                        != TimeZone.autoupdatingCurrent.secondsFromGMT(for: viewModel.day) {
                        Text(l10n.string(.placeTimeCaption, viewModel.placeName ?? viewModel.timeZone.identifier))
                            .appFont(.caption)
                            .foregroundStyle(theme.textSecondary)
                    }
                }
                .padding(.vertical, AppSpacing.xs)
            }

            content
        }
        .navigationTitle(l10n.string(.todayPrayerTimesTitle))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear { viewModel.load() }
        .alert(
            viewModel.explaining.map { l10n.string($0.labelKey) } ?? "",
            isPresented: Binding(
                get: { viewModel.explaining != nil },
                set: { if !$0 { viewModel.explaining = nil } }
            )
        ) {
            Button(l10n.string(.doneAction), role: .cancel) {}
        } message: {
            if let prayer = viewModel.explaining {
                Text(l10n.string(prayer.explanationKey))
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)

        case .ready(let schedule):
            Section {
                ForEach(schedule.times) { time in
                    TodayPrayerRow(viewModel: viewModel, time: time)
                }
            }

            if let night = schedule.night {
                Section(l10n.string(.nightSectionTitle)) {
                    nightRow(.middleOfNightLabel, night.middleOfNight)
                    nightRow(.lastThirdOfNightLabel, night.lastThirdOfNight)
                }
            } else {
                Section(l10n.string(.nightSectionTitle)) {
                    Text(l10n.string(.nightUnavailableNote))
                        .appFont(.callout)
                        .foregroundStyle(theme.textSecondary)
                }
            }

        case .unavailable:
            Text(l10n.string(.prayerTimesUnavailable))
                .appFont(.callout)
                .foregroundStyle(theme.textSecondary)
        }
    }

    private func nightRow(_ key: L10nKey, _ date: Date) -> some View {
        HStack {
            Text(l10n.string(key))
                .appFont(.body)
                .foregroundStyle(theme.textPrimary)
            Spacer(minLength: AppSpacing.sm)
            Text(l10n.timeString(date, in: viewModel.timeZone))
                .appFont(.body)
                .foregroundStyle(theme.textSecondary)
                .monospacedDigit()
        }
    }
}

private struct TodayPrayerRow: View {
    let viewModel: TodayPrayerTimesViewModel
    let time: PrayerTime

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            Circle()
                .fill(dotColor)
                .frame(width: viewModel.standing(of: time) == .next ? 12 : 9,
                       height: viewModel.standing(of: time) == .next ? 12 : 9)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(l10n.string(time.prayer.labelKey))
                .appFont(.body)
                .foregroundStyle(theme.textPrimary)

            Button {
                viewModel.explaining = time.prayer
            } label: {
                Image(systemName: "info.circle")
                    .foregroundStyle(theme.textSecondary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(l10n.string(.aboutThisPrayerAction))

            Spacer(minLength: AppSpacing.sm)

            VStack(alignment: .trailing, spacing: AppSpacing.xxs) {
                Text(l10n.timeString(time.date, in: viewModel.timeZone))
                    .appFont(.body)
                    .foregroundStyle(theme.textPrimary)
                    .monospacedDigit()

                if let remaining = viewModel.remaining(until: time) {
                    Text(l10n.string(.inTimeLabel, l10n.countdownString(remaining)))
                        .appFont(.caption)
                        .foregroundStyle(theme.textSecondary)
                        .monospacedDigit()
                }
            }

            if let isReminding = viewModel.isReminding(time.prayer) {
                Image(systemName: isReminding ? "bell" : "bell.slash")
                    .appFont(.footnote)
                    .foregroundStyle(isReminding ? theme.accent : theme.separator)
                    .accessibilityLabel(l10n.string(isReminding ? .reminderOnLabel : .reminderOffLabel))
            }
        }
    }

    private var dotColor: Color {
        switch viewModel.standing(of: time) {
        case .next: theme.accent
        case .passed: theme.textSecondary.opacity(0.5)
        case .upcoming: theme.separator
        }
    }
}
