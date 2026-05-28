//
//  StatsView.swift
//  TripTracker
//
//  Horizontal scrollable row of stat chips displaying TrackingStats counts.
//  Shows five chips: Places / States / Countries / Parks / Trails.
//  Chips are always visible even at zero counts (UI-SPEC empty-state rule).
//
//  Container pattern mirrors FilterChipRow.swift: ScrollView(.horizontal) + HStack.
//

import SwiftUI

struct StatsView: View {
    let stats: TrackingStats

    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: theme.spacing.s) {
                StatChipView(value: stats.placesVisited, label: "Places")
                StatChipView(value: stats.statesVisited, label: "States")
                StatChipView(value: stats.countriesVisited, label: "Countries")
                StatChipView(value: stats.parksVisited, label: "Parks")
                StatChipView(value: stats.trailsCompleted, label: "Trails")
            }
            .padding(.horizontal, theme.spacing.xl)
            .padding(.vertical, theme.spacing.s)
        }
    }
}

#Preview {
    StatsView(stats: TrackingStats(
        placesVisited: 47,
        statesVisited: 12,
        countriesVisited: 3,
        parksVisited: 5,
        trailsCompleted: 8
    ))
    .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
