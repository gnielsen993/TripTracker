//
//  PlannerView.swift
//  TripTracker
//
//  Trip list: empty state + "Plan a Trip" CTA, then a List of TripCardView rows.
//  Toolbar "+" opens a trip-type confirmation dialog (Day Trip / Multi-Day).
//  Multi-Day routes to a placeholder until Plan 05-03.
//

import SwiftUI
import SwiftData

struct PlannerView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TripPlan.createdAt, order: .reverse) private var trips: [TripPlan]

    @State private var showTripTypeDialog = false
    @State private var showDayTripSetup = false
    @State private var showMultiDaySetup = false

    var body: some View {
        NavigationStack {
            Group {
                if trips.isEmpty {
                    emptyState
                } else {
                    tripList
                }
            }
            .navigationTitle("Planner")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showTripTypeDialog = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Plan a new trip")
                }
            }
            .confirmationDialog("Plan a Trip", isPresented: $showTripTypeDialog) {
                Button("Day Trip") {
                    showDayTripSetup = true
                }
                Button("Multi-Day") {
                    showMultiDaySetup = true
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("What kind of trip do you want to plan?")
            }
            .sheet(isPresented: $showDayTripSetup) {
                DayTripSetupView()
            }
            .sheet(isPresented: $showMultiDaySetup) {
                MultiDaySetupView()
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: theme.spacing.l) {
            Image(systemName: "map")
                .font(.system(size: 52))
                .foregroundStyle(theme.colors.textTertiary)

            VStack(spacing: theme.spacing.s) {
                Text("No trips yet")
                    .font(theme.typography.title)
                    .foregroundStyle(theme.colors.textPrimary)

                Text("Generate a day trip from places near you, or build a multi-day adventure from a region.")
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, theme.spacing.xl)
            }

            Button {
                showTripTypeDialog = true
            } label: {
                Text("Plan a Trip")
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(minWidth: 180)
                    .padding(.vertical, theme.spacing.m)
                    .padding(.horizontal, theme.spacing.xl)
                    .background(theme.colors.accent)
                    .clipShape(Capsule())
            }
            .accessibilityLabel("Plan a Trip")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.colors.background)
    }

    // MARK: - Trip List

    private var tripList: some View {
        List {
            ForEach(trips) { trip in
                // Plan 04 builds TripDetailView — placeholder NavigationLink for now.
                NavigationLink(destination: TripDetailPlaceholderView(trip: trip)) {
                    TripCardView(trip: trip)
                }
                .listRowInsets(EdgeInsets(
                    top: theme.spacing.xs,
                    leading: theme.spacing.m,
                    bottom: theme.spacing.xs,
                    trailing: theme.spacing.m
                ))
                .listRowBackground(theme.colors.background)
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .background(theme.colors.background)
    }
}

// MARK: - TripDetail Placeholder (Plan 04)

/// Temporary placeholder shown when tapping a trip card until Plan 04 ships TripDetailView.
private struct TripDetailPlaceholderView: View {
    let trip: TripPlan
    @Environment(\.theme) private var theme

    var body: some View {
        ContentUnavailableView(
            trip.title.isEmpty ? "Untitled Trip" : trip.title,
            systemImage: "map",
            description: Text("Full trip detail view ships in Plan 04.")
        )
        .navigationTitle(trip.title.isEmpty ? "Trip" : trip.title)
        .background(theme.colors.background)
    }
}
