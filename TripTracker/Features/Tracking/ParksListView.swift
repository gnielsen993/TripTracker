//
//  ParksListView.swift
//  TripTracker
//
//  Parks tab content: browse national parks, mark as visited, see visited badge.
//
//  Structure mirrors PlacesView.swift (Phase 2) — @Query lives in the private
//  ParksListContent subview so it can rebuild without SwiftUI view identity tricks.
//  Sort is applied in-memory (visited-first, then alphabetical).
//
//  Loading/error states are driven by the parent TrackingView via isLoading/errorMessage
//  parameters — the NPS network layer lives in TrackingViewModel/NPSDataActor, not here.
//
//  UI-SPEC §4 Parks tab, §6 ParkDetailSheet, Loading & Empty States, Copywriting Contract.
//

import SwiftUI
import SwiftData

// MARK: - Parks List View

struct ParksListView: View {
    /// Set to true while NPSDataActor is fetching (drives ProgressView overlay).
    let isLoading: Bool
    /// Non-nil when the most recent NPS fetch failed (drives error state).
    let errorMessage: String?
    /// Pull-to-refresh triggers this closure — parent re-fetches via NPSDataActor.
    let onRefresh: () async -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                if isLoading {
                    // NPS API first load — spinner + label (UI-SPEC Loading & Empty States)
                    VStack(spacing: theme.spacing.m) {
                        ProgressView()
                        Text("Loading national parks…")
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, theme.spacing.xxl)
                } else if let errorMessage {
                    // NPS fetch error — refreshable error state (T-03-24)
                    VStack(spacing: theme.spacing.m) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 36)) // intentional: medium icon
                            .foregroundStyle(theme.colors.textTertiary)
                        Text("Couldn't load parks")
                            .font(theme.typography.headline)
                            .foregroundStyle(theme.colors.textPrimary)
                        Text("Check your connection and pull to refresh.")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, theme.spacing.xl)
                        Text(errorMessage)
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.textTertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, theme.spacing.xl)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, theme.spacing.xxl)
                } else {
                    ParksListContent()
                }
            }
        }
        .refreshable {
            await onRefresh()
        }
    }
}

// MARK: - Parks List Content

/// Private subview that owns @Query so NationalPark changes reactively drive the list.
/// Visited-first then alphabetical sort is applied in-memory (post-fetch).
private struct ParksListContent: View {
    @Query(sort: \NationalPark.name) private var parks: [NationalPark]
    @State private var selectedPark: NationalPark?
    @Environment(\.theme) private var theme

    var body: some View {
        let sorted = parks.sorted { a, b in
            if a.isVisited != b.isVisited { return a.isVisited }
            return a.name < b.name
        }

        Group {
            if parks.isEmpty {
                // Parks loaded but empty — shown while cache is being primed
                VStack(spacing: theme.spacing.l) {
                    Image(systemName: "building.columns.fill")
                        .font(.system(size: theme.spacing.iconLarge))
                        .foregroundStyle(theme.colors.textTertiary)
                    Text("No parks visited yet")
                        .font(theme.typography.headline)
                        .foregroundStyle(theme.colors.textPrimary)
                    Text("Mark national parks as visited to track your progress.")
                        .font(theme.typography.body)
                        .foregroundStyle(theme.colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, theme.spacing.xl)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, theme.spacing.xxl)
            } else {
                ForEach(sorted) { park in
                    ParkRowView(park: park)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedPark = park
                        }
                        .accessibilityLabel("\(park.name), \(park.states), \(park.isVisited ? "Visited" : "Not visited")")

                    Divider()
                        .background(theme.colors.border)
                        .padding(.leading, theme.spacing.l + 28) // indent past icon
                }
            }
        }
        .sheet(item: $selectedPark) { park in
            ParkDetailSheet(park: park)
        }
    }
}

// MARK: - Park Row View

private struct ParkRowView: View {
    let park: NationalPark
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            // Icon — accent tint if visited, textTertiary if not
            Image(systemName: "building.columns.fill")
                .font(theme.typography.headline)
                .foregroundStyle(park.isVisited ? theme.colors.accent : theme.colors.textTertiary)
                .frame(width: 28)

            // Name + state
            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                Text(park.name)
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.textPrimary)
                Text(park.states)
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }

            Spacer()

            // Visited badge
            if park.isVisited {
                Text("Visited")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.accent)
                    .padding(.vertical, theme.spacing.xs)
                    .padding(.horizontal, theme.spacing.m)
                    .background(
                        Capsule()
                            .fill(theme.colors.accentMuted)
                    )
            }
        }
        .padding(.horizontal, theme.spacing.l)
        .padding(.vertical, theme.spacing.m)
        .frame(minHeight: 44)
        .background(theme.colors.surface)
    }
}
