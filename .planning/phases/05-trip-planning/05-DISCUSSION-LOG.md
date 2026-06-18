# Phase 5: Trip Planning - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-06-17
**Phase:** 5-trip-planning
**Areas discussed:** Day-trip assembly, Feasibility rules, Drive-time engine, Map export, Multi-day grouping

---

## Day-Trip Assembly (PLAN-01)

| Option | Description | Selected |
|--------|-------------|----------|
| Auto-fill, then trim | App picks best N in radius, builds ordered route, user removes unwanted | ✓ |
| Multi-select, then order | User checks places first; app only orders | |
| Hybrid pre-checked list | App suggests a pre-checked selectable set; user adjusts before generate | |

**User's choice:** Auto-fill, then trim.

| Option | Description | Selected |
|--------|-------------|----------|
| 4–5 stops | Realistic for a day with drives | ✓ |
| 6–8 stops | Denser; relies on warnings | |
| No hard cap | Everything in radius; warnings catch overpacking | |

**User's choice:** ~4–5 stops default cap.

---

## Feasibility Rules (PLAN-03)

| Option | Description | Selected |
|--------|-------------|----------|
| ~4 h/day | Comfortable ceiling | |
| ~6 h/day | Road-trip tolerant | ✓ |
| ~2.5 h/day | Local/weekend focus | |

**User's choice:** ~6 hours/day driving default (configurable).

| Option | Description | Selected |
|--------|-------------|----------|
| Warn-only, never block | Inline warnings; user can commit anyway | ✓ |
| Block until acknowledged | Must tap "Plan anyway" per warning | |

**User's choice:** Warn-only, never block.

| Option | Description | Selected |
|--------|-------------|----------|
| Yes, simple heuristic | Flag obvious detour/zigzag vs route trend | ✓ |
| Defer to later | Ship driving + overpacked only now | |

**User's choice:** Include simple backtracking heuristic.

---

## Drive-Time Engine (PLAN-01/04)

| Option | Description | Selected |
|--------|-------------|----------|
| Hybrid: estimate + refine | Haversine for gen/edits, MKDirections refine on open/commit | ✓ |
| MKDirections always | Real routing every change; slower, network, rate limits | |
| Straight-line only | Haversine everywhere; instant/offline, approximate | |

**User's choice:** Hybrid estimate + refine.

| Option | Description | Selected |
|--------|-------------|----------|
| Fall back to estimate, flag it | Show haversine with "~estimated" marker | ✓ |
| Show "unavailable" for that leg | Leave the leg blank | |

**User's choice:** Fall back to flagged estimate.

---

## Map Export (PLAN-05)

| Option | Description | Selected |
|--------|-------------|----------|
| Apple + Google | Both via URL schemes; web fallback | ✓ |
| Apple Maps only | Leanest MVP | |

**User's choice:** Apple + Google.

| Option | Description | Selected |
|--------|-------------|----------|
| Ordered destinations list | Robust, no waypoint cap | |
| Single multi-waypoint route | True route; Apple caps waypoints | |
| Both: route if it fits, else list | Waypoint route within limit, else list | ✓ |

**User's choice:** Adaptive — route if it fits the app's waypoint limit, else destinations list.

---

## Multi-Day Grouping (PLAN-02)

| Option | Description | Selected |
|--------|-------------|----------|
| Geographic clustering → day order | Cluster region into N day-groups, order clusters + within-day stops | ✓ |
| Greedy by distance from start | Fill day 1 outward to limit, continue for next days | |
| User assigns, app orders | User drops pins onto days; app orders within | |

**User's choice:** Geographic clustering → ordered days.

| Option | Description | Selected |
|--------|-------------|----------|
| Anchor each to nearest cluster | Place must-include in its geographic day, build around it | ✓ |
| Spread one per day first | Seed days with must-includes, then fill | |

**User's choice:** Anchor must-includes to nearest cluster.

| Option | Description | Selected |
|--------|-------------|----------|
| Geographic auto-label, editable | Name from dominant locality/region; user can rename | ✓ |
| Plain "Day 1/2/3" | Numbered only | |

**User's choice:** Geographic auto-labels, editable.

---

## Claude's Discretion

Locked with MVP defaults (user chose "I'm ready for context" rather than discuss these):
- Trip persistence: draft until explicit save; saved trips as `TripPlan`/`ItineraryItem` in additive `SchemaV4`, CloudKit-synced (D-13).
- Manual editing recalc (PLAN-04): reorder/add/remove recomputes drive times via the hybrid engine (D-14).
- Mark Trip Complete (PLAN-06): sets each stop visited + trip end date via existing tracking flow (D-15).
- Deterministic on-device planner; no live AI calls; keep `PlannerEngine` boundary swappable (D-16).
- Planner UI in existing Planner tab; route via `Marker` + `MapPolyline`; theme tokens (D-17).

## Deferred Ideas

- AI-backed itinerary generation / feasibility (paid/AI layer, later).
- Transport modes beyond driving (transit, cycling, walking).
- Opening-hours / time-of-day scheduling.
- Group / collaborative trip planning.
- PDF / shareable-link export.
