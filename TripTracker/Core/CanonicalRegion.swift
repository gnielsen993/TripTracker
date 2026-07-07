//
//  CanonicalRegion.swift
//  TripTracker
//
//  Value type representing a canonical geographic region chip (state or country).
//  Downstream plans 09-02 through 09-05 consume the types defined here.
//
//  deriveChips: GREEN — implemented in 09-02.
//  placeMatchesSearch: RED stub — implemented in 09-04.
//  groupSectionTitle: RED stub — implemented in 09-04.
//  isMilestoneNewState: RED stub — implemented in 09-05.
//

import Foundation

// MARK: - CanonicalRegion

/// A canonical geographic region for display as a filter chip.
///
/// Two regions are equal when their displayName, stateCode, and countryCode all match.
/// Conforms to Sendable so it can be passed across actor boundaries (e.g., from
/// a MainActor view model into a background query).
struct CanonicalRegion: Equatable, Sendable {
    /// Display name for the chip label (e.g., "Utah", "Iceland").
    let displayName: String

    /// USPS 2-letter state code for US states (e.g., "UT"), nil for non-US regions.
    let stateCode: String?

    /// ISO 3166-1 alpha-2 country code (e.g., "IS" for Iceland), nil when not resolved.
    let countryCode: String?
}

// MARK: - deriveChips

/// Derives a de-duplicated, sorted array of CanonicalRegion chips from a list of SavedPlaces.
///
/// - Places with nil/empty stateCode AND nil/empty countryCode produce NO chip.
/// - Two places with the same canonical code produce ONE chip.
/// - Result is sorted by displayName ascending.
///
/// GREEN — real algorithm implemented in Plan 09-02.
///
/// - Parameter places: The SavedPlaces to derive chips from.
/// - Returns: Sorted, de-duplicated CanonicalRegion chips.
func deriveChips(from places: [SavedPlace]) -> [CanonicalRegion] {
    var seen = Set<String>()
    var chips: [CanonicalRegion] = []
    for place in places {
        if let code = place.stateCode, !code.isEmpty,
           let name = RegionCatalog.geoJSONStateName(forCode: code) {
            // US state chip — keyed by state code
            if seen.insert("state:\(code)").inserted {
                chips.append(CanonicalRegion(displayName: name, stateCode: code, countryCode: "US"))
            }
        } else if let code = place.countryCode, !code.isEmpty, code != "US",
                  let name = RegionCatalog.geoJSONCountryName(forCode: code) {
            // Non-US country chip — keyed by country code
            if seen.insert("country:\(code)").inserted {
                chips.append(CanonicalRegion(displayName: name, stateCode: nil, countryCode: code))
            }
        }
        // Places with nil/empty codes on both produce NO chip (D-02)
    }
    return chips.sorted { $0.displayName < $1.displayName }
}

// MARK: - placeMatchesSearch

/// Returns true if the place's name, region, or locality matches the query
/// (case-insensitive substring match via localizedStandardContains).
///
/// This is the testable pure-Swift mirror of the #Predicate used in FilteredPlaceListContent.
/// The optional-chaining form is allowed here (outside #Predicate); force-unwrap is only
/// required inside #Predicate (see Pitfall 1 in RESEARCH.md).
///
/// GREEN (09-04)
///
/// - Parameters:
///   - place: The SavedPlace to test.
///   - query: The search string.
/// - Returns: true when query is empty (short-circuit) or any field matches.
func placeMatchesSearch(_ place: SavedPlace, query: String) -> Bool {
    // GREEN (09-04)
    let q = query.trimmingCharacters(in: .whitespaces)
    guard !q.isEmpty else { return true }
    return place.name.localizedStandardContains(q)
        || (place.region.map { $0.localizedStandardContains(q) } ?? false)
        || (place.locality.map { $0.localizedStandardContains(q) } ?? false)
}

// MARK: - groupSectionTitle

/// Returns the section title for a place in a grouped list view.
///
/// Fallback chain (D-10):
///   1. Non-empty `place.region` — the descriptive region vocabulary (e.g. "Southern Utah").
///   2. State name from RegionCatalog for a non-empty `stateCode` (e.g. "UT" → "Utah").
///   3. "Unsorted" for places with nil/empty codes on both dimensions.
///
/// GREEN (09-04)
///
/// - Parameter place: The SavedPlace to title.
/// - Returns: A human-readable section title for grouped list display.
func groupSectionTitle(for place: SavedPlace) -> String {
    // GREEN (09-04)
    if let region = place.region, !region.isEmpty {
        return region
    }
    if let code = place.stateCode, !code.isEmpty,
       let name = RegionCatalog.geoJSONStateName(forCode: code) {
        return name
    }
    return "Unsorted"
}

// MARK: - isMilestoneNewState

/// Returns true when the place's stateCode represents a new state milestone.
///
/// GREEN (09-05)
///
/// A milestone fires when:
///   - The place has a non-nil, non-empty stateCode, AND
///   - That code was NOT already in codesBefore (the user's visited state codes
///     captured BEFORE calling markVisited — see RESEARCH.md Pitfall 4).
///
/// - Parameters:
///   - place: The SavedPlace whose stateCode is tested.
///   - codesBefore: Set of state codes already visited before this mark action.
/// - Returns: true when this mark-visited lights a new state on the passport.
func isMilestoneNewState(place: SavedPlace, codesBefore: Set<String>) -> Bool {
    // GREEN (09-05)
    guard let code = place.stateCode, !code.isEmpty else { return false }
    return !codesBefore.contains(code)
}
