//
//  MultiDaySetupView.swift
//  TripTracker
//
//  Collects: region/start-location (MKLocalSearch), number of days (Stepper 2–14),
//  and must-include pins (multi-select list). CTA: "Build Multi-Day Trip".
//
//  On tap: resolve region's SavedPlace IDs + must-include IDs,
//  call DefaultPlannerEngine.generateMultiDayTrip, build DraftItinerary grouped
//  by day (dayNumber / dayLabel from ClusterEngine.dayLabel), present ItineraryDraftView.
//
//  ProgressView overlay shown if generation takes > 300 ms.
//  No auto-save — draft is transient until the user taps "Save Trip" (D-13).
//
//  UI-SPEC: chip horizontal padding theme.spacing.s; card insets theme.spacing.l.
//  PLAN-02, D-10, D-11, D-12.
//

import SwiftUI
import MapKit
import SwiftData
import CoreLocation

// MARK: - Pure Helper Functions (file-level, testable via @testable import)

/// Returns true when the user is actively typing (query differs from the just-resolved
/// location name), meaning search should fire. Returns false after selectLocation
/// writes back `locationQuery = resolvedLocationName`, preventing the re-search loop.
///
/// - Parameters:
///   - query: Current value of the location text field.
///   - resolvedName: The name that was last selected and written back to the field.
/// - Returns: true if MKLocalSearch should be triggered; false to suppress the re-search.
func shouldSearch(query: String, resolvedName: String) -> Bool {
    // An empty query never needs a search.
    guard !query.isEmpty else { return false }
    // If the query exactly equals the resolved name, this onChange fired because
    // selectLocation just wrote the name back — suppress the re-search.
    return query != resolvedName
}

/// Category → PlaceType lookup built from REAL SDK constants (WR-15).
///
/// Keys are `MKPointOfInterestCategory.<member>.rawValue` — referencing the SDK
/// constants means the compiler rejects phantom categories. The previous hand-typed
/// raw strings included many values that do not exist in any SDK
/// ("MKPOICategoryTrail", "MKPOICategoryViewpoint", "MKPOICategoryCoffeeShop", ...),
/// making several inference arms — including the entire .viewpoint case — unreachable.
private let poiCategoryPlaceTypes: [String: PlaceType] = [
    // Parks & nature
    MKPointOfInterestCategory.nationalPark.rawValue: .park,
    MKPointOfInterestCategory.nationalMonument.rawValue: .park,
    MKPointOfInterestCategory.park.rawValue: .park,
    MKPointOfInterestCategory.beach.rawValue: .park,
    // Hikes
    MKPointOfInterestCategory.hiking.rawValue: .hike,
    // Food & drink
    MKPointOfInterestCategory.restaurant.rawValue: .restaurant,
    MKPointOfInterestCategory.foodMarket.rawValue: .restaurant,
    MKPointOfInterestCategory.cafe.rawValue: .restaurant,
    MKPointOfInterestCategory.bakery.rawValue: .restaurant,
    MKPointOfInterestCategory.brewery.rawValue: .restaurant,
    MKPointOfInterestCategory.winery.rawValue: .restaurant,
    MKPointOfInterestCategory.distillery.rawValue: .restaurant,
    MKPointOfInterestCategory.nightlife.rawValue: .restaurant,
    // Lodging
    MKPointOfInterestCategory.hotel.rawValue: .lodging,
    MKPointOfInterestCategory.campground.rawValue: .lodging,
    MKPointOfInterestCategory.rvPark.rawValue: .lodging,
    // Viewpoints — .landmark is the SDK's scenic-landmark category; it makes
    // .viewpoint reachable (previously every viewpoint arm was a phantom string).
    MKPointOfInterestCategory.landmark.rawValue: .viewpoint,
    // Activities
    MKPointOfInterestCategory.amusementPark.rawValue: .activity,
    MKPointOfInterestCategory.theater.rawValue: .activity,
    MKPointOfInterestCategory.movieTheater.rawValue: .activity,
    MKPointOfInterestCategory.museum.rawValue: .activity,
    MKPointOfInterestCategory.stadium.rawValue: .activity,
    MKPointOfInterestCategory.aquarium.rawValue: .activity,
    MKPointOfInterestCategory.zoo.rawValue: .activity,
    MKPointOfInterestCategory.musicVenue.rawValue: .activity,
    MKPointOfInterestCategory.planetarium.rawValue: .activity,
    MKPointOfInterestCategory.fairground.rawValue: .activity,
    MKPointOfInterestCategory.castle.rawValue: .activity,
    MKPointOfInterestCategory.fortress.rawValue: .activity,
    MKPointOfInterestCategory.marina.rawValue: .activity,
    MKPointOfInterestCategory.kayaking.rawValue: .activity,
    MKPointOfInterestCategory.surfing.rawValue: .activity,
    MKPointOfInterestCategory.skiing.rawValue: .activity,
    MKPointOfInterestCategory.fishing.rawValue: .activity,
    MKPointOfInterestCategory.golf.rawValue: .activity,
    MKPointOfInterestCategory.rockClimbing.rawValue: .activity
]

/// Maps a raw MKPointOfInterestCategory description string to a PlaceType.
///
/// MKMapItem is not Sendable and cannot be stored, so the category is captured
/// as a raw string at search time and mapped here. The mapping covers common
/// categories; all others default to .other.
///
/// - Parameter raw: The raw string representation of the MKPointOfInterestCategory,
///   or nil if the map item had no POI category.
/// - Returns: The most appropriate PlaceType for that category.
func placeType(forPOICategoryRaw raw: String?) -> PlaceType {
    guard let raw else { return .other }
    // Exact lookup against compiler-verified SDK raw values (WR-15).
    if let mapped = poiCategoryPlaceTypes[raw] {
        return mapped
    }
    // Substring fallback for future SDK additions not yet in the table.
    if raw.contains("Park") && !raw.contains("Parking") && !raw.contains("RVPark") {
        return .park
    }
    if raw.contains("Restaurant") || raw.contains("Food") || raw.contains("Cafe") {
        return .restaurant
    }
    if raw.contains("Hotel") || raw.contains("Lodging") || raw.contains("Campground") {
        return .lodging
    }
    return .other
}

/// Filters a list of place names case-insensitively by a query string.
/// An empty query returns all names unchanged.
///
/// File-level free function so MultiDaySelectionTests can import and call it directly.
///
/// - Parameters:
///   - names: Array of place names to filter.
///   - query: The filter string (case-insensitive substring match).
/// - Returns: Names whose lowercased form contains the lowercased query.
func filterMustInclude(names: [String], query: String) -> [String] {
    guard !query.isEmpty else { return names }
    let lowerQuery = query.lowercased()
    return names.filter { $0.lowercased().contains(lowerQuery) }
}

// MARK: - ViewModel

@MainActor
@Observable
final class MultiDaySetupViewModel {
    var locationQuery: String = ""
    var resolvedOrigin: CLLocationCoordinate2D? = nil
    var resolvedLocationName: String = ""
    var numDays: Int = 3
    var selectedMustIncludeIDs: Set<UUID> = []
    /// WR-09: Sendable value-type results — MKMapItem is NOT Sendable and must never
    /// be stored in observable state (same rule AddPlaceViewModel documents).
    var searchResults: [PlaceLookupResult] = []
    var isSearching: Bool = false
    var isGenerating: Bool = false
    var showGeneratingOverlay: Bool = false
    var errorMessage: String? = nil
    var draft: DraftItinerary? = nil
    var showDraft: Bool = false
    /// Filter string for the must-include places list.
    var mustIncludeFilter: String = ""

    /// In-flight location search, cancelled before each new request (WR-09).
    @ObservationIgnored private var searchTask: Task<Void, Never>? = nil

    /// Debounced-by-cancellation location search (WR-09).
    ///
    /// Mirrors the AddPlaceViewModel pattern: cancel the prior task, run MKLocalSearch,
    /// map MKMapItem → PlaceLookupResult immediately on the main actor (MKMapItem is not
    /// Sendable), and drop the response if the task was superseded — preventing an
    /// out-of-order completion from overwriting newer results or `isSearching` state.
    func scheduleSearch(query: String) {
        searchTask?.cancel()
        guard query.count >= 2 else {
            searchResults = []
            isSearching = false
            return
        }
        isSearching = true
        searchTask = Task { [weak self] in
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = query
            let mapped: [PlaceLookupResult]
            do {
                let response = try await MKLocalSearch(request: request).start()
                mapped = response.mapItems.prefix(5).map { item in
                    PlaceLookupResult(
                        name: item.name ?? item.placemark.name ?? "Unknown",
                        latitude: item.placemark.coordinate.latitude,
                        longitude: item.placemark.coordinate.longitude,
                        locality: item.placemark.locality,
                        region: item.placemark.administrativeArea,
                        country: item.placemark.country,
                        isoCountryCode: item.placemark.isoCountryCode,
                        poiCategoryRaw: item.pointOfInterestCategory?.rawValue
                    )
                }
            } catch {
                // Network errors, cancellation, simulator limitations — empty results.
                mapped = []
            }
            // WR-09: a superseded (cancelled) task must not publish stale results.
            guard let self, !Task.isCancelled else { return }
            self.searchResults = mapped
            self.isSearching = false
        }
    }
}

struct MultiDaySetupView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var viewModel = MultiDaySetupViewModel()

    @Query(sort: \SavedPlace.name) private var allPlaces: [SavedPlace]

    private let routing = DefaultRoutingService()

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Region / Start Location
                Section {
                    TextField("Search for a region or location", text: $viewModel.locationQuery)
                        .autocorrectionDisabled()
                        .onChange(of: viewModel.locationQuery) { _, newValue in
                            // Guard: skip search when the onChange fired because
                            // selectLocation just wrote resolvedLocationName back to
                            // locationQuery (prevents suggestion list re-opening after selection).
                            guard shouldSearch(query: newValue, resolvedName: viewModel.resolvedLocationName) else {
                                return
                            }
                            // WR-09: cancellation-aware search on the view model — no
                            // bare Task spawning per keystroke.
                            viewModel.scheduleSearch(query: newValue)
                        }

                    if !viewModel.searchResults.isEmpty && !viewModel.locationQuery.isEmpty {
                        ForEach(viewModel.searchResults, id: \.self) { item in
                            Button {
                                selectLocation(item)
                            } label: {
                                VStack(alignment: .leading, spacing: theme.spacing.xs) {
                                    Text(item.name)
                                        .font(theme.typography.body)
                                        .foregroundStyle(theme.colors.textPrimary)
                                    let subtitle = [item.locality, item.region, item.country]
                                        .compactMap { $0 }
                                        .joined(separator: ", ")
                                    if !subtitle.isEmpty {
                                        Text(subtitle)
                                            .font(theme.typography.caption)
                                            .foregroundStyle(theme.colors.textSecondary)
                                    }
                                }
                                .padding(.vertical, theme.spacing.xs)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if viewModel.resolvedOrigin != nil, !viewModel.resolvedLocationName.isEmpty {
                        HStack {
                            Image(systemName: "mappin.circle.fill")
                                .foregroundStyle(theme.colors.accent)
                            Text(viewModel.resolvedLocationName)
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textPrimary)
                        }
                    }
                } header: {
                    Text("Region")
                        .font(theme.typography.caption)
                }

                // MARK: Number of Days Stepper
                Section {
                    Stepper(
                        value: $viewModel.numDays,
                        in: 2...14,
                        step: 1
                    ) {
                        HStack {
                            Text("Number of Days")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textPrimary)
                            Spacer()
                            Text("\(viewModel.numDays) days")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textSecondary)
                        }
                    }
                    .accessibilityValue("\(viewModel.numDays) days")
                } header: {
                    Text("Duration")
                        .font(theme.typography.caption)
                }

                // MARK: Must-Include Places
                Section {
                    // Filter field — narrows the list by name (case-insensitive).
                    // filterMustInclude is a pure free function (testable).
                    if !allPlaces.isEmpty {
                        TextField("Filter places", text: $viewModel.mustIncludeFilter)
                            .autocorrectionDisabled()
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textPrimary)
                    }

                    let displayPlaces: [SavedPlace] = {
                        // Apply filter, then sort alphabetically by name.
                        let filtered = allPlaces.filter { place in
                            filterMustInclude(names: [place.name], query: viewModel.mustIncludeFilter).isEmpty == false
                        }
                        return filtered.sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
                    }()

                    if allPlaces.isEmpty {
                        Text("No saved places yet")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textTertiary)
                    } else if displayPlaces.isEmpty {
                        Text("No places match \"\(viewModel.mustIncludeFilter)\"")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textTertiary)
                    } else {
                        ForEach(displayPlaces) { place in
                            let isSelected = viewModel.selectedMustIncludeIDs.contains(place.id)
                            Button {
                                if isSelected {
                                    viewModel.selectedMustIncludeIDs.remove(place.id)
                                } else {
                                    viewModel.selectedMustIncludeIDs.insert(place.id)
                                }
                            } label: {
                                HStack(spacing: theme.spacing.s) {
                                    // Selection indicator
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(isSelected ? theme.colors.accent : theme.colors.textTertiary)
                                        .font(theme.typography.title)

                                    Image(systemName: place.type.symbolName)
                                        .font(theme.typography.body)
                                        .foregroundStyle(theme.colors.textSecondary)
                                        .frame(width: 20)

                                    Text(place.name)
                                        .font(theme.typography.body)
                                        .foregroundStyle(theme.colors.textPrimary)
                                        .lineLimit(1)

                                    Spacer()
                                }
                                .padding(.vertical, theme.spacing.xs)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(place.name), \(isSelected ? "selected as must-include" : "not selected")")
                            .accessibilityHint("Double-tap to \(isSelected ? "remove from" : "add to") must-include")
                        }
                    }
                } header: {
                    Text("Must-Include Places")
                        .font(theme.typography.caption)
                } footer: {
                    Text("These stops will anchor your itinerary.")
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.textTertiary)
                }

                // MARK: Error State
                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // MARK: Build CTA
                Section {
                    Button {
                        buildMultiDayTrip()
                    } label: {
                        Group {
                            if viewModel.isGenerating {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .tint(theme.colors.background)
                            } else {
                                Text("Build Multi-Day Trip")
                                    .font(.system(.body, design: .rounded, weight: .semibold))
                                    .foregroundStyle(theme.colors.background)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
                        .padding(.vertical, theme.spacing.s)
                        .background(canBuild ? theme.colors.accent : theme.colors.textTertiary)
                        .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                    }
                    .disabled(!canBuild || viewModel.isGenerating)
                    .buttonStyle(.plain)
                    .accessibilityLabel("Build Multi-Day Trip")
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Multi-Day Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .overlay {
                if viewModel.showGeneratingOverlay {
                    ZStack {
                        theme.colors.textPrimary.opacity(0.3)
                            .ignoresSafeArea()
                        VStack(spacing: theme.spacing.m) {
                            ProgressView()
                                .scaleEffect(1.5)
                            Text("Building your trip…")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textPrimary)
                        }
                        .padding(theme.spacing.xl)
                        .background(theme.colors.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: theme.radii.lg, style: .continuous))
                    }
                }
            }
            .navigationDestination(isPresented: $viewModel.showDraft) {
                if let d = viewModel.draft {
                    ItineraryDraftView(draft: d)
                }
            }
        }
    }

    // MARK: - Helpers

    private var canBuild: Bool {
        viewModel.resolvedOrigin != nil && !allPlaces.isEmpty
    }

    // MARK: - Location Selection

    /// WR-09: selection consumes a Sendable `PlaceLookupResult` — never an MKMapItem.
    private func selectLocation(_ result: PlaceLookupResult) {
        guard let lat = result.latitude, let lon = result.longitude else { return }
        viewModel.resolvedOrigin = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        viewModel.resolvedLocationName = result.name
        viewModel.locationQuery = viewModel.resolvedLocationName
        viewModel.searchResults = []
    }

    // MARK: - Trip Generation

    private func buildMultiDayTrip() {
        guard let origin = viewModel.resolvedOrigin else { return }

        viewModel.errorMessage = nil
        viewModel.isGenerating = true

        // Show overlay only if generation takes more than 300ms.
        let overlayTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled {
                viewModel.showGeneratingOverlay = true
            }
        }

        Task {
            defer {
                viewModel.isGenerating = false
                viewModel.showGeneratingOverlay = false
                overlayTask.cancel()
            }

            do {
                // Resolve saved places in the context.
                let fetchedPlaces = (try? modelContext.fetch(FetchDescriptor<SavedPlace>())) ?? []

                guard !fetchedPlaces.isEmpty else {
                    viewModel.errorMessage = "No saved places found. Add some places first."
                    return
                }

                let allIDs = fetchedPlaces.map { $0.persistentModelID }

                // Resolve must-include UUIDs to PersistentIdentifiers.
                let mustIncludeIDs = fetchedPlaces
                    .filter { viewModel.selectedMustIncludeIDs.contains($0.id) }
                    .map { $0.persistentModelID }

                let engine = DefaultPlannerEngine(existingContext: modelContext)
                let dayGroups = try await engine.generateMultiDayTrip(
                    from: allIDs,
                    numDays: viewModel.numDays,
                    mustInclude: mustIncludeIDs
                )

                // Build a lookup for PersistentIdentifier → SavedPlace.
                var placeLookup: [PersistentIdentifier: SavedPlace] = [:]
                for place in fetchedPlaces {
                    placeLookup[place.persistentModelID] = place
                }

                // Build DraftStops grouped by day.
                var stops: [DraftStop] = []
                var sortIndex = 0
                for (dayIndex, dayIDs) in dayGroups.enumerated() {
                    let dayNum = dayIndex + 1

                    // Compute the day label from the cluster's localities.
                    let dayPlaces = dayIDs.compactMap { placeLookup[$0] }
                    let autoLabel = dayLabel(for: dayPlaces, dayNumber: dayNum)

                    var prevCoord: CLLocationCoordinate2D? = nil
                    for id in dayIDs {
                        guard let place = placeLookup[id],
                              let coord = place.coordinate else { continue }
                        let driveSeconds: TimeInterval
                        if let prev = prevCoord {
                            driveSeconds = routing.estimatedDriveTime(from: prev, to: coord)
                        } else {
                            // First stop of the day — estimate from origin to give context.
                            driveSeconds = routing.estimatedDriveTime(from: origin, to: coord)
                        }
                        stops.append(DraftStop(
                            id: UUID(),
                            placeID: place.id,
                            name: place.name,
                            coordinate: coord,
                            driveTimeSeconds: driveSeconds,
                            isRefined: false,
                            dayNumber: dayNum,
                            dayLabel: autoLabel,
                            sortIndex: sortIndex
                        ))
                        prevCoord = coord
                        sortIndex += 1
                    }
                }

                // Compute feasibility warnings per day (PLAN-03 / BLOCKER 3 fix).
                // Uses the per-day aggregation helper so a 3-day trip whose individual
                // days are each under 6h doesn't incorrectly warn about excessive driving.
                let warnings = feasibilityWarnings(for: stops)

                let regionName = viewModel.resolvedLocationName
                let builtDraft = DraftItinerary(
                    title: "\(regionName.isEmpty ? "Multi-Day" : regionName) — \(viewModel.numDays)-Day Trip",
                    regionName: regionName,
                    stops: stops,
                    feasibilityWarnings: warnings,
                    isModified: false
                )

                viewModel.draft = builtDraft
                viewModel.showDraft = true

            } catch PlannerError.insufficientPlaces {
                viewModel.errorMessage = "Not enough places with locations to build a trip. Add coordinates to your saved places."
            } catch {
                viewModel.errorMessage = "Couldn't build your multi-day trip. Please try again."
            }
        }
    }
}
