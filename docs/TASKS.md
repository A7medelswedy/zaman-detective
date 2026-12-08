# TASKS — Zaman Detective (Godot 4) — CUT SCOPE (updated 28 Nov night)

## ⚠️ How to work (the context window is small, ~105K)
- **Context7 and Playwright were removed to save context.** For Godot 4 APIs, check docs.godotengine.org with WebFetch. Never write Godot 3 syntax. Re-add Playwright only where a task says *Before:*.
- **One session = 1–2 tasks.** Start a NEW session for each task; do not keep one long session.
- At the start: read CLAUDE.md + this file + docs/STATUS.md only. Open other docs **only for the section the task needs**.
- Keep the output short: quiet flags, `| tail -20`, never print whole files or long logs.
- At the end of each task: run the tests → `git add -A && git commit -m "..."` → tick the box here → add 2–3 lines to docs/STATUS.md → **end the session**.
- Never ask the human questions; write decisions in docs/PLAN_LOG.md and needs in NEEDS_HUMAN.md.

## Scope cut (deadline 3 Dec, ~4.5 days left)
- MVP = **2 eras fully playable (prehistoric + pharaonic)**; Fatimid only if Phase 2 finishes early.
- Offline bank: **hand-written** (≈10 intents × 3 NPCs × 2 eras), no pregen script for the MVP.
- L1 cache: a simple normalized-text exact match (no embedding model) for the MVP.
- No TRELLIS / Blender pipeline before submission. CC0 isometric assets + simple AI-generated portraits.
- Desktop build: nice to have; **the web export is mandatory**.
- Evals for the MVP: case validity, anachronism leakage, injection resistance, resilience (backend killed), latency.

## 🧑 Human (NEEDS_HUMAN.md keeps the live list)
- [ ] H1 Recruit 2–4 teammates (3–5 members are required, ≥2 undergrads) — URGENT
- [ ] H2 Supervisor · H3 Dean's letter with all the names
- [ ] H4 Gemini API key (+ OpenAI optional) → backend/.env
- [ ] H5 GitHub login (`gh auth login`), Netlify account
- [ ] H6 The clarification email to ai.summit@aou.edu.eg
- [ ] H7 (before T3.2) Re-enable the **document-skills** plugin from the Plugins page (it was disabled to save context)

## Phase 0 (29 Nov morning)
- [x] **T0.0** Environment check: `godot --version` (4.x standard) + export templates installed; Python venv **outside OneDrive or gitignored**; `.venv/` in .gitignore. Fix whatever is missing. *Acceptance:* a headless export of an empty project to web succeeds.
- [x] **T0.1** Scaffold `game/` (pixel-perfect 640×360, nearest filter, Arabic font in the theme, the GUT addon) + `backend/` (FastAPI /health + pytest) + `tools/`. *Acceptance:* GUT 1 test passes headless; pytest passes.
- [x] **T0.2** `tools/validator.py` + `tools/build_content.py` + 8 pytest cases → `game/data/eras/pharaonic.json`. *Acceptance:* the pharaonic case passes with a solution_path.
- [x] **T0.3** GDScript core: GameState autoload, CaseEngine, Confront, Accuse + GUT tests. *Acceptance:* a GUT test solves the pharaonic case programmatically.

## Phase 1 (29–30 Nov)
- [x] **T1.1** Isometric era scene (placeholder CC0 tiles, y-sort, iso movement + click-to-move, 3 NPCs, 3 interactables, an E prompt).
- [x] **T1.2** DialoguePanel RTL (typewriter, thinking animation, the phone button) + Notebook + Confront/Accuse modals + end card.
- [x] **T1.3** OfflineBank + IntentMatcher (hand-written pharaonic bank) + AIRouter with an **automatic offline switch**. *Acceptance:* the full pharaonic case is playable with NO backend.
- [x] **T1.4** Backend `/npc/talk` (Gemini; OpenAI fallback if a key exists; guards; logs; mocks when there is no key). *Acceptance:* pytest with mocks; online play works when a key exists.
- [x] **T1.5** The first web export → Netlify (or a local zip if no account yet). (Local export done: dist/web + dist/zaman-web.zip; Netlify upload needs the human's account.)

## Phase 2 (1 Dec)
- [x] **T2.1** `prehistoric.yaml` + its offline bank (narrative-writer). Passes the Validator.
- [x] **T2.2** Portal hub + travel effect + Timeline with ≥2 echoes (fire legend) + inner voice (an offline lines bank + online).
- [x] **T2.3** Anachronism reactions (phone/modern words) in both eras + Settings with the offline toggle.
- [x] **T2.4** *Before:* run `claude mcp add playwright -s user -- npx @playwright/mcp@latest` (it was removed to save context), then end the session; do the task in the NEXT session so the tools load. Art pass: CC0 isometric tiles, lights, particles, portraits with moods. Log everything in CREDITS.
- [x] **T2.5** Minimal eval harness + report (the metrics in the scope cut above).

## Phase 3: Submission (2–3 Dec). FREEZE 2 Dec 18:00
- [x] **T3.1** QA WITHOUT the Playwright MCP (its tools do not load in headless runs; do NOT use them). Instead write `tools/qa/playthrough.py` using the Python `playwright` package (`C:/venvs/zaman/Scripts/pip install playwright` then `C:/venvs/zaman/Scripts/python -m playwright install chromium`), serve `dist/web` with `python -m http.server` on a free port via subprocess (always with a timeout, kill it at the end). The script opens the page, waits for the canvas, takes screenshots into `docs/screens/` (hub/era/dialogue/notebook/confront/end card via keyboard: WASD, E, N, ESC), and records console errors. Cases: (a) backend off = offline play works, (b) ESC settings offline toggle. Fix P0/P1 found (no Netlify account needed; local only). Re-export web after fixes. *Acceptance:* screenshots exist, no console errors, notes in docs/QA_REPORT.md.
- [x] **T3.2** Screenshots + an architecture PNG + the proposal PDF (write-proposal skill).
- [x] **T3.4** Rebuild the proposal with screenshots: after T3.1 created docs/screens/*.png run `C:/venvs/zaman/Scripts/pip install reportlab matplotlib pillow` then `C:/venvs/zaman/Scripts/python tools/build_proposal.py` (writes docs/submission/AIH26_T1_UN_ZamanDetective.pdf, A4). Check with pdfinfo/pdftoppm that it is <=6 pages, <10 MB, and that screenshots appear. Do NOT edit claims: the text is deliberately limited to what exists today. If the build fails, fix the script minimally.
- [ ] **T3.3** 🧑 The 3-minute video · 🧑 submit by 3 Dec 15:00.

## Later (if time / final round)
Fatimid era · the pregen pipeline + embedding cache · desktop offline build · fine-tune (docs/FINETUNE.md) · voice · eras 4–5 · TRELLIS pipeline · HD-2D.

## Blockers
- (resolved 29 Nov 09:40) Note for T2.2: Godot was denied by permissions; the autopilot now allows `godot ...` and the full exe path. Earlier: the sandbox denied running the Godot executable (every `Godot_v4.7.2-stable_win64.exe --headless ...` call returns "requires approval"), so GUT cannot run and GDScript changes cannot be verified. Human: allow that command in `.claude/settings.local.json` (Bash permission for the Godot exe), then re-run T2.2. Remaining work: make era_scene emit `era_completed` after the end card; emit echo tags `prehistoric:taught_fire`/`shamed_culprit` through `GameState.add_timeline_event`; wire hub + main.gd flow; add a GUT test for echoes (fire legend). portal_hub.gd, timeline.gd, inner_voice.gd and prehistoric.tscn already exist from earlier runs, but they are not tested.
- (resolved 29 Nov) T2.3 blocker was stale: Godot is allowed now (T2.2/T2.4/T2.5 ran GUT fine). Do T2.3 normally. Plan: ESC opens Settings (settings_panel exists, not bound to a key); `_on_phone` also calls InnerVoice.on_anachronism(era_id); router.talk maps modern words (موبايل/تليفون/فيسبوك/انترنت...) to show_phone; add a GUT test.
- (resolved 29 Nov) T3.1 now uses a Python Playwright script instead of the MCP; see the task.
