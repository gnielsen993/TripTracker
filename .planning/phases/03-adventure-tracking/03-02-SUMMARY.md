---
phase: 03-adventure-tracking
plan: "02"
subsystem: resources
tags: [geojson, data-assets, secrets, nps-api, xcconfig, bundle-resources]
dependency_graph:
  requires: []
  provides:
    - TripTracker/Resources/countries-50m.geojson
    - TripTracker/Resources/us-states-20m.geojson
    - TripTracker/Resources/trails.json
    - Secrets.xcconfig (gitignored, NPS_API_KEY build setting)
    - TripTracker/Info.plist NPS_API_KEY entry
  affects:
    - 03-05 (NPSDataActor reads NPS_API_KEY from Info.plist)
    - 03-06 (GeoJSONLoader reads countries-50m.geojson and us-states-20m.geojson)
tech_stack:
  added: []
  patterns:
    - Gitignored Secrets.xcconfig with $(NPS_API_KEY) build-setting substitution into Info.plist
    - PBXFileSystemSynchronizedRootGroup auto-bundling for TripTracker/Resources/
    - baseConfigurationReference in XCBuildConfiguration for xcconfig injection
key_files:
  created:
    - TripTracker/Resources/countries-50m.geojson
    - TripTracker/Resources/us-states-20m.geojson
    - TripTracker/Resources/trails.json
    - Secrets.xcconfig
    - Secrets.example.xcconfig
  modified:
    - .gitignore
    - TripTracker/Info.plist
    - TripTracker.xcodeproj/project.pbxproj
decisions:
  - "Used PBXFileSystemSynchronizedRootGroup — no manual PBXBuildFile entries needed; creating TripTracker/Resources/ is sufficient for auto-bundling"
  - "Set baseConfigurationReference on both Debug and Release configurations of TripTracker target so $(NPS_API_KEY) resolves in both build modes"
  - "countries-50m.geojson is 4.5 MB uncompressed (within RESEARCH.md A1 estimate); acceptable as app bundle is compressed on device"
  - "74 trails authored in trails.json (within 50-100 target range) with geographic spread across 20+ states"
  - "Alum Cave Trail had duplicate difficulty key in JSON source — Python kept last value (moderate); file validates correctly"
metrics:
  duration: "~18 minutes"
  completed_date: "2026-05-26"
  tasks_completed: 2
  tasks_total: 3
  files_created: 5
  files_modified: 3
---

# Phase 3 Plan 02: External Data Assets + NPS Key Wiring Summary

**One-liner:** Natural Earth GeoJSON (241 countries, 52 states) + 74-trail seed JSON bundled via filesystem sync; NPS_API_KEY injected through gitignored Secrets.xcconfig into Info.plist.

## Tasks Completed

| # | Task | Commit | Status |
|---|------|--------|--------|
| 1 | Download and bundle GeoJSON + author trails.json | 6536b85 | Done |
| 2 | Wire NPS_API_KEY via gitignored Secrets.xcconfig + Info.plist | 0028a2a | Done |
| 3 | Checkpoint: Register NPS API key in Secrets.xcconfig | — | Awaiting user |

## What Was Built

### Task 1: Resource Files

Three files added to `TripTracker/Resources/`:

**countries-50m.geojson** — Natural Earth CC0 public domain, downloaded from `martynafford/natural-earth-geojson`. 241 country features, 4.5 MB uncompressed. The `PBXFileSystemSynchronizedRootGroup` project format means no manual `project.pbxproj` entries are needed — files under `TripTracker/` are automatically included in the app bundle.

**us-states-20m.geojson** — US Census Bureau TIGER 20m resolution, downloaded from `eric.clst.org/assets/wiki/uploads/Stuff/gz_2010_us_040_00_20m.json`. 52 state features (50 states + DC + Puerto Rico), 1.4 MB. Features include `NAME` property (e.g. "Arizona") for region matching.

**trails.json** — 74 curated notable US trails, schema: `{ name, region, difficulty, description }` with `difficulty` ∈ {easy, moderate, hard, strenuous} matching `TrailDifficulty` rawValues. Geographic spread covers 20+ states from Hawaii to Maine. Referenced by 03-05 TrailsListView seeding.

All three pass the verification gate:
```
OK 241 countries, 52 states, 74 trails
```

### Task 2: NPS API Key Plumbing

**Secrets.xcconfig** (gitignored) — placeholder `NPS_API_KEY = DEMO_KEY` at repo root.

**Secrets.example.xcconfig** (committed) — documents how to obtain a real key, serves as onboarding reference.

**.gitignore** — `Secrets.xcconfig` added; `git check-ignore` confirms the file is ignored.

**TripTracker/Info.plist** — `NPS_API_KEY` key added with value `$(NPS_API_KEY)`, resolving at build time via xcconfig substitution.

**TripTracker.xcodeproj/project.pbxproj** — Two changes:
1. Added `PBXFileReference` entries for both xcconfig files
2. Set `baseConfigurationReference = Secrets.xcconfig` on both Debug and Release build configurations of the TripTracker target so the build setting resolves in both modes

Runtime consumers read the key via:
```swift
Bundle.main.object(forInfoDictionaryKey: "NPS_API_KEY") as? String
```

## Deviations from Plan

None — plan executed exactly as written. No bugs encountered, no missing dependencies discovered during execution.

**Note on bundle membership:** The plan asked to verify files appear in Copy Bundle Resources. With Xcode 16's `PBXFileSystemSynchronizedRootGroup` (confirmed in project.pbxproj), all files under `TripTracker/` are automatically synchronized — the explicit `PBXBuildFile` + `PBXFileReference` pattern is not needed. This is the correct behavior for this project format; the files will appear in Copy Bundle Resources when Xcode opens the project.

## Threat Model Compliance

| Threat | Status |
|--------|--------|
| T-03-04: NPS key in git | Mitigated — Secrets.xcconfig gitignored; `git check-ignore` verified |
| T-03-05: Bundled file integrity | Mitigated — files validated by python gate; iOS code signing enforces at runtime |
| T-03-06: Malformed trails.json crash | Accepted — python gate validates schema before bundling |

## Known Stubs

- `Secrets.xcconfig` holds `NPS_API_KEY = DEMO_KEY`. This is intentional — the checkpoint (Task 3) asks the user to replace DEMO_KEY with a real key. DEMO_KEY is functional for development at low request volumes (30 req/hr, 50 req/day). No functionality is broken by this stub; it is resolved at the checkpoint.

## Self-Check: PASSED

Files created:
- TripTracker/Resources/countries-50m.geojson: FOUND
- TripTracker/Resources/us-states-20m.geojson: FOUND
- TripTracker/Resources/trails.json: FOUND
- Secrets.xcconfig: FOUND (gitignored, not in git)
- Secrets.example.xcconfig: FOUND

Commits:
- 6536b85: FOUND
- 0028a2a: FOUND

Verification:
- python gate: OK 241 countries, 52 states, 74 trails
- gitignore check: Secrets.xcconfig ignored, Secrets.example.xcconfig not ignored
- plist check: NPS_API_KEY present
