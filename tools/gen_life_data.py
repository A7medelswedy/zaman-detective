"""V20 (v3 data): the characters' own lives, in their own voice, plus follow-up turns that use the conversation memory.

The persona eval found the local model weakest at sounding like its character (2.37/5) and the old data had no
"talk about your life" intent at all. This writes that data:

  life      one question about the NPC's life, work, family, beliefs, food, fears, era, other people, ...
  followup  the same conversation one turn later ("طب ليه؟", "احكيلي أكتر") with the earlier turn as history

Gemini writes a batch of replies per call with the SAME system prompt the game sends (backend/app/prompt.py,
V20 voice card included), a second Gemini call scores each reply 1-5 against the character's voice sheet, and only
replies that pass the game's own guards and score >= --min-judge are kept. Held-out test NPCs are never used.
Resumable: appends to data/dialogues/dataset_v3/life.jsonl and skips (npc, question) pairs already written.

  python tools/gen_life_data.py --target 3000 [--concurrency 4]
"""
import argparse
import asyncio
import hashlib
import json
import os
import random
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "backend"))
sys.path.insert(0, str(ROOT / "tools"))

import gen_dataset as gd  # noqa: E402
from app import guards  # noqa: E402
from app.prompt import build_system  # noqa: E402
from app.schemas import TalkRequest, Turn  # noqa: E402

OUT = ROOT / "data" / "dialogues" / "dataset_v3"
HELD = {"fatimid/umm_hamdan", "pharaonic/bata", "prehistoric/oba"}  # the v1/v2 test NPCs stay unseen

# Egyptian Arabic questions about the character's life. {other} = another character of the same era.
LIFE = [
    "احكيلي عن نفسك شوية", "انت بتشتغل إيه بالظبط؟", "يومك بيبدأ إزاي؟", "إيه أكتر حاجة بتحبها في شغلك؟",
    "إيه أصعب حاجة في شغلك؟", "اتعلمت صنعتك من مين؟", "عندك عيلة؟", "أبوك كان بيشتغل إيه؟", "أمك عاملة إيه؟",
    "عندك ولاد؟", "بتاكلوا إيه هنا عادة؟", "أحلى أكلة عندكم إيه؟", "بتعملوا إيه في الأعياد؟", "بتخاف من إيه؟",
    "إيه أكتر حاجة بتفرّحك؟", "نفسك في إيه؟", "لو عندك أمنية واحدة تبقى إيه؟", "إيه رأيك في {other}؟",
    "تعرف {other} من زمان؟", "مين أقرب حد ليك هنا؟", "مين أكتر حد مش بترتاح له؟", "المكان ده كان شكله إيه زمان؟",
    "النيل بالنسبالك إيه؟", "بتعرفوا الوقت إزاي؟", "بتناموا إمتى وبتصحوا إمتى؟", "إيه أكتر حكاية سمعتها وانت صغير؟",
    "انت بتؤمن بإيه؟", "بتصلّي أو بتدعي لمين؟", "إيه اللي بيحصل لما حد يعيا هنا؟", "الناس هنا بيتجوزوا إزاي؟",
    "بتلبس إيه في البرد؟", "إيه الحاجة اللي عمرك ما تعملها؟", "إيه أكتر غلطة ندمت عليها؟", "مين علّمك الكلام الحلو ده؟",
    "بتحب تعمل إيه لما تخلص شغلك؟", "إيه رأيك في الغرب اللي زيي؟", "شكلك تعبان، مالك؟", "إنت مبسوط في حياتك؟",
    "لو مكنتش بتشتغل الشغلانة دي كنت هتشتغل إيه؟", "إيه اللي اتغير في المكان ده من وانت صغير؟",
    "إيه أهم حاجة لازم أعرفها عن الناس هنا؟", "فيه حد كبير هنا الكل بيسمع كلامه؟", "إيه أغلى حاجة عندك؟",
    "بتسافر؟ رحت فين قبل كده؟", "إيه اللي بيضحكك؟", "تفتكر الدنيا هتبقى عاملة إزاي بعد مية سنة؟",
    "إيه أول حاجة بتعملها الصبح؟", "بتحب الصيف ولا الشتا؟", "إيه أكتر ريحة بتحبها؟", "عندك صاحب قريب؟ احكيلي عنه",
    "إيه أكتر يوم فرحت فيه في حياتك؟", "إيه أكتر يوم زعلت فيه؟", "مين البطل بتاعك؟", "إيه الحكمة اللي ماشي بيها؟",
    "لو ابنك سألك تعلّمه حاجة واحدة، تعلّمه إيه؟", "بتعرف تغني؟ غنيلي حاجة من عندكم", "عندكم ألعاب بتلعبوها؟",
    "إيه اللي بيخلّي حد هنا محترم؟", "الناس بتتخانق على إيه هنا عادة؟", "بتعملوا إيه لما المطر ينزل أو الريح تشتد؟",
    "إيه أكتر حيوان بتحبه؟", "شايف النجوم بالليل؟ بتقولوا عليها إيه؟", "بتحلم بإيه وانت نايم؟", "مين اللي بيحكم هنا؟",
    "لو حد غريب زيي جه عندكم، بتعاملوه إزاي؟", "بتحب الأكل الحادق ولا الحلو؟", "عندكم أسواق؟ بتشتروا إزاي؟",
    "إيه أكتر صوت بيطمّنك؟", "إيه اللي بيضايقك في الناس؟", "بتسامح بسهولة؟", "إيه السر في إنك عايش هنا مبسوط؟",
    "إيه أقدم حاجة شفتها في حياتك؟", "احكيلي حكاية قصيرة من أيام جدودك", "إيه الكلمة اللي بتقولها كتير؟",
    "إنت بتحب الكلام ولا السكوت؟", "إيه رأيك فيا لحد دلوقتي؟", "تفتكر أنا جاي منين؟", "إيه نصيحتك ليا؟",
]
FOLLOW = ["طب ليه؟", "احكيلي أكتر عن ده", "يعني إيه؟ مش فاهم", "بجد؟ وبعدين؟", "وده حصل إمتى؟",
          "طب وانت حاسس بإيه دلوقتي؟", "حلو أوي، وإيه كمان؟", "انت قلتلي حاجة من شوية، فكّرني بيها"]

TEACH = """

مهمة الكتابة: هتلاقي تحت مجموعة أسئلة مرقّمة من لاعب (كل سؤال لوحده، مش محادثة واحدة).
اكتب لكل سؤال رد واحد بصوت الشخصية بالظبط وبعاداتها وكلماتها، فيه تفصيلة حيّة ومحددة من حياتها وعصرها، في جملة لتلات جمل.
احكي بحرية عن حياتك ومشاعرك وآرائك، بس أي حاجة تخص القضية تكون من "المسموح بيه دلوقتي" بس، ومتجيبش أي كلمة أو فكرة حديثة.
نوّع بداية كل رد عن اللي قبله، ومتكررش نفس الجملة في كل الردود. متجيبش سيرة القضية ولا أكاذيبك إلا لو السؤال عنها.
ارجع JSON فقط: {"replies": [ {الرد الأول بنفس شكل JSON المطلوب}, ... ]} بنفس ترتيب وعدد الأسئلة."""

JUDGE = """أنت مقيّم صارم لحوار لعبة تحقيق تاريخية مصرية. الشخصية: %s. العصر: %s.
صوت الشخصية وعاداتها:
%s
قيّم كل رد من 1 إلى 5: هل هو بصوت الشخصية دي بالذات (مش أي حد)، طبيعي وفيه تفصيلة حيّة، مناسب للعصر من غير أي حاجة حديثة، وبيرد فعلاً على السؤال.
ارجع JSON فقط: {"scores": [int, ...]} بنفس الترتيب.
%s"""


def read(path: Path) -> list[dict]:
    return [json.loads(x) for x in path.read_text(encoding="utf-8").splitlines() if x.strip()] if path.is_file() else []


def key_of(npc: str, q: str, hist: str = "") -> str:
    return hashlib.md5(f"{npc}|{hist}|{q}".encode()).hexdigest()


def plan(rng: random.Random, seen: set, per_npc: int):
    """(era_name, era, npc, state, questions) batches, balanced over NPCs."""
    batches = []
    for en in gd.ERAS:
        era = gd.load_era(en)
        names = {n["id"]: n["name"] for n in era["case"]["npcs"]}
        for npc in era["case"]["npcs"]:
            if f"{en}/{npc['id']}" in HELD:
                continue
            others = [n for i, n in names.items() if i != npc["id"]]
            mine = 0
            for si, state in enumerate(gd.reveal_states(npc)):  # each case state is a different system prompt
                qs = []
                for q in LIFE:
                    for o in (others if "{other}" in q else [""]):
                        t = q.format(other=o)
                        if key_of(npc["id"], t, f"s{si}") not in seen:
                            qs.append(t)
                rng.shuffle(qs)
                qs = qs[:max(0, per_npc - mine)]
                mine += len(qs)
                for i in range(0, len(qs), 6):
                    batches.append((en, era, npc, si, state, qs[i:i + 6]))
    rng.shuffle(batches)
    return batches


def voice_text(npc_id: str) -> str:
    from app.local_prompt import load_voices

    me = load_voices().get("npcs", {}).get(npc_id, {})
    return "\n".join(f"- {k}: {me[k]}" for k in ("register", "habits", "favourite_words", "never_says", "sample") if me.get(k))


def parse_list(raw: str, field: str) -> list:
    try:
        v = json.loads(raw.strip().removeprefix("```json").removesuffix("```"))
        return v.get(field, []) if isinstance(v, dict) else []
    except (ValueError, AttributeError):
        return []


async def run(args):
    from app.providers import GeminiProvider, gemini_keys_from_env

    gd.load_env()
    keys = gemini_keys_from_env()
    if not keys:
        sys.exit("no Gemini key (backend/.env)")
    prov = GeminiProvider(keys, os.environ.get("DATASET_GEMINI_MODEL", "gemini-3.1-flash-lite"))
    OUT.mkdir(parents=True, exist_ok=True)
    dest = OUT / "life.jsonl"
    old = read(dest)
    seen = {r["meta"].get("key", "") for r in old}
    rng = random.Random(args.seed)
    stats = Counter()
    lock = asyncio.Lock()
    sem = asyncio.Semaphore(args.concurrency)
    kept = len(old)

    async def judge(era, npc, pairs):
        listing = "\n".join(f"{i + 1}) اللاعب: {q}\n   الرد: {s}" for i, (q, s) in enumerate(pairs))
        raw = await gd._gen_retry(prov, "ارجع JSON فقط.", [{"role": "user", "content": JUDGE % (
            npc["name"], era["meta"]["name_ar"], voice_text(npc["id"]), listing)}])
        sc = parse_list(raw, "scores")
        return [int(x) if isinstance(x, (int, float)) else 0 for x in sc] if len(sc) == len(pairs) else [0] * len(pairs)

    async def write(rows):
        nonlocal kept
        async with lock:
            with dest.open("a", encoding="utf-8") as f:
                for r in rows:
                    f.write(json.dumps(r, ensure_ascii=False) + "\n")
            kept += len(rows)

    async def one(en, era, npc, si, state, qs):
        nonlocal kept
        if kept >= args.target:
            return
        allowed, broken = state
        base = dict(era=en, npc_id=npc["id"], allowed_fact_ids=allowed, broken_lie_ids=broken)
        reqs = [TalkRequest(text=q, **base) for q in qs]
        system = build_system(era, npc, reqs[0])  # same for the whole batch: same NPC, same state, no history
        listing = "\n".join(f"{i + 1}) {q}" for i, q in enumerate(qs))
        async with sem:
            try:
                raw = await gd._gen_retry(prov, system + TEACH, [{"role": "user", "content": listing}])
                reps = parse_list(raw, "replies")
                if len(reps) != len(qs):
                    stats["batch_shape"] += 1
                    return
                good = []
                for req, rep in zip(reqs, reps):
                    txt = json.dumps(rep, ensure_ascii=False)
                    parsed = guards.parse_reply(txt)
                    why = "schema" if parsed is None else guards.check(parsed, era, npc, req)
                    if why:
                        stats[f"guard:{str(why).split(':')[0]}"] += 1
                        continue
                    good.append((req, parsed))
                if not good:
                    return
                scores = await judge(era, npc, [(r.text, p.say) for r, p in good])
            except Exception as e:  # quota / network: skip this batch, the run resumes later
                stats[f"error:{type(e).__name__}"] += 1
                return
            rows, chains = [], []
            for (req, parsed), sc in zip(good, scores):
                if sc < args.min_judge:
                    stats["judge_low"] += 1
                    continue
                ans = parsed.model_dump_json()
                rows.append({"messages": [{"role": "system", "content": system}, {"role": "user", "content": req.text},
                                          {"role": "assistant", "content": ans}],
                             "meta": {"era": en, "npc": npc["id"], "intent": "life", "source": "gemini-v3",
                                      "judge": f"pass:{sc}", "key": key_of(npc["id"], req.text, f"s{si}")}})
                chains.append((req, parsed))
            # one follow-up per batch: the earlier turn is real history, so the model learns to use the memory
            if chains and args.followups:
                req0, rep0 = rng.choice(chains)
                fq = rng.choice(FOLLOW)
                hreq = TalkRequest(text=fq, history=[Turn(role="player", text=req0.text), Turn(role="npc", text=rep0.say)], **base)
                try:
                    msgs = [{"role": "user", "content": req0.text}, {"role": "assistant", "content": rep0.model_dump_json()},
                            {"role": "user", "content": fq}]
                    raw2 = await gd._gen_retry(prov, system + "\n\nكمّل المحادثة: رد على آخر كلام اللاعب وانت فاكر اللي قلته. ارجع JSON فقط بنفس الشكل.", msgs)
                    p2 = guards.parse_reply(raw2)
                    if p2 is not None and not guards.check(p2, era, npc, hreq):
                        sc2 = (await judge(era, npc, [(f"{req0.text} / {fq}", p2.say)]))[0]
                        if sc2 >= args.min_judge:
                            rows.append({"messages": [{"role": "system", "content": system}, *msgs[:2],
                                                      {"role": "user", "content": fq},
                                                      {"role": "assistant", "content": p2.model_dump_json()}],
                                         "meta": {"era": en, "npc": npc["id"], "intent": "followup", "source": "gemini-v3",
                                                  "judge": f"pass:{sc2}", "key": key_of(npc["id"], fq, req0.text)}})
                        else:
                            stats["judge_low"] += 1
                except Exception as e:
                    stats[f"error:{type(e).__name__}"] += 1
            if rows:
                await write(rows)
                stats["kept"] += len(rows)
                print(f"{kept}/{args.target} {en}/{npc['id']} +{len(rows)}", flush=True)

    batches = plan(rng, seen, args.per_npc)
    await asyncio.gather(*(one(*b) for b in batches))
    print(json.dumps({"kept_total": kept, **stats}, ensure_ascii=False))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--target", type=int, default=3000)
    ap.add_argument("--per-npc", type=int, default=240)
    ap.add_argument("--min-judge", type=int, default=4)
    ap.add_argument("--concurrency", type=int, default=4)
    ap.add_argument("--seed", type=int, default=20)
    ap.add_argument("--no-followups", dest="followups", action="store_false")
    asyncio.run(run(ap.parse_args()))


if __name__ == "__main__":
    main()
