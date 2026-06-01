//
//  ImportBatchActor.swift
//  TripTracker
//
//  Background ModelActor for bulk KMZ/KML import.
//
//  T-04-03-SAVE: Explicit `try modelContext.save()` after the insert loop —
//  background contexts do NOT autosave (Pitfall 7 from RESEARCH.md).
//
//  Placemarks with nil coordinates are silently skipped — they cannot be
//  placed on the map and should not appear in the user's Places list.
//

import Foundation
import SwiftData

/// Background ModelActor that bulk-inserts KML placemarks into SwiftData.
///
/// Constructed at call-site via `ImportBatchActor(modelContainer: modelContext.container)`.
/// All inserts run off the main thread; call from `Task { try await actor.importPlacemarks(...) }`.
@ModelActor
actor ImportBatchActor {

    /// Inserts the selected placemarks as `SavedPlace` records and saves the context.
    ///
    /// - Parameter placemarks: The KMLPlacemark values chosen by the user in the review UI.
    ///
    /// Skips placemarks with nil latitude or longitude (they have no valid location).
    /// Calls `try modelContext.save()` exactly once after the insert loop.
    /// T-04-03-SAVE: explicit save is REQUIRED — background contexts do not autosave.
    func importPlacemarks(_ placemarks: [KMLPlacemark]) throws {
        for placemark in placemarks {
            guard let lat = placemark.latitude, let lon = placemark.longitude else {
                // Nil coordinate — skip silently (T-04-03-COORD guard already rejected OOR coords).
                continue
            }
            let place = SavedPlace(
                name: placemark.name,
                type: placemark.mappedPlaceType,
                latitude: lat,
                longitude: lon,
                sourceKind: .kmzImport
            )
            modelContext.insert(place)
        }
        // REQUIRED: background ModelActor contexts do not autosave (Pitfall 7).
        try modelContext.save()
    }
}
