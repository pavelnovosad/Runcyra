# _CLAUDE.md — RunCyra Vault Operating Manual

> This file is automatically injected at session start by the `load_vault_context` hook.
> It overrides all skill defaults. Where silent, fall back to `obsidian-second-brain` skill defaults.

---

## Section 0 — Identity & Project

**Project:** RunCyra — Flutter athletics app with Unity 3D premium game integration  
**Vault path:** `/Users/pavelnovosad/Desktop/Test`  
**Language:** Czech (user), English (code & technical docs)  
**Stack:** Flutter/Dart (mobile), Unity C# (game), Supabase (backend), Go (backend-go)

---

## Section 1 — Key Files (read these first, in order)

| File | Purpose |
|------|---------|
| `_AI/Active_Task.md` | **Always read first** — current task, status, completed/remaining steps |
| `_AI/Overview.md` | Architecture, completed modules, project structure |
| `_AI/Guidelines.md` | Coding standards, safety rules, agent conventions |
| `_AI/Backlog.md` | Upcoming features and technical debt |
| `AI_CONTEXT.md` | Root AI dashboard — navigation hub |

**Do NOT read `_AI/History/` unless explicitly asked.**

---

## Section 2 — Folder Map

```
_AI/           AI context system (Active_Task, Overview, Guidelines, Backlog, History/)
Atletika/      Vault notes (athletics, running, sport notes)
lib/           Flutter Dart source code
unity/         Unity C# game
backend/       Node/TS backend
backend-go/    Go backend
supabase/      DB migrations and edge functions
assets/        App assets (images, fonts, data)
packages/      Local Flutter packages
scripts/       Build and utility scripts
test/          Flutter tests
```

---

## Section 3 — Auto-Save Rules

**Always save to vault after sessions:**
- Decisions made → append to `_AI/Active_Task.md` under `## Completed Tasks`
- New tasks discovered → append to `_AI/Backlog.md`
- Architecture changes → update `_AI/Overview.md`
- Session summary → append to `_AI/Active_Task.md`

**Never auto-save:**
- Code snippets (they belong in source files, not vault notes)
- Build logs or error outputs

---

## Section 4 — Write Rules

- **Frontmatter:** Not required for `_AI/` files (they use emoji headers, not YAML)
- **Links:** Use `[[_AI/Note]]` wikilink syntax for cross-references
- **Updates:** Append to existing notes, never rewrite unless explicitly asked
- **Active_Task:** Keep `## Status` current; move completed items to `## Completed Tasks`
- **Language in notes:** Czech preferred for summaries, English for technical content

---

## Section 5 — Coding Conventions (from Guidelines)

- **Flutter/Dart:** `withValues(alpha: x)` not `withOpacity(x)`, responsive layouts, Models→Services→Screens/Widgets
- **Unity C#:** Preserve save-game compatibility, clamp stats in `Normalize`/`Validate`, 30fps active / 12fps idle
- **Tests:** Run `flutter test` before committing; 5 known pre-existing failures are acceptable
- **No commented-out code, no unused imports, no unresolved TODOs**

---

## Section 6 — Scheduled Agents

| Agent | When | What |
|-------|------|------|
| `obsidian-morning` | 8:00 AM | Create daily note, surface overdue tasks from Backlog |
| `obsidian-nightly` | 22:00 | Close day, reconcile, update Active_Task |
| `obsidian-weekly` | Friday 18:00 | Weekly review from vault activity |

---

## Section 7 — MCP Access

The vault is accessible via `mcp__obsidian__*` tools (filesystem MCP server on this project).
Prefer MCP tools over direct filesystem reads for vault files.
