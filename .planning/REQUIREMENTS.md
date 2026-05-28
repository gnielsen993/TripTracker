# Requirements: TripTracker

**Defined:** 2026-05-23
**Core Value:** When you're planning a trip to a specific region, instantly see only your saved places there — not your entire bucket list mixed together.

## v1 Requirements

### Foundation (Schema, Sync, Auth)

- [ ] **FOUND-01**: App data model is wrapped in `VersionedSchema` before any CloudKit sync reaches a real device
- [ ] **FOUND-02**: User can sign in with Apple; app stores identity via CloudKit private database
- [ ] **FOUND-03**: User's saved places, plans, and tracking data sync across their Apple devices via CloudKit
- [ ] **FOUND-04**: App degrades gracefully to local-only if user is not signed in to iCloud
- [ ] **FOUND-05**: All service dependencies (`PlaceLookupService`, `ImportService`, `PlannerEngine`) are mockable protocols for TDD

### Place Collection

- [x] **PLACE-01**: User can manually save a place with name, coordinates, type, notes, and priority
- [x] **PLACE-02**: User can assign a place type: hike, food/restaurant, viewpoint, pull-off, activity, lodging, city/region
- [x] **PLACE-03**: User can set priority on a place: must-see, high, medium, low
- [x] **PLACE-04**: User can add a source URL to a saved place (TikTok, Instagram, Google Maps, website, etc.)
- [x] **PLACE-05**: User can edit any field of a saved place after capture
- [x] **PLACE-06**: User can delete a saved place
- [x] **PLACE-07**: App signals a potential duplicate when saving a place near an existing pin (within ~500m)

### Map & Browsing

- [x] **MAP-01**: User sees all saved places as pins on a full-bleed map view
- [x] **MAP-02**: User can filter the map by region — zooming or selecting an area shows only those pins
- [x] **MAP-03**: User can filter by place type via horizontal scrollable chips on the map
- [x] **MAP-04**: User can filter by priority and visited/unvisited status
- [x] **MAP-05**: Want-to-go and visited pins are visually distinct (color, fill, or icon)
- [x] **MAP-06**: User can tap a pin to see a peek card; tap the card to open place detail
- [x] **MAP-07**: User can view saved places as a list with the same active filters as the map
- [x] **MAP-08**: App uses `Marker` (system-drawn) not custom SwiftUI `Annotation` for pins — ensures performance at 500+ places

### Adventure Tracking

- [x] **TRACK-01**: User can mark a saved place as visited (records a date)
- [x] **TRACK-02**: Visited places render with a distinct visual state on the main map
- [x] **TRACK-03**: User sees a full-screen fill map of states/countries they've visited (Flighty-style hero screen)
- [x] **TRACK-04**: State and country polygons are rendered from bundled GeoJSON (Natural Earth + Census TIGER) via `MapPolygon` — no third-party SDK
- [x] **TRACK-05**: User can browse national parks and mark parks as visited
- [x] **TRACK-06**: User can browse and mark hikes/trails as completed
- [x] **TRACK-07**: User sees personal adventure stats: places visited, states, countries, parks, trails
- [x] **TRACK-08**: Tracking fill map is a separate full-screen view from the places pin map — never composited together

### Import & Capture

- [ ] **IMPORT-01**: User can share a TikTok, Instagram, or website URL to TripTracker via the iOS share sheet
- [ ] **IMPORT-02**: App extracts a likely place name and coordinates from the shared URL (via `LPMetadataProvider` → `NLTagger` → `MKLocalSearch` on-device pipeline)
- [ ] **IMPORT-03**: App displays confidence level for each extracted location (high / medium / low)
- [ ] **IMPORT-04**: User confirms or corrects the extracted place before it is saved — app never silently saves a wrong location
- [ ] **IMPORT-05**: Share Extension is a thin trigger only — writes URL to App Group shared container; all heavy processing happens in the main app
- [ ] **IMPORT-06**: User can import saved places from a Google Maps KMZ or KML file export
- [ ] **IMPORT-07**: App detects potential duplicates during import and surfaces them before saving

### Trip Planning

- [ ] **PLAN-01**: User can generate a day trip from saved places near a starting point ("what can I hit today from here?")
- [ ] **PLAN-02**: User can build a multi-day trip from saved places in a chosen region — selects start location, number of days, and must-include pins
- [ ] **PLAN-03**: App flags feasibility issues: too much driving per day, overpacked stops, backtracking
- [ ] **PLAN-04**: User can manually add, remove, or reorder stops in a built trip
- [ ] **PLAN-05**: User can export a trip as a route to Apple Maps or Google Maps (destinations list / driving directions)
- [ ] **PLAN-06**: User can mark a trip as completed; visited places in the trip update their visited status

### Settings & Privacy

- [x] **SETT-01**: User can choose app theme preset (Forest, Navy, Sand, Sage, Stone, Dusk) and light/dark/system mode
- [ ] **SETT-02**: User can export all saved places as JSON (with `schemaVersion`)
- [ ] **SETT-03**: User can import saved places from a TripTracker JSON backup
- [x] **SETT-04**: App explains location permission clearly before requesting — "used for nearby places and local trip planning"
- [x] **SETT-05**: App does not request always-on background location

---

## v2 Requirements

### Enhanced Import
- **IMPORT-V2-01**: AI-assisted import for ambiguous URLs — thin server function (Claude Haiku) for richer extraction when on-device pipeline has low confidence
- **IMPORT-V2-02**: Batch import from TikTok saved video list (requires backend)
- **IMPORT-V2-03**: Instagram saved posts import

### Enhanced Planning
- **PLAN-V2-01**: AI-backed route optimization with structured refinement buttons (less driving, add more food, cheaper, etc.)
- **PLAN-V2-02**: Budget-aware planning (cost-level per stop, total estimate)
- **PLAN-V2-03**: Seasonal and weather-aware planning
- **PLAN-V2-04**: Trip templates (save a trip structure for reuse)
- **PLAN-V2-05**: PDF / printable trip packet export

### Social & Sharing
- **SOCL-01**: User can share a saved place or trip via a link
- **SOCL-02**: Group trip board — invite others to add pins and vote
- **SOCL-03**: Shared/collaborative trip planning

### Enhanced Tracking
- **TRACK-V2-01**: Roads and scenic routes traveled (polyline tracking)
- **TRACK-V2-02**: Achievement system and completion levels
- **TRACK-V2-03**: Trip-based auto-tracking (places visited on a trip auto-update)

### Monetization
- **MON-01**: Free tier limits and paid tier unlock (AI import, advanced planning, export, group)
- **MON-02**: One-off trip agent pack (per-trip purchase)
- **MON-03**: Annual subscription tiers (Plus, Pro)

---

## Out of Scope

| Feature | Reason |
|---------|--------|
| Open-ended AI chatbot interface | Destroys product identity; competes with ChatGPT at a disadvantage |
| Generic "top 10 in Paris" recommendations | Value must come from user's own saved places, not generic suggestions |
| Subscription paywall on basic saving | "Free to collect" is a core product principle — paywall kills adoption |
| Public social feed / follower system | Social hybrid is in scope later but a full social network is out of scope |
| Booking / affiliate integrations | Earn trust as planning tool first; affiliate recommendations damage trust |
| Always-on background location tracking | Privacy risk, App Store review risk, not needed for any core feature |
| First-party backend (non-AI use cases) | CloudKit handles all user-owned data; backend only for server-side AI calls |

---

## Traceability

| Requirement | Phase | Status |
|-------------|-------|--------|
| FOUND-01 | Phase 1 | Pending |
| FOUND-02 | Phase 1 | Pending |
| FOUND-03 | Phase 1 | Pending |
| FOUND-04 | Phase 1 | Pending |
| FOUND-05 | Phase 1 | Pending |
| PLACE-01 | Phase 2 | Complete |
| PLACE-02 | Phase 2 | Complete |
| PLACE-03 | Phase 2 | Complete |
| PLACE-04 | Phase 2 | Complete |
| PLACE-05 | Phase 2 | Complete |
| PLACE-06 | Phase 2 | Complete |
| PLACE-07 | Phase 2 | Complete |
| MAP-01 | Phase 2 | Complete |
| MAP-02 | Phase 2 | Complete |
| MAP-03 | Phase 2 | Complete |
| MAP-04 | Phase 2 | Complete |
| MAP-05 | Phase 2 | Complete |
| MAP-06 | Phase 2 | Complete |
| MAP-07 | Phase 2 | Complete |
| MAP-08 | Phase 2 | Complete |
| SETT-01 | Phase 2 | Complete |
| SETT-04 | Phase 2 | Complete |
| SETT-05 | Phase 2 | Complete |
| TRACK-01 | Phase 3 | Complete |
| TRACK-02 | Phase 3 | Complete |
| TRACK-03 | Phase 3 | Complete |
| TRACK-04 | Phase 3 | Complete |
| TRACK-05 | Phase 3 | Complete |
| TRACK-06 | Phase 3 | Complete |
| TRACK-07 | Phase 3 | Complete |
| TRACK-08 | Phase 3 | Complete |
| IMPORT-01 | Phase 4 | Pending |
| IMPORT-02 | Phase 4 | Pending |
| IMPORT-03 | Phase 4 | Pending |
| IMPORT-04 | Phase 4 | Pending |
| IMPORT-05 | Phase 4 | Pending |
| IMPORT-06 | Phase 4 | Pending |
| IMPORT-07 | Phase 4 | Pending |
| PLAN-01 | Phase 5 | Pending |
| PLAN-02 | Phase 5 | Pending |
| PLAN-03 | Phase 5 | Pending |
| PLAN-04 | Phase 5 | Pending |
| PLAN-05 | Phase 5 | Pending |
| PLAN-06 | Phase 5 | Pending |
| SETT-02 | Phase 6 | Pending |
| SETT-03 | Phase 6 | Pending |

**Coverage:**
- v1 requirements: 46 total
- Mapped to phases: 46
- Unmapped: 0 ✓

**Note:** Original traceability section listed 43 requirements; the correct count is 46 (FOUND: 5, PLACE: 7, MAP: 8, TRACK: 8, IMPORT: 7, PLAN: 6, SETT: 5).

---
*Requirements defined: 2026-05-23*
*Last updated: 2026-05-23 — traceability populated after roadmap creation*
