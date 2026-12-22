# TripTracker

> Save places. Build adventures. Remember trips.

TripTracker is a personal adventure database and trip planner for iOS. You save
places you discover — primarily from TikTok, but also Instagram, Google Maps,
and anywhere else — onto a geographic map organized by region. When you plan a
trip to a specific area, you instantly see only your saved places there instead
of scrolling past your entire bucket list. As you visit places, TripTracker
builds a visual record of where you've been: a visited map, state/country fill,
national parks and trails completed, and personal adventure stats.

---

## Overview

- **Platform:** iOS 26.2+, SwiftUI, Swift 6 (strict concurrency)
- **Persistence:** SwiftData (local, versioned schema) + CloudKit private database sync
- **Identity:** Sign in with Apple
- **Maps:** MapKit for SwiftUI (pins, clustering, region browsing, boundary fills)
- **Bundle ID:** `lauterstar.TripTracker` · **Version:** 1.0
- **Design:** Local app-owned theme system (no external design-kit dependency)

**Core value:** When you're planning a trip to a specific region, instantly see
only your saved places there — not your entire bucket list mixed together.

---

## Product

TripTracker is a **social hybrid**, not a generic AI itinerary chatbot. The
saved-place database is the durable asset; AI is a helper layer, not the product.

- **Free to collect** — capturing places and the basic map/list are always free.
- **Paid to optimize** — AI import, route optimization, feasibility checks, trip
  export, and group planning are where paid value lives.

### Who it's for

Travelers who hoard places faster than they can visit them, and want their saved
list to become an actual plan when they finally go somewhere.

---

## Key Features

### 1. Fast capture
Save a place in seconds — manual entry via `MKLocalSearch`, or import from a
shared link. A dedicated **Share Extension** accepts URLs from TikTok/Instagram/
etc. and hands them to the main app for extraction (`URLExtractionService`,
on-device place-name resolution, `KMZParser` for map imports).

### 2. Region-aware browsing
Saved places are organized geographically. Filtering to a region
(`RegionResolver`, `CanonicalRegion`, `FilterState`) shows only the pins that
matter for the trip you're planning. Large pin sets stay smooth via grid
clustering (`ClusterEngine` / `MapClusterEngine`) and system-drawn `Marker`s.

### 3. Adventure tracking
A separate full-screen tracking map records where you've been — visited pins,
state/country boundary fills (MapKit `MapPolygon`), and checklists for national
parks (`NPSDataActor`) and trails (`TrailSeedLoader`).

### 4. Trip planning
Turn saved places into realistic plans — day-by-day itineraries with routing
(`RoutingService`, `MKDirections`), feasibility checks (`FeasibilityEngine`),
and plan generation (`PlannerEngine` / `DefaultPlannerEngine`). Trips export via
`MapExportService`.

### 5. Sync & backup
User-owned data (saved places, plans, completion records, settings) syncs across
devices through the CloudKit **private** database (`SyncStatusManager`). Local
backup/restore lives under `Services/Backup`. Public/reference data stays
cloud-backed, not broadly persisted on device.

---

## Technical Architecture

### Stack

| Layer | Choice |
|-------|--------|
| UI | SwiftUI (iOS 26.2 floor, Liquid Glass) |
| Language | Swift 6, `SWIFT_STRICT_CONCURRENCY = complete` |
| Local data | SwiftData (`@Model`, `@Query`, `#Predicate`), versioned schema |
| Sync | CloudKit private DB (`ModelConfiguration(cloudKitDatabase: .automatic)`) |
| Auth | Sign in with Apple (`ASAuthorizationAppleIDProvider`) |
| Maps | MapKit for SwiftUI |
| Theme | Local `Theme/` module (tokens, presets, `ThemeManager`) |

Full stack rationale and confidence levels live in
[`.planning/research/STACK.md`](.planning/research/STACK.md).

### Pattern

Lightweight **MVVM**, offline-first. Feature logic stays close to the feature;
shared code is promoted only when it has two real consumers. External APIs
(geocoding, NPS, AI) sit behind swappable service wrappers. Background writes go
through `@ModelActor` actors (`ImportBatchActor`, `TripPlanActor`, `NPSDataActor`).

### Codebase structure

```text
TripTracker/
  App/          App entry, root wiring
  Core/         Cross-feature engines: clustering, feasibility, filter + sync state
  Models/       SwiftData @Model types + versioned schema (SchemaV1…V4), enums
  Services/     Import, routing, planning, backup, export, NPS/trail data
  Features/
    Capture/    Save + import flow
    Map/        Saved-place pin map
    Places/     Place detail, lists, filters
    Planner/    Trip builder + itinerary
    Tracking/   Visited/completed record + fill maps
    Settings/   Privacy, sync, export/import, theme, about
  Shared/       Reusable views/helpers
  Theme/        Tokens, presets, ThemeManager, picker
  Debug/        Debug-only tooling
  Resources/    Assets, seed data

TripTrackerShareExtension/   URL-capture share sheet target (thin trigger)
TripTrackerTests/            Unit suites (per feature) + Mocks
TripTrackerUITests/          UI + launch tests
```

### Data models

Domain models live under a **versioned schema** (`SchemaV1`…`SchemaV4`) to keep
CloudKit-synced field names stable across migrations:

- **`SavedPlace`** — name, coordinates, region, type, source, notes, priority,
  saved date, visited/completed status.
- **`TripPlan`** — title, dates/duration, constraints, selected places, route
  summary, itinerary days.
- **`ItineraryItem`** — place/activity, day, time window, duration, travel time.
- **`CompletionRecord`** — visited date, rating, notes, photo reference, trip.

Schema changes are **additive and versioned** — never rename or repurpose a field
that has reached a synced device. See the migration playbook in project memory.

---

## Privacy & Data

- Location history, saved places, trip dates, photos, and notes are treated as
  **private user data**.
- Location permission is requested only where there's obvious user value (nearby
  mode, local planning) — no always-on location.
- Personal place data is **never** uploaded to AI services without an explicit
  product decision and user-facing disclosure.
- No API keys or secrets are committed. Local secrets go in `Secrets.xcconfig`
  (gitignored); see `Secrets.example.xcconfig` for the template.
- Each target ships a `PrivacyInfo.xcprivacy` manifest.

---

## Build & Run

**Requirements:** Xcode 16+ (project object version 77), iOS 26.2 SDK.

```bash
# Open the project
open TripTracker.xcodeproj

# Configure secrets (first run)
cp Secrets.example.xcconfig Secrets.xcconfig
# then fill in NPS_API_KEY (defaults to DEMO_KEY for dev)

# Build / test from CLI
xcodebuild -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build
xcodebuild -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test
```

The shared `TripTracker` scheme is committed under
`TripTracker.xcodeproj/xcshareddata/xcschemes/` (build/test/run/profile/archive,
with unit + UI tests wired into the test action).

---

## Testing

TDD — tests are written as features are built. Unit suites live in
`TripTrackerTests/` (one per feature: Backup, CoreSaveLoop, Foundation, Import,
Navigation, Places, Planner, RegionBrowser, Tracking) with a shared `Mocks/`
layer. Coverage targets pure logic (planning, clustering, filtering, import
parsing, feasibility), SwiftData round-trips, and export/import JSON round-trips
(`schemaVersion`-guarded). Service wrappers are mockable; unit tests never call
live external APIs.

---

## Working in this repo

| Question | Source |
|----------|--------|
| Working rules / project constitution | [`CLAUDE.md`](CLAUDE.md) (`AGENTS.md` is a symlink to it) |
| Planning, roadmap, phase history | [`.planning/`](.planning/) (GSD workflow) |
| Release notes | [`docs/releases/`](docs/releases/) |
| App Store / launch checklist | [`docs/APP-REVIEW-CHECKLIST.md`](docs/APP-REVIEW-CHECKLIST.md), [`docs/LAUNCH-RUNBOOK.md`](docs/LAUNCH-RUNBOOK.md) |
| Superseded early planning docs | [`docs/archive/`](docs/archive/) |
| CLAUDE.md regeneration recovery | [`docs/CLAUDE-MD-MAINTENANCE.md`](docs/CLAUDE-MD-MAINTENANCE.md) |

---

## Status

**v1.0 milestone complete** (9 phases: foundation → core save loop → adventure
tracking → import/capture → trip planning → pre-launch polish → navigation/IA →
UX repair → region experience & premium polish). See `.planning/RETROSPECTIVE.md`
and `.planning/milestones/` for the shipped scope.

---

## License

Private / internal project. Not currently licensed for external use.
