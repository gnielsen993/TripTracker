//
//  DaySection.swift
//  TripTracker
//
//  Per-day container for a multi-day itinerary draft.
//  Renders an inline-editable auto-label and a draggable stop list.
//
//  UI-SPEC: card insets theme.spacing.l; chip horizontal padding theme.spacing.s.
//  Accessibility: reduce-motion aware (no reorder animations when enabled).
//  D-12: auto-label is editable inline after generation.
//

import SwiftUI
import CoreLocation

struct DaySection: View {
    let dayNumber: Int
    /// The mutable day label binding — editable via TextField.
    @Binding var label: String
    /// Stops belonging to this day.
    let stops: [DraftStop]
    /// Whether the parent list is in edit mode (shows drag handles).
    let isEditing: Bool
    /// Called when the user moves a stop within this day.
    let onMove: (IndexSet, Int) -> Void
    /// Called when the user deletes a stop from this day.
    let onDelete: (IndexSet) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isEditingLabel: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // MARK: - Day Header with Editable Label
            dayHeader

            // MARK: - Stop List
            if stops.isEmpty {
                Text("No stops for this day")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textTertiary)
                    .padding(.horizontal, theme.spacing.l)
                    .padding(.vertical, theme.spacing.m)
            } else {
                ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                    // Drive time pill between stops (not before the first).
                    if index > 0 {
                        HStack {
                            Spacer()
                            DriveTimePill(
                                seconds: stop.driveTimeSeconds,
                                isRefined: stop.isRefined
                            )
                            .animation(
                                reduceMotion ? .none : .easeInOut(duration: 0.25),
                                value: stop.isRefined
                            )
                            Spacer()
                        }
                        .padding(.vertical, theme.spacing.xs)
                    }

                    ItineraryStopRow(stop: stop, stopNumber: index + 1, isEditing: isEditing)
                        .padding(.horizontal, theme.spacing.l)
                }
            }
        }
        .background(theme.colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
        .padding(.horizontal, theme.spacing.m)
        .padding(.top, theme.spacing.m)
    }

    // MARK: - Day Header

    private var dayHeader: some View {
        HStack(spacing: theme.spacing.s) {
            // Day number badge
            ZStack {
                RoundedRectangle(cornerRadius: theme.radii.sm, style: .continuous)
                    .fill(theme.colors.accentMuted)
                    .frame(width: 28, height: 28)
                Text("\(dayNumber)")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.accent)
            }

            if isEditingLabel {
                // Inline text editor for the day label.
                TextField("Day \(dayNumber)", text: $label)
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.textPrimary)
                    .submitLabel(.done)
                    .onSubmit {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            isEditingLabel = false
                        }
                    }
            } else {
                Text(label.isEmpty ? "Day \(dayNumber)" : label)
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.textPrimary)
                    .lineLimit(1)
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            isEditingLabel = true
                        }
                    }
            }

            Spacer()

            // Edit label pencil icon.
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    isEditingLabel.toggle()
                }
            } label: {
                Image(systemName: isEditingLabel ? "checkmark" : "pencil")
                    .font(.system(size: 14))
                    .foregroundStyle(theme.colors.textTertiary)
            }
            .accessibilityLabel(isEditingLabel ? "Done editing day label" : "Edit day label")
        }
        .padding(.horizontal, theme.spacing.l)
        .padding(.vertical, theme.spacing.m)
        .accessibilityElement(children: .combine)
    }
}
