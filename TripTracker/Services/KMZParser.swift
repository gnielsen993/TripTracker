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

/// Pure-Swift ZIP reader driven by the central directory.
///
/// Locates the End-Of-Central-Directory record, walks the central directory
/// (whose sizes are authoritative even for streamed/data-descriptor entries),
/// and extracts the first usable `.kml` entry — handling both stored (method 0)
/// and DEFLATE (method 8) compression.
///
/// Why the central directory, not local-header scanning: entries written with
/// general-purpose bit-flag bit 3 (streamed output, common in Google Earth /
/// My Maps exports) store `compSize = 0` in the local header and put the real
/// sizes in a trailing data descriptor. Reading sizes from the local header
/// therefore imports such archives empty. The central directory always carries
/// the correct compressed/uncompressed sizes (CR-01).
enum KMZUnpacker {

    private static let localSig: UInt32   = 0x04034b50
    private static let centralSig: UInt32 = 0x02014b50
    private static let eocdSig: UInt32    = 0x06054b50

    /// Unpack a KMZ archive and return the decompressed bytes of the first
    /// usable `.kml` entry.
    ///
    /// - Parameter data: Raw bytes of the .kmz (ZIP) file.
    /// - Returns: The decompressed KML data.
    /// - Throws: `KMZError.noKMLEntry` if no usable `.kml` entry is found,
    ///           `KMZError.malformedArchive` if the ZIP structure is unreadable.
    static func unpack(_ data: Data) throws -> Data {
        // Rebase to a 0-indexed Data so absolute offset reads are always valid,
        // even if the caller handed us a slice.
        let bytes = Data(data)
        guard bytes.count >= 22 else { throw KMZError.malformedArchive }

        // 1. Locate the End-Of-Central-Directory record (scan backward; the
        //    trailing ZIP comment can be up to 65535 bytes).
        let minEOCD = 22
        let lowerBound = max(0, bytes.count - minEOCD - 0xFFFF)
        var eocdOffset = -1
        var scan = bytes.count - minEOCD
        while scan >= lowerBound {
            if bytes.readUInt32LE(at: scan) == eocdSig {
                eocdOffset = scan
                break
            }
            scan -= 1
        }
        guard eocdOffset >= 0 else { throw KMZError.malformedArchive }

        // 2. Read the central-directory location and entry count from the EOCD.
        let cdCount  = Int(bytes.readUInt16LE(at: eocdOffset + 10))
        let cdOffset = Int(bytes.readUInt32LE(at: eocdOffset + 16))
        guard cdOffset >= 0, cdOffset < bytes.count else { throw KMZError.malformedArchive }

        // 3. Walk central-directory records to find the first usable .kml entry.
        var p = cdOffset
        var processed = 0
        while processed < cdCount, p + 46 <= bytes.count {
            guard bytes.readUInt32LE(at: p) == centralSig else { break }

            let method     = bytes.readUInt16LE(at: p + 10)
            let compSize   = Int(bytes.readUInt32LE(at: p + 20))
            let uncompSize = Int(bytes.readUInt32LE(at: p + 24))
            let nameLen    = Int(bytes.readUInt16LE(at: p + 28))
            let extraLen   = Int(bytes.readUInt16LE(at: p + 30))
            let commentLen = Int(bytes.readUInt16LE(at: p + 32))
            let localOffset = Int(bytes.readUInt32LE(at: p + 42))

            let nameStart = p + 46
            let nameEnd   = nameStart + nameLen
            guard nameEnd <= bytes.count else { throw KMZError.malformedArchive }
            let filenameData = bytes[nameStart ..< nameEnd]
            let filename = String(bytes: filenameData, encoding: .utf8)
                ?? String(bytes: filenameData, encoding: .isoLatin1)
                ?? ""

            // Advance to the next central-directory record before any continue.
            p = nameEnd + extraLen + commentLen
            processed += 1

            guard filename.lowercased().hasSuffix(".kml") else { continue }

            // T-04-03-TRAVERSAL (CR-03): the unpacker never writes entries to
            // disk, so a traversal-style name is only a label, not a real
            // zip-slip risk. Skip suspicious names rather than aborting the whole
            // archive — a single odd sibling entry must not kill a valid import.
            if filename.contains("..") || filename.hasPrefix("/") || filename.contains("\\") {
                continue
            }

            // 4. Read the LOCAL header at localOffset to find the true data
            //    start. Local name/extra lengths can differ from the central
            //    directory's, so they must be read from the local header itself.
            guard localOffset >= 0, localOffset + 30 <= bytes.count,
                  bytes.readUInt32LE(at: localOffset) == localSig else {
                throw KMZError.malformedArchive
            }
            let localNameLen  = Int(bytes.readUInt16LE(at: localOffset + 26))
            let localExtraLen = Int(bytes.readUInt16LE(at: localOffset + 28))
            let dataStart = localOffset + 30 + localNameLen + localExtraLen
            let dataEnd   = dataStart + compSize
            guard compSize >= 0, dataStart >= 0, dataEnd <= bytes.count else {
                throw KMZError.malformedArchive
            }

            let compressedData = Data(bytes[dataStart ..< dataEnd])

            switch method {
            case 0:
                // Stored — no decompression needed.
                return compressedData
            case 8:
                // DEFLATE (raw, no zlib wrapper). COMPRESSION_ZLIB decodes raw
                // ZIP DEFLATE directly; size the output to the authoritative
                // central-directory uncompressed size (CR-02).
                if let decompressed = decompressDeflate(compressedData, expectedSize: uncompSize) {
                    return decompressed
                }
                throw KMZError.malformedArchive
            default:
                // Unsupported compression for this .kml — keep scanning.
                continue
            }
        }

        throw KMZError.noKMLEntry
    }

    // MARK: - DEFLATE decompression helper

    /// Decompresses raw DEFLATE bytes (ZIP method 8) via the Compression framework.
    ///
    /// `expectedSize` is the authoritative uncompressed size from the central
    /// directory. The output is sized to it directly; if it is absent (0) or the
    /// decode fills the buffer exactly without matching it, the buffer grows and
    /// retries so large KML payloads are never silently truncated (CR-02).
    private static func decompressDeflate(_ raw: Data, expectedSize: Int) -> Data? {
        let maxCapacity = 256 * 1024 * 1024
        let hasAuthoritativeSize = expectedSize > 0 && expectedSize <= maxCapacity
        var capacity = hasAuthoritativeSize ? expectedSize : max(raw.count * 8, 65536)
        var sizedFromAuthority = hasAuthoritativeSize

        while true {
            let cap = max(capacity, 1)
            var dst = [UInt8](repeating: 0, count: cap)
            let n = raw.withUnsafeBytes { srcPointer -> Int in
                guard let srcBase = srcPointer.baseAddress else { return 0 }
                return compression_decode_buffer(
                    &dst, cap,
                    srcBase.assumingMemoryBound(to: UInt8.self), raw.count,
                    nil, COMPRESSION_ZLIB
                )
            }
            if n <= 0 { return nil }
            if n < cap { return Data(dst[0 ..< n]) }
            // n == cap: buffer was filled exactly.
            if sizedFromAuthority && n == expectedSize {
                // Exact fit against the authoritative size — trust it.
                return Data(dst[0 ..< n])
            }
            // Possible truncation — grow and retry.
            if capacity >= maxCapacity { return nil }
            capacity = min(capacity * 2, maxCapacity)
            sizedFromAuthority = false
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
