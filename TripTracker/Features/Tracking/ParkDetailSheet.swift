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
                            park.isVisited = true
                            park.visitedAt = .now
                        } label: {
                            Text("Mark as Visited")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.accent)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 50)
                        }
                        .buttonStyle(.plain)
                        .background(
                            RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                                .fill(theme.colors.accentMuted)
                        )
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
        }
    }
}
