---
status: partial
phase: 05-trip-planning
source: [05-VERIFICATION.md]
started: 2026-06-19T00:00:00Z
updated: 2026-06-19T00:00:00Z
---

## Current Test

[awaiting human testing]

## Tests

### 1. Day-Trip End-to-End Flow
expected: Planner tab → Plan a Trip → Day Trip → search location → set radius → Generate Day Trip shows a 4–5 stop ordered itinerary with ~drive-time pills that refine to non-~ values; Save Trip persists and the trip appears as a card in the Planner list.
result: [pending]

### 2. Multi-Day Drag-Reorder and Swipe-Delete
expected: Multi-day draft, tap Edit, drag a stop within day 2 — only that day reorders and drive pills recalculate; swipe-delete a stop from day 2 — removed from day 2 only, feasibility banner updates; single-day drafts still reorder/delete as before.
result: [pending]

### 3. Per-Day Feasibility Banner Accuracy
expected: Multi-day draft where each day is under 6h driving shows no excessive-driving banner; a same-day trip at 7h+ shows exactly one banner; a genuine within-day backtrack shows a backtracking banner.
result: [pending]

### 4. Multi-Day Draft Day Sections and Label Editing
expected: Multi-Day setup → Build Multi-Day Trip → day sections appear with auto-labels like "Day 2 — Moab area"; tapping a day label allows inline editing.
result: [pending]

### 5. Export to Apple Maps
expected: Export Route → Open in Apple Maps opens Maps with all stops loaded as a multi-stop route. (Watch for unnamed waypoints — items built with address:nil, WR per review.)
result: [pending]

### 6. Export to Google Maps (Over-Cap Behavior)
expected: Export Route → Open in Google Maps opens the Google Maps app or Safari with the route; trips with 6+ stops show only origin and destination (over-cap truncation).
result: [pending]

### 7. Mark Trip Complete — Persistence and Badge Accuracy
expected: Open a saved trip → Mark Trip Complete → confirm → success badge appears; the stops' places show as visited on the map/list. (Verify the success badge does not appear when nothing was actually persisted — model(for:) reliability, WR-02.)
result: [pending]

## Summary

total: 7
passed: 0
issues: 0
pending: 7
skipped: 0
blocked: 0

## Gaps
