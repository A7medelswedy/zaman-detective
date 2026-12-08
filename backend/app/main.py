"""Zaman Detective AI service (FastAPI). The game works without it (offline mode)."""
import asyncio
import os
from contextlib import asynccontextmanager

from fastapi import FastAPI, HTTPException, Response
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from . import local_server
from .providers import GeminiProvider, OpenAICompatProvider, build_chain
from .schemas import TalkRequest, TalkResponse
from .service import TalkService
from .tts import MAX_CHARS, TTSService, VoiceSpec


@asynccontextmanager
async def lifespan(_app: FastAPI):
    local_server.ensure()  # starts llama-server when this machine has it; never blocks or fails startup
    yield


app = FastAPI(title="Zaman Detective AI Service", version="0.3.0", lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=os.environ.get("CORS_ORIGINS", "*").split(","),
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)

service: TalkService | None = None
_warm_tasks: set[asyncio.Task] = set()  # keeps background warm-ups referenced until they finish


tts_service: TTSService | None = None


def get_tts() -> TTSService:
    global tts_service
    if tts_service is None:
        tts_service = TTSService()
    return tts_service


def get_service() -> TalkService:
    global service
    if service is None:
        service = TalkService(build_chain(), float(os.environ.get("PRIMARY_TIMEOUT", "6")))
    return service


@app.get("/health")
def health() -> dict:
    """Which AI layers can answer. Cloud layers are not pinged (that would spend quota)."""
    chain = get_service().chain
    gemini = next((p for p in chain if isinstance(p, GeminiProvider)), None)
    local_url = os.environ.get("LOCAL_LLM_URL", "").strip()
    alive = bool(local_url) and local_server.is_alive(local_url)
    if local_url and not alive:
        local_server.ensure()  # it died or was never started: try again (rate limited)
    return {
        "status": "ok",
        "chain": [p.name for p in chain],
        "layers": {
            "gemini": gemini.status() if gemini else {"keys": 0, "keys_alive": 0, "keys_rejected": 0},
            "compat": [
                {"name": p.name, "alive": p.available()}
                for p in chain
                if isinstance(p, OpenAICompatProvider) and p.name != "local"
            ],
            "local": {"configured": bool(local_url), "alive": alive},
            "offline_bank": {"alive": True, "where": "game client"},
            "tts": get_tts().status(),
        },
    }


class WarmRequest(BaseModel):
    era: str = Field(pattern=r"^[a-z_]{1,32}$")
    case_id: str | None = Field(default=None, pattern=r"^[a-z0-9_]{1,64}$")
    allowed: dict[str, list[str]] = Field(default_factory=dict, max_length=8)  # npc_id -> allowed_fact_ids
    broken_lie_ids: list[str] = Field(default_factory=list, max_length=32)


@app.post("/npc/warm")
async def npc_warm(req: WarmRequest) -> dict:
    """V15.1: the client calls this when an era starts, so the first question to an NPC is not a cold prefill.
    Returns at once; the warming runs in the background and never blocks or fails a turn."""
    svc = get_service()
    task = asyncio.create_task(svc.warm(req.era, req.case_id, req.allowed, req.broken_lie_ids))
    _warm_tasks.add(task)
    task.add_done_callback(_warm_tasks.discard)
    return {"status": "warming"}


@app.post("/npc/talk", response_model=TalkResponse)
async def npc_talk(req: TalkRequest) -> TalkResponse:
    trace: dict | None = {} if req.debug else None  # V16.1 guard inspector (no secrets, see TalkResponse.debug)
    res = await get_service().talk(req, trace=trace)
    if res is None:  # client switches to its offline bank
        detail = {"error": "ai_unavailable", "debug": trace} if trace is not None else "ai_unavailable"
        raise HTTPException(status_code=503, detail=detail)
    reply, source = res
    return TalkResponse(**reply.model_dump(), source=source, debug=trace)


class TTSRequest(BaseModel):
    npc_id: str = Field(pattern=r"^[a-z0-9_]{1,40}$")
    text: str = Field(min_length=1, max_length=MAX_CHARS)
    voice: dict[str, str] = Field(default_factory=dict, max_length=8)


@app.post("/tts")
async def tts(req: TTSRequest) -> Response:
    """V17.3: speech for a reply the client already validated. 200 = mono 16-bit WAV (loudness-normalised);
    204 = no voice inside the budget (the client stays on text or its engine voice). Never an error status."""
    res = await get_tts().speak(req.npc_id, req.text, VoiceSpec.clean(req.voice))
    if res is None:
        return Response(status_code=204, headers={"X-TTS-Source": "none"})
    return Response(
        content=res.wav,
        media_type="audio/wav",
        headers={"X-TTS-Source": res.source, "X-TTS-Ms": str(res.ms), "Access-Control-Expose-Headers": "X-TTS-Source, X-TTS-Ms"},
    )


class TTSWarmRequest(BaseModel):
    items: list[TTSRequest] = Field(default_factory=list, max_length=12)


@app.post("/tts/warm")
async def tts_warm(req: TTSWarmRequest) -> dict:
    """Pre-generate likely next lines at scene load (into the disk cache). Returns at once."""
    svc = get_tts()

    async def run() -> None:
        for it in req.items:
            try:
                await svc.speak(it.npc_id, it.text, VoiceSpec.clean(it.voice))
            except Exception:  # noqa: BLE001 - warming never fails anything
                pass

    task = asyncio.create_task(run())
    _warm_tasks.add(task)
    task.add_done_callback(_warm_tasks.discard)
    return {"status": "warming", "count": len(req.items)}
