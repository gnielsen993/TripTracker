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

    var body: some View {
        NavigationStack {
            Group {
                if allPlaces.isEmpty {
                    // Empty state: user has no saved places yet
                    VStack(spacing: theme.spacing.l) {
                        Image(systemName: "mappin.and.ellipse")
                            .font(.system(size: 48))
                            .foregroundStyle(theme.colors.textTertiary)
                        Text("No places saved yet")
                            .font(theme.typography.headline)
                            .foregroundStyle(theme.colors.textPrimary)
                        Text("Save your first place to start building your adventure map.")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, theme.spacing.xl)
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
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(theme.colors.background)
                } else {
                    // Filter chips header + dynamically filtered list
                    VStack(spacing: 0) {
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
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext

    init(filterState: FilterState) {
        // Capture filter state values into local constants before entering #Predicate.
        // #Predicate cannot capture @Observable properties directly — they must be
        // plain local values (String / Bool) captured in the closure (Pitfall 3).
        let typeRaws = filterState.selectedTypes.isEmpty
            ? PlaceType.allCases.map(\.rawValue)
            : Array(filterState.selectedTypes.map(\.rawValue))
        let priorityRaws = filterState.selectedPriorities.isEmpty
            ? PlacePriority.allCases.map(\.rawValue)
            : Array(filterState.selectedPriorities.map(\.rawValue))
        let showVisited = filterState.showVisited
        let showUnvisited = filterState.showUnvisited

        _places = Query(filter: #Predicate<SavedPlace> { place in
            typeRaws.contains(place.typeRaw)
                && priorityRaws.contains(place.priorityRaw)
                && (
                    (showVisited && place.statusRaw == "visited")
                    || (showUnvisited && (place.statusRaw == "saved" || place.statusRaw == "planned"))
                )
        }, sort: \.name)
    }

    var body: some View {
        if places.isEmpty {
            EmptyFilterState()
        } else {
            List {
                ForEach(places) { place in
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
                .font(.system(size: 48))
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
