//
//  PlaceCardView.swift
//  TripTracker
//
//  Reusable place card used in the map peek state and the Places list tab.
//  Shows type icon, name, priority dot, and status badge.
//

import SwiftUI

struct PlaceCardView: View {
    let place: SavedPlace
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            Image(systemName: place.type.symbolName)
                .font(theme.typography.title)
                .foregroundStyle(theme.colors.textSecondary)

            Text(place.name)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(1)

            Spacer()

            Circle()
                .fill(priorityColor(for: place.priority))
                .frame(width: 8, height: 8)
                .accessibilityLabel("\(place.priority.displayName) priority")

            statusBadge(for: place.status)
        }
        .padding(theme.spacing.m)
        .background(theme.colors.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
        .accessibilityHint("Double-tap to open place detail")
    }

    // MARK: - Helpers

    private func priorityColor(for priority: PlacePriority) -> Color {
        switch priority {
        case .mustDo: return theme.colors.accent
        case .high:   return theme.colors.warning
        case .normal: return theme.colors.textTertiary
        case .low:    return theme.colors.border
        }
    }

    @ViewBuilder
    private func statusBadge(for status: PlaceStatus) -> some View {
        Text(status == .visited ? "Visited" : "Want to go")
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.textPrimary)
            .padding(.vertical, theme.spacing.xs)
            .padding(.horizontal, theme.spacing.s)
            .background(
                status == .visited
                    ? theme.colors.success.opacity(0.25)
                    : theme.colors.accentMuted
            )
            .clipShape(Capsule())
    }
}
