//
//  CanonicalRegion.swift
//  TripTracker
//
//  Value type representing a canonical geographic region chip (state or country).
//  Downstream plans 09-02 through 09-05 consume the types defined here.
//
//  deriveChips: RED stub — implemented in 09-02.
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
/// RED stub — returns [] until Plan 09-02 implements the real algorithm.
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

/// Returns true if the place's name or region matches the query (case-insensitive substring match).
///
/// RED stub — implemented in 09-04.
///
/// - Parameters:
///   - place: The SavedPlace to test.
///   - query: The search string.
/// - Returns: Always false in this stub.
func placeMatchesSearch(_ place: SavedPlace, query: String) -> Bool {
    // RED stub — implemented in 09-04
    return false
}

// MARK: - groupSectionTitle

/// Returns the section title for a place in a grouped list view.
///
/// For a place with a known stateCode, returns the state name. For nil-both places,
/// returns "Unsorted".
///
/// RED stub — implemented in 09-04.
///
/// - Parameter place: The SavedPlace to title.
/// - Returns: Always "Unsorted" in this stub.
func groupSectionTitle(for place: SavedPlace) -> String {
    // RED stub — implemented in 09-04
    return "Unsorted"
}

// MARK: - isMilestoneNewState

/// Returns true when the place's stateCode is not in the before-set (new state milestone).
///
/// RED stub — implemented in 09-05.
///
/// - Parameters:
///   - place: The SavedPlace whose stateCode is tested.
///   - codesBefore: The set of state codes already seen before this save.
/// - Returns: Always false in this stub.
func isMilestoneNewState(place: SavedPlace, codesBefore: Set<String>) -> Bool {
    // RED stub — implemented in 09-05
    return false
}
