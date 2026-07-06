//
//  FilterState.swift
//  TripTracker
//
//  Shared session-only filter state for the Map and Places tabs.
//  Injected via .environment() at app root (see TripTrackerApp).
//  Mirrors the ThemeManager pattern — @Observable @MainActor final class —
//  but intentionally has NO @AppStorage or UserDefaults backing.
//  Filters reset on each session; they are tab-navigation-level UI state,
//  not user preferences that should persist across launches.
//

import Observation

/// Shared, session-scoped filter state for saved-place views.
///
/// Inject at app root via `.environment(filterState)` and read in Map/Places
/// feature views. All mutations are @MainActor-safe because the class is bound
/// to the main actor. No persistence — filters start at defaults every launch.
@Observable
@MainActor
final class FilterState {

    // MARK: - Filter Properties
    // Property names are asserted by FilterStateTests — do not rename.

    /// Place type selection filter. Empty means "show all types".
    var selectedTypes: Set<PlaceType> = []

    /// Priority filter. Empty means "show all priorities".
    var selectedPriorities: Set<PlacePriority> = []

    /// When false, visited places are hidden from the list/map.
    var showVisited: Bool = true

    /// When false, unvisited (saved-only) places are hidden from the list/map.
    var showUnvisited: Bool = true

    // MARK: - Region & Search (Phase 9)

    /// Active region chip selection. Session-scoped: resets to nil every launch.
    /// Written by RegionChipRail; read by SavedPlacesMapView and PlacesView.
    var regionFilter: CanonicalRegion? = nil

    /// Live search text from PlacesView .searchable modifier.
    /// Session-scoped. Empty string means "no search active".
    var searchText: String = ""

    // MARK: - Derived State

    /// True when any filter deviates from its default value.
    ///
    /// Views can use this to show a "Clear Filters" badge or button.
    var hasActiveFilters: Bool {
        !selectedTypes.isEmpty || !selectedPriorities.isEmpty
            || !showVisited || !showUnvisited
            || regionFilter != nil || !searchText.isEmpty
    }

    // MARK: - Actions

    /// Resets all filters to their default (pass-through) values.
    func clearAll() {
        selectedTypes = []
        selectedPriorities = []
        showVisited = true
        showUnvisited = true
        regionFilter = nil
        searchText = ""
    }
}
