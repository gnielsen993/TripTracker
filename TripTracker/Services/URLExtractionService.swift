//
//  URLExtractionService.swift
//  TripTracker
//
//  Concrete ImportService implementation using the on-device extraction pipeline:
//    1. LPMetadataProvider — fetches page title (og:title) from the shared URL
//    2. NLTagger with .nameType — extracts place name entity from title text
//    3. MKLocalSearch — geocodes the extracted place name to coordinates
//
//  @MainActor required: LPMetadataProvider internally creates a WKWebView which
//  must run on the main thread (Pitfall 1 from RESEARCH.md).
//  Same isolation model as AddPlaceViewModel.
//
//  Static helpers (extractPlaceName / classifyConfidence) are nonisolated so
//  tests can call them without a @MainActor context hop.
//
//  Security (T-04-02-INFO): shouldFetchSubresources = false (title-only).
//  Error descriptions never echo URL contents (ASVS V7).
//  NLTagger: new instance per call — never stored as property (Pitfall 6).
//

import Foundation
import LinkPresentation
import NaturalLanguage
import MapKit
import CoreLocation

/// Errors thrown by URLExtractionService.
/// Descriptions intentionally omit URL contents (ASVS V7 / T-04-02-INFO).
enum URLExtractionError: Error, LocalizedError {
    case unreachable
    case noPlaceFound

    var errorDescription: String? {
        switch self {
        case .unreachable:
            return "The URL could not be reached."
        case .noPlaceFound:
            return "No place could be extracted from this URL."
        }
    }
}

/// On-device URL import extraction pipeline.
///
/// Implements `ImportService` to extract a candidate place from a shared URL
/// using LPMetadataProvider → NLTagger → MKLocalSearch.
///
/// `@MainActor` required: LPMetadataProvider internally creates a WKWebView
/// and must run on the main thread.
@MainActor
final class URLExtractionService: ImportService {

    // MARK: - ImportService Conformance

    /// Extracts a place candidate from a shared URL.
    ///
    /// Pipeline:
    ///   1. Fetch page title via LPMetadataProvider (title-only, no subresources)
    ///   2. Extract place name entity via NLTagger (new instance per call)
    ///   3. Geocode via MKLocalSearch (mirrors AddPlaceViewModel.search)
    ///   4. Classify confidence via D-11 rules
    ///
    /// Returns a candidate with `coordinate: nil` on geocoding failure (D-04 fallback).
    /// Only throws `URLExtractionError.unreachable` if LPMetadataProvider itself throws.
    func extractPlace(from url: URL) async throws -> ImportedPlaceCandidate {
        // Step 1: Fetch page title via LPMetadataProvider.
        // T-04-02-INFO: shouldFetchSubresources = false (title-only; skip image data).
        let provider = LPMetadataProvider()
        provider.shouldFetchSubresources = false
        provider.timeout = 10

        let metadata: LPLinkMetadata
        do {
            metadata = try await provider.startFetchingMetadata(for: url)
        } catch {
            throw URLExtractionError.unreachable
        }

        let title = metadata.title ?? url.host ?? ""

        // Step 2: Extract place name entity via NLTagger.
        // New NLTagger instance per call — never stored as property (Pitfall 6).
        let entityString = Self.extractPlaceName(from: title)
        let searchQuery = entityString ?? title

        // Step 3: Geocode via MKLocalSearch (mirrors AddPlaceViewModel.search).
        // MKMapItem is NOT Sendable — consumed immediately in @MainActor scope.
        var geocodedResult: PlaceLookupResult? = nil
        if !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = searchQuery.trimmingCharacters(in: .whitespaces)
            if let response = try? await MKLocalSearch(request: request).start(),
               let item = response.mapItems.first {
                // Map MKMapItem → PlaceLookupResult immediately in @MainActor scope.
                geocodedResult = PlaceLookupResult(
                    name: item.name ?? item.placemark.name ?? searchQuery,
                    latitude: item.placemark.coordinate.latitude,
                    longitude: item.placemark.coordinate.longitude,
                    locality: item.placemark.locality,
                    region: item.placemark.administrativeArea,
                    country: item.placemark.country
                )
            }
        }

        // Step 4: Classify confidence per D-11.
        let confidence = Self.classifyConfidence(
            taggerFoundEntity: entityString != nil,
            geocodedResult: geocodedResult
        )

        // Build coordinate from geocoded result if present, else nil (D-04 fallback).
        let coordinate: CLLocationCoordinate2D?
        if let result = geocodedResult,
           let lat = result.latitude,
           let lon = result.longitude {
            coordinate = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        } else {
            coordinate = nil
        }

        return ImportedPlaceCandidate(
            name: entityString ?? title,
            coordinate: coordinate,
            sourceURL: url,
            confidence: confidence
        )
    }

    // MARK: - Static Helpers (nonisolated for testability)

    /// Extracts the most likely place name from `text`.
    ///
    /// Creates a NEW NLTagger instance per call (never stored as property — Pitfall 6).
    /// Resolution order (resilient to on-device NER model differences across OS
    /// versions — the `.nameType` model can tag the same span as `.placeName` on one
    /// runtime and miss it on another, RESEARCH.md MEDIUM-confidence empirical risk):
    ///   1. First `.placeName`-tagged span.
    ///   2. Else first `.organizationName` span — parks, landmarks, and businesses
    ///      are frequently tagged as organizations rather than places.
    ///   3. Else the longest run of consecutive capitalized words — travel captions
    ///      reliably capitalize the place ("...at Antelope Canyon Arizona").
    /// Returns nil only when no named entity and no capitalized run is present.
    ///
    /// `nonisolated` so tests can call without a @MainActor hop.
    nonisolated static func extractPlaceName(from text: String) -> String? {
        // Create a fresh NLTagger per call — never store as a property.
        let tagger = NLTagger(tagSchemes: [.nameType])
        tagger.string = text
        var placeNames: [String] = []
        var orgNames: [String] = []

        tagger.enumerateTags(
            in: text.startIndex..<text.endIndex,
            unit: .word,
            scheme: .nameType,
            options: [.omitPunctuation, .omitWhitespace, .omitOther, .joinNames]
        ) { tag, tokenRange in
            switch tag {
            case .placeName:
                placeNames.append(String(text[tokenRange]))
            case .organizationName:
                orgNames.append(String(text[tokenRange]))
            default:
                break
            }
            return true
        }

        if let place = placeNames.first { return place }
        if let org = orgNames.first { return org }
        return Self.longestCapitalizedRun(in: text)
    }

    /// Returns the longest run of consecutive capitalized whitespace-separated words,
    /// or nil if none. Fallback for `extractPlaceName` when NER yields no entity.
    nonisolated private static func longestCapitalizedRun(in text: String) -> String? {
        var best: [Substring] = []
        var current: [Substring] = []
        for word in text.split(whereSeparator: { $0 == " " || $0.isNewline }) {
            if let first = word.first, first.isUppercase {
                current.append(word)
                if current.count > best.count { best = current }
            } else {
                current.removeAll(keepingCapacity: true)
            }
        }
        return best.isEmpty ? nil : best.joined(separator: " ")
    }

    /// Classifies import confidence based on pipeline outcomes (D-11).
    ///
    /// - (true,  non-nil) → .high   (NLTagger entity + geocoded result)
    /// - (false, non-nil) → .low    (geocoded but no NLTagger entity)
    /// - (true,  nil)     → .medium (NLTagger hit but geocoding failed)
    /// - (false, nil)     → .low    (degrade to .low — view always has confidence to show)
    ///
    /// `nonisolated` so tests can call without a @MainActor hop.
    nonisolated static func classifyConfidence(
        taggerFoundEntity: Bool,
        geocodedResult: PlaceLookupResult?
    ) -> ImportConfidence {
        switch (taggerFoundEntity, geocodedResult != nil) {
        case (true, true):   return .high
        case (false, true):  return .low
        case (true, false):  return .medium
        case (false, false): return .low
        }
    }
}
