---
status: partial
phase: 03-adventure-tracking
source: [03-VERIFICATION.md]
started: 2026-05-28T13:55:00Z
updated: 2026-05-28T13:55:00Z
---

## Current Test

[awaiting human testing]

## Tests

### 1. Trail seeding on first launch
expected: After the seed fix (TrailSeedLoader.seedIfNeeded called in .task), 74 bundled trails appear in the Trails tab on a fresh simulator install. The list shows trail names with region captions. Empty state ("No trails completed yet") should only appear once the list loads if there are genuinely no trails.

result: [pending]

### 2. Globe polygon rendering across 6 themes
expected: Visited state/country fills appear as teal #00C48C on the globe regardless of active theme preset. Switching themes (Forest → Navy → Sand → Sage → Stone → Dusk) changes accent/surface colors but the teal fill stays constant (D-03).

result: [pending]

### 3. "Show all parks" toggle
expected: Toggling "All parks" in the peek sheet header causes ~400 gray park pins to appear on the globe; toggling off leaves only visited (teal/accent) pins visible (D-05). Requires NPS data to be cached via a live NPS API call first.

result: [pending]

### 4. Live stats recompute
expected: Mark a SavedPlace as visited in the Places/Detail tab. Navigate to the Tracking tab without force-quitting. Confirm the "Places" stat chip count updated immediately without a manual refresh (TRACK-07, Pitfall 6).

result: [pending]

## Summary

total: 4
passed: 0
issues: 0
pending: 4
skipped: 0
blocked: 0

## Gaps
