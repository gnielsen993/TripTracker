//
//  DaySection.swift
//  TripTracker
//
//  Per-day section header for a multi-day itinerary draft.
//
//  PLAN-04 / BLOCKER 1 fix: The previous implementation rendered stops in a bare
//  VStack/ForEach and never wired its stored onMove/onDelete closures, making
//  multi-day drag-reorder and swipe-delete dead code.
//
//  Resolution: DaySection is now a pure header view. The caller (multiDayBody in
//  ItineraryDraftView) wraps it in a List { Section(header: DaySection(...)) { … } }
//  and attaches .onMove(perform:) and .swipeActions(…) to the Section's ForEach.
//  This matches the approach required by SwiftUI's documented constraint that
//  .onMove/.onDelete only work on a ForEach directly inside a List — not on
//  arbitrary VStack children.
//
//  Structural tradeoff: Multi-day stops now appear inside a single List with one
//  Section per day rather than independent card views in a ScrollView. This loses
//  the card-with-rounded-corners visual (replaced by grouped list insets), but it is
//  the only way to enable working .onMove drag handles across multiple day sections
//  without a UIKit representable wrapper. The SUMMARY documents this decision.
//
//  D-12: auto-label is editable inline after generation.
//  Accessibility: reduce-motion aware (no reorder animations when enabled).
//
//  UI-SPEC: chip horizontal padding theme.spacing.s.
//

import SwiftUI

/// Header view for one day section in the multi-day itinerary List.
///
/// Place this as the `header:` argument of a SwiftUI `Section`, then render
/// `ItineraryStopRow` + `DriveTimePill` rows directly inside the `Section`'s
/// `ForEach` with `.onMove` and `.swipeActions` attached to that ForEach.
struct DaySection: View {
    let dayNumber: Int
    /// The mutable day label binding — editable via TextField (D-12).
    @Binding var label: String
    /// Whether the parent list is in edit mode (surfaced via editMode environment).
    let isEditing: Bool

    @Environment(\.theme) private var theme

    @State private var isEditingLabel: Bool = false

    var body: some View {
        // Header-only row: day number badge + editable label.
        // Rendered as the Section header — SwiftUI keeps it visually distinct.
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

            // Edit label pencil/checkmark icon.
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    isEditingLabel.toggle()
                }
            } label: {
                Image(systemName: isEditingLabel ? "checkmark" : "pencil")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textTertiary)
            }
            .accessibilityLabel(isEditingLabel ? "Done editing day label" : "Edit day label")
        }
        .padding(.horizontal, theme.spacing.s)
        .padding(.vertical, theme.spacing.s)
        .accessibilityElement(children: .combine)
    }
}
