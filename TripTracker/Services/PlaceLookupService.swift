//
//  PlaceLookupService.swift
//  TripTracker
//
//  Protocol stub. Phase 2 refines async signatures and return types once the
//  capture flow defines what it needs.
//

import Foundation

/// Result of a place search query.
///
/// Value type; `Sendable` so results can cross actor boundaries safely.
/// Phase 2 extended: added `locality`, `region`, and `country` for the
/// confirm step of the Add Place flow (populated from MKPlacemark fields).
/// Phase 8-04 extended: added `poiCategoryRaw` for POI→PlaceType inference
/// at save time (captured at search time because MKMapItem is not Sendable).
/// `Hashable` so SwiftUI `ForEach(_, id: \.self)` can iterate result lists (WR-09).
struct PlaceLookupResult: Sendable, Hashable {
    /// Display name of the matching place.
    let name: String
    /// WGS-84 latitude, if resolved.
    let latitude: Double?
    /// WGS-84 longitude, if resolved.
    let longitude: Double?
    /// City or municipality (MKPlacemark.locality).
    let locality: String?
    /// State or administrative area (MKPlacemark.administrativeArea).
    let region: String?
    /// Country name (MKPlacemark.country). Display value only — NEVER pass this
    /// where an ISO code is expected (CR-01: it is the localized full name,
    /// e.g. "United States", not "US").
    let country: String?
    /// ISO 3166-1 alpha-2 country code (MKPlacemark.isoCountryCode), e.g. "US".
    /// Canonical hint for RegionResolver — distinct from the display `country`
    /// name above (CR-01). Defaults to nil for call sites without a placemark.
    var isoCountryCode: String? = nil
    /// Raw description of the MKPointOfInterestCategory captured at search time.
    /// MKMapItem is NOT Sendable — this string captures the category before the
    /// map item is released. Mapped to PlaceType via placeType(forPOICategoryRaw:).
    /// Defaults to nil for call sites that do not have a POI category available
    /// (e.g. current-location results, URL extraction results).
    var poiCategoryRaw: String? = nil
}

/// Resolves free-text place queries to geographic results.
///
/// Conforming types must be `Sendable` so they can be injected into
/// `@MainActor` feature ViewModels without isolation warnings.
/// Phase 2 will narrow the method signature once the capture flow is defined.
protocol PlaceLookupService: Sendable {
    /// Search for places matching `query`.
    ///
    /// - Parameter query: Free-text place name or address.
    /// - Returns: Zero or more matching results, ranked by relevance.
    func search(query: String) async throws -> [PlaceLookupResult]
}
