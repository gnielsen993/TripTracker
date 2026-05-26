---
phase: 3
slug: adventure-tracking
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-05-25
---

# Phase 3 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Swift Testing (`@Suite`, `@Test`, `#expect`) — already in use in TripTrackerTests |
| **Config file** | None — Xcode automatically detects Swift Testing |
| **Quick run command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro' -only-testing TripTrackerTests/TrackingTests` |
| **Full suite command** | `xcodebuild test -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 16 Pro'` |
| **Estimated runtime** | ~90 seconds (quick: ~15s) |

---

## Sampling Rate

- **After every task commit:** Run `xcodebuild test ... -only-testing TripTrackerTests/TrackingTests`
- **After every plan wave:** Run full suite
- **Before `/gsd:verify-work`:** Full suite must be green
- **Max feedback latency:** 90 seconds

---

## Per-Task Verification Map

| Task ID | Req | Behavior | Test Type | Automated Command | File | Status |
|---------|-----|----------|-----------|-------------------|------|--------|
| Wave 0 | TRACK-01 | `SavedPlace.status` → `.visited`, `visitedAt` set | Unit | Quick run | ❌ `TrackingTests/MarkVisitedTests.swift` | ⬜ pending |
| Wave 0 | TRACK-01 | Un-mark clears `visitedAt`, resets status → `.saved` | Unit | Quick run | ❌ Wave 0 | ⬜ pending |
| Wave 0 | TRACK-04 | GeoJSON decode → non-empty polygon array from bundled file | Integration | Quick run | ❌ `TrackingTests/GeoJSONLoaderTests.swift` | ⬜ pending |
| Wave 0 | TRACK-05 | NPS API JSON mock → `NationalPark` model round trip | Unit | Quick run | ❌ `TrackingTests/NPSParserTests.swift` | ⬜ pending |
| Wave 0 | TRACK-05 | `@ModelActor` write inserts `NationalPark` into in-memory container | Integration | Quick run | ❌ Wave 0 | ⬜ pending |
| Wave 0 | TRACK-06 | Bundled trails JSON decodes to `Trail @Model` records | Unit | Quick run | ❌ Wave 0 | ⬜ pending |
| Wave 0 | TRACK-07 | `computeStats` returns correct visited count, state count, country count | Unit | Quick run | ❌ `TrackingTests/StatsComputationTests.swift` | ⬜ pending |
| Wave 0 | TRACK-07 | Stats update after mark-visited action | Unit | Quick run | ❌ Wave 0 | ⬜ pending |
| Wave 0 | TRACK-08 | SchemaV2 `ModelContainer` initializes without `migrationPlan:` | Integration | Quick run | ❌ `TrackingTests/SchemaV2Tests.swift` | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `TripTrackerTests/TrackingTests/MarkVisitedTests.swift` — TRACK-01 mark and un-mark
- [ ] `TripTrackerTests/TrackingTests/GeoJSONLoaderTests.swift` — TRACK-04 decode pipeline
- [ ] `TripTrackerTests/TrackingTests/NPSParserTests.swift` — TRACK-05 API parse + @ModelActor write
- [ ] `TripTrackerTests/TrackingTests/StatsComputationTests.swift` — TRACK-07 stat counts
- [ ] `TripTrackerTests/TrackingTests/SchemaV2Tests.swift` — TRACK-08 V2 ModelContainer init
- [ ] `TripTrackerTests/Mocks/MockNPSService.swift` — mockable NPSService protocol
- [ ] Resource tasks: download `countries-50m.geojson`, `us-states-20m.geojson`, create `trails.json`, register NPS API key + `Secrets.xcconfig`

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Globe fill map renders visited states/countries as teal polygons | TRACK-03 | Visual rendering, no automated assertion | Launch app, mark a place visited, open Tracking tab, confirm polygon fill appears on globe |
| Places pin map not composited onto TrackingMapView | TRACK-08 | Structural separation — no automated assertion beyond code review | Open Tracking tab; confirm no SavedPlace pins appear on globe; open Map tab; confirm pins appear |
| Globe is fully interactive (pan/rotate/zoom) | D-02 | UIKit gesture, no automated test | Launch Tracking tab, pan/rotate/pinch globe |
| "Show all parks" toggle reveals unvisited park pins | D-05, TRACK-05 | UIKit annotation rendering | Toggle in bottom sheet header, verify all ~400 park pins appear |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 90s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
