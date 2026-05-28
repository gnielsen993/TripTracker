//
//  StatChipView.swift
//  TripTracker
//
//  A single stat chip: large number on top, label below.
//  Used by StatsView to display Places / States / Countries / Parks / Trails.
//
//  UI-SPEC §4 Stats section: surfaceElevated background, radii.md, spacing.l padding.
//  Chips are always visible even at zero counts — never hide (UI-SPEC empty-state rule).
//

import SwiftUI

struct StatChipView: View {
    let value: Int
    let label: String

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: theme.spacing.xs) {
            Text("\(value)")
                .font(theme.typography.largeTitle)
                .foregroundStyle(theme.colors.textPrimary)
            Text(label)
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.textSecondary)
        }
        .padding(theme.spacing.l)
        .background(
            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                .fill(theme.colors.surfaceElevated)
        )
        .accessibilityLabel("\(value) \(label)")
    }
}

#Preview {
    HStack(spacing: 8) {
        StatChipView(value: 47, label: "Places")
        StatChipView(value: 12, label: "States")
        StatChipView(value: 0, label: "Parks")
    }
    .padding()
    .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
