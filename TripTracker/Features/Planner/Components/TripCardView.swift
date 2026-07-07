//
//  TripCardView.swift
//  TripTracker
//
//  Reusable trip card used in PlannerView's trip list.
//  Mirrors PlaceCardView's HStack layout — icon, title, stop count, and a
//  Draft / Complete status badge (Capsule).
//
//  Theme: all colors/spacing/radii via theme tokens — no hex or hardcoded CGFloat.
//  Accessibility: hint "Double-tap to open trip".
//

import SwiftUI

struct TripCardView: View {
    let trip: TripPlan

    @Environment(\.theme) private var theme

    private var stopCount: Int {
        (trip.items ?? []).count
    }

    private var stopCountLabel: String {
        stopCount == 1 ? "1 stop" : "\(stopCount) stops"
    }

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            // Trip icon
            Image(systemName: trip.isCompleted ? "suitcase" : "map")
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textSecondary)

            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                Text(trip.title.isEmpty ? "Untitled Trip" : trip.title)
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textPrimary)
                    .lineLimit(1)

                Text(stopCountLabel)
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
            }

            Spacer()

            statusBadge(isCompleted: trip.isCompleted)
        }
        .padding(theme.spacing.m)
        .background(theme.colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
        .accessibilityHint("Double-tap to open trip")
    }

    // MARK: - Status Badge

    @ViewBuilder
    private func statusBadge(isCompleted: Bool) -> some View {
        Text(isCompleted ? "Complete" : "Draft")
            .font(theme.typography.caption)
            .foregroundStyle(isCompleted ? theme.colors.success : theme.colors.textTertiary)
            .padding(.vertical, theme.spacing.xs)
            .padding(.horizontal, theme.spacing.s)
            .background(
                isCompleted
                    ? theme.colors.success.opacity(0.18)
                    : theme.colors.surface
            )
            .clipShape(Capsule())
    }
}
