//
//  SavedPlacesMapView.swift
//  TripTracker
//
//  Full-bleed MapKit map tab with viewport-based filtering, custom two-state
//  bottom sheet, Marker pins with visited/want-to-go tint, and a FAB that
//  opens the Add Place sheet. Implemented in Wave 2 (plan 02-03).
//
//  Critical constraints:
//   - Marker only — never Annotation (D-16 / MAP-08)
//   - DragGesture on Capsule handle only, not VStack (RESEARCH.md Pitfall 4)
//   - No presentationDetents (D-14) — custom bottom sheet via BottomSheetView
//   - filterByViewport is a file-level free function (accessible to ViewportPredicateTests)
//   - MapPlaceListContent (not PlaceListContent) to avoid Wave 3 naming collision
//

import SwiftUI
import MapKit
import SwiftData

// MARK: - Viewport Filter Helper

/// Returns only the places whose coordinates fall within the given lat/lon bounding box.
///
/// File-level free function — accessible to ViewportPredicateTests via @testable import.
/// Places with nil latitude or longitude are excluded.
///
/// - Parameters:
///   - places: All saved places to filter.
///   - minLat: Southern boundary (minimum latitude).
///   - maxLat: Northern boundary (maximum latitude).
///   - minLon: Western boundary (minimum longitude).
///   - maxLon: Eastern boundary (maximum longitude).
/// - Returns: Places whose coordinates fall inside the bounding box.
func filterByViewport(
    _ places: [SavedPlace],
    minLat: Double,
    maxLat: Double,
    minLon: Double,
    maxLon: Double
) -> [SavedPlace] {
    places.filter { place in
        guard let lat = place.latitude, let lon = place.longitude else { return false }
        guard lat >= minLat && lat <= maxLat else { return false }
        // Antimeridian handling (WR-03): when the viewport straddles ±180° longitude,
        // minLon > maxLon (e.g. minLon=160, maxLon=-160). In that case a place is
        // visible if it is east of minLon OR west of maxLon.
        if minLon > maxLon {
            return lon >= minLon || lon <= maxLon
        }
        return lon >= minLon && lon <= maxLon
    }
}

// MARK: - Navigation Target Selection Helper

/// Selects a place as the pending navigation target and returns it.
///
/// File-level free function — accessible to MapNavigationTests via @testable import.
/// The returned value should be assigned to `navigationTarget` (drives
/// `.navigationDestination(item:)`). Selecting a place for navigation is
/// intentionally decoupled from clearing the Map's `selectedPlace` binding so
/// the two state changes happen in separate transactions — preventing the push
/// from being cancelled by a simultaneous `Map(selection:)` mutation.
///
/// - Parameter place: The place the user wants to open in detail.
/// - Returns: The same place, ready to be stored in `navigationTarget`.
func selectPlaceForNavigation(_ place: SavedPlace) -> SavedPlace {
    place
}

// MARK: - Region Label Helper

/// Returns the majority region name and total visible pin count for the current viewport.
///
/// File-level free function — accessible to RegionHeaderTests via @testable import.
/// Returns nil when no places are visible, when all visible places lack a region value,
/// or when no single region accounts for more than 50% of visible pins (indeterminate).
///
/// - Parameters:
///   - places: All saved places to consider (pre-filtered by type/status if needed).
///   - visibleRegion: The current map camera region; nil when the camera has not settled.
/// - Returns: Tuple of (name: majority region name, count: total visible pins), or nil.
///
/// Majority-rule region algorithm (GREEN — Plan 07-01).
///
/// Returns nil when:
///   - `visibleRegion` is nil (camera not yet settled)
///   - No places fall inside the bounding box
///   - All visible places lack a stored `.region` value
///   - No single region accounts for > 50% of visible pins (indeterminate)
func regionLabel(for places: [SavedPlace], visibleRegion: MKCoordinateRegion?) -> (name: String, count: Int)? {
    guard let region = visibleRegion else { return nil }
    guard !places.isEmpty else { return nil }
    let minLat = region.center.latitude - region.span.latitudeDelta / 2
    let maxLat = region.center.latitude + region.span.latitudeDelta / 2
    let minLon = region.center.longitude - region.span.longitudeDelta / 2
    let maxLon = region.center.longitude + region.span.longitudeDelta / 2
    let visible = filterByViewport(places, minLat: minLat, maxLat: maxLat, minLon: minLon, maxLon: maxLon)
    guard !visible.isEmpty else { return nil }
    // Count occurrences of each stored region name among visible pins.
    let regionCounts = Dictionary(grouping: visible.compactMap { $0.region }) { $0 }
        .mapValues { $0.count }
    guard let topRegion = regionCounts.max(by: { $0.value < $1.value })?.key else { return nil }
    // Majority guard (WR-05): top region must account for STRICTLY more than 50% of
    // ALL visible pins (nil-region pins included in the denominator by design — an
    // area dominated by region-less pins has no confident majority). A strict `>`
    // is inherently tie-proof: 2 Utah + 2 Arizona can never flip the header based
    // on dictionary hashing order.
    let topCount = regionCounts[topRegion]!
    guard topCount * 2 > visible.count else { return nil }
    return (name: topRegion, count: visible.count)
}

// MARK: - Saved Places Map View

struct SavedPlacesMapView: View {
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// colorScheme reflects the preferredColorScheme set at the WindowGroup level, so a manual
    /// Dark/Dusk override from ThemeManager propagates here. Used to drive the Map's color scheme
    /// so the standard map style renders dark tiles when the app is in dark mode (08-04, item 8).
    @Environment(\.colorScheme) private var colorScheme
    @Query private var allPlaces: [SavedPlace]

    var onPlanAdventure: () -> Void = {}

    @State private var selectedPlace: SavedPlace? = nil
    @State private var navigationTarget: SavedPlace? = nil
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var visibleRegion: MKCoordinateRegion? = nil
    @State private var sheetState: SheetState = .peek
    @State private var isAddingPlace: Bool = false
    @State private var clusters: [PlaceCluster] = []

    /// Zoom threshold (D-04/D-05): at latitudeDelta > this value, cluster bubbles replace
    /// individual Marker pins. At or below this value, real Marker pins reappear.
    private let clusterZoomThreshold: CLLocationDegrees = 10.0

    private var placeCountLabel: String {
        "\(allPlaces.count) place\(allPlaces.count == 1 ? "" : "s")"
    }

    /// Animates the camera into a cluster's bounding region on tap (D-06).
    ///
    /// Animation is guarded by reduceMotion — crossfades when motion is reduced per UI-SPEC a11y.
    private func zoomIntoCluster(_ cluster: PlaceCluster) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            cameraPosition = .region(cluster.boundingRegion)
        }
    }

    /// Computes a padded bounding-box MKCoordinateRegion from a list of places.
    ///
    /// Filters places to those matching filterState.regionFilter (stateCode or countryCode).
    /// Returns nil when the matched places have no valid coordinates.
    /// Applies ~20% padding with a 0.5° floor to the span (RESEARCH "Region Camera Jump").
    private func cameraRegion(for places: [SavedPlace]) -> MKCoordinateRegion? {
        let matched: [SavedPlace]
        if let filter = filterState.regionFilter {
            matched = places.filter { place in
                if let sc = filter.stateCode {
                    return place.stateCode == sc
                }
                if let cc = filter.countryCode {
                    return place.countryCode == cc
                }
                return false
            }
        } else {
            matched = places
        }
        let coords = matched.compactMap { place -> CLLocationCoordinate2D? in
            guard let lat = place.latitude, let lon = place.longitude else { return nil }
            return CLLocationCoordinate2D(latitude: lat, longitude: lon)
        }
        guard !coords.isEmpty else { return nil }
        let minLat = coords.map(\.latitude).min()!
        let maxLat = coords.map(\.latitude).max()!
        let minLon = coords.map(\.longitude).min()!
        let maxLon = coords.map(\.longitude).max()!
        let centerLat = (minLat + maxLat) / 2
        let centerLon = (minLon + maxLon) / 2
        // 20% padding, floor at 0.5°
        let latDelta = max((maxLat - minLat) * 1.2, 0.5)
        let lonDelta = max((maxLon - minLon) * 1.2, 0.5)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLon),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                // Layer 1: Full-bleed Map
                Map(position: $cameraPosition, selection: $selectedPlace) {
                    // D-04/D-05: mutually exclusive branch — never render both Marker pins
                    // and cluster Annotations at the same time (Pitfall 2).
                    if (visibleRegion?.span.latitudeDelta ?? 0) > clusterZoomThreshold && !clusters.isEmpty {
                        // Low zoom: render cluster count bubbles (Annotation — D-05 scoped exception)
                        ForEach(clusters) { cluster in
                            Annotation("", coordinate: cluster.center) {
                                ClusterAnnotationView(count: cluster.count) {
                                    zoomIntoCluster(cluster)
                                }
                            }
                        }
                    } else {
                        // Close zoom: render individual Marker pins (Marker-only invariant)
                        ForEach(allPlaces.filter { $0.latitude != nil && $0.longitude != nil }) { place in
                            let tint: Color = place.status == .visited
                                ? theme.colors.success
                                : theme.colors.accent
                            Marker(
                                place.name,
                                coordinate: CLLocationCoordinate2D(
                                    latitude: place.latitude ?? 0,
                                    longitude: place.longitude ?? 0
                                )
                            )
                            .tag(place)
                            .tint(tint)
                        }
                    }
                }
                // 08-04 / WR-06: preferredColorScheme is an upward-flowing preference that
                // applied to the WHOLE presentation from this leaf view — a scene-wide no-op
                // (it re-asserted the already-resolved scheme) that would also fight any
                // future per-screen scheme logic. Scope the assertion to the Map subtree
                // via the environment instead, so the map explicitly follows the manual
                // Dark/Dusk override resolved at the WindowGroup level.
                // NOTE: still requires on-device verification with a manual Dark override —
                // if tiles stay light, switch to a UIKit-backed map or file a radar; the
                // SwiftUI MapStyle API exposes no explicit colorScheme parameter.
                .environment(\.colorScheme, colorScheme)
                .ignoresSafeArea(.all)
                .onMapCameraChange(frequency: .onEnd) { context in
                    visibleRegion = context.region
                    // D-07: cluster recompute fires ONLY here (onEnd throttle), never per-frame.
                    if context.region.span.latitudeDelta > clusterZoomThreshold {
                        clusters = computeClusters(allPlaces, in: context.region)
                    } else {
                        // Below threshold: clear stale clusters so fine-zoom renders Markers
                        clusters = []
                    }
                }

                // Layer 2: Custom two-state bottom sheet (D-14)
                BottomSheetView(state: $sheetState) {
                    VStack(spacing: 0) {
                        // Selected pin peek card — tap navigates to PlaceDetailView (MAP-06)
                        // Fix (08-01): set only navigationTarget; do NOT clear selectedPlace
                        // here. Clearing selectedPlace in the same transaction as setting
                        // navigationTarget races with Map(selection:) and cancels the push.
                        // selectedPlace is cleared by .onChange(of: navigationTarget) below
                        // in a separate transaction.
                        if let place = selectedPlace {
                            Button {
                                navigationTarget = selectPlaceForNavigation(place)
                            } label: {
                                PlaceCardView(place: place)
                                    .padding(.horizontal, theme.spacing.m)
                                    .padding(.top, theme.spacing.s)
                            }
                            .buttonStyle(.plain)
                        }

                        // Type chip row + Filters pill
                        FilterChipRow()

                        // Place count label
                        Text(placeCountLabel)
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, theme.spacing.xl)
                            .padding(.top, theme.spacing.s)

                        Divider()
                            .background(theme.colors.border)

                        // Filtered + viewport-clipped place list
                        ScrollView {
                            LazyVStack(spacing: theme.spacing.s) {
                                MapPlaceListContent(
                                    filterState: filterState,
                                    visibleRegion: visibleRegion,
                                    onRowTap: { place in
                                        navigationTarget = selectPlaceForNavigation(place)
                                    }
                                )
                            }
                            .padding(theme.spacing.m)
                        }
                    }
                }
            }
            // Top overlay: region header, chip rail, and active filter pill (D-03, D-05)
            .overlay(alignment: .top) {
                VStack(spacing: theme.spacing.s) {
                    // Region header — shows majority region name for visible viewport pins (D-05)
                    if let label = regionLabel(for: allPlaces, visibleRegion: visibleRegion) {
                        RegionHeaderOverlay(name: label.name, count: label.count)
                            .animation(reduceMotion ? .none : .easeInOut(duration: 0.2), value: visibleRegion?.center.latitude)
                    }
                    // Canonical region chip rail (D-01, D-02) — hidden when no places
                    if !allPlaces.isEmpty {
                        RegionChipRail()
                    }
                    // Dismissible filter pill — shown when a region filter is active (D-03)
                    RegionFilterPill()
                }
                .padding(.top, theme.spacing.l)
            }
            // Quick-action pill — replaces FAB (D-06), centered above sheet peek.
            // WR-02: bottom padding is derived from the SAME geometry the sheet uses
            // (peek height = containerHeight * bottomSheetPeekFraction), not a fixed
            // 216pt constant — the old constant overlapped the sheet on Pro Max
            // heights and floated too high on small devices.
            .overlay(alignment: .bottom) {
                GeometryReader { geo in
                    QuickActionPill(
                        onSavePlace: { isAddingPlace = true },
                        onPlanAdventure: onPlanAdventure,
                        onImport: { isAddingPlace = true }
                    )
                    .padding(.bottom, geo.size.height * bottomSheetPeekFraction + theme.spacing.l)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            // Add Place sheet (pill Save + Import entry point — D-06)
            .sheet(isPresented: $isAddingPlace) {
                AddPlaceView()
            }
            // Collapse sheet to peek when a pin is selected
            .onChange(of: selectedPlace) { _, newValue in
                if newValue != nil {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                        sheetState = .peek
                    }
                }
            }
            // Decouple peek-card dismissal from navigation push (08-01 fix).
            // When a navigation target is set, clear the map selection in a separate
            // transaction so the push is not cancelled by the Map(selection:) mutation.
            .onChange(of: navigationTarget) { _, newValue in
                if newValue != nil {
                    selectedPlace = nil
                }
            }
            // Region filter camera jump (D-03): when a chip is tapped and sets regionFilter,
            // animate the camera to the bounding box of matching places.
            // When regionFilter is cleared (chip tapped again or pill dismissed), do NOT
            // force a camera reframe — let the user's current viewport persist.
            .onChange(of: filterState.regionFilter) { _, newValue in
                guard newValue != nil, let region = cameraRegion(for: allPlaces) else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.35)) {
                    cameraPosition = .region(region)
                }
            }
            // Navigate to PlaceDetailView from peek card or list row tap (MAP-06)
            .navigationDestination(item: $navigationTarget) { place in
                PlaceDetailView(place: place)
            }
            // Map stays full-bleed — navigation bar hidden
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
    }
}

// MARK: - Quick Action Pill

/// Floating three-button pill replacing the lone FAB on the map (D-06).
///
/// Contains: Save place · Plan adventure · Import place
/// Positioned at .bottom, padded above the sheet peek height derived from the
/// shared `bottomSheetPeekFraction` (WR-02 — no fixed-point constant).
/// "Plan adventure" is a no-op this phase; Plan 03 wires `onPlanAdventure` to Planner tab.
/// "Import place" routes to AddPlaceView (same as Save) until a dedicated import flow exists.
private struct QuickActionPill: View {
    var onSavePlace: () -> Void
    var onPlanAdventure: () -> Void
    var onImport: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            pillButton(
                icon: "plus.circle.fill",
                label: "Save place",
                accessibilityLabel: "Save place",
                action: onSavePlace
            )

            Divider()
                .frame(width: 1, height: 36)
                .background(theme.colors.border)
                .padding(.vertical, theme.spacing.s)

            pillButton(
                icon: "map.fill",
                label: "Plan adventure",
                accessibilityLabel: "Plan adventure",
                action: onPlanAdventure
            )

            Divider()
                .frame(width: 1, height: 36)
                .background(theme.colors.border)
                .padding(.vertical, theme.spacing.s)

            pillButton(
                icon: "square.and.arrow.down",
                label: "Import place",
                accessibilityLabel: "Import from share",
                action: onImport
            )
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(
            Capsule()
                .fill(theme.colors.surface.opacity(0.92))
                .overlay(
                    Capsule()
                        .strokeBorder(theme.colors.border, lineWidth: 1)
                )
        )
        .shadow(color: .black.opacity(0.2), radius: 12, x: 0, y: 4)
    }

    @ViewBuilder
    private func pillButton(
        icon: String,
        label: String,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: theme.spacing.xs) {
                Image(systemName: icon)
                    .font(.system(size: theme.spacing.iconSmall, weight: .medium))
                Text(label)
                    .font(theme.typography.caption)
            }
            .foregroundStyle(theme.colors.textSecondary)
            .frame(minWidth: 72, minHeight: 44)
            .padding(.vertical, theme.spacing.s)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

// MARK: - Region Header Overlay

/// Floating header at the top of the map showing the majority region and visible pin count.
///
/// Shows "{Region} · {N} here" when a single region accounts for >50% of visible pins.
/// Hidden (not rendered) when region is indeterminate, viewport is empty, or no region data exists.
private struct RegionHeaderOverlay: View {
    let name: String
    let count: Int

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            Text(name)
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.textPrimary)
            Text(" · \(count) here")
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .padding(.horizontal, theme.spacing.l)
        .padding(.vertical, theme.spacing.m)
        .background(
            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                .fill(theme.colors.surface.opacity(0.85))
        )
        .accessibilityLabel("\(name), \(count) saved places here")
    }
}

// MARK: - Map Place List Content

/// Private subview that owns the @Query filtered by type/priority/status.
///
/// Distinct from Wave 3's FilteredPlaceListContent in PlacesView — named
/// MapPlaceListContent to avoid naming collision.
///
/// Viewport filtering is a post-fetch in-memory bounding-box pass on the
/// @Query results — never via #Predicate optional chains (RESEARCH.md Pitfall 1).
private struct MapPlaceListContent: View {
    let filterState: FilterState
    let visibleRegion: MKCoordinateRegion?
    var onRowTap: (SavedPlace) -> Void = { _ in }

    @Environment(\.theme) private var theme
    @Query private var filteredPlaces: [SavedPlace]

    init(filterState: FilterState, visibleRegion: MKCoordinateRegion?, onRowTap: @escaping (SavedPlace) -> Void = { _ in }) {
        self.filterState = filterState
        self.visibleRegion = visibleRegion
        self.onRowTap = onRowTap

        // SwiftData #Predicate cannot filter on enum types directly — use raw strings.
        let typeRaws = filterState.selectedTypes.map { $0.rawValue }
        let priorityRaws = filterState.selectedPriorities.map { $0.rawValue }
        let showVisited = filterState.showVisited
        let showUnvisited = filterState.showUnvisited

        let predicate = #Predicate<SavedPlace> { place in
            (typeRaws.isEmpty || typeRaws.contains(place.typeRaw)) &&
            (priorityRaws.isEmpty || priorityRaws.contains(place.priorityRaw)) &&
            (showVisited ? true : place.statusRaw != "visited") &&
            (showUnvisited ? true : place.statusRaw == "visited")
        }
        _filteredPlaces = Query(filter: predicate, sort: \.name)
    }

    var body: some View {
        let displayPlaces: [SavedPlace]
        if let region = visibleRegion {
            let minLat = region.center.latitude - region.span.latitudeDelta / 2
            let maxLat = region.center.latitude + region.span.latitudeDelta / 2
            let minLon = region.center.longitude - region.span.longitudeDelta / 2
            let maxLon = region.center.longitude + region.span.longitudeDelta / 2
            displayPlaces = filterByViewport(
                filteredPlaces,
                minLat: minLat,
                maxLat: maxLat,
                minLon: minLon,
                maxLon: maxLon
            )
        } else {
            displayPlaces = filteredPlaces
        }

        return Group {
            if displayPlaces.isEmpty {
                // IN-02: use theme tokens — project rule prohibits hard-coded system fonts/colors.
                Text("No places in this area")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .padding()
            } else {
                ForEach(displayPlaces) { place in
                    Button {
                        onRowTap(place)
                    } label: {
                        PlaceCardView(place: place)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

#Preview {
    SavedPlacesMapView()
        .environment(FilterState())
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
