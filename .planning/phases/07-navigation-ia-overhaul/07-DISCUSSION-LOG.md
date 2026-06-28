# Phase 7: Navigation & IA Overhaul — Discussion Log

**Date:** 2026-06-28
*Human-reference record of the discuss-phase session. Not consumed by downstream agents (they read 07-CONTEXT.md).*

## Trigger

User feedback after browsing the running app:
1. Home tab is an empty placeholder ("Quick actions will live here") — confusing, no way to use it.
2. A map should feel like the hero/home — "feels more special."
3. Tracking tab is "just a globe" — no way to add, no way to see where visited; **and** its bottom sheet is stuck off-screen and can't be grabbed (content unreachable). "Tracking" is a bad name.

## Areas selected for discussion

All four: Hero screen approach · Quick-actions surface · Tab set/order/name · Tracking sheet + empty state.

## Questions, options, and decisions

### Hero screen approach
- Options: Enhanced map-home / Reuse Map as-is / Composed home.
- User did not pick a preset; clarified: "the home should feel special and unique… if anything stands out as a should-add we should, otherwise the special comes from a map/globe landing screen."
- **Decision:** Immersive full-bleed saved-places Map is the hero (the map IS the special). Composed home rejected → deferred. (→ D-03)
- Follow-up offered one on-brand stand-out: a region-aware header ("Southern Utah · 8 here") updating on pan. **User chose: Add region-aware header.** (→ D-05)

### Quick-actions surface
- Options: FAB menu / Top action bar / Floating pill bar.
- **User chose: Floating pill bar** (Save place, Plan adventure, +Import). Replaces the single Add-Place FAB. (→ D-06)

### Tab set, order & name
- Options: 5 tabs Map-first / 4 tabs (fold Places into Map).
- **User chose: 5 tabs, Map first** → Map · Places · Passport · Planner · Settings. (→ D-01, D-02, D-04)
- Name: **Passport** locked earlier in conversation (chosen over Atlas/Visited/Been). (→ D-07)

### Tracking sheet + empty state
- Sheet rest options: Tall peek + hint / Header-bar only / Open medium first visit.
- **User chose: Tall peek + hint** — rests above the tab bar showing stat chips + "drag up for parks & trails" (fixes stuck-off-screen bug). (→ D-08)
- Empty-state options: Guided empty state / Simple message / Demo fill preview.
- **User chose: Guided empty state** — globe + "Mark places, parks, and trails visited to fill your Passport" + shortcut. (→ D-09)

## Deferred ideas
- Composed home screen (map + scrollable sections).
- Demo/sample fill preview for empty Passport.

## Claude's discretion
- Pill styling/animation, Passport SF Symbol, exact tall-peek height + the precise safe-area/tab-bar fix for the sheet bug, region-name resolution approach for the hero header.

## Notes / risks surfaced
- Hero will have both a floating quick-actions pill AND the Map's existing bottom sheet at the bottom edge — planner must reconcile so they don't collide.
- The bottom-sheet bug is hosting-specific (works on Map, fails on Tracking) — likely the `.ignoresSafeArea(.all)` + hidden nav bar + tab-bar overlap interacting with `BottomSheetView`'s GeometryReader offset. Diagnose, don't rewrite the sheet.
