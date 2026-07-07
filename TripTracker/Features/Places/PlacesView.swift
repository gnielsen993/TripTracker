//
//  PlacesView.swift
//  TripTracker
//
//  Places tab: shows all saved places in a filtered list using shared FilterState.
//  FilterState is injected via .environment() at app root so filter changes on
//  the Map tab are immediately reflected here (D-07).
//
//  @Query lives in FilteredPlaceListContent (private subview) so it can rebuild
//  its #Predicate from FilterState values at init time — this is the required
//  pattern when @Observable state drives @Query (RESEARCH.md Pattern 1 / Pitfall 3).
//

import SwiftUI
import SwiftData

struct PlacesView: View {
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    // Unfiltered count for empty-state detection only.
    // The actual filtered list lives in FilteredPlaceListContent.
    @Query private var allPlaces: [SavedPlace]
    @State private var isAddingPlace: Bool = false
    // First-launch onboarding tip card flag (P2-5). Key defined in AppStorageKeys
    // to prevent key-collision bugs (Pitfall 7 / RESEARCH.md Pattern 7).
    @AppStorage(AppStorageKeys.hasSeenImportTip) private var hasSeenImportTip: Bool = false

    var body: some View {
        // @Bindable wrapping allows binding to @Observable FilterState properties
        // via $fs.searchText in .searchable (Pitfall 3 / PATTERNS.md).
        @Bindable var fs = filterState
        NavigationStack {
            Group {
                if allPlaces.isEmpty {
                    // Empty state: user has no saved places yet
                    ScrollView {
                        VStack(spacing: theme.spacing.l) {
                            Image(systemName: "mappin.and.ellipse")
                                .font(.system(size: theme.spacing.iconLarge))
                                .foregroundStyle(theme.colors.textTertiary)
                            Text("No places saved yet")
                                .font(theme.typography.headline)
                                .foregroundStyle(theme.colors.textPrimary)
                            Text("Save your first place to start building your adventure map.")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, theme.spacing.xl)
                            // First-launch import tip card (P2-5).
                            // Shown only on first launch (hasSeenImportTip == false).
                            // Dismissing sets the @AppStorage flag and the card never reappears.
                            if !hasSeenImportTip {
                                ImportTipCard {
                                    withAnimation {
                                        hasSeenImportTip = true
                                    }
                                }
                            }
                            Button("Add Your First Place") { isAddingPlace = true }
                                .font(theme.typography.headline)
                                .foregroundStyle(theme.colors.background)
                                .padding(.vertical, theme.spacing.l)
                                .padding(.horizontal, theme.spacing.xl)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.radii.md)
                                        .fill(theme.colors.accent)
                                )
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, theme.spacing.xl)
                    }
                    .background(theme.colors.background)
                } else {
                    // Region filter pill (dismissible) + filter chips + filtered grouped list
                    VStack(spacing: 0) {
                        // WR-07: remove the outer nil-check; RegionFilterPill already guards
                        // on `if let active = filterState.regionFilter` internally. The outer
                        // `!= nil` created two layers of the same guard that had to stay in sync.
                        HStack {
                            RegionFilterPill()
                                .padding(.horizontal, theme.spacing.l)
                                .padding(.top, theme.spacing.xs)
                            Spacer()
                        }
                        FilterChipRow()
                            .padding(.top, theme.spacing.s)
                        FilteredPlaceListContent(filterState: filterState)
                    }
                }
            }
            .navigationTitle("Places")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        isAddingPlace = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .tint(theme.colors.accent)
                    .accessibilityLabel("Add Place")
                }
            }
            .background(theme.colors.background)
            // .searchable attached to NavigationStack (not to the List — Pitfall 6).
            // Binds to filterState.searchText; tint theme token for cursor/cancel (D-11).
            .searchable(
                text: $fs.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search places"
            )
            .tint(theme.colors.accent)
        }
        .sheet(isPresented: $isAddingPlace) {
            AddPlaceView()
        }
    }
}

// MARK: - Filtered Place List Content
//
// Named FilteredPlaceListContent (not PlaceListContent) to avoid collision with
// MapPlaceListContent in SavedPlacesMapView. Both private subviews use the same
// @Query-subview-init pattern but FilteredPlaceListContent omits viewport bounds.

private struct FilteredPlaceListContent: View {
    @Query private var places: [SavedPlace]
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext

    init(filterState: FilterState) {
        // Capture filter state values into local constants before entering #Predicate.
        // #Predicate cannot capture @Observable properties directly — they must be
        // plain local values (String / Bool) captured in the closure (Pitfall 3).
        //
        // Use the same empty-array short-circuit pattern as MapPlaceListContent —
        // do NOT expand to allCases, which hardcodes status raw values and silently
        // excludes future statuses (CR-01).
        //
        // NOTE: Region filter and search text are applied in-memory in the body
        // computed properties (filteredByRegion / filteredBySearch) rather than
        // inside #Predicate. The compound predicate (type+priority+status+region+search)
        // causes a Swift compiler type-check timeout ("expression too complex") when
        // all six clauses are combined in a single #Predicate. Splitting at the
        // @Query/#Predicate boundary and applying region+search post-query is
        // architecturally equivalent (AND semantics preserved, D-12) and avoids
        // the compiler limitation.
        let typeRaws = filterState.selectedTypes.map(\.rawValue)
        let priorityRaws = filterState.selectedPriorities.map(\.rawValue)
        let showVisited = filterState.showVisited
        let showUnvisited = filterState.showUnvisited

        _places = Query(filter: #Predicate<SavedPlace> { place in
            (typeRaws.isEmpty || typeRaws.contains(place.typeRaw))
                && (priorityRaws.isEmpty || priorityRaws.contains(place.priorityRaw))
                && (showVisited ? true : place.statusRaw != "visited")
                && (showUnvisited ? true : place.statusRaw == "visited")
        }, sort: \.name)
    }

    // MARK: - In-memory region + search filtering (09-04)
    //
    // Region and search filters are applied post-@Query (AND semantics, D-12).
    // They cannot be added to the #Predicate above without hitting a Swift compiler
    // type-check timeout on the compound expression. The AND semantics are preserved:
    // this computed property is evaluated from @Query results (already type/priority/status
    // filtered) and further narrows by region then search.

    private var regionAndSearchFiltered: [SavedPlace] {
        let regionFilter = filterState.regionFilter
        let q = filterState.searchText.trimmingCharacters(in: .whitespaces)
        return places.filter { place in
            // Region filter — CR-03 fix: use stateCode-first OR countryCode-only logic,
            // mirroring the chip derivation in RegionChip.placeCount and cameraRegion.
            //
            // The prior AND approach (`stateCode match AND countryCode match`) silently
            // hides US-state places whose countryCode is nil (legacy saves captured before
            // RegionResolver ran), because nil != "US" fails the AND. D-02 requires nothing
            // be silently hidden, so we match the chip vocabulary exactly:
            //   • US state chip → match stateCode only (countryCode may be nil for legacy saves)
            //   • Non-US country chip → match countryCode only
            //   • No filter → all places pass
            let passesRegion: Bool
            if let sc = regionFilter?.stateCode {
                passesRegion = place.stateCode == sc
            } else if let cc = regionFilter?.countryCode {
                passesRegion = place.countryCode == cc
            } else {
                passesRegion = true
            }
            guard passesRegion else { return false }
            // Search filter — AND semantics (D-12): empty short-circuits
            return placeMatchesSearch(place, query: q)
        }
    }

    private var groupedPlaces: [(sectionTitle: String, places: [SavedPlace])] {
        let grouped = Dictionary(grouping: regionAndSearchFiltered) { place -> String in
            groupSectionTitle(for: place)
        }
        return grouped.map { (sectionTitle: $0.key, places: $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.sectionTitle < $1.sectionTitle }
    }

    var body: some View {
        let filtered = regionAndSearchFiltered
        if filtered.isEmpty {
            if places.isEmpty {
                EmptyFilterState()
            } else {
                // Has places but search/region returned nothing
                EmptySearchState()
            }
        } else {
            List {
                ForEach(groupedPlaces, id: \.sectionTitle) { section in
                    Section {
                        ForEach(section.places) { place in
                            NavigationLink(destination: PlaceDetailView(place: place)) {
                                PlaceCardView(place: place)
                            }
                            .listRowBackground(theme.colors.surface)
                            .listRowInsets(EdgeInsets(
                                top: theme.spacing.s,
                                leading: theme.spacing.l,
                                bottom: theme.spacing.s,
                                trailing: theme.spacing.l
                            ))
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    modelContext.delete(place)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    } header: {
                        Text("\(section.sectionTitle) (\(section.places.count))")
                            .font(theme.typography.headline)
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.colors.background)
            .listStyle(.plain)
        }
    }
}

// MARK: - Empty Filter State

private struct EmptyFilterState: View {
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: theme.spacing.l) {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: theme.spacing.iconLarge))
                .foregroundStyle(theme.colors.textTertiary)
            Text("No places match")
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.textPrimary)
            Text("Try removing a filter to see more places.")
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, theme.spacing.xl)
            Button("Clear Filters") {
                filterState.clearAll()
            }
            .font(theme.typography.body)
            .foregroundStyle(theme.colors.accent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.colors.background)
    }
}

// MARK: - Empty Search State

private struct EmptySearchState: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: theme.spacing.l) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: theme.spacing.iconLarge))
                .foregroundStyle(theme.colors.textTertiary)
            Text("No matches")
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.textPrimary)
            Text("Try a different name, region, or city.")
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, theme.spacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.colors.background)
    }
}
