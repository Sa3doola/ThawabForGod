//
//  OfflineCityList.swift
//  ThawabForGod
//

import SwiftUI

/// The bundled cities, for a reader without location access or without a network (PLAN D5, T11).
///
/// Works with the radio off: the list is in the bundle and the search is in memory. Before
/// anything is typed it offers the region's largest cities; the picked one carries a checkmark.
struct OfflineCityList: View {
    @Bindable var viewModel: LocationPickerViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        List {
            Section {
                LocationPermissionStatusRow(authorization: viewModel.authorization)

                if viewModel.showsDeniedWarning {
                    Label {
                        Text(l10n.string(.locationDeniedAutomaticWarning))
                            .appFont(.footnote)
                            .foregroundStyle(theme.textPrimary)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(theme.warning)
                    }
                }

                if viewModel.authorization == .authorized {
                    Button {
                        viewModel.useCurrentLocation()
                    } label: {
                        Label(l10n.string(.useCurrentLocation), systemImage: "location.fill")
                    }
                    .disabled(viewModel.location == .automatic)
                } else if viewModel.authorization == .notDetermined {
                    Button {
                        Task { await viewModel.requestAuthorization() }
                    } label: {
                        Label(l10n.string(.useCurrentLocation), systemImage: "location")
                    }
                }
            } footer: {
                Text(l10n.string(.offlineCityHint))
            }

            Section(l10n.string(.chooseCity)) {
                ForEach(viewModel.cities) { city in
                    OfflineCityRow(
                        name: city.name(in: l10n.language),
                        isSelected: city.id == viewModel.selectedCityID
                    ) {
                        viewModel.select(city)
                    }
                }
            }
        }
        .searchable(text: $viewModel.query, prompt: Text(l10n.string(.searchCities)))
    }
}

/// One city. Takes the name and a flag rather than the city and the view model, so a row redraws
/// only when its own mark changes.
private struct OfflineCityRow: View {
    let name: String
    let isSelected: Bool
    let select: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: select) {
            HStack {
                Text(verbatim: name)
                    .appFont(.body)
                    .foregroundStyle(theme.textPrimary)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(theme.accent)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
