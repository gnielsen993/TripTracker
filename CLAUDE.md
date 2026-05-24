# CLAUDE.md
## TripTracker — Claude Code working rules

Claude Code reads this file at the start of every session. Treat it as
the project constitution. Mirrored in [`AGENTS.md`](AGENTS.md) for
other AI tools.

---

## 0) What you are building

**TripTracker** is a personal adventure database and trip planner.
Users save places they want to experience, organize them on a map, and
turn those saved places into realistic local adventures, weekend trips,
and bucket-list vacations.

The core product is not a generic AI itinerary chatbot. It is:

> Save places. Build adventures. Remember trips.

Initial direction from planning docs:
- free to collect saved places
- paid value comes from import, optimization, feasibility, export, and
  group/refinement features
- support local day plans, 1-3 day trips, and larger bucket-list trips
- tracking should motivate without turning the app into a fitness or
  achievement app first

TripTracker is a **social hybrid**, not a pure personal database. The
saved-place loop is the foundation, but a sharing dimension raises the
visual bar above generic ecosystem chrome.

Sister projects / shared ecosystem:
FitnessTracker / Stack · GameKit / GameDrawer. (DesignKit lives in the
ecosystem but TripTracker does **not** depend on it — local theme only.)

---

## 0.1) Project status — current facts

Slow-moving facts. Update this table in the same commit when a fact
changes.

| Fact | Value | Last updated |
|------|-------|--------------|
| Repo / target name | `TripTracker` | 2026-05-12 |
| Product stage | Fresh SwiftUI starter + planning docs | 2026-05-12 |
| Current milestone | v0.1 foundation / triage | 2026-05-12 |
| Product frame | Adventure database + trip planner | 2026-05-12 |
| MVP user loop | Save place → organize → plan simple adventure | 2026-05-12 |
| Bundle ID | `lauterstar.TripTracker` locked as generic internal ID | 2026-05-12 |
| Target iOS | 26.x floor for now | 2026-05-12 |
| Swift / UI | SwiftUI, generated Swift 5 project; decide Swift 6 before implementation | 2026-05-12 |
| Design system | Local app-owned theme (tokens + presets + picker). Adventure palettes (Forest, Navy, Sand, Sage, Stone, Dusk). System + manual light/dark. Do **not** depend on shared `../DesignKit`. | 2026-05-14 |
| Persistence direction | CloudKit/SIWA-first; local cache only for user-owned data | 2026-05-12 |

---

## 0.2) Where to look for live state

| Question | Source |
|----------|--------|
| What changed recently? | `git log --oneline -20` |
| What is the active product triage? | `docs/App-Triage.md` |
| What inspired the product? | `docs/plan1.md`, `docs/plan2.md`, `docs/plan3.md`, `UiInspo/` |
| What release notes exist? | `docs/releases/` |
| What project settings are locked? | this file §0.1 + Xcode project |

When asked for status, read `docs/App-Triage.md` and `git log` before
answering from memory.

---

## 1) Absolute constraints

### Tech / architecture
- SwiftUI app.
- Prefer Swift 6 before serious implementation.
- Use lightweight MVVM. No TCA / Redux unless explicitly asked.
- Use SwiftData for local domain data unless triage proves another
  store is better.
- Use UserDefaults only for tiny settings.
- CloudKit + Sign in with Apple should be part of the foundation, not
  a late bolt-on. The app is Apple-ecosystem-first for cost, speed, and
  simplicity.
- Local cache is for user-owned data only: the user's saved places,
  notes, plans, completion records, and settings. Data not owned by the
  user, such as public place metadata, shared reviews, rankings, and
  crowd signals, should stay cloud-backed and should not be broadly
  saved on device beyond temporary caches.
- Prefer CloudKit-only until it clearly cannot handle a feature. Consider
  a first-party backend only for needs CloudKit handles poorly: advanced
  moderation, public ranking/recommendation systems, server-side AI
  jobs, cross-platform Android support, or non-Apple identity.
- Firebase Analytics / Crashlytics / Remote Config are acceptable early
  for product learning and safety, but never store secrets in the app.
- External APIs for geocoding/maps/AI must be isolated behind services
  so they can be swapped or disabled.

### Product
- Do not build a generic chat-first AI planner.
- The saved-place database is the durable asset; AI is a helper layer.
- Capture must be fast. If saving a place feels slow, the core loop
  fails.
- Free collection is important. Put paid value around advanced import,
  route optimization, feasibility checks, trip export, collaboration,
  and refinement.
- Sharing/social hybrid is in scope, but avoid scope creep into a full
  social network/feed, fitness tracker, or full CRM.

### Privacy / safety
- Treat location history, saved places, trip dates, photos, and notes as
  private user data.
- Ask for location permission only when there is obvious user value.
- Do not require always-on location for MVP.
- Do not upload personal place data to AI services without an explicit
  product decision and user-facing disclosure.
- Never commit API keys, service plist secrets, or private credentials.

### Design
- Local app-owned theme system at `TripTracker/Theme/`. **Do not** add
  `../DesignKit` as a Swift package dependency — TripTracker is a social
  hybrid and needs a clean, branded look distinct from the ecosystem
  shell.
- Theme module shape: `Theme` struct (colors, typography, spacing, radii,
  motion), `ThemePreset` enum, `ThemeManager` (`@Observable`,
  `@AppStorage`-backed), Settings picker.
- Adventure palette presets: Forest, Navy, Sand, Sage, Stone, Dusk. Each
  preset ships light + dark anchor colors. Palette ideas can be borrowed
  from DesignKit, but values live here.
- Mode handling: system default + manual light/dark override stored per-user.
- No hard-coded UI colors/radii/spacing in app screens unless they are
  temporary prototypes clearly marked and removed before release.
- Respect accessibility: Dynamic Type, Reduce Motion, contrast, and
  clear location-permission copy.

---

## 2) Project structure target

Use this shape once implementation starts:

```text
TripTracker/
  App/              TripTrackerApp, app-wide wiring
  Core/             shared stores, settings, environment, errors
  Models/           SwiftData models and domain value types
  Services/         geocoding, map search, import parsing, AI planning
  Features/
    Capture/        save/import flow
    Places/         place detail, lists, filters
    Map/            saved-place map
    Planner/        trip builder and itinerary views
    Tracking/       visited/completed record layer
    Settings/       privacy, sync, export/import, about
  Theme/            local theme: tokens, presets, ThemeManager, picker
  Resources/        assets, localization
docs/
  App-Triage.md     current product/architecture decisions
  releases/         per-version internal release notes
```

Keep feature logic close to the feature. Promote shared code only when
it has two real consumers.

---

## 3) Data model guardrails

The first real schema should handle:
- `SavedPlace`: name, coordinates, address/region, type, source, notes,
  priority, saved date, visited/completed status.
- `PlaceSource`: manual, share sheet, URL, screenshot, Google Maps,
  TikTok/Instagram/YouTube/blog, unknown.
- `TripPlan`: title, dates/duration, start/end, constraints, selected
  places, route summary, itinerary days, generated metadata.
- `ItineraryItem`: place/activity, day, time window, duration, notes,
  travel time before/after.
- `CompletionRecord`: visited date, rating, notes, photos reference,
  associated trip.

Do not overbuild every planned field on day one. Keep the schema
additive and versioned.

---

## 4) Testing expectations

- Unit tests for pure planning, clustering, filtering, import parsing,
  and feasibility logic.
- Persistence tests for SwiftData round trips once models exist.
- Export/import JSON uses `schemaVersion` and has round-trip tests.
- Service wrappers should be mockable. Do not call live external APIs in
  unit tests.
- UI tests stay minimal unless a flow is fragile or App Store critical.

---

## 5) Definition of done

A task is done when:
- code compiles or docs are directly inspected
- behavior/decision is recorded in the right doc
- privacy/data implications are called out if relevant
- no project setting is silently changed
- AGENTS.md and CLAUDE.md stay mirrored for rules changes
- release notes are updated for significant app behavior changes

---

## 6) When unsure

Choose the smallest vertical slice that proves the product loop:

1. manually save a place
2. see it on a map/list
3. create a simple plan from saved places
4. mark something visited

Account/SIWA and CloudKit are expected foundation work. Ask before
adding payments, live AI calls, Google Places, or major third-party SDKs.

<!-- GSD:project-start source:PROJECT.md -->
## Project

**TripTracker**

TripTracker is a personal adventure database and trip planner for iOS. Users save places they discover — primarily from TikTok, but also Instagram, Google Maps, and anywhere else — to a geographic map organized by region. When planning a trip to Southern Utah, they instantly see only their Southern Utah pins instead of scrolling past Iceland and PNW saves. As they visit places, they build a visual record of where they've been: a visited map, state/country fill, national parks and trails completed, and personal adventure stats.

**Core Value:** When you're planning a trip to a specific region, instantly see only your saved places there — not your entire bucket list mixed together.

### Constraints

- **Tech / Stack**: SwiftUI, Swift 6, iOS 26.x floor — no exceptions without explicit decision
- **Tech / Persistence**: SwiftData for local user-owned data; CloudKit for sync — no first-party backend unless a feature clearly requires it
- **Tech / Auth**: Sign in with Apple only — no email/password unless a specific backend need emerges
- **Tech / Design**: Local `Theme/` module only — no dependency on shared `../DesignKit`
- **Tech / Maps**: MapKit for all map UI — external map APIs behind service wrappers only
- **Product / Capture**: Capturing a place must be fast — if saving feels slow, the core loop fails
- **Product / Monetization**: Free to collect, paid to optimize — capture and basic map/list are always free; AI import, route optimization, export, group planning are paid value
- **Privacy**: Ask for location only when the user clearly benefits (nearby mode, local planning); never upload personal place data to AI without explicit disclosure
- **Privacy**: No API keys or secrets committed to the repo
- **Testing**: TDD — write tests as features are built, not after; unit tests for pure logic, persistence round-trips, import parsing, and feasibility; service wrappers must be mockable
<!-- GSD:project-end -->

<!-- GSD:stack-start source:research/STACK.md -->
## Technology Stack

## Overview
- SwiftUI only, Swift 6, iOS 26 floor
- No first-party backend unless CloudKit clearly cannot handle a feature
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
### URL Import and Place Extraction
| Technology | Purpose | Notes |
|------------|---------|-------|
| iOS Share Sheet (`UIActivityViewController`) | Entry point for TikTok/Instagram share | The correct iOS-native capture path; no automation needed |
| `LPMetadataProvider` (LinkPresentation) | Fetch page title and Open Graph metadata from shared URL | iOS 13+; returns title, thumbnail, description from HTML `<meta>` tags; TikTok's oEmbed is limited but page title often contains place name |
| `NLTagger` with `.nameType` scheme | On-device named entity recognition — extract place names from video title/description text | iOS 12+; `.nameTypePlace` tag identifies location entity spans; no network call, no data egress |
| `MKLocalSearch` | Geocode extracted place name string → coordinates | Follow NLTagger extraction with MKLocalSearch to resolve to lat/lon |
| Claude API (Haiku or Sonnet) | **Server-side only**: richer place extraction from video title + description when NLTagger confidence is low | Requires a lightweight server function (e.g., Cloudflare Worker or AWS Lambda); never call Claude API directly from client with embedded key |
### Adventure Tracking — State/Country Fill Maps
| Technology | Purpose | Notes |
|------------|---------|-------|
| MapKit `MapPolygon` (SwiftUI) | Render state/country boundary fills | Confirmed in SwiftUI MapKit API |
| `MKGeoJSONDecoder` | Decode boundary GeoJSON files bundled in app → `MKPolygon` objects | iOS 14+; converts GeoJSON feature collections to native MapKit overlay objects |
| Bundled GeoJSON data | US state boundaries + world country boundaries | Use Natural Earth Data (public domain) or US Census Bureau TIGER shapefiles converted to GeoJSON; bundle in app, no runtime API call |
| NPS API (`developer.nps.gov`) | National Parks data: names, locations, park codes, descriptions | Free, no auth required for basic queries; returns park coordinates; use as data source for the parks checklist, cache locally |
### Trip Planning
| Technology | Purpose | Notes |
|------------|---------|-------|
| SwiftData models (`TripPlan`, `ItineraryItem`) | Store trip structure | Local + CloudKit sync via private DB |
| `MKDirections` | Calculate driving/walking routes between stops | Apple-native; `.cycling` transport type added iOS 26 (WWDC25 confirmed) |
| MapKit `MapPolyline` | Render trip routes on map | Confirmed SwiftUI API |
| Claude API (server-side) | Feasibility analysis, trip ordering suggestions, day-by-day itinerary generation | Must be server-side; client provides structured place list + constraints, server returns structured JSON itinerary |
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
## Key Unknowns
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
<!-- GSD:stack-end -->

<!-- GSD:conventions-start source:CONVENTIONS.md -->
## Conventions

Conventions not yet established. Will populate as patterns emerge during development.
<!-- GSD:conventions-end -->

<!-- GSD:architecture-start source:ARCHITECTURE.md -->
## Architecture

Architecture not yet mapped. Follow existing patterns found in the codebase.
<!-- GSD:architecture-end -->

<!-- GSD:skills-start source:skills/ -->
## Project Skills

No project skills found. Add skills to any of: `.claude/skills/`, `.agents/skills/`, `.cursor/skills/`, `.github/skills/`, or `.codex/skills/` with a `SKILL.md` index file.
<!-- GSD:skills-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd-quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd-debug` for investigation and bug fixing
- `/gsd-execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->

<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd-profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->
