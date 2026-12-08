"""V16.3: read the voice sheets (content/voices.yaml) and render a compact Arabic voice card for prompts."""
from __future__ import annotations

import functools
import pathlib

import yaml

ROOT = pathlib.Path(__file__).resolve().parent.parent
PATH = ROOT / "content" / "voices.yaml"


@functools.lru_cache(maxsize=1)
def load() -> dict:
    return yaml.safe_load(PATH.read_text(encoding="utf-8"))


def card(npc_id: str) -> str:
    """A few lines that tell a teacher model HOW this NPC talks (never WHAT the case facts are)."""
    d = load()
    v = d["npcs"].get(npc_id)
    if not v:
        return ""
    era = d["eras"].get(v["era"], {})
    j = "، ".join
    return "\n".join([
        "صوت الشخصية (التزم به في كل رد):",
        f"- لغتك: {v['register']}",
        f"- عاداتك في الكلام: {j(v['habits'])}",
        f"- كلمات بتحبها: {j(v['favourite_words'])}",
        f"- عمرك ما تقول: {j(v['never_says'] + era.get('never_say', [])[:8])}",
        f"- لما تكذب: {v['how_lies']}",
        f"- لو سمعت حاجة حديثة: {v['anachronism']}",
        f"- لو حد قل أدبه: {v['rudeness']}",
        f"- مثال لصوتك: {v['sample']}",
    ])


def render_md() -> str:
    """docs/VOICES.md is generated from the YAML so the doc and the prompts never drift."""
    d = load()
    j = "، ".join
    out = ["# Voice sheets (V16.3)", "",
           "Generated from `content/voices.yaml` by `python tools/voices.py`. Edit the YAML, not this file.",
           "Used by: the persona-consistency eval (`backend/eval/persona_eval.py`) and the teacher prompts for",
           "training data (`tools/gen_weak_data.py --voices`).", ""]
    for era_id, e in d["eras"].items():
        out += [f"## {era_id}", "", f"**Era register:** {e['register']}", "",
                f"**Nobody in this era says:** {j(e.get('never_say', []))}", ""]
        for npc_id, v in d["npcs"].items():
            if v.get("era") != era_id:
                continue
            out += [f"### {v.get('name_ar', npc_id)} (`{npc_id}`), {v.get('role_ar', '')}", "",
                    f"- **Register:** {v['register']}",
                    f"- **Habits:** {j(v['habits'])}",
                    f"- **Favourite words:** {j(v['favourite_words'])}",
                    f"- **Never says:** {j(v['never_says'])}",
                    f"- **How they lie:** {v['how_lies']}",
                    f"- **Anachronism:** {v['anachronism']}",
                    f"- **Rudeness:** {v['rudeness']}",
                    f"- **Sample:** {v['sample']}", ""]
    others = [(k, v) for k, v in d["npcs"].items() if v.get("era") not in d["eras"]]
    if others:
        out += ["## Special voices", ""]
        for npc_id, v in others:
            out += [f"### {v.get('name_ar', npc_id)} (`{npc_id}`)", "",
                    f"- **Register:** {v['register']}", f"- **Habits:** {j(v['habits'])}",
                    f"- **Favourite words:** {j(v['favourite_words'])}", f"- **Never says:** {j(v['never_says'])}",
                    f"- **Sample:** {v['sample']}", ""]
    return "\n".join(out)


if __name__ == "__main__":
    (ROOT / "docs" / "VOICES.md").write_text(render_md(), encoding="utf-8")
    print("docs/VOICES.md written:", len(load()["npcs"]), "voices")
