---
status: passed
phase: 08-ux-repair
source: [08-VERIFICATION.md]
started: 2026-07-05T18:05:00Z
updated: 2026-07-05T19:00:00Z
---

## Current Test

complete — all items approved by user 2026-07-05

## Tests

### 1. Core loop end-to-end
expected: Fresh install → save Zion via search → pill is a compact horizontal capsule (no slab), center pin tappable → peek card opens PlaceDetailView → list row opens PlaceDetailView → mark visited → Passport States increments and the Utah polygon fills on the globe
result: passed (user approved)

### 2. Passport sheet slow drag
expected: A slow deliberate upward drag anywhere on the peek header expands the sheet from peek to full (no snap-back; hit target much wider than the old 36×4pt handle)
result: passed (user approved)

### 3. Peek stat-chip labels unclipped
expected: "Places / States / Parks" labels below the count numbers are fully readable above the iOS 26 floating tab bar in peek state
result: passed (user approved)

### 4. Globe re-frames on Passport tab entry
expected: Pan globe to an empty area (e.g. Antarctica), switch to Map tab, return to Passport — globe re-centers on visited content (or continental US default)
result: passed (user approved)

### 5. Sync banner placement + dark mode + dismiss
expected: With theme Dark/Dusk, banner never covers navigation titles/back buttons on Map, Places, PlaceDetailView, Planner, Settings; legible in dark mode; "x" dismisses for the session
result: passed (user approved)

### 6. Trip-type chooser presentation
expected: Tapping "+" in Planner toolbar (and empty-state "Plan a Trip" CTA) slides a bottom action sheet up with Day Trip / Multi-Day / Cancel
result: passed (user approved)

### 7. Multi-Day region selection
expected: Typing a location then tapping a suggestion closes the suggestion list and it STAYS closed (also: must-include list is filterable and name-sorted)
result: passed (user approved)

### 8. Manual Dark mode map tiles
expected: System Light + app theme Dark/Dusk → Map tab renders dark tiles (WR-06 fix explicitly flagged as needing on-device confirmation)
result: passed (user approved)

### 9. Seed button feedback (DEBUG)
expected: "Seed 500 Test Places" greys out with spinner + "Seeding…", then shows "Seeded 500 places (N total)"
result: passed (user approved)

## Summary

total: 9
passed: 9
issues: 0
pending: 0
skipped: 0
blocked: 0

## Gaps
