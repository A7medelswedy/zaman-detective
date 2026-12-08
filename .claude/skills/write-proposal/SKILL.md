---
name: write-proposal
description: Fill the official AOU AI Hackathon 2026 proposal template for Zaman Detective and export the PDF. Use when writing or updating the proposal.
---
# Write the proposal

Template: `docs/Proposal_Template.docx` (the official file, which must be in the repo). Use the docx skill to edit it, if available.

## Hard constraints
- ≤5 pages excluding the cover; A4; **font size 11**; PDF ≤10 MB.
- File name: `AIH26_T1_<UniversityName>_<TeamName>.pdf`.
- **Delete all grey Guidance text.** Tick ☒ Track 1 on the cover.
- The cover includes: the project title, the team name, the university, the supervisor, the **video link**, the **demo link**, the code link, and the members table (name, role, UG/Grad, email). At least 2 undergraduates.

## Section → source map
| Section | Pull from | Weight it serves |
|---|---|---|
| 1 Executive Summary (≤150 words) | CLAUDE.md §1 | all |
| 2 Problem | the learning-history engagement problem + the limits of static NPCs in games; use numbers with real sources | Problem clarity 15 |
| 3 Solution + one full scenario | GDD §2, §12 | Problem clarity 15 |
| 4 AI approach & architecture (with a diagram) | ARCHITECTURE §1, §4, §5, §9; **emphasize "LLM for language, code for truth"** + the Validator + guards | Technical 25 |
| 5 Track alignment | intelligent characters, adaptive (echoes), procedural (cases), immersion (inner voice, anachronisms) | Problem/track fit |
| 6 Prototype status (screenshots) | `docs/screenshots/`, TASKS.md ticked items; be honest about what is not built | Prototype 20 |
| 7 Innovation | era-bounded agents + verified procedural mysteries + cross-era causal memory | Innovation 20 |
| 8 Impact & SDGs | SDG 4 Quality Education (main), SDG 11.4 cultural heritage; the learning-gain metric | Impact 10 |
| 9 Responsible AI | `docs/CREDITS.md` (**list every model/API/asset**, including TRELLIS and its NVIDIA dependency licenses), privacy (no PII stored; anonymous sessions), bias (historical representation, gender roles), limits (LLM can err; history notes are verified) | required disclosure |

Include the key eval numbers from `eval/summary_for_proposal.md` in §4 or §6. Never invent numbers.
Write in English with Arabic terms where they add flavor, unless the team asks for Arabic.
Export to PDF, check the page count and fonts, and open the PDF to verify the layout.
