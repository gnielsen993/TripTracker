//
//  TrailDetailSheet.swift
//  TripTracker
//
//  Modal sheet for trail detail: shows name, region, difficulty, description, and
//  mark-completed affordance. Mirrors ParkDetailSheet.swift — substitutes
//  Trail/isCompleted for NationalPark/isVisited.
//
//  Mark-completed pattern (D-11/D-12 per UI-SPEC §7):
//    - Not completed: full-width "Mark as Completed" button, accent text, 50 pt min height
//    - Completed: date display + ... menu "Remove completion" (destructive, hidden un-mark)
//
//  SwiftData autosaves @Bindable trail mutations — no explicit context.save() needed.
//
//  UI-SPEC §7 TrailDetailSheet, Copywriting Contract.
//

import SwiftUI
import SwiftData

struct TrailDetailSheet: View {
    @Bindable var trail: Trail

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // CR-02: guard against double-tap / VoiceOver double-tap before SwiftData autosave commits.
    @State private var isMarkingCompleted: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: theme.spacing.l) {

                    // Trail name
                    Text(trail.name)
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    // Region + difficulty caption
                    Text("\(trail.region) · \(trail.difficulty.displayName)")
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.textSecondary)

                    Divider()
                        .background(theme.colors.border)

                    // Description text (scrollable body)
                    if !trail.descriptionText.isEmpty {
                        Text(trail.descriptionText)
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: theme.spacing.l)

                    // Mark Completed / Completed state (D-11 / D-12)
                    if !trail.isCompleted {
                        // D-11: Prominent full-width "Mark as Completed" button
                        // D-13: Trails get inline spring + haptic ONLY — no full overlay (tiered)
                        Button {
                            // CR-02: guard against double-tap / VoiceOver double-tap.
                            guard !isMarkingCompleted else { return }
                            isMarkingCompleted = true
                            withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6)) {
                                trail.isCompleted = true
                                trail.completedAt = .now
                            }
                        } label: {
                            Text("Mark as Completed")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.accent)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                        }
                        .buttonStyle(.plain)
                        .disabled(isMarkingCompleted)
                        .background(
                            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                                .fill(theme.colors.accentMuted)
                        )
                        // D-13: haptic on trail completion
                        .sensoryFeedback(.success, trigger: trail.isCompleted)
                        // CR-02: reset guard once SwiftData confirms the state change.
                        .onChange(of: trail.isCompleted) { _, newValue in
                            if newValue { isMarkingCompleted = false }
                        }
                    } else {
                        // Completed state: date display
                        VStack(alignment: .leading, spacing: theme.spacing.xs) {
                            Text("Completed \(trail.completedAt?.formatted(date: .long, time: .omitted) ?? "")")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(theme.spacing.xl)
            }
            .background(theme.colors.surface)
            .toolbar {
                // D-12: Un-mark affordance in ... menu — NOT a visible primary button
                if trail.isCompleted {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Button("Remove completion", role: .destructive) {
                                trail.isCompleted = false
                                trail.completedAt = nil
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .foregroundStyle(theme.colors.textSecondary)
                        }
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(theme.colors.accent)
                }
            }
        }
    }
}
