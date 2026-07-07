//
//  TripDetailView.swift
//  TripTracker
//
//  Read-only detail view for a saved TripPlan.
//  Displays: full-bleed route map, stop list, "Export Route", and "Mark Trip Complete".
//
//  D-08/D-09: Export uses MapExportService via ExportTripSheet (URL-scheme-only, adaptive format).
//  D-15: "Mark Trip Complete" calls TripPlanActor.markComplete — sets each stop's SavedPlace.status
//        to .visited and stamps the trip end date. Reuses the existing markVisited semantics.
//  T-05-15: nil savedPlaceID lookups guarded by Set filter — missing places skipped, not crashed.
//  Theme: all colors/spacing/radii via theme tokens — no hardcoded values.
//  Accessibility: 44pt min touch targets, system confirmationDialogs, VoiceOver labels.
//

import SwiftUI
import SwiftData
import CoreLocation

struct TripDetailView: View {
    let trip: TripPlan

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext

    // Fetch all SavedPlaces for coordinate + name lookup from ItineraryItem.savedPlaceID.
    @Query(sort: \SavedPlace.name) private var allPlaces: [SavedPlace]

    @State private var showExportSheet = false
    @State private var showCompleteConfirmation = false
    @State private var isMarkingComplete = false
    @State private var markCompleteError: String? = nil
    @State private var showSuccessBadge = false

    // MARK: - Derived State

    private var orderedItems: [ItineraryItem] {
        trip.orderedItems
    }

    private var placesByID: [UUID: SavedPlace] {
        Dictionary(uniqueKeysWithValues: allPlaces.map { ($0.id, $0) })
    }

    private var routeCoordinates: [CLLocationCoordinate2D] {
        orderedItems.compactMap { item in
            placesByID[item.savedPlaceID]?.coordinate
        }
    }

    private var stopNames: [String] {
        orderedItems.map { item in
            placesByID[item.savedPlaceID]?.name ?? "Stop"
        }
    }

    private var stopCount: Int { orderedItems.count }

    private var isMultiDay: Bool {
        orderedItems.contains { $0.dayNumber > 1 }
    }

    private var distinctDayNumbers: [Int] {
        Array(Set(orderedItems.map { $0.dayNumber })).sorted()
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {

                // MARK: Full-bleed Route Map
                RouteMapView(
                    orderedCoordinates: routeCoordinates,
                    stopNames: stopNames,
                    fullBleed: false
                )
                .frame(height: 220)  // UI-SPEC documented exception: tall map card in detail view
                .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.m)

                // MARK: Trip Meta (stop count, completion status)
                HStack(spacing: theme.spacing.s) {
                    Text("\(stopCount) \(stopCount == 1 ? "stop" : "stops")")
                        .font(theme.typography.callout)
                        .foregroundStyle(theme.colors.textSecondary)

                    if trip.isCompleted {
                        completedBadge
                    }
                }
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.s)

                // MARK: Stop List
                if isMultiDay {
                    multiDayStopList
                } else {
                    singleDayStopList
                }

                // MARK: Success Badge (after mark-complete)
                if showSuccessBadge {
                    HStack(spacing: theme.spacing.s) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(theme.colors.success)
                        Text("Trip complete — \(stopCount) \(stopCount == 1 ? "place" : "places") visited")
                            .font(theme.typography.callout)
                            .foregroundStyle(theme.colors.success)
                    }
                    .padding(theme.spacing.m)
                    .background(theme.colors.success.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                    .padding(.horizontal, theme.spacing.m)
                    .padding(.top, theme.spacing.m)
                    .accessibilityLabel("Trip complete. \(stopCount) places marked visited.")
                }

                if let error = markCompleteError {
                    Text(error)
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, theme.spacing.m)
                        .padding(.top, theme.spacing.s)
                }

                // MARK: Bottom Actions
                VStack(spacing: theme.spacing.m) {
                    // Export Route button — always visible.
                    Button {
                        showExportSheet = true
                    } label: {
                        HStack(spacing: theme.spacing.s) {
                            Image(systemName: "square.and.arrow.up")
                            Text("Export Route")
                                .font(.system(.body, design: .rounded, weight: .semibold))
                        }
                        .foregroundStyle(theme.colors.accent)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
                        .overlay(
                            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                                .strokeBorder(theme.colors.accent, lineWidth: 1.5)
                        )
                    }
                    .disabled(routeCoordinates.count < 2)
                    .accessibilityLabel("Export Route")
                    .accessibilityHint(routeCoordinates.count < 2 ? "Add stops to export a route" : "Open the route in a map app")

                    // Mark Trip Complete — only shown if trip is not yet complete.
                    if !trip.isCompleted {
                        Button {
                            showCompleteConfirmation = true
                        } label: {
                            Group {
                                if isMarkingComplete {
                                    ProgressView()
                                        .progressViewStyle(.circular)
                                        .tint(theme.colors.background)
                                } else {
                                    Text("Mark Trip Complete")
                                        .font(.system(.body, design: .rounded, weight: .semibold))
                                        .foregroundStyle(theme.colors.background)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
                            .padding(.vertical, theme.spacing.s)
                            .background(isMarkingComplete ? theme.colors.accent.opacity(0.6) : theme.colors.accent)
                            .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                        }
                        .disabled(isMarkingComplete)
                        .accessibilityLabel("Mark Trip Complete")
                        .accessibilityHint("Updates visited status for all \(stopCount) stops")
                    }
                }
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.xl)
                .padding(.bottom, theme.spacing.xxl)
            }
        }
        .background(theme.colors.background)
        .navigationTitle(trip.title.isEmpty ? "Trip" : trip.title)
        .navigationBarTitleDisplayMode(.large)
        // Export trip confirmation dialog.
        .exportTripSheet(isPresented: $showExportSheet, stops: routeCoordinates)
        // Mark trip complete confirmation dialog.
        .confirmationDialog(
            "Mark \(trip.title.isEmpty ? "Trip" : trip.title) complete?",
            isPresented: $showCompleteConfirmation
        ) {
            Button("Mark Complete") {
                Task { await markTripComplete() }
            }
            Button("Keep Planning", role: .cancel) {}
        } message: {
            Text("This will update the visited status of all \(stopCount) \(stopCount == 1 ? "stop" : "stops").")
        }
    }

    // MARK: - Single-Day Stop List

    private var singleDayStopList: some View {
        VStack(spacing: 0) {
            ForEach(Array(orderedItems.enumerated()), id: \.element.id) { index, item in
                let place = placesByID[item.savedPlaceID]
                let name = place?.name ?? "Stop \(index + 1)"

                // Drive time pill between stops.
                if index > 0 {
                    HStack {
                        Spacer()
                        DriveTimePill(
                            seconds: item.estimatedDriveTimeSeconds,
                            isRefined: item.isRefined
                        )
                        Spacer()
                    }
                    .padding(.vertical, theme.spacing.xs)
                }

                SavedTripStopRow(
                    stopNumber: index + 1,
                    name: name,
                    isVisited: place?.status == .visited
                )
                .padding(.horizontal, theme.spacing.m)
            }
        }
        .padding(.top, theme.spacing.m)
    }

    // MARK: - Multi-Day Stop List

    @ViewBuilder
    private var multiDayStopList: some View {
        ForEach(distinctDayNumbers, id: \.self) { dayNum in
            let dayItems = orderedItems.filter { $0.dayNumber == dayNum }
            let label = dayItems.first?.dayLabel ?? "Day \(dayNum)"

            VStack(alignment: .leading, spacing: 0) {
                // Day header
                HStack(spacing: theme.spacing.s) {
                    ZStack {
                        RoundedRectangle(cornerRadius: theme.radii.sm, style: .continuous)
                            .fill(theme.colors.accentMuted)
                            .frame(width: 28, height: 28)
                        Text("\(dayNum)")
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.accent)
                    }
                    Text(label.isEmpty ? "Day \(dayNum)" : label)
                        .font(theme.typography.headline)
                        .foregroundStyle(theme.colors.textPrimary)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, theme.spacing.l)
                .padding(.vertical, theme.spacing.m)

                ForEach(Array(dayItems.enumerated()), id: \.element.id) { index, item in
                    let place = placesByID[item.savedPlaceID]
                    let name = place?.name ?? "Stop \(index + 1)"

                    if index > 0 {
                        HStack {
                            Spacer()
                            DriveTimePill(
                                seconds: item.estimatedDriveTimeSeconds,
                                isRefined: item.isRefined
                            )
                            Spacer()
                        }
                        .padding(.vertical, theme.spacing.xs)
                    }

                    SavedTripStopRow(
                        stopNumber: index + 1,
                        name: name,
                        isVisited: place?.status == .visited
                    )
                    .padding(.horizontal, theme.spacing.l)
                }
            }
            .background(theme.colors.surface)
            .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
            .padding(.horizontal, theme.spacing.m)
            .padding(.top, theme.spacing.m)
        }
    }

    // MARK: - Completed Badge

    private var completedBadge: some View {
        Text("Complete")
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.success)
            .padding(.vertical, theme.spacing.xs)
            .padding(.horizontal, theme.spacing.s)
            .background(theme.colors.success.opacity(0.18))
            .clipShape(Capsule())
    }

    // MARK: - Mark Complete Action

    @MainActor
    private func markTripComplete() async {
        isMarkingComplete = true
        markCompleteError = nil
        defer { isMarkingComplete = false }

        do {
            let actor = TripPlanActor(modelContainer: modelContext.container)
            let planID = trip.persistentModelID
            let endDate = Date()
            try await actor.markComplete(planID, endDate: endDate)
            withAnimation(.easeInOut(duration: 0.3)) {
                showSuccessBadge = true
            }
        } catch {
            markCompleteError = "Couldn't mark the trip complete. Please try again."
        }
    }
}

// MARK: - SavedTripStopRow

/// Read-only stop row for TripDetailView (saved trips, not drafts).
/// Shows stop number, place name, and a checkmark badge if the place is visited.
private struct SavedTripStopRow: View {
    let stopNumber: Int
    let name: String
    let isVisited: Bool

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            // Stop number circle
            ZStack {
                Circle()
                    .fill(isVisited ? theme.colors.success.opacity(0.18) : theme.colors.accentMuted)
                    .frame(width: 32, height: 32)
                if isVisited {
                    Image(systemName: "checkmark")
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.success)
                } else {
                    Text("\(stopNumber)")
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.accent)
                }
            }

            // Place name
            Text(name)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()
        }
        .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
        .padding(.vertical, theme.spacing.s)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stop \(stopNumber): \(name)\(isVisited ? ", visited" : "")")
    }
}
