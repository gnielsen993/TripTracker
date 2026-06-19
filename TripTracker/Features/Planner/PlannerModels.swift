//
//  PlannerModels.swift
//  TripTracker
//
//  Transient draft value types for the trip planning UI.
//  NOT @Model — these exist only in memory for the duration of the draft session.
//  D-13: A generated itinerary is a draft until the user explicitly saves it via TripPlanActor.
//
//  DraftItinerary → TripPlan + [ItineraryItem] via TripPlanActor.savePlan(_:)
//

import Foundation
import CoreLocation

// MARK: - DraftStop

/// A single stop in a draft itinerary.
///
/// Carries the place reference (`placeID`), display data (`name`, `coordinate`),
/// and drive-time state that starts as a haversine estimate and may refine to a
/// MKDirections-confirmed value (D-06, D-07).
struct DraftStop: Identifiable {
    /// Stable identity for SwiftUI `ForEach` and animations.
    let id: UUID
    /// Reference to the underlying `SavedPlace` (UUID — not a live SwiftData object).
    let placeID: UUID
    /// Display name of the place.
    let name: String
    /// Coordinate for map rendering and routing (may be nil for places without geocoding).
    let coordinate: CLLocationCoordinate2D?
    /// Drive time to reach this stop from the previous stop (seconds).
    /// Starts as a haversine estimate; updated in place when MKDirections refines (D-06).
    var driveTimeSeconds: TimeInterval
    /// `false` when the drive time is a haversine estimate (shows "~" prefix in UI).
    /// `true` when confirmed by MKDirections (no "~" prefix) per D-07.
    var isRefined: Bool
    /// Day number within the itinerary (0 = day trip; 1+ = multi-day).
    let dayNumber: Int
    /// Display label for the day group (e.g., "Day 1 — Zion area"), editable by the user.
    var dayLabel: String
    /// Position within the overall stop list; used to reassign ascending order after drag-reorder.
    /// Updated by `updateSortIndexes()` in ItineraryDraftView whenever stops are reordered/added/removed.
    var sortIndex: Int

    init(
        id: UUID = UUID(),
        placeID: UUID,
        name: String,
        coordinate: CLLocationCoordinate2D?,
        driveTimeSeconds: TimeInterval,
        isRefined: Bool = false,
        dayNumber: Int = 0,
        dayLabel: String = "",
        sortIndex: Int = 0
    ) {
        self.id = id
        self.placeID = placeID
        self.name = name
        self.coordinate = coordinate
        self.driveTimeSeconds = driveTimeSeconds
        self.isRefined = isRefined
        self.dayNumber = dayNumber
        self.dayLabel = dayLabel
        self.sortIndex = sortIndex
    }
}

// MARK: - DraftItinerary

/// An in-memory draft itinerary built by `DefaultPlannerEngine`.
///
/// Not persisted until the user explicitly taps "Save Trip" (D-13).
/// All mutations are value-type changes on this struct — the SwiftData store is
/// only touched when `TripPlanActor.savePlan(_:)` is called.
struct DraftItinerary {
    /// Trip title (e.g., "Day Trip from Zion" — editable by the user before saving).
    var title: String
    /// Dominant region name derived from stop localities (e.g., "Southern Utah").
    var regionName: String
    /// Ordered stops in the itinerary.
    var stops: [DraftStop]
    /// Active feasibility warnings. Non-blocking — displayed inline above the stop list (D-04).
    var feasibilityWarnings: [FeasibilityWarning]
    /// `true` when the draft has been modified by the user since it was generated
    /// (e.g., a stop was removed or reordered).
    var isModified: Bool

    init(
        title: String,
        regionName: String = "",
        stops: [DraftStop] = [],
        feasibilityWarnings: [FeasibilityWarning] = [],
        isModified: Bool = false
    ) {
        self.title = title
        self.regionName = regionName
        self.stops = stops
        self.feasibilityWarnings = feasibilityWarnings
        self.isModified = isModified
    }
}

// MARK: - Drive-Time Label Helper

/// Formats a drive-time value for display in `DriveTimePill`.
///
/// - Returns `"~N min"` when not yet refined by MKDirections (haversine estimate).
/// - Returns `"N min"` when confirmed by MKDirections (no tilde).
///
/// Both forms round to whole minutes. The tilde follows the D-07 "~estimated" marker spec.
/// VoiceOver accessibility label should use `driveTimeLabel(seconds:isRefined:) + " drive"` with
/// the tilde stripped — e.g., "10 minute drive".
///
/// - Parameters:
///   - seconds: Drive time in seconds.
///   - isRefined: `true` if confirmed by MKDirections; `false` for haversine estimate.
/// - Returns: Localized display string.
func driveTimeLabel(seconds: TimeInterval, isRefined: Bool) -> String {
    let minutes = Int((seconds / 60).rounded())
    let prefix = isRefined ? "" : "~"
    return "\(prefix)\(minutes) min"
}
