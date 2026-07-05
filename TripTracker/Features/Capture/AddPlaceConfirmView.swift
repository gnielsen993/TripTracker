//
//  AddPlaceConfirmView.swift
//  TripTracker
//
//  Step 2 of the Add Place flow: confirm name, select type, and save.
//
//  Duplicate warning is INLINE (not a system Alert) per CONTEXT.md.
//  Input validation: name must be 1–200 characters (ASVS L1 V5 / T-02-04-01).
//  "View existing" stub wired in Wave 4 (PlaceDetailView not yet created).
//

import SwiftUI
import SwiftData
import CoreLocation
import MapKit

struct AddPlaceConfirmView: View {
    let result: PlaceLookupResult
    @Bindable var viewModel: AddPlaceViewModel
    let onSave: () -> Void
    let onBack: () -> Void
    let onViewExisting: (SavedPlace) -> Void
    @Environment(\.theme) private var theme
    @Query private var allPlaces: [SavedPlace]
    @State private var placeName: String
    /// selectedType defaults to the POI-inferred type (placeType(forPOICategoryRaw:))
    /// so Zion pre-selects .park, a restaurant pre-selects .restaurant, etc.
    /// The user can still override by tapping a chip.
    @State private var selectedType: PlaceType
    @State private var showDuplicateWarning: Bool = false
    @State private var nearbyDuplicate: SavedPlace? = nil

    init(
        result: PlaceLookupResult,
        viewModel: AddPlaceViewModel,
        onSave: @escaping () -> Void,
        onBack: @escaping () -> Void,
        onViewExisting: @escaping (SavedPlace) -> Void = { _ in }
    ) {
        self.result = result
        self.viewModel = viewModel
        self.onSave = onSave
        self.onBack = onBack
        self.onViewExisting = onViewExisting
        _placeName = State(initialValue: result.name)
        // 08-04: Infer default type from POI category captured at search time.
        // placeType(forPOICategoryRaw:) is a pure mapping in MultiDaySetupView.swift.
        let inferredType = placeType(forPOICategoryRaw: result.poiCategoryRaw)
        _selectedType = State(initialValue: inferredType)
    }

    var body: some View {
        List {
            // Name field
            Section {
                TextField("Name", text: $placeName)
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textPrimary)
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.l,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.l,
                        trailing: theme.spacing.l
                    ))
            }

            // Locality / region (read-only, sourced from search result)
            if let locality = result.locality {
                Section {
                    let regionSuffix = result.region.map { ", \($0)" } ?? ""
                    Text("\(locality)\(regionSuffix)")
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.m,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.m,
                            trailing: theme.spacing.l
                        ))
                }
            }

            // Type picker — custom chips per D-15
            Section("Type") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: theme.spacing.s) {
                        ForEach(PlaceType.allCases, id: \.self) { type in
                            TypeConfirmChip(
                                type: type,
                                isSelected: selectedType == type,
                                theme: theme
                            ) { selectedType = type }
                        }
                    }
                    .padding(.horizontal, theme.spacing.m)
                    .padding(.vertical, theme.spacing.s)
                }
                .listRowBackground(theme.colors.surface)
                .listRowInsets(.init())
            }

            // Inline duplicate warning — NOT a system Alert (locked in CONTEXT.md)
            if let nearby = nearbyDuplicate, showDuplicateWarning {
                Section {
                    VStack(alignment: .leading, spacing: theme.spacing.s) {
                        Text("A place called \"\(nearby.name)\" is nearby. Save anyway?")
                            .font(theme.typography.callout)
                            .foregroundStyle(theme.colors.textPrimary)
                            .accessibilityAddTraits(.isStaticText)
                        HStack {
                            Button("Save anyway") {
                                Task { await performSave(skipDuplicateCheck: true) }
                            }
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.textPrimary)
                            Spacer()
                            Button("View existing") {
                                onViewExisting(nearby)
                            }
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.accent)
                        }
                    }
                    .padding(theme.spacing.m)
                    .background(theme.colors.warning.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                            .strokeBorder(theme.colors.warning, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.m,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.m,
                        trailing: theme.spacing.l
                    ))
                }
            }

            // Save button
            Section {
                Button {
                    Task { await performSave(skipDuplicateCheck: false) }
                } label: {
                    if viewModel.isSaving {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("Save Place")
                            .font(theme.typography.headline)
                            .foregroundStyle(theme.colors.background)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, theme.spacing.l)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                        .fill(
                            placeName.trimmingCharacters(in: .whitespaces).isEmpty
                                ? theme.colors.border
                                : theme.colors.accent
                        )
                )
                .disabled(
                    placeName.trimmingCharacters(in: .whitespaces).isEmpty || viewModel.isSaving
                )
                .listRowBackground(theme.colors.surface)
                .listRowInsets(EdgeInsets(
                    top: theme.spacing.l,
                    leading: theme.spacing.l,
                    bottom: theme.spacing.l,
                    trailing: theme.spacing.l
                ))
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.colors.background)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { onBack() } label: {
                    Image(systemName: "chevron.left")
                }
                .tint(theme.colors.accent)
            }
        }
    }

    /// Validates, duplicate-checks, and saves the place.
    ///
    /// T-02-04-01 (ASVS L1 V5): name must be 1–200 characters.
    private func performSave(skipDuplicateCheck: Bool) async {
        guard let lat = result.latitude, let lon = result.longitude else { return }
        let name = placeName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name.count <= 200 else { return }

        if !skipDuplicateCheck {
            let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            if let duplicate = viewModel.checkForDuplicate(coordinate: coord, in: allPlaces) {
                nearbyDuplicate = duplicate
                showDuplicateWarning = true
                return
            }
        }

        // Guard onSave() on the return value — if save() returns false (nil context or
        // validation failure) the sheet must not dismiss with no data persisted (WR-07).
        // 08-02: Thread placemark region/country hints into save() so RegionResolver can
        // resolve canonical stateCode/countryCode without a reverse-geocode round-trip when
        // administrativeArea is already available from the MKLocalSearch result.
        let saved = await viewModel.save(
            name: name,
            type: selectedType,
            latitude: lat,
            longitude: lon,
            // WR-08: display fields threaded through so the Region header can key
            // off place.region for manually captured places.
            locality: result.locality,
            administrativeArea: result.region,
            country: result.country,
            // CR-01: pass the ISO alpha-2 code — result.country is the localized
            // display NAME ("United States") and would corrupt SavedPlace.countryCode.
            isoCountryCode: result.isoCountryCode
        )
        if saved { onSave() }
    }
}

// MARK: - Private Components

private struct TypeConfirmChip: View {
    let type: PlaceType
    let isSelected: Bool
    let theme: Theme
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: theme.spacing.xs) {
                Image(systemName: type.symbolName)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(isSelected ? theme.colors.accent : theme.colors.textTertiary)
                Text(type.displayName)
                    .font(theme.typography.caption)
                    .foregroundStyle(isSelected ? theme.colors.textPrimary : theme.colors.textSecondary)
            }
            .padding(.vertical, theme.spacing.s)
            .padding(.horizontal, theme.spacing.m)
            .background(
                RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                    .fill(isSelected ? theme.colors.accentMuted : theme.colors.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                            .strokeBorder(
                                isSelected ? theme.colors.accent : theme.colors.border,
                                lineWidth: isSelected ? 1.5 : 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(type.displayName) type, \(isSelected ? "selected" : "not selected")")
    }
}
