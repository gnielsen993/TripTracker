# Phase 4: Import & Capture - Context

**Gathered:** 2026-05-29
**Status:** Ready for planning

<domain>
## Phase Boundary

Phase 4 delivers two capture entry points: (1) a Share Extension that acts as a thin trigger only — writes the shared URL to App Group UserDefaults and exits, with all extraction processing handled by the main app; and (2) a Google Maps KMZ/KML file import flow accessible via Files or the share sheet. The URL extraction pipeline (`LPMetadataProvider` → `NLTagger` → `MKLocalSearch`) runs in the main app, produces a confidence-scored candidate, and requires explicit user confirmation or correction before saving. Duplicate detection (≈500m threshold) is applied during all import flows.

**Requirements covered:** IMPORT-01, IMPORT-02, IMPORT-03, IMPORT-04, IMPORT-05, IMPORT-06, IMPORT-07

</domain>

<decisions>
## Implementation Decisions

### Import Trigger & Pending State
- **D-01:** When TripTracker returns to the foreground after a URL is shared, the import flow launches **immediately as a sheet** — no inbox, no badge, no delay. Fastest path to capture.
- **D-02:** Multiple URLs shared before the first is processed are **queued in FIFO order** in the App Group container. After the user confirms (or discards) the first import, the next URL in the queue is automatically presented.
- **D-03:** The import confirmation sheet **opens immediately on foreground** and shows an inline loading indicator (shimmer or spinner) while the extraction pipeline runs. The extracted result fills in as soon as it's ready — the user sees the sheet instantly, not just after processing completes.
- **D-04:** If extraction completely fails (URL unreachable, NLTagger returns nothing, MKLocalSearch fails), the sheet **falls through to manual entry**: shows a degraded state ("Couldn't extract a place from this URL — enter manually below") with the source URL pre-filled as `sourceURL` on the eventual `SavedPlace`.

### Confirmation Screen Design
- **D-05:** The user can make **rename + re-search** corrections — edit the extracted name and trigger a new `MKLocalSearch` to pick a different location. This reuses the same search-first flow from the existing manual capture path. Covers the case where extraction found the wrong place entirely.
- **D-06:** A **new `ImportConfirmView`** in `Features/Capture/` handles the import confirmation — it is not an extension of `AddPlaceConfirmView`. The import-specific context (source URL display, confidence badge, extraction state) warrants a dedicated presentation layer. Save logic (`AddPlaceViewModel`) is shared.
- **D-07:** `ImportConfirmView` **pre-fills**: place name (from extraction), place type (best-effort inference — see D-11), and `sourceURL` (from the shared link). Priority defaults to medium. The user can change all fields before confirming.

### KMZ/KML Bulk Review UX
- **D-08:** The bulk review screen presents placemarks as a **list with checkboxes** — select-all/deselect-all toggle at the top, individual row checkboxes. User taps "Import Selected" to save. Practical for 50–1,000 places.
- **D-09:** Potential duplicates (place within ≈500m of an existing pin) appear **inline in the list with a "Possible duplicate" badge** on the row — still checked by default, but visually flagged. The user can deselect individual duplicates. No separate section.
- **D-10:** TripTracker performs **best-effort KML category mapping** to `PlaceType`: Google "restaurant" / food categories → `.food`; "park" / "trail" → `.hike`; "hotel" / lodging → `.lodging`; and so on. Unmapped or unknown categories default to `.activity`. Users can correct types in Place Detail after import.

### Confidence Badge Placement & Behavior
- **D-11:** The three confidence tiers map to **pipeline outcomes**: **High** = `NLTagger` found a named place entity with good confidence AND `MKLocalSearch` geocoded it to a specific result; **Medium** = metadata title/description had a keyword or location match but NLTagger was uncertain or returned no entity; **Low** = MKLocalSearch matched but NLTagger fired nothing — guess based on page title or URL only.
- **D-12:** The confidence badge appears as a **small pill immediately below the extracted place name field** on `ImportConfirmView`. Colors: High = green, Medium = amber, Low = red/orange.
- **D-13:** **Low confidence changes the edit affordance** — on low confidence, the place name field is shown in an already-editable state by default, with hint text "Verify or search for the correct place". On high/medium, the name appears as a tappable label that collapses to the editable field on tap.

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Requirements & Phase Scope
- `.planning/REQUIREMENTS.md` — IMPORT-01 through IMPORT-07 with acceptance criteria
- `.planning/ROADMAP.md` §Phase 4 — Phase goal, 5 success criteria, dependencies

### Existing Service Protocols & Stubs (CRITICAL — Phase 4 refines these)
- `TripTracker/Services/ImportService.swift` — `ImportService` protocol (`extractPlace(from url:)`) and `ImportedPlaceCandidate` struct; Phase 4 replaces the `confidence: Double` field with a typed `ImportConfidence` enum (high/medium/low per D-11)
- `TripTracker/Services/PlaceLookupService.swift` — mockable `PlaceLookupService` protocol; reuse for `MKLocalSearch` abstraction inside the extraction pipeline
- `TripTracker/Services/PlannerEngine.swift` — separate service stub; not relevant to Phase 4 but do not modify it

### Existing Capture Flow (Phase 2 deliverables)
- `TripTracker/Features/Capture/AddPlaceViewModel.swift` — `save()`, `search()`, and `checkForDuplicate(coordinate:in:thresholdMeters:)` logic; Phase 4 reuses all three. `checkForDuplicate` is `nonisolated` and pure — reuse as-is for URL import and KMZ/KML dedup.
- `TripTracker/Features/Capture/AddPlaceView.swift` — Phase 4 adds `ImportConfirmView` as a sibling, not an extension of this file
- `TripTracker/Features/Capture/AddPlaceConfirmView.swift` — exists but NOT extended for import; `ImportConfirmView` is a separate view
- `TripTracker/Features/Capture/PlaceSearchView.swift` — the re-search correction flow (D-05) reuses this view inside `ImportConfirmView`

### Schema & Models
- `TripTracker/Models/SchemaV1.swift` — `SavedPlace` field names (permanent once CloudKit-synced); `sourceURL: String?` field already exists and must be populated from the shared link
- `TripTracker/Models/PlaceEnums.swift` — `PlaceType`, `PlaceSourceKind`, `PlacePriority`, `PlaceStatus` rawValues; `PlaceSourceKind.url` is the correct source kind for URL imports; KMZ imports may warrant a new `.kmzImport` case (additive, requires schema version check)

### Architecture & Patterns
- `TripTracker/App/TripTrackerApp.swift` — App Group entitlement wiring and `ModelConfiguration` setup; Share Extension must target the same App Group as the main app
- `TripTracker/Core/SyncStatusManager.swift` — `@Observable` pattern to mirror for any new `ImportQueueManager` or equivalent state object
- `TripTracker/App/RootView.swift` — the import sheet trigger should live here as a `.sheet()` modifier driven by a flag set when the app foregrounds with a pending URL in the App Group container

### Phase Decisions Carried Forward
- `.planning/phases/02-core-save-loop/02-CONTEXT.md` — D-02 (capture must be fast, search-first flow), D-13 (sheets as `.sheet()` not `.fullScreenCover()`), D-14 (custom-styled sheets), D-16 (Marker not Annotation)
- `.planning/phases/03-adventure-tracking/03-CONTEXT.md` — D-08 (schema version bump patterns for additive models; if `PlaceSourceKind.kmzImport` is added it follows the raw-string enum field pattern)

### Tech Stack Constraints
- `CLAUDE.md` §1 Tech/architecture — Swift 6 strict concurrency; `@ModelActor` for background SwiftData writes; `LPMetadataProvider` is async and must not cross actor boundaries with non-Sendable types
- `CLAUDE.md` §Technology Stack §URL Import and Place Extraction — confirmed pipeline: `LPMetadataProvider` → `NLTagger` with `.nameType` → `MKLocalSearch`; Claude API (Haiku, server-side only) for low-confidence fallback is a v2 feature (IMPORT-V2-01), NOT in Phase 4

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `AddPlaceViewModel.checkForDuplicate(coordinate:in:thresholdMeters:)` — pure `nonisolated` function; reuse unchanged for both URL import and KMZ/KML bulk dedup. No changes needed.
- `AddPlaceViewModel.save(name:type:latitude:longitude:)` and `search(query:region:)` — reuse from `ImportConfirmView` by injecting the same `AddPlaceViewModel`.
- `PlaceSearchView` — the re-search flow inside `ImportConfirmView` reuses this existing component directly.
- `ThemeManager` tokens — `ImportConfirmView` and the KMZ/KML bulk review sheet use theme colors/radii/spacing, same as all other sheets.

### Established Patterns (MUST follow)
- **Raw-string enum fields** — any new `@Model` types (e.g., an `ImportQueueItem` if persisted) must follow `typeRaw: String` + computed property pattern.
- **Property-level defaults** on all `@Model` fields — required for CloudKit safety.
- **`@ModelActor` for background writes** — the extraction pipeline runs async; SwiftData inserts on confirmation must happen on the main actor or a `@ModelActor`.
- **`@Observable` + `.environment()` injection** — `ImportQueueManager` (or equivalent) follows `ThemeManager`/`SyncStatusManager` pattern if it becomes a shared state object.
- **Marker not Annotation** — if any import flow shows a mini map preview with a pin, use `Marker` not custom `Annotation`.

### Integration Points
- `TripTracker/App/RootView.swift` — add `.onReceive(NotificationCenter...)` or `scenePhase` observation to detect app foreground, check App Group UserDefaults for pending URLs, and fire the import sheet.
- `TripTracker/App/TripTrackerApp.swift` — the Share Extension must be a new target in the Xcode project with the same App Group identifier; the main app reads from the shared container in `RootView`.
- `TripTracker/Features/Capture/` — `ImportConfirmView.swift` and `KMZImportReviewView.swift` are new files added here alongside the existing capture views.
- New test target files: `TripTrackerTests/ImportTests/` — unit tests for the extraction pipeline, confidence tier classification, KML parser, and category mapping.

</code_context>

<specifics>
## Specific Ideas

- **`ImportConfirmView` layout**: Sheet header shows the source domain (e.g., "tiktok.com") and the URL favicon/thumbnail if `LPMetadataProvider` returns one. Below that: extracted place name (editable label or expanded field per D-13), confidence pill badge, and a small `Map` preview centered on the extracted coordinate. Below the map: PlaceType picker (pre-filled per D-07), source URL display (read-only). Save button at the bottom.
- **App Group container key**: Use a single `UserDefaults(suiteName: "group.lauterstar.TripTracker")` key — e.g., `"pendingImportURLs"` — storing a JSON-encoded `[String]` array (URL strings). Main app drains from the front; Share Extension appends to the back.
- **`ImportConfidence` enum**: Replace `Double` in `ImportedPlaceCandidate`. Cases: `.high`, `.medium`, `.low`. Add a `color: Color` computed property returning theme-appropriate green/amber/orange values. Conform to `Sendable`.
- **KML parser**: Parse the KMZ (zip archive → `doc.kml`) using `XMLParser` (Foundation). Extract `<Placemark>` nodes: `<name>`, `<description>`, `<Point><coordinates>`, and `<styleUrl>` or `<ExtendedData>` for category. No third-party XML library needed.
- **Confidence threshold calibration**: Since `LPMetadataProvider` on TikTok URLs is an open empirical question (noted in STATE.md), build the confidence classification logic as a separate injectable function so the thresholds can be tuned after real-device testing without changing `ImportConfirmView`.

</specifics>

<deferred>
## Deferred Ideas

- **AI-assisted extraction fallback** (Claude Haiku, server-side) for low-confidence URLs — explicitly IMPORT-V2-01 in REQUIREMENTS.md; NOT in Phase 4.
- **Batch TikTok saved video import** — IMPORT-V2-02; requires a backend.
- **Instagram saved posts import** — IMPORT-V2-03.
- **Peek card "Quick Import" action** — user suggested rapid-capture from peek card in a prior session; noted as a future Phase 4 enhancement, not MVP scope.

</deferred>

---

*Phase: 4-Import & Capture*
*Context gathered: 2026-05-29*
