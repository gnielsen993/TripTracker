//
//  ItineraryDraftView.swift
//  TripTracker
//
//  Day-trip draft review screen. NO auto-save (D-13).
//  Shows: RouteMapView (160pt card), stop list with DriveTimePill between stops,
//  feasibility banners above list, and a "Save Trip" CTA.
//
//  Drive time: haversine estimate first (~N min), refined in background via MKDirections
//  (one instance per leg — Pitfall 2). On refinement success pills update in place
//  with animation. On failure keeps ~estimated display (D-07).
//
//  Swipe-to-delete removes a stop from the draft (no confirm — draft is unsaved).
//  Navigating away unsaved shows "Save this trip?" alert.
//  "Save Trip" → TripPlanActor.savePlan(draft) → dismiss.
//
//  Accessibility: respects @Environment(\.accessibilityReduceMotion) for pill updates.
//

import SwiftUI
import MapKit
import SwiftData
import CoreLocation

@MainActor
@Observable
final class ItineraryDraftViewModel {
    var draft: DraftItinerary
    var isSaving: Bool = false
    var saveError: String? = nil
    var showUnsavedAlert: Bool = false
    var saveCompleted: Bool = false

    init(draft: DraftItinerary) {
        self.draft = draft
    }

    /// Removes a stop at the given offset from the draft stop list.
    func deleteStop(at offsets: IndexSet) {
        draft.stops.remove(atOffsets: offsets)
        draft.isModified = true
    }

    /// Refines drive time for a single leg (index 0 = drive to first stop).
    /// Uses DefaultRoutingService — one MKDirections instance per leg (Pitfall 2).
    func refineLeg(index: Int, from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) async {
        let service = DefaultRoutingService()
        do {
            let refined = try await service.refinedDriveTime(from: from, to: to)
            if index < draft.stops.count {
                draft.stops[index].driveTimeSeconds = refined
                draft.stops[index].isRefined = true
            }
        } catch {
            // D-07: Keep haversine estimate on failure — pill stays ~estimated.
        }
    }

    /// Persists the draft via TripPlanActor.savePlan.
    func saveDraft(modelContainer: ModelContainer) async {
        isSaving = true
        saveError = nil
        do {
            let actor = TripPlanActor(modelContainer: modelContainer)
            try await actor.savePlan(draft)
            saveCompleted = true
        } catch {
            saveError = "Couldn't save your trip. Please try again."
        }
        isSaving = false
    }
}

// MARK: - ItineraryDraftView

struct ItineraryDraftView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var viewModel: ItineraryDraftViewModel

    init(draft: DraftItinerary) {
        _viewModel = State(initialValue: ItineraryDraftViewModel(draft: draft))
    }

    private var orderedCoordinates: [CLLocationCoordinate2D] {
        viewModel.draft.stops.compactMap(\.coordinate)
    }

    private var stopNames: [String] {
        viewModel.draft.stops.map(\.name)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {

                // MARK: Route Map Card (160pt)
                RouteMapView(
                    orderedCoordinates: orderedCoordinates,
                    stopNames: stopNames,
                    fullBleed: false
                )
                .frame(height: 160)  // UI-SPEC documented exception: 160pt map card
                .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.m)

                // MARK: Feasibility Banners
                if !viewModel.draft.feasibilityWarnings.isEmpty {
                    VStack(spacing: theme.spacing.s) {
                        ForEach(viewModel.draft.feasibilityWarnings, id: \.message) { warning in
                            FeasibilityBannerView(warning: warning)
                        }
                    }
                    .padding(.horizontal, theme.spacing.m)
                    .padding(.top, theme.spacing.m)
                }

                // MARK: Stop List
                VStack(spacing: 0) {
                    ForEach(Array(viewModel.draft.stops.enumerated()), id: \.element.id) { index, stop in
                        // Drive time pill between stops (not before the first stop).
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

                        StopRowView(stop: stop, index: index, theme: theme)
                            .padding(.horizontal, theme.spacing.m)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    withAnimation {
                                        viewModel.deleteStop(at: IndexSet(integer: index))
                                    }
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                    }
                }
                .padding(.top, theme.spacing.m)

                // MARK: Save Trip CTA
                Button {
                    Task {
                        await viewModel.saveDraft(modelContainer: modelContext.container)
                    }
                } label: {
                    Group {
                        if viewModel.isSaving {
                            ProgressView()
                                .progressViewStyle(.circular)
                                .tint(.white)
                        } else {
                            Text("Save Trip")
                                .font(.system(.body, design: .rounded, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
                    .padding(.vertical, theme.spacing.s)
                    .background(theme.colors.accent)
                    .clipShape(RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous))
                }
                .disabled(viewModel.isSaving || viewModel.draft.stops.isEmpty)
                .padding(.horizontal, theme.spacing.m)
                .padding(.top, theme.spacing.xl)
                .padding(.bottom, theme.spacing.xxl)
                .accessibilityLabel("Save Trip")

                if let error = viewModel.saveError {
                    Text(error)
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.danger)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, theme.spacing.m)
                }
            }
        }
        .background(theme.colors.background)
        .navigationTitle(viewModel.draft.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: theme.spacing.xs) {
                    Text(viewModel.draft.title)
                        .font(theme.typography.headline)
                        .foregroundStyle(theme.colors.textPrimary)
                        .lineLimit(1)
                    draftBadge
                }
            }
        }
        // Background refine tasks — one MKDirections per leg (Pitfall 2).
        .task {
            await refineDriveTimes()
        }
        // Unsaved-changes alert on back navigation.
        .alert("Save this trip?", isPresented: $viewModel.showUnsavedAlert) {
            Button("Keep Trip") {
                Task {
                    await viewModel.saveDraft(modelContainer: modelContext.container)
                }
            }
            Button("Discard", role: .destructive) {
                dismiss()
            }
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("You have unsaved changes to this trip.")
        }
        // Dismiss after successful save.
        .onChange(of: viewModel.saveCompleted) { _, completed in
            if completed {
                dismiss()
            }
        }
    }

    // MARK: - Draft Badge

    private var draftBadge: some View {
        Text("Draft")
            .font(theme.typography.caption)
            .foregroundStyle(theme.colors.textTertiary)
            .padding(.vertical, theme.spacing.xs)
            .padding(.horizontal, theme.spacing.s)
            .background(theme.colors.surface)
            .clipShape(Capsule())
    }

    // MARK: - Background Drive Time Refinement

    private func refineDriveTimes() async {
        guard !viewModel.draft.stops.isEmpty else { return }

        // Build origin → stop pairs (origin is implicit from first stop's position context).
        // Index 0 = first stop's drive time FROM origin. For subsequent stops, prev stop → next.
        // Since we don't have the origin here, refine from stop[i-1] → stop[i] for i >= 1.
        // Stop 0's pill is from origin — we leave it as haversine (origin not stored in draft).
        let stops = viewModel.draft.stops
        for i in 1..<stops.count {
            guard let prevCoord = stops[i - 1].coordinate,
                  let currCoord = stops[i].coordinate else { continue }
            await viewModel.refineLeg(index: i, from: prevCoord, to: currCoord)
        }
    }
}

// MARK: - Stop Row

private struct StopRowView: View {
    let stop: DraftStop
    let index: Int
    let theme: Theme

    var body: some View {
        HStack(spacing: theme.spacing.m) {
            // Stop number circle
            ZStack {
                Circle()
                    .fill(theme.colors.accentMuted)
                    .frame(width: 32, height: 32)
                Text("\(index + 1)")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.accent)
            }

            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                Text(stop.name)
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if let coord = stop.coordinate {
                    Text(String(format: "%.4f, %.4f", coord.latitude, coord.longitude))
                        .font(theme.typography.caption)
                        .foregroundStyle(theme.colors.textTertiary)
                }
            }

            Spacer()
        }
        .frame(minHeight: 44)  // UI-SPEC documented exception: 44pt min touch target
        .padding(.vertical, theme.spacing.s)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Stop \(index + 1): \(stop.name)")
    }
}
