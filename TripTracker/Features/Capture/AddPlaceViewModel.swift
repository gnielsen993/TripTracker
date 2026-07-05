//
//  AddPlaceViewModel.swift
//  TripTracker
//
//  Search, duplicate detection, and save logic for the Add Place capture flow.
//  Injected with a ModelContext at the call site; also constructible without
//  a context for pure-logic unit tests (DuplicateDetectionTests).
//
//  Threat mitigations (T-02-02-01, T-02-02-02 per STRIDE register):
//    - save(): name length-capped at 200 characters; empty names rejected.
//    - search(): query whitespace-trimmed before MKLocalSearch request.
//  MKMapItem is NOT Sendable — it is consumed immediately in @MainActor
//  context and never stored as a property or returned value.
//

import Observation
import SwiftData
import MapKit
import CoreLocation

/// ViewModel for the Add Place flow: search, duplicate detection, and save.
///
/// Lifecycle:
///   1. User types a query → `search(query:region:)` populates `searchResults`.
///   2. User picks a result → caller invokes `checkForDuplicate(coordinate:in:)`.
///   3. If no duplicate (or user overrides) → `save(name:type:latitude:longitude:)`.
@Observable
@MainActor
final class AddPlaceViewModel {

    // MARK: - Observed State

    /// Current text in the search field.
    var searchText: String = ""

    /// Results from the most recent `search()` call.
    var searchResults: [PlaceLookupResult] = []

    /// True while a MKLocalSearch request is in flight.
    var isSearching: Bool = false

    /// True while a SwiftData insert is pending.
    var isSaving: Bool = false

    /// Non-nil when a duplicate within the threshold was detected.
    /// Present this to the user as a warning before allowing the force-save.
    var pendingDuplicate: SavedPlace? = nil

    // MARK: - Private Dependencies

    private var context: ModelContext?

    /// RegionResolver injected for save-time canonical state/country resolution.
    /// Default production resolver uses MapKitReverseGeocoder; tests inject a mock.
    /// Optional so the nonisolated no-arg init (DuplicateDetectionTests) doesn't need
    /// to call a @MainActor initializer — resolver is created lazily on first save() call.
    var regionResolver: RegionResolver?

    // MARK: - Initializers

    /// No-arg init for pure-logic unit tests (DuplicateDetectionTests).
    /// `save()` is a no-op when context is nil.
    /// `nonisolated` so tests can construct without a MainActor hop.
    nonisolated init() {
        // regionResolver stays nil; will be created lazily on first save() (main actor context).
    }

    /// Production init. Provide the SwiftData `ModelContext` from the view.
    init(context: ModelContext) {
        self.context = context
        self.regionResolver = RegionResolver()
    }

    /// Testable init with an injected RegionResolver (allows MockReverseGeocoder injection).
    init(context: ModelContext? = nil, regionResolver: RegionResolver) {
        self.context = context
        self.regionResolver = regionResolver
    }

    // MARK: - Duplicate Detection

    /// Checks whether `coordinate` is within `thresholdMeters` of any place in `existingPlaces`.
    ///
    /// Pure function — no async, no side effects, no state mutation.
    /// `nonisolated` so callers in non-MainActor contexts (e.g. synchronous unit tests) can call
    /// it without a MainActor hop. Safe because it only reads the passed-in `[SavedPlace]` array.
    ///
    /// - Parameters:
    ///   - coordinate: The candidate coordinate to check.
    ///   - existingPlaces: The current set of saved places to compare against.
    ///   - thresholdMeters: Distance in metres below which a match is considered a duplicate. Default 500 m.
    /// - Returns: The first matching `SavedPlace`, or `nil` if no duplicate exists.
    nonisolated func checkForDuplicate(
        coordinate: CLLocationCoordinate2D,
        in existingPlaces: [SavedPlace],
        thresholdMeters: Double = 500
    ) -> SavedPlace? {
        let candidateLocation = CLLocation(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
        return existingPlaces.first { place in
            guard let lat = place.latitude, let lon = place.longitude else { return false }
            let existingLocation = CLLocation(latitude: lat, longitude: lon)
            return candidateLocation.distance(from: existingLocation) <= thresholdMeters
        }
    }

    // MARK: - Search

    /// Searches for places matching `query` using MKLocalSearch.
    ///
    /// Results are mapped to `PlaceLookupResult` immediately in @MainActor context
    /// because `MKMapItem` is not `Sendable` and must not cross isolation boundaries.
    ///
    /// - Parameters:
    ///   - query: Free-text place name or address.
    ///   - region: Optional map region to bias results toward. Defaults to Apple's global default.
    func search(query: String, region: MKCoordinateRegion? = nil) async {
        // T-02-02-02: Trim whitespace before sending to MKLocalSearch.
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            searchResults = []
            return
        }

        isSearching = true
        defer { isSearching = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = trimmed
        if let region {
            request.region = region
        }

        do {
            let response = try await MKLocalSearch(request: request).start()
            // Map MKMapItem → PlaceLookupResult immediately in @MainActor scope.
            // MKMapItem is NOT Sendable — never store or return it.
            // 08-04: Capture pointOfInterestCategory raw description here (on @MainActor)
            // so it can be used for PlaceType inference at confirm time without re-fetching.
            searchResults = response.mapItems.compactMap { item in
                guard let lat = item.placemark.coordinate.latitude as Double?,
                      let lon = item.placemark.coordinate.longitude as Double? else {
                    return nil
                }
                // Capture POI category as a raw string before the MKMapItem is released.
                // MKPointOfInterestCategory.rawValue is a stable string (e.g. "MKPOICategoryNationalPark").
                let poiRaw: String? = item.pointOfInterestCategory?.rawValue
                return PlaceLookupResult(
                    name: item.name ?? item.placemark.name ?? "",
                    latitude: lat,
                    longitude: lon,
                    locality: item.placemark.locality,
                    region: item.placemark.administrativeArea,
                    country: item.placemark.country,
                    // CR-01: capture the ISO alpha-2 code separately — `country` above is
                    // the localized display NAME and must never be persisted as a code.
                    isoCountryCode: item.placemark.isoCountryCode,
                    poiCategoryRaw: poiRaw
                )
            }
        } catch {
            // Network errors, cancellation, or simulator limitations — surface as empty results.
            searchResults = []
        }
    }

    // MARK: - Save

    /// Inserts a new `SavedPlace` into the SwiftData `ModelContext`.
    ///
    /// No-op if no context was provided (no-arg init path).
    /// SwiftData autosave handles the write; no explicit `context.save()` needed.
    ///
    /// - Parameters:
    ///   - name: Display name of the place (T-02-02-01: must be 1–200 characters).
    ///   - type: Place category.
    ///   - latitude: WGS-84 latitude.
    ///   - longitude: WGS-84 longitude.
    ///   - sourceURL: Optional source URL (from URL import flow). Defaults to nil.
    ///   - sourceKind: Provenance of the place record. Defaults to `.manual`.
    ///   - locality: Display city/municipality from the placemark (WR-08 — stored on
    ///     SavedPlace.locality for display; not used for canonical resolution).
    ///   - administrativeArea: Raw administrativeArea hint from the placemark (e.g. "UT", "Utah", or nil).
    ///     Passed to RegionResolver to derive canonical stateCode without a reverse-geocode
    ///     round-trip when the placemark already has the value. Also stored as the display
    ///     `region` (WR-08 — regionLabel keys the Map's RegionHeaderOverlay off place.region).
    ///   - country: Display country NAME from the placemark (WR-08 — display only).
    ///   - isoCountryCode: Raw ISO country code hint from the placemark (e.g. "US" or nil).
    /// - Returns: `true` if the place was successfully inserted; `false` if validation
    ///   failed or the context is unavailable. Callers must check the return value before
    ///   dismissing the sheet — a `false` return means nothing was persisted (WR-07).
    @discardableResult
    func save(
        name: String,
        type: PlaceType,
        latitude: Double,
        longitude: Double,
        sourceURL: URL? = nil,
        sourceKind: PlaceSourceKind = .manual,
        locality: String? = nil,
        administrativeArea: String? = nil,
        country: String? = nil,
        isoCountryCode: String? = nil
    ) async -> Bool {
        guard let context else { return false }
        // T-02-02-01: Reject empty or oversized names (ASVS L1 V5 input validation).
        // Validate against trimmedName (not raw `name`) and store the trimmed value
        // so leading/trailing whitespace is never persisted (CR-06).
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty, trimmedName.count <= 200 else { return false }

        isSaving = true
        defer { isSaving = false }

        // 08-02: Resolve canonical state/country identity at save time.
        // T-08-02-03: Absorbs failures — if resolver returns nil codes the place still saves.
        // Lazily create resolver if not injected (nonisolated test init path).
        let resolver = regionResolver ?? {
            let r = RegionResolver()
            regionResolver = r
            return r
        }()
        let canonical = await resolver.resolve(
            latitude: latitude,
            longitude: longitude,
            administrativeArea: administrativeArea,
            isoCountryCode: isoCountryCode
        )

        // WR-08: persist the placemark display fields alongside the canonical codes —
        // regionLabel(for:) keys the Map's RegionHeaderOverlay off place.region, which
        // was previously never written by any capture path.
        let place = SavedPlace(
            name: trimmedName,
            type: type,
            latitude: latitude,
            longitude: longitude,
            locality: locality,
            region: administrativeArea,
            country: country,
            stateCode: canonical.stateCode,
            countryCode: canonical.countryCode,
            sourceURL: sourceURL,
            sourceKind: sourceKind
        )
        context.insert(place)
        return true
    }
}
