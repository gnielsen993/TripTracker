//
//  KMZImportReviewView.swift
//  TripTracker
//
//  Checkbox bulk-review sheet for KMZ/KML import.
//
//  D-08: all placemarks start selected; select-all / deselect-all toggle.
//  D-09: placemarks within 500m of an existing pin show "Possible duplicate" badge.
//  D-10: mapped PlaceType shown per row from KMZCategoryMapper.
//  D-13: presented as .sheet() — never .fullScreenCover().
//
//  Duplicate detection reuses AddPlaceViewModel.checkForDuplicate (nonisolated pure function).
//  Bulk insert uses ImportBatchActor (@ModelActor, explicit save after loop).
//

import SwiftUI
import SwiftData
import CoreLocation

struct KMZImportReviewView: View {
    let placemarks: [KMLPlacemark]
    let onDismiss: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Query private var allPlaces: [SavedPlace]

    @State private var selectedIndices: Set<Int>
    @State private var isImporting: Bool = false
    @State private var importError: String? = nil

    // D-08: default all placemarks selected.
    init(placemarks: [KMLPlacemark], onDismiss: @escaping () -> Void) {
        self.placemarks = placemarks
        self.onDismiss = onDismiss
        _selectedIndices = State(initialValue: Set(placemarks.indices))
    }

    var body: some View {
        NavigationStack {
            List {
                // Select-all / deselect-all toggle (D-08).
                Section {
                    Toggle(isOn: Binding(
                        get: { selectedIndices.count == placemarks.count && !placemarks.isEmpty },
                        set: { all in
                            selectedIndices = all ? Set(placemarks.indices) : []
                        }
                    )) {
                        Text("Select All")
                            .font(theme.typography.body)
                            .foregroundStyle(theme.colors.textPrimary)
                    }
                    .tint(theme.colors.accent)
                    .listRowBackground(theme.colors.surface)
                }

                // Placemark rows with per-row checkboxes and optional duplicate badge.
                Section {
                    ForEach(Array(placemarks.enumerated()), id: \.offset) { index, placemark in
                        let duplicate = isDuplicate(placemark)
                        HStack(alignment: .center, spacing: theme.spacing.m) {
                            Toggle(
                                "",
                                isOn: Binding(
                                    get: { selectedIndices.contains(index) },
                                    set: { checked in
                                        if checked { selectedIndices.insert(index) }
                                        else { selectedIndices.remove(index) }
                                    }
                                )
                            )
                            .labelsHidden()
                            .tint(theme.colors.accent)
                            .frame(width: 44)

                            VStack(alignment: .leading, spacing: theme.spacing.xs) {
                                Text(placemark.name.isEmpty ? "Unnamed Place" : placemark.name)
                                    .font(theme.typography.body)
                                    .foregroundStyle(theme.colors.textPrimary)

                                if duplicate {
                                    // D-09: inline badge; row stays checked by default.
                                    Text("Possible duplicate")
                                        .font(theme.typography.caption)
                                        .foregroundStyle(theme.colors.warning)
                                }
                            }

                            Spacer()

                            Text(placemark.mappedPlaceType.displayName)
                                .font(theme.typography.caption)
                                .foregroundStyle(theme.colors.textSecondary)
                        }
                        .listRowBackground(theme.colors.surface)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(rowAccessibilityLabel(placemark: placemark, isDuplicate: duplicate))
                    }
                }

                // Error notice (non-blocking).
                if let error = importError {
                    Section {
                        Text(error)
                            .font(theme.typography.caption)
                            .foregroundStyle(theme.colors.warning)
                            .listRowBackground(theme.colors.surface)
                    }
                }

                // Import action button.
                Section {
                    Button {
                        Task { await importSelected() }
                    } label: {
                        if isImporting {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("Import \(selectedIndices.count) Places")
                                .font(theme.typography.headline)
                                .foregroundStyle(theme.colors.background)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, theme.spacing.l)
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: theme.radii.md, style: .continuous)
                            .fill(selectedIndices.isEmpty ? theme.colors.border : theme.colors.accent)
                    )
                    .disabled(selectedIndices.isEmpty || isImporting)
                    .listRowBackground(theme.colors.surface)
                    .listRowInsets(EdgeInsets(
                        top: theme.spacing.l,
                        leading: theme.spacing.l,
                        bottom: theme.spacing.l,
                        trailing: theme.spacing.l
                    ))
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.colors.background)
            .navigationTitle("Review Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { onDismiss() }
                        .tint(theme.colors.accent)
                }
            }
        }
    }

    // MARK: - Helpers

    /// Returns true if `placemark` is within 500m of an existing saved place (D-09, IMPORT-07).
    ///
    /// Reuses `AddPlaceViewModel.checkForDuplicate` — a `nonisolated` pure function
    /// so it can be called synchronously without a @MainActor hop.
    private func isDuplicate(_ placemark: KMLPlacemark) -> Bool {
        guard let lat = placemark.latitude, let lon = placemark.longitude else { return false }
        let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        return AddPlaceViewModel().checkForDuplicate(coordinate: coord, in: allPlaces) != nil
    }

    private func rowAccessibilityLabel(placemark: KMLPlacemark, isDuplicate: Bool) -> String {
        let name = placemark.name.isEmpty ? "Unnamed Place" : placemark.name
        let type = placemark.mappedPlaceType.displayName
        let dupSuffix = isDuplicate ? ", possible duplicate" : ""
        return "\(name), \(type)\(dupSuffix)"
    }

    /// Bulk-imports the selected placemarks via `ImportBatchActor`.
    private func importSelected() async {
        guard !selectedIndices.isEmpty else { return }
        isImporting = true
        importError = nil
        defer { isImporting = false }

        let selected = selectedIndices.sorted().map { placemarks[$0] }
        let actor = ImportBatchActor(modelContainer: modelContext.container)
        do {
            try await actor.importPlacemarks(selected)
            onDismiss()
        } catch {
            // Surface a non-blocking notice; do not crash.
            importError = "Import failed: \(error.localizedDescription)"
        }
    }
}
