//
//  ImportTipCard.swift
//  TripTracker
//
//  First-launch import onboarding tip card for the empty Places state.
//  Teaches the TikTok/share-sheet import path on first launch when no places are saved.
//  Dismissed via "Got it" or "Show me how" — sets @AppStorage flag and never reappears.
//
//  P2-5 — implemented in 09-04.
//

import SwiftUI

// MARK: - AppStorage Keys

/// Static key constants for @AppStorage to prevent key-collision bugs (Pitfall 7 / RESEARCH.md).
enum AppStorageKeys {
    static let hasSeenImportTip = "hasSeenImportTip"
}

// MARK: - ImportTipCard

/// Inline tip card shown in the empty Places state on first launch.
///
/// Educates the user about the TikTok/share-sheet import path (P2-5).
/// Card appearance and dismiss respect Reduce Motion via `.transition(.opacity)`.
/// All colors/fonts use theme tokens — no hard-coded values.
struct ImportTipCard: View {
    let onDismiss: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: theme.spacing.m) {
            // Import icon
            Image(systemName: "square.and.arrow.up")
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.accent)

            // Heading
            Text("Save places from TikTok")
                .font(theme.typography.headline)
                .foregroundStyle(theme.colors.textPrimary)
                .multilineTextAlignment(.center)

            // Body explanation
            Text("Share a TikTok or Instagram link to TripTracker and we'll find the place for you.")
                .font(theme.typography.body)
                .foregroundStyle(theme.colors.textSecondary)
                .multilineTextAlignment(.center)

            // CTA + dismiss buttons
            HStack(spacing: theme.spacing.m) {
                // Dismiss button
                Button("Got it", action: onDismiss)
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textSecondary)

                // "Show me how" CTA — styled with accent capsule border
                Button(action: onDismiss) {
                    Text("Show me how")
                        .font(theme.typography.body)
                        .foregroundStyle(theme.colors.accent)
                        .padding(.vertical, theme.spacing.xs)
                        .padding(.horizontal, theme.spacing.m)
                        .overlay(
                            Capsule()
                                .strokeBorder(theme.colors.accent, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(theme.spacing.l)
        .background(
            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                .fill(theme.colors.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                        .strokeBorder(theme.colors.border, lineWidth: 1)
                )
        )
        .padding(.horizontal, theme.spacing.l)
        .transition(.opacity)
    }
}
