//
//  KMZParser.swift
//  TripTracker
//
//  TDD RED STUB — Plan 02 creates this file so the test target compiles.
//  Plan 03 replaces these stubs with the real KMZ/KML parsing implementation.
//
//  KMLPlacemark: value type holding parsed KML placemark data.
//  KMZParser: parses KMZ (ZIP+KML) and raw KML data into [KMLPlacemark].
//  KMZCategoryMapper: maps KML styleUrl/category → PlaceType.
//

import Foundation

/// A parsed KML placemark with location and metadata.
///
/// Value type; `Sendable` so it can cross actor boundaries safely.
struct KMLPlacemark: Sendable {
    var name: String = ""
    var latitude: Double?
    var longitude: Double?
    var styleUrl: String?
    var category: String?

    /// Best-effort PlaceType mapping from styleUrl/category.
    var mappedPlaceType: PlaceType {
        KMZCategoryMapper.map(styleUrl: styleUrl, category: category)
    }
}

/// Errors thrown by KMZParser.
enum KMZParserError: Error, LocalizedError {
    case invalidData
    case noKMLEntryFound
    case parseFailure(String)

    var errorDescription: String? {
        switch self {
        case .invalidData: return "The file data is invalid or unreadable."
        case .noKMLEntryFound: return "No KML entry found in the KMZ archive."
        case .parseFailure(let reason): return "KML parse failed: \(reason)"
        }
    }
}

/// Parses KMZ (ZIP containing doc.kml) and raw KML data into [KMLPlacemark].
///
/// TDD RED STUB — Plan 03 implements the real KMZ ZIP unpacking and KML XML parsing.
/// This stub type exists so the test target compiles against the declared interface.
struct KMZParser {

    /// Parse KML data into [KMLPlacemark].
    ///
    /// Plan 03 will implement: XMLParserDelegate SAX parse of KML 2.2 structure,
    /// extracting Placemark name, Point/coordinates (lon,lat,alt order), styleUrl,
    /// and ExtendedData category fields.
    func parse(kmlData: Data) throws -> [KMLPlacemark] {
        // TDD RED STUB — unimplemented until Plan 03.
        throw KMZParserError.parseFailure("Not implemented — Plan 03 ships this")
    }

    /// Unpack a KMZ ZIP archive and return the contained KML data.
    ///
    /// Plan 03 will implement: binary ZIP local-file-header reader,
    /// finding the first .kml entry and decompressing if needed.
    func parse(kmzData: Data) throws -> [KMLPlacemark] {
        // TDD RED STUB — unimplemented until Plan 03.
        throw KMZParserError.noKMLEntryFound
    }
}

/// Maps KML styleUrl fragment strings and category hints to PlaceType.
///
/// TDD RED STUB — Plan 03 implements the real mapping logic.
/// This type exists so the test target compiles.
struct KMZCategoryMapper {

    /// Best-effort mapping from KML styleUrl and/or ExtendedData category to PlaceType.
    ///
    /// Plan 03 will implement: keyword matching on styleUrl fragments and category strings.
    /// Unknown inputs default to `.activity` per D-10.
    /// `nonisolated` so tests can call without a @MainActor hop (mirrors extractPlaceName pattern).
    nonisolated static func map(styleUrl: String?, category: String?) -> PlaceType {
        // TDD RED STUB — returns .activity for everything until Plan 03.
        return .activity
    }
}
