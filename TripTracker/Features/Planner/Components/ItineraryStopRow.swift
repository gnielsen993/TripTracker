//
//  ItineraryStopRow.swift
//  TripTracker
//
//  A single stop row in ItineraryDraftView / DaySection.
//  Shows: stop number circle, stop name (Body Regular, textPrimary), type SF Symbol,
//  and a drag handle (line.3.horizontal) visible only in edit mode.
//
//  UI-SPEC: 44pt minimum touch height.
//  Accessibility: reorder label + hint so VoiceOver users can drag-reorder.
//

import SwiftUI

struct ItineraryStopRow: View {
    let stop: DraftStop
    let stopNumber: Int
    let isEditing: Bool

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            // Stop number circle
            ZStack {
                Circle()
                    .fill(theme.colors.accentMuted)
                    .frame(width: 32, height: 32)
                Text("\(stopNumber)")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.accent)
            }

            // Stop name
            Text(stop.name)
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer()

            // Drag handle — only visible in edit mode.
            if isEditing {
                Image(systemName: "line.3.horizontal")
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textTertiary)
                    .accessibilityLabel("Reorder \(stop.name)")
                    .accessibilityHint("Double-tap and hold, then drag to reorder")
            }
        }
        .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
        .padding(.vertical, theme.spacing.s)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stop \(stopNumber): \(stop.name)")
    }
}
