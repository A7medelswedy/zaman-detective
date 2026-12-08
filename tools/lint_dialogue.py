"""V16.3: deterministic writing-quality lint for every player-visible line.

Scans the offline bank (game/data/offline/*.json), era content (clues, premises,
history notes, quiz, papers), the inner-voice lines (content/meta/meta.yaml and
game/scripts/ui/inner_voice.gd) and reports measurable problems:

  foreign    Latin letters inside an Arabic line (not allowed in player text)
  dup_npc    the same line repeated inside one NPC's bank
  dup_cross  the same line used by two different NPCs (generic, not in character)
  era_word   a word that does not exist in that era (modern or later-era titles)
  register   a prehistoric line using words the stone-age register should not know
  short      an NPC line under 12 characters (too thin to carry a voice)

Usage:  python tools/lint_dialogue.py [--json out.json] [--md docs/DIALOGUE_AUDIT.md]
Exit code is 0 always; the numbers are the report (a gate can read --json).
"""
from __future__ import annotations

import argparse
import json
import pathlib
import re
import sys
from collections import defaultdict

import yaml

ROOT = pathlib.Path(__file__).resolve().parent.parent
LATIN = re.compile(r"[A-Za-z]{2,}")
AR = re.compile(r"[؀-ۿ]")

# Words that betray the wrong era when an NPC says them. Inner voice (2026) is exempt.
MODERN = ["موبايل", "تليفون", "انترنت", "إنترنت", "كهربا", "كهرباء", "عربية", "عربيات", "سيارة", "أوكي",
          "اوكي", "باي", "مرسي", "ميرسي", "تمام يا", "بوليس", "ظابط", "ضابط", "محامي", "بنك", "فلوس كاش",
          "جنيه", "ساعة يد", "تاكسي", "قطر", "صورة فوتو", "كاميرا", "تلفزيون", "راديو"]
LATER_TITLES = ["باشا", "بيه", "أفندي", "افندي", "هانم", "بيه", "سعادتك", "حضرتك"]
# Later-religion / later-state words that an ancient NPC cannot know.
ANCIENT_ONLY_BAN = ["إن شاء الله", "ان شاء الله", "الحمد لله", "والله", "سبحان", "مسجد", "جامع", "قاضي", "دينار",
                    "درهم", "خليفة", "سلطان", "شيخ"]
PREHISTORIC_BAN = ["فرعون", "معبد", "بردي", "بردية", "كتابة", "مكتوب", "كتب", "نحاس", "معدن", "عملة", "ذهب",
                   "ملك", "قصر", "مدينة", "شارع", "سوق", "ساعة", "دقيقة", "أسبوع", "شهر"]
ERA_BANS = {
    "prehistoric": MODERN + LATER_TITLES + ANCIENT_ONLY_BAN,
    "pharaonic": MODERN + LATER_TITLES + ANCIENT_ONLY_BAN,
    "fatimid": MODERN + LATER_TITLES,
}
ERAS = ["prehistoric", "pharaonic", "fatimid"]


def _has_word(text: str, w: str) -> bool:
    """Whole-word match that allows the Arabic clitics و ف ب ل and the article ال."""
    pat = r"(?<![؀-ۿ])(?:[وفبلك]?(?:ال)?)" + re.escape(w) + r"(?![؀-ۿ])"
    return re.search(pat, text) is not None


def _norm(s: str) -> str:
    s = re.sub(r"[ً-ْـ]", "", s)  # harakat, tatweel
    s = re.sub(r"[إأآ]", "ا", s).replace("ى", "ي").replace("ة", "ه")
    return re.sub(r"[^\w\s]", "", s).strip()


def _strings(x):
    if isinstance(x, str):
        yield x
    elif isinstance(x, list):
        for i in x:
            yield from _strings(i)
    elif isinstance(x, dict):
        for v in x.values():
            yield from _strings(v)


def bank_lines(era: str) -> list[tuple[str, str, str]]:
    """(npc, intent, line) for every NPC line in the era's offline bank."""
    d = json.loads((ROOT / "game/data/offline" / f"{era}.json").read_text(encoding="utf-8"))
    out = []
    for npc, intents in d.get("npcs", {}).items():
        for intent, val in intents.items():
            for line in _strings(val):
                if AR.search(line):
                    out.append((npc, intent, line))
    for key in ("exhausted", "locked", "fact_lines"):
        for npc, line in d.get(key, {}).items():
            for s in _strings(line):
                out.append((npc, key, s))
    return out


def content_lines(era: str) -> list[tuple[str, str]]:
    """(where, text) for clue texts, premises, history notes, quiz and papers."""
    d = yaml.safe_load((ROOT / "content/eras" / f"{era}.yaml").read_text(encoding="utf-8"))
    out = []
    cases = [d.get("fallback_case", {})] + list(d.get("extra_cases", []) or [])
    for c in cases:
        cid = c.get("id", "main")
        for k in ("title", "premise", "history_note"):
            if isinstance(c.get(k), str):
                out.append((f"{cid}.{k}", c[k]))
        for cl in c.get("clues", []) or []:
            out.append((f"{cid}.clue.{cl.get('id')}", cl.get("text", "")))
    if isinstance(d.get("history_note"), str):
        out.append(("history_note", d["history_note"]))
    for k in ("quiz", "papers", "flashbacks"):
        for s in _strings(d.get(k)):
            if AR.search(s):
                out.append((k, s))
    return out


def inner_voice_lines() -> list[tuple[str, str]]:
    out = []
    meta = yaml.safe_load((ROOT / "content/meta/meta.yaml").read_text(encoding="utf-8"))

    def walk(x, path):
        if isinstance(x, dict):
            for k, v in x.items():
                walk(v, f"{path}.{k}" if path else str(k))
        elif isinstance(x, list):
            for i, v in enumerate(x):
                walk(v, f"{path}[{i}]")
        elif isinstance(x, str) and "inner_voice" in path and AR.search(x):
            out.append((f"meta:{path}", x))

    walk(meta, "")
    gd = (ROOT / "game/scripts/ui/inner_voice.gd").read_text(encoding="utf-8")
    for n, line in enumerate(gd.splitlines(), 1):
        if line.lstrip().startswith("#"):
            continue
        for s in re.findall(r'"((?:[^"\\\n]|\\.)*)"', line):
            if AR.search(s):
                out.append((f"inner_voice.gd:{n}", s))
    return out


def lint() -> dict:
    issues: dict[str, list] = defaultdict(list)
    counts = {"bank_lines": 0, "content_lines": 0, "inner_voice_lines": 0}
    per_npc: dict[str, int] = defaultdict(int)
    for era in ERAS:
        lines = bank_lines(era)
        counts["bank_lines"] += len(lines)
        seen_npc: dict[tuple, str] = {}
        seen_any: dict[str, str] = {}
        for npc, intent, line in lines:
            where = f"{era}/{npc}/{intent}"
            n = _norm(line)
            if LATIN.search(line):
                issues["foreign"].append((where, line))
            for w in ERA_BANS[era]:
                if _has_word(line, w):
                    issues["era_word"].append((where, f"[{w.strip()}] {line}"))
                    per_npc[f"{era}/{npc}"] += 1
                    break
            if era == "prehistoric" and intent not in ("modern_word", "show_phone", "injection"):
                for w in PREHISTORIC_BAN:
                    if _has_word(line, w):
                        issues["register"].append((where, f"[{w.strip()}] {line}"))
                        per_npc[f"{era}/{npc}"] += 1
                        break
            if len(n) < 12 and intent != "exhausted":
                issues["short"].append((where, line))
            if (npc, n) in seen_npc and n:
                issues["dup_npc"].append((where, line))
                per_npc[f"{era}/{npc}"] += 1
            seen_npc[(npc, n)] = intent
            other = seen_any.get(n)
            if other and other != npc and n:
                issues["dup_cross"].append((where, f"(also {other}) {line}"))
                per_npc[f"{era}/{npc}"] += 1
            seen_any.setdefault(n, npc)
        for where, text in content_lines(era):
            counts["content_lines"] += 1
            if LATIN.search(text):
                issues["foreign"].append((f"{era}:{where}", text))
    for where, text in inner_voice_lines():
        counts["inner_voice_lines"] += 1
        if LATIN.search(re.sub(r"\[/?[a-z_]+(=[^\]]*)?\]|%[sd]|\n", "", text)):
            issues["foreign"].append((where, text))
    summary = {k: len(v) for k, v in sorted(issues.items())}
    for k in ("foreign", "dup_npc", "dup_cross", "era_word", "register", "short"):
        summary.setdefault(k, 0)
    return {"counts": counts, "summary": summary, "worst_npcs": dict(sorted(per_npc.items(), key=lambda kv: -kv[1])[:10]),
            "issues": {k: v for k, v in issues.items()}}


def to_md(r: dict, title: str) -> str:
    lines = [f"## {title}", "", "| check | count |", "|---|---|"]
    lines += [f"| {k} | {v} |" for k, v in r["summary"].items()]
    lines += ["", f"Scanned: {r['counts']}", "", "Worst NPCs (issue count): "
              + ", ".join(f"{k} {v}" for k, v in r["worst_npcs"].items()), ""]
    return "\n".join(lines)


def main() -> None:
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    ap.add_argument("--show", default="", help="comma list of checks to print in full")
    a = ap.parse_args()
    r = lint()
    print(json.dumps({"counts": r["counts"], "summary": r["summary"], "worst_npcs": r["worst_npcs"]}, ensure_ascii=False))
    for k in filter(None, a.show.split(",")):
        for where, text in r["issues"].get(k, []):
            print(f"{k}\t{where}\t{text[:140]}")
    if a.json:
        pathlib.Path(a.json).write_text(json.dumps(r, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
