---
phase: 03-adventure-tracking
plan: "03"
subsystem: app-wiring
tags: [schema-migration, tab-navigation, tracking, placeholder]
dependency_graph:
  requires:
    - 03-01 (SchemaV2 VersionedSchema with four models)
  provides:
    - App container running on SchemaV2 (plan-less migration confirmed)
    - Tracking tab entry in root TabView
    - TrackingView ZStack shell (placeholder, fleshed out in 03-06)
  affects:
    - TripTracker/App/RootView.swift (new Tracking tab)
    - TripTracker/Features/Tracking/TrackingView.swift (new file)
tech_stack:
  added: []
  patterns:
    - Plan-less SchemaV2 ModelContainer (no migrationPlan: argument — already in place from 03-01)
    - ZStack(alignment: .bottom) full-bleed shell matching SavedPlacesMapView structural pattern
    - Theme-only colors in new view (zero hardcoded color literals)
key_files:
  created:
    - TripTracker/Features/Tracking/TrackingView.swift
  modified:
    - TripTracker/App/RootView.swift
decisions:
  - "TripTrackerApp.swift SchemaV2 swap was fully executed in Plan 03-01 — Task 1 is a no-op verify (acceptance criteria confirmed by grep, no file change needed)"
  - "Tracking tab placed between Map and Planner per UI-SPEC §1 surface hierarchy intent"
  - "TrackingView uses ContentUnavailableView for Wave 1 placeholder — clean, system-native, no stub data flowing to UI"
metrics:
  duration_seconds: 420
  completed_date: "2026-05-26"
  tasks_completed: 2
  files_changed: 2
---

# Phase 3 Plan 03: SchemaV2 App Wiring + Tracking Tab Summary

Plan-less SchemaV2 container confirmed in place (done in 03-01); Tracking tab added to root TabView opening a ZStack-shelled TrackingView placeholder built entirely from theme tokens.

## What Was Built

### Task 1: Verify SchemaV2 container swap (no code change needed)

`TripTrackerApp.swift` was already fully updated in Plan 03-01:
- `let schema = Schema(SchemaV2.models)` on line 17
- `ModelContainer(for: SchemaV2.SavedPlace.self)` in test-env fallback
- `ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)` unchanged
- Zero `migrationPlan:` occurrences (grep confirms 0)

All Task 1 acceptance criteria verified by inspection — no commit needed since file was not modified.

### Task 2: Tracking tab + TrackingView placeholder (commit 6bffb85)

**`TripTracker/App/RootView.swift`** — added Tracking tab after Map, before Planner:
```swift
TrackingView()
    .tabItem { Label("Tracking", systemImage: "globe.americas.fill") }
```
`.tint(theme.colors.accent)` and `.environment(\.theme, theme)` unchanged.

**`TripTracker/Features/Tracking/TrackingView.swift`** — new file:
- `struct TrackingView: View` with `@Environment(\.theme) private var theme`
- `ZStack(alignment: .bottom)` body — structural shell for 03-06's TrackingMapView + BottomSheetView layers
- Layer 0: `theme.colors.background.ignoresSafeArea()` — placeholder for full-bleed globe
- Layer 1: `ContentUnavailableView("Adventure Tracking", ...)` — placeholder for BottomSheetView
- `.toolbarVisibility(.hidden, for: .navigationBar)` — matches SavedPlacesMapView (Map tab pattern)
- Zero hardcoded colors or spacing literals — all theme tokens
- `#Preview` injecting `Theme.resolve(preset: .forest, scheme: .light)` — matches SavedPlacesMapView preview pattern

Build result: `xcodebuild build` exits 0 — BUILD SUCCEEDED.

## Deviations from Plan

**[Pre-existing completion] Task 1 — TripTrackerApp.swift already updated in 03-01**

- **Found during:** Pre-execution read of 03-01 SUMMARY.md
- **Issue:** Plan 03-03 Task 1 was written assuming TripTrackerApp.swift still had SchemaV1.models, but 03-01 explicitly made that change as part of its Task 1 (commit 2fb70ce)
- **Action:** Verified all acceptance criteria via grep — no code change was needed or made
- **Impact:** None — the acceptance criteria are fully satisfied; SchemaV2Tests would pass GREEN if the test target compiled (compilation blocked by RED stubs from 03-01 as expected)

## Known Stubs

| Stub | File | Reason |
|------|------|--------|
| `ContentUnavailableView` placeholder body | TrackingView.swift | Wave 1 placeholder — TrackingMapView (full-bleed globe) + BottomSheetView replace this body in Plan 03-06 |

This stub is intentional and does not block the plan's goal (Tracking tab navigable, ZStack shell in place). Plan 03-06 will replace the body with the globe + sheet.

## Threat Surface Scan

No new network endpoints, auth paths, file access patterns, or schema changes at trust boundaries.

- T-03-07 (mitigated): Plan-less container confirmed — `grep -c "migrationPlan" TripTrackerApp.swift` returns 0
- T-03-08 (mitigated): `cloudKitDatabase: .automatic` line confirmed unchanged

## Self-Check: PASSED

Files created/modified:
- TripTracker/Features/Tracking/TrackingView.swift: FOUND (created)
- TripTracker/App/RootView.swift: FOUND (modified, Tracking tab present)

Commits:
- 6bffb85 feat(03-03): add Tracking tab + TrackingView placeholder — FOUND

Build: `xcodebuild build` → BUILD SUCCEEDED confirmed.
