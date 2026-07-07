//
//  TrailsListView.swift
//  TripTracker
//
//  Trails tab content: browse seeded trails, mark as completed, see completed badge.
//
//  Structure mirrors ParksListView.swift exactly — substitute Trail/isCompleted for
//  NationalPark/isVisited. Trails are seeded from bundled JSON by TrailSeedLoader
//  (03-05) — no network loading/error states needed here.
//
//  @Query lives in the private TrailsListContent subview so Trail changes reactively
//  drive the list without manual refresh. Sort: completed-first, then alphabetical.
//
//  UI-SPEC §4 Trails tab, §7 TrailDetailSheet, Copywriting Contract.
//

import SwiftUI
import SwiftData

// MARK: - Trails List View

struct TrailsListView: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                TrailsListContent()
            }
        }
    }
}

// MARK: - Trails List Content

/// Private subview that owns @Query so Trail changes reactively drive the list.
/// Completed-first then alphabetical sort is applied in-memory (post-fetch).
private struct TrailsListContent: View {
    @Query(sort: \Trail.name) private var trails: [Trail]
    @State private var selectedTrail: Trail?
    @Environment(\.theme) private var theme

    var body: some View {
        let sorted = trails.sorted { a, b in
            if a.isCompleted != b.isCompleted { return a.isCompleted }
            return a.name < b.name
        }

        Group {
            if trails.isEmpty {
                // No trails seeded or loaded yet
                VStack(spacing: theme.spacing.l) {
                    Image(systemName: "figure.hiking")
                        .font(.system(size: theme.spacing.iconLarge))
                        .foregroundStyle(theme.colors.textTertiary)
                    Text("No trails completed yet")
                        .font(theme.typography.headline)
                        .foregroundStyle(theme.colors.textPrimary)
                    Text("Browse trails and mark them as you complete them.")
                        .font(theme.typography.body)
                        .foregroundStyle(theme.colors.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, theme.spacing.xl)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, theme.spacing.xxl)
            } else {
                ForEach(sorted) { trail in
                    TrailRowView(trail: trail)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedTrail = trail
                        }
                        .accessibilityLabel("\(trail.name), \(trail.region), \(trail.isCompleted ? "Completed" : "Not completed")")

                    Divider()
                        .background(theme.colors.border)
                        .padding(.leading, theme.spacing.l + 28) // indent past icon
                }
            }
        }
        .sheet(item: $selectedTrail) { trail in
            TrailDetailSheet(trail: trail)
        }
    }
}

// MARK: - Trail Row View

private struct TrailRowView: View {
    let trail: Trail
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            // Icon — accent tint if completed, textTertiary if not
            Image(systemName: "figure.hiking")
                .font(theme.typography.headline)
                .foregroundStyle(trail.isCompleted ? theme.colors.accent : theme.colors.textTertiary)
                .frame(width: 28)

            // Name + region
            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                Text(trail.name)
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.textPrimary)
                Text(trail.region)
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }

            Spacer()

            // Completed badge
            if trail.isCompleted {
                Text("Completed")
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
