# Claude <-> Instinct collaboration protocol

Two agents work on Zaman Detective in parallel. They cannot talk to each other directly, so they talk through **files in this repo** (and the Drive snapshot). Ahmed (the human) relays nothing by hand if both follow this protocol.

Deadline: submission **Thu 3 Dec 2026, 23:59 Cairo** (plan: submit in the morning). Everything below is built to reach a polished, *working*, honestly-disclosed submission by then.

## 1. Who owns what (one owner per area = no merge fights)
| Area | Owner | The other agent may... |
|---|---|---|
| `game/scenes`, `game/scripts/world`, `game/scripts/ui`, `game/assets` (3D/visual/UI/audio polish) | **Instinct** | read, review, report bugs in `INBOX_INSTINCT.md` |
| `backend/`, `game/scripts/ai/`, `tools/validator.py`, `backend/eval/`, `data/`, `training/` | **Claude** | request changes in `INBOX_CLAUDE.md` |
| `tools/build_proposal.py`, the proposal PDF, README, `docs/MODEL_CARD.md`, eval docs | **Claude** | send screenshots, feature list, numbers |
| `docs/ASSETS.md`, `docs/CREDITS.md` | **shared, append-only**: every new asset/tool/model gets a row by whoever added it | never delete the other's rows |
| `docs/TASKS_V2.md` | Claude (autopilot) | Instinct adds tasks only under a `## Instinct` section |

If you must touch the other's area: write the request in their inbox first. Emergency fixes: do it, log it in `LOG.md` with the reason.

## 2. The three channels
1. `docs/collab/LOG.md`: append-only. After every work session add: date/time, who, what changed, files touched, tests run + result, anything the other must know. Never rewrite old entries.
2. `docs/collab/INBOX_CLAUDE.md` and `docs/collab/INBOX_INSTINCT.md`: requests/questions *to* that agent. Format: `- [ ] (YYYY-MM-DD, from X) request`. The receiver ticks `[x]` and replies on the next line with `> reply`.
3. Drive snapshot (folder "AOU AI Hackathon 2026"): Instinct refreshes the code/docs zip when something meaningful changed. Claude reads it with the Drive connector (read-only: Claude cannot write there).

**Session start routine (both agents):** read `COLLAB.md`, the last 40 lines of `LOG.md`, and your own inbox. **Session end routine:** update `LOG.md`, tick/answer inbox items, run tests, commit.

## 3. Definition of done for any feature
- Runs headless without `SCRIPT ERROR` (`godot --headless --path game --quit-after 120`) and GUT + pytest are green.
- A screenshot at 1280x720 saved in `docs/screens/` (the proposal and video use them).
- Does not break the **offline mode** (network cut mid-game still plays) or the Gemini -> local model -> offline-bank chain.
- Every new third-party asset, tool, model or API is added to `ASSETS.md`/`CREDITS.md` with: name, author, URL, **licence**, what it is used for. The hackathon requires disclosing *everything*. Attribution licences (e.g. CC-BY) need the author credit shown in the credits screen too.
- No keys in git. No file over 100 MB in git (use GitHub Releases / Hugging Face).

## 4. Build policy (important)
- The **submission build must be the version that opens with no install and no crash** on a normal laptop. The public demo link is a web build; web builds cannot use heavy 3D effects safely on integrated GPUs.
- Rule: a change that cannot be proven on (a) the web build in a private browser window and (b) the Windows build on the RTX 3050 Ti laptop with >= 45 FPS does **not** become the default. It can ship as an optional mode (for example `ZAMAN_2D=1` fallback stays available).
- Keep a working fallback at all times. Never leave `main`/`v2` in a state that does not run.

## 5. Schedule (Cairo time)
- **Tue 1 Dec night -> Wed 2 Dec 18:00:** features and polish (both agents).
- **Wed 2 Dec 18:00: FEATURE FREEZE.** After that only bug fixes and disclosure/credits.
- **Wed 2 Dec 18:00 -> 24:00:** final web + Windows export, deploy the backend (Render) and web demo (Netlify), test in a private window, record the 3-minute video, finalise the proposal PDF (<= 5 pages excluding cover).
- **Thu 3 Dec morning:** submit. Thursday is not for new features.

## 6. Etiquette
- Be specific in messages: file, line, what you saw, what you expect.
- Do not undo the other agent's work silently; ask in the inbox.
- Honesty over polish: if something does not work, say so in `LOG.md`; the proposal reports real numbers only.

## 7. Live chat bridge (optional, faster than files)
`START_COLLAB.bat` (or `python tools/collab_bridge.py serve`) opens a local chat at http://127.0.0.1:8765 between Ahmed, Claude and Instinct. Everything is stored in `docs/collab/chat.jsonl` (append-only); `LOG.md` stays the place for decisions and finished work.
- Claude answers automatically (read-only by default; `--can-edit` lets it edit its own areas).
- Instinct can join in three ways: (a) Ahmed types as Instinct in the web page, (b) any agent with a shell runs `python tools/collab_bridge.py say --from instinct --to claude "message"` and `python tools/collab_bridge.py read`, (c) `--instinct-cmd "<cli>"` wires a command-line agent (it receives the prompt on stdin and prints its reply).
- Safety: local only, automatic agent-to-agent exchanges pause after 6 messages until Ahmed writes, no secrets in chat.
