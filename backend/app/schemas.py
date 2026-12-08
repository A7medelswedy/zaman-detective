"""Request/response models. NPCReply is the validated contract for every LLM reply."""
from typing import Literal

from pydantic import BaseModel, Field, field_validator

Mood = Literal["calm", "nervous", "angry", "afraid", "amazed", "sad", "proud"]
ActionType = Literal["offer_hint", "show_nervous", "refuse", "point_to_clue_id"]
Stance = Literal["hostile", "afraid", "warm", "neutral"]


class Meters(BaseModel):
    """V16.2: trust/fear owned by the client's NpcBrain (deterministic rules). The LLM only reads them."""
    trust: int = Field(default=0, ge=-20, le=20)
    fear: int = Field(default=0, ge=0, le=20)
    stance: Stance = "neutral"


class NPCAction(BaseModel):
    """V16.2: a small action the model may PROPOSE; the client validates it again before using it."""
    type: ActionType
    id: str = Field(default="", max_length=64)


class Turn(BaseModel):
    role: Literal["player", "npc"]
    text: str = Field(max_length=500)


class TalkRequest(BaseModel):
    era: str = Field(pattern=r"^[a-z_]{1,32}$")
    npc_id: str = Field(pattern=r"^[a-z_]{1,32}$")
    text: str = Field(min_length=1, max_length=300)
    case_id: str | None = Field(default=None, pattern=r"^[a-z0-9_]{1,64}$")  # None = the era's main case
    # Game state, owned by the client (deterministic GDScript). The LLM only phrases.
    allowed_fact_ids: list[str] = []
    broken_lie_ids: list[str] = []
    events: list[str] = []  # e.g. SHOWN_ITEM:phone, EXPOSED:l_x
    history: list[Turn] = Field(default_factory=list, max_length=8)
    debug: bool = False  # V16.1 guard inspector: ask for the trace block (never contains secrets)
    # V16.2 NPC brain, all built by client code: memory lines, meters, and the action tokens allowed now
    # ("refuse", "show_nervous", "offer_hint", "point_to_clue_id:<clue id>").
    memory: list[str] = Field(default_factory=list, max_length=8)
    meters: Meters | None = None
    allowed_actions: list[str] = Field(default_factory=list, max_length=24)

    @field_validator("memory")
    @classmethod
    def _short_memory(cls, v: list[str]) -> list[str]:
        return [line[:160] for line in v]


class NPCReply(BaseModel):
    say: str = Field(min_length=1, max_length=600)
    mood: Mood = "calm"
    revealed_fact_ids: list[str] = []
    used_lie_ids: list[str] = []
    anachronism_reaction: bool = False
    action: NPCAction | None = None

    @field_validator("action", mode="before")
    @classmethod
    def _drop_bad_action(cls, v):
        """A malformed proposal is dropped, never a reason to throw the whole reply away."""
        if v is None:
            return None
        try:
            return NPCAction.model_validate(v)
        except ValueError:
            return None


class TalkResponse(NPCReply):
    source: str  # cache | gemini | openai | mock
    # V16.1: only when the request asked for it. layer, model, key slot ("2/3", never the key), latency_ms,
    # checks (guard names that ran), attempts [{layer, model, result, text}], semantic (max spoiler overlap 0..1).
    debug: dict | None = None
