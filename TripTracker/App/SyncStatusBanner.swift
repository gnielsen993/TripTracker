//
//  SyncStatusBanner.swift
//  TripTracker
//
//  Floating top-of-screen banner driven by SyncStatusManager.status.
//  Appears when status != nil; caller (RootView) gates on non-nil before
//  placing this view into the overlay. Three states per D-04/D-05:
//    .notSignedIn     — persistent, shows inline SIWA Sign In button
//    .iCloudUnavailable — persistent informational, no action
//    .synced          — auto-dismisses after ~2 s (handled by SyncStatusManager)
//

import SwiftUI
import AuthenticationServices

struct SyncStatusBanner: View {
    @Environment(SyncStatusManager.self) private var syncStatusManager
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            switch syncStatusManager.status {
            case .notSignedIn:
                notSignedInRow
            case .iCloudUnavailable:
                iCloudUnavailableRow
            case .synced:
                syncedRow
            case nil:
                EmptyView()
            }
        }
    }

    // MARK: - Rows

    private var notSignedInRow: some View {
        HStack(spacing: theme.spacing.s) {
            Image(systemName: "icloud.slash")
                .foregroundStyle(theme.colors.accent)
            // WR-10: surface a failed sign-in attempt instead of silently swallowing it.
            Text(syncStatusManager.signInErrorMessage ?? "Sign in with iCloud to sync your places")
                .font(.caption)
                .foregroundStyle(
                    syncStatusManager.signInErrorMessage != nil
                        ? theme.colors.warning
                        : theme.colors.textPrimary
                )
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            SignInWithAppleButton(.signIn) { request in
                // No email or name requested — D-01: minimal SIWA scopes
                request.requestedScopes = []
            } onCompletion: { result in
                // WR-10: shared handler covers .failure (previously ignored).
                syncStatusManager.handleSignInCompletion(result)
            }
            .frame(width: 130, height: 36)
            .cornerRadius(theme.radii.sm)
            dismissButton
        }
        .bannerStyle(theme: theme, colorScheme: colorScheme)
    }

    private var iCloudUnavailableRow: some View {
        HStack(spacing: theme.spacing.s) {
            Image(systemName: "icloud.slash")
                .foregroundStyle(theme.colors.textSecondary)
            Text("iCloud unavailable")
                .font(.subheadline)
                .foregroundStyle(theme.colors.textPrimary)
            Spacer(minLength: 0)
            dismissButton
        }
        .bannerStyle(theme: theme, colorScheme: colorScheme)
    }

    private var syncedRow: some View {
        HStack(spacing: theme.spacing.s) {
            Image(systemName: "checkmark.icloud")
                .foregroundStyle(theme.colors.accent)
            Text("Synced")
                .font(.subheadline)
                .foregroundStyle(theme.colors.textPrimary)
            Spacer(minLength: 0)
        }
        .bannerStyle(theme: theme, colorScheme: colorScheme)
    }

    // MARK: - Dismiss Control

    /// "x" dismiss button. Tapping suppresses the banner for the session.
    /// `.synced` auto-dismisses via SyncStatusManager; this control is visible
    /// only on persistent states (.notSignedIn, .iCloudUnavailable).
    private var dismissButton: some View {
        Button {
            syncStatusManager.dismissBannerForSession()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.colors.textTertiary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Dismiss sync notification")
    }
}

// MARK: - View Modifier

private extension View {
    /// Banner background uses `surfaceElevated` which resolves correctly in both
    /// light and dark schemes (no hard-coded white). The `.ultraThinMaterial`
    /// overlay gives a frosted-glass feel while respecting the active color scheme.
    func bannerStyle(theme: Theme, colorScheme: ColorScheme) -> some View {
        self
            .padding(.horizontal, theme.spacing.l)
            .padding(.vertical, theme.spacing.s)
            .background(
                // surfaceElevated token resolves dark in dark mode (not hard-coded white).
                theme.colors.surfaceElevated
                    .overlay(
                        colorScheme == .dark
                            ? Color.black.opacity(0.15)
                            : Color.clear
                    )
            )
            .cornerRadius(theme.radii.md)
            .shadow(
                color: colorScheme == .dark
                    ? Color.black.opacity(0.4)
                    : Color.black.opacity(0.12),
                radius: 4, x: 0, y: 2
            )
            .padding(.horizontal, theme.spacing.l)
            .padding(.top, 8)
    }
}

// MARK: - Preview

#Preview("Not Signed In") {
    let manager = SyncStatusManager()
    return VStack {
        SyncStatusBanner()
            .environment(manager)
            .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
        Spacer()
    }
    .background(Color.gray.opacity(0.2))
}

#Preview("iCloud Unavailable") {
    let manager = SyncStatusManager()
    return VStack {
        SyncStatusBanner()
            .environment(manager)
            .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
        Spacer()
    }
    .background(Color.gray.opacity(0.2))
}
