//
//  DriveTimePill.swift
//  TripTracker
//
//  Capsule pill showing estimated or refined drive time between itinerary stops.
//  Uses driveTimeLabel(seconds:isRefined:) from PlannerModels for display text.
//
//  Estimated (isRefined: false): "~12 min" in textTertiary (de-emphasised).
//  Refined (isRefined: true): "12 min" in textSecondary (confirmed).
//  Accessibility label strips the "~" prefix and uses natural phrasing.
//

import SwiftUI

struct DriveTimePill: View {
    let seconds: TimeInterval
    let isRefined: Bool

    @Environment(\.theme) private var theme

    private var label: String {
        driveTimeLabel(seconds: seconds, isRefined: isRefined)
    }

    /// Accessibility label strips the "~" prefix so VoiceOver reads naturally.
    private var accessibilityText: String {
        let mins = max(1, Int((seconds / 60).rounded()))
        return "\(mins) minute drive"
    }

    var body: some View {
        Text(label)
            .font(theme.typography.caption)
            .foregroundStyle(isRefined ? theme.colors.textSecondary : theme.colors.textTertiary)
            .padding(.vertical, theme.spacing.xs)
            .padding(.horizontal, theme.spacing.s)
            .background(theme.colors.surface)
            .clipShape(Capsule())
            .accessibilityLabel(accessibilityText)
    }
}
