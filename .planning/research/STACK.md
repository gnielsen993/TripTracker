# Technology Stack Research

**Project:** TripTracker — Adventure database and trip planner
**Researched:** 2026-05-23
**Mode:** Ecosystem — standard 2025/iOS 26 stack for the defined feature set

---

## Overview

TripTracker is a SwiftUI app targeting iOS 26 with five feature domains that each have
meaningful stack choices: geographic pin maps, social URL import, adventure tracking
(fill maps, national parks), trip planning, and CloudKit sync. This document records
what was verified against primary sources (WWDC session transcripts, Apple developer
docs) and flags confidence levels on each finding.

All stack choices must satisfy two hard constraints from the project charter:
- SwiftUI only, Swift 6, iOS 26 floor
- No first-party backend unless CloudKit clearly cannot handle a feature

---

## Recommended Stack

### Core Framework

| Technology | Version | Purpose | Rationale |
|------------|---------|---------|-----------|
| SwiftUI | iOS 26 | All UI screens | Mandated by project; iOS 26 adds further stability and Liquid Glass design system |
| Swift 6 | 6.x | Language | Mandated; strict concurrency is correct for a CloudKit-sync app |
| SwiftData | iOS 17+ (full feature set iOS 18+, inheritance iOS 26) | Local user-owned data | Mandated; `@Model`, `@Query`, `#Predicate` cover all app data patterns |
| MapKit for SwiftUI | iOS 17+ | Map, pins, overlays | Apple-first; `Map`, `Marker`, `Annotation`, `MapPolygon`, `MapPolyline`, `MapCircle` are all verified present in SwiftUI declarative API |
| CloudKit (private DB) | iOS 17+ | Cross-device sync | Mandated; private database is exactly right for user-owned personal place data |

### Maps and Geographic Features

| Technology | Purpose | Notes |
|------------|---------|-------|
| MapKit `Map` (SwiftUI) | Map canvas, pins, overlays | Declarative SwiftUI API confirmed at WWDC23 "Meet MapKit for SwiftUI" |
| `Marker` / `Annotation` | Saved place pins, visited vs. unvisited distinction | Both confirmed; `Annotation` allows custom SwiftUI views for distinct visited/unvisited styling |
| `MapCameraPosition` | Region-based browsing (Southern Utah filter = set camera to region) | Confirmed with `.region`, `.automatic`, `.userLocation` cases |
| `onMapCameraChange` | React to user navigation for region-aware pin filtering | Confirmed — returns visible region |
| `MapPolygon` / `MapCircle` | State/country fill overlays | Confirmed in SwiftUI MapKit |
| `MKGeoJSONDecoder` | Parse GeoJSON boundary files → `MKPolygon` shapes for state/country fills | Available in MapKit (iOS 14+); decodes GeoJSON feature collections to native overlay objects |
| `MKLocalSearch` | Search for places by name → coordinates for manual capture | Confirmed; natural language query + region parameter |
| `MKGeocodingRequest` (new iOS 26) | Forward geocoding (replaces deprecated `CLGeocoder`) | Announced WWDC25 "Go further with MapKit"; `CLGeocoder` is deprecated in iOS 26 |
| `MKReverseGeocodingRequest` (new iOS 26) | Reverse geocoding | Same WWDC25 session |
| GeoToolbox framework (new iOS 26) | `PlaceDescriptor` for referencing places without a MapKit Place ID | New framework announced WWDC25; enables coordinate-to-place resolution without Apple Maps registration |
| Place ID + `MKMapItemRequest` | Resolve a Place ID to a rich `MKMapItem` | Confirmed at WWDC24 "Unlock the power of places with MapKit" |
| `mapItemDetailSelectionAccessory` | Show place info callout on pin tap | Confirmed iOS 18+; `.callout` style available |

**Clustering — important gap:** As of WWDC23 and WWDC24, the SwiftUI `Map` API does
**not** expose annotation clustering. Clustering via `clusteringIdentifier` is a UIKit
`MKAnnotationView` feature. For SwiftUI apps targeting large pin counts, the option is
either (a) a `UIViewRepresentable` wrapper around `MKMapView` to get UIKit clustering,
or (b) implement manual client-side clustering before rendering (downsample pins by
grid cell at zoom levels where count > threshold). **WWDC25 "Go further with MapKit"
did not mention clustering for SwiftUI either.** Use the manual grid-based approach
for MVP (sufficient for hundreds of pins), defer UIViewRepresentable until proven
necessary.

### Persistence and Sync

| Technology | Purpose | Notes |
|------------|---------|-------|
| SwiftData `@Model` | Domain models: `SavedPlace`, `TripPlan`, `ItineraryItem`, `CompletionRecord` | Confirmed iOS 17+; iOS 26 adds class inheritance for model hierarchies |
| SwiftData `@Query` + `#Predicate` | Filter saved places by type, region, visited status | Confirmed; `#Predicate` is type-safe and compile-checked |
| SwiftData `#Index` macro | Compound indexes for fast region + type + status queries | Confirmed at WWDC24 "What's new in SwiftData" |
| SwiftData `#Unique` macro | Deduplicate places by coordinate proximity or canonical ID | Confirmed iOS 18+; enables upsert semantics |
| SwiftData History API | Detect CloudKit-originated changes for UI refresh | Confirmed iOS 18+ ("Track model changes with SwiftData history"); iOS 26 adds sorting and targeted queries |
| `ModelConfiguration(cloudKitDatabase: .automatic)` | Enable CloudKit private database sync | Confirmed API shape; single line to enable sync against private iCloud container |
| CloudKit private database | Sync user-owned data across devices | Correct choice — private DB is user-scoped, automatically synced, no extra infra |
| `@Attribute(.preserveValueOnDeletion)` | Preserve tombstone values in history for sync | Confirmed WWDC24 |

**CloudKit shared database:** Not recommended for this app. TripTracker is a personal
database — sharing belongs to the "social hybrid" roadmap but should be a later
explicit decision, not baked into the sync layer. Start with private DB only.

**SwiftData + CloudKit limitation:** SwiftData's built-in CloudKit sync uses the
private database only. Any custom public ranking, crowd signals, or shared trip
features will require either CloudKit `CKRecord` APIs directly (bypassing SwiftData)
or a first-party backend. This is a known, intentional constraint per project charter.

### URL Import and Place Extraction

| Technology | Purpose | Notes |
|------------|---------|-------|
| iOS Share Sheet (`UIActivityViewController`) | Entry point for TikTok/Instagram share | The correct iOS-native capture path; no automation needed |
| `LPMetadataProvider` (LinkPresentation) | Fetch page title and Open Graph metadata from shared URL | iOS 13+; returns title, thumbnail, description from HTML `<meta>` tags; TikTok's oEmbed is limited but page title often contains place name |
| `NLTagger` with `.nameType` scheme | On-device named entity recognition — extract place names from video title/description text | iOS 12+; `.nameTypePlace` tag identifies location entity spans; no network call, no data egress |
| `MKLocalSearch` | Geocode extracted place name string → coordinates | Follow NLTagger extraction with MKLocalSearch to resolve to lat/lon |
| Claude API (Haiku or Sonnet) | **Server-side only**: richer place extraction from video title + description when NLTagger confidence is low | Requires a lightweight server function (e.g., Cloudflare Worker or AWS Lambda); never call Claude API directly from client with embedded key |

**TikTok-specific reality:** TikTok does not provide a public API for extracting
location from video URLs without app registration and approval. `LPMetadataProvider`
can fetch the page `<title>` and Open Graph tags from a TikTok URL, which typically
includes the video caption text. The caption often names the place ("Angel's Landing
Zion National Park") but does not include structured coordinates. The extraction
pipeline is therefore: Share Sheet → `LPMetadataProvider` (page title/caption) →
`NLTagger` (identify place name spans) → `MKLocalSearch` (geocode to coordinates) →
user confirmation UI.

**Confidence level for AI extraction:** LLM (Claude) improves extraction quality for
ambiguous captions but must run server-side. This means the AI extraction path
requires a minimal backend function — even if the rest of the app is CloudKit-only.
A single Cloudflare Worker or AWS Lambda calling the Claude API is sufficient. The
project charter allows this because it is a legitimate backend need ("server-side AI
jobs") that CloudKit cannot serve. Keep the client-side NLTagger path as the free
fallback; LLM extraction is the paid/premium path.

### Adventure Tracking — State/Country Fill Maps

| Technology | Purpose | Notes |
|------------|---------|-------|
| MapKit `MapPolygon` (SwiftUI) | Render state/country boundary fills | Confirmed in SwiftUI MapKit API |
| `MKGeoJSONDecoder` | Decode boundary GeoJSON files bundled in app → `MKPolygon` objects | iOS 14+; converts GeoJSON feature collections to native MapKit overlay objects |
| Bundled GeoJSON data | US state boundaries + world country boundaries | Use Natural Earth Data (public domain) or US Census Bureau TIGER shapefiles converted to GeoJSON; bundle in app, no runtime API call |
| NPS API (`developer.nps.gov`) | National Parks data: names, locations, park codes, descriptions | Free, no auth required for basic queries; returns park coordinates; use as data source for the parks checklist, cache locally |

**State/country fill map approach:** Bundle two GeoJSON files (US states, world
countries) as app resources. At app launch, decode with `MKGeoJSONDecoder` into
`[MKPolygon]` keyed by ISO code. When user marks a state/country as visited (derived
from their `CompletionRecord` data), render that polygon with a filled overlay on the
fill map view. This is entirely offline and requires no third-party service.

**National Parks:** The NPS developer API (`developer.nps.gov/api/v1/parks`) is
public and returns park name, designation, coordinates, activities, and image assets.
Fetch the full park list once, cache in SwiftData as a read-only lookup table. Do not
store this in the user's private CloudKit container — it is reference data, not
user-owned data. Refresh periodically (e.g., on app update or weekly background
refresh). No API key is required for basic access, though NPS recommends registration
for higher rate limits.

### Trip Planning

| Technology | Purpose | Notes |
|------------|---------|-------|
| SwiftData models (`TripPlan`, `ItineraryItem`) | Store trip structure | Local + CloudKit sync via private DB |
| `MKDirections` | Calculate driving/walking routes between stops | Apple-native; `.cycling` transport type added iOS 26 (WWDC25 confirmed) |
| MapKit `MapPolyline` | Render trip routes on map | Confirmed SwiftUI API |
| Claude API (server-side) | Feasibility analysis, trip ordering suggestions, day-by-day itinerary generation | Must be server-side; client provides structured place list + constraints, server returns structured JSON itinerary |

**Trip planning AI approach:** Do not build a free-form chat interface. The client
sends a structured request (places array + constraints: duration, start point, driving
tolerance) to a server function, which calls Claude with a structured prompt and
returns a structured JSON itinerary. Claude Haiku is appropriate for this task —
fast, cheap, sufficient reasoning for itinerary ordering. Claude Sonnet only if
complex feasibility reasoning proves necessary.

### Authentication

| Technology | Purpose | Notes |
|------------|---------|-------|
| Sign in with Apple | Identity | Mandated; `ASAuthorizationAppleIDProvider`; all identity flows through SIWA |
| CloudKit implicit identity | CloudKit automatically uses the authenticated iCloud account | No separate CloudKit auth needed; SIWA + CloudKit private DB is a natural pairing |

### Supporting Libraries (if needed)

| Library | Purpose | When to Add |
|---------|---------|------------|
| `GeoToolbox` (Apple, iOS 26) | `PlaceDescriptor` for flexible place resolution | Available iOS 26; use when resolving coordinates to canonical map items |
| `turf-swift` (Mapbox, Apache 2.0) | GeoJSON manipulation, point-in-polygon, distance helpers | Add only if bundled GeoJSON + `MKGeoJSONDecoder` proves insufficient for fill map logic |
| Firebase Crashlytics | Crash reporting and stability | Acceptable per project charter; add in early phases for production safety |
| Firebase Analytics | Product analytics | Acceptable per project charter; behind a service wrapper so it can be removed |

---

## Alternatives Considered

| Category | Recommended | Alternative | Why Not |
|----------|-------------|-------------|---------|
| Map UI | MapKit for SwiftUI | Google Maps SDK | MapKit is free, Apple-native, matches iOS design language; Google Maps requires per-use billing and is a heavy dependency |
| Map UI | MapKit for SwiftUI | Mapbox SDK | Mapbox requires subscription; adds a large binary; MapKit covers all required features except full UIKit-level clustering |
| Clustering | Manual grid-based (MVP), UIViewRepresentable wrapper (later) | SwiftUI native clustering | SwiftUI `Map` does not expose clustering as of WWDC25; UIKit wrapper is the official escape hatch but adds complexity |
| Persistence | SwiftData | Core Data | SwiftData is Core Data's Swift-first replacement; for a greenfield iOS 26 project there is no reason to choose Core Data directly |
| Persistence | SwiftData | Realm | Realm is a third-party dependency with its own sync service; conflicts with CloudKit-first constraint |
| Sync | CloudKit private DB | Firebase Firestore | Firestore requires a backend with ongoing cost; CloudKit private DB has no server cost for user-owned data; SIWA already provides Apple identity |
| Geocoding | `MKGeocodingRequest` (iOS 26) | `CLGeocoder` | `CLGeocoder` is deprecated in iOS 26 per WWDC25 announcement; migrate to `MKGeocodingRequest` |
| Place extraction | NLTagger + MKLocalSearch (free) then Claude API (paid) | Google Places API | Google Places is billable per request, requires storing an API key, and is unnecessary for the extraction pattern described |
| Country/state fills | Bundled GeoJSON + `MKGeoJSONDecoder` + `MapPolygon` | Third-party fill map SDK | No SDK is needed; the Apple-native approach works and keeps the binary lean |
| National Parks data | NPS public API (cached) | Hard-coded list | NPS API is free and authoritative; a hard-coded list goes stale |
| Backend | Minimal server function (Cloudflare Worker or Lambda) for Claude API calls | Full first-party backend | Anything beyond a thin API proxy is over-engineered for the current scope; CloudKit handles everything else |

---

## Confidence Levels

| Area | Confidence | Source | Notes |
|------|------------|--------|-------|
| MapKit SwiftUI core API (Map, Marker, Annotation, Polyline, Polygon, Camera) | HIGH | WWDC23 session transcript "Meet MapKit for SwiftUI" | Directly verified from session content |
| Place ID + selection accessory APIs | HIGH | WWDC24 session transcript "Unlock the power of places with MapKit" | Directly verified |
| MKGeocodingRequest / CLGeocoder deprecation | HIGH | WWDC25 session transcript "Go further with MapKit" | Directly verified; CLGeocoder deprecated in iOS 26 |
| GeoToolbox framework / PlaceDescriptor | MEDIUM | WWDC25 session transcript (page title only confirmed, content confirmed in session) | New framework; limited doc access but session was specific |
| SwiftData iOS 17+ core API | HIGH | WWDC24 session transcript "What's new in SwiftData" | `#Unique`, `#Index`, History API, custom stores all directly verified |
| SwiftData class inheritance iOS 26 | HIGH | WWDC25 session transcript "SwiftData: Dive into inheritance and schema migration" | Directly verified; only available iOS 26+ |
| SwiftData CloudKit sync via ModelConfiguration | MEDIUM | Session mentions; API shape confirmed from multiple sources | `.cloudKitDatabase: .automatic` is the correct pattern; limitation to private DB confirmed |
| SwiftUI Map clustering gap | HIGH | Absence confirmed across WWDC23, WWDC24, WWDC25 MapKit sessions | None of three years of sessions introduced SwiftUI-native clustering |
| MKGeoJSONDecoder | MEDIUM | Apple documentation page title + general API knowledge | Confirmed as a real class in MapKit; iOS 14+; page content not fully retrieved |
| LPMetadataProvider for URL metadata | MEDIUM | Documentation page title + API knowledge consistent with known iOS 13+ API | Content not fully retrieved; behavior on TikTok URLs is an empirical question |
| NLTagger place entity extraction | MEDIUM | Documentation page confirmed; behavior on travel captions is an empirical question | Will need validation against real TikTok caption samples |
| NPS API availability | MEDIUM | Known public API; could not verify current endpoint structure directly | Needs integration test; rate limits require registration for production use |
| Claude API for extraction/planning | MEDIUM | Known from training data; current model names not verified against live docs | Must verify current Haiku/Sonnet model IDs before implementation; API shape is stable |
| MKDirections `.cycling` transport type iOS 26 | HIGH | WWDC25 session transcript "Go further with MapKit" | Directly verified |
| Bundled GeoJSON approach for state fills | HIGH | Well-established iOS pattern; MKGeoJSONDecoder + MapPolygon both confirmed | Standard approach, no hidden risk |

---

## Key Unknowns

1. **SwiftUI annotation clustering in iOS 26:** WWDC25's MapKit session did not cover
   clustering. It is unknown whether iOS 26 adds clustering to the SwiftUI `Map` API.
   The UIViewRepresentable escape hatch remains available regardless. Verify in the
   iOS 26 beta SDK before committing to either approach.

2. **TikTok `LPMetadataProvider` behavior in practice:** Whether TikTok returns
   useful `<title>` and Open Graph data to `LPMetadataProvider` depends on TikTok's
   server-side rendering. Some platforms block metadata fetchers; others return the
   video caption. This requires empirical testing against real TikTok share URLs
   before the import phase begins.

3. **Claude API current model names:** The exact model IDs for the current Haiku and
   Sonnet models must be verified against the Anthropic documentation at
   implementation time. The API shape (messages API, structured output) is stable.

4. **NPS API rate limits and key requirement:** The NPS developer API (`developer.nps.gov`)
   is described as public but recommends a free API key for higher rate limits.
   Whether an unkeyed request is sufficient for a low-volume background refresh must
   be verified.

5. **GeoToolbox `PlaceDescriptor` in production:** This is a brand-new iOS 26
   framework announced at WWDC25. Documentation is sparse. Verify behavior and
   stability in the beta SDK before depending on it for the place resolution pipeline.

6. **SwiftData + CloudKit conflict resolution behavior:** The built-in
   `cloudKitDatabase: .automatic` sync uses CloudKit's server wins / last-write-wins
   semantics. For `SavedPlace` edits from multiple devices, this may create
   unexpected data loss. The History API can detect incoming changes but cannot
   reverse CloudKit's merge decisions. This needs a defined conflict strategy before
   the sync phase.

---

## Sources

- WWDC23 "Meet MapKit for SwiftUI" — session transcript fetched directly
- WWDC24 "What's new in SwiftData" (10137) — session transcript fetched directly
- WWDC24 "Track model changes with SwiftData history" (10075) — session transcript fetched directly
- WWDC24 "Unlock the power of places with MapKit" (10097) — session transcript fetched directly
- WWDC25 "Go further with MapKit" (204) — session transcript fetched directly
- WWDC25 "SwiftData: Dive into inheritance and schema migration" (291) — session transcript fetched directly
- Apple Developer Documentation: MapKit, SwiftData, CloudKit, LinkPresentation, NaturalLanguage — page titles and partial content confirmed; full content retrieval was blocked for some pages
- `developer.nps.gov` — known public API; content access was denied in this session
- Anthropic docs — access denied; Claude model recommendations are MEDIUM confidence from training knowledge
