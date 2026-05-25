//
//  SettingsView.swift
//  TripTracker
//

import SwiftUI
import AuthenticationServices

struct SettingsView: View {
    @Environment(\.theme) private var theme
    @Environment(SyncStatusManager.self) private var syncStatusManager

    var body: some View {
        NavigationStack {
            List {
                Section("Appearance") {
                    ThemePicker()
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))
                }

                Section("Location") {
                    VStack(alignment: .leading, spacing: theme.spacing.s) {
                        Text("Location Access")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textPrimary)
                        Text("TripTracker uses your location for nearby places and local trip planning. Background location is never requested.")
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(top: theme.spacing.l, leading: theme.spacing.l, bottom: theme.spacing.l, trailing: theme.spacing.l))
                }
                Section("Account") {
                    if syncStatusManager.appleUserID != nil {
                        // Signed-in state
                        LabeledContent("iCloud Sync", value: "Active")
                            .listRowBackground(theme.colors.surface)
                            .listRowInsets(EdgeInsets(
                                top: theme.spacing.l,
                                leading: theme.spacing.l,
                                bottom: theme.spacing.l,
                                trailing: theme.spacing.l
                            ))
                        Button(role: .destructive) {
                            // Sign out: clear the stored Apple User ID only.
                            // Data is NOT deleted (D-02). CloudKit sync will
                            // pause until the user signs back in.
                            syncStatusManager.appleUserID = nil
                        } label: {
                            Text("Sign Out")
                        }
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))
                    } else {
                        // Not-signed-in state: show SIWA button (no scopes — D-01)
                        SignInWithAppleButton(.signIn) { request in
                            request.requestedScopes = []
                        } onCompletion: { result in
                            if case .success(let auth) = result,
                               let credential = auth.credential as? ASAuthorizationAppleIDCredential {
                                syncStatusManager.appleUserID = credential.user
                            }
                        }
                        .frame(height: 44)
                        .listRowBackground(theme.colors.surface)
                        .listRowInsets(EdgeInsets(
                            top: theme.spacing.l,
                            leading: theme.spacing.l,
                            bottom: theme.spacing.l,
                            trailing: theme.spacing.l
                        ))
                    }
                }
                Section("Backup") {
                    Text("Export and import your saved places.")
                        .foregroundStyle(theme.colors.textSecondary)
                }
                Section("About") {
                    LabeledContent("Version", value: "1.0")
                }
            }
            .navigationTitle("Settings")
        }
    }
}

#Preview {
    SettingsView()
        .environment(ThemeManager())
        .environment(SyncStatusManager())
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
