//
//  ParkDetailSheet.swift
//  TripTracker
//
//  Modal sheet for park detail: shows name, states, park code, description, and
//  mark-visited affordance. Presented via .sheet(item:) from ParksListContent.
//
//  Mark-visited pattern (D-11/D-12 per UI-SPEC §6):
//    - Unvisited: full-width "Mark as Visited" button, accent text, 50 pt min height
//    - Visited: date display + ... menu "Remove visited date" (destructive, hidden un-mark)
//
//  SwiftData autosaves @Bindable park mutations — no explicit context.save() needed.
//
//  UI-SPEC §6 ParkDetailSheet, Copywriting Contract.
//

import SwiftUI
import SwiftData

struct ParkDetailSheet: View {
    @Bindable var park: NationalPark

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Celebration state — parks are always milestone-tier (D-13)
    @State private var showCelebration: Bool = false
    @State private var celebrationMessage: String = ""
    // CR-02: guard against double-tap / VoiceOver double-tap before SwiftData autosave commits.
    @State private var isMarkingVisited: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: theme.spacing.l) {

                    // Park name
                    Text(park.name)
                        .font(theme.typography.title)
                        .foregroundStyle(theme.colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    // State codes + park code caption
                    Text("\(park.states) · \(park.parkCode)")
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.textSecondary)

                    Divider()
                        .background(theme.colors.border)

                    // Description text (scrollable body)
                    if !park.descriptionText.isEmpty {
                        Text(park.descriptionText)
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: theme.spacing.l)

                    // Mark Visited / Visited state (D-11 / D-12)
                    if !park.isVisited {
                        // D-11: Prominent full-width "Mark as Visited" button
                        Button {
                            // CR-02: guard against double-tap / VoiceOver double-tap.
                            guard !isMarkingVisited else { return }
                            isMarkingVisited = true
                            // D-13: inline spring + haptic; parks are always milestone-tier (D-13)
                            withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6)) {
                                park.isVisited = true
                                park.visitedAt = .now
                            }
                            // D-14: park milestone message — "[Park Name] checked off."
                            celebrationMessage = "\(park.name) checked off."
                            showCelebration = true
                        } label: {
                            Text("Mark as Visited")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.accent)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                        }
                        .buttonStyle(.plain)
                        .disabled(isMarkingVisited)
                        .background(
                            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                                .fill(theme.colors.accentMuted)
                        )
                        // D-13: haptic fires on park visited state change
                        .sensoryFeedback(.success, trigger: park.isVisited)
                        // CR-02: reset guard once SwiftData confirms the state change.
                        .onChange(of: park.isVisited) { _, newValue in
                            if newValue { isMarkingVisited = false }
                        }
                    } else {
                        // Visited state: date display
                        VStack(alignment: .leading, spacing: theme.spacing.xs) {
                            Text("Visited \(park.visitedAt?.formatted(date: .long, time: .omitted) ?? "")")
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
                if park.isVisited {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Menu {
                            Button("Remove visited date", role: .destructive) {
                                park.isVisited = false
                                park.visitedAt = nil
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
            // D-13/D-14: full passport stamp for park milestones — "[Park Name] checked off."
            .celebrationOverlay(isPresented: $showCelebration, message: celebrationMessage)
        }
    }
}
