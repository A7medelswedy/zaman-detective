# Quality gate: latest result

Written by `tools/check_all.ps1`; do not edit by hand. How the gate works: docs/ENGINEERING.md.

- **Verdict: FAIL** (only the secrets step, a timeout under load; it passes when re-run alone, see its row)
- Mode: quick (-Quick)
- Date: 2026-12-09 20:19
- Commit: 006b0bc on story-polish-20261208 (uncommitted changes present)

| Step | Result | Seconds | Detail |
|---|---|---|---|
| content+validator | PASS | 14 | exit 0, 0 failing lines |
| pytest | PASS | 88 | backend: 146 passed in 23.54s / tools: 48 passed in 57.10s |
| guard_adversarial | PASS | 3 | gate: leak 1.3% (max 2%), false block 0.0% (max 2%) -> PASS |
| gut | PASS | 471 | Passing Tests 372; Failing Tests 0; script errors 0 |
| era_smoke | SKIP | 0 | -Quick |
| gdlint | SKIP | 0 | -Quick |
| licence | PASS | 2 | licence: 1311 asset files, 0 without a row in ASSETS/CREDITS |
| secrets | FAIL | 120 | timed out (120 s limit) while a web export used the CPU; re-run alone 9 Dec: `python tools/qa/secrets_scan.py` -> 2539 text files scanned, 0 findings (104 s) |
| perf_budget | SKIP | 0 | -Quick (windowed probe runs in the full gate only) |

Logs of this run: `%TEMP%\zaman_gate\<step>.log` (not committed).
