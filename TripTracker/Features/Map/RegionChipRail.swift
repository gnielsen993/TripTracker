//
//  RegionChipRail.swift
//  TripTracker
//
//  Horizontal canonical region chip rail floating on the map.
//  Chips are derived from canonical stateCode/countryCode via RegionCatalog,
//  de-duplicated, sorted alphabetically, excluding nil-code places (D-01, D-02).
//
//  Chip tap writes filterState.regionFilter and clears it if already selected (D-03).
//  Camera jump lives in SavedPlacesMapView (Task 3).
//
//  RegionFilterPill is a separate dismissible pill shown in the top overlay
//  when regionFilter is non-nil.
//

import SwiftUI
import SwiftData

// MARK: - Region Chip Rail

struct RegionChipRail: View {
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme
    @Query private var allPlaces: [SavedPlace]

    var body: some View {
        let chips = deriveChips(from: allPlaces)
        if !chips.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: theme.spacing.s) {
                    ForEach(chips, id: \.displayName) { chip in
                        RegionChip(
                            chip: chip,
                            isSelected: filterState.regionFilter == chip,
                            places: allPlaces,
                            theme: theme
                        ) {
                            if filterState.regionFilter == chip {
                                // Tapping the active chip clears the filter (D-03)
                                filterState.regionFilter = nil
                            } else {
                                filterState.regionFilter = chip
                            }
                        }
                    }
                }
                .padding(.horizontal, theme.spacing.l)
                .padding(.vertical, theme.spacing.s)
            }
        }
    }
}

// MARK: - Region Chip

private struct RegionChip: View {
    let chip: CanonicalRegion
    let isSelected: Bool
    let places: [SavedPlace]
    let theme: Theme
    let onTap: () -> Void

    private var placeCount: Int {
        places.filter { place in
            if let sc = chip.stateCode {
                return place.stateCode == sc
            }
            if let cc = chip.countryCode {
                return place.countryCode == cc
            }
            return false
        }.count
    }

    var body: some View {
        Button(action: onTap) {
            Text(chip.displayName)
                .font(theme.typography.caption)
                .foregroundStyle(theme.colors.textPrimary)
                .padding(.vertical, theme.spacing.s)
                .padding(.horizontal, theme.spacing.m)
                .background(
                    RoundedRectangle(cornerRadius: theme.radii.pill, style: .continuous)
                        .fill(isSelected ? theme.colors.accent : theme.colors.accentMuted)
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
        .contentShape(Rectangle())
        .accessibilityLabel("Jump to \(chip.displayName), \(placeCount) place\(placeCount == 1 ? "" : "s")")
    }
}

// MARK: - Region Filter Pill

/// Dismissible pill shown in the top overlay when a region filter is active.
/// Displays the active region name with a leading map pin icon and a trailing
/// clear (xmark) button.
struct RegionFilterPill: View {
    @Environment(FilterState.self) private var filterState
    @Environment(\.theme) private var theme

    var body: some View {
        if let active = filterState.regionFilter {
            HStack(spacing: theme.spacing.xs) {
                Image(systemName: "mappin.and.ellipse")
                    .font(theme.typography.caption)
                Text(active.displayName)
                    .font(theme.typography.caption)
                Button {
                    filterState.regionFilter = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(theme.typography.caption)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear region filter")
            }
            .foregroundStyle(theme.colors.accent)
            .padding(.horizontal, theme.spacing.m)
            .padding(.vertical, theme.spacing.xs)
            .background(
                Capsule()
                    .fill(theme.colors.accentMuted)
                    .overlay(Capsule().strokeBorder(theme.colors.accent, lineWidth: 1))
            )
            .accessibilityLabel("Filtered by \(active.displayName). Double tap to clear.")
            .accessibilityAddTraits(.isButton)
        }
    }
}
