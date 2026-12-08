# Judge review V20 (8 Dec 2026, strict, before the 9 Dec 12:00 freeze)

Two read-only reviewers: a judge panel on the official criteria, and a UI/UX pass on the V19 screens
(docs/screens/v19). Scores are the panel's opinion, not measurements. Fixes are ranked by points per hour.

## Scores (1-10, weighted)
| Criterion | Weight | Score | Weighted | Strict judge would say |
|---|---|---|---|---|
| Innovation | 20 | 8 | 16 | "LLM for language, code for truth" + Guard Inspector are real; LLM-NPC detectives exist, the edge is the guaranteed-fair puzzle |
| Technical Excellence | 20 | 8 | 16 | GUT 356/356, pytest 144+41, 16/16 faults absorbed; no hosted backend, 3D web build 291 MB |
| AI Methodology | 20 | 7 | 14 | ablation + red team + own QLoRA model; but one LLM judge only, empty human eval, persona 2.37/5, local p95 16.1 s |
| Real-world Impact | 15 | 5 | 7.5 | impact asserted (sources, learning report), never measured with players |
| Scalability | 10 | 7 | 7 | YAML -> validator -> JSON pipeline, stateless backend, CPU model; cases hand-authored |
| User Experience | 10 | 6 | 6 | RTL, chips, hints; many hotkeys, slow local replies, only era 1 browser-QA'd |
| Presentation | 5 | 4 | 2 | PDF cover placeholders, video not recorded, JUDGE_DEFENSE has [X] |
| **Total** | | | **68.5** | ~78 reachable with the fixes below |

Award chances (0-10): Generative AI 5, Social Impact 3, Arabic AI 6, Innovation 6, Committee Choice 4.

Track 1 keywords: intelligent virtual characters YES; adaptive gameplay PARTIAL (echoes, trust gates, mercy
endings, no skill adaptation); procedural content generation WEAK (dialogue + seeded mini-games only);
immersive experiences YES.

Story: plotted end to end (hook, rising stakes, the Archivist reveal, 2 mercy-gated endings). The hook is not
clear in 30 s: show the first crime and "the AI cannot cheat" inside 0:20 of the video.
Fun: free text is optional (chips + pick-based confront/court), so a judge asks "why an LLM?". Replay: 2 endings,
rank, mercy choices; cases are fixed.

## Rule risks (human)
1. Team size: done, 3 students from 2 universities, both faculty approvals signed (names on the proposal cover and README). Supervisor still to be named in the form.
2. Faculty letter, video, demo URL and GitHub link are still missing on the cover.
3. The official template still shows a 3-minute video; confirm the 5-minute limit officially.

## Fix list (ranked by points per hour; status updated as fixes land)
| # | Fix | Area | Effort | Status |
|---|---|---|---|---|
| 1 | Chat box P0s: greeting shown on open, suggestions in their own row (never cut), confront outlined in era accent | UX | S | done (V20) |
| 2 | One offline-bank number everywhere (986, docs/eval/offline_bank_v19.json); clean JUDGE_DEFENSE placeholders and unbacked claims | Honesty | S | done (d4385cd, 18720c7) |
| 3 | Proposal cover: 5-minute video label, file name; PCG wording (no "cases generated") | Presentation | S | done (d4385cd) |
| 4 | Typed-topic secrets: one bonus fact per NPC unlocked only by typing a topic (no chip), "سؤال ذكي" | AI / fun | M | done (71028e2): 20 facts, typed only, validator + 9 tests |
| 5 | Local model smarter and freer: voice card per character, freedom rule, before/after eval | AI Methodology | M | done (810b637): GPU p50/p95 2.2/2.7 s, 100% guard pass; card alone did not raise persona (2.41 -> 2.22), so item 12 trains it in |
| 6 | UI P0/P1: arrival screen crowding, intro card era order + dialect, finale speaker styling, case board title (no "دم/ميت"), digits | UX | S-M | done (045812f, 25330c0, 315fdae) |
| 7 | Achievements tied to the theme (no phone, merciful everywhere, no wrong accusation) | Gamification | S | done (045812f): 5 badges, accusation needs grounds |
| 8 | Deploy backend (render.yaml) and set WEB_BACKEND so strangers see live AI | Demo | M | needs owner's Render account |
| 9 | Seeded case variants re-proven by the validator (PCG + replay) | Innovation | L (3 h) | if time |
| 10 | Human eval (2 raters, 30 replies) and a mini pilot quiz (6-10 players) | AI / Impact | M | needs people |
| 11 | game-qa browser pass of the V19 web build, all 3 eras | Tech | S | done (2c53c51): no P0, all 7 P1 fixed |
| 12 | v3 LoRA (ship only if it beats v2 on the same eval) | AI Methodology | L | training (8,876 rows; restarted with checkpoints after a power loss) |
