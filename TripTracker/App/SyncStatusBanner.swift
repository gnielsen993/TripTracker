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
            Text("Sign in with iCloud to sync your places")
                .font(.caption)
                .foregroundStyle(theme.colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            SignInWithAppleButton(.signIn) { request in
                // No email or name requested — D-01: minimal SIWA scopes
                request.requestedScopes = []
            } onCompletion: { result in
                if case .success(let auth) = result,
                   let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                    syncStatusManager.appleUserID = credential.user
                }
            }
            .frame(width: 130, height: 36)
            .cornerRadius(theme.radii.sm)
        }
        .bannerStyle(theme: theme)
    }

    private var iCloudUnavailableRow: some View {
        HStack(spacing: theme.spacing.s) {
            Image(systemName: "icloud.slash")
                .foregroundStyle(theme.colors.textSecondary)
            Text("iCloud unavailable")
                .font(.subheadline)
                .foregroundStyle(theme.colors.textPrimary)
            Spacer(minLength: 0)
        }
        .bannerStyle(theme: theme)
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
        .bannerStyle(theme: theme)
    }
}

// MARK: - View Modifier

private extension View {
    func bannerStyle(theme: Theme) -> some View {
        self
            .padding(.horizontal, theme.spacing.l)
            .padding(.vertical, theme.spacing.s)
            .background(theme.colors.surface.opacity(0.95))
            .cornerRadius(theme.radii.md)
            .shadow(color: .black.opacity(0.12), radius: 4, x: 0, y: 2)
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
