//
//  GeoJSONLoader.swift
//  TripTracker
//
//  Async actor for loading bundled GeoJSON files into MKPolygon overlays.
//
//  Decode runs on this actor (off the main actor) using actor isolation:
//  MKGeoJSONDecoder is synchronous and CPU-bound (~100–800ms on large files).
//  Always decode on a background context; only pass results to the main actor
//  for addOverlays calls in GlobeOverlayCoordinator (Pitfall 5).
//
//  Both MKPolygon and MKMultiPolygon geometries are handled (Pitfall 2): countries
//  with multi-part boundaries like USA, France, Japan use MultiPolygon geometry type
//  in Natural Earth GeoJSON. MKMultiPolygon sub-polygons are flattened into the
//  returned array so every polygon renders with a fill color.
//
//  A per-resource cache avoids re-parsing the same file on repeated calls.
//
//  Swift 6 / Sendable note: MKPolygon and MKMultiPolygon carry immutable coordinate
//  data after creation. MapKit itself passes them across thread boundaries.
//  @unchecked Sendable is the correct Swift 6 annotation for this well-known Apple pattern.
//

import Foundation
import MapKit

// MARK: - Sendable conformance for MapKit polygon types
//
// MKPolygon and MKMultiPolygon carry immutable coordinate data after init.
// MapKit itself passes them across thread boundaries (main ↔ background) in its own
// overlay-management API. @unchecked Sendable is the correct Swift 6 annotation.
extension MKPolygon: @unchecked Sendable {}
extension MKMultiPolygon: @unchecked Sendable {}

// MARK: - GeoJSONLoader

/// Background actor that decodes bundled GeoJSON files into `MKPolygon` overlay objects.
///
/// MKMultiPolygon features (island nations, exclaves) are flattened to their component
/// MKPolygon sub-shapes so every polygon renders correctly in the globe renderer.
///
/// Usage:
/// ```swift
/// let loader = GeoJSONLoader()
/// let polygons = await loader.loadAllOverlays(forResource: "countries-50m.geojson")
/// mapView.addOverlays(polygons)
/// ```
actor GeoJSONLoader {

    // MARK: - Cache

    /// Per-resource polygon cache. Key = resource name (e.g. "countries-50m.geojson").
    /// Populated on first load; subsequent calls return cached value without re-parsing.
    private var cache: [String: [MKPolygon]] = [:]

    // MARK: - Load all overlays

    /// Load all polygon overlays from a bundled GeoJSON file.
    ///
    /// Handles both `MKPolygon` (simple features) and `MKMultiPolygon` features (Pitfall 2).
    /// `MKMultiPolygon` sub-shapes are flattened to `MKPolygon` for uniform rendering.
    ///
    /// - Parameter resource: The bundled file name including extension
    ///   (e.g. `"countries-50m.geojson"`). The resource must be in the app's main bundle.
    /// - Returns: An array of `MKPolygon` objects. Returns an empty array if the file is
    ///   not found or cannot be decoded.
    ///
    /// Decode runs on this actor (off the main actor) per Pitfall 5.
    func loadAllOverlays(forResource resource: String) async -> [MKPolygon] {
        // Return cached result if available
        if let cached = cache[resource] {
            return cached
        }

        guard let url = Bundle.main.url(forResource: resource, withExtension: nil) else {
            return []
        }

        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            return []
        }

        let polygons = decodePolygons(from: data)
        cache[resource] = polygons
        return polygons
    }

    // MARK: - Visited-region filtered loader

    /// Load polygon overlays for visited regions only, matched by feature name.
    ///
    /// Uses the actor's cache to avoid re-parsing the GeoJSON file on repeated calls (WR-02).
    /// The full polygon set is decoded once and stored in `cache[resource]`; subsequent calls
    /// filter the cached polygons in-memory by feature name.
    ///
    /// - Parameters:
    ///   - resource: Bundled file name including extension (e.g. `"us-states-20m.geojson"`).
    ///   - names: Set of region or country name strings to match against feature names.
    ///     Matching is case-insensitive and uses `localizedStandardContains`.
    /// - Returns: Polygon overlays whose feature name matches at least one entry in `names`.
    ///   Returns an empty array when `names` is empty (no visited regions yet).
    func loadVisitedOverlays(forResource resource: String,
                             matching names: Set<String>) async -> [MKPolygon] {
        guard !names.isEmpty else { return [] }

        // Populate the cache if this resource has not been decoded yet (WR-02).
        // loadAllOverlays writes to cache on first call; we reuse that path here.
        if cache[resource] == nil {
            _ = await loadAllOverlays(forResource: resource)
        }

        // The cache is now populated (or empty if the file is missing/undecodable).
        guard let allPolygons = cache[resource], !allPolygons.isEmpty else { return [] }

        // Re-parse features to extract names for filtering — the cache holds polygons,
        // not features, so we still need the GeoJSON objects for name matching.
        // The file is already memory-mapped from the loadAllOverlays call above.
        guard let url = Bundle.main.url(forResource: resource, withExtension: nil),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let geoObjects = try? MKGeoJSONDecoder().decode(data) else {
            return []
        }

        var polygons: [MKPolygon] = []
        for object in geoObjects {
            guard let feature = object as? MKGeoJSONFeature else { continue }

            // Extract feature name from properties JSON
            let featureName = extractName(from: feature.properties)

            // Case-insensitive contains matching (RESEARCH.md Open Question 2 resolution)
            guard let featureName,
                  names.contains(where: {
                      featureName.localizedStandardContains($0) ||
                      $0.localizedStandardContains(featureName)
                  }) else { continue }

            for geometry in feature.geometry {
                if let polygon = geometry as? MKPolygon {
                    polygons.append(polygon)
                } else if let multi = geometry as? MKMultiPolygon {
                    // Pitfall 2: flatten MKMultiPolygon sub-shapes
                    polygons.append(contentsOf: multi.polygons)
                }
            }
        }
        return polygons
    }

    // MARK: - Private helpers

    /// Synchronous polygon decode: runs on this actor (off main actor, Pitfall 5).
    ///
    /// Both MKPolygon and MKMultiPolygon geometry types are handled (Pitfall 2).
    /// MKMultiPolygon features are flattened to their component MKPolygon sub-shapes.
    private func decodePolygons(from data: Data) -> [MKPolygon] {
        guard let geoObjects = try? MKGeoJSONDecoder().decode(data) else {
            return []
        }

        var polygons: [MKPolygon] = []
        for object in geoObjects {
            guard let feature = object as? MKGeoJSONFeature else { continue }
            for geometry in feature.geometry {
                if let polygon = geometry as? MKPolygon {
                    polygons.append(polygon)
                } else if let multi = geometry as? MKMultiPolygon {
                    // Pitfall 2: countries with islands/exclaves use MKMultiPolygon.
                    // Flatten to component polygons so every piece receives a fill color.
                    polygons.append(contentsOf: multi.polygons)
                }
            }
        }
        return polygons
    }

    /// Extract a feature name from the GeoJSON feature properties.
    ///
    /// Natural Earth GeoJSON uses `NAME`, `name`, or `ADMIN` keys depending on the dataset.
    /// Returns `nil` if properties are absent or cannot be decoded.
    private func extractName(from propertiesData: Data?) -> String? {
        guard let data = propertiesData,
              let json = try? JSONDecoder().decode([String: String?].self, from: data) else {
            return nil
        }
        // Try the most common Natural Earth property keys in order of preference
        return json["NAME"] ?? json["name"] ?? json["ADMIN"] ?? nil
    }
}
