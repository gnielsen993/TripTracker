# Research Summary — TripTracker

## Executive Summary

TripTracker is a personal adventure database with a geographic filter as its core interaction — not a chatbot, not a social feed — sitting in clear white space between Google Maps, AllTrails, and Been. The stack is fully Apple-native (SwiftUI + Swift 6 + SwiftData + CloudKit private database) with one deliberate exception: a minimal server function proxying the Claude API for AI place extraction, the single case where CloudKit-only breaks down. The highest-severity risk is SwiftData + CloudKit schema lock-in, which makes `VersionedSchema` wrapping mandatory before the first TestFlight build — everything downstream depends on this being correct from day one.

---

## Recommended Stack

| Layer | Choice | Rationale |
|-------|--------|-----------|
| UI | SwiftUI + Swift 6.2 | Project commitment; Swift 6.2 `@MainActor` default isolation confirmed at WWDC25 |
| Local persistence | SwiftData with `VersionedSchema` | Required for CloudKit sync; schema must be versioned from Phase 1 |
| Cloud sync | CloudKit private DB via `ModelConfiguration(cloudKitDatabase: .automatic)` | One-line setup for single-user; conflict resolution is last-writer-wins (appropriate for personal data) |
| Auth | Sign in with Apple | Apple ecosystem, no backend needed for identity |
| Map | MapKit for SwiftUI (`Map`, `Marker`, `MapPolygon`, `onMapCameraChange`) | Fully verified across WWDC23/24/25; covers pins, overlays, region filtering |
| Pin clustering | Software grid-bucket clustering | SwiftUI Map has no native clustering; UIViewRepresentable + `clusteringIdentifier` as fallback |
| Geocoding | `MKGeocodingRequest` / `MKReverseGeocodingRequest` (iOS 26) | Replaces deprecated `CLGeocoder`; confirmed at WWDC25 |
| State/country fill maps | Bundle GeoJSON (Natural Earth + Census TIGER) + `MKGeoJSONDecoder` + `MapPolygon` | No third-party SDK; fully on-device; free |
| National parks data | NPS Developer API (`developer.nps.gov`) | Free public API; cache locally as reference data |
| TikTok import (free tier) | Share Extension → `LPMetadataProvider` → `NLTagger` (.nameTypePlace) → `MKLocalSearch` | On-device; no backend required for basic extraction |
| TikTok import (AI tier) | Thin server function (Cloudflare Worker or Lambda) → Claude Haiku | Only external infrastructure needed; isolated to import service |
| Background processing | `@ModelActor` actors with own `ModelContext` | Swift 6 requirement; never touch main `ModelContext` from background |
| Service layer | `Sendable` protocols (`PlaceLookupService`, `ImportService`, `PlannerEngine`) | Enables mocking for TDD; swappable at phase boundaries |

---

## Table Stakes vs Differentiators

### Table Stakes (must have or users stay on Google Maps)
- Manual save a place with name, coordinates, type, notes, priority
- Map view of all saved pins
- List view with filters (type, priority, visited/unvisited)
- Place detail screen — view and edit all fields
- Visited status per place
- iCloud sync across user's devices
- Share sheet capture (at minimum, paste a URL)
- Source URL storage per place
- Basic place types (hike, food, viewpoint, pull-off, activity, lodging)
- Edit and delete saved places
- Empty states and onboarding

### Differentiators (clear white space)
- **Geographic filter** — zoom/select a region, see only those pins. This is the product's core value; Google Maps cannot do this from saved places. Ships v1.
- **Visited vs want-to-go visual distinction** — same map, two pin states. Ships v1.
- **Adventure tracking as a hero screen** — full-screen Flighty-style fill map (state/country), national parks grid, stats. Not a small dashboard. Ships early per user decision.
- **Duplicate detection** — proximity signal at save time. "You may already have this saved." Ships with capture.
- **TikTok URL → extracted place** — share sheet import with confidence scoring + user confirmation. No other personal map app does this.
- **Feasibility engine** — "This trip has 6 hours of driving on day 2." Pushes back with blunt honesty.

### Anti-Features (deliberately not building)
- Open-ended AI chatbot interface
- Generic "top 10 in Paris" recommendations
- Subscription paywall on basic saving
- Social feed or follower system
- Booking / affiliate integrations
- Always-on background location tracking

---

## Critical Pitfalls — Phase Assignment

| Pitfall | Severity | Phase | Prevention |
|---------|----------|-------|------------|
| SwiftData + CloudKit schema lock-in | CRITICAL | Phase 1 | Add `VersionedSchema` wrapping before any TestFlight distribution; field names are permanent once synced |
| Swift 6 concurrency violations in SwiftData | HIGH | Phase 1 | Enable `SWIFT_STRICT_CONCURRENCY = complete` from day one; use `@ModelActor` for all background contexts |
| MapKit `Annotation` (SwiftUI view) performance at 500+ pins | HIGH | Phase 2 | Use `Marker` (system-drawn) for all pins; reserve `Annotation` for selected/highlighted state only |
| CloudKit Dev vs Prod container promotion | HIGH | Pre-launch | Records do not transfer; this is a manual pre-launch gate — add to Definition of Done for Phase 6 |
| TikTok import brittleness (no official API) | MEDIUM | Phase 4 | Multi-layer fallback pipeline; user confirmation flow is the safety net; empirical test with real TikTok URLs before shipping |
| AI place hallucination (wrong coordinates, wrong city) | MEDIUM | Phase 4 | Confidence scoring + mandatory user confirmation before saving; geocoding via MapKit APIs not LLM output |
| `deleteRule: .deny` incompatible with CloudKit | MEDIUM | Phase 1 | Use `.cascade` or `.nullify`; CloudKit cannot honor `.deny` across devices |
| App Review — Share Extension heavyweight processing | MEDIUM | Phase 4 | Extension is thin trigger only (writes URL to App Group UserDefaults); all heavy work in main app |
| CloudKit account state changes (user signs out of iCloud) | MEDIUM | Phase 2 | Observe `CKAccountChanged`; degrade gracefully to local-only; no data loss |
| Scope creep into social features | LOW/ongoing | All | Social hybrid is in scope but deferred; every social feature must clear the "does this serve the personal database first?" test |

---

## Architecture Component Order

Based on dependencies:

```
1. VersionedSchema + @ModelActor + strict concurrency (Phase 1)
      ↓
2. SavedPlace CRUD + service protocols + mock layer (Phase 1)
      ↓
3. Places list/detail — proves SwiftData insert/read before MapKit (Phase 2)
      ↓
4. Map view — regional filter, pin states, geographic interaction (Phase 2)
      ↓
5. Adventure tracking — TrackingMapView separate from pin map; fill polygons; stats (Phase 3)
      ↓
6. Share Extension + import pipeline — thin extension trigger; main app does AI extraction (Phase 4)
      ↓
7. Trip planner — deterministic day planner first; AI-backed as paid tier (Phase 5)
      ↓
8. CloudKit Prod promotion + pre-launch polish (Phase 6)
```

**TrackingMapView is always separate from the pin MapView** — never composite polygon fills onto the places map. Two distinct full-screen views.

**Share Extension is built after the import pipeline** — build and test the full extraction flow in the main app first, then wrap it in the extension target.

---

## Design Direction (from UiInspo/)

- **Full-bleed hero + bottom sheet** (AllTrails pattern): Map fills the screen; filter chips scroll horizontally on top; results peek up in a bottom sheet. This is the primary UI pattern.
- **Globe/fill map as emotional hero** (Flighty pattern): Adventure tracking is a full-screen dramatic view, not a dashboard widget. The "wow" moment is seeing your visited countries lit up.
- **Dark, premium, confident** (Tesla pattern): Stone/Dusk/Navy palettes. UI doesn't over-explain. Data is clean.
- **Minimal floating controls**: Location button, layers toggle, filter pill — nothing more floating on the map.

---

## Open Questions (phase-specific research flags)

| Question | Phase | How to resolve |
|----------|-------|----------------|
| Does iOS 26 beta add SwiftUI Map native clustering? | 2 | Check iOS 26 SDK release notes at implementation time |
| Does TikTok serve useful Open Graph data to `LPMetadataProvider`? | 4 | Empirical test with real TikTok URLs on device — cannot resolve from docs |
| Current Claude API model IDs for Haiku (import) and Sonnet (planning)? | 4–5 | Check `docs.anthropic.com/en/docs/about-claude/models` at implementation time |
| NPS API rate limits without a key? | 3 | Test before building the parks feature |
| CloudKit + SwiftData conflict resolution behavior on concurrent edits? | 2 | Define strategy; validate with two-device test before shipping sync |
| GeoToolbox `PlaceDescriptor` API stability in iOS 26 beta? | 2 | Verify against final iOS 26 SDK before using |

---

*Generated: 2026-05-23 from STACK.md, FEATURES.md, ARCHITECTURE.md, PITFALLS.md*
