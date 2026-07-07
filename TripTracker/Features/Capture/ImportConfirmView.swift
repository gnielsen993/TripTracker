//
//  ImportConfirmView.swift
//  TripTracker
//
//  Import confirmation sheet for URL-imported places.
//
//  Flow:
//    1. Sheet appears immediately with a loading indicator (D-01, D-03)
//    2. .task { } runs URLExtractionService pipeline — name + confidence filled in
//    3. User corrects name/type if needed (D-05, D-13 editable-by-default for low confidence)
//    4. Duplicate check runs on Save tap (IMPORT-07)
//    5. Only the Save button invokes viewModel.save() — no auto-save from .task (IMPORT-04)
//
//  Security (T-04-02-SILENT):
//    No save path runs from .task — save requires an explicit user tap.
//    ImportConfirmViewTests proves this constraint at the ViewModel layer.
//

import SwiftUI
import SwiftData
import CoreLocation
import MapKit

struct ImportConfirmView: View {
    let sourceURL: URL
    @Bindable var viewModel: AddPlaceViewModel
    let onDismiss: () -> Void
    let extractionService: URLExtractionService

    @Environment(\.theme) private var theme
    @Query private var allPlaces: [SavedPlace]

    @State private var candidate: ImportedPlaceCandidate? = nil
    @State private var isExtracting: Bool = true
    @State private var extractionFailed: Bool = false
    @State private var placeName: String = ""
    @State private var selectedType: PlaceType = .activity
    @State private var selectedCoordinate: CLLocationCoordinate2D? = nil
    @State private var showDuplicateWarning: Bool = false
    @State private var nearbyDuplicate: SavedPlace? = nil
    @State private var showReSearch: Bool = false
    // WR-16: placemark hints retained from a re-search result so save() can resolve
    // canonical codes without a reverse-geocode round trip, and the display fields
    // persist (mirrors AddPlaceConfirmView). nil until the user re-searches.
    @State private var resolvedLocality: String? = nil
    @State private var resolvedRegion: String? = nil
    @State private var resolvedCountry: String? = nil
    @State private var resolvedISOCountryCode: String? = nil

    // MARK: - Init

    init(
        sourceURL: URL,
        viewModel: AddPlaceViewModel,
        onDismiss: @escaping () -> Void,
        extractionService: URLExtractionService = URLExtractionService()
    ) {
        self.sourceURL = sourceURL
        self.viewModel = viewModel
        self.onDismiss = onDismiss
        self.extractionService = extractionService
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                List {
                    // Source domain header (read-only)
                    sourceSection

                    // Place name field + confidence pill
                    nameSection

                    // Extraction failure fallback (D-04)
                    if extractionFailed {
                        failureSection
                    }

                    // Map preview (when coordinate is available)
                    if let coord = selectedCoordinate {
                        mapPreviewSection(coord: coord)
                    }

                    // Type picker
                    typeSelectorSection

                    // Inline duplicate warning
                    if let nearby = nearbyDuplicate, showDuplicateWarning {
                        duplicateWarningSection(nearby: nearby)
                    }

                    // Save button
                    saveButtonSection
                }
                .scrollContentBackground(.hidden)
                .background(theme.colors.background)

                // Loading overlay while extracting (D-01, D-03)
                if isExtracting {
                    extractingOverlay
                }
            }
            .navigationTitle("Import Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onDismiss() }
                        .tint(theme.colors.accent)
                }
            }
            .sheet(isPresented: $showReSearch) {
                NavigationStack {
                    PlaceSearchView(viewModel: viewModel) { result in
                        // Update name and coordinate from re-search result
                        placeName = result.name
                        if let lat = result.latitude, let lon = result.longitude {
                            selectedCoordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
                            // WR-16: the coordinate changed — a duplicate warning for the
                            // OLD location is stale and must not remain on screen.
                            nearbyDuplicate = nil
                            showDuplicateWarning = false
                        }
                        // WR-16: apply the same POI → PlaceType inference as
                        // AddPlaceConfirmView so picking "Zion National Park" pre-selects
                        // .park instead of staying at the .activity default.
                        selectedType = placeType(forPOICategoryRaw: result.poiCategoryRaw)
                        // WR-16: retain placemark hints for save() — previously discarded,
                        // forcing a reverse-geocode network round trip for data the
                        // selected result already carried.
                        resolvedLocality = result.locality
                        resolvedRegion = result.region
                        resolvedCountry = result.country
                        resolvedISOCountryCode = result.isoCountryCode
                        showReSearch = false
                    }
                    .navigationTitle("Search for a Place")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showReSearch = false }
                                .tint(theme.colors.accent)
                        }
                    }
                }
            }
        }
        // IMPORT-04: .task extracts the candidate but NEVER saves.
        .task {
            do {
                let result = try await extractionService.extractPlace(from: sourceURL)
                candidate = result
                placeName = result.name
                selectedCoordinate = result.coordinate
            } catch {
                // D-04: Extraction failure falls through to manual entry.
                extractionFailed = true
            }
            isExtracting = false
        }
    }

    // MARK: - Sections

    private var sourceSection: some View {
        Section {
            HStack(spacing: theme.spacing.s) {
                Image(systemName: "link")
                    .foregroundStyle(theme.colors.textSecondary)
                    .font(theme.typography.caption)
                Text(sourceURL.host ?? sourceURL.absoluteString)
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .lineLimit(1)
            }
            .padding(.vertical, theme.spacing.xs)
            .listRowBackground(theme.colors.surface)
            .listRowInsets(EdgeInsets(
                top: theme.spacing.m,
                leading: theme.spacing.l,
                bottom: theme.spacing.m,
                trailing: theme.spacing.l
            ))
        }
    }

    private var nameSection: some View {
        Section {
            VStack(alignment: .leading, spacing: theme.spacing.s) {
                // D-13: Low confidence and no-candidate → always editable TextField
                // High/medium → TextField (always editable in import context for clarity)
                TextField(
                    candidate?.confidence == .low || candidate == nil
                        ? "Verify or search for the correct place"
                        : "Place name",
                    text: $placeName
                )
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary)

                // Confidence pill (D-12) — only shown when we have a result
                if let confidence = candidate?.confidence {
                    confidencePill(confidence)
                }

                // Re-search affordance (D-05)
                Button {
                    showReSearch = true
                } label: {
                    HStack(spacing: theme.spacing.xs) {
                        Image(systemName: "magnifyingglass")
                            .font(theme.typography.caption)
                        Text("Search for a different place")
                            .font(theme.typography.caption)
                    }
                    .foregroundStyle(theme.colors.accent)
                }
                .padding(.top, theme.spacing.xs)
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

    private var failureSection: some View {
        Section {
            HStack(spacing: theme.spacing.s) {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(theme.colors.warning)
                Text("Couldn't extract a place from this URL — enter manually below.")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }
            .listRowBackground(theme.colors.surface.opacity(0.6))
            .listRowInsets(EdgeInsets(
                top: theme.spacing.m,
                leading: theme.spacing.l,
                bottom: theme.spacing.m,
                trailing: theme.spacing.l
            ))
        }
    }

    private func mapPreviewSection(coord: CLLocationCoordinate2D) -> some View {
        Section {
            Map(initialPosition: .region(MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
            ))) {
                Marker(placeName.isEmpty ? "Place" : placeName, coordinate: coord)
            }
            .frame(height: 160)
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

    private var typeSelectorSection: some View {
        Section("Type") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: theme.spacing.s) {
                    ForEach(PlaceType.allCases, id: \.self) { type in
                        ImportTypeChip(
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
    }

    private func duplicateWarningSection(nearby: SavedPlace) -> some View {
        Section {
            VStack(alignment: .leading, spacing: theme.spacing.s) {
                Text("A place called \"\(nearby.name)\" is nearby. Save anyway?")
                    .font(theme.typography.callout)
                    .foregroundStyle(theme.colors.textPrimary)
                    .accessibilityAddTraits(.isStaticText)
                Button("Save anyway") {
                    Task { await performSave(skipDuplicateCheck: true) }
                }
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.textPrimary)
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

    private var saveButtonSection: some View {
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
                        isSaveDisabled
                            ? theme.colors.border
                            : theme.colors.accent
                    )
            )
            .disabled(isSaveDisabled)
            .listRowBackground(theme.colors.surface)
            .listRowInsets(EdgeInsets(
                top: theme.spacing.l,
                leading: theme.spacing.l,
                bottom: theme.spacing.l,
                trailing: theme.spacing.l
            ))
        }
    }

    private var extractingOverlay: some View {
        VStack(spacing: theme.spacing.m) {
            ProgressView()
                .scaleEffect(1.2)
            Text("Extracting place…")
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.colors.surface.opacity(0.7))
    }

    // MARK: - Confidence Pill (D-12)

    @ViewBuilder
    private func confidencePill(_ confidence: ImportConfidence) -> some View {
        Text(confidence.localizedLabel)
            .font(theme.typography.caption)
            .foregroundStyle(confidenceTextColor(confidence))
            .padding(.horizontal, theme.spacing.m)
            .padding(.vertical, theme.spacing.xs)
            .background(
                Capsule()
                    .fill(confidenceBackgroundColor(confidence))
            )
    }

    private func confidenceTextColor(_ confidence: ImportConfidence) -> Color {
        switch confidence {
        case .high:   return theme.colors.success
        case .medium: return theme.colors.warning
        case .low:    return theme.colors.danger
        }
    }

    private func confidenceBackgroundColor(_ confidence: ImportConfidence) -> Color {
        switch confidence {
        case .high:   return theme.colors.success.opacity(0.15)
        case .medium: return theme.colors.warning.opacity(0.15)
        case .low:    return theme.colors.danger.opacity(0.15)
        }
    }

    // MARK: - Helpers

    private var isSaveDisabled: Bool {
        placeName.trimmingCharacters(in: .whitespaces).isEmpty
            || viewModel.isSaving
            || isExtracting
    }

    /// Maps source URL host to PlaceSourceKind (Research Open Question 4).
    private func inferSourceKind(from url: URL) -> PlaceSourceKind {
        let host = url.host?.lowercased() ?? ""
        if host.contains("tiktok")    { return .tiktok }
        if host.contains("instagram") { return .instagram }
        if host.contains("youtube") || host.contains("youtu.be") { return .youtube }
        return .url
    }

    /// Validates, duplicate-checks, and saves the place via the Save button (IMPORT-04).
    ///
    /// T-02-02-01 (ASVS L1 V5): name must be 1–200 characters.
    /// IMPORT-07: duplicate detection fires before save when within 500m threshold.
    private func performSave(skipDuplicateCheck: Bool) async {
        let name = placeName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, name.count <= 200 else { return }
        guard let coord = selectedCoordinate else { return }

        if !skipDuplicateCheck {
            if let duplicate = viewModel.checkForDuplicate(coordinate: coord, in: allPlaces) {
                nearbyDuplicate = duplicate
                showDuplicateWarning = true
                return
            }
        }

        // 08-02 / WR-16: URL extraction itself yields no placemark hints, but a
        // re-search does — pass the retained hints (nil when the user never
        // re-searched, in which case RegionResolver falls back to reverse-geocode).
        let saved = await viewModel.save(
            name: name,
            type: selectedType,
            latitude: coord.latitude,
            longitude: coord.longitude,
            sourceURL: sourceURL,
            sourceKind: inferSourceKind(from: sourceURL),
            locality: resolvedLocality,
            administrativeArea: resolvedRegion,
            country: resolvedCountry,
            isoCountryCode: resolvedISOCountryCode
        )
        if saved { onDismiss() }
    }
}

// MARK: - Private Components

private struct ImportTypeChip: View {
    let type: PlaceType
    let isSelected: Bool
    let theme: Theme
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: theme.spacing.xs) {
                Image(systemName: type.symbolName)
                    .font(theme.typography.caption)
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
