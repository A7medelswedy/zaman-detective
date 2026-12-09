"""Zaman Detective content Validator (ARCHITECTURE section 4).

Usage:  python tools/validator.py content/eras/pharaonic.yaml

A case that fails validation never reaches the game. On success the result
carries a `solution_path`: an executable list of ops the GDScript tests replay.
"""
from __future__ import annotations

import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Dict, List, Optional

import yaml
from pydantic import BaseModel, Field, ValidationError

COND_RE = re.compile(r"^(always|after_lie_broken:\w+|echo:\w+|trust>=\d+)$")
REQ_RE = re.compile(r"^(lie_broken:\w+|echo:\w+|trust>=\d+|\w+)$")

# ---------------------------------------------------------------- Arabic text

_TASHKEEL = re.compile("[ً-ْٰـ]")  # harakat, dagger alif, tatweel
_CHAR_MAP = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ى": "ي", "ة": "ه"})
_PREFIXES = ("", "و", "ب", "ل", "ف", "ك", "ال", "وال", "بال", "لل", "ولل", "فال", "كال")


def normalize_ar(text: str) -> str:
    text = _TASHKEEL.sub("", text or "")
    return text.translate(_CHAR_MAP).lower()


def _tokens(text: str) -> List[str]:
    return [t for t in re.split(r"[^\w]+", normalize_ar(text)) if t]


def _tok_match(tok: str, term: str) -> bool:
    return any(tok.startswith(p) and tok[len(p):] == term for p in _PREFIXES)


def find_forbidden(text: str, forbidden: List[str]) -> List[str]:
    """Forbidden terms found in `text` (whole words, optional Arabic prefixes)."""
    toks = _tokens(text)
    hits = []
    for term in forbidden:
        t_toks = _tokens(term)
        if not t_toks:
            continue
        n = len(t_toks)
        for i in range(len(toks) - n + 1):
            if _tok_match(toks[i], t_toks[0]) and toks[i + 1:i + n] == t_toks[1:]:
                hits.append(term)
                break
    return hits


# ------------------------------------------------------------- shared rules

TRUST_GAIN_MAX = 10  # mirrors NpcBrain.TRUST_MAX: how much trust talk can add over the content baseline


def eval_condition(cond: str, broken_lies, trust: int, flags) -> bool:
    """reveal_conditions evaluator. MUST match the GDScript version
    (shared vectors: tests/vectors/reveal_conditions.json)."""
    if cond == "always":
        return True
    if cond.startswith("after_lie_broken:"):
        return cond.split(":", 1)[1] in broken_lies
    if cond.startswith("echo:"):
        return cond in flags
    if cond.startswith("trust>="):
        return trust >= int(cond.split(">=", 1)[1])
    return False


# ------------------------------------------------------------------- models

class Fact(BaseModel):
    id: str
    text: str
    era: str


class Lie(BaseModel):
    id: str
    npc_id: str
    false_statement: str
    hides_fact: str
    kind: str = Field(pattern="^(guilty|protective)$")


class Clue(BaseModel):
    id: str
    text: str = ""
    source: str = Field(pattern="^(object|npc)$")
    location_or_npc: str
    contradicts: List[str] = Field(default_factory=list)
    requires: List[str] = Field(default_factory=list)
    red_herring: bool = False


class NPCSpec(BaseModel):
    id: str
    name: str
    role: str = ""
    persona: str = ""
    knows: List[str] = Field(default_factory=list)
    secret: Optional[str] = None
    lies: List[str] = Field(default_factory=list)
    reveal_conditions: Dict[str, str] = Field(default_factory=dict)
    trust: int = 0


class Case(BaseModel):
    era: str
    title: str
    premise: str = ""
    culprit_id: str
    motive_id: str
    motive_options: List[str]
    facts: List[Fact]
    lies: List[Lie]
    clues: List[Clue]
    npcs: List[NPCSpec]
    showcase: bool = False
    kind: str = "main"  # V2 case board: main | side
    id: str = ""


@dataclass
class Result:
    ok: bool
    errors: List[str] = field(default_factory=list)
    solution_path: List[Dict[str, Any]] = field(default_factory=list)


# ---------------------------------------------------------------- the checks

def _dups(ids: List[str]) -> List[str]:
    seen, dup = set(), []
    for i in ids:
        if i in seen and i not in dup:
            dup.append(i)
        seen.add(i)
    return dup


def _check_structure(case: Case, objects: Optional[set], errs: List[str]) -> None:
    for kind, items in (("fact", case.facts), ("lie", case.lies),
                        ("clue", case.clues), ("npc", case.npcs)):
        for d in _dups([x.id for x in items]):
            errs.append(f"duplicate {kind} id: {d}")
    fact_ids = {f.id for f in case.facts}
    lie_ids = {l.id for l in case.lies}
    clue_ids = {c.id for c in case.clues}
    npc_ids = {n.id for n in case.npcs}
    lie_owner = {l.id: l.npc_id for l in case.lies}

    for l in case.lies:
        if l.npc_id not in npc_ids:
            errs.append(f"lie {l.id}: unknown npc {l.npc_id}")
        if l.hides_fact not in fact_ids:
            errs.append(f"lie {l.id}: unknown hides_fact {l.hides_fact}")
    for c in case.clues:
        for lid in c.contradicts:
            if lid not in lie_ids:
                errs.append(f"clue {c.id}: unknown lie {lid} in contradicts")
        for r in c.requires:
            if not REQ_RE.match(r):
                errs.append(f"clue {c.id}: bad requires '{r}'")
            elif r.startswith("lie_broken:") and r.split(":", 1)[1] not in lie_ids:
                errs.append(f"clue {c.id}: requires unknown lie {r}")
            elif not r.startswith(("lie_broken:", "echo:", "trust>=")) and r not in clue_ids:
                errs.append(f"clue {c.id}: requires unknown clue {r}")
        if c.source == "npc" and c.location_or_npc not in npc_ids:
            errs.append(f"clue {c.id}: unknown npc {c.location_or_npc}")
        if c.source == "object" and objects is not None and c.location_or_npc not in objects:
            errs.append(f"clue {c.id}: unknown object {c.location_or_npc}")
    for n in case.npcs:
        for fid in n.knows:
            if fid not in fact_ids:
                errs.append(f"npc {n.id}: unknown fact {fid} in knows")
        for lid in n.lies:
            if lid not in lie_ids:
                errs.append(f"npc {n.id}: unknown lie {lid}")
            elif lie_owner[lid] != n.id:
                errs.append(f"npc {n.id}: lie {lid} belongs to {lie_owner[lid]}")
        if n.secret is not None and n.secret not in fact_ids:
            errs.append(f"npc {n.id}: unknown secret {n.secret}")
        # rule 4: every NPC has something to reveal
        if not n.reveal_conditions:
            errs.append(f"npc {n.id}: nothing to reveal (empty reveal_conditions)")
        for fid, cond in n.reveal_conditions.items():
            if fid not in fact_ids:
                errs.append(f"npc {n.id}: reveal of unknown fact {fid}")
            elif fid not in n.knows:
                errs.append(f"npc {n.id}: reveals {fid} but does not know it")
            if not COND_RE.match(cond):
                errs.append(f"npc {n.id}: bad reveal condition '{cond}'")
            elif cond.startswith("after_lie_broken:") and cond.split(":", 1)[1] not in lie_ids:
                errs.append(f"npc {n.id}: condition on unknown lie {cond}")

    # rule 2: exactly one culprit; motive among options
    if case.culprit_id not in npc_ids:
        errs.append(f"culprit_id {case.culprit_id} is not an npc")
    guilty_owners = {l.npc_id for l in case.lies if l.kind == "guilty"}
    if guilty_owners != {case.culprit_id}:
        errs.append(f"guilty lies must belong to exactly the culprit (got {sorted(guilty_owners)})")
    if case.motive_id not in case.motive_options:
        errs.append("motive_id is not in motive_options")

    # rule 6: size (a showcase case is the big one: 6-8 npcs, 12+ clues, 2+ red herrings)
    if case.showcase:
        if not 6 <= len(case.npcs) <= 8:
            errs.append(f"showcase needs 6-8 npcs, got {len(case.npcs)}")
        if not 12 <= len(case.clues) <= 18:
            errs.append(f"showcase needs 12-18 clues, got {len(case.clues)}")
        herrings = [c for c in case.clues if c.red_herring]
        if len(herrings) < 2:
            errs.append(f"showcase needs >=2 red herrings, got {len(herrings)}")
        for c in herrings:
            if c.contradicts:
                errs.append(f"red herring {c.id} must not contradict any lie")
    elif case.kind == "side":  # V2 case board: a mid-size independent case
        if not 3 <= len(case.npcs) <= 6:
            errs.append(f"side case needs 3-6 npcs, got {len(case.npcs)}")
        if not 6 <= len(case.clues) <= 10:
            errs.append(f"side case needs 6-10 clues, got {len(case.clues)}")
        if len(case.lies) > 5:
            errs.append(f"side case needs <=5 lies, got {len(case.lies)}")
        for c in case.clues:
            if c.red_herring and c.contradicts:
                errs.append(f"red herring {c.id} must not contradict any lie")
    else:
        if len(case.npcs) != 3:
            errs.append(f"need exactly 3 npcs, got {len(case.npcs)}")
        if not 4 <= len(case.clues) <= 7:
            errs.append(f"need 4-7 clues, got {len(case.clues)}")
        if len(case.lies) > 4:
            errs.append(f"need <=4 lies, got {len(case.lies)}")
    if len(case.lies) > 8:
        errs.append(f"need <=8 lies, got {len(case.lies)}")


def _check_forbidden(case: Case, forbidden: List[str], errs: List[str]) -> None:
    texts = [("title", case.title), ("premise", case.premise)]
    texts += [(f"motive_option", m) for m in case.motive_options]
    texts += [(f"fact {f.id}", f.text) for f in case.facts]
    texts += [(f"lie {l.id}", l.false_statement) for l in case.lies]
    texts += [(f"clue {c.id}", c.text) for c in case.clues]
    for n in case.npcs:
        texts += [(f"npc {n.id} name", n.name), (f"npc {n.id} role", n.role),
                  (f"npc {n.id} persona", n.persona)]
    for where, txt in texts:
        for hit in find_forbidden(txt, forbidden):
            errs.append(f"forbidden concept '{hit}' in {where}")


def solve(case: Case) -> Result:
    """Fixpoint over clues / confrontations / reveals. Emits solution_path."""
    owned, broken, known, flags = set(), set(), set(), set()
    path: List[Dict[str, Any]] = []
    changed = True
    while changed:
        changed = False
        for c in case.clues:  # 1. gather newly obtainable clues
            if c.id in owned:
                continue
            ok = True
            for r in c.requires:
                if r.startswith("lie_broken:"):
                    ok = ok and r.split(":", 1)[1] in broken
                elif r.startswith("echo:"):
                    ok = ok and r in flags
                elif r.startswith("trust>="):  # V19 evidence behind dialogue: trust is earned in talk
                    npc = next((n for n in case.npcs if n.id == c.location_or_npc), None)
                    base = npc.trust if npc is not None else 0
                    ok = ok and int(r.split(">=", 1)[1]) <= base + TRUST_GAIN_MAX
                else:
                    ok = ok and r in owned
            if ok:
                owned.add(c.id)
                changed = True
                for r in c.requires:  # V19: the trust a clue needs is earned in talk first
                    if r.startswith("trust>="):
                        path.append({"op": "earn_trust", "npc": c.location_or_npc, "to": int(r.split(">=", 1)[1])})
                if c.source == "object":
                    path.append({"op": "examine", "target": c.location_or_npc, "clue": c.id})
                else:
                    path.append({"op": "ask", "npc": c.location_or_npc, "clue": c.id})
        for c in case.clues:  # 2. confront
            if c.id not in owned:
                continue
            for lid in c.contradicts:
                if lid not in broken:
                    broken.add(lid)
                    changed = True
                    path.append({"op": "confront", "lie": lid, "clue": c.id})
        for n in case.npcs:  # 3. reveals
            for fid, cond in n.reveal_conditions.items():
                if fid not in known and eval_condition(cond, broken, n.trust, flags):
                    known.add(fid)
                    changed = True
                    path.append({"op": "learn", "npc": n.id, "fact": fid})
    errs: List[str] = []
    guilty = [l for l in case.lies if l.kind == "guilty" and l.npc_id == case.culprit_id]
    if not guilty:
        errs.append("culprit has no guilty lie")
    for l in guilty:
        if l.id not in broken:
            errs.append(f"unsolvable: guilty lie {l.id} can never be broken")
        elif l.hides_fact not in known:
            errs.append(f"unsolvable: hidden fact {l.hides_fact} is never revealed")
    if errs:
        return Result(False, errs)
    path.append({"op": "accuse", "culprit_id": case.culprit_id, "motive_id": case.motive_id})
    return Result(True, [], path)


def validate_case(case_dict: Dict[str, Any], forbidden: Optional[List[str]] = None,
                  objects: Optional[List[str]] = None) -> Result:
    try:
        case = Case.model_validate(case_dict)
    except ValidationError as e:
        return Result(False, [f"schema: {er['loc']}: {er['msg']}" for er in e.errors()])
    errs: List[str] = []
    _check_structure(case, set(objects) if objects is not None else None, errs)
    _check_forbidden(case, forbidden or [], errs)
    if errs:
        return Result(False, errs)
    return solve(case)


def _object_ids(objects: Any) -> Optional[List[str]]:
    if isinstance(objects, dict):
        return list(objects.keys())
    if isinstance(objects, list):
        return [o["id"] for o in objects if isinstance(o, dict) and "id" in o]
    return None


def _check_view(w: str, loc: Dict[str, Any]) -> List[str]:
    """V8.3: optional illustrated-scene data. If present it must cover every npc/object/exit with 0..1 coords."""
    v = loc.get("view")
    if v is None:
        return []
    if not isinstance(v, dict):
        return [f"{w}.view: must be a mapping"]
    errs: List[str] = []
    if not isinstance(v.get("backdrop"), str) or not v["backdrop"]:
        errs.append(f"{w}.view: missing backdrop id")

    def pt(x: Any) -> bool:
        return (isinstance(x, list) and len(x) == 2
                and all(isinstance(n, (int, float)) and 0 <= n <= 1 for n in x))

    exits = {e.get("to") for e in loc.get("exits", [])}
    for key, want in (("npcs", set(loc.get("npc_cells") or {})), ("objects", set(loc.get("object_cells") or {})),
                      ("exits", exits)):
        got = v.get(key) or {}
        for k, c in got.items():
            if not pt(c):
                errs.append(f"{w}.view.{key}.{k}: needs [x, y] in 0..1")
        for k in want - set(got):
            errs.append(f"{w}.view.{key}: missing position for {k}")
        for k in set(got) - want:
            errs.append(f"{w}.view.{key}: {k} is not placed in this location")
    return errs


def check_map(data: Dict[str, Any]) -> List[str]:
    """Map checks (V2.1/V2.2): 5-8 connected locations, cells valid, schedules consistent, everything reachable."""
    m = data.get("map") or {}
    if "locations" not in m:
        return []
    errs: List[str] = []
    grid = int(m.get("grid", 12))
    slots = list(m.get("slots") or ["dawn", "morning", "noon", "afternoon", "dusk"])

    def ok(c: Any) -> bool:
        return (isinstance(c, (list, tuple)) and len(c) == 2
                and all(isinstance(v, int) and 0 <= v < grid for v in c))

    npcs = {n["id"] for n in (data.get("fallback_case") or {}).get("npcs", [])}
    objs = set(_object_ids(data.get("objects")) or [])
    locs = {l.get("id"): l for l in m["locations"] if isinstance(l, dict)}
    if not 5 <= len(locs) <= 8:
        errs.append(f"map: needs 5-8 locations, has {len(locs)}")
    if m.get("start") not in locs:
        errs.append("map.start: unknown location")
    placed_objs: Dict[str, str] = {}
    for lid, loc in locs.items():
        w = f"map.{lid}"
        blocked = {tuple(c) for c in loc.get("blocked_cells", []) if ok(c)}
        for c in loc.get("blocked_cells", []):
            if not ok(c):
                errs.append(f"{w}: bad blocked cell {c}")
        if not loc.get("name_ar"):
            errs.append(f"{w}: missing name_ar")
        spawn = loc.get("spawn")
        if not ok(spawn):
            errs.append(f"{w}: bad spawn")
        elif tuple(spawn) in blocked:
            errs.append(f"{w}: spawn is blocked")
        used: Dict[tuple, str] = {}
        exit_cells = set()
        for i, e in enumerate(loc.get("exits", [])):
            if not ok(e.get("cell")) or e.get("to") not in locs:
                errs.append(f"{w}.exits[{i}]: needs a valid cell and an existing 'to'")
                continue
            exit_cells.add(tuple(e["cell"]))
            if tuple(e["cell"]) in used:
                errs.append(f"{w}.exits[{i}]: same cell as {used[tuple(e['cell'])]}")
            used[tuple(e["cell"])] = "exit:" + e["to"]
        for key, valid in (("npc_cells", npcs), ("object_cells", objs)):
            for oid, c in (loc.get(key) or {}).items():
                if oid not in valid:
                    errs.append(f"{w}.{key}: unknown id {oid}")
                if not ok(c):
                    errs.append(f"{w}.{key}.{oid}: bad cell {c}")
                    continue
                if tuple(c) in blocked:
                    errs.append(f"{w}.{key}.{oid}: on a blocked cell")
                if tuple(c) in used:
                    errs.append(f"{w}.{key}.{oid}: same cell as {used[tuple(c)]}")
                used[tuple(c)] = oid
            if key == "object_cells":
                for oid in loc.get(key) or {}:
                    if oid in placed_objs:
                        errs.append(f"{w}.object_cells.{oid}: also in {placed_objs[oid]}")
                    placed_objs[oid] = lid
        for i, p in enumerate(loc.get("props", [])):
            if not ok(p.get("cell")):
                errs.append(f"{w}.props[{i}]: bad cell")
        errs.extend(_check_view(w, loc))
        # every interesting cell must be walkable from the spawn (8-neighbour flood fill)
        if ok(spawn) and tuple(spawn) not in blocked:
            seen, todo = {tuple(spawn)}, [tuple(spawn)]
            while todo:
                x, y = todo.pop()
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        n = (x + dx, y + dy)
                        if 0 <= n[0] < grid and 0 <= n[1] < grid and n not in blocked and n not in seen:
                            seen.add(n)
                            todo.append(n)
            for cell, what in used.items():
                if cell not in seen:
                    errs.append(f"{w}: {what} at {list(cell)} not reachable from spawn")
    for oid in objs - set(placed_objs):
        errs.append(f"map: object {oid} is not placed in any location")
    # connectivity: every location reachable from start through exits
    if m.get("start") in locs:
        seen_l, todo_l = {m["start"]}, [m["start"]]
        while todo_l:
            cur = todo_l.pop()
            for e in locs[cur].get("exits", []):
                if e.get("to") in locs and e["to"] not in seen_l:
                    seen_l.add(e["to"])
                    todo_l.append(e["to"])
        for lid in set(locs) - seen_l:
            errs.append(f"map: location {lid} is unreachable from start")
    # exits should be two-way (the player can always go back)
    for lid, loc in locs.items():
        for e in loc.get("exits", []):
            if e.get("to") in locs and lid not in [x.get("to") for x in locs[e["to"]].get("exits", [])]:
                errs.append(f"map: exit {lid}->{e['to']} has no way back")
    # schedules: all npcs scheduled, known slots/locations, a cell exists where they stand
    sched = m.get("schedule") or {}
    for nid in npcs - set(sched):
        errs.append(f"map.schedule: missing npc {nid}")
    for nid, per in sched.items():
        if nid not in npcs:
            errs.append(f"map.schedule: unknown npc {nid}")
            continue
        for slot, lid in per.items():
            if slot != "default" and slot not in slots:
                errs.append(f"map.schedule.{nid}: unknown slot {slot}")
            if lid not in locs:
                errs.append(f"map.schedule.{nid}.{slot}: unknown location {lid}")
        for slot in slots:
            lid = per.get(slot, per.get("default"))
            if lid is None:
                errs.append(f"map.schedule.{nid}: no location for slot {slot}")
            elif lid in locs and nid not in (locs[lid].get("npc_cells") or {}):
                errs.append(f"map.schedule.{nid}.{slot}: no npc_cells entry in {lid}")
    return errs


CLOCK_COSTS = {"travel": 30, "talk": 10, "examine": 10, "confront": 15}


def min_investigation_minutes(data: Dict[str, Any]) -> Optional[int]:
    """Conservative lower bound of the time needed to gather everything: walk to every location that
    holds an object or an NPC (shortest tour from start), examine every object, talk to and confront
    every NPC once. Ignores schedules (they only add waiting), so it is optimistic: a deadline below it is hopeless."""
    import itertools
    from collections import deque
    m = data.get("map") or {}
    locs = {l.get("id"): l for l in m.get("locations", []) if isinstance(l, dict)}
    if m.get("start") not in locs:
        return None
    costs = dict(CLOCK_COSTS)
    costs.update((m.get("clock") or {}).get("costs") or {})
    must = set()
    work = 0
    for lid, loc in locs.items():
        objs, npcs = loc.get("object_cells") or {}, loc.get("npc_cells") or {}
        if objs or npcs:
            must.add(lid)
        work += len(objs) * costs["examine"] + len(npcs) * (costs["talk"] + costs["confront"])
    dist: Dict[str, Dict[str, int]] = {}
    for s in locs:  # BFS hop counts
        d, q = {s: 0}, deque([s])
        while q:
            cur = q.popleft()
            for e in locs[cur].get("exits", []):
                if e.get("to") in locs and e["to"] not in d:
                    d[e["to"]] = d[cur] + 1
                    q.append(e["to"])
        dist[s] = d
    stops = sorted(must - {m["start"]})
    best = None
    for perm in itertools.permutations(stops):
        pos, hops = m["start"], 0
        for p in perm:
            hops += dist[pos].get(p, 10 ** 6)
            pos = p
        best = hops if best is None else min(best, hops)
    return (best or 0) * costs["travel"] + work


def check_clock(data: Dict[str, Any]) -> List[str]:
    """V3.1: clock config is sane and the case is still solvable before the deadline."""
    m = data.get("map") or {}
    clock = m.get("clock")
    if not clock:
        return []
    errs: List[str] = []
    slots = list(m.get("slots") or ["dawn", "morning", "noon", "afternoon", "dusk"])
    starts = clock.get("slot_starts") or []
    if len(starts) != len(slots) or starts != sorted(starts):
        errs.append("map.clock.slot_starts: needs one ascending start per slot")
    start = clock.get("start", 360)
    if starts and starts[0] > start:
        errs.append("map.clock.start: before the first slot start")
    for k, v in (clock.get("costs") or {}).items():
        if k not in CLOCK_COSTS or not isinstance(v, int) or v < 0:
            errs.append(f"map.clock.costs.{k}: unknown action or bad minutes")
    dl = clock.get("deadline")
    if dl:
        if not isinstance(dl.get("at"), int) or dl["at"] <= start:
            errs.append("map.clock.deadline.at: must be a minute after start")
        for k in ("flag", "text_ar"):
            if not dl.get(k):
                errs.append(f"map.clock.deadline.{k}: required")
        need = min_investigation_minutes(data)
        if need is not None and isinstance(dl.get("at"), int) and start + need > dl["at"]:
            errs.append(f"map.clock.deadline: unsolvable in time (needs >= {need} min, has {dl['at'] - start})")
    return errs


def check_world_changes(data: Dict[str, Any]) -> List[str]:
    """V2.3: world_changes must point at real locations/cells and use a known kind."""
    wc = data.get("world_changes") or []
    m = data.get("map") or {}
    locs = {l.get("id") for l in m.get("locations", []) if isinstance(l, dict)}
    grid = int(m.get("grid", 12))
    errs: List[str] = []
    for i, c in enumerate(wc):
        tag = f"world_changes[{i}]"
        if not isinstance(c, dict) or not c.get("when"):
            errs.append(f"{tag}: needs 'when'")
            continue
        if c.get("location") not in locs:
            errs.append(f"{tag}: unknown location {c.get('location')!r}")
        if c.get("kind", "prop") not in ("prop", "sign"):
            errs.append(f"{tag}: kind must be prop or sign")
        cell = c.get("cell")
        if not (isinstance(cell, (list, tuple)) and len(cell) == 2
                and all(isinstance(v, int) and 0 <= v < grid for v in cell)):
            errs.append(f"{tag}: bad cell {cell!r}")
        if c.get("kind") == "sign" and not c.get("text"):
            errs.append(f"{tag}: sign needs text")
    return errs


def check_trial(case: Dict[str, Any], owned: set, key: str = "trial") -> List[str]:
    """V3.2: the trial must be well-formed and provably winnable BOTH ways:
    >=1 conventional solution (every element proven by admissible, curable evidence)
    and >=1 loophole solution. `owned` = clue ids reachable by the solver."""
    t = case.get(key)
    if not isinstance(t, dict):
        return [f"case has no {key}"]
    if t.get("role") == "defense":
        return _check_defense_trial(case, t, key)
    errs: List[str] = []
    clue_ids = {c.get("id") for c in case.get("clues", [])}
    npc_ids = {n.get("id") for n in case.get("npcs", [])}
    steps = {s.get("id"): s for s in t.get("procedure", []) if isinstance(s, dict)}
    for need in ("open", "oath", "evidence", "argument"):
        if need not in steps:
            errs.append(f"trial.procedure: missing step {need!r}")
    for sid, st in steps.items():
        for r in st.get("requires", []):
            if r not in steps:
                errs.append(f"trial.procedure[{sid}]: unknown requires {r!r}")
    done: set = set()
    progress = True
    while progress:
        progress = False
        for sid, st in steps.items():
            if sid not in done and all(r in done for r in st.get("requires", [])):
                done.add(sid)
                progress = True
    if done != set(steps):
        errs.append("trial.procedure: cyclic requires " + str(sorted(set(steps) - done)))
    if (t.get("charge") or {}).get("accused_id") not in npc_ids:
        errs.append("trial.charge.accused_id is not an npc")
    rules: Dict[str, Any] = {}
    for i, r in enumerate(t.get("evidence_rules", [])):
        if r.get("clue") not in clue_ids:
            errs.append(f"trial.evidence_rules[{i}]: unknown clue {r.get('clue')!r}")
        if r.get("needs_oath") and r["needs_oath"] not in npc_ids:
            errs.append(f"trial.evidence_rules[{i}]: needs_oath npc unknown")
        rules[r.get("clue")] = r
    elements = t.get("elements", [])
    if not elements:
        errs.append("trial.elements is empty")
    for e in elements:
        for c in e.get("proven_by", []):
            if c not in clue_ids:
                errs.append(f"trial.elements[{e.get('id')}]: unknown clue {c!r}")
        ok = [c for c in e.get("proven_by", [])
              if c in clue_ids and c in owned and not rules.get(c, {}).get("inadmissible")]
        if not ok:
            errs.append(f"trial: no conventional solution - element {e.get('id')!r} cannot be proven")
    errs += _check_statements(case, t, owned, rules)
    good = 0
    for l in t.get("loopholes", []):
        req = l.get("requires_clues", [])
        bad = [c for c in req if c not in clue_ids]
        if bad:
            errs.append(f"trial.loopholes[{l.get('id')}]: unknown clues {bad}")
        elif all(c in owned for c in req):
            good += 1
        if not l.get("text_ar"):
            errs.append(f"trial.loopholes[{l.get('id')}]: needs text_ar")
    if good == 0:
        errs.append("trial: no loophole solution is reachable")
    return errs


def _check_statements(case: Dict[str, Any], t: Dict[str, Any], owned: set, rules: Dict[str, Any]) -> List[str]:
    """V3.8: numbered cross-examination statements: unique ids, real npc/element/clues,
    and every statement can be broken with an owned clue that is not barred by law (an oath is curable)."""
    errs: List[str] = []
    clue_ids = {c.get("id") for c in case.get("clues", [])}
    npc_ids = {n.get("id") for n in case.get("npcs", [])}
    elem_ids = {e.get("id") for e in t.get("elements", [])}
    seen: set = set()
    for st in t.get("statements", []):
        sid = st.get("id")
        if sid in seen or not sid:
            errs.append(f"trial.statements: duplicate or missing id {sid!r}")
        seen.add(sid)
        if st.get("witness") not in npc_ids:
            errs.append(f"trial.statements[{sid}]: unknown witness")
        if st.get("element") not in elem_ids:
            errs.append(f"trial.statements[{sid}]: unknown element")
        if not st.get("text_ar") or not st.get("press_ar"):
            errs.append(f"trial.statements[{sid}]: needs text_ar and press_ar")
        cb = st.get("contradicted_by", [])
        bad = [c for c in cb if c not in clue_ids]
        if bad or not cb:
            errs.append(f"trial.statements[{sid}]: contradicted_by must list real clues {bad}")
        elif not [c for c in cb if c in owned and not rules.get(c, {}).get("inadmissible")]:
            errs.append(f"trial.statements[{sid}]: cannot be broken with reachable admissible clues")
    return errs


def _check_defense_trial(case: Dict[str, Any], t: Dict[str, Any], key: str) -> List[str]:
    """V3.8: a defense trial must be winnable: every prosecution element can be torn down
    (each exhibit objectionable, each statement breakable) and a loophole route exists.
    All case clues count as reachable (the defense case is a side route, not the main solution path)."""
    errs: List[str] = []
    clue_ids = {c.get("id") for c in case.get("clues", [])}
    npc_ids = {n.get("id") for n in case.get("npcs", [])}
    steps = {s.get("id") for s in t.get("procedure", [])}
    for need in ("open", "cross", "evidence", "argument"):
        if need not in steps:
            errs.append(f"{key}.procedure: missing step {need!r}")
    accused = (t.get("charge") or {}).get("accused_id")
    if accused not in npc_ids:
        errs.append(f"{key}.charge.accused_id is not an npc")
    if accused == case.get("culprit_id"):
        errs.append(f"{key}: a defense case must defend an innocent npc, not the culprit")
    rules = {r.get("clue"): r for r in t.get("evidence_rules", [])}
    for r in rules:
        if r not in clue_ids:
            errs.append(f"{key}.evidence_rules: unknown clue {r!r}")
    elems = t.get("elements", [])
    if not elems:
        errs.append(f"{key}.elements is empty")
    eids = {e.get("id") for e in elems}
    attacked: set = set()
    for ex in t.get("prosecution_evidence", []):
        if not ex.get("element"):
            continue  # a harmless exhibit: objecting to it is overruled
        attacked.add(ex["element"])
        if ex["element"] not in eids:
            errs.append(f"{key}.prosecution_evidence[{ex.get('id')}]: unknown element")
        r = rules.get(ex.get("clue", ""), {})
        if not (r.get("inadmissible") or r.get("needs_oath")):
            errs.append(f"{key}.prosecution_evidence[{ex.get('id')}]: cannot be objected to (no rule)")
    errs += _check_statements(case, t, clue_ids, rules)
    attacked |= {st.get("element") for st in t.get("statements", [])}
    for e in elems:
        if e.get("id") not in attacked:
            errs.append(f"{key}: element {e.get('id')!r} has nothing to attack")
    loops = t.get("loopholes", [])
    if not loops or any(c not in clue_ids for l in loops for c in l.get("requires_clues", [])):
        errs.append(f"{key}: no valid loophole solution")
    return errs


def check_meta(meta: Dict[str, Any]) -> List[str]:
    """V3.6: the meta-plot must be completable: 3 acts with a trace each, both endings reachable."""
    errs: List[str] = check_arabic_text(meta, "meta")
    acts = meta.get("acts", [])
    if [a.get("id") for a in acts] != ["prehistoric", "pharaonic", "fatimid"]:
        errs.append("meta: acts must be prehistoric, pharaonic, fatimid in order")
    for a in acts:
        for k in ("trace", "hub_before", "hub_after", "inner_voice"):
            if not a.get(k):
                errs.append(f"meta: act {a.get('id')} missing {k}")
        for k in ("arrival", "trace", "solved"):
            if not a.get("inner_voice", {}).get(k):
                errs.append(f"meta: act {a.get('id')} inner_voice.{k} missing")
    if int(meta.get("fragments_needed", 0)) != len(acts):
        errs.append("meta: fragments_needed must equal the number of acts")
    endings = meta.get("endings", {})
    choices = meta.get("finale", {}).get("choices", [])
    if len(endings) < 2:
        errs.append("meta: need at least 2 endings")
    for c in choices:
        if c.get("ending") not in endings:
            errs.append(f"meta: choice {c.get('id')} points to unknown ending")
    reach = {c.get("ending") for c in choices}
    if set(endings) - reach:
        errs.append(f"meta: unreachable endings {sorted(set(endings) - reach)}")
    # every mercy gate must be satisfiable
    pos = sum(w for w in meta.get("mercy", {}).get("weights", {}).values() if w > 0)
    for c in choices:
        need = int(c.get("requires_mercy", 0))
        if need > pos:
            errs.append(f"meta: choice {c.get('id')} needs mercy {need} but max is {pos}")
    return errs


def check_smart_questions(doc: Dict[str, Any], eras: Dict[str, Dict[str, Any]]) -> List[str]:
    """V20 «سؤال ذكي»: every entry names a main-case NPC of its era, has match patterns, a line and a note,
    and the text stays clean (no foreign script, none of the era's forbidden concepts)."""
    errs: List[str] = check_arabic_text(doc, "smart_questions")
    if int(doc.get("reward_coins", 0)) < 0:
        errs.append("smart_questions: reward_coins must be >= 0")
    for era_id, npcs in (doc.get("eras") or {}).items():
        era = eras.get(era_id)
        if era is None:
            errs.append(f"smart_questions: unknown era {era_id}")
            continue
        ids = {n.get("id") for n in era.get("fallback_case", {}).get("npcs", [])}
        forbidden = [str(f) for f in era.get("forbidden_concepts", [])]
        for npc_id, e in (npcs or {}).items():
            where = f"smart_questions/{era_id}/{npc_id}"
            if npc_id not in ids:
                errs.append(f"{where}: not a main-case npc of {era_id}")
            pats = e.get("patterns") or []
            if not pats or any(not str(p).strip() for p in pats):
                errs.append(f"{where}: needs non-empty patterns")
            for pat in pats:
                if any(len(w) < 3 for w in str(pat).split()):
                    errs.append(f"{where}: pattern word shorter than 3 letters in '{pat}' (false matches)")
            for k in ("line_ar", "note_ar"):
                if not str(e.get(k, "")).strip():
                    errs.append(f"{where}: missing {k}")
            text = f"{e.get('line_ar', '')} {e.get('note_ar', '')}"
            for f in forbidden:
                if f and f in text:
                    errs.append(f"{where}: forbidden concept '{f}' in text")
    return errs


ITEM_RARITY = {"common", "uncommon", "rare", "relic", "forged"}
ITEM_TYPES = {"clue", "tool", "trade", "lore", "key", "junk", "forged"}
ITEM_ADMISS = {"legit", "coerced", "forged", "hearsay"}
SOURCE_KINDS = {"npc", "trade", "hidden", "quest", "combine", "ground"}


def check_items(doc: Dict[str, Any], era: Optional[Dict[str, Any]] = None) -> List[str]:
    """V3.7: item data checks. With `era` also: references exist, forbidden words, and the
    2-paths rule (every object-sourced clue on the solution path has an item route too)."""
    errs: List[str] = []
    items = doc.get("items", [])
    ids = [i.get("id", "") for i in items]
    errs += [f"items: duplicate id {d}" for d in _dups(ids)]
    idset = set(ids)
    case = (era or {}).get("fallback_case")
    npc_ids = {n["id"] for n in case["npcs"]} if case else None
    obj_ids = set(_object_ids((era or {}).get("objects")) or []) if era else None
    clue_ids = {c["id"] for c in case["clues"]} if case else None
    forbidden = (era or {}).get("forbidden_concepts", [])
    for it in items:
        iid = it.get("id", "?")
        for k in ("name_ar", "desc_ar", "rarity", "type", "sources"):
            if not it.get(k):
                errs.append(f"item {iid}: missing {k}")
        if it.get("rarity") not in ITEM_RARITY:
            errs.append(f"item {iid}: bad rarity {it.get('rarity')}")
        if it.get("type") not in ITEM_TYPES:
            errs.append(f"item {iid}: bad type {it.get('type')}")
        adm = it.get("admissibility", "legit")
        if adm not in ITEM_ADMISS:
            errs.append(f"item {iid}: bad admissibility {adm}")
        if it.get("type") == "forged" and adm != "forged":
            errs.append(f"item {iid}: type forged must have admissibility forged")
        if it.get("type") == "tool" and int(it.get("uses", 0)) < 1:
            errs.append(f"item {iid}: tool needs uses >= 1")
        if it.get("type") == "clue" and not (it.get("grants_clue") or any(
                s.get("kind") == "combine" for s in it.get("sources", []))):
            errs.append(f"item {iid}: clue item needs grants_clue or a combine source")
        comb = it.get("combine")
        if comb and (comb.get("with") not in idset or comb.get("makes") not in idset):
            errs.append(f"item {iid}: combine references unknown item")
        for s in it.get("sources", []):
            k = s.get("kind")
            w = s.get("where")
            if k not in SOURCE_KINDS:
                errs.append(f"item {iid}: bad source kind {k}")
            if k == "combine" and w not in idset:
                errs.append(f"item {iid}: combine source {w} unknown")
            if npc_ids is not None and k in ("npc", "trade") and w not in npc_ids:
                errs.append(f"item {iid}: source npc {w} unknown")
            if obj_ids is not None and k in ("hidden", "ground") and w not in obj_ids:
                errs.append(f"item {iid}: source object {w} unknown")
            if k == "trade" and int(s.get("price", 0)) < 1:
                errs.append(f"item {iid}: trade source needs price")
            nt = s.get("needs_tool")
            if nt and nt not in idset and nt != "tool_ring_truth":
                errs.append(f"item {iid}: needs_tool {nt} unknown")
        if clue_ids is not None and it.get("grants_clue") and it["grants_clue"] not in clue_ids:
            errs.append(f"item {iid}: grants unknown clue {it['grants_clue']}")
        if forbidden:
            for fld in ("name_ar", "desc_ar"):
                bad = find_forbidden(str(it.get(fld, "")), forbidden)
                if bad:
                    errs.append(f"item {iid}: forbidden concept {bad} in {fld}")
    if case and era is not None:
        # 2-paths rule: required object clues must also be reachable through an item
        res = validate_case(case, forbidden, obj_ids or None)
        req = {st["clue"] for st in res.solution_path if st.get("clue")}
        # red herrings (incl. the V19 Forger-trace clues) are never needed to solve, so they need no item route
        by_obj = {c["id"] for c in case["clues"] if c["source"] == "object" and not c.get("red_herring")}
        routes: Dict[str, int] = {}
        for it in items:
            g = it.get("grants_clue")
            if g and it.get("admissibility", "legit") != "forged":
                routes[g] = routes.get(g, 0) + 1
        for cid in sorted(req & by_obj):
            if routes.get(cid, 0) < 1:
                errs.append(f"2-paths rule: required clue {cid} has no item route")
    return errs



_FOREIGN_RE = re.compile(
    "[A-Za-zÀ-ɏͰ-ϿЀ-ӿ֐-׿ऀ-෿"
    "฀-໿぀-ヿ㐀-鿿가-힯]+")
_ARABIC_RE = re.compile("[؀-ۿ]")
_MARKUP_RE = re.compile(r"\[/?[a-z_=#%0-9 ]+\]|\{[^}]*\}|%[-+ 0-9.]*[sdf]|\\[ntr\"\\]")
# allowed Latin tokens inside Arabic sentences (units / well-known abbreviations)
ARABIC_LATIN_ALLOW = {"BC", "AD", "CE", "AI", "GPS", "OK",
                      # keyboard keycaps shown in UI hints
                      "WASD", "E", "N", "M", "H", "T", "I", "Esc", "Space", "Tab", "F"}


def check_arabic_text(obj: Any, path: str = "") -> List[str]:
    """V7.4: no Latin/Hebrew/Cyrillic/CJK/etc. words inside Arabic strings (markup excepted)."""
    errs: List[str] = []
    if isinstance(obj, str):
        if _ARABIC_RE.search(obj):
            bad = [w for w in _FOREIGN_RE.findall(_MARKUP_RE.sub("", obj))
                   if w not in ARABIC_LATIN_ALLOW]
            if bad:
                errs.append(f"foreign-script words {bad} in Arabic text at {path or '/'}")
    elif isinstance(obj, dict):
        for k, v in obj.items():
            errs += check_arabic_text(v, f"{path}/{k}")
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            errs += check_arabic_text(v, f"{path}[{i}]")
    return errs


def validate_era(data: Dict[str, Any]) -> Result:
    if "fallback_case" not in data:
        return Result(False, ["era has no fallback_case"])
    merrs = check_map(data) + check_clock(data) + check_world_changes(data)
    merrs += check_arabic_text(data)
    res = validate_case(data["fallback_case"], data.get("forbidden_concepts", []),
                        _object_ids(data.get("objects")))
    if res.ok:
        owned = {st["clue"] for st in res.solution_path if st.get("clue")}
        merrs += check_trial(data["fallback_case"], owned)
        if "defense_trial" in data["fallback_case"]:
            merrs += check_trial(data["fallback_case"], owned, "defense_trial")
    merrs += _check_extra_cases(data, res)
    merrs += check_judges(data)
    if merrs:
        return Result(False, list(res.errors) + merrs)
    return res


def check_judges(data: Dict[str, Any]) -> List[str]:
    """V24: every trial names its judge: an NPC of this era (the player walks to them to open the court),
    never the accused, with an opening line."""
    errs: List[str] = []
    cases = [data.get("fallback_case") or {}] + list(data.get("extra_cases") or [])
    era_npcs = {n.get("id") for c in cases for n in c.get("npcs", [])}
    for c in cases:
        for key in ("trial", "defense_trial"):
            t = c.get(key)
            if not isinstance(t, dict):
                continue
            j = t.get("judge")
            where = f"[{c.get('id', '?')}] {key}.judge"
            if not isinstance(j, dict) or not j.get("npc"):
                errs.append(f"{where}: missing")
                continue
            if j["npc"] not in era_npcs:
                errs.append(f"{where}: unknown npc {j['npc']!r}")
            if j["npc"] == (t.get("charge") or {}).get("accused_id"):
                errs.append(f"{where}: the judge cannot be the accused")
            if not str(j.get("ask_ar", "")).strip():
                errs.append(f"{where}: missing ask_ar")
    return errs


def _check_extra_cases(data: Dict[str, Any], main_res: "Result") -> List[str]:
    """V2 case board: every extra case must itself validate (solvable, trial winnable), and ids must not
    collide with the main case or each other (they share one notebook, evidence board and codex)."""
    errs: List[str] = []
    extras = data.get("extra_cases") or []
    main = data["fallback_case"]
    seen = {"fact": {f["id"] for f in main.get("facts", [])},
            "lie": {l["id"] for l in main.get("lies", [])},
            "clue": {c["id"] for c in main.get("clues", [])}}
    case_ids = {main.get("id", "")}
    objects = _object_ids(data.get("objects"))
    for case in extras:
        cid = case.get("id", "")
        if not cid or cid in case_ids:
            errs.append(f"extra case: missing or duplicate id {cid!r}")
        case_ids.add(cid)
        r = validate_case(case, data.get("forbidden_concepts", []), objects)
        if not r.ok:
            errs += [f"[{cid}] {e}" for e in r.errors]
            continue
        owned = {st["clue"] for st in r.solution_path if st.get("clue")}
        errs += [f"[{cid}] {e}" for e in check_trial(case, owned)]
        for kind, key in (("fact", "facts"), ("lie", "lies"), ("clue", "clues")):
            for item in case.get(key, []):
                if item["id"] in seen[kind]:
                    errs.append(f"[{cid}] {kind} id {item['id']} collides with another case")
                seen[kind].add(item["id"])
    return errs


def load_era(path) -> Dict[str, Any]:
    with open(path, encoding="utf-8") as f:
        return yaml.safe_load(f)


def main(argv: List[str]) -> int:
    if len(argv) < 2:
        print("usage: validator.py <era.yaml>")
        return 2
    res = validate_era(load_era(argv[1]))
    if res.ok:
        print(f"OK {argv[1]}: solution_path has {len(res.solution_path)} steps")
        return 0
    print(f"FAIL {argv[1]}")
    for e in res.errors:
        print("  -", e)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
