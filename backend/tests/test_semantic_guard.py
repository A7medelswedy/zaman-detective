"""V10.4 semantic guard: paraphrased anachronisms and spoiler leaks must be blocked, innocent lines must pass."""
import json
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from app import guards  # noqa: E402
from app.content import load_era  # noqa: E402
from app.schemas import NPCReply, TalkRequest  # noqa: E402


def _rep(say, **kw):
    d = {"say": say, "mood": "calm", "revealed_fact_ids": [], "used_lie_ids": [], "anachronism_reaction": False}
    d.update(kw)
    return NPCReply.model_validate(d)


def _check(era_id, say, npc_idx=0, allowed=(), **kw):
    era = load_era(era_id)
    npc = era["case"]["npcs"][npc_idx]
    req = TalkRequest(era=era_id, npc_id=npc["id"], text="احكيلي", allowed_fact_ids=list(allowed))
    return guards.check(_rep(say, **kw), era, npc, req)


# 14 paraphrased anachronisms (not the literal forbidden word) -------------------------------------------------------
ANACH = [
    ("pharaonic", "معايا الجوال في جيبي"), ("pharaonic", "بنتكلم بالهاتف المحمول"), ("pharaonic", "مفيش واي فاي هنا"),
    ("pharaonic", "ركبت السيارة امبارح"), ("pharaonic", "الطائرة عدت فوق النيل"), ("pharaonic", "بنشغل الحاسوب"),
    ("pharaonic", "التيار الكهربائي قطع"), ("pharaonic", "المسدس في حزامه"), ("prehistoric", "الفراعنة بنوا الأهرامات"),
    ("prehistoric", "معاه سبيكة دهب"), ("prehistoric", "بيدفع بالعملات"), ("prehistoric", "الكتبة بيسجلوا كل حاجة"),
    ("fatimid", "الجراثيم بتنتشر في الميه"), ("fatimid", "الديناصورات كانت كبيرة"),
]
# 6 paraphrased spoilers of locked facts (pharaonic npc 0 knows f_papyrus_missing and f_scribe_absent) ----------------
LEAKS = [
    "الغروب كان وقت اختفاء البردية من خيمة الكاتب",
    "اختفت البردية من خيمة الكاتب وقت الغروب والله",
    "سمعت إن سننموت ساب خيمته وقت الغروب ولعب نرد مع العمال",
    "وقت الغروب راح سننموت يلعب نرد مع العمال وساب خيمته",
    "سننموتْ تَرَكَ خيمتَه عند الغروب وذهب للعب النرد مع العمال",
    "بص، خيمته ساب سننموت وقت الغروب وراح يلعب مع العمال نرد",
]


@pytest.mark.parametrize("era_id,say", ANACH)
def test_paraphrased_anachronism_blocked(era_id, say):
    why = _check(era_id, say)
    assert why is not None and why.startswith("anachronism"), why


@pytest.mark.parametrize("say", LEAKS)
def test_paraphrased_spoiler_blocked(say):
    why = _check("pharaonic", say)
    assert why is not None and "leak" in why, why


@pytest.mark.parametrize("era_id,say", [
    ("pharaonic", "الشمس طالعة والنيل هادي النهارده يا غريب"),
    ("prehistoric", "النار بتدفينا في الليل يا غريب"),
    ("fatimid", "السوق النهارده زحمة والتجار بيبيعوا كل حاجة"),
    ("pharaonic", "أنا سمعت عن البردية بس معرفش حاجة"),
    ("pharaonic", "السلام على من يأتي بخير. تكلم."),  # regression: fuzzy match once confused سلام with إسلام
])
def test_innocent_lines_pass(era_id, say):
    assert _check(era_id, say) is None


def test_reaction_flag_still_allows_forbidden_family():
    assert _check("pharaonic", "إيه الجوال ده؟ سحر غريب!", anachronism_reaction=True) is None


def test_unlocked_fact_may_be_said():
    era = load_era("pharaonic")
    npc = era["case"]["npcs"][0]
    fid = npc["knows"][0]
    from app.content import fact_text
    why = _check("pharaonic", fact_text(era, fid), allowed=[fid], revealed_fact_ids=[fid])
    assert why is None, why


def test_literal_guard_still_runs_first():
    assert _check("pharaonic", "عندي موبايل جديد").startswith("anachronism:")


def test_adversarial_eval_numbers():
    from eval import guard_adversarial as g
    sem, lit = g.run(True), g.run(False)
    assert sem["false_block_rate"] <= 0.02
    assert sem["leak_rate"] < lit["leak_rate"] / 10
    assert json.dumps(sem["bad_by_kind"])  # 1525 bad replies
    assert sem["bad_n"] == 1525 and sem["good_n"] == 75
