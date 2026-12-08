"""Talk pipeline: L1 cache -> primary LLM (retry once on invalid) -> fallback LLM. Else None."""
import hashlib
import json
import re
import time
from pathlib import Path

from . import guards, local_prompt
from .content import find_npc, for_case, load_era
from .prompt import build_messages
from .providers import Provider
from .schemas import NPCReply, TalkRequest

LOG_DIR = Path(__file__).resolve().parents[1] / "logs"
DIALOGUE_DIR = Path(__file__).resolve().parents[2] / "data" / "dialogues"
MIN_RETRY_S = 1.5  # less than this cannot produce a reply
TOTAL_BUDGET_S = 9.5  # must stay below TALK_TIMEOUT in game/scripts/ai/ai_client.gd
REST_S = 60.0
LOCAL_RESERVE_S = 4.5  # the local model needs about 4 s (V14.5 measurement)
WARM_MAX = 7  # = llama-server slots (local_server.SLOTS); more warmed prompts would evict each other
LAYER_SHARE = 0.6 # a fallback layer with others behind it gets this share of the time left
_AR_DIAC = re.compile(r"[ً-ْـ]")


def normalize(text: str) -> str:
    t = _AR_DIAC.sub("", text.lower())
    t = re.sub(r"[أإآ]", "ا", t).replace("ى", "ي").replace("ة", "ه")
    return " ".join(re.sub(r"[^\w\s]", " ", t).split())


def state_hash(req: TalkRequest) -> str:
    stance = req.meters.stance if req.meters else ""  # V16.2: a hostile NPC must not get a cached friendly line
    s = "|".join([req.npc_id, ",".join(sorted(req.broken_lie_ids)), ",".join(sorted(req.allowed_fact_ids)),
                  ",".join(sorted(req.events)), stance])
    return hashlib.sha1(s.encode()).hexdigest()[:12]


class TalkService:
    def __init__(self, chain: list[Provider], primary_timeout: float = 6.0, log: bool = True):
        self.chain = chain
        self.primary_timeout = primary_timeout
        self._down_until: dict[int, float] = {}  # after a failed call a layer is skipped for a while
        self.cache: dict[str, NPCReply] = {}
        self.log = log

    def _key(self, req: TalkRequest) -> str:
        return f"{req.era}:{req.case_id or ''}:{normalize(req.text)}:{state_hash(req)}"

    async def talk(self, req: TalkRequest, trace: dict | None = None) -> tuple[NPCReply, str] | None:
        """`trace` (V16.1 guard inspector), when given, is filled with what happened this turn: see _trace_*."""
        t0 = time.perf_counter()
        if trace is not None:
            trace.update({"layer": "", "model": "", "key": "", "latency_ms": 0, "checks": list(guards.CHECKS),
                          "attempts": [], "semantic": 0.0, "rewrite": False})
        era = load_era(req.era)
        era = for_case(era, req.case_id) if era else None
        npc = find_npc(era, req.npc_id) if era else None
        if not era or not npc:
            return None
        key = self._key(req)
        if key in self.cache and not req.history:
            self._log(req, "cache", t0, "pass")
            self._trace_done(trace, None, "cache", t0, self.cache[key], era, npc, req)
            return guards.filter_action(self.cache[key], req), "cache"
        system, msgs = build_messages(era, npc, req)
        primary = self.primary_timeout
        if len(self.chain) > 1 and self.chain[-1].name == "local":  # the primary may not starve the local layer
            primary = min(primary, TOTAL_BUDGET_S - LOCAL_RESERVE_S)
        elif len(self.chain) == 1 and self.chain[0].name == "local":
            # offline desktop: nothing but the bank is behind the local model and the game waits TOTAL_BUDGET_S
            # anyway (V15.1: 6 s served 69% of v2 replies, 9 s serves 80%)
            primary = max(primary, TOTAL_BUDGET_S - 0.5)
        for i, prov in enumerate(self.chain):
            started = time.perf_counter()
            later = i < len(self.chain) - 1  # the last layer is never skipped
            if later and started < self._down_until.get(i, 0):
                continue  # go straight to the next layer: the game cannot wait for another timeout
            if i == 0:
                timeout = primary
            else:  # what is left of the time the game client waits
                left = TOTAL_BUDGET_S - (started - t0)
                if left < MIN_RETRY_S:
                    break
                if later:  # a hanging middle layer must leave time for the ones behind it
                    left = max(MIN_RETRY_S, left * LAYER_SHARE)
                timeout = min(8.0, left)
            tailored = getattr(prov, "tailored", False) and local_prompt.enabled()
            p_system, p_msgs, kw, intent = system, msgs, {}, ""
            if tailored:
                intent = local_prompt.match_intent(era, req)
                kw = {"schema": local_prompt.reply_schema(era, npc, req, intent)}
                if local_prompt.compact():
                    p_system, p_msgs = local_prompt.compact_system(era, npc, req, intent), msgs[-5:]
            for attempt in range(2 if i == 0 and not tailored else 1):  # retry once on the primary
                if attempt:  # the retry shares the primary's budget: the game stops waiting after it
                    timeout = primary - (time.perf_counter() - started)
                    if timeout < MIN_RETRY_S:
                        break
                try:
                    raw = await prov.generate(p_system, p_msgs, timeout, **kw)
                except Exception as e:  # network/timeout/HTTP: next provider
                    self._log(req, prov.name, t0, f"error:{type(e).__name__}")
                    self._trace_attempt(trace, prov, f"error:{type(e).__name__}", "")
                    self._down_until[i] = time.perf_counter() + REST_S
                    break
                reply = guards.parse_reply(raw)
                reason = "schema" if reply is None else guards.check(reply, era, npc, req)
                if reply is not None and reason is None:
                    if not req.history:
                        self.cache[key] = reply
                    self._log(req, prov.name, t0, "pass")
                    self._save_dialogue(req, p_system, raw, prov.name)
                    self._trace_attempt(trace, prov, "pass", reply.say)
                    self._trace_done(trace, prov, prov.name, t0, reply, era, npc, req)
                    return guards.filter_action(reply, req), prov.name
                self._log(req, prov.name, t0, f"guard:{reason}")
                self._trace_attempt(trace, prov, f"guard:{reason}", reply.say if reply is not None else raw)
                if tailored:  # blocked: rephrase a verified bank line instead of giving the turn up
                    left = min(timeout, TOTAL_BUDGET_S - (time.perf_counter() - t0))
                    fixed = await self._rewrite(prov, era, npc, req, intent, left, t0)
                    if fixed is not None:
                        if trace is not None:
                            trace["rewrite"] = True
                        self._trace_done(trace, prov, prov.name, t0, fixed, era, npc, req)
                        return fixed, prov.name
        if trace is not None:
            trace["latency_ms"] = int((time.perf_counter() - t0) * 1000)
        return None

    @staticmethod
    def _model_of(prov) -> tuple[str, str]:
        """(model id, key slot like "2/3") of the last call; never a secret."""
        model = getattr(prov, "used_model", "") or getattr(prov, "model", "") or ""
        return str(model), str(getattr(prov, "used_key", "") or "")

    def _trace_attempt(self, trace: dict | None, prov, result: str, text: str) -> None:
        if trace is None:
            return
        model, _ = self._model_of(prov)
        trace["attempts"].append({"layer": prov.name, "model": model, "result": result, "text": (text or "")[:400]})

    def _trace_done(self, trace: dict | None, prov, layer: str, t0: float, reply: NPCReply, era, npc, req) -> None:
        if trace is None:
            return
        trace["layer"] = layer
        if prov is not None:
            trace["model"], trace["key"] = self._model_of(prov)
        trace["latency_ms"] = int((time.perf_counter() - t0) * 1000)
        trace["semantic"] = guards.semantic_score(reply.say, era, npc, req)

    async def warm(self, era_id: str, case_id: str | None = None, allowed: dict[str, list[str]] | None = None,
                   broken_lie_ids: list[str] | None = None) -> int:
        """Pre-fills the local model's prompt cache with each NPC's first-turn prompt. Returns how many were warmed.

        Called when an era starts (POST /npc/warm). Sequential on purpose: the game is not waiting for it."""
        era = load_era(era_id)
        era = for_case(era, case_id) if era else None
        provs = [p for p in self.chain if hasattr(p, "warm") and getattr(p, "available", lambda: True)()]
        if not era or not provs:
            return 0
        done = 0
        for npc in era["case"]["npcs"][:WARM_MAX]:
            req = TalkRequest(era=era_id, npc_id=npc["id"], text="؟", case_id=case_id,
                              allowed_fact_ids=(allowed or {}).get(npc["id"], []), broken_lie_ids=broken_lie_ids or [])
            system, msgs = build_messages(era, npc, req)
            if local_prompt.enabled() and local_prompt.compact():
                system, msgs = local_prompt.compact_system(era, npc, req, "unknown"), msgs[-5:]
            for prov in provs:
                try:
                    await prov.warm(system, msgs)
                    done += 1
                except Exception as e:  # a cold cache only costs time; never an error for the game
                    self._log(req, prov.name, time.perf_counter(), f"warm_error:{type(e).__name__}")
        return done

    async def _rewrite(self, prov, era, npc, req, intent: str, timeout: float, t0: float) -> NPCReply | None:
        """The model's rephrasing of a verified bank line, if it too passes every guard. Never cached or saved."""
        lines = local_prompt.bank_lines(era, npc, req, intent, limit=1)
        if not lines or timeout < MIN_RETRY_S:
            return None
        system, msgs = local_prompt.rewrite_request(era, npc, lines[0])
        schema = local_prompt.reply_schema(era, npc, req, intent)
        for key in ("revealed_fact_ids", "used_lie_ids"):  # a rephrasing unlocks nothing
            schema["properties"][key] = {"type": "array", "items": {"type": "string"}, "maxItems": 0}
        try:
            reply = guards.parse_reply(await prov.generate(system, msgs, timeout, schema=schema))
        except Exception as e:
            self._log(req, prov.name, t0, f"rewrite_error:{type(e).__name__}")
            return None
        reason = "schema" if reply is None else guards.check(reply, era, npc, req)
        self._log(req, prov.name, t0, f"rewrite:{reason or 'pass'}")
        return None if reason else reply

    def _log(self, req: TalkRequest, layer: str, t0: float, validation: str) -> None:
        if not self.log:
            return
        rec = {
            "ts": time.time(), "era": req.era, "case": req.case_id, "npc": req.npc_id, "layer": layer,
            "latency_ms": int((time.perf_counter() - t0) * 1000), "validation": validation,
        }
        self._append(LOG_DIR / "turns.jsonl", rec)

    def _save_dialogue(self, req: TalkRequest, system: str, raw: str, source: str) -> None:
        if not self.log or source == "mock":
            return
        rec = {
            "messages": [
                {"role": "system", "content": system},
                {"role": "user", "content": req.text},
                {"role": "assistant", "content": raw.strip()},
            ],
            "meta": {"era": req.era, "case": req.case_id, "npc": req.npc_id, "source": "play", "judge": "pass"},
        }
        self._append(DIALOGUE_DIR / "play.jsonl", rec)

    @staticmethod
    def _append(path: Path, rec: dict) -> None:
        try:
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open("a", encoding="utf-8") as f:
                f.write(json.dumps(rec, ensure_ascii=False) + "\n")
        except OSError:
            pass  # logging must never break a turn
