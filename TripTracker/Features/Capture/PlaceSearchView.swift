//
//  PlaceSearchView.swift
//  TripTracker
//
//  Step 1 of the Add Place flow: search for a place by name/address or
//  use current GPS location.
//
//  MKLocalSearch is driven by AddPlaceViewModel.search(query:).
//  GPS location uses CLLocationUpdate.liveUpdates() (whenInUse, breaks on
//  first fix) — never CLLocationManager, never always-on (SETT-05).
//

import SwiftUI
import MapKit
import CoreLocation

struct PlaceSearchView: View {
    @Bindable var viewModel: AddPlaceViewModel
    let onSelect: (PlaceLookupResult) -> Void
    @Environment(\.theme) private var theme
    @State private var searchText: String = ""
    @State private var isFetchingLocation: Bool = false

    var body: some View {
        List {
            // First row: Use Current Location (D-03 — always present)
            Section {
                Button {
                    Task { await fetchCurrentLocation() }
                } label: {
                    HStack(spacing: theme.spacing.m) {
                        Image(systemName: "arrow.location.fill")
                            .foregroundStyle(theme.colors.accent)
                        Text("Use Current Location")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.accent)
                        Spacer()
                        if isFetchingLocation {
                            ProgressView().scaleEffect(0.8)
                        }
                    }
                }
                .listRowBackground(theme.colors.surface)
                .listRowInsets(EdgeInsets(
                    top: theme.spacing.l,
                    leading: theme.spacing.l,
                    bottom: theme.spacing.l,
                    trailing: theme.spacing.l
                ))
                .disabled(isFetchingLocation)
            }

            // Search results
            if !viewModel.searchResults.isEmpty {
                Section {
                    ForEach(viewModel.searchResults, id: \.name) { result in
                        Button {
                            onSelect(result)
                        } label: {
                            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                                Text(result.name)
                                    .font(theme.typography.body)
                                    .foregroundStyle(theme.colors.textPrimary)
                                if let locality = result.locality {
                                    let regionSuffix = result.region.map { ", \($0)" } ?? ""
                                    Text("\(locality)\(regionSuffix)")
                                        .font(theme.typography.caption)
                                        .foregroundStyle(theme.colors.textSecondary)
                                }
                            }
                        }
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))
                    }
                }
            } else if !searchText.isEmpty && !viewModel.isSearching {
                Section {
                    Text("No results — try a different name or address")
                        .font(theme.typography.body)
                        .foregroundStyle(theme.colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .listRowBackground(theme.colors.surface)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.colors.background)
        .searchable(
            text: $searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search for a place or address"
        )
        .onSubmit(of: .search) {
            Task { await viewModel.search(query: searchText) }
        }
        .onChange(of: searchText) { _, newValue in
            Task { await viewModel.search(query: newValue) }
        }
        .overlay {
            if viewModel.isSearching {
                ProgressView()
                    .scaleEffect(1.2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(theme.colors.surface.opacity(0.5))
            }
        }
    }

    /// Fetches the user's current GPS location using CLLocationUpdate.liveUpdates().
    /// Breaks on first fix — never runs in background (SETT-05 / T-02-04-02).
    /// Triggers NSLocationWhenInUseUsageDescription permission on first call.
    private func fetchCurrentLocation() async {
        isFetchingLocation = true
        defer { isFetchingLocation = false }
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if let location = update.location {
                    let result = PlaceLookupResult(
                        name: "Current Location",
                        latitude: location.coordinate.latitude,
                        longitude: location.coordinate.longitude,
                        locality: nil,
                        region: nil,
                        country: nil
                    )
                    onSelect(result)
                    break
                }
            }
        } catch {
            // Permission denied or location unavailable — button stays available for retry.
        }
    }
}
