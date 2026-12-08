"""Provider-agnostic LLM access. Keys come only from env vars (backend/.env) and are never logged."""
import asyncio
import json
import logging
import os
import time
from typing import Protocol

import httpx

log = logging.getLogger("zaman.providers")
DAILY_PARK_S = 3600.0  # a spent per-day quota will not come back in a minute
MIN_PARK_S = 5.0


class Provider(Protocol):
    name: str

    async def generate(self, system: str, messages: list[dict], timeout: float) -> str: ...


# Checked 2026-12-03 with eval/probe_models.py. Free-tier quota is per model, so the list is what absorbs a 429.
DEFAULT_GEMINI_MODELS = "gemini-3.1-flash-lite,gemini-3.5-flash-lite,gemini-3-flash-preview"


def gemini_models_from_env() -> str:
    """GEMINI_MODELS (comma list, tried in order) goes first; GEMINI_MODEL is the legacy name.

    The defaults are appended as a safety net, so a stale list in an old .env (retired or exhausted models)
    still has somewhere to fail over to."""
    own = os.environ.get("GEMINI_MODELS") or os.environ.get("GEMINI_MODEL") or ""
    models = [m.strip() for m in f"{own},{DEFAULT_GEMINI_MODELS}".split(",") if m.strip()]
    return ",".join(dict.fromkeys(models))


def gemini_keys_from_env() -> list[str]:
    """GEMINI_API_KEYS (comma list) plus the single GEMINI_API_KEY, duplicates removed."""
    raw = os.environ.get("GEMINI_API_KEYS", "") + "," + os.environ.get("GEMINI_API_KEY", "")
    return list(dict.fromkeys(k.strip() for k in raw.split(",") if k.strip()))


def park_seconds(response: httpx.Response) -> float:
    """How long to leave a 429'd key alone: an hour for a spent daily quota, else the rest of this minute."""
    text = response.text.lower()
    if "perday" in text or "per day" in text or "per-day" in text or "daily" in text:
        return DAILY_PARK_S
    return max(MIN_PARK_S, 60.0 - time.time() % 60.0)


class GeminiProvider:
    """Gemini with key rotation and model failover.

    `key` is one key or a list; `model` is one id or a comma-separated list. For each model in order, the keys
    are tried round-robin before moving to the next model. A 429 parks that key for that model (quota is counted
    per model), 401/403 drops the key for the rest of the process, 404 drops the model, 5xx rests the model for
    COOLDOWN seconds. `used_models` counts answers per model (for the proposal's disclosure of what was used).
    """

    name = "gemini"
    COOLDOWN = 60.0
    ATTEMPT_SHARE = 0.65
    MIN_ATTEMPT = 0.05

    def __init__(self, key: str | list[str], model: str):
        self.keys = [key] if isinstance(key, str) else list(key)
        self.models = [m.strip() for m in model.split(",") if m.strip()] or ["gemini-2.5-flash"]
        self.model = self.models[0]  # kept for backward compatibility
        self.used_model = ""
        self.used_key = ""
        self.used_models: dict[str, int] = {}
        self._dead: set[str] = set()
        self._dead_keys: set[int] = set()
        self._no_think_cfg: set[str] = set()
        self.finish_reasons: dict[str, int] = {}  # STOP is healthy; MAX_TOKENS means truncated JSON
        self._cool: dict[str, float] = {}  # model -> until (5xx)
        self._parked: dict[tuple[int, str], float] = {}  # (key index, model) -> until (429)
        self._next_key = 0

    def _usable(self, k: int, model: str, now: float) -> bool:
        return (
            k not in self._dead_keys
            and model not in self._dead
            and self._cool.get(model, 0) <= now
            and self._parked.get((k, model), 0) <= now
        )

    def status(self) -> dict:
        """For /health. "alive" means not known to be bad: no request is spent to find out."""
        now = time.monotonic()
        alive = sum(any(self._usable(k, m, now) for m in self.models) for k in range(len(self.keys)))
        return {"keys": len(self.keys), "keys_alive": alive, "keys_rejected": len(self._dead_keys)}

    async def _call(self, key: str, model: str, system, messages, timeout):
        """One request. Thinking is switched off when the model accepts it (reasoning tokens would otherwise eat the
        output budget and truncate the JSON); a 400 about the thinking field retries once without it."""
        base = os.environ.get("GEMINI_BASE_URL", "https://generativelanguage.googleapis.com").rstrip("/")
        url = f"{base}/v1beta/models/{model}:generateContent"  # GEMINI_BASE_URL: fault-injection proxy (V17.4)
        gen = {
            "responseMimeType": "application/json",
            "temperature": 0.7,
            "maxOutputTokens": int(os.environ.get("GEMINI_MAX_TOKENS", "1024")),
        }
        use_thinking_off = os.environ.get("GEMINI_THINKING", "off") == "off" and model not in self._no_think_cfg
        if use_thinking_off:
            gen["thinkingConfig"] = {"thinkingBudget": 0}
        body = {
            "systemInstruction": {"parts": [{"text": system}]},
            "contents": [
                {"role": "user" if m["role"] == "user" else "model", "parts": [{"text": m["content"]}]}
                for m in messages
            ],
            "generationConfig": gen,
        }
        async with httpx.AsyncClient(timeout=timeout) as c:
            r = await c.post(url, json=body, headers={"x-goog-api-key": key})
            if r.status_code == 400 and use_thinking_off and "API_KEY_INVALID" not in r.text:
                self._no_think_cfg.add(model)
                gen.pop("thinkingConfig", None)
                r = await c.post(url, json=body, headers={"x-goog-api-key": key})
            r.raise_for_status()
            cand = r.json()["candidates"][0]
            fr = str(cand.get("finishReason", "?"))
            self.finish_reasons[fr] = self.finish_reasons.get(fr, 0) + 1
            return cand["content"]["parts"][0]["text"]

    async def generate(self, system, messages, timeout):
        now = time.monotonic()
        n = len(self.keys)
        start, self._next_key = self._next_key, (self._next_key + 1) % n  # round-robin
        order = [(m, (start + j) % n) for m in self.models for j in range(n)]
        order = [(m, k) for m, k in order if self._usable(k, m, now)]
        if not order:  # nothing worth asking: give the time to the next provider
            raise RuntimeError("no gemini key or model available")
        last: Exception | None = None
        deadline = now + timeout  # `timeout` covers the whole failover, not each attempt
        skip: set[str] = set()  # models that failed for a reason another key will not fix
        for i, (m, k) in enumerate(order):
            if m in skip or k in self._dead_keys:
                continue
            left = deadline - time.monotonic()
            if left < self.MIN_ATTEMPT:
                break
            # a hanging model must leave time for the next one
            final = all(other == m for other, _ in order[i:])
            attempt = left if final else min(left, timeout * self.ATTEMPT_SHARE)
            try:
                text = await asyncio.wait_for(self._call(self.keys[k], m, system, messages, attempt), attempt)
            except httpx.HTTPStatusError as e:
                last = e
                code = e.response.status_code
                if code == 404:
                    self._dead.add(m)
                    skip.add(m)
                elif code == 429:
                    self._parked[(k, m)] = time.monotonic() + park_seconds(e.response)
                elif code >= 500:
                    self._cool[m] = time.monotonic() + self.COOLDOWN
                    skip.add(m)
                elif code in (401, 403) or "API_KEY_INVALID" in e.response.text:
                    self._dead_keys.add(k)
                    if len(self._dead_keys) == n:
                        raise
                else:
                    raise  # 400: our request is wrong, another model will not help
                continue
            except (asyncio.TimeoutError, httpx.TimeoutException, httpx.TransportError, KeyError, IndexError) as e:
                last = e
                skip.add(m)
                continue
            self.used_model = m
            self.used_key = f"{k + 1}/{n}"  # slot number only, for the guard inspector; never the key itself
            self.used_models[m] = self.used_models.get(m, 0) + 1
            return text
        raise last if last else RuntimeError("no gemini model available")


class OpenAICompatProvider:
    """Any /chat/completions server: Groq, OpenRouter, Cerebras, Mistral, Cloudflare Workers AI, OpenAI, llama.cpp.

    A 429 parks the provider (same rule as the Gemini keys) and 401/403 drops it; while parked it fails at once.
    """

    def __init__(self, name: str, base_url: str, model: str, key: str = "", max_tokens: int = 600,
                 temperature: float = 0.7):
        self.name, self.base_url, self.model, self.key = name, base_url.rstrip("/"), model, key
        self.max_tokens, self.temperature = max_tokens, temperature
        self.rejected = False
        self._parked_until = 0.0
        self._json_mode = True

    def available(self) -> bool:
        return not self.rejected and self._parked_until <= time.monotonic()

    def _extra(self, schema: dict | None) -> dict:
        """Server-specific body fields; plain OpenAI-compatible servers get none."""
        return {}

    async def generate(self, system, messages, timeout, schema: dict | None = None):
        if not self.available():
            raise RuntimeError(f"{self.name} is parked")
        body = {
            "model": self.model,
            "messages": [{"role": "system", "content": system}, *messages],
            "temperature": self.temperature,
            "max_tokens": self.max_tokens,
        }
        if self._json_mode:
            body["response_format"] = {"type": "json_object"}
        body.update(self._extra(schema))
        headers = {"Authorization": f"Bearer {self.key}"} if self.key else {}
        url = f"{self.base_url}/chat/completions"
        try:
            async with httpx.AsyncClient(timeout=timeout) as c:
                r = await c.post(url, json=body, headers=headers)
                if r.status_code == 400 and "response_format" in body:  # some free models have no JSON mode
                    self._json_mode = False
                    body = {k: v for k, v in body.items() if k != "response_format"}
                    r = await c.post(url, json=body, headers=headers)
                r.raise_for_status()
                return r.json()["choices"][0]["message"]["content"]
        except httpx.HTTPStatusError as e:
            if e.response.status_code == 429:
                self._parked_until = time.monotonic() + park_seconds(e.response)
            elif e.response.status_code in (401, 403):
                self.rejected = True
            raise


class OpenAIProvider(OpenAICompatProvider):
    def __init__(self, key: str, model: str):
        super().__init__("openai", "https://api.openai.com/v1", model, key, max_tokens=400)


class LocalProvider(OpenAICompatProvider):
    """L2.5: a local OpenAI-compatible server (llama.cpp `llama-server`, Ollama, vLLM...).

    Set LOCAL_LLM_URL (e.g. http://127.0.0.1:8081/v1) and optionally LOCAL_LLM_MODEL.
    Needs no API key. A dead/slow server just raises, so the chain moves on.
    """

    tailored = True  # TalkService gives it a per-turn schema and the rewrite step (V15.1)

    def __init__(self, base_url: str, model: str = "zaman-local", max_tokens: int = 300):
        super().__init__("local", base_url, model, max_tokens=max_tokens, temperature=0.6)

    def _extra(self, schema):
        if schema is None:
            return {}
        # llama.cpp compiles the schema to a GBNF grammar; the sampling fields are llama.cpp extensions
        return {"response_format": {"type": "json_object", "schema": schema}, "temperature": 0.5, "top_p": 0.9,
                "repeat_penalty": 1.1, "max_tokens": 220, "cache_prompt": True}

    async def warm(self, system: str, messages: list[dict], timeout: float = 30.0) -> None:
        """Pre-fills llama.cpp's prompt cache for one NPC (one token generated, result ignored).

        V15.1 evidence: the first question to each NPC took 12-19 s (prompt prefill), the next ones about 5 s.
        llama-server runs with one slot per NPC (-np 3), so the three warmed prompts stay cached."""
        body = {"model": self.model, "messages": [{"role": "system", "content": system}, *messages],
                "max_tokens": 1, "cache_prompt": True}
        async with httpx.AsyncClient(timeout=timeout, trust_env=False) as c:
            r = await c.post(f"{self.base_url}/chat/completions", json=body)
            r.raise_for_status()


def compat_providers_from_env() -> list[OpenAICompatProvider]:
    """OPENAI_COMPAT_PROVIDERS is a JSON list of {name, base_url, key_env, model}.

    The key is read from the variable named by key_env. A bad entry or an empty key is skipped with a warning
    that never contains a value from the entry (someone may paste a key into the wrong field).
    """
    raw = os.environ.get("OPENAI_COMPAT_PROVIDERS", "").strip()
    if not raw:
        return []
    try:
        items = json.loads(raw)
    except ValueError:
        items = None
    if not isinstance(items, list):
        log.warning("OPENAI_COMPAT_PROVIDERS is not a JSON list: ignored")
        return []
    out = []
    for i, it in enumerate(items):
        try:
            name, url, key_env, model = (str(it[f]).strip() for f in ("name", "base_url", "key_env", "model"))
        except (KeyError, TypeError):
            log.warning("compat provider #%d needs name, base_url, key_env, model: skipped", i)
            continue
        key = os.environ.get(key_env, "").strip()
        if not key:
            log.warning("compat provider #%d skipped: the variable named by key_env is empty", i)
            continue
        out.append(OpenAICompatProvider(name, url, model, key))
    return out


class MockProvider:
    """Used when no API key exists: deterministic, in-persona-ish, always schema-valid."""

    name = "mock"

    def __init__(self, replies: dict | None = None):
        self.replies = replies  # optional: injected by tests

    async def generate(self, system, messages, timeout):
        if self.replies is not None:
            return json.dumps(self.replies, ensure_ascii=False)
        return json.dumps(
            {
                "say": "اسأل بوضوح يا غريب، وأنا أجاوب بقدر ما أعرف.",
                "mood": "calm",
                "revealed_fact_ids": [],
                "used_lie_ids": [],
                "anachronism_reaction": False,
            },
            ensure_ascii=False,
        )


def build_chain() -> list[Provider]:
    """Gemini keys -> compat providers -> OpenAI (if keyed) -> local model. A mock when nothing is configured.

    PRIMARY_PROVIDER moves one of gemini/openai/local to the front. The offline bank is the last layer and
    lives in the game client (the service answers 503).
    """
    gem = gemini_keys_from_env()
    oai = (os.environ.get("OPENAI_API_KEY") or "").strip()  # blank = not configured
    local_url = (os.environ.get("LOCAL_LLM_URL") or "").strip()
    named: dict[str, Provider] = {}
    if gem:
        named["gemini"] = GeminiProvider(gem, gemini_models_from_env())
    if oai:
        named["openai"] = OpenAIProvider(oai, os.environ.get("OPENAI_MODEL", "gpt-4o-mini"))
    if local_url:
        named["local"] = LocalProvider(local_url, os.environ.get("LOCAL_LLM_MODEL", "zaman-local"))
    chain: list[Provider] = []
    first = named.pop(os.environ.get("PRIMARY_PROVIDER", "gemini"), None)
    local = named.pop("local", None)
    if first:
        chain.append(first)
    if "gemini" in named:
        chain.append(named.pop("gemini"))
    chain += compat_providers_from_env()
    chain += named.values()
    if local:
        chain.append(local)
    return chain or [MockProvider()]
