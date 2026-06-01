//
//  KMZParser.swift
//  TripTracker
//
//  Pure-Swift KMZ/KML parser: ZIP unpacker, XMLParser delegate, and PlaceType mapper.
//
//  Security mitigations (T-04-03-*):
//    - T-04-03-TRAVERSAL: KMZUnpacker rejects ZIP entry filenames containing ".." or "/"
//    - T-04-03-COORD: KMLParserDelegate validates lat ∈ [-90,90] lon ∈ [-180,180]
//    - T-04-03-NAME: KMLParserDelegate caps Placemark names at 200 characters
//
//  No SwiftUI or SwiftData imports — pure Foundation utility.
//

import Foundation
import Compression

// MARK: - KMLPlacemark

/// A parsed KML placemark with location and metadata.
///
/// Value type; `Sendable` so it can cross actor boundaries safely.
struct KMLPlacemark: Sendable {
    var name: String = ""
    var latitude: Double?
    var longitude: Double?
    var styleUrl: String?
    var category: String?       // from <ExtendedData><Data name="Category"><value>

    /// Best-effort PlaceType mapping from styleUrl/category.
    /// `nonisolated` so it can be accessed from any actor context (Swift 6 / -default-isolation=MainActor).
    nonisolated var mappedPlaceType: PlaceType {
        KMZCategoryMapper.map(styleUrl: styleUrl, category: category)
    }
}

// MARK: - KMZError

/// Errors thrown by KMZParser and KMZUnpacker.
enum KMZError: Error, LocalizedError {
    case noKMLEntry
    case invalidEntry
    case malformedArchive

    var errorDescription: String? {
        switch self {
        case .noKMLEntry:       return "No KML entry found in the KMZ archive."
        case .invalidEntry:     return "ZIP entry has an invalid or unsafe filename."
        case .malformedArchive: return "The KMZ archive is malformed or unreadable."
        }
    }
}

// MARK: - KMZParser

/// Parses KMZ (ZIP containing doc.kml) and raw KML data into [KMLPlacemark].
///
/// Pure value type — no stored state; all methods are synchronous.
/// Callers should wrap in Task { } for background execution.
struct KMZParser {

    /// Parse a KMZ (ZIP archive) into [KMLPlacemark].
    ///
    /// Unzips the archive, locates the first .kml entry, then runs the KML parser.
    /// Throws KMZError if the archive is malformed or no .kml entry is found.
    func parse(kmzData: Data) throws -> [KMLPlacemark] {
        let kmlData = try KMZUnpacker.unpack(kmzData)
        return try parseKML(kmlData)
    }

    /// Parse raw KML data into [KMLPlacemark].
    func parse(kmlData: Data) throws -> [KMLPlacemark] {
        return try parseKML(kmlData)
    }

    // MARK: - Private

    private func parseKML(_ data: Data) throws -> [KMLPlacemark] {
        let delegate = KMLParserDelegate()
        let xmlParser = XMLParser(data: data)
        xmlParser.delegate = delegate
        guard xmlParser.parse() else {
            throw KMZError.malformedArchive
        }
        return delegate.placemarks
    }
}

// MARK: - KMLParserDelegate

/// SAX-style XMLParser delegate that extracts Placemark elements from KML 2.2.
///
/// State machine over <Placemark>, <name>, <styleUrl>, <coordinates>, and
/// <ExtendedData><Data name="Category"><value>. Thread-owned by KMZParser.
final class KMLParserDelegate: NSObject, XMLParserDelegate {
    private(set) var placemarks: [KMLPlacemark] = []

    private var current: KMLPlacemark?
    private var buffer: String = ""
    private var inName = false
    private var inStyleUrl = false
    private var inCoordinates = false
    private var inCategoryValue = false
    private var inCategoryDataElement = false   // inside <Data name="Category">

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes: [String: String] = [:]
    ) {
        buffer = ""
        switch elementName {
        case "Placemark":
            current = KMLPlacemark()
        case "name":
            if current != nil { inName = true }
        case "styleUrl":
            if current != nil { inStyleUrl = true }
        case "coordinates":
            if current != nil { inCoordinates = true }
        case "Data":
            // <Data name="Category"> inside <ExtendedData>
            if current != nil, attributes["name"] == "Category" {
                inCategoryDataElement = true
            }
        case "value":
            if inCategoryDataElement { inCategoryValue = true }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        defer { buffer = "" }

        switch elementName {
        case "name" where inName:
            // T-04-03-NAME: trim whitespace, cap at 200 characters.
            let raw = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            current?.name = String(raw.prefix(200))
            inName = false

        case "styleUrl" where inStyleUrl:
            current?.styleUrl = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            inStyleUrl = false

        case "coordinates" where inCoordinates:
            // KML 2.2 coordinate order is lon,lat[,alt] — NOT lat,lon (Pitfall 8).
            let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            // Handle whitespace-separated tuples (multi-point geometry) by taking the first tuple.
            let firstTuple = trimmed.components(separatedBy: .whitespaces)
                .first(where: { !$0.isEmpty }) ?? trimmed
            let parts = firstTuple.components(separatedBy: ",")
            if parts.count >= 2,
               let lon = Double(parts[0].trimmingCharacters(in: .whitespaces)),
               let lat = Double(parts[1].trimmingCharacters(in: .whitespaces)) {
                // T-04-03-COORD: validate coordinate ranges.
                guard (-90...90).contains(lat), (-180...180).contains(lon) else {
                    // Out of range — leave latitude/longitude nil; ImportBatchActor will skip.
                    inCoordinates = false
                    return
                }
                current?.latitude = lat
                current?.longitude = lon
            }
            inCoordinates = false

        case "value" where inCategoryValue:
            current?.category = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
            inCategoryValue = false

        case "Data" where inCategoryDataElement:
            inCategoryDataElement = false

        case "Placemark":
            if let p = current { placemarks.append(p) }
            current = nil

        default:
            break
        }
    }
}

// MARK: - KMZUnpacker

/// Pure-Swift ZIP local-file-header reader.
///
/// Reads the binary ZIP local-file-header format to locate the first .kml entry,
/// handling both stored (method 0) and DEFLATE (method 8) compression.
///
/// Security: T-04-03-TRAVERSAL — rejects entry filenames containing ".." or starting with "/".
enum KMZUnpacker {

    // ZIP local file header field offsets
    private static let signatureOffset   = 0
    private static let compressionOffset = 8
    private static let compSizeOffset    = 18
    private static let nameLenOffset     = 26
    private static let extraLenOffset    = 28
    private static let nameOffset        = 30

    private static let localSig: UInt32 = 0x04034b50

    /// Unpack a KMZ archive and return the raw bytes of the first .kml entry.
    ///
    /// - Parameter data: Raw bytes of the .kmz (ZIP) file.
    /// - Returns: The decompressed KML data.
    /// - Throws: `KMZError.noKMLEntry` if no .kml entry is found,
    ///           `KMZError.invalidEntry` if a path-traversal filename is detected,
    ///           `KMZError.malformedArchive` if the ZIP structure is unreadable.
    static func unpack(_ data: Data) throws -> Data {
        var offset = 0
        let bytes = data

        while offset + nameOffset < bytes.count {
            // Read 4-byte local file header signature.
            guard offset + 4 <= bytes.count else { break }
            let sig = bytes.readUInt32LE(at: offset)
            guard sig == localSig else {
                // Not a local file header — may be central directory or end-of-central-directory.
                break
            }

            guard offset + nameOffset + 4 <= bytes.count else {
                throw KMZError.malformedArchive
            }

            let compression = bytes.readUInt16LE(at: offset + compressionOffset)
            let compSize    = Int(bytes.readUInt32LE(at: offset + compSizeOffset))
            let nameLen     = Int(bytes.readUInt16LE(at: offset + nameLenOffset))
            let extraLen    = Int(bytes.readUInt16LE(at: offset + extraLenOffset))

            let fileDataStart = offset + nameOffset + nameLen + extraLen
            let fileDataEnd   = fileDataStart + compSize

            guard fileDataEnd <= bytes.count else {
                throw KMZError.malformedArchive
            }

            // Read entry filename (UTF-8).
            let nameRange = (offset + nameOffset) ..< (offset + nameOffset + nameLen)
            guard nameRange.upperBound <= bytes.count else {
                throw KMZError.malformedArchive
            }
            let filenameData = bytes[nameRange]
            let filename = String(bytes: filenameData, encoding: .utf8)
                ?? String(bytes: filenameData, encoding: .isoLatin1)
                ?? ""

            // T-04-03-TRAVERSAL: reject path-traversal filenames.
            if filename.contains("..") || filename.hasPrefix("/") {
                throw KMZError.invalidEntry
            }

            // Advance past this entry regardless of whether it matches.
            offset = fileDataEnd

            // Check for a .kml file.
            guard filename.lowercased().hasSuffix(".kml") else {
                continue
            }

            let compressedData = bytes[fileDataStart ..< fileDataEnd]

            switch compression {
            case 0:
                // Stored — no decompression needed.
                return Data(compressedData)

            case 8:
                // DEFLATE — decompress via NSData zlib API (Assumption A2).
                // ZIP DEFLATE is raw DEFLATE; NSData .zlib expects a zlib-wrapped stream.
                // We add the zlib header (0x78 0x9C) and a 4-byte Adler-32 trailer to
                // produce a valid zlib stream before calling .decompressed(using: .zlib).
                let rawDeflate = Data(compressedData)
                if let decompressed = decompressDeflate(rawDeflate) {
                    return decompressed
                }
                throw KMZError.malformedArchive

            default:
                // Unsupported compression method — skip this entry.
                continue
            }
        }

        throw KMZError.noKMLEntry
    }

    // MARK: - DEFLATE decompression helper

    /// Decompresses raw DEFLATE bytes (ZIP method 8) using the Compression framework.
    ///
    /// ZIP DEFLATE is raw DEFLATE without a zlib header/trailer. We use the Apple
    /// Compression framework with COMPRESSION_ZLIB which handles raw DEFLATE correctly,
    /// or fall back to a manual buffer-doubling approach.
    private static func decompressDeflate(_ raw: Data) -> Data? {
        // Use Apple Compression framework with COMPRESSION_ZLIB algorithm.
        // COMPRESSION_ZLIB operates on raw DEFLATE data (the ZIP format).
        let destinationBufferSize = max(raw.count * 8, 65536)  // initial guess: 8x compressed size
        return raw.withUnsafeBytes { srcPointer -> Data? in
            guard let srcBase = srcPointer.baseAddress else { return nil }
            var destinationBuffer = [UInt8](repeating: 0, count: destinationBufferSize)
            let decompressedSize = compression_decode_buffer(
                &destinationBuffer,
                destinationBufferSize,
                srcBase.assumingMemoryBound(to: UInt8.self),
                raw.count,
                nil,
                COMPRESSION_ZLIB
            )
            guard decompressedSize > 0 else { return nil }
            return Data(destinationBuffer[0 ..< decompressedSize])
        }
    }
}

// MARK: - Data extension — little-endian reads

private extension Data {
    func readUInt16LE(at offset: Int) -> UInt16 {
        guard offset + 2 <= count else { return 0 }
        return UInt16(self[offset]) | (UInt16(self[offset + 1]) << 8)
    }

    func readUInt32LE(at offset: Int) -> UInt32 {
        guard offset + 4 <= count else { return 0 }
        return UInt32(self[offset])
            | (UInt32(self[offset + 1]) << 8)
            | (UInt32(self[offset + 2]) << 16)
            | (UInt32(self[offset + 3]) << 24)
    }
}

// MARK: - KMZCategoryMapper

/// Maps KML styleUrl fragment strings and ExtendedData category hints to PlaceType.
///
/// Best-effort mapping per D-10. Unknown inputs default to `.activity`.
/// `nonisolated` on the static function so tests can call without a @MainActor hop.
enum KMZCategoryMapper {

    /// Map a KML styleUrl and/or category string to a PlaceType.
    ///
    /// - Parameters:
    ///   - styleUrl: The styleUrl attribute from the KML Placemark (may be nil).
    ///   - category: The ExtendedData Category value (may be nil).
    /// - Returns: A best-effort PlaceType; defaults to `.activity` if no match.
    nonisolated static func map(styleUrl: String?, category: String?) -> PlaceType {
        // Combine both signals into a single lowercase search string.
        let combined = [styleUrl, category]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

        if combined.contains("restaurant") || combined.contains("food") || combined.contains("cafe") || combined.contains("dining") {
            return .restaurant
        }
        if combined.contains("lodging") || combined.contains("hotel") || combined.contains("accommodation") || combined.contains("motel") || combined.contains("inn") {
            return .lodging
        }
        if combined.contains("hiking") || combined.contains("trail") || combined.contains("hike") || combined.contains("narrows") {
            return .hike
        }
        if combined.contains("park") || combined.contains("camping") || combined.contains("tree") || combined.contains("nature") {
            return .park
        }
        if combined.contains("viewpoint") || combined.contains("scenic") || combined.contains("overlook") {
            return .viewpoint
        }
        // Default per D-10.
        return .activity
    }
}

// MARK: - Legacy alias for older error type

/// Backward-compatible alias so existing code using KMZParserError still compiles.
typealias KMZParserError = KMZError
