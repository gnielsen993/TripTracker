//
//  TripPlanActor.swift
//  TripTracker
//
//  Background ModelActor for persisting draft itineraries as TripPlan + ItineraryItem records.
//
//  T-05-08-SAVE: Explicit `try modelContext.save()` after the insert loop —
//  background contexts do NOT autosave (Pitfall 6 from RESEARCH.md).
//
//  Relationship assignment follows the Pitfall 4 post-insert pattern:
//  - Insert TripPlan first via modelContext.insert(plan)
//  - Then for each stop, insert ItineraryItem and call plan.items?.append(item) AFTER insert
//  - Never assign relationships inside init()
//
//  D-13: A draft is transient until the user explicitly calls savePlan — no auto-save.
//

import Foundation
import SwiftData

/// Background ModelActor that persists a `DraftItinerary` as `TripPlan` + `ItineraryItem` records.
///
/// Constructed at call-site via `TripPlanActor(modelContainer: modelContext.container)`.
/// All inserts run off the main thread; call from `Task { try await actor.savePlan(draft) }`.
@ModelActor
actor TripPlanActor {

    /// Persists a draft itinerary as a new `TripPlan` with child `ItineraryItem` records.
    ///
    /// Insert order (Pitfall 4 — post-insert relationship assignment):
    /// 1. Create and insert `TripPlan` first.
    /// 2. For each draft stop: create `ItineraryItem`, insert it, then assign `plan.items?.append(item)`.
    /// 3. Call `try modelContext.save()` — mandatory (Pitfall 6).
    ///
    /// - Parameter draft: The user-reviewed `DraftItinerary` to persist.
    /// - Throws: If `modelContext.save()` fails (e.g., persistence error).
    func savePlan(_ draft: DraftItinerary) throws {
        // Step 1: Create and insert the TripPlan.
        let plan = TripPlan()
        plan.title = draft.title
        plan.regionName = draft.regionName
        plan.isCompleted = false
        plan.createdAt = .now
        plan.updatedAt = .now

        modelContext.insert(plan)

        // Step 2: Insert each ItineraryItem and assign relationship post-insert (Pitfall 4).
        for (index, stop) in draft.stops.enumerated() {
            let item = ItineraryItem()
            item.sortIndex = index
            item.savedPlaceID = stop.placeID
            item.estimatedDriveTimeSeconds = stop.driveTimeSeconds
            item.isRefined = stop.isRefined
            item.dayNumber = stop.dayNumber
            item.dayLabel = stop.dayLabel
            item.notes = ""

            // Insert item into context BEFORE assigning relationship (Pitfall 4).
            modelContext.insert(item)

            // Assign inverse relationship post-insert — never in init().
            plan.items?.append(item)
        }

        // REQUIRED: background ModelActor contexts do not autosave (Pitfall 6).
        try modelContext.save()
    }
}
