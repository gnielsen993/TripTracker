# CLAUDE.md maintenance & regeneration recovery

`CLAUDE.md` is the project constitution. On 2026-07-09 it was trimmed from 402 to
~264 lines by removing GSD **auto-injected** blocks that were either duplicated
elsewhere or empty placeholders. This document records what was removed, **why the
removal is not self-defending**, and exactly how to restore the trimmed state if
a GSD command re-injects the blocks.

Read this the moment `CLAUDE.md` grows a `## Technology Stack` table, a
`## Conventions`/`## Architecture`/`## Project Skills` stub, or those sections
reappend themselves below `## Developer Profile`.

---

## What is managed vs. hand-owned

GSD manages seven sections inside `CLAUDE.md`, each wrapped in HTML markers:

```
<!-- GSD:{name}-start source:{file} -->
## {Heading}
...content...
<!-- GSD:{name}-end -->
```

| Section | Marker name | Source | Our stance |
|---------|-------------|--------|------------|
| Project | `project` | `.planning/PROJECT.md` | **Keep** — curated, useful |
| Technology Stack | `stack` | `.planning/research/STACK.md` | **Remove** — full dump duplicated in STACK.md |
| Conventions | `conventions` | `CONVENTIONS.md` | **Remove** — empty placeholder |
| Architecture | `architecture` | `ARCHITECTURE.md` | **Remove** — empty placeholder |
| Project Skills | `skills` | `skills/` | **Remove** — empty placeholder |
| GSD Workflow Enforcement | `workflow` | GSD defaults | **Keep** |
| Developer Profile | `profile` | profiler | **Keep** |

The current file keeps `project`, `workflow`, `profile` and has the other four
**deleted, markers and all**.

---

## Why the trim is not durable

The injector is `get-shit-done/bin/lib/profile-output.cjs` → `updateSection()`:

- **Markers present** → it *replaces* the content between them. With `--auto` it
  first runs `detectManualEdit()` and **skips** a section you edited by hand
  (edit-protection).
- **Markers absent** (our case — we deleted them) → it **appends** a freshly
  generated section to the end of the file.

So deleting the markers *defeats* the edit-protection: the next regen can't see a
"manual edit" to preserve, so it re-appends the block — and appends it **after**
`## Developer Profile`, breaking section order.

### What triggers a regen

`gsd-sdk query generate-claude-md` re-syncs all managed sections. It runs from:

- **`/gsd-new-project`** (writes the instruction file) — most likely trigger.
- **`/gsd-new-milestone`** and any flow that re-derives docs.
- A direct manual `gsd-sdk query generate-claude-md`.
- `/gsd-docs-update` and `/gsd-profile-user` primarily touch `docs/` and the
  `profile` section, but treat any GSD doc command as a potential trigger.

---

## Recovery — the fast path

Run the idempotent re-trim script from the repo root:

```bash
./scripts/trim-claude-md.sh
```

It removes the `stack`, `conventions`, `architecture`, and `skills` marker blocks
wherever they landed (in place or reappended at the end), squeezes blank lines,
and leaves `project` / `workflow` / `profile` untouched. It is safe to run any
time — a no-op if the file is already clean. Review `git diff CLAUDE.md`, then
commit.

Because `AGENTS.md` is a **symlink** to `CLAUDE.md`, fixing one fixes both.

---

## Durable prevention (optional)

If regen keeps fighting you, switch the stack section from an embedded dump to a
one-line pointer instead of deleting it. Add to `.planning/config.json`:

```json
"claude_md_assembly": {
  "blocks": {
    "stack": { "mode": "link" }
  }
}
```

With `mode: "link"`, regen renders the section as:

```
## Technology Stack

@.planning/research/STACK.md
```

— lean, correctly ordered, and regen-stable (the canonical content stays in
`STACK.md`). This reintroduces a short `## Technology Stack` heading, which is why
it's offered as an option rather than applied by default: our chosen state is a
full cut. `conventions`/`architecture`/`skills` have no real source file, so
they'd still return as short fallback stubs on regen — the script is the reliable
way to keep them gone.

Pick one policy and note it here so the next person doesn't undo it:

- [x] **Policy: full cut, re-trim via script** (current)
- [ ] Policy: link-mode stack, script for the stub sections

---

## Related

- Reference: the trim was done as GSD quick task `260708-skj`
  (`.planning/quick/260708-skj-*`).
- The reference "house style" this repo was aligned to is FitnessTracker /
  ParkedUp — see project memory `reference-repo-house-style`.
