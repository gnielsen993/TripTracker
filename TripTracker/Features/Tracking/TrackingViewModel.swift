//
//  TrackingViewModel.swift
//  TripTracker
//
//  @Observable @MainActor coordinator for the Tracking tab (TRACK-03 through TRACK-07).
//
//  Mirrors the SyncStatusManager / ThemeManager pattern: @Observable @MainActor, no-arg
//  init, injected as @State inside TrackingView (not at app root). All async work is
//  funnelled through this coordinator so TrackingView remains a pure rendering layer.
//
//  Responsibilities:
//    - fetchParksIfNeeded: kick off NPS API fetch via NPSDataActor; absorb failures into
//      parksLoadError (NPS failure must never crash — empty globe is valid empty state T-03-17)
//    - loadGeoJSON: decode bundled GeoJSON for visited states/countries via GeoJSONLoader;
//      set visitedPolygons (used by TrackingMapView for overlay rendering)
//    - buildParkAnnotations: map NationalPark models → ParkAnnotation objects for the map;
//      distinguish visited vs unvisited so GlobeOverlayCoordinator can tint correctly
//    - recomputeStats: derive fresh TrackingStats from a ModelContext (RESEARCH.md Pitfall 6)
//    - showAllParks toggle state (D-05 default OFF)
//
//  Swift 6 / Sendable note:
//    MKPointAnnotation subclass ParkAnnotation is a class and @MainActor-isolated through
//    the view model; it is never passed across actor boundaries outside UIKit's own
//    annotation management. @unchecked Sendable is the correct annotation here (same
//    pattern MapKit itself uses for MKAnnotation types).
//

import Observation
import SwiftData
import MapKit

// MARK: - ParkAnnotation

/// `MKPointAnnotation` subclass that carries the park's visited flag.
///
/// Declared here so `GlobeOverlayCoordinator.viewFor(_:)` can read `isVisited`
/// to tint the marker: accent for visited, `.gray` for unvisited.
///
/// `@unchecked Sendable` mirrors the pattern MapKit uses for its own annotation
/// types — coordinate data is set once and never mutated across actor boundaries.
final class ParkAnnotation: MKPointAnnotation, @unchecked Sendable {
    var isVisited: Bool = false

    /// Override required so Swift 6 strict concurrency does not complain about
    /// @MainActor isolation vs the nonisolated designated initialiser in MKPointAnnotation.
    nonisolated override init() {
        super.init()
    }
}

// MARK: - TrackingViewModel

/// Coordinates NPS fetch, GeoJSON load, park annotation building, and stats recomputation
/// for the Tracking tab. Observed state properties drive TrackingMapView directly.
@Observable
@MainActor
final class TrackingViewModel {

    // MARK: - Private Helpers

    /// Persistent GeoJSONLoader instance — promotes the cache across loadGeoJSON calls.
    /// Creating a new instance on every call discards the per-resource cache (CR-04).
    private let geoJSONLoader = GeoJSONLoader()

    /// Tracks the in-flight GeoJSON reload task so rapid successive mark/unmark actions
    /// cancel the previous task before starting a new one (WR-06 race guard).
    private var geoJSONTask: Task<Void, Never>?

    // MARK: - Init

    init() {}

    // MARK: - Observed State

    /// True while the NPS API fetch is in progress.
    var isLoadingParks: Bool = false

    /// Set to a human-readable description if the NPS fetch fails.
    /// nil while no error has occurred or after a successful fetch.
    /// Displayed as a refreshable error in 03-07 (UI layer).
    var parksLoadError: String? = nil

    /// When false (default, D-05): only visited parks are shown on the globe.
    /// When true: all parks are shown (visited = accent tint, unvisited = gray tint).
    var showAllParks: Bool = false

    /// MKPolygon overlays for visited states and countries.
    /// Passed directly to TrackingMapView as the overlay layer.
    var visitedPolygons: [MKOverlay] = []

    /// Park annotations for visited parks only.
    /// Passed to TrackingMapView when showAllParks == false.
    var visitedParkAnnotations: [MKPointAnnotation] = []

    /// Park annotations for all parks (visited + unvisited).
    /// Passed to TrackingMapView when showAllParks == true.
    var allParkAnnotations: [MKPointAnnotation] = []

    /// Latest computed adventure stats. Updated via recomputeStats(context:).
    var stats: TrackingStats = TrackingStats()

    /// Incremented whenever the globe should re-frame to visited content.
    ///
    /// `TrackingMapView` monitors this token in `updateUIView`; when it changes the map
    /// calls `setRegion(_:animated:)` with `visitedRegion`. Trigger by calling
    /// `requestGlobeReframe()` from TrackingView on appear or tab re-entry (08-03).
    var globeFrameToken: Int = 0

    /// The bounding region encompassing all visited content, used to re-frame the globe.
    ///
    /// Priority:
    ///   1. Bounding box of visited state/country polygon overlays (via MKOverlay.boundingMapRect)
    ///   2. Bounding box of visited park annotations (if no polygons)
    ///   3. Continental US default (if no visited content at all)
    ///
    /// Called lazily when `requestGlobeReframe()` fires — not kept live because polygon
    /// overlays are updated asynchronously and the token-based trigger guarantees freshness.
    var visitedRegion: MKCoordinateRegion {
        // Prefer polygon bounding box (visited states/countries fill)
        if !visitedPolygons.isEmpty {
            let rects = visitedPolygons.map { $0.boundingMapRect }
            if let first = rects.first {
                let union = rects.dropFirst().reduce(first) { $0.union($1) }
                // Pad the region so fills aren't flush against the viewport edge
                let padded = union.insetBy(dx: -union.size.width * 0.15,
                                           dy: -union.size.height * 0.15)
                return MKCoordinateRegion(padded)
            }
        }

        // Fall back to visited park annotations
        if !visitedParkAnnotations.isEmpty {
            let coords = visitedParkAnnotations.map { $0.coordinate }
            let lats = coords.map { $0.latitude }
            let lons = coords.map { $0.longitude }
            let minLat = lats.min()!
            let maxLat = lats.max()!
            let minLon = lons.min()!
            let maxLon = lons.max()!
            let center = CLLocationCoordinate2D(
                latitude: (minLat + maxLat) / 2,
                longitude: (minLon + maxLon) / 2
            )
            // Add minimum span so a single park doesn't zoom in to street level
            let latDelta = max(maxLat - minLat, 5.0) * 1.3
            let lonDelta = max(maxLon - minLon, 5.0) * 1.3
            return MKCoordinateRegion(
                center: center,
                span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
            )
        }

        // Default: continental US (39°N 98°W, ~40°×60° span)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 39, longitude: -98),
            span: MKCoordinateSpan(latitudeDelta: 40, longitudeDelta: 60)
        )
    }

    // MARK: - NPS Parks Fetch

    /// Trigger an NPS API fetch if the local cache is stale (>30 days) or empty.
    ///
    /// NPS failures are absorbed into `parksLoadError` — the globe remains usable with
    /// whatever parks are already cached (T-03-17: NPS fetch failure must never crash).
    /// The UI layer (03-07) will expose a refresh affordance when parksLoadError is set.
    ///
    /// - Parameter container: The live `ModelContainer` (passed from TrackingView's
    ///   `.environment(\.modelContainer)` via `.task {}`).
    func fetchParksIfNeeded(container: ModelContainer) async {
        isLoadingParks = true
        defer { isLoadingParks = false }

        // Read key from Info.plist; fall back to NPS DEMO_KEY for development builds.
        let apiKey = Bundle.main.object(forInfoDictionaryKey: "NPS_API_KEY") as? String ?? "DEMO_KEY"

        do {
            let actor = NPSDataActor(modelContainer: container)
            try await actor.fetchAndCacheParks(apiKey: apiKey)
        } catch {
            parksLoadError = error.localizedDescription
        }
    }

    // MARK: - GeoJSON Load

    /// Decode visited state/country polygons from bundled GeoJSON files.
    ///
    /// Calls `GeoJSONLoader().loadVisitedOverlays` for both `us-states-20m.geojson`
    /// (US state fills) and `countries-50m.geojson` (world country fills), then merges
    /// the results into `visitedPolygons`.
    ///
    /// Failures from either file are silently swallowed (try?) — an empty globe is a valid
    /// empty state per UI-SPEC; no crash path. Called from TrackingView .task {} after
    /// parks are loaded so visited state data is available for filtering.
    ///
    /// - Parameters:
    ///   - visitedRegions: Set of US state names that the user has visited.
    ///   - visitedCountries: Set of country names that the user has visited.
    func loadGeoJSON(visitedRegions: Set<String>, visitedCountries: Set<String>) async {
        // Use the persistent geoJSONLoader so its per-resource cache is reused
        // across calls — avoids re-parsing large GeoJSON files on every mark action (CR-04).

        // Load visited US state polygons
        let statePolygons: [MKPolygon]
        if visitedRegions.isEmpty {
            statePolygons = []
        } else {
            statePolygons = await geoJSONLoader.loadVisitedOverlays(
                forResource: "us-states-20m.geojson",
                matching: visitedRegions
            )
        }

        // WR-03: cancellation is cooperative — a task cancelled by scheduleGeoJSONLoad
        // keeps running through its awaits unless we check. Without these guards a
        // stale cancelled load could complete AFTER the newer one and overwrite
        // visitedPolygons with outdated fills.
        guard !Task.isCancelled else { return }

        // Load visited country polygons
        let countryPolygons: [MKPolygon]
        if visitedCountries.isEmpty {
            countryPolygons = []
        } else {
            countryPolygons = await geoJSONLoader.loadVisitedOverlays(
                forResource: "countries-50m.geojson",
                matching: visitedCountries
            )
        }

        // WR-03: final gate — never publish results from a superseded load.
        guard !Task.isCancelled else { return }
        visitedPolygons = statePolygons + countryPolygons
    }

    // MARK: - Park Annotations

    /// Map an array of `NationalPark` models to `ParkAnnotation` objects.
    ///
    /// Populates both `allParkAnnotations` (all parks) and `visitedParkAnnotations`
    /// (parks where `isVisited == true`) so `TrackingMapView` can switch between them
    /// based on the `showAllParks` toggle without a re-fetch.
    ///
    /// Each annotation carries an `isVisited` flag so `GlobeOverlayCoordinator.viewFor(_:)`
    /// can apply the correct tint (accent for visited, `.gray` for unvisited) at render time.
    ///
    /// - Parameter parks: The array of `NationalPark` models to annotate.
    func buildParkAnnotations(from parks: [NationalPark]) {
        var all: [ParkAnnotation] = []
        var visited: [ParkAnnotation] = []

        for park in parks {
            let annotation = ParkAnnotation()
            annotation.coordinate = CLLocationCoordinate2D(
                latitude: park.latitude,
                longitude: park.longitude
            )
            annotation.title = park.name
            annotation.subtitle = park.states
            annotation.isVisited = park.isVisited

            all.append(annotation)
            if park.isVisited {
                visited.append(annotation)
            }
        }

        allParkAnnotations = all
        visitedParkAnnotations = visited
    }

    // MARK: - GeoJSON Task Wrapper

    /// Cancel any in-flight GeoJSON task and start a fresh one.
    ///
    /// Prevents a race where rapid mark/unmark actions leave `visitedPolygons` in a
    /// non-deterministic state because two concurrent loadGeoJSON calls write to it (WR-06).
    /// Call this from TrackingView's `.onChange` handlers instead of calling loadGeoJSON
    /// inside a bare `Task {}`.
    func scheduleGeoJSONLoad(visitedRegions: Set<String>, visitedCountries: Set<String>) {
        geoJSONTask?.cancel()
        geoJSONTask = Task {
            await loadGeoJSON(visitedRegions: visitedRegions, visitedCountries: visitedCountries)
        }
    }

    // MARK: - Globe Re-frame (08-03)

    /// Signal `TrackingMapView` to re-frame the globe to visited content.
    ///
    /// Increments `globeFrameToken` — `TrackingMapView.updateUIView` detects the new value
    /// and calls `setRegion(_:animated:)` with the current `visitedRegion`. Safe to call
    /// multiple times; each call produces exactly one re-frame (not a continuous animation).
    ///
    /// Call from `TrackingView.task` after GeoJSON loads and on tab re-entry so the globe
    /// always shows visited content instead of a stale pan.
    func requestGlobeReframe() {
        globeFrameToken += 1
    }

    // MARK: - Stats Recompute

    /// Recompute adventure stats from live SwiftData queries.
    ///
    /// Call from `.onChange` in TrackingView whenever visited counts may have changed
    /// (e.g. after a park or place is marked visited) per RESEARCH.md Pitfall 6.
    ///
    /// - Parameter context: The main-actor `ModelContext` from `@Environment(\.modelContext)`.
    func recomputeStats(context: ModelContext) {
        stats = computeStats(context: context)
    }
}
