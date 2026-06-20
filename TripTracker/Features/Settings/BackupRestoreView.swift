//
//  BackupRestoreView.swift
//  TripTracker
//
//  Confirm-before / result-after sheet for JSON backup restore (SETT-03, D-10).
//
//  Flow:
//    1. CONFIRM — decode the backup Data, show per-type counts, "Restore" button.
//    2. APPLY   — hand the raw Data (never a URL) to BackupRestoreActor.restore.
//    3. RESULT  — show a summary sentence from RestoreResult.
//
//  Security (Pitfall 2): the caller (SettingsView) reads `Data` inside the
//  fileImporter's security-scoped resource block on @MainActor. Only `Data`
//  crosses the actor boundary — this view never sees the file URL.
//
//  A malformed / unparseable file surfaces a readable error here (T-06-04),
//  never a crash.
//

import SwiftUI
import SwiftData

struct BackupRestoreView: View {
    /// Raw backup bytes, already read inside the caller's security scope.
    let data: Data
    let onDismiss: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext

    // Decoded envelope for the confirm-screen counts (nil until decoded / on error).
    @State private var envelope: BackupEnvelope?
    @State private var decodeError: String?

    // Restore execution state.
    @State private var isRestoring: Bool = false
    @State private var restoreError: String?
    @State private var restoreResult: RestoreResult?

    var body: some View {
        NavigationStack {
            List {
                if let restoreResult {
                    resultSection(restoreResult)
                } else if let envelope {
                    confirmSection(envelope)
                } else if let decodeError {
                    errorSection(decodeError)
                } else {
                    Section {
                        HStack(spacing: theme.spacing.s) {
                            ProgressView().tint(theme.colors.accent)
                            Text("Reading backup…")
                                .font(theme.typography.body)
                                .foregroundStyle(theme.colors.textSecondary)
                        }
                        .listRowBackground(theme.colors.surface)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.colors.background)
            .navigationTitle("Restore Backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(restoreResult == nil ? "Cancel" : "Done") { onDismiss() }
                        .tint(theme.colors.accent)
                }
            }
        }
        .task { decodeEnvelope() }
    }

    // MARK: - Confirm

    @ViewBuilder
    private func confirmSection(_ envelope: BackupEnvelope) -> some View {
        Section {
            VStack(alignment: .leading, spacing: theme.spacing.s) {
                Text("This backup contains:")
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textPrimary)
                ForEach(countLines(for: envelope), id: \.self) { line in
                    Text("• \(line)")
                        .font(theme.typography.callout)
                        .foregroundStyle(theme.colors.textSecondary)
                }
                Text("Restoring merges this backup into your data. Existing items are kept; nothing is deleted.")
                    .font(theme.typography.caption)
                    .foregroundStyle(theme.colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, theme.spacing.xs)
            }
            .listRowBackground(theme.colors.surface)
            .listRowInsets(EdgeInsets(top: theme.spacing.l, leading: theme.spacing.l, bottom: theme.spacing.l, trailing: theme.spacing.l))
        }

        if let restoreError {
            errorSection(restoreError)
        }

        Section {
            Button {
                Task { await applyRestore() }
            } label: {
                if isRestoring {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Text("Restore")
                        .font(theme.typography.headline)
                        .foregroundStyle(theme.colors.background)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, theme.spacing.l)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                    .fill(theme.colors.accent)
            )
            .disabled(isRestoring)
            .listRowBackground(theme.colors.surface)
            .listRowInsets(EdgeInsets(top: theme.spacing.l, leading: theme.spacing.l, bottom: theme.spacing.l, trailing: theme.spacing.l))
        }
    }

    // MARK: - Result

    @ViewBuilder
    private func resultSection(_ result: RestoreResult) -> some View {
        Section {
            VStack(alignment: .leading, spacing: theme.spacing.s) {
                Text("Restore complete")
                    .font(theme.typography.headline)
                    .foregroundStyle(theme.colors.textPrimary)
                Text(summarySentence(for: result))
                    .font(theme.typography.body)
                    .foregroundStyle(theme.colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .listRowBackground(theme.colors.surface)
            .listRowInsets(EdgeInsets(top: theme.spacing.l, leading: theme.spacing.l, bottom: theme.spacing.l, trailing: theme.spacing.l))
        }
    }

    // MARK: - Error

    @ViewBuilder
    private func errorSection(_ message: String) -> some View {
        Section {
            Text(message)
                .font(theme.typography.callout)
                .foregroundStyle(theme.colors.warning)
                .fixedSize(horizontal: false, vertical: true)
                .listRowBackground(theme.colors.surface)
                .listRowInsets(EdgeInsets(top: theme.spacing.l, leading: theme.spacing.l, bottom: theme.spacing.l, trailing: theme.spacing.l))
        }
    }

    // MARK: - Logic

    /// Decode the backup bytes for the confirm-screen counts.
    /// A malformed file surfaces a readable error instead of crashing (T-06-04).
    private func decodeEnvelope() {
        guard envelope == nil, decodeError == nil else { return }
        do {
            envelope = try JSONDecoder().decode(BackupEnvelope.self, from: data)
        } catch {
            decodeError = "This file is not a valid TripTracker backup and can't be read."
        }
    }

    /// Hand the raw `Data` to the background actor and show the result summary.
    /// Only `Data` crosses the actor boundary — never a URL (Pitfall 2).
    private func applyRestore() async {
        guard !isRestoring else { return }
        isRestoring = true
        restoreError = nil
        defer { isRestoring = false }

        do {
            let actor = BackupRestoreActor(modelContainer: modelContext.container)
            restoreResult = try await actor.restore(from: data)
        } catch {
            restoreError = error.localizedDescription
        }
    }

    /// Per-type count lines for the confirm screen (omits empty types).
    private func countLines(for envelope: BackupEnvelope) -> [String] {
        var lines: [String] = []
        func add(_ count: Int, _ singular: String, _ plural: String) {
            guard count > 0 else { return }
            lines.append("\(count) \(count == 1 ? singular : plural)")
        }
        add(envelope.savedPlaces.count, "place", "places")
        add(envelope.tripPlans.count, "trip", "trips")
        add(envelope.itineraryItems.count, "itinerary item", "itinerary items")
        add(envelope.completionRecords.count, "completion record", "completion records")
        add(envelope.parkFlags.count, "park flag", "park flags")
        add(envelope.trailFlags.count, "trail flag", "trail flags")
        if lines.isEmpty { lines.append("no items") }
        return lines
    }

    /// One-sentence summary of what the restore did (D-10).
    private func summarySentence(for result: RestoreResult) -> String {
        var parts: [String] = []
        if result.placesInserted > 0 { parts.append("imported \(result.placesInserted) place\(result.placesInserted == 1 ? "" : "s")") }
        if result.placesSkipped > 0 { parts.append("skipped \(result.placesSkipped) duplicate\(result.placesSkipped == 1 ? "" : "s")") }
        if result.plansInserted > 0 { parts.append("\(result.plansInserted) trip\(result.plansInserted == 1 ? "" : "s")") }
        if result.itemsInserted > 0 { parts.append("\(result.itemsInserted) itinerary item\(result.itemsInserted == 1 ? "" : "s")") }
        if result.recordsInserted > 0 { parts.append("\(result.recordsInserted) completion record\(result.recordsInserted == 1 ? "" : "s")") }
        if result.parkFlagsApplied > 0 { parts.append("\(result.parkFlagsApplied) park flag\(result.parkFlagsApplied == 1 ? "" : "s")") }
        if result.trailFlagsApplied > 0 { parts.append("\(result.trailFlagsApplied) trail flag\(result.trailFlagsApplied == 1 ? "" : "s")") }

        guard !parts.isEmpty else { return "Nothing new to import — your data already includes everything in this backup." }
        let sentence = parts.joined(separator: ", ")
        return sentence.prefix(1).uppercased() + sentence.dropFirst() + "."
    }
}
