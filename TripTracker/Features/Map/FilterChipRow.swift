//
//  FilterChipRow.swift
//  TripTracker
//
//  Horizontal chip row for type filters + a "Filters" pill that expands
//  priority and visited/unvisited toggles. Reads/writes FilterState via
//  @Environment. Chip style follows the ThemePicker PresetChip pattern.
//

import SwiftUI

// MARK: - Filter Chip Row

struct FilterChipRow: View {
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme
    @State private var showFilters: Bool = false

    var body: some View {
        @Bindable var fs = filterState
        VStack(alignment: .leading, spacing: theme.spacing.s) {
            // Primary chip row: type chips + Filters pill
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: theme.spacing.s) {
                    ForEach(PlaceType.allCases, id: \.self) { type in
                        TypeChip(
                            type: type,
                            isSelected: filterState.selectedTypes.contains(type),
                            theme: theme
                        ) {
                            if filterState.selectedTypes.contains(type) {
                                filterState.selectedTypes.remove(type)
                            } else {
                                filterState.selectedTypes.insert(type)
                            }
                        }
                    }

                    // Filters pill
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            showFilters.toggle()
                        }
                    } label: {
                        HStack(spacing: theme.spacing.xs) {
                            Image(systemName: "line.3.horizontal.decrease")
                                .font(.system(size: 14))
                                .foregroundStyle(showFilters ? theme.colors.accent : theme.colors.textTertiary)
                            Text("Filters")
                                .font(theme.typography.caption)
                                .foregroundStyle(showFilters ? theme.colors.textPrimary : theme.colors.textSecondary)
                        }
                        .padding(.vertical, theme.spacing.s)
                        .padding(.horizontal, theme.spacing.m)
                        .background(
                            RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                .fill(showFilters ? theme.colors.accentMuted : theme.colors.surface)
                                .overlay(
                                    RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                        .strokeBorder(
                                            showFilters ? theme.colors.accent : theme.colors.border,
                                            lineWidth: showFilters ? 1.5 : 1
                                        )
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, theme.spacing.xl)
                .padding(.vertical, theme.spacing.s)
            }

            // Expanded filter rows (priority + visited)
            if showFilters {
                VStack(alignment: .leading, spacing: theme.spacing.s) {
                    // Priority pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: theme.spacing.s) {
                            ForEach(PlacePriority.allCases, id: \.self) { priority in
                                let isSelected = filterState.selectedPriorities.contains(priority)
                                Button {
                                    if isSelected {
                                        filterState.selectedPriorities.remove(priority)
                                    } else {
                                        filterState.selectedPriorities.insert(priority)
                                    }
                                } label: {
                                    Text(priority.displayName)
                                        .font(theme.typography.caption)
                                        .foregroundStyle(isSelected ? theme.colors.textPrimary : theme.colors.textSecondary)
                                        .padding(.vertical, theme.spacing.s)
                                        .padding(.horizontal, theme.spacing.m)
                                        .background(
                                            RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                                .fill(isSelected ? theme.colors.accentMuted : theme.colors.surface)
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                                        .strokeBorder(
                                                            isSelected ? theme.colors.accent : theme.colors.border,
                                                            lineWidth: isSelected ? 1.5 : 1
                                                        )
                                                )
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, theme.spacing.xl)
                    }

                    // Visited / Want-to-go pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: theme.spacing.s) {
                            // Visited toggle
                            Button {
                                filterState.showVisited.toggle()
                            } label: {
                                Text("Visited")
                                    .font(theme.typography.caption)
                                    .foregroundStyle(filterState.showVisited ? theme.colors.textPrimary : theme.colors.textSecondary)
                                    .padding(.vertical, theme.spacing.s)
                                    .padding(.horizontal, theme.spacing.m)
                                    .background(
                                        RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                            .fill(filterState.showVisited ? theme.colors.accentMuted : theme.colors.surface)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                                    .strokeBorder(
                                                        filterState.showVisited ? theme.colors.accent : theme.colors.border,
                                                        lineWidth: filterState.showVisited ? 1.5 : 1
                                                    )
                                            )
                                    )
                            }
                            .buttonStyle(.plain)

                            // Want-to-go toggle
                            Button {
                                filterState.showUnvisited.toggle()
                            } label: {
                                Text("Want to go")
                                    .font(theme.typography.caption)
                                    .foregroundStyle(filterState.showUnvisited ? theme.colors.textPrimary : theme.colors.textSecondary)
                                    .padding(.vertical, theme.spacing.s)
                                    .padding(.horizontal, theme.spacing.m)
                                    .background(
                                        RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                            .fill(filterState.showUnvisited ? theme.colors.accentMuted : theme.colors.surface)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                                                    .strokeBorder(
                                                        filterState.showUnvisited ? theme.colors.accent : theme.colors.border,
                                                        lineWidth: filterState.showUnvisited ? 1.5 : 1
                                                    )
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, theme.spacing.xl)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

// MARK: - Type Chip

private struct TypeChip: View {
    let type: PlaceType
    let isSelected: Bool
    let theme: Theme
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: theme.spacing.xs) {
                Image(systemName: type.symbolName)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(isSelected ? theme.colors.accent : theme.colors.textTertiary)
                Text(type.displayName)
                    .font(theme.typography.caption)
                    .foregroundStyle(isSelected ? theme.colors.textPrimary : theme.colors.textSecondary)
            }
            .padding(.vertical, theme.spacing.s)
            .padding(.horizontal, theme.spacing.m)
            .background(
                RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                    .fill(isSelected ? theme.colors.accentMuted : theme.colors.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                            .strokeBorder(
                                isSelected ? theme.colors.accent : theme.colors.border,
                                lineWidth: isSelected ? 1.5 : 1
                            )
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(type.displayName) filter, \(isSelected ? "selected" : "not selected")")
    }
}
