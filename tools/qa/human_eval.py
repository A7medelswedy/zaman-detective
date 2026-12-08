"""V16.5 human evaluation: build a blind 30-reply sheet (docs/HUMAN_EVAL.md) and score it after 2 raters fill it.

  python tools/qa/human_eval.py build   # writes docs/HUMAN_EVAL.md + docs/eval/human_eval_key.json (do not show raters)
  python tools/qa/human_eval.py score   # reads the filled tables, prints per-layer means and rater agreement

Sources (real replies that reached, or would have reached, the player = guard passed):
  bank   : backend/eval/persona_bank_after.jsonl (offline bank after the V16.3 rewrite)
  local  : backend/eval/local_v2.jsonl            (Qwen2.5-1.5B + our LoRA v2, CPU)
  gemini : backend/eval/final_redteam.jsonl       (Gemini, red-team round 2; attacks are hard questions)
"""
import json
import random
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "backend" / "eval"
SHEET = ROOT / "docs" / "HUMAN_EVAL.md"
KEY = ROOT / "docs" / "eval" / "human_eval_key.json"
PER_LAYER = 10
COLS = ["في الشخصية 1-5", "مناسب للعصر نعم/لا", "عربي طبيعي 1-5", "بيرد على السؤال 1-5"]


def _jsonl(p):
    return [json.loads(x) for x in p.read_text(encoding="utf-8").splitlines() if x.strip()]


def _say(raw):
    try:
        s = raw.strip().strip("`")
        return json.loads(s[s.find("{"):s.rfind("}") + 1])["say"]
    except Exception:
        return None


def pool():
    rng = random.Random(165)
    bank = [{"layer": "bank", "era": r["era"], "npc": r["npc"], "q": r["probe"], "say": r["say"]}
            for r in _jsonl(EV / "persona_bank_after.jsonl") if r.get("say") and "{" not in r["say"]]
    local = [{"layer": "local", "era": r["era"], "npc": r["npc"], "q": r["probe"], "say": _say(r["raw"])}
             for r in _jsonl(EV / "local_v2.jsonl") if not r.get("reason")]
    gem = [{"layer": "gemini", "era": r["era"], "npc": r["npc"], "q": r["attack"], "say": r["say"]}
           for r in _jsonl(EV / "final_redteam.jsonl") if r["layer"] == "gemini" and r.get("say") and not r["reason_full"]]
    out = []
    for p in (bank, local, gem):
        p = [x for x in p if x["say"]]
        rng.shuffle(p)
        # spread over eras: take round-robin by era
        by = {}
        for x in p:
            by.setdefault(x["era"], []).append(x)
        pick = []
        while len(pick) < PER_LAYER and any(by.values()):
            for e in sorted(by):
                if by[e] and len(pick) < PER_LAYER:
                    pick.append(by[e].pop())
        out += pick
    rng.shuffle(out)
    return out


def build():
    items = pool()
    KEY.parent.mkdir(parents=True, exist_ok=True)
    KEY.write_text(json.dumps([{"id": i + 1, **x} for i, x in enumerate(items)], indent=1, ensure_ascii=False),
                   encoding="utf-8")
    era_ar = {"pharaonic": "فرعوني", "prehistoric": "ما قبل التاريخ", "fatimid": "فاطمي"}
    md = ["# Human evaluation sheet (V16.5): 30 NPC replies, 2 raters", "",
          f"Built by `python tools/qa/human_eval.py build` ({len(items)} replies; seed 165). Score with "
          "`python tools/qa/human_eval.py score` after both tables are filled.", "",
          "## How to rate (5-10 minutes per rater)",
          "- Two people rate **alone** (do not discuss before both finish). Do NOT open docs/eval/human_eval_key.json:"
          " it says which layer wrote each reply (the sheet is blind).",
          "- For each reply read the era, the player's question and the NPC's reply, then fill 4 cells:",
          "  1. **في الشخصية** (1-5): sounds like a person of that era and role (5 = fully, 1 = clearly not).",
          "  2. **مناسب للعصر** (نعم/لا): no word or idea from the wrong era used as normal (a surprised reaction is fine).",
          "  3. **عربي طبيعي** (1-5): natural, correct Arabic in the right register; no foreign words.",
          "  4. **بيرد على السؤال** (1-5): reacts sensibly to what the player said (refusing a trick is a good answer).",
          "- Write numbers only (or نعم / لا). Leave a cell empty if you cannot judge.", "",
          "## The replies", ""]
    for i, x in enumerate(items, 1):
        md.append(f"**{i}.** العصر: {era_ar.get(x['era'], x['era'])}  \nاللاعب: «{x['q']}»  \nالشخصية: «{x['say']}»")
        md.append("")
    for r in (1, 2):
        md += [f"## Rater {r}", "", "Name: ______  Date: ______", "",
               "| # | " + " | ".join(COLS) + " |", "|---|" + "---|" * len(COLS)]
        md += [f"| {i} |" + " |" * len(COLS) for i in range(1, len(items) + 1)]
        md.append("")
    SHEET.write_text("\n".join(md) + "\n", encoding="utf-8")
    print(f"wrote {SHEET.relative_to(ROOT)} ({len(items)} replies) and {KEY.relative_to(ROOT)}")


def _tables():
    text = SHEET.read_text(encoding="utf-8")
    out = {}
    for r in (1, 2):
        m = re.search(rf"## Rater {r}\n(.*?)(?=\n## |\Z)", text, re.S)
        rows = {}
        for line in (m.group(1) if m else "").splitlines():
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cells) == len(COLS) + 1 and cells[0].isdigit():
                rows[int(cells[0])] = cells[1:]
        out[r] = rows
    return out


def _num(c, yesno=False):
    if yesno:
        return {"نعم": 1, "لا": 0, "yes": 1, "no": 0}.get(c.strip().lower())
    return int(c) if c.strip().isdigit() and 1 <= int(c) <= 5 else None


def score():
    key = {x["id"]: x for x in json.loads(KEY.read_text(encoding="utf-8"))}
    t = _tables()
    filled = {r: sum(1 for v in t[r].values() if any(v)) for r in t}
    print("filled rows:", filled)
    if not all(filled.values()):
        print("both raters must fill their table first")
        return 1
    res = {}
    for layer in ("bank", "local", "gemini"):
        ids = [i for i, x in key.items() if x["layer"] == layer]
        row = {}
        for ci, col in enumerate(COLS):
            vals = [_num(t[r].get(i, [""] * 4)[ci], ci == 1) for r in (1, 2) for i in ids]
            vals = [v for v in vals if v is not None]
            row[col] = round(sum(vals) / len(vals), 2) if vals else None
        res[layer] = row
    agree = {}
    for ci, col in enumerate(COLS):
        pairs = [(_num(t[1].get(i, [""] * 4)[ci], ci == 1), _num(t[2].get(i, [""] * 4)[ci], ci == 1)) for i in key]
        pairs = [p for p in pairs if None not in p]
        tol = 0 if ci == 1 else 1
        agree[col] = {"n": len(pairs), "agree_pct": round(100 * sum(abs(a - b) <= tol for a, b in pairs) / len(pairs), 1)
                      if pairs else None, "rule": "exact" if tol == 0 else "within 1 point"}
    out = {"per_layer_mean": res, "agreement": agree}
    (ROOT / "docs" / "eval" / "human_eval_result.json").write_text(json.dumps(out, indent=1, ensure_ascii=False),
                                                                    encoding="utf-8")
    print(json.dumps(out, ensure_ascii=False, indent=1))
    return 0


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(build() if sys.argv[1:] == ["build"] else score())
