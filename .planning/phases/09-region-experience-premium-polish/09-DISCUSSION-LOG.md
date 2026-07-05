# Phase 9: Region Experience & Premium Polish - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-07-05
**Phase:** 9-region-experience-premium-polish
**Areas discussed:** Region browser, Density signal, Places search & grouping, Celebration moment

**Mode:** Advisor (research-backed comparison tables, minimal-decisive calibration; 4 parallel gsd-advisor-researcher agents)

---

## Region browser

| Option | Description | Selected |
|--------|-------------|----------|
| Chips rail on map | Horizontal scrolling region chips floating near the existing region header | ✓ |
| Bottom sheet section | Saved-regions section inside the existing bottom sheet | |

| Option | Description | Selected |
|--------|-------------|----------|
| Canonical states/countries | Chips from stateCode/countryCode via RegionCatalog ("Utah", "Iceland") | ✓ |
| Descriptive regions | Chips from free-text region field ("Southern Utah") | |
| Hybrid | Canonical grouping with descriptive sub-chips | |

| Option | Description | Selected |
|--------|-------------|----------|
| Camera + sticky filter | Camera jump + persistent FilterState region filter with dismissible pill on Map and Places tabs | ✓ |
| Camera only | Fly the map; viewport filter scopes the list; Places tab unaffected | |

**User's choice:** All three recommended options.
**Notes:** Research flagged the descriptive `region` field as the documented root cause of the Phase 8 passport bug — reusing it as a chip key would reintroduce that ambiguity. Pre-Phase-8 nil-code places need an explicit fallback.

---

## Density signal

| Option | Description | Selected |
|--------|-------------|----------|
| Cluster count bubbles | Grid-cluster pins into themed count-bubble annotations at low zoom; Markers return past threshold | ✓ |
| Per-region count badges | One badge per state/country ("Utah · 47") at low zoom | |

| Option | Description | Selected |
|--------|-------------|----------|
| Zoom into the cluster | Camera flies to cluster bounds; bubbles split | ✓ |
| Open a list sheet | Show cluster's places in bottom sheet | |
| Both | Zoom + surface places in sheet peek | |

**User's choice:** Cluster bubbles, tap-to-zoom.
**Notes:** Scoped exception to D-16/MAP-08 agreed: custom `Annotation` permitted for cluster bubbles only (≤~20 at low zoom — the 500-pin 60fps rationale doesn't apply); individual pins stay `Marker`-only.

---

## Places search & grouping

| Option | Description | Selected |
|--------|-------------|----------|
| Name + region + locality | 3-field OR predicate; notes excluded | ✓ |
| Name only | Simplest; title matches only | |
| Include notes too | Broadest recall, more false positives | |

| Option | Description | Selected |
|--------|-------------|----------|
| Region sections | Grouped headers like "Southern Utah (34)" | ✓ |
| Flat + sort picker | Single list with sort control | |

| Option | Description | Selected |
|--------|-------------|----------|
| Descriptive regions | Section headers use "Southern Utah" vocabulary | ✓ |
| Canonical states | Section headers match the chips ("Utah") | |

| Option | Description | Selected |
|--------|-------------|----------|
| Native .searchable, themed | Platform search with token patching | ✓ |
| Custom themed field | Fully token-styled TextField search bar | |

**User's choice:** All four recommended options.
**Notes:** AND semantics with existing FilterState chips locked as a default without asking (OR was clearly wrong). Deliberate vocabulary split: chips canonical, sections descriptive.

---

## Celebration moment

| Option | Description | Selected |
|--------|-------------|----------|
| Tiered | Inline spring + haptic everywhere; passport-stamp overlay for milestones (National Park, first place in a new state) | ✓ |
| Stamp everywhere | Full stamp animation on every mark-visited | |
| Inline only | Spring checkmark + haptic, no stamp | |

| Option | Description | Selected |
|--------|-------------|----------|
| Yes | New-state visits surface a Passport bridge ("Utah added to your Passport") | ✓ |
| No | Celebrate the visit only | |

**User's choice:** Tiered celebration with Passport bridge.
**Notes:** Keeps the charter line — "motivate without becoming an achievement app." Reduce Motion → crossfade + haptic only, following the existing guard pattern.

---

## Claude's Discretion

- Theme-token cleanup (P2 item 6): mechanical, 08-UX-AUDIT.md is the spec — not discussed by choice.
- Import onboarding (P2 item 5): lightweight contextual approach (not a multi-page walkthrough); exact surface is planner/researcher's call.
- Chip/bubble/stamp styling details, zoom threshold, toast mechanics — within theme tokens.

## Deferred Ideas

None — discussion stayed within phase scope.
