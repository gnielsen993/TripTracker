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

    /// Marks a saved trip as complete, setting visited status on all referenced `SavedPlace` records.
    ///
    /// D-15: Reuses the existing `markVisited` free function semantics — sets `status = .visited`
    /// and `visitedAt = endDate` on every `SavedPlace` referenced by the trip's `ItineraryItem`s.
    ///
    /// T-05-15 (Threat): Guards nil/dangling `savedPlaceID` lookups — missing places are skipped,
    /// never crash and never mutate the wrong record.
    ///
    /// - Parameters:
    ///   - planID: The `PersistentIdentifier` of the `TripPlan` to complete.
    ///   - endDate: The trip completion date, stamped on the plan and each visited place.
    /// - Throws: If `modelContext.save()` fails (e.g., persistence error).
    func markComplete(_ planID: PersistentIdentifier, endDate: Date) throws {
        // Fetch the TripPlan by PersistentIdentifier.
        guard let plan = modelContext.model(for: planID) as? TripPlan else { return }

        // Collect all SavedPlace UUIDs referenced by the trip's ordered items.
        let placeIDs = plan.orderedItems.map { $0.savedPlaceID }

        // Fetch all SavedPlaces and filter to those referenced by this trip (T-05-15: nil guard).
        let allPlaces = (try? modelContext.fetch(FetchDescriptor<SavedPlace>())) ?? []
        let placeIDSet = Set(placeIDs)
        let tripPlaces = allPlaces.filter { placeIDSet.contains($0.id) }

        // Mark each referenced SavedPlace as visited (D-15: reuse markVisited semantics).
        for place in tripPlaces {
            place.status = .visited
            place.visitedAt = endDate
        }

        // Stamp the TripPlan completion fields.
        plan.endDate = endDate
        plan.completedAt = Date()
        plan.isCompleted = true
        plan.updatedAt = Date()

        // REQUIRED: background ModelActor contexts do not autosave (Pitfall 6).
        try modelContext.save()
    }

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
