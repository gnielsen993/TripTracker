//
//  TrackingStats.swift
//  TripTracker
//
//  Pure stats/visit logic for adventure tracking (TRACK-01, TRACK-07).
//
//  Free functions markVisited/unmarkVisited mutate @Model directly —
//  SwiftData autosaves @Bindable changes on the next RunLoop cycle.
//  No explicit context.save() is required for interactive mark actions;
//  tests that need immediate persistence call context.save() explicitly.
//
//  computeStats derives all counts from live #Predicate queries.
//  Zero stored aggregates — derived values in @Model drift out of sync
//  (RESEARCH.md anti-pattern). Stats are always computed on demand.
//
//  #Predicate limitation: enum types cannot be used in predicates.
//  All predicates use raw-string comparisons (e.g., statusRaw == "visited").
//

import Foundation
import SwiftData

// MARK: - TrackingStats

/// Snapshot of adventure stats derived from live SwiftData queries.
/// All counts are computed fresh from #Predicate queries — never stored.
struct TrackingStats: Sendable, Equatable {
    var placesVisited: Int = 0
    var statesVisited: Int = 0
    var countriesVisited: Int = 0
    var parksVisited: Int = 0
    var trailsCompleted: Int = 0
}

// MARK: - Stats Computation

/// Derives adventure stats from the given ModelContext using live predicate queries.
///
/// Called on the @MainActor so modelContext is on the main context (from SwiftUI views
/// via @Environment(\.modelContext) or from tests via ModelContext(container)).
///
/// Distinct states and countries are computed with Swift Set dedup — SwiftData has no
/// native DISTINCT or GROUP BY (RESEARCH.md Pattern 5, Apple Developer Forums thread/736401).
@MainActor
func computeStats(context: ModelContext) -> TrackingStats {
    var stats = TrackingStats()

    // placesVisited: fetchCount avoids loading full model objects
    let visitedPredicate = #Predicate<SavedPlace> { $0.statusRaw == "visited" }
    let visitedDescriptor = FetchDescriptor<SavedPlace>(predicate: visitedPredicate)
    stats.placesVisited = (try? context.fetchCount(visitedDescriptor)) ?? 0

    // Distinct states and countries: fetch full visited place objects and deduplicate
    // with Set in-memory. SwiftData has no DISTINCT/GROUP BY equivalent (Pattern 5).
    // Note: propertiesToFetch is removed — it does not restrict which fields are
    // returned in SwiftData; it only controls prefetch eagerness, not object shape (WR-09).
    let placeDescriptor = FetchDescriptor<SavedPlace>(predicate: visitedPredicate)
    if let visited = try? context.fetch(placeDescriptor) {
        // 08-02: key off canonical stateCode (USPS 2-letter) so "Southern Utah" free-text
        // is never counted as a state and vocabulary mismatches (UT/Utah/Southern Utah) are
        // resolved. countriesVisited uses canonical ISO country code (e.g. "US").
        stats.statesVisited = Set(
            visited.compactMap { $0.stateCode }.filter { !$0.isEmpty }
        ).count
        stats.countriesVisited = Set(
            visited.compactMap { $0.countryCode }.filter { !$0.isEmpty }
        ).count
    }

    // parksVisited: fetchCount on NationalPark where isVisited == true
    let parksPredicate = #Predicate<NationalPark> { $0.isVisited == true }
    stats.parksVisited = (try? context.fetchCount(
        FetchDescriptor<NationalPark>(predicate: parksPredicate)
    )) ?? 0

    // trailsCompleted: fetchCount on Trail where isCompleted == true
    let trailsPredicate = #Predicate<Trail> { $0.isCompleted == true }
    stats.trailsCompleted = (try? context.fetchCount(
        FetchDescriptor<Trail>(predicate: trailsPredicate)
    )) ?? 0

    return stats
}

// MARK: - Mark Visited / Unmark

/// Sets a SavedPlace to visited status with the given date.
///
/// Mutates the @Model directly — SwiftData autosaves on the next RunLoop cycle.
/// Callers that need immediate persistence (e.g., unit tests) must call
/// `try context.save()` after calling this function.
///
/// - Parameters:
///   - place: The SavedPlace to mark visited.
///   - date: The visit date (defaults to today).
func markVisited(_ place: SavedPlace, on date: Date = .now) {
    place.status = .visited
    place.visitedAt = date
}

/// Removes the visited status and date from a SavedPlace.
///
/// Mutates the @Model directly — SwiftData autosaves on the next RunLoop cycle.
///
/// - Parameter place: The SavedPlace to un-mark.
func unmarkVisited(_ place: SavedPlace) {
    place.status = .saved
    place.visitedAt = nil
}
