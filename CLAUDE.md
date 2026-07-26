# CLAUDE.md
## TripTracker — Claude Code working rules

Claude Code reads this file at the start of every session. Treat it as
the project constitution. Mirrored in [`AGENTS.md`](AGENTS.md) for
other AI tools.

---

## 0) What you are building

**TripTracker** is a personal adventure database and trip planner.
Users save places they want to experience, organize them on a map, and
turn those saved places into realistic local adventures, weekend trips,
and bucket-list vacations.

The core product is not a generic AI itinerary chatbot. It is:

> Save places. Build adventures. Remember trips.

Initial direction from planning docs:
- free to collect saved places
- paid value comes from import, optimization, feasibility, export, and
  group/refinement features
- support local day plans, 1-3 day trips, and larger bucket-list trips
- tracking should motivate without turning the app into a fitness or
  achievement app first

TripTracker is a **social hybrid**, not a pure personal database. The
saved-place loop is the foundation, but a sharing dimension raises the
visual bar above generic ecosystem chrome.

Sister projects / shared ecosystem:
FitnessTracker / Stack · GameKit / GameDrawer. (DesignKit lives in the
ecosystem but TripTracker does **not** depend on it — local theme only.)

---

## 0.1) Project status — current facts

Slow-moving facts. Update this table in the same commit when a fact
changes.

Verified against `TripTracker.xcodeproj/project.pbxproj` and the filesystem.
If something here contradicts what you observe in the repo, trust the repo and
fix this table.

| Fact | Value | Last verified |
|------|-------|--------------|
| Repo / Xcode project / scheme / target name | `TripTracker` | 2026-07-26 |
| Product stage | **Implemented app** — 87 app Swift files across Capture / Places / Map / Planner / Settings / Onboarding, plus a share extension | 2026-07-26 |
| Current milestone | v1.0 — see `docs/releases/v1.0.md` | 2026-07-26 |
| Product frame | Adventure database + trip planner | 2026-05-12 |
| MVP user loop | Save place → organize → plan simple adventure | 2026-05-12 |
| Bundle ID | `lauterstar.TripTracker` locked as generic internal ID | 2026-07-26 |
| Deployment target | iOS 26.2 (`IPHONEOS_DEPLOYMENT_TARGET`) | 2026-07-26 |
| Swift language version | **6.0** (`SWIFT_VERSION`) — the "decide Swift 6" question below is settled | 2026-07-26 |
| `MARKETING_VERSION` | 1.0 | 2026-07-26 |
| Extra target | `TripTrackerShareExtension` (share-sheet capture) | 2026-07-26 |
| Design system | Local app-owned theme (tokens + presets + picker). Adventure palettes (Forest, Navy, Sand, Sage, Stone, Dusk). System + manual light/dark. Do **not** depend on shared `../DesignKit`. | 2026-05-14 |
| Persistence direction | CloudKit/SIWA-first; local cache only for user-owned data | 2026-05-12 |
| Secrets | `Secrets.xcconfig` is git-ignored; `Secrets.example.xcconfig` is the committed placeholder | 2026-07-26 |
| Marketing website | None. Do not add a website step to the release flow. | 2026-07-26 |

> This table was stale until 2026-07-26 — it described a "fresh SwiftUI starter"
> long after the app was built, and still posed Swift 6 as an open question after
> the project had moved to 6.0. A stale §0.1 misleads every future session, which
> is exactly what it exists to prevent. Update it in the same commit as the change.

---

## 0.2) Where to look for live state

| Question | Source |
|----------|--------|
| What changed recently? | `git log --oneline -20` |
| What is the active product triage? | `docs/App-Triage.md` |
| What inspired the product? | `docs/plan1.md`, `docs/plan2.md`, `docs/plan3.md`, `UiInspo/` |
| What release notes exist? | `docs/releases/` |
| What project settings are locked? | this file §0.1 + Xcode project |

When asked for status, read `docs/App-Triage.md` and `git log` before
answering from memory.

---

## 1) Absolute constraints

### Tech / architecture
- SwiftUI app.
- Prefer Swift 6 before serious implementation.
- Use lightweight MVVM. No TCA / Redux unless explicitly asked.
- Use SwiftData for local domain data unless triage proves another
  store is better.
- Use UserDefaults only for tiny settings.
- CloudKit + Sign in with Apple should be part of the foundation, not
  a late bolt-on. The app is Apple-ecosystem-first for cost, speed, and
  simplicity.
- Local cache is for user-owned data only: the user's saved places,
  notes, plans, completion records, and settings. Data not owned by the
  user, such as public place metadata, shared reviews, rankings, and
  crowd signals, should stay cloud-backed and should not be broadly
  saved on device beyond temporary caches.
- Prefer CloudKit-only until it clearly cannot handle a feature. Consider
  a first-party backend only for needs CloudKit handles poorly: advanced
  moderation, public ranking/recommendation systems, server-side AI
  jobs, cross-platform Android support, or non-Apple identity.
- Firebase Analytics / Crashlytics / Remote Config are acceptable early
  for product learning and safety, but never store secrets in the app.
- External APIs for geocoding/maps/AI must be isolated behind services
  so they can be swapped or disabled.

### Product
- Do not build a generic chat-first AI planner.
- The saved-place database is the durable asset; AI is a helper layer.
- Capture must be fast. If saving a place feels slow, the core loop
  fails.
- Free collection is important. Put paid value around advanced import,
  route optimization, feasibility checks, trip export, collaboration,
  and refinement.
- Sharing/social hybrid is in scope, but avoid scope creep into a full
  social network/feed, fitness tracker, or full CRM.

### Privacy / safety
- Treat location history, saved places, trip dates, photos, and notes as
  private user data.
- Ask for location permission only when there is obvious user value.
- Do not require always-on location for MVP.
- Do not upload personal place data to AI services without an explicit
  product decision and user-facing disclosure.
- Never commit API keys, service plist secrets, or private credentials.

### Design
- Local app-owned theme system at `TripTracker/Theme/`. **Do not** add
  `../DesignKit` as a Swift package dependency — TripTracker is a social
  hybrid and needs a clean, branded look distinct from the ecosystem
  shell.
- Theme module shape: `Theme` struct (colors, typography, spacing, radii,
  motion), `ThemePreset` enum, `ThemeManager` (`@Observable`,
  `@AppStorage`-backed), Settings picker.
- Adventure palette presets: Forest, Navy, Sand, Sage, Stone, Dusk. Each
  preset ships light + dark anchor colors. Palette ideas can be borrowed
  from DesignKit, but values live here.
- Mode handling: system default + manual light/dark override stored per-user.
- No hard-coded UI colors/radii/spacing in app screens unless they are
  temporary prototypes clearly marked and removed before release.
- Respect accessibility: Dynamic Type, Reduce Motion, contrast, and
  clear location-permission copy.

---

## 2) Project structure target

Use this shape once implementation starts:

```text
TripTracker/
  App/              TripTrackerApp, app-wide wiring
  Core/             shared stores, settings, environment, errors
  Models/           SwiftData models and domain value types
  Services/         geocoding, map search, import parsing, AI planning
  Features/
    Capture/        save/import flow
    Places/         place detail, lists, filters
    Map/            saved-place map
    Planner/        trip builder and itinerary views
    Tracking/       visited/completed record layer
    Settings/       privacy, sync, export/import, about
  Theme/            local theme: tokens, presets, ThemeManager, picker
  Resources/        assets, localization
docs/
  App-Triage.md     current product/architecture decisions
  releases/         per-version internal release notes
```

Keep feature logic close to the feature. Promote shared code only when
it has two real consumers.

---

## 3) Data model guardrails

The first real schema should handle:
- `SavedPlace`: name, coordinates, address/region, type, source, notes,
  priority, saved date, visited/completed status.
- `PlaceSource`: manual, share sheet, URL, screenshot, Google Maps,
  TikTok/Instagram/YouTube/blog, unknown.
- `TripPlan`: title, dates/duration, start/end, constraints, selected
  places, route summary, itinerary days, generated metadata.
- `ItineraryItem`: place/activity, day, time window, duration, notes,
  travel time before/after.
- `CompletionRecord`: visited date, rating, notes, photos reference,
  associated trip.

Do not overbuild every planned field on day one. Keep the schema
additive and versioned.

---

## 4) Testing expectations

- Unit tests for pure planning, clustering, filtering, import parsing,
  and feasibility logic.
- Persistence tests for SwiftData round trips once models exist.
- Export/import JSON uses `schemaVersion` and has round-trip tests.
- Service wrappers should be mockable. Do not call live external APIs in
  unit tests.
- UI tests stay minimal unless a flow is fragile or App Store critical.

---

## 5) Definition of done

A task is done when:
- repo state was synchronized first (`git fetch --prune` + `git pull --ff-only`,
  preserving dirty local work before pulling)
- code compiles (§8 for the verified command)
- behavior is verified — state which of {build, test, simulator run} you actually
  ran. A build alone is not "verified" for a behavior change (§9.8)
- behavior/decision is recorded in the right doc
- privacy/data implications are called out if relevant
- no project setting is silently changed
- §0.1 is updated in the same commit if any fact in it changed
- release notes are updated for significant app behavior changes (§9.7)
- work is committed atomically (§9.3) and pushed unless Gabe says not to (§9.6)

> `AGENTS.md` is a **symlink** to this file, so the two cannot drift and there is
> nothing to keep "mirrored" — never recreate it as a regular file.

---

## 6) When unsure

Choose the smallest vertical slice that proves the product loop:

1. manually save a place
2. see it on a map/list
3. create a simple plan from saved places
4. mark something visited

Account/SIWA and CloudKit are expected foundation work. Ask before
adding payments, live AI calls, Google Places, or major third-party SDKs.

---

## 8) Commands

- **Build:** `xcodebuild -scheme TripTracker -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -quiet build`
- **Test:** same command with `test` instead of `build`.
- **Bundle id:** `lauterstar.TripTracker` (for `xcrun simctl uninstall <device-id> lauterstar.TripTracker`).
- **Pick an unambiguous simulator.** The deployment target is iOS 26.2, so the
  destination must run a 26.x runtime. `iPhone 17 Pro` is verified and appears
  exactly once. Do **not** use `iPhone 16` — that name is installed under both
  iOS 18.4 and 18.5, and xcodebuild does not disambiguate: it hard-fails with
  `error: Unable to find a device matching the provided destination specifier`.
  Check with `xcrun simctl list devices available`; for a duplicated name you
  actually need, address it by `id:<UDID>`.
- `-quiet` suppresses `** BUILD SUCCEEDED **`, so **exit status is the signal**.
  Drop `-quiet` only when diagnosing a failure.
- **Secrets:** the build reads `Secrets.xcconfig`, which is git-ignored. On a
  fresh clone, copy `Secrets.example.xcconfig` to `Secrets.xcconfig` and fill in
  real values. Never commit the former (§9.9 blocks it).

---

## 9) Session-derived rules

### 9.1 Logging — `os.Logger`, never `print()`
Diagnostics go through `os.Logger` with a subsystem/category, never `print()` /
`debugPrint()` in committed code. `os.Logger` is levelled, filterable in
Console.app / `log stream`, privacy-aware, and compiled out of the hot path when
not collected — so it needs no `#if DEBUG` guard. Interpolate diagnostic values
as `privacy: .public`; **never** interpolate saved-place data, coordinates,
notes, or trip dates without `.private` — §1 treats those as private user data.
The codebase is at zero `print()` calls today; keep it there.

### 9.2 File size cap (~400 lines)
When a view or service crosses ~400 lines, split by concern into sibling files.
Smells: multiple unrelated `MARK`s, several `@State` groups each driving a
distinct sub-section, or one view owning more than two independent data paths.

Eight files are already over and stay editable (the hook warns rather than
blocks): `ItineraryDraftView` (635), `MultiDaySetupView` (572),
`SavedPlacesMapView` (570), `OnboardingView` (508), `ImportConfirmView` (486),
`RegionResolver` (451), `SettingsView` (428), `KMZParser` (425). Factor them
down when you next work in them rather than growing them further.

### 9.3 Commit discipline — one feature or one grouped batch per commit
Each feature lands in its own commit; small unrelated changes group into one
coherent commit. Never bundle a large feature with unrelated fixes — regressions
are only bisectable when commits are atomic. Prefixes: `feat:` (user-visible
capability), `fix:` (bug/reliability), `chore:` / `docs:` (infra/docs),
`design:` (visual direction, already in use here). Work directly on `main` for
normal changes; branch only for risky or large work.

### 9.4 Never tolerate Finder-dupe files (`X 2.swift`)
Synchronized folder groups compile every `.swift` in the folder, so a
byte-identical `X 2.swift` dupe causes "invalid redeclaration" and blocks the
whole target. If one shows up as `??` in `git status`, confirm with `diff` and
delete it before anything else.

### 9.5 New `.swift` files auto-register — don't hand-edit `project.pbxproj`
Dropping a file into an existing target folder is enough; it compiles on the
next build. Only edit `project.pbxproj` for a new top-level folder or a
target-membership change.

### 9.6 Split-machine sync discipline
Work happens across multiple machines. Pull at the beginning, push at the end.
Do not start from stale local state, and do not leave verified work on one
machine unless Gabe explicitly says not to push.

> This repo's `core.hooksPath` was found pointing at the dead pre-move
> `/Users/gabrielnielsen/Desktop/TripTracker/.git/hooks` on 2026-07-26 — meaning
> no git hook could ever fire here. Local git config survives a repo move as a
> stale absolute and is invisible to `git status`. Re-run `bash
> scripts/install-hooks.sh` on any clone you are unsure about.

### 9.7 Release log — `docs/releases/v{current}.md`
Per-version notes live in `docs/releases/`, keyed off `MARKETING_VERSION` in
`TripTracker.xcodeproj/project.pbxproj`. For every significant change: check the
version, create `v{version}.md` from `docs/releases/TEMPLATE.md` if missing,
append under the right section, and land it **in the same commit as the code**.
Never mutate a shipped version's file — open the next one. Skip the log for
self-explanatory refactors and doc-only edits.

### 9.8 You are the implementer — don't hand back work you can do
If a step is doable with your own tools (editing files, `xcodebuild` / `xcrun` /
git, search), **do it**. Only delegate what genuinely needs the human:
interactive auth, physical-device actions, App Store Connect, or a decision
that is Gabe's to make — and say *why*, with exact steps (suggest the
`! <command>` prefix for shell he can run in-session). Don't end a turn at
"you should now build/commit…" when you could have done it.

### 9.9 Pre-commit hook — mechanical enforcement
`.githooks/pre-commit` enforces the subset of these rules a script can check.
**Hooks are per-clone** — `core.hooksPath` is local config and does not travel
with `git clone` or `git pull`, so every clone on every machine runs the
installer once:

```bash
bash scripts/install-hooks.sh
```

| Check | Behavior |
|-------|----------|
| Newly added Finder-dupe files (`X 2.swift`, …) — §9.4 | block |
| Staging `Secrets.xcconfig` or `GoogleService-Info.plist` — §1 Privacy | block |
| `print()` / `debugPrint()` in added lines — §9.1 | block |
| Hardcoded color / numeric `cornerRadius` outside `TripTracker/Theme/` — §1 Design | block |
| **New** `.swift` file over 400 lines — §9.2 | block |
| **Modified** `.swift` file over 400 lines — §9.2 | warn only |

Scoped to `TripTracker/` and `TripTrackerShareExtension/`. Only *added* lines
are inspected, so existing code is never retroactively blocked. `TripTracker/Theme/`
is color-exempt because it *defines* the tokens everything else consumes. For a
one-off legitimate case elsewhere, append `// token-exempt: <reason>` — the
reason is mandatory, a bare `// token-exempt` suppresses nothing. Emergency
bypass is `git commit --no-verify`; if the hook is wrong, fix it that session.

### 9.10 Propose rules/tools when redundancy proves itself
Hit the same friction a 2nd time, repeat a multi-step manual sequence that could
be one command, or notice a stale rule — surface it before moving on. Bar:
recurrence (≥2×), not first encounter. Propose (trigger observed, proposed text,
where it'd live); Gabe approves before it lands.

<!-- GSD:project-start source:PROJECT.md -->
## Project

**TripTracker**

TripTracker is a personal adventure database and trip planner for iOS. Users save places they discover — primarily from TikTok, but also Instagram, Google Maps, and anywhere else — to a geographic map organized by region. When planning a trip to Southern Utah, they instantly see only their Southern Utah pins instead of scrolling past Iceland and PNW saves. As they visit places, they build a visual record of where they've been: a visited map, state/country fill, national parks and trails completed, and personal adventure stats.

**Core Value:** When you're planning a trip to a specific region, instantly see only your saved places there — not your entire bucket list mixed together.

### Constraints

- **Tech / Stack**: SwiftUI, Swift 6, iOS 26.x floor — no exceptions without explicit decision
- **Tech / Persistence**: SwiftData for local user-owned data; CloudKit for sync — no first-party backend unless a feature clearly requires it
- **Tech / Auth**: Sign in with Apple only — no email/password unless a specific backend need emerges
- **Tech / Design**: Local `Theme/` module only — no dependency on shared `../DesignKit`
- **Tech / Maps**: MapKit for all map UI — external map APIs behind service wrappers only
- **Product / Capture**: Capturing a place must be fast — if saving feels slow, the core loop fails
- **Product / Monetization**: Free to collect, paid to optimize — capture and basic map/list are always free; AI import, route optimization, export, group planning are paid value
- **Privacy**: Ask for location only when the user clearly benefits (nearby mode, local planning); never upload personal place data to AI without explicit disclosure
- **Privacy**: No API keys or secrets committed to the repo
- **Testing**: TDD — write tests as features are built, not after; unit tests for pure logic, persistence round-trips, import parsing, and feasibility; service wrappers must be mockable
<!-- GSD:project-end -->

<!-- GSD:workflow-start source:GSD defaults -->
## GSD Workflow Enforcement

Before using Edit, Write, or other file-changing tools, start work through a GSD command so planning artifacts and execution context stay in sync.

Use these entry points:
- `/gsd-quick` for small fixes, doc updates, and ad-hoc tasks
- `/gsd-debug` for investigation and bug fixing
- `/gsd-execute-phase` for planned phase work

Do not make direct repo edits outside a GSD workflow unless the user explicitly asks to bypass it.
<!-- GSD:workflow-end -->

<!-- GSD:profile-start -->
## Developer Profile

> Profile not yet configured. Run `/gsd-profile-user` to generate your developer profile.
> This section is managed by `generate-claude-profile` -- do not edit manually.
<!-- GSD:profile-end -->

## Brain (Obsidian knowledge base — Claude only)

Durable knowledge from this project goes in my Obsidian brain under the [[TripTracker]] MOC, tagged `triptracker`. Global conventions — format, when to read/write — are in `~/.claude/CLAUDE.md`.

Worth capturing here: product/scope decisions and their rationale (this project is still shaping itself — decision history matters most), MapKit and CloudKit-first learnings, import-parsing gotchas, approaches tried and rejected. Learnings that apply beyond this app become atomic notes linked from every relevant MOC, not buried here.
