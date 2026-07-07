//
//  DayTripSetupView.swift
//  TripTracker
//
//  Collects start location (search or current location) + radius, then calls
//  DefaultPlannerEngine.generateDayTrip to build a DraftItinerary and present
//  ItineraryDraftView.
//
//  No auto-save — draft is transient until the user taps "Save Trip" (D-13).
//  ProgressView overlay only shown if generation exceeds ~300ms.
//
//  MKLocalSearch: start location typed by user → MKLocalSearch → coordinate.
//  Radius: stepper in km, default 50 km (D-01).
//

import SwiftUI
import MapKit
import SwiftData
import CoreLocation

struct DayTripSetupView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    // Form state
    @State private var locationQuery: String = ""
    @State private var resolvedOrigin: CLLocationCoordinate2D? = nil
    @State private var resolvedLocationName: String = ""
    @State private var radiusKm: Double = 50
    @State private var useCurrentLocation: Bool = false

    // Generation state
    @State private var isGenerating: Bool = false
    @State private var showGeneratingOverlay: Bool = false
    @State private var generationTask: Task<Void, Never>? = nil
    @State private var draft: DraftItinerary? = nil
    @State private var showDraft: Bool = false
    @State private var errorMessage: String? = nil

    // MKLocalSearch state
    @State private var searchResults: [MKMapItem] = []
    @State private var isSearching: Bool = false

    private let routing = DefaultRoutingService()

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Start Location Section
                Section {
                    TextField("Search for a starting location", text: $locationQuery)
                        .autocorrectionDisabled()
                        .onChange(of: locationQuery) { _, newValue in
                            searchLocation(query: newValue)
                        }

                    if !searchResults.isEmpty && !locationQuery.isEmpty {
                        ForEach(searchResults, id: \.self) { item in
                            Button {
                                selectLocation(item)
                            } label: {
                                VStack(alignment: .leading, spacing: theme.spacing.xs) {
                                    Text(item.name ?? "Unknown")
                                        .font(theme.typography.body)
                                        .foregroundStyle(theme.colors.textPrimary)
                                    if let address = item.placemark.title {
                                        Text(address)
                                            .font(theme.typography.caption)
                                            .foregroundStyle(theme.colors.textSecondary)
                                    }
                                }
                                .padding(.vertical, theme.spacing.xs)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let name = resolvedOrigin != nil ? resolvedLocationName : nil, !name.isEmpty {
                        HStack {
                            Image(systemName: "mappin.circle.fill")
                                .foregroundStyle(theme.colors.accent)
                            Text(name)
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textPrimary)
                        }
                    }
                } header: {
                    Text("Start Location")
                        .font(theme.typography.caption)
                }

                // MARK: Radius Section
                Section {
                    Stepper(
                        value: $radiusKm,
                        in: 10...200,
                        step: 10
                    ) {
                        HStack {
                            Text("Radius")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textPrimary)
                            Spacer()
                            Text("\(Int(radiusKm)) km")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textSecondary)
                        }
                    }
                    .accessibilityValue("\(Int(radiusKm)) kilometers")
                } header: {
                    Text("Search Radius")
                        .font(theme.typography.caption)
                }

                // MARK: Error State
                if let error = errorMessage {
                    Section {
                        Text(error)
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.danger)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .navigationTitle("Day Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Generate Day Trip") {
                        generateTrip()
                    }
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .foregroundStyle(theme.colors.accent)
                    .disabled(resolvedOrigin == nil || isGenerating)
                }
            }
            .overlay {
                if showGeneratingOverlay {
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
            .navigationDestination(isPresented: $showDraft) {
                if let d = draft {
                    ItineraryDraftView(draft: d)
                }
            }
        }
    }

    // MARK: - Location Search

    private func searchLocation(query: String) {
        guard query.count >= 2 else {
            searchResults = []
            return
        }
        isSearching = true
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        let search = MKLocalSearch(request: request)
        Task {
            let results = try? await search.start()
            await MainActor.run {
                searchResults = results?.mapItems.prefix(5).map { $0 } ?? []
                isSearching = false
            }
        }
    }

    private func selectLocation(_ item: MKMapItem) {
        resolvedOrigin = item.placemark.coordinate
        resolvedLocationName = item.name ?? item.placemark.title ?? "Selected Location"
        locationQuery = resolvedLocationName
        searchResults = []
    }

    // MARK: - Trip Generation

    private func generateTrip() {
        guard let origin = resolvedOrigin else { return }

        errorMessage = nil
        isGenerating = true

        // Show overlay only if generation takes more than 300ms.
        let overlayTask = Task {
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled {
                showGeneratingOverlay = true
            }
        }

        generationTask = Task {
            defer {
                isGenerating = false
                showGeneratingOverlay = false
                overlayTask.cancel()
            }

            do {
                // Fetch all saved places and filter by radius.
                let allPlaces = (try? modelContext.fetch(FetchDescriptor<SavedPlace>())) ?? []
                let radiusMeters = radiusKm * 1000
                let inRangePlaces = allPlaces.filter { place in
                    guard let coord = place.coordinate else { return false }
                    return haversineMeters(from: origin, to: coord) <= radiusMeters
                }

                guard !inRangePlaces.isEmpty else {
                    errorMessage = "Couldn't build a trip from your saved places in this area. Try adjusting your radius or adding more places."
                    return
                }

                let ids = inRangePlaces.map(\.persistentModelID)
                let engine = DefaultPlannerEngine(existingContext: modelContext)
                let orderedIDs = try await engine.generateDayTrip(from: ids, startingAt: origin)

                // Build DraftStops from ordered IDs using haversine estimates.
                var stops: [DraftStop] = []
                var prevCoord = origin
                for (index, id) in orderedIDs.enumerated() {
                    guard let place = modelContext.model(for: id) as? SavedPlace,
                          let coord = place.coordinate else { continue }
                    let driveSeconds = routing.estimatedDriveTime(from: prevCoord, to: coord)
                    let stop = DraftStop(
                        id: UUID(),
                        placeID: place.id,
                        name: place.name,
                        coordinate: coord,
                        driveTimeSeconds: driveSeconds,
                        isRefined: false,
                        dayNumber: 1,
                        dayLabel: "Day 1"
                    )
                    stops.append(stop)
                    prevCoord = coord
                }

                // Compute feasibility warnings.
                let coords = stops.compactMap(\.coordinate)
                let totalDrive = stops.reduce(0) { $0 + $1.driveTimeSeconds }
                var warnings: [FeasibilityWarning] = []
                if let w = checkExcessiveDriving(totalDriveSeconds: totalDrive) { warnings.append(w) }
                if let w = checkOverpackedStops(stopCount: stops.count) { warnings.append(w) }
                warnings += checkBacktracking(stops: coords)

                let builtDraft = DraftItinerary(
                    title: "\(resolvedLocationName.isEmpty ? "Day Trip" : resolvedLocationName) — Day Trip",
                    regionName: resolvedLocationName,
                    stops: stops,
                    feasibilityWarnings: warnings,
                    isModified: false
                )

                await MainActor.run {
                    self.draft = builtDraft
                    self.showDraft = true
                }
            } catch PlannerError.insufficientPlaces {
                errorMessage = "Couldn't build a trip from your saved places in this area. Try adjusting your radius or adding more places."
            } catch {
                errorMessage = "Couldn't build a trip from your saved places in this area. Try adjusting your radius or adding more places."
            }
        }
    }
}
