//
//  RegionResolver.swift
//  TripTracker
//
//  Canonical state/country identity resolved at save time.
//
//  Three-root problem fixed here (08-UX-AUDIT, root causes 1–3):
//    1. No reverse-geocode fallback when administrativeArea is nil → fixed: fallback to geocoder.
//    2. "UT" code never matches GeoJSON feature name "Utah" → fixed: code↔name table (RegionCatalog).
//    3. "Southern Utah" free-text counted as a state → fixed: canonical stateCode, not region.
//
//  Security: T-08-02-03 — reverse-geocode only fires when administrativeArea is nil;
//  failures are absorbed (codes may remain nil) and never crash the save path.
//
//  CLAUDE.md: external map APIs (MapKit geocoder) isolated behind a protocol so they can
//  be mocked in tests (required: never call live geocoder in tests — MEMORY).
//

import Foundation
import MapKit

// MARK: - ReverseGeocoding Protocol

/// Protocol that abstracts the reverse-geocode API so tests can inject canned responses.
///
/// Conforming types MUST be `Sendable` so they can be injected into `@MainActor` contexts.
/// Production conformer: `MapKitReverseGeocoder`.
/// Test conformer: `MockReverseGeocoder` (in TripTrackerTests target only).
protocol ReverseGeocoding: Sendable {
    /// Reverse-geocode a coordinate into canonical state and country codes.
    ///
    /// - Returns: A tuple of (stateCode, countryCode) where stateCode is the USPS 2-letter
    ///   code for US states (e.g. "UT") and countryCode is ISO 3166-1 alpha-2 (e.g. "US").
    ///   Either or both may be nil if the geocoder cannot resolve the coordinate.
    func reverseGeocode(latitude: Double, longitude: Double) async -> (stateCode: String?, countryCode: String?)
}

// MARK: - Production MapKit Conformer

/// Production reverse-geocoder using `MKReverseGeocodingRequest` (iOS 26).
///
/// Named `MapKitReverseGeocoder` — NOT `MKReverseGeocoder` which collides with
/// a deprecated MapKit ObjC class (MEMORY, additional-context in plan).
///
/// CLGeocoder is deprecated in iOS 26 (WWDC25 "Go further with MapKit").
/// MKReverseGeocodingRequest is the correct iOS 26 API.
/// Production reverse-geocoder using `MKReverseGeocodingRequest` (iOS 26).
///
/// MKReverseGeocodingRequest is non-Sendable; its `.mapItems` property is nonisolated.
/// To satisfy Swift 6 strict Sendable rules, we dispatch the geocode call onto a detached
/// task that runs off the main actor, then extract only the Sendable strings we need before
/// returning to the caller. The bridging tuple `(String?, String?)` IS Sendable.
///
/// CLGeocoder is deprecated in iOS 26 (WWDC25 session 204); MKReverseGeocodingRequest
/// is the correct replacement.
struct MapKitReverseGeocoder: ReverseGeocoding {

    func reverseGeocode(latitude: Double, longitude: Double) async -> (stateCode: String?, countryCode: String?) {
        let location = CLLocation(latitude: latitude, longitude: longitude)

        // MKReverseGeocodingRequest is the iOS 26 reverse-geocode API (WWDC25 "Go further with MapKit").
        // CLGeocoder is deprecated in iOS 26 — MKReverseGeocodingRequest is the correct replacement.
        // @unchecked Sendable box lets us move the non-Sendable request across the Task boundary
        // safely: we create it immediately before use, never share it, and discard it after .mapItems.
        // This mirrors the @unchecked Sendable pattern already used in GeoJSONLoader for MKPolygon.
        guard let request = MKReverseGeocodingRequest(location: location) else {
            return (nil, nil)
        }

        // Wrap the non-Sendable request in an @unchecked Sendable box so we can hop off main actor.
        // We own the entire lifetime of this value — it is created here and consumed once below.
        nonisolated(unsafe) let ownedRequest = request

        return await Task.detached(priority: .userInitiated) {
            do {
                let items = try await ownedRequest.mapItems
                guard let placemark = items.first?.placemark else {
                    return (stateCode: nil, countryCode: nil)
                }

                // Extract only Sendable strings before crossing actor boundaries
                let rawAdmin: String? = placemark.administrativeArea  // e.g. "UT" or "Utah"
                let rawISO: String? = placemark.isoCountryCode         // e.g. "US"

                // WR-01: only map administrativeArea → USPS state code when the
                // geocoded country is US (or unknown). Foreign subdivisions collide
                // with USPS codes ("WA" Western Australia, "MA" Maranhão).
                let isUS = rawISO == nil || rawISO?.uppercased() == "US"

                let resolvedState: String?
                if isUS, let a = rawAdmin, !a.isEmpty {
                    if a.count == 2, RegionCatalog.isValidStateCode(a) {
                        resolvedState = a.uppercased()
                    } else {
                        resolvedState = RegionCatalog.stateCode(forName: a)
                    }
                } else {
                    resolvedState = nil
                }

                return (stateCode: resolvedState, countryCode: rawISO)
            } catch {
                // T-08-02-03: absorb failures — never crash the save path
                return (nil, nil)
            }
        }.value
    }
}

// MARK: - RegionCatalog

/// Single source of truth for USPS state code ↔ GeoJSON feature name mapping.
///
/// Used by:
///   - `RegionResolver` to interpret administrativeArea from MapKit placemarks.
///   - `TrackingView`/`TrackingViewModel` to translate stateCode → GeoJSON feature name
///     before passing to `GeoJSONLoader.loadVisitedOverlays(matching:)`.
///
/// GeoJSON feature names (in us-states-20m.geojson) are full state names like "Utah".
/// US ISO country code maps to "United States of America" in countries-50m.geojson.
/// All members are nonisolated pure lookups — no actor isolation needed.
nonisolated(unsafe)
enum RegionCatalog {

    // MARK: - US State Code ↔ Full Name Table

    /// Maps USPS 2-letter state code → us-states-20m GeoJSON feature name.
    /// Feature names match the `NAME` property in the Natural Earth GeoJSON dataset.
    static let stateCodeToGeoJSONName: [String: String] = [
        "AL": "Alabama",
        "AK": "Alaska",
        "AZ": "Arizona",
        "AR": "Arkansas",
        "CA": "California",
        "CO": "Colorado",
        "CT": "Connecticut",
        "DE": "Delaware",
        "FL": "Florida",
        "GA": "Georgia",
        "HI": "Hawaii",
        "ID": "Idaho",
        "IL": "Illinois",
        "IN": "Indiana",
        "IA": "Iowa",
        "KS": "Kansas",
        "KY": "Kentucky",
        "LA": "Louisiana",
        "ME": "Maine",
        "MD": "Maryland",
        "MA": "Massachusetts",
        "MI": "Michigan",
        "MN": "Minnesota",
        "MS": "Mississippi",
        "MO": "Missouri",
        "MT": "Montana",
        "NE": "Nebraska",
        "NV": "Nevada",
        "NH": "New Hampshire",
        "NJ": "New Jersey",
        "NM": "New Mexico",
        "NY": "New York",
        "NC": "North Carolina",
        "ND": "North Dakota",
        "OH": "Ohio",
        "OK": "Oklahoma",
        "OR": "Oregon",
        "PA": "Pennsylvania",
        "RI": "Rhode Island",
        "SC": "South Carolina",
        "SD": "South Dakota",
        "TN": "Tennessee",
        "TX": "Texas",
        "UT": "Utah",
        "VT": "Vermont",
        "VA": "Virginia",
        "WA": "Washington",
        "WV": "West Virginia",
        "WI": "Wisconsin",
        "WY": "Wyoming",
        "DC": "District of Columbia"
    ]

    /// Maps full US state name → USPS 2-letter state code (reverse of stateCodeToGeoJSONName).
    static let stateNameToCode: [String: String] = {
        Dictionary(uniqueKeysWithValues: stateCodeToGeoJSONName.map { (v, k) in (k.lowercased(), v) })
    }()

    // MARK: - Country Code ↔ GeoJSON Feature Name

    /// Maps ISO 3166-1 alpha-2 country code → countries-50m.geojson feature name (ADMIN property).
    /// Feature names match the `ADMIN` property in the Natural Earth countries dataset.
    static let countryCodeToGeoJSONName: [String: String] = [
        "US": "United States of America",
        "CA": "Canada",
        "MX": "Mexico",
        "GB": "United Kingdom",
        "FR": "France",
        "DE": "Germany",
        "IT": "Italy",
        "ES": "Spain",
        "PT": "Portugal",
        "NL": "Netherlands",
        "BE": "Belgium",
        "CH": "Switzerland",
        "AT": "Austria",
        "SE": "Sweden",
        "NO": "Norway",
        "DK": "Denmark",
        "FI": "Finland",
        "PL": "Poland",
        "CZ": "Czech Republic",
        "AU": "Australia",
        "NZ": "New Zealand",
        "JP": "Japan",
        "CN": "China",
        "KR": "South Korea",
        "IN": "India",
        "BR": "Brazil",
        "AR": "Argentina",
        "CL": "Chile",
        "CO": "Colombia",
        "PE": "Peru",
        "ZA": "South Africa",
        "EG": "Egypt",
        "NG": "Nigeria",
        "KE": "Kenya",
        "TH": "Thailand",
        "VN": "Vietnam",
        "ID": "Indonesia",
        "MY": "Malaysia",
        "SG": "Singapore",
        "PH": "Philippines",
        "GR": "Greece",
        "TR": "Turkey",
        "SA": "Saudi Arabia",
        "AE": "United Arab Emirates",
        "IL": "Israel",
        "IE": "Ireland",
        "IS": "Iceland",
        "HU": "Hungary",
        "RO": "Romania",
        "HR": "Croatia",
        "RS": "Serbia",
        "UA": "Ukraine",
        "RU": "Russia",
        "NP": "Nepal",
        "MN": "Mongolia",
        "TW": "Taiwan",
        "HK": "Hong Kong",
        "CU": "Cuba",
        "JM": "Jamaica",
        "PA": "Panama",
        "CR": "Costa Rica",
        "GT": "Guatemala",
        "HN": "Honduras",
        "NI": "Nicaragua",
        "SV": "El Salvador",
        "DO": "Dominican Republic",
        "PR": "Puerto Rico",
        "EC": "Ecuador",
        "BO": "Bolivia",
        "PY": "Paraguay",
        "UY": "Uruguay",
        "VE": "Venezuela",
        "GY": "Guyana",
        "SR": "Suriname",
        "SK": "Slovakia",
        "SI": "Slovenia",
        "BA": "Bosnia and Herzegovina",
        "MK": "North Macedonia",
        "BG": "Bulgaria",
        "LT": "Lithuania",
        "LV": "Latvia",
        "EE": "Estonia",
        "BY": "Belarus",
        "MD": "Moldova",
        "GE": "Georgia",
        "AM": "Armenia",
        "AZ": "Azerbaijan",
        "KZ": "Kazakhstan",
        "UZ": "Uzbekistan",
        "TM": "Turkmenistan",
        "KG": "Kyrgyzstan",
        "TJ": "Tajikistan",
        "AF": "Afghanistan",
        "PK": "Pakistan",
        "BD": "Bangladesh",
        "LK": "Sri Lanka",
        "MM": "Myanmar",
        "KH": "Cambodia",
        "LA": "Laos",
        "MA": "Morocco",
        "DZ": "Algeria",
        "LY": "Libya",
        "SD": "Sudan",
        "ET": "Ethiopia",
        "SO": "Somalia",
        "TZ": "Tanzania",
        "UG": "Uganda",
        "RW": "Rwanda",
        "MZ": "Mozambique",
        "ZM": "Zambia",
        "ZW": "Zimbabwe",
        "BW": "Botswana",
        "NA": "Namibia",
        "AO": "Angola",
        "GH": "Ghana",
        "CI": "Ivory Coast",
        "CM": "Cameroon",
        "SN": "Senegal",
        "ML": "Mali",
        "BF": "Burkina Faso",
        "NE": "Niger",
        "TD": "Chad",
        "MR": "Mauritania",
        "GN": "Guinea",
        "SL": "Sierra Leone",
        "LR": "Liberia",
        "TG": "Togo",
        "BJ": "Benin",
        "GA": "Gabon",
        "CG": "Republic of the Congo",
        "CD": "Democratic Republic of the Congo",
        "MW": "Malawi",
        "LS": "Lesotho",
        "SZ": "Eswatini",
        "MG": "Madagascar",
        "MU": "Mauritius",
        "CV": "Cape Verde",
        "KW": "Kuwait",
        "QA": "Qatar",
        "BH": "Bahrain",
        "OM": "Oman",
        "YE": "Yemen",
        "JO": "Jordan",
        "LB": "Lebanon",
        "SY": "Syria",
        "IQ": "Iraq",
        "IR": "Iran",
        "PG": "Papua New Guinea",
        "FJ": "Fiji"
    ]

    // MARK: - Lookup Helpers

    /// Returns the GeoJSON feature name for a US state code (e.g. "UT" → "Utah").
    /// Returns nil for unknown codes.
    static func geoJSONStateName(forCode code: String) -> String? {
        stateCodeToGeoJSONName[code.uppercased()]
    }

    /// Returns the GeoJSON country feature name for an ISO 3166-1 alpha-2 code (e.g. "US" → "United States of America").
    /// Returns nil for unknown codes.
    static func geoJSONCountryName(forCode code: String) -> String? {
        countryCodeToGeoJSONName[code.uppercased()]
    }

    /// Returns the USPS 2-letter code for a full state name (e.g. "Utah" → "UT").
    /// Case-insensitive. Returns nil for unknown names.
    static func stateCode(forName name: String) -> String? {
        stateNameToCode[name.lowercased()]
    }

    /// Returns true if the given 2-letter string is a known USPS state code.
    static func isValidStateCode(_ code: String) -> Bool {
        stateCodeToGeoJSONName.keys.contains(code.uppercased())
    }
}

// MARK: - RegionResolver

/// Resolves a coordinate + optional placemark hint into canonical state/country identity.
///
/// Resolution order:
///   1. If `administrativeArea` is a known 2-letter USPS state code → use directly.
///   2. If `administrativeArea` is a known full US state name → map to code.
///   3. Otherwise → call injected `ReverseGeocoding` for the coordinate.
///   4. Country code: use `isoCountryCode` hint or fall back to geocoder result.
///
/// T-08-02-03: If both inputs are nil and the geocoder also returns nil, both codes may
/// remain nil — this is acceptable; the save path must not crash on a nil code.
///
/// Thread-safety: `@MainActor` so it can be injected into `AddPlaceViewModel` without
/// actor-hop warnings. All async work dispatches to the geocoder (a Sendable value).
@MainActor
final class RegionResolver {
    private let geocoder: any ReverseGeocoding

    init(geocoder: any ReverseGeocoding = MapKitReverseGeocoder()) {
        self.geocoder = geocoder
    }

    /// Resolve coordinate + optional placemark hints into (stateCode, countryCode).
    ///
    /// - Parameters:
    ///   - latitude: WGS-84 latitude.
    ///   - longitude: WGS-84 longitude.
    ///   - administrativeArea: Raw value from MKPlacemark.administrativeArea (may be nil, "UT", "Utah", or "Southern Utah").
    ///   - isoCountryCode: Raw ISO country code hint (may be nil).
    /// - Returns: Canonical (stateCode, countryCode) — either may be nil if unresolvable.
    func resolve(
        latitude: Double,
        longitude: Double,
        administrativeArea: String?,
        isoCountryCode: String?
    ) async -> (stateCode: String?, countryCode: String?) {

        // CR-01 defensive guard: SavedPlace.countryCode is documented as ISO 3166-1
        // alpha-2. If a caller accidentally passes a full country NAME ("United States"),
        // reject the hint rather than persisting corrupted, cloud-synced data.
        let isoHint: String? = {
            guard let code = isoCountryCode?.trimmingCharacters(in: .whitespaces),
                  code.count == 2 else { return nil }
            return code.uppercased()
        }()

        // WR-01: only treat administrativeArea as a US state when the country hint is
        // US or unknown. Foreign subdivisions collide with USPS codes ("WA" Western
        // Australia, "MA" Maranhão, "SC" Santa Catarina) and with full state names
        // ("Georgia" the country) — without this gate a Perth save fills Washington.
        let isUSHint = isoHint == nil || isoHint == "US"

        // Step 1: Check if administrativeArea is a known 2-letter state code
        if isUSHint, let admin = administrativeArea, admin.count == 2,
           RegionCatalog.isValidStateCode(admin) {
            return (stateCode: admin.uppercased(), countryCode: isoHint ?? "US")
        }

        // Step 2: Check if administrativeArea is a full US state name
        if isUSHint, let admin = administrativeArea,
           let code = RegionCatalog.stateCode(forName: admin) {
            return (stateCode: code, countryCode: isoHint ?? "US")
        }

        // Step 3: Fall back to reverse geocoder for the coordinate
        let geocoded = await geocoder.reverseGeocode(latitude: latitude, longitude: longitude)

        // If geocoder returned a stateCode, trust it (it already went through the platform)
        if let geoStateCode = geocoded.stateCode, !geoStateCode.isEmpty {
            return (stateCode: geoStateCode, countryCode: geocoded.countryCode ?? isoHint)
        }

        // Step 4: Geocoder gave us a countryCode without a state (international coordinate)
        if let geoCountryCode = geocoded.countryCode, !geoCountryCode.isEmpty {
            return (stateCode: nil, countryCode: geoCountryCode)
        }

        // Step 5: Use any hint we have even if geocoder failed
        return (stateCode: nil, countryCode: isoHint)
    }
}
