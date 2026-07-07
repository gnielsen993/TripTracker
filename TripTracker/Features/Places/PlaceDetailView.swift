//
//  PlaceDetailView.swift
//  TripTracker
//
//  Fully inline-editable place detail screen (D-09). Pushed as a
//  NavigationLink destination inside PlacesView's NavigationStack —
//  no inner NavigationStack here.
//
//  @Bindable var place: SavedPlace enables direct binding to @Model
//  properties. SwiftData autosave propagates every change on the next
//  RunLoop cycle — no explicit context.save() calls for field edits.
//
//  Exception: sourceURLText is a local @State String because URL? cannot
//  bind to TextField directly. Validation happens onSubmit via URL(string:)
//  before assigning to place.sourceURL (ASVS L1 V5).
//

import SwiftUI
import SwiftData

struct PlaceDetailView: View {
    @Bindable var place: SavedPlace
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showDeleteConfirmation: Bool = false
    @State private var sourceURLText: String
    // Local name buffer — mirrors the sourceURLText pattern. Validated on submit so
    // an empty name cannot be autosaved to the model (WR-08).
    @State private var nameText: String
    // Celebration state (D-13 / D-14 / 09-05)
    @State private var showCelebration: Bool = false
    @State private var celebrationMessage: String = ""
    // Visited indicator scale for inline spring animation (D-13)
    @State private var visitedIndicatorScale: CGFloat = 1.0
    // CR-02: guard against double-tap / VoiceOver double-tap before SwiftData autosave commits.
    // The button is hidden once place.status == .visited, but autosave is async — this flag
    // prevents a second markVisited() call in the same RunLoop cycle.
    @State private var isMarkingVisited: Bool = false

    // @Query for visited places — needed to snapshot codesBefore BEFORE calling markVisited
    // (RESEARCH.md Pitfall 4: capture BEFORE mutation, else new code is already in the set)
    @Query(filter: #Predicate<SavedPlace> { $0.statusRaw == "visited" })
    private var visitedPlaces: [SavedPlace]

    init(place: SavedPlace) {
        self.place = place
        _sourceURLText = State(initialValue: place.sourceURL?.absoluteString ?? "")
        _nameText = State(initialValue: place.name)
    }

    var body: some View {
        Form {
            // MARK: Name

            Section {
                // Use local nameText buffer so validation runs on submit before
                // writing to the @Model — prevents an empty name being autosaved (WR-08).
                TextField("Name", text: $nameText)
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textPrimary)
                    .onSubmit {
                        let trimmed = nameText.trimmingCharacters(in: .whitespaces)
                        if !trimmed.isEmpty {
                            place.name = trimmed
                            nameText = trimmed
                        } else {
                            // Reject empty names — reset the buffer to the last valid name.
                            nameText = place.name
                        }
                    }
            }
            .listRowBackground(theme.colors.surface)

            // MARK: Location (read-only)

            if let locality = place.locality {
                Section {
                    Text(
                        [locality, place.region, place.country]
                            .compactMap { $0 }
                            .joined(separator: ", ")
                    )
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                }
                .listRowBackground(theme.colors.surface)
            }

            // MARK: Type — horizontal chip picker

            Section("Type") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: theme.spacing.s) {
                        ForEach(PlaceType.allCases, id: \.self) { type in
                            TypeDetailChip(
                                type: type,
                                isSelected: place.type == type,
                                theme: theme
                            ) {
                                place.type = type
                            }
                        }
                    }
                    .padding(.horizontal, theme.spacing.m)
                    .padding(.vertical, theme.spacing.s)
                }
                .listRowBackground(theme.colors.surface)
                .listRowInsets(.init())
            }

            // MARK: Priority — pill picker (PLACE-03: all 4 levels)

            Section("Priority") {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: theme.spacing.s) {
                        ForEach(PlacePriority.allCases, id: \.self) { priority in
                            PriorityDetailPill(
                                priority: priority,
                                isSelected: place.priority == priority,
                                theme: theme
                            ) {
                                place.priority = priority
                            }
                        }
                    }
                    .padding(.horizontal, theme.spacing.m)
                    .padding(.vertical, theme.spacing.s)
                }
                .listRowBackground(theme.colors.surface)
                .listRowInsets(.init())
            }

            // MARK: Status — D-11 Mark as Visited + D-12 Un-mark via ... menu

            Section("Status") {
                if place.status == .visited {
                    // Visited state: show date text + always-visible compact DatePicker.
                    // WR-08 part 1: apply scaleEffect so the spring animation in the button
                    // action is actually visible. The scale starts at 1.2 (set by markVisited
                    // tap) and returns to 1.0 after a short delay via the Task in onAppear.
                    VStack(alignment: .leading, spacing: theme.spacing.xs) {
                        Text("Visited \(place.visitedAt?.formatted(date: .long, time: .omitted) ?? "")")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textSecondary)
                        DatePicker(
                            "Visited Date",
                            selection: Binding(
                                get: { place.visitedAt ?? .now },
                                set: { place.visitedAt = $0 }
                            ),
                            displayedComponents: .date
                        )
                        .datePickerStyle(.compact)
                    }
                    .scaleEffect(visitedIndicatorScale)
                    // WR-08 part 2: animate back to 1.0 after the overshoot settles.
                    .onAppear {
                        guard !reduceMotion, visitedIndicatorScale > 1.0 else { return }
                        Task {
                            try? await Task.sleep(for: .milliseconds(300))
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                                visitedIndicatorScale = 1.0
                            }
                        }
                    }
                    .listRowBackground(theme.colors.surface)
                } else {
                    // Unvisited state: prominent full-width "Mark as Visited" button (D-11)
                    Button {
                        // CR-02: guard against double-tap / VoiceOver double-tap.
                        // SwiftData autosave is async — place.status won't be .visited
                        // until the next RunLoop cycle, so a rapid second tap can fire
                        // markVisited() again before the button hides. isMarkingVisited
                        // closes that window immediately on the first tap.
                        guard !isMarkingVisited else { return }
                        isMarkingVisited = true
                        // RESEARCH.md Pitfall 4: snapshot codesBefore BEFORE calling markVisited
                        let codesBefore = Set(visitedPlaces.compactMap(\.stateCode).filter { !$0.isEmpty })
                        markVisited(place)
                        // D-13: inline spring animation on the visited indicator
                        withAnimation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6)) {
                            visitedIndicatorScale = 1.2
                        }
                        // D-14: check for new-state milestone and set overlay message
                        let isNewState = isMilestoneNewState(place: place, codesBefore: codesBefore)
                        if isNewState {
                            let stateName = place.stateCode.flatMap { RegionCatalog.geoJSONStateName(forCode: $0) }
                                ?? place.region
                                ?? "New place"
                            celebrationMessage = "\(stateName) added to your Passport."
                            showCelebration = true
                        }
                    } label: {
                        Text("Mark as Visited")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.accent)
                            .frame(maxWidth: .infinity)
                    }
                    .frame(minHeight: 50)
                    .disabled(isMarkingVisited)
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.l,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.l,
                        trailing: theme.spacing.l
                    ))
                    // D-13: haptic on mark-visited (trigger on place.status change)
                    .sensoryFeedback(.success, trigger: place.status == .visited)
                    // CR-02: reset guard once SwiftData confirms the status change.
                    // This also handles the edge case where markVisited() fails silently —
                    // the user can retry after the RunLoop cycle completes.
                    .onChange(of: place.status) { _, newStatus in
                        if newStatus == .visited { isMarkingVisited = false }
                    }
                }
            }

            // MARK: Notes

            Section("Notes") {
                TextEditor(text: $place.notes)
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textPrimary)
                    .frame(minHeight: 80)
            }
            .listRowBackground(theme.colors.surface)

            // MARK: Source URL — local state with validation on submit (V5)

            Section("Source URL") {
                TextField("https://...", text: $sourceURLText)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .font(theme.typography.body)
                    .onSubmit {
                        if sourceURLText.isEmpty {
                            place.sourceURL = nil
                        } else if let url = URL(string: sourceURLText) {
                            place.sourceURL = url
                        }
                        // If URL(string:) returns nil the text field retains the
                        // text for user correction, but place.sourceURL stays nil.
                    }
            }
            .listRowBackground(theme.colors.surface)

            // MARK: Delete

            Section {
                Button(role: .destructive) {
                    showDeleteConfirmation = true
                } label: {
                    Text("Delete Place")
                        .foregroundStyle(theme.colors.danger)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .listRowBackground(theme.colors.surface)
        }
        .scrollContentBackground(.hidden)
        .background(theme.colors.background)
        .navigationTitle(place.name.isEmpty ? "Place Detail" : place.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // D-12: Un-mark affordance lives in a hidden ... menu — NOT a primary button.
            // Destructive-styled so the user understands the action, but easily re-markable.
            if place.status == .visited {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Remove visited date", role: .destructive) {
                            unmarkVisited(place)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .confirmationDialog(
            "Delete \(place.name)?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                modelContext.delete(place)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone.")
        }
        // D-13/D-14: milestone stamp overlay (new-state milestones only — D-13 tiered)
        .celebrationOverlay(isPresented: $showCelebration, message: celebrationMessage)
    }
}

// MARK: - Type Detail Chip

private struct TypeDetailChip: View {
    let type: PlaceType
    let isSelected: Bool
    let theme: Theme
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: theme.spacing.xs) {
                Image(systemName: type.symbolName)
                    .font(theme.typography.caption)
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
        .accessibilityLabel("\(type.displayName), \(isSelected ? "selected" : "not selected")")
    }
}

// MARK: - Priority Detail Pill

private struct PriorityDetailPill: View {
    let priority: PlacePriority
    let isSelected: Bool
    let theme: Theme
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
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
        .accessibilityLabel("\(priority.displayName) priority, \(isSelected ? "selected" : "not selected")")
    }
}
