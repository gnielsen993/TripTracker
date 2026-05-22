//
//  SettingsView.swift
//  TripTracker
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.theme) private var theme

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

                Section("Privacy") {
                    Text("Location and data settings will live here.")
                        .foregroundStyle(theme.colors.textSecondary)
                }
                Section("Sync") {
                    Text("Sign in with Apple + iCloud sync.")
                        .foregroundStyle(theme.colors.textSecondary)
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
        .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
