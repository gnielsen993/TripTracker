//
//  ThemePicker.swift
//  TripTracker
//
//  Compact appearance picker: light/dark/system + preset chips.
//  Drop into Settings or any modal. Reads/writes ThemeManager.
//

import SwiftUI

struct ThemePicker: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.theme) private var theme

    var body: some View {
        @Bindable var manager = themeManager
        VStack(alignment: .leading, spacing: theme.spacing.l) {
            VStack(alignment: .leading, spacing: theme.spacing.s) {
                Text("Mode")
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.textPrimary)
                Picker("Mode", selection: $manager.mode) {
                    ForEach(ThemeMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: theme.spacing.s) {
                Text("Palette")
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.textPrimary)
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 96), spacing: theme.spacing.m)],
                    spacing: theme.spacing.m
                ) {
                    ForEach(ThemePreset.allCases) { preset in
                        PresetChip(
                            preset: preset,
                            isSelected: preset == manager.preset,
                            theme: theme
                        ) {
                            manager.preset = preset
                        }
                    }
                }
            }
        }
    }
}

private struct PresetChip: View {
    let preset: ThemePreset
    let isSelected: Bool
    let theme: Theme
    let onTap: () -> Void

    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let anchors = preset.anchors(for: systemScheme)
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                ZStack {
                    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                        .fill(anchors.background)
                    HStack(spacing: theme.spacing.xs) {
                        Circle().fill(anchors.accent).frame(width: 18, height: 18)
                        Circle().fill(anchors.accentMuted).frame(width: 14, height: 14)
                        Circle().fill(anchors.surface).frame(width: 12, height: 12)
                    }
                }
                .frame(height: 56)
                .overlay {
                    RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                        .strokeBorder(
                            isSelected ? theme.colors.accent : theme.colors.border,
                            lineWidth: isSelected ? 2 : 1
                        )
                }

                Text(preset.displayName)
                    .font(theme.typography.callout)
                    .foregroundStyle(theme.colors.textPrimary)
                Text(preset.subtitle)
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textTertiary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    ScrollView {
        ThemePicker()
            .padding()
    }
    .environment(ThemeManager())
    .environment(\.theme, Theme.resolve(preset: .forest, scheme: .light))
}
