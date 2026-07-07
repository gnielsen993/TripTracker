# Roadmap: TripTracker

## Overview

TripTracker is built in six phases that progress from a safe, versioned foundation through the core save-and-browse loop, a dramatic adventure tracking hero screen, an on-device URL import pipeline, a deterministic trip planner, and a pre-launch production promotion gate. Every phase delivers a coherent, independently verifiable capability; no phase leaves the user with a half-working feature.

Phase 7 opens the post-launch v1.1 cycle: a navigation and information-architecture overhaul that makes the app map-first, removes the dead placeholder Home tab, and makes the visited-tracking experience reachable and legible.

## Phases

**Phase Numbering:**
- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [x] **Phase 1: Foundation** - VersionedSchema, strict concurrency, CloudKit/SIWA wired, service protocols (completed 2026-05-25)
- [x] **Phase 2: Core Save Loop** - Manual place save, full-bleed map, geographic filter, list view, theme picker (completed 2026-05-25)
- [x] **Phase 3: Adventure Tracking** - Mark visited, Flighty-style fill map, national parks, trails, stats dashboard (completed 2026-05-28)
- [x] **Phase 4: Import & Capture** - Share sheet extension, on-device extraction pipeline, KMZ/KML import (completed 2026-06-01)
- [x] **Phase 5: Trip Planning** - Day trip generator, multi-day builder, feasibility engine, map export (5/5 plans executed incl. gap-closure 05-05; verification 6/6 must-haves verified, 7 human-UAT items pending) (completed 2026-06-19)
- [x] **Phase 6: Pre-Launch Polish** - JSON backup, CloudKit production promotion gate, 2-device sync, performance (completed 2026-06-20)
- [x] **Phase 7: Navigation & IA Overhaul** - Map-first home, remove dead Home tab, relocate quick actions, rename Tracking→Passport, fix unreachable tracking sheet (start of v1.1 UX work) (completed 2026-07-02)
- [x] **Phase 8: UX Repair** - Fix hands-on-audit P0/P1 defects: giant quick-action pill, region→passport pipeline, Passport sheet drag, map→detail navigation, banner overlay (source: `phases/08-ux-repair/08-UX-AUDIT.md`) (completed 2026-07-05)
- [x] **Phase 9: Region Experience & Premium Polish** - Region browser/jump-to-region, cluster/density signal, Places search, visited celebration moment, theme-token cleanup, import onboarding (completed 2026-07-07)

## Phase Details

### Phase 1: Foundation
**Goal:** Schema is versioned and locked, strict concurrency is enforced, CloudKit and SIWA are wired, and all service boundaries are defined as mockable protocols — everything downstream can be built without revisiting the foundation.
**Mode:** mvp
**Depends on:** Nothing (first phase)
**Requirements:** FOUND-01, FOUND-02, FOUND-03, FOUND-04, FOUND-05
**Success Criteria:**
  1. `VersionedSchema` wraps all SwiftData models and the app compiles with `SWIFT_STRICT_CONCURRENCY = complete` — no suppression pragmas.
  2. A user can tap "Sign in with Apple" and the app stores their identity in the CloudKit private database; sign-out returns the app to a local-only state with no data loss.
  3. CloudKit sync is observed working across two simulators running the same Apple ID — a place saved on one appears on the other.
  4. App degrades gracefully when iCloud is unavailable: data is retained locally, a non-blocking notice appears, and sync resumes automatically when iCloud comes back.
  5. `PlaceLookupService`, `ImportService`, and `PlannerEngine` are defined as `Sendable` protocols; mock implementations compile and are wired to unit test targets.
**Plans:** 5/5 plans complete

Plans:

**Wave 1**
- [x] 01-01-PLAN.md — TDD RED: Write failing test suite (SchemaV1Tests, SyncStatusManagerTests, SIWAFlowTests, 3 mocks)

**Wave 2** *(blocked on Wave 1 completion)*
- [x] 01-02-PLAN.md — SchemaV1 VersionedSchema + CloudKit ModelContainer + SWIFT_STRICT_CONCURRENCY
- [x] 01-03-PLAN.md — Sendable service protocol stubs (PlaceLookupService, ImportService, PlannerEngine)

**Wave 3** *(blocked on Wave 2 completion)*
- [x] 01-04-PLAN.md — SyncStatusManager + SyncStatus enum (CKAccountChanged observation, appleUserID storage)

**Wave 4** *(blocked on Wave 3 completion)*
- [x] 01-05-PLAN.md — SIWA wiring: SyncStatusBanner overlay + TripTrackerApp injection + SettingsView Account section

**Cross-cutting constraints:**
- `@Attribute(.unique)` absent from `SchemaV1.SavedPlace` (CloudKit incompatible — enforced in 01-02)
- Mock implementations confined to `TripTrackerTests/` only — never in production target (enforced in 01-01, 01-03)
- `SWIFT_STRICT_CONCURRENCY = complete` added as explicit build setting (enforced in 01-02)

### Phase 2: Core Save Loop
**Goal:** Users can save places manually, browse them on a full-bleed map with geographic and type filters, view them in a list, and control their theme — the central product interaction is end-to-end.
**Mode:** mvp
**Depends on:** Phase 1
**Requirements:** PLACE-01, PLACE-02, PLACE-03, PLACE-04, PLACE-05, PLACE-06, PLACE-07, MAP-01, MAP-02, MAP-03, MAP-04, MAP-05, MAP-06, MAP-07, MAP-08, SETT-01, SETT-04, SETT-05
**Success Criteria:**
  1. User can open the app, tap "Add Place," fill in name, coordinates, type, priority, source URL, and notes, and see the new pin appear on the map immediately — the entire save flow takes under 5 taps.
  2. Zooming the map to Southern Utah shows only Southern Utah pins; zooming out reveals all pins — the geographic filter is the primary interaction and feels instant.
  3. Horizontal type-chip filter and priority/visited toggle work on both the map and the list view simultaneously — changing a filter on the map reflects in the list without navigation.
  4. Want-to-go and visited pins are visually distinct using `Marker` (system-drawn); tapping a pin shows a peek card; tapping the card opens full place detail — no custom SwiftUI `Annotation` is used for regular pins.
  5. When saving a place within ~500m of an existing pin the app surfaces a "possible duplicate" prompt before saving — user can dismiss and save anyway.
  6. The Settings theme picker lets the user select any of the six adventure presets (Forest, Navy, Sand, Sage, Stone, Dusk) and toggle system/light/dark mode; the app re-themes without restart; location permission is requested with the mandated copy and never asks for always-on background location.
**Plans:** 6/6 plans complete

Plans:

**Wave 0 — TDD RED** *(unblocked)*
- [x] 02-01-PLAN.md — TDD RED: Failing test stubs for FilterState, DuplicateDetection, AddPlaceViewModel, PlaceDetail

**Wave 1 — Core Logic** *(blocked on Wave 0)*
- [x] 02-02-PLAN.md — FilterState @Observable + AddPlaceViewModel (search, duplicate check, save) + PlaceLookupResult extension

**Wave 2 — Map Tab + Add Place Flow** *(blocked on Wave 1; Plans 03 and 04 parallel)*
- [x] 02-03-PLAN.md — SavedPlacesMapView (full Map + BottomSheet + FilterChipRow + PlaceCardView + FAB)
- [x] 02-04-PLAN.md — Add Place Flow (AddPlaceView + PlaceSearchView + AddPlaceConfirmView)

**Wave 3 — Places Tab + Detail** *(blocked on Wave 2)*
- [x] 02-05-PLAN.md — PlacesView (filtered list + empty states) + PlaceDetailView (inline-editable + delete)

**Wave 4 — Integration Polish** *(blocked on Wave 3)*
- [x] 02-06-PLAN.md — FilterState app wiring + Map peek card navigation + Settings location copy + Info.plist + full suite green

**Cross-cutting constraints:**
- `Marker` only — no custom SwiftUI `Annotation` for pins (MAP-08, D-16)
- `FilterState` session-only — no @AppStorage or UserDefaults backing (D-07)
- Bottom sheet custom DragGesture overlay — not `.sheet(presentationDetents:)` (D-14)
- All new `@Model` fields have property-level defaults — no migrationPlan: (CloudKit safety)
- `CLLocationUpdate.liveUpdates()` for GPS — never `NSLocationAlwaysAndWhenInUseUsageDescription` (SETT-05)

### Phase 3: Adventure Tracking
**Goal:** Users have a dramatic full-screen hero experience showing where they have been — state/country fill map, national parks checklist, trail completions, and personal stats — completely separate from the places pin map.
**Mode:** mvp
**Depends on:** Phase 2
**Requirements:** TRACK-01, TRACK-02, TRACK-03, TRACK-04, TRACK-05, TRACK-06, TRACK-07, TRACK-08
**Success Criteria:**
  1. User can mark any saved place as visited (with date) from the place detail screen; visited pins immediately render with a distinct visual state on the places map (TRACK-01, TRACK-02).
  2. The Tracking tab opens a separate full-screen `TrackingMapView` — a Flighty-style fill map where visited states and countries are rendered as colored polygons from bundled GeoJSON via `MapPolygon`; the places pin map is never composited onto this view (TRACK-03, TRACK-04, TRACK-08).
  3. User can browse a national parks list, tap to mark a park visited, and see visited parks distinguished from unvisited in the list and on the tracking map (TRACK-05).
  4. User can browse a trails/hikes list and mark individual trails as completed (TRACK-06).
  5. The stats dashboard shows accurate totals for places visited, states, countries, national parks, and trails — numbers update immediately after any mark-visited action (TRACK-07).
**Plans:** 7/7 plans complete
**UI hint:** yes

Plans:

**Wave 0 — TDD RED + Resources** *(unblocked)*
- [x] 03-01-PLAN.md — SchemaV2 (frozen V1 + NationalPark/Trail/CompletionRecord) + TrackingEnums + NPSService skeleton + MockNPSService + 5 failing TrackingTests
- [x] 03-02-PLAN.md — Bundle Natural Earth + US state GeoJSON + trails.json; wire gitignored NPS_API_KEY via Secrets.xcconfig + Info.plist (NPS key checkpoint)

**Wave 1 — Schema GREEN + tab** *(blocked on 03-01)*
- [x] 03-03-PLAN.md — Swap ModelContainer to SchemaV2 (plan-less migration) + add Tracking tab + TrackingView placeholder

**Wave 2 — Logic + data slices** *(blocked on Wave 1; 03-04 ∥ 03-05)*
- [x] 03-04-PLAN.md — Mark-visited slice: TrackingStats/computeStats/markVisited + PlaceDetailView Status section (D-11/D-12)
- [x] 03-05-PLAN.md — Data layer: NPSDataActor fetch+insert + GeoJSONLoader + TrailSeedLoader

**Wave 3 — Globe hero** *(blocked on Wave 2)*
- [x] 03-06-PLAN.md — TrackingMapView (UIViewRepresentable globe) + GlobeOverlayCoordinator + TrackingViewModel

**Wave 4 — Screen assembly** *(blocked on Wave 3)*
- [x] 03-07-PLAN.md — StatsView/Parks/Trails components + assembled TrackingView (globe + sheet + tabs + live stats) + human-verify checkpoint

**Cross-cutting constraints:**
- Plan-less `ModelContainer` — never pass `migrationPlan:` (uncatchable NSException; FitnessTracker playbook)
- All new `@Model` fields raw-string + property-level defaults; no `@Attribute(.unique)` (CloudKit)
- Globe via `UIViewRepresentable` + `MKHybridMapConfiguration(elevationStyle: .realistic)` — handle BOTH `MKPolygon` and `MKMultiPolygon` (D-01, Pitfall 2)
- Park pins use `MKMarkerAnnotationView` (UIKit) inside the representable — SwiftUI `Marker` only works in SwiftUI `Map` (D-04 / MAP-08)
- Polygon fill fixed `#00C48C`, NOT theme-linked (D-03)
- Mark-visited from Place Detail only; un-mark hidden in `...` menu (D-10, D-11, D-12)
- TrackingView is a separate full-screen view — never composite the places pin map (TRACK-08)

### Phase 4: Import & Capture
**Goal:** Users can share any TikTok, Instagram, or website URL to TripTracker via the iOS share sheet and have a candidate place extracted on-device with confidence scoring and mandatory confirmation before saving; Google Maps KMZ/KML files can also be imported in bulk.
**Mode:** mvp
**Depends on:** Phase 2
**Requirements:** IMPORT-01, IMPORT-02, IMPORT-03, IMPORT-04, IMPORT-05, IMPORT-06, IMPORT-07
**Success Criteria:**
  1. The Share Extension appears in the iOS share sheet for any URL; it writes only the URL to the App Group shared container and exits — all extraction processing happens in the main app, not the extension process (IMPORT-05).
  2. The main app's import pipeline (`LPMetadataProvider` → `NLTagger` → `MKLocalSearch`) extracts a candidate place name and coordinates from a shared TikTok URL and displays a high/medium/low confidence badge alongside the candidate (IMPORT-02, IMPORT-03).
  3. User must explicitly confirm or correct the extracted place name and map pin location before it is saved — the app never silently saves an auto-extracted location (IMPORT-04).
  4. A Google Maps KMZ or KML file can be opened in TripTracker via Files or the share sheet; the app parses placemarks and presents them for bulk review before saving (IMPORT-06).
  5. During any import flow (URL or KMZ/KML), the app detects places within ~500m of existing pins and surfaces a duplicate warning for each before saving (IMPORT-07).
**Plans:** 3/3 plans complete

Plans:

**Wave 0 — Foundation + TDD RED** *(unblocked)*
- [x] 04-01-PLAN.md — App Group entitlement + SchemaV3 (.kmzImport) + ImportConfidence/ImportedPlaceCandidate refactor + ImportQueueManager + 5 failing ImportTests stubs + sample.kml fixture

**Wave 1 — URL Import Vertical Slice** *(blocked on 04-01)*
- [x] 04-02-PLAN.md — Share Extension target + URLExtractionService pipeline + ImportConfirmView + scenePhase/openURL drain (IMPORT-01..05) + device checkpoint

**Wave 2 — KMZ/KML Import Vertical Slice** *(blocked on 04-01, 04-02)*
- [x] 04-03-PLAN.md — KMZParser (unpack + KML parse + category map) + ImportBatchActor + KMZImportReviewView + document-type wiring (IMPORT-06, IMPORT-07) + KMZ device checkpoint

**Cross-cutting constraints:**
- Share Extension is a thin trigger only — UIKit + UniformTypeIdentifiers, writes URL to App Group, no SwiftData/ModelContainer (IMPORT-05, Pitfall 2)
- `URLExtractionService` is `@MainActor` — LPMetadataProvider creates a WKWebView (Pitfall 1); new `NLTagger` per call, never stored (Pitfall 6)
- No save without an explicit user tap — extraction never auto-saves (IMPORT-04); D-04 falls through to manual entry
- SchemaV3 is a frozen field-for-field copy of V2; plan-less migration only — never pass `migrationPlan:` (FitnessTracker playbook)
- KML coordinates are lon,lat order (Pitfall 8); `@ModelActor` bulk insert requires explicit `try context.save()` (Pitfall 7)
- KMZ ZIP reader validates entry filenames (no `..` / leading `/`); coordinates clamped to lat[-90,90]/lon[-180,180]; names capped at 200 chars
- `.sheet()` not `.fullScreenCover()` (D-13); `Marker` not `Annotation` for any map preview (MAP-08/D-16)
- Zero new third-party packages (RESEARCH.md audit empty); ZIPFoundation only as an escalated exception if A2 DEFLATE fails

### Phase 5: Trip Planning
**Goal:** Users can generate day trips and multi-day itineraries from their saved places, receive honest feasibility feedback, edit stops manually, export routes to Apple Maps or Google Maps, and mark trips complete to update visited status.
**Mode:** mvp
**Depends on:** Phase 2
**Requirements:** PLAN-01, PLAN-02, PLAN-03, PLAN-04, PLAN-05, PLAN-06
**Success Criteria:**
  1. User can open the Planner, set a starting point and radius, and receive a ranked list of nearby saved places assembled into a same-day itinerary with estimated drive times between stops (PLAN-01).
  2. User can build a multi-day trip by selecting a region, number of days, and must-include pins; the planner groups remaining saved places into days by geography and returns a draft itinerary (PLAN-02).
  3. The planner flags days with excessive driving (configurable threshold), overpacked stops, or obvious backtracking — warnings appear inline before the user commits to the plan (PLAN-03).
  4. User can drag to reorder stops, add a saved place not in the draft, or remove a stop — the itinerary recalculates drive times after each manual edit (PLAN-04).
  5. User can export the trip as a destinations list to Apple Maps or Google Maps — tapping the export opens the selected map app with all stops loaded as a route (PLAN-05).
  6. User can tap "Mark Trip Complete"; all saved places in the itinerary have their visited status updated with the trip's end date (PLAN-06).
**Plans:** 5/5 plans complete
  - [x] 05-05-PLAN.md — Gap closure (PLAN-03, PLAN-04): per-day feasibility scoping + multi-day reorder/delete wiring + day-local sortIndex

### Phase 6: Pre-Launch Polish
**Goal:** A JSON backup round-trip is verified, the CloudKit container is promoted from development to production (mandatory gate — records do not transfer), a 2-device sync test passes, performance holds at 500+ pins, and the build is App Review ready.
**Mode:** mvp
**Depends on:** Phase 5
**Requirements:** SETT-02, SETT-03
**Success Criteria:**
  1. User can export all saved places from Settings as a JSON file with a `schemaVersion` field; the exported file can be re-imported into a fresh app install and all places are restored with no data loss or schema errors (SETT-02, SETT-03).
  2. CloudKit container is manually promoted from development to production in the CloudKit Dashboard before any App Store submission — this is a hard gate; no TestFlight build is submitted without this step verified and documented.
  3. A 2-device iCloud sync test passes: a place saved on Device A appears on Device B within 30 seconds on a stable Wi-Fi connection; edits and deletions propagate correctly in both directions.
  4. The places map renders and scrolls at 60fps with 500+ pins using `Marker`-only rendering; no visible jank on a 3-year-old device.
  5. App passes an internal App Review pre-flight: privacy manifest is present, location permission strings match the mandated copy, no private API usage, share extension is within App Review guidelines for thin triggers.
**Plans:** 4/4 plans complete

Plans:

**Wave 1** *(unblocked; 06-01 and 06-03 parallel — no file overlap)*
- [x] 06-01-PLAN.md — Wave-0 backup tests (7) + Export slice: BackupEnvelope DTOs + BackupRestoreActor.exportBackup + SettingsView ShareLink/fileExporter (SETT-02)
- [x] 06-03-PLAN.md — Launch-readiness docs: LAUNCH-RUNBOOK.md (CloudKit Dev→Prod hard gate + 2-device sync + pin profiling) + APP-REVIEW-CHECKLIST.md

**Wave 2** *(blocked on 06-01 — shares SettingsView + BackupRestoreActor)*
- [x] 06-02-PLAN.md — Restore slice: BackupRestoreActor.restore (version guard + merge-by-UUID + flags) + BackupRestoreView confirm/summary + SettingsView fileImporter (SETT-03)

**Wave 3** *(blocked on 06-02 — shares SettingsView)*
- [x] 06-04-PLAN.md — DEBUG SeedGenerator + Settings Developer section + PrivacyInfo.xcprivacy + human-verify checkpoint (500+ pin 60fps, Debug-only, dual-target manifest)

**Cross-cutting constraints:**
- SchemaV4 is FROZEN — backup serializes via Codable DTO structs decoupled from `@Model`; no schema change, plan-less ModelContainer, never `migrationPlan:`
- TripPlan↔ItineraryItem encoding cycle avoided by flattening items into `BackupEnvelope.itineraryItems` with a `planID` back-reference
- Restore is exact-version-match only (D-04) — version guard precedes any insert so a mismatch applies nothing (no partial write)
- Restore merge-by-UUID, skip duplicates, tolerate dangling references (D-05/D-06/D-07); park/trail flags applied to existing records only (D-02)
- Security-scoped fileImporter URL read as `Data` on `@MainActor` before the actor hop; only `Data` crosses to BackupRestoreActor (Pitfall 2)
- Every `@ModelActor` write ends with explicit `try modelContext.save()` (Pitfall 7); backup tests use `Schema(SchemaV4.models)` containers
- DEBUG seed generator + Settings Developer section fully `#if DEBUG`-gated; absent from Release
- No new third-party packages (RESEARCH Package Legitimacy Audit empty)

### Phase 7: Navigation & IA Overhaul
**Goal:** The app opens to a map-first hero with quick actions at hand, the dead placeholder Home tab is gone, and the visited-tracking tab is renamed and made fully usable — its stats/parks/trails sheet is reachable and its empty states explain how to populate the fill map.
**Mode:** mvp
**Depends on:** Phase 6
**Requirements:** NAV-01, NAV-02, NAV-03, NAV-04, NAV-05
**Success Criteria:**
  1. Launching the app lands on a map-first hero (the saved-places map) as the first tab; the placeholder Home tab is removed and no dead/empty tab remains in the tab bar.
  2. Quick actions (at minimum Save place and Plan adventure) are reachable directly from the hero screen without first navigating to another tab.
  3. The former "Tracking" tab is renamed consistently (tab label, navigation titles, and any in-app references) to the chosen name.
  4. On a real device/simulator, the renamed tab's bottom sheet can be grabbed from its resting (peek) position and dragged into a full state — stats, parks, and trails are all reachable (fixes the stuck/off-screen sheet bug).
  5. With no visited data, the renamed tab shows a clear empty state explaining how to mark places, parks, and trails visited so the fill map populates.
**UI hint:** yes
**Plans:** 4/4 plans complete

Plans:

**Wave 0 — TDD RED** *(unblocked)*
- [x] 07-00-PLAN.md — Failing NavigationTests stubs for `regionLabel()` + `bottomInset` arithmetic, with a RED `regionLabel()` stub so the suite compiles

**Wave 1 — Hero slice + Passport sheet fix** *(blocked on 07-00; 07-01 ∥ 07-02, no file overlap)*
- [x] 07-01-PLAN.md — Map hero: QuickActionPill (replaces FAB) + RegionHeaderOverlay + real `regionLabel()` (NAV-02, D-05) + `onPlanAdventure` param
- [x] 07-02-PLAN.md — D-08 fix: `BottomSheetView.bottomInset` + GeometryReader in TrackingView + Swipe-up hint + Passport rename (NAV-03, NAV-04)

**Wave 2 — Tab surgery + empty state** *(blocked on 07-01, 07-02)*
- [x] 07-03-PLAN.md — RootView Map-first 5-tab surgery + delete HomeView + Passport label/icon + selectedTab closures + PassportEmptyState (NAV-01, NAV-03, NAV-05)

**Cross-cutting constraints:**
- Theme tokens only for all new/changed UI (no hard-coded colors/spacing/radii) — `Theme/` module, per CLAUDE.md
- `Marker`-only for the saved-places hero map (no custom `Annotation` for regular pins) — preserves MAP-08/D-16
- No SwiftData schema change — SchemaV4 stays frozen; this is presentation/navigation only
- Reuse existing screens (`SavedPlacesMapView`, `TrackingView`, `BottomSheetView`) rather than rebuilding; this is re-wiring IA, not new features
- Respect Reduce Motion + Dynamic Type on any new affordances

### Phase 8: UX Repair
**Goal:** Every defect in the 2026-07-03 hands-on audit (`phases/08-ux-repair/08-UX-AUDIT.md`) rated P0/P1 is fixed and re-verified on-device: the core loop (save → see on map → mark visited → passport lights up) works end-to-end for a real captured place, and no first-screen layout bug remains.
**Mode:** mvp
**Depends on:** Phase 7
**Requirements:** UX audit P0 items 1-4, P1 items 5-8 (see 08-UX-AUDIT.md — supersedes Phase 7 criteria 2 & 4, which failed hands-on verification)
**Success Criteria:**
  1. Quick-action pill renders as a compact horizontal capsule above the sheet peek; pins in the map center are visible and tappable. (Root cause: expanding `Divider`s in `QuickActionPill` HStack, `SavedPlacesMapView.swift`.)
  2. Saving a real place via search always persists a canonical state/country identity (fallback reverse geocode when `administrativeArea` is nil); marking it visited increments the Passport state count and fills the state polygon. `"UT"`-vs-`"Utah"`-vs-`"Southern Utah"` vocabulary mismatch resolved with a canonical field (additive optional — SchemaV4 stays frozen, plan-less container).
  3. Passport sheet expands with a slow deliberate drag anywhere on its header (≥44pt target), not only a >300-velocity flick on the 36×4pt handle; snap logic accounts for `dragOffset`. Stats chip labels are not clipped by the tab bar; globe re-frames visited content on tab entry.
  4. Tapping a selected pin's peek card pushes PlaceDetailView; rows in the map sheet list navigate to detail.
  5. Sync banner no longer overlays navigation chrome on any tab (safeAreaInset or in-flow), is themed for dark mode, and is dismissible; trip-type chooser presents as a bottom action sheet; Multi-Day region selection works and suggestions do not reappear after selecting (guard the `locationQuery` onChange loop); manual Dark mode renders dark map tiles.
**UI hint:** yes
**Plans:** 4/4 plans complete

Plans:

**Wave 1** *(parallel — no file overlap)*
- [x] 08-01-PLAN.md — Map first-screen: compact QuickActionPill + peek-card/list-row navigation (AUDIT-01, AUDIT-04)
- [x] 08-02-PLAN.md — Region pipeline: canonical stateCode/countryCode + reverse-geocode fallback + Passport stats/fill (AUDIT-02)

**Wave 2** *(08-03 after 08-02; 08-04 after 08-01+08-02 — shared files)*
- [x] 08-03-PLAN.md — Passport bottom sheet: grabbable header drag, dragOffset-aware snap, unclipped peek, globe re-frame (AUDIT-03)
- [x] 08-04-PLAN.md — Chrome + dialogs: banner relocation/theme/dismiss, trip-type bottom sheet, Multi-Day selection guard, POI type inference, seed feedback, dark map tiles (AUDIT-05, AUDIT-06, AUDIT-07, AUDIT-08)

### Phase 9: Region Experience & Premium Polish
**Goal:** The core promise — "planning a trip to a region, instantly see only your pins there" — has an explicit UI, and the app's visual layer reads premium: no stock-chrome seams, a celebration payoff for marking places visited, and discoverable import onboarding.
**Mode:** standard
**Depends on:** Phase 8
**Requirements:** UX audit P2 items 1-6 (see 08-UX-AUDIT.md)
**Success Criteria:**
  1. A region browser (saved-regions rail/chips derived from canonical regions) jumps the map camera to a region and scopes the list to it.
  2. Map communicates density at country/state zoom (cluster counts or heat treatment) instead of silently decluttering 500 pins.
  3. Places list has search and region grouping; finding one place among 500 takes seconds, not scrolling.
  4. Marking a place/park visited produces a celebration moment (stamp animation + haptic, Reduce Motion-aware) and updates parks/state fill in the same gesture.
  5. Zero hard-coded colors/fonts outside `Theme/` in Features/ (audit found ~11 color + ~12 font violations); Form-based Planner screens restyled with theme tokens; first-launch onboarding surfaces the share-sheet import path.
**UI hint:** yes
**Plans:** 6/6 plans complete

Plans:

**Wave 1 — TDD RED + shared contracts** *(unblocked)*
- [x] 09-01-PLAN.md — Shared contracts (CanonicalRegion, PlaceCluster) + iconSmall/iconLarge tokens + four failing test suites (RegionBrowser, ClusterBubble, PlacesSearch, Celebration)

**Wave 2 — Region browser** *(blocked on 09-01)*
- [x] 09-02-PLAN.md — P2-1 region browser: GREEN deriveChips + FilterState region/search + RegionChipRail + dismissible pill + camera jump in SavedPlacesMapView

**Wave 3 — Density + Search/Onboarding** *(blocked on 09-02; 09-03 ∥ 09-04, no file overlap)*
- [x] 09-03-PLAN.md — P2-2 density signal: GREEN computeClusters grid engine + ClusterAnnotationView + zoom-threshold Marker/cluster branch (D-05 scoped exception)
- [x] 09-04-PLAN.md — P2-3 Places search + region grouping + P2-5 first-launch ImportTipCard (GREEN placeMatchesSearch/groupSectionTitle)

**Wave 4 — Celebration** *(blocked on 09-04 — shares CanonicalRegion.swift)*
- [x] 09-05-PLAN.md — P2-4 celebration + milestone: GREEN isMilestoneNewState + CelebrationOverlay (haptic + Reduce Motion) wired into all four mark-visited surfaces

**Wave 5 — Token sweep** *(blocked on 09-03, 09-05 — shares SavedPlacesMapView/PlaceDetailView)*
- [x] 09-06-PLAN.md — P2-6 theme-token cleanup + Planner Form restyle: eliminate all color/font violations, adopt iconLarge/iconSmall, full-suite-green verify gate

**Cross-cutting constraints:**
- Theme tokens only for all new/changed UI (no hard-coded colors/spacing/fonts) — `Theme/` module, per CLAUDE.md; 09-06 is the enforcement sweep
- SchemaV4 stays FROZEN — pure UI/feature-addition phase, no schema change, no migrationPlan:
- `Marker`-only for pins; the D-05 scoped exception permits `Annotation` for cluster bubbles ONLY (low zoom, ~≤20 on screen) — exactly one `Annotation(` in SavedPlacesMapView
- `FilterState` stays session-only — no @AppStorage/UserDefaults backing for regionFilter/searchText; the only new @AppStorage is the `hasSeenImportTip` first-launch flag
- `#Predicate` search: capture FilterState values as local `let` before the macro (Pitfall 3); `localizedStandardContains` on `String?` uses guarded force-unwrap, never optional chaining (Pitfall 1)
- Cluster recompute debounced off the existing `onMapCameraChange(frequency: .onEnd)` — no per-frame bucketing (D-07); memoize in @State (Pitfall 5)
- Milestone "before" set snapshot captured BEFORE `markVisited` mutation (Pitfall 4)
- Celebration is the first haptic in the app — `.sensoryFeedback(.success)`, centralized in CelebrationOverlay; Reduce Motion → crossfade + haptic only (D-15)
- No new third-party packages (RESEARCH Package Legitimacy Audit empty)

## Progress

**Execution Order:**
Phases execute in numeric order: 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Foundation | 5/5 | Complete   | 2026-05-25 |
| 2. Core Save Loop | 6/6 | Complete   | 2026-05-25 |
| 3. Adventure Tracking | 7/7 | Complete   | 2026-05-28 |
| 4. Import & Capture | 3/3 | Complete   | 2026-06-01 |
| 5. Trip Planning | 5/5 | Complete   | 2026-06-19 |
| 6. Pre-Launch Polish | 4/4 | Complete   | 2026-06-20 |
| 7. Navigation & IA Overhaul | 4/4 | Complete   | 2026-07-02 |
| 8. UX Repair | 4/4 | Complete   | 2026-07-05 |
| 9. Region Experience & Premium Polish | 6/6 | Complete   | 2026-07-07 |
</content>
