//
//  MapLocationPicker.swift
//  ThawabForGod
//

import MapKit
import SwiftUI

/// Choose a place by tapping the map, or follow the device (PLAN §3.2, T11).
///
/// Offered only with location access and a network (`LocationPickerViewModel.Mode.map`): tiles
/// come from a server, and "Use current location" needs a fix. MapKit is confined to this file,
/// the way CoreLocation is confined to `Core/Location/Data`; everything it hands back is converted
/// to `Coordinates` here.
///
/// A tap puts a pin down and asks the resolver for the city and its zone. The pick is in the draft
/// from the moment of the tap; the caption under the map says what it resolved to.
struct MapLocationPicker: View {
    let viewModel: LocationPickerViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    /// One-time seed: centred on the draft's pick if there is one, on the reader otherwise. After
    /// that the camera is the reader's to move.
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)

    var body: some View {
        VStack(spacing: 0) {
            MapReader { proxy in
                Map(position: $position) {
                    UserAnnotation()

                    if let place = viewModel.pickedPlace {
                        Marker(place.name ?? "", coordinate: place.coordinates.mapCoordinate)
                            .tint(theme.accent)
                    }
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }
                .onTapGesture { point in
                    guard let coordinate = proxy.convert(point, from: .local) else { return }
                    Task { await viewModel.pick(Coordinates(coordinate)) }
                }
                .accessibilityLabel(Text(l10n.string(.pickOnMap)))
            }

            MapLocationFooter(viewModel: viewModel)
        }
        .onAppear {
            if let place = viewModel.pickedPlace {
                position = .region(
                    MKCoordinateRegion(
                        center: place.coordinates.mapCoordinate,
                        latitudinalMeters: 50_000,
                        longitudinalMeters: 50_000
                    )
                )
            }
        }
    }
}

/// Status, the current choice, and "Use current location", under the map.
private struct MapLocationFooter: View {
    let viewModel: LocationPickerViewModel

    @Environment(LocalizationManager.self) private var l10n
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            LocationPermissionStatusRow(authorization: viewModel.authorization)

            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "mappin.and.ellipse")
                    .foregroundStyle(theme.accent)
                    .accessibilityHidden(true)

                if viewModel.isResolving {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Text(caption)
                        .appFont(.body)
                        .foregroundStyle(theme.textPrimary)
                }
            }

            Button {
                viewModel.useCurrentLocation()
            } label: {
                Label(l10n.string(.useCurrentLocation), systemImage: "location.fill")
            }
            .disabled(viewModel.location == .automatic)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.lg)
        .background(theme.surface)
    }

    /// What the draft holds: the pick's name, its coordinates where nothing named it, or the
    /// automatic choice.
    private var caption: String {
        switch viewModel.location {
        case .automatic:
            l10n.string(.useCurrentLocation)
        case .manual(let place):
            place.name ?? coordinateText(place.coordinates)
        }
    }

    private func coordinateText(_ coordinates: Coordinates) -> String {
        "\(l10n.string(coordinates.latitude, fractionDigits: 3)), \(l10n.string(coordinates.longitude, fractionDigits: 3))"
    }
}

// MARK: - MapKit to domain

private extension Coordinates {
    init(_ coordinate: CLLocationCoordinate2D) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    var mapCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
