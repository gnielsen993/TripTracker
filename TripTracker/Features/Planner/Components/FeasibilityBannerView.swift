//
//  FeasibilityBannerView.swift
//  TripTracker
//
//  Inline, non-interactive warning banner for trip feasibility issues.
//  One banner per FeasibilityWarning — shown above the stop list in ItineraryDraftView.
//
//  D-04: Warn-only, never blocking. No dismiss button.
//  Accessibility: .isStaticText trait — VoiceOver reads the warning text without
//  treating the banner as an actionable element.
//
//  SF Symbol mapping (UI-SPEC):
//    .excessiveDriving  → exclamationmark.triangle
//    .overpackedStops   → calendar.badge.exclamationmark
//    .backtracking      → arrow.uturn.backward
//

import SwiftUI

struct FeasibilityBannerView: View {
    let warning: FeasibilityWarning

    @Environment(\.theme) private var theme

    private var iconName: String {
        switch warning.kind {
        case .excessiveDriving:          return "exclamationmark.triangle"
        case .overpackedStops:           return "calendar.badge.exclamationmark"
        case .backtracking:              return "arrow.uturn.backward"
        }
    }

    var body: some View {
        HStack(spacing: theme.spacing.s) {
            Image(systemName: iconName)
                .foregroundStyle(theme.colors.warning)
                .imageScale(.small)

            Text(warning.message)
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.warning)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(theme.spacing.m)
        .background(theme.colors.warning.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                .strokeBorder(theme.colors.warning.opacity(0.3), lineWidth: 1)
        )
        // D-04: Non-interactive static text — no dismiss button.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(warning.message)
    }
}
