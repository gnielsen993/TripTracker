//
//  ItineraryDraftView.swift
//  TripTracker
//
//  Draft review screen for both day trips and multi-day itineraries.
//  Day trips: single DaySection (dayNumber 0 / 1).
//  Multi-day: one DaySection per distinct dayNumber in the draft.
//
//  No auto-save (D-13). Manual editing:
//    - EditButton reveals drag handles on stops.
//    - .onMove within a day: reorder stops → updateSortIndexes() + recalculateDriveTimes().
//    - .onDelete (swipe): remove stop → updateSortIndexes() + recalculateDriveTimes().
//    - "Add Stop" button: pick from saved places not already in draft.
//  After any edit: feasibility warnings recalculate; "Unsaved changes" label appears.
//
//  Drive time: haversine estimate first, refined in background via MKDirections
//  (one instance per leg — Pitfall 2). On failure keeps ~estimated (D-07).
//
//  Accessibility: respects @Environment(\.accessibilityReduceMotion) for pill animations.
//

import SwiftUI
import MapKit
import SwiftData
import CoreLocation

@MainActor
@Observable
final class ItineraryDraftViewModel {
    var draft: DraftItinerary
    var isSaving: Bool = false
    var saveError: String? = nil
    var showUnsavedAlert: Bool = false
    var saveCompleted: Bool = false
    var showAddStopSheet: Bool = false
    var isEditMode: Bool = false

    init(draft: DraftItinerary) {
        self.draft = draft
    }

    // MARK: - Derived State

    var isMultiDay: Bool {
        draft.stops.contains { $0.dayNumber > 1 }
    }

    /// Sorted unique day numbers present in the draft.
    var dayNumbers: [Int] {
        Array(Set(draft.stops.map { $0.dayNumber })).sorted()
    }

    /// Stops for a given day number, in sortIndex order.
    func stops(for dayNumber: Int) -> [DraftStop] {
        draft.stops.filter { $0.dayNumber == dayNumber }.sorted { $0.sortIndex < $1.sortIndex }
    }

    /// Index of a stop in the main draft.stops array, by ID.
    func draftIndex(of stop: DraftStop) -> Int? {
        draft.stops.firstIndex { $0.id == stop.id }
    }

    // MARK: - Edit Operations

    /// Removes a stop at the given offset from the draft stop list.
    func deleteStop(at offsets: IndexSet) {
        draft.stops.remove(atOffsets: offsets)
        draft.isModified = true
        updateSortIndexes()
    }

    /// Removes a stop from a specific day's section by offset.
    func deleteStop(for dayNumber: Int, at offsets: IndexSet) {
        let dayStops = stops(for: dayNumber)
        let toRemoveIDs = offsets.map { dayStops[$0].id }
        draft.stops.removeAll { toRemoveIDs.contains($0.id) }
        draft.isModified = true
        updateSortIndexes()
    }

    /// Moves stops within a specific day's section (PLAN-04 / BLOCKER 2 fix).
    ///
    /// Reorders only the target day's stops locally, then rebuilds `draft.stops`
    /// by emitting each day's stops in dayNumber-ascending order — preserving global
    /// day sequence. This replaces the previous `otherStops + dayStops` approach,
    /// which broke cross-day sortIndex ordering because other days were prepended
    /// regardless of their dayNumber.
    func moveStop(for dayNumber: Int, from source: IndexSet, to destination: Int) {
        // Step 1: Reorder the target day's stops locally.
        var dayStops = stops(for: dayNumber)
        dayStops.move(fromOffsets: source, toOffset: destination)

        // Step 2: Build a mutable per-day map from the current draft, replacing the
        //         target day's stops with the newly reordered slice.
        var dayMap: [Int: [DraftStop]] = Dictionary(
            grouping: draft.stops,
            by: { $0.dayNumber }
        )
        dayMap[dayNumber] = dayStops

        // Step 3: Reconstruct draft.stops in ascending dayNumber order so global
        //         day ordering (day 1 < day 2 < day 3 …) is always preserved.
        let sortedDayNumbers = dayMap.keys.sorted()
        draft.stops = sortedDayNumbers.flatMap { dayMap[$0] ?? [] }
        draft.isModified = true
        updateSortIndexes()
    }

    /// Adds a new stop (from the "Add Stop" picker) to the draft.
    func addStop(_ place: SavedPlace, routingService: DefaultRoutingService) {
        guard let coord = place.coordinate else { return }
        // Determine day: for single-day trips, dayNumber = dayNumbers.first ?? 1.
        // For multi-day, append to the last day.
        let targetDay = dayNumbers.last ?? 1
        let targetDayLabel = draft.stops.last(where: { $0.dayNumber == targetDay })?.dayLabel ?? "Day \(targetDay)"

        let prevCoord = draft.stops.last(where: { $0.dayNumber == targetDay })?.coordinate
        let driveSeconds: TimeInterval
        if let prev = prevCoord {
            driveSeconds = routingService.estimatedDriveTime(from: prev, to: coord)
        } else {
            driveSeconds = 0
        }
        let newStop = DraftStop(
            id: UUID(),
            placeID: place.id,
            name: place.name,
            coordinate: coord,
            driveTimeSeconds: driveSeconds,
            isRefined: false,
            dayNumber: targetDay,
            dayLabel: targetDayLabel,
            sortIndex: draft.stops.count
        )
        draft.stops.append(newStop)
        draft.isModified = true
        updateSortIndexes()
    }

    // MARK: - sortIndex Maintenance

    /// Reassigns ascending sortIndex values matching the current display order of draft.stops.
    /// Called after every reorder, add, or remove (D-14 / PLAN-04 sortIndex pattern).
    func updateSortIndexes() {
        for i in draft.stops.indices {
            draft.stops[i].sortIndex = i
        }
    }

    // MARK: - Drive Time Refinement

    /// Refines drive time for a single leg via MKDirections (Pitfall 2: one instance per leg).
    func refineLeg(index: Int, from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async {
        let service = DefaultRoutingService()
        do {
            let refined = try await service.refinedDriveTime(from: from, to: to)
            if index < draft.stops.count {
                draft.stops[index].driveTimeSeconds = refined
                draft.stops[index].isRefined = true
            }
        } catch {
            // D-07: Keep haversine estimate on failure — pill stays ~estimated.
        }
    }

    // MARK: - Feasibility Recalculation

    /// Recomputes feasibility warnings from the current draft state.
    /// Called after any edit so banners update live (D-04).
    /// Uses per-day aggregation so multi-day trips are evaluated day-by-day,
    /// not with all stops flattened (PLAN-03 / BLOCKER 3 fix).
    func recalculateFeasibility() {
        draft.feasibilityWarnings = feasibilityWarnings(for: draft.stops)
    }

    // MARK: - Save

    /// Persists the draft via TripPlanActor.savePlan.
    func saveDraft(modelContainer: ModelContainer) async {
        isSaving = true
        saveError = nil
        do {
            let actor = TripPlanActor(modelContainer: modelContainer)
            try await actor.savePlan(draft)
            saveCompleted = true
        } catch {
            saveError = "Couldn't save your trip. Please try again."
        }
        isSaving = false
    }

    // MARK: - Duplicate Filter

    /// IDs of SavedPlaces already in the draft (for filtering in the add-stop picker).
    var existingPlaceIDs: Set<UUID> {
        Set(draft.stops.map { $0.placeID })
    }
}

// MARK: - ItineraryDraftView

struct ItineraryDraftView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel: ItineraryDraftViewModel
    @State private var showExportSheet = false

    init(draft: DraftItinerary) {
        _viewModel = State(initialValue: ItineraryDraftViewModel(draft: draft))
    }

    private var orderedCoordinates: [CLLocationCoordinate2D] {
        viewModel.draft.stops.compactMap(\.coordinate)
    }

    private var stopNames: [String] {
        viewModel.draft.stops.map(\.name)
    }

    var body: some View {
        let routing = DefaultRoutingService()
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {

                // MARK: Route Map Card (160pt)
                RouteMapView(
                    orderedCoordinates: orderedCoordinates,
                    stopNames: stopNames,
                    fullBleed: false
                )
                .frame(height: 160)  // UI-SPEC documented exception: 160pt map card
                .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.m)

                // MARK: "Unsaved changes" label
                if viewModel.draft.isModified {
                    Text("Unsaved changes")
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.textSecondary)
                        .padding(.horizontal, theme.spacing.m)
                        .padding(.top, theme.spacing.s)
                }

                // MARK: Feasibility Banners
                if !viewModel.draft.feasibilityWarnings.isEmpty {
                    VStack(spacing: theme.spacing.s) {
                        ForEach(viewModel.draft.feasibilityWarnings, id: \.message) { warning in
                            FeasibilityBannerView(warning: warning)
                        }
                    }
                    .padding(.horizontal, theme.spacing.m)
                    .padding(.top, theme.spacing.m)
                }

                // MARK: Stop List — multi-day vs single-day
                if viewModel.isMultiDay {
                    multiDayBody
                } else {
                    singleDayBody
                }

                // MARK: Add Stop Button
                Button {
                    viewModel.showAddStopSheet = true
                } label: {
                    HStack {
                        Image(systemName: "plus.circle")
                            .foregroundStyle(theme.colors.accent)
                        Text("Add Stop")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.accent)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                            .strokeBorder(theme.colors.accent, lineWidth: 1.5)
                    )
                }
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.m)
                .accessibilityLabel("Add Stop")

                // MARK: Save Trip CTA
                Button {
                    Task {
                        await viewModel.saveDraft(modelContainer: modelContext.container)
                    }
                } label: {
                    Group {
                        if viewModel.isSaving {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(theme.colors.background)
                        } else {
                            Text("Save Trip")
                                .font(.system(.body, design: .rounded, weight: .semibold))
                                .foregroundStyle(theme.colors.background)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
                    .padding(.vertical, theme.spacing.s)
                    .background(theme.colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                }
                .disabled(viewModel.isSaving || viewModel.draft.stops.isEmpty)
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.m)
                .padding(.bottom, theme.spacing.xxl)
                .accessibilityLabel("Save Trip")

                if let error = viewModel.saveError {
                    Text(error)
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, theme.spacing.m)
                }
            }
        }
        .background(theme.colors.background)
        .navigationTitle(viewModel.draft.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: theme.spacing.xs) {
                    Text(viewModel.draft.title)
                        .font(theme.typography.headline)
                        .foregroundStyle(theme.colors.textPrimary)
                        .lineLimit(1)
                    draftBadge
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                // Export Route — disabled when <2 stops (D-09 minimum).
                Button {
                    showExportSheet = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(orderedCoordinates.count < 2)
                .accessibilityLabel("Export Route")
                .accessibilityHint(orderedCoordinates.count < 2 ? "Add stops to export a route" : "Open the route in a map app")
            }
            ToolbarItem(placement: .primaryAction) {
                EditButton()
                    .onChange(of: viewModel.isEditMode) { _, _ in }
            }
        }
        .environment(\.editMode, Binding(
            get: { viewModel.isEditMode ? .active : .inactive },
            set: { newMode in viewModel.isEditMode = (newMode == .active) }
        ))
        // Background refine tasks — one MKDirections per leg (Pitfall 2).
        .task {
            await refineDriveTimes()
        }
        // Unsaved-changes alert on back navigation.
        .alert("Save this trip?", isPresented: $viewModel.showUnsavedAlert) {
            Button("Keep Trip") {
                Task {
                    await viewModel.saveDraft(modelContainer: modelContext.container)
                }
            }
            Button("Discard", role: .destructive) {
                dismiss()
            }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("You have unsaved changes to this trip.")
        }
        // D-13: inline spring + haptic on trip-complete (mark-visited surface).
        // The spring animates the save button state change; haptic fires on saveCompleted.
        // No full CelebrationOverlay here — trip-complete is inline-only per D-13 tiered rule.
        .sensoryFeedback(.success, trigger: viewModel.saveCompleted)
        // Dismiss after successful save.
        .onChange(of: viewModel.saveCompleted) { _, completed in
            if completed {
                withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6)) {
                    dismiss()
                }
            }
        }
        // Export trip sheet — adaptive multi-waypoint or ordered-list (D-08/D-09).
        .exportTripSheet(isPresented: $showExportSheet, stops: orderedCoordinates)
        // Add Stop sheet.
        .sheet(isPresented: $viewModel.showAddStopSheet) {
            AddStopPickerView(
                excludedPlaceIDs: viewModel.existingPlaceIDs
            ) { place in
                viewModel.addStop(place, routingService: routing)
                viewModel.recalculateFeasibility()
            }
        }
    }

    // MARK: - Draft Badge

    private var draftBadge: some View {
        Text("Draft")
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.textTertiary)
            .padding(.vertical, theme.spacing.xs)
            .padding(.horizontal, theme.spacing.s)
            .background(theme.colors.surface)
            .clipShape(Capsule())
    }

    // MARK: - Single-Day Body

    private var singleDayBody: some View {
        List {
            ForEach(Array(viewModel.draft.stops.enumerated()), id: \.element.id) { index, stop in
                // Drive time pill between stops.
                if index > 0 {
                    HStack {
                        Spacer()
                        DriveTimePill(
                            seconds: stop.driveTimeSeconds,
                            isRefined: stop.isRefined
                        )
                        .animation(
                            reduceMotion ? .none : .easeInOut(duration: 0.25),
                            value: stop.isRefined
                        )
                        Spacer()
                    }
                    .padding(.vertical, theme.spacing.xs)
                    .listRowSeparator(.hidden)
                    .listRowBackground(theme.colors.background)
                }

                ItineraryStopRow(stop: stop, stopNumber: index + 1, isEditing: viewModel.isEditMode)
                    .listRowSeparator(.hidden)
                    .listRowBackground(theme.colors.background)
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            withAnimation {
                                viewModel.deleteStop(at: IndexSet(integer: index))
                                viewModel.recalculateFeasibility()
                            }
                        } label: {
                            Label("Remove", systemImage: "trash")
                        }
                        .tint(theme.colors.danger)
                    }
            }
            .onMove { source, destination in
                viewModel.draft.stops.move(fromOffsets: source, toOffset: destination)
                viewModel.draft.isModified = true
                viewModel.updateSortIndexes()
                viewModel.recalculateFeasibility()
                Task { await refineDriveTimes() }
            }
            .onDelete { offsets in
                viewModel.deleteStop(at: offsets)
                viewModel.recalculateFeasibility()
            }
        }
        .listStyle(.plain)
        .frame(height: max(CGFloat(viewModel.draft.stops.count) * 72, 100))
        .background(theme.colors.background)
        .padding(.top, theme.spacing.m)
    }

    // MARK: - Multi-Day Body
    //
    // PLAN-04 / BLOCKER 1 fix: The previous implementation used a bare ForEach of
    // DaySection card views inside a ScrollView. DaySection had stored onMove/onDelete
    // closures but never wired them to any SwiftUI modifier — making reorder and delete
    // dead code for multi-day drafts.
    //
    // Chosen approach: a SINGLE List with one Section per dayNumber. Each Section's
    // ForEach attaches .onMove(perform:) (for drag-reorder) and .swipeActions (for
    // swipe-to-delete), matching the working singleDayBody pattern. DaySection is now
    // a pure Section header view — the stop rows live inside the Section's ForEach so
    // SwiftUI can bind .onMove/.onDelete to them directly (research note: these modifiers
    // only work on ForEach inside a List).
    //
    // Structural tradeoff: stops appear inside a grouped List instead of independent
    // rounded-card views. This loses the card-visual per day but is the correct
    // SwiftUI approach for working multi-section .onMove without a UIKit wrapper.
    // See SUMMARY for the full tradeoff discussion.

    private var multiDayBody: some View {
        let totalStops = viewModel.draft.stops.count
        return List {
            ForEach(viewModel.dayNumbers, id: \.self) { dayNum in
                let dayStops = viewModel.stops(for: dayNum)
                let labelBinding = Binding<String>(
                    get: {
                        viewModel.draft.stops.first(where: { $0.dayNumber == dayNum })?.dayLabel ?? "Day \(dayNum)"
                    },
                    set: { newLabel in
                        for i in viewModel.draft.stops.indices where viewModel.draft.stops[i].dayNumber == dayNum {
                            viewModel.draft.stops[i].dayLabel = newLabel
                        }
                        viewModel.draft.isModified = true
                    }
                )

                Section {
                    // Stop rows — ForEach must be a direct List child for .onMove to work.
                    ForEach(Array(dayStops.enumerated()), id: \.element.id) { index, stop in
                        VStack(spacing: 0) {
                            // Drive time pill between stops (not before the first).
                            if index > 0 {
                                HStack {
                                    Spacer()
                                    DriveTimePill(
                                        seconds: stop.driveTimeSeconds,
                                        isRefined: stop.isRefined
                                    )
                                    .animation(
                                        reduceMotion ? .none : .easeInOut(duration: 0.25),
                                        value: stop.isRefined
                                    )
                                    Spacer()
                                }
                                .padding(.vertical, theme.spacing.xs)
                            }
                            ItineraryStopRow(stop: stop, stopNumber: index + 1, isEditing: viewModel.isEditMode)
                        }
                        .listRowSeparator(.hidden)
                        .listRowBackground(theme.colors.background)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                withAnimation {
                                    viewModel.deleteStop(for: dayNum, at: IndexSet(integer: index))
                                    viewModel.recalculateFeasibility()
                                }
                            } label: {
                                Label("Remove", systemImage: "trash")
                            }
                            .tint(theme.colors.danger)
                        }
                    }
                    .onMove { source, destination in
                        viewModel.moveStop(for: dayNum, from: source, to: destination)
                        viewModel.recalculateFeasibility()
                        Task { await refineDriveTimes() }
                    }
                    .onDelete { offsets in
                        viewModel.deleteStop(for: dayNum, at: offsets)
                        viewModel.recalculateFeasibility()
                    }
                } header: {
                    DaySection(
                        dayNumber: dayNum,
                        label: labelBinding,
                        isEditing: viewModel.isEditMode
                    )
                    .listRowInsets(EdgeInsets())
                }
            }
        }
        .listStyle(.insetGrouped)
        .frame(height: max(CGFloat(totalStops) * 72 + CGFloat(viewModel.dayNumbers.count) * 52, 200))
        .background(theme.colors.background)
        .padding(.top, theme.spacing.m)
    }

    // MARK: - Background Drive Time Refinement

    private func refineDriveTimes() async {
        guard !viewModel.draft.stops.isEmpty else { return }
        let stops = viewModel.draft.stops
        // Refine each stop's drive time from its predecessor.
        // Stop 0's drive pill represents origin → stop[0]; origin isn't stored so it stays haversine.
        for i in 1..<stops.count {
            guard let prevCoord = stops[i - 1].coordinate,
                  let currCoord = stops[i].coordinate else { continue }
            await viewModel.refineLeg(index: i, from: prevCoord, to: currCoord)
        }
    }
}

// MARK: - Add Stop Picker Sheet

/// Sheet for selecting a saved place not already in the draft.
private struct AddStopPickerView: View {
    let excludedPlaceIDs: Set<UUID>
    let onSelect: (SavedPlace) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @Query(sort: \SavedPlace.name) private var allPlaces: [SavedPlace]

    private var availablePlaces: [SavedPlace] {
        allPlaces.filter { !excludedPlaceIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if availablePlaces.isEmpty {
                    ContentUnavailableView(
                        "No more places",
                        systemImage: "mappin.slash",
                        description: Text("All your saved places are already in this trip.")
                    )
                } else {
                    List(availablePlaces) { place in
                        Button {
                            onSelect(place)
                            dismiss()
                        } label: {
                            PlaceCardView(place: place)
                                .padding(.vertical, theme.spacing.xs)
                        }
                        .buttonStyle(.plain)
                        .listRowSeparator(.hidden)
                        .listRowBackground(theme.colors.background)
                    }
                    .listStyle(.plain)
                    .background(theme.colors.background)
                }
            }
            .navigationTitle("Add a Stop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .background(theme.colors.background)
        }
    }
}
