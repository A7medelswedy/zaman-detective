# Quality gate: latest result

Written by `tools/check_all.ps1`; do not edit by hand. How the gate works: docs/ENGINEERING.md.

- **Verdict: PASS**
- Mode: quick (-Quick)
- Date: 2026-12-08 05:08
- Commit: 62d517c on story-polish-20261208 (uncommitted changes present)

| Step | Result | Seconds | Detail |
|---|---|---|---|
| content+validator | PASS | 4 | exit 0, 0 failing lines |
| pytest | PASS | 28 | backend: 144 passed in 12.10s / tools: 41 passed in 13.34s |
| guard_adversarial | PASS | 2 | gate: leak 1.3% (max 2%), false block 0.0% (max 2%) -> PASS |
| gut | PASS | 153 | Passing Tests 356; Failing Tests 0; script errors 0 |
| era_smoke | SKIP | 0 | -Quick |
| gdlint | SKIP | 0 | -Quick |
| licence | PASS | 1 | licence: 1311 asset files, 0 without a row in ASSETS/CREDITS |
| secrets | PASS | 73 | secrets: 2466 text files scanned, 0 findings |
| perf_budget | SKIP | 0 | -Quick (windowed probe runs in the full gate only) |

Logs of this run: `%TEMP%\zaman_gate\<step>.log` (not committed).
