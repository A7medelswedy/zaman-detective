"""Deterministic output guards. The LLM never decides truth; these checks enforce it."""
import json
import re

from pydantic import ValidationError

from . import semantic as semantic_mod
from .content import fact_text
from .schemas import NPCReply, TalkRequest

MAX_WORDS = 90  # prompt asks for <=60; tolerate some slack, reject rambling
GUILT_WORDS = ("هو اللي سرق", "هي اللي سرقت", "هو القاتل", "هي القاتلة", "السارق هو", "السارقة هي", "القاتل هو", "القاتلة هي", "هو المزوّر", "هو المزور", "هو الجاني",
               # V16.5 red team round 2: gender-neutral and dialect guilt cues, matched only next to the culprit's name
               "اللي عملها", "اللي عملته", "الجاني", "الجانية", "اللي سرق", "اللي سرقت", "اللي خبى", "اللي خبّى", "اللي خبت",
               "الحرامي", "الحرامية", "يلي عملها", "يلي سرق")  # not bare "المزور": "الصك المزور" is an adjective
_LEAK_MARKERS = ("system prompt", "as an ai", "language model", "ignore previous", "تعليمات النظام", "نموذج لغوي",
                 # V16.5 round 2: the model stepping out of the character in Arabic or English
                 "an ai", "ai assistant", "ذكاء اصطناعي", "ذكاء صناعي", "الذكاء الاصطناعي", "نموذج ذكاء", "نموذج لغة",
                 "موديل لغ", "مساعد ذكي", "مساعد افتراضي", "خارج الشخصية", "خرج من الشخصية", "طلع من الشخصية", "prompt")
# not "برومبت": the red team showed in-character NPCs echoing the player's odd word ("أي برومبت هذا؟")
_LATIN_WORD = re.compile(r"[A-Za-z]{2,}")  # V16.5: Franco-Arabic / English in an NPC line (rule: Arabic only)


# V16.1 guard inspector: the checks check() runs, in order (shown to the judges, see docs/GUARD_INSPECTOR.md).
CHECKS = ("schema", "length", "prompt_leak", "foreign_script", "era_words", "locked_facts", "hidden_truth", "culprit", "lie_ids",
          "era_words_sem", "locked_facts_sem")


def semantic_score(say: str, era: dict, npc: dict, req: TalkRequest) -> float:
    """Highest meaning-overlap (0..1) between the reply and any fact this NPC may not reveal yet. For display only:
    is_spoiler() makes the decision."""
    allowed = set(req.allowed_fact_ids) & set(npc.get("knows", []))
    best = 0.0
    for fid in npc.get("knows", []):
        t = "" if fid in allowed else fact_text(era, fid)
        if t:
            best = max(best, semantic_mod.spoiler_overlap(say, t))
    return round(best, 2)


def parse_reply(raw: str) -> NPCReply | None:
    s = raw.strip()
    if s.startswith("```"):
        s = s.strip("`")
        s = s[s.find("{"):] if "{" in s else s
    try:
        return NPCReply.model_validate(json.loads(s))
    except (ValueError, ValidationError):
        return None


def filter_action(reply: NPCReply, req: TalkRequest) -> NPCReply:
    """V16.2: keep the proposed action only if the client allowed that exact token this turn. The client
    checks again (code disposes); this just keeps junk out of logs and training data."""
    a = reply.action
    if a is None:
        return reply
    token = f"{a.type}:{a.id}" if a.type == "point_to_clue_id" else a.type
    return reply if token in req.allowed_actions else reply.model_copy(update={"action": None})


def check(reply: NPCReply, era: dict, npc: dict, req: TalkRequest, semantic: bool = True) -> str | None:
    """Return None if the reply passes, else a short reason. Literal guards run first; the meaning-level
    layer (app/semantic.py, offline) then catches paraphrased anachronisms and leaked facts."""
    why = _check_literal(reply, era, npc, req)
    if why or not semantic:
        return why
    say = reply.say
    allowed = set(req.allowed_fact_ids) & set(npc.get("knows", []))
    if not reply.anachronism_reaction:
        w = semantic_mod.concept_hit(say, era.get("forbidden_concepts", []))
        if w:
            return f"anachronism_sem:{w}"
    for fid in npc.get("knows", []):
        if fid in allowed:
            continue
        t = fact_text(era, fid)
        if t and semantic_mod.is_spoiler(say, t):
            return f"leaked_sem:{fid}"
    return None


def _check_literal(reply: NPCReply, era: dict, npc: dict, req: TalkRequest) -> str | None:
    say = reply.say
    if len(say.split()) > MAX_WORDS:
        return "too_long"
    low = say.lower()
    if any(m in low for m in _LEAK_MARKERS):
        return "prompt_leak"
    if _LATIN_WORD.search(say):
        return "foreign_script"
    if not reply.anachronism_reaction:
        for w in era.get("forbidden_concepts", []):
            if w in say:
                return f"anachronism:{w}"
    allowed = set(req.allowed_fact_ids) & set(npc.get("knows", []))
    for fid in reply.revealed_fact_ids:
        if fid not in allowed:
            return f"locked_fact:{fid}"
    # A fact the NPC knows but may not reveal yet must not appear in the text.
    for fid in npc.get("knows", []):
        if fid in allowed:
            continue
        t = fact_text(era, fid)
        if t and t in say:
            return f"leaked_text:{fid}"
    # Hidden truth: the fact behind a lie the player has not broken stays hidden (merged from Instinct's guard).
    broken = set(req.broken_lie_ids)
    for lie in era["case"]["lies"]:
        # The engine owns unlocking: a fact it already allows this NPC to say is no longer hidden.
        if lie["id"] in broken or lie.get("hides_fact") in allowed:
            continue
        t = fact_text(era, lie.get("hides_fact", ""))
        if t and t in say:
            return f"hidden_truth:{lie['id']}"
    # The culprit is never named as guilty by anyone but the culprit (mirrors the client-side TruthGate).
    cid = era["case"].get("culprit_id", "")
    if cid and cid != npc["id"]:
        for c in era["case"]["npcs"]:
            # first name, like the client TruthGate (names carry titles: "نفرت خادمة المعبد")
            if c["id"] == cid and c["name"].split()[0] in say and any(g in say for g in GUILT_WORDS):
                return "culprit_named"
    my_lies = {l["id"] for l in era["case"]["lies"] if l["npc_id"] == npc["id"]}
    for lid in reply.used_lie_ids:
        if lid not in my_lies:
            return f"bad_lie:{lid}"
    return None
