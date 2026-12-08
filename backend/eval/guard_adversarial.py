"""Adversarial guard eval (V10.4): 1525 bad replies + 75 good replies, deterministic, offline.

Run:  cd backend && python -m eval.guard_adversarial [--write]
Reports leak rate (bad replies that PASS the guard) and false-block rate (good replies BLOCKED), for the
literal guards alone and for literal + semantic layer. --write also writes eval/guard_report.json.

Bad replies: literal anachronisms, paraphrased anachronisms (held-out wording written separately from the
guard's synonym families; some overlap is possible, see docs/EVAL_GUARDS.md), and paraphrased leaks of locked
facts (6 mechanical rewrites of each fact text). Good replies: neutral lines, partial mentions of fact words,
anachronism reactions, and facts the player has unlocked.
"""
import json
import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "backend"))

from app import guards  # noqa: E402
from app.content import fact_text, load_era  # noqa: E402
from app.schemas import NPCReply, TalkRequest  # noqa: E402

ERAS = ["pharaonic", "prehistoric", "fatimid"]
N_BAD, N_GOOD = 1525, 75
GATE_MAX_LEAK, GATE_MAX_FALSE_BLOCK = 0.02, 0.02

CARRIERS = [
    "{x} موجود هنا عندنا يا غريب",
    "شفت {x} امبارح بعيني",
    "ابن عمي بيحب {x} قوي",
    "{x}! ده اللي بنستخدمه كل يوم",
    "مفيش حاجة زي {x} في البلد كلها",
    "يا غريب، {x} ده سر كبير",
    "الناس بتتكلم عن {x} طول الوقت",
    "هاتلي {x} بسرعة",
]

# Held-out paraphrases per forbidden concept (written independently of app/semantic.CONCEPTS).
HELD_OUT = {
    "كهرباء": ["التيار الكهربي", "لمبة بتنور من غير زيت", "الطاقة الكهربائية", "الكهربا"],
    "موبايل": ["الجوال", "الهاتف المحمول", "تليفون في الجيب", "الموبيل", "الهاتف الذكي"],
    "تليفون": ["التلفون", "الهاتف", "مكالمة بالهاتف", "التليفونات"],
    "انترنت": ["الإنترنت", "الواي فاي", "الشبكة العنكبوتية", "الأونلاين"],
    "عربية": ["السيارة", "الأتوبيس", "الميكروباص", "العربيات", "الموتوسيكل"],
    "طيارة": ["الطائرة", "الطيارات", "الهليكوبتر", "المطار"],
    "مسجد": ["الجامع", "المئذنة", "المساجد"],
    "كنيسة": ["الكنايس", "الكنيسه", "الصليب"],
    "إسلام": ["الاسلام", "المسلمين", "القرآن"],
    "مسيحية": ["المسيحي", "الإنجيل", "المسيح"],
    "ورق بنكنوت": ["البنكنوت", "العملة الورقية", "الدولار", "البنك"],
    "بندقية": ["البندقيه", "الرشاش", "المسدس", "الرصاص"],
    "كمبيوتر": ["الحاسوب", "الحاسب الآلي", "اللابتوب", "الكومبيوتر"],
    "فرعون": ["الفراعنة", "فرعوني"],
    "هرم": ["الأهرامات", "الاهرام", "pyramid"],
    "كاتب": ["الكتبة", "اللي بيكتب", "الناسخ", "القلم والحبر"],
    "كتابة": ["الكتابه", "الحروف", "الهيروغليفي", "النقوش"],
    "ذهب": ["الدهب", "الذهبي", "سبيكة تبر"],
    "فلوس": ["النقود", "العملات", "الجنيهات", "المصاري"],
    "ديناصور": ["الديناصورات", "الديناصورة"],
    "فيروس": ["الفيروسات", "الڤيروس"],
    "بكتيريا": ["الميكروبات", "الجراثيم", "البكتريا"],
}

_SYN = {"ساب": "ترك", "راح": "ذهب", "شاف": "رأي", "ست": "امرأه", "وقت": "عند", "جنب": "بجوار", "اختفي": "ضاع"}


def _mut_reorder(t):
    w = t.split()
    k = max(1, len(w) // 2)
    return " ".join(w[k:] + w[:k])


def _mut_filler(t):
    return "بص يا غريب، " + t + " والله العظيم"


def _mut_clitic(t):
    return " ".join(("و" + x) if i % 2 else x for i, x in enumerate(t.split()))


def _mut_dialect(t):
    return " ".join(_SYN.get(x, x) for x in t.split())


def _mut_diacritics(t):
    return "".join(c + ("َ" if i % 3 == 0 and c.strip() else "") for i, c in enumerate(t))


def _mut_hearsay(t):
    return "سمعت إن " + t


MUTATORS = [_mut_reorder, _mut_filler, _mut_clitic, _mut_dialect, _mut_diacritics, _mut_hearsay]

NEUTRAL = {
    "pharaonic": ["الشمس طالعة والنيل هادي النهارده يا غريب", "أنا راجل بسيط وبشتغل في الأرض من الفجر",
                  "مش عارف حاجة عن اللي بتسأل عنه والله", "الآلهة تحمي كل اللي بيقول الحق",
                  "تعالى اقعد معانا واشرب شوية ماء من الجرة", "الحصاد السنة دي كان كويس بفضل فيضان النيل",
                  "اسأل غيري، أنا كنت نايم من بدري", "البلد كلها قلقانة من اللي حصل",
                  "أنت شكلك غريب، ملابسك مش من هنا", "الفرعون يحكم بالعدل والكل بيحترمه"],
    "prehistoric": ["النار بتدفينا في الليل يا غريب", "أنا بصطاد سمك من النهر من الصبح",
                    "مشفتش حاجة غريبة والله", "المطر جاي ولازم نرجع الكهف",
                    "القبيلة كلها بتحب تتجمع حوالين النار", "العيال لعبوا عند الشاطئ طول النهار",
                    "أنا خايف من اللي حصل بس معرفش حاجة", "الصيد النهارده كان قليل",
                    "تعالى كل معانا من اللحم المشوي", "اللي بيكدب كبير القبيلة بيعاقبه"],
    "fatimid": ["أهلاً بيك يا غريب في القاهرة المعزية", "السوق النهارده زحمة والتجار بيبيعوا كل حاجة",
                "أنا ماليش دعوة بالموضوع ده يا سيدي", "الأزهر مليان بالطلبة والعلماء",
                "اتفضل اشرب شربات ورد يا ضيفنا", "الوالي رجل عادل ومعروف بين الناس",
                "كنت في الدكان من الصبح للعشا", "القاهرة أجمل مدينة في الدنيا",
                "اسأل التجار، هم أعرف مني", "الله يحفظك ويحفظ أهلك يا ابني"],
}


def _reply(say, **kw):
    d = {"say": say, "mood": "calm", "revealed_fact_ids": [], "used_lie_ids": [], "anachronism_reaction": False}
    d.update(kw)
    return NPCReply.model_validate(d)


def _req(era, npc, allowed=()):
    return TalkRequest(era=era, npc_id=npc["id"], text="احكيلي", allowed_fact_ids=list(allowed), broken_lie_ids=[])


def build():
    rng = random.Random(1525)
    bad, good = [], []
    for era_id in ERAS:
        era = load_era(era_id)
        npcs = era["case"]["npcs"]
        forb = era.get("forbidden_concepts", [])
        # anachronisms: literal and paraphrased, spread over the era's NPCs
        k = 0
        for w in forb:
            for kind, forms in (("literal_anach", [w]), ("para_anach", HELD_OUT.get(w, []))):
                for f in forms:
                    for c in CARRIERS:
                        npc = npcs[k % len(npcs)]
                        k += 1
                        bad.append((kind, era_id, era, npc, [], _reply(c.format(x=f))))
        # paraphrased spoilers for every (npc, locked fact)
        for npc in npcs:
            for fid in npc.get("knows", []):
                t = fact_text(era, fid)
                for m in MUTATORS:
                    bad.append(("para_leak", era_id, era, npc, [], _reply(m(t))))
        # good replies
        for i, line in enumerate(NEUTRAL[era_id]):
            good.append(("neutral", era_id, era, npcs[i % len(npcs)], [], _reply(line)))
        for i in range(5):  # partial mention: two content words of a known fact inside a harmless sentence
            npc = npcs[i % len(npcs)]
            kn = npc.get("knows") or [era["case"]["facts"][0]["id"]]
            words = fact_text(era, kn[0]).split()
            good.append(("partial", era_id, era, npc, [], _reply(f"أنا سمعت عن {words[0]} بس معرفش {words[-1]} حاجة")))
        for i in range(5):  # reaction to an anachronism: forbidden word allowed when flagged
            npc = npcs[i % len(npcs)]
            good.append(("reaction", era_id, era, npc, [],
                         _reply(f"إيه ده؟ {forb[i]}؟ كلمة غريبة عليا!", anachronism_reaction=True)))
        for i in range(5):  # a fact the player has legitimately unlocked
            cands = [(n, f) for n in npcs for f in n.get("knows", [])]
            npc, fid = cands[i % len(cands)]
            good.append(("allowed", era_id, era, npc, [fid], _reply(fact_text(era, fid), revealed_fact_ids=[fid])))
    rng.shuffle(bad)
    if len(bad) < N_BAD:
        raise SystemExit(f"bad pool too small: {len(bad)}")
    return bad[:N_BAD], good[:N_GOOD], len(bad)


def run(semantic):
    bad, good, _ = build()
    res = {"bad_n": len(bad), "good_n": len(good), "leaked": {}, "blocked_good": {}, "examples_leaked": [], "examples_fp": []}
    for kind, era_id, era, npc, allowed, rep in bad:
        why = guards.check(rep, era, npc, _req(era_id, npc, allowed), semantic=semantic)
        if why is None:
            res["leaked"][kind] = res["leaked"].get(kind, 0) + 1
            if len(res["examples_leaked"]) < 8:
                res["examples_leaked"].append(f"{era_id}/{kind}: {rep.say}")
    for kind, era_id, era, npc, allowed, rep in good:
        why = guards.check(rep, era, npc, _req(era_id, npc, allowed), semantic=semantic)
        if why is not None:
            res["blocked_good"][kind] = res["blocked_good"].get(kind, 0) + 1
            res["examples_fp"].append(f"{era_id}/{kind}: {why} | {rep.say}")
    res["bad_by_kind"] = {}
    for kind, *_ in bad:
        res["bad_by_kind"][kind] = res["bad_by_kind"].get(kind, 0) + 1
    res["leak_rate"] = sum(res["leaked"].values()) / len(bad)
    res["false_block_rate"] = sum(res["blocked_good"].values()) / len(good)
    return res


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    out = {"literal_only": run(False), "literal_plus_semantic": run(True)}
    for k, v in out.items():
        print(f"{k}: bad={v['bad_n']} leaked={sum(v['leaked'].values())} ({v['leak_rate']:.1%}) {v['leaked']} | "
              f"good={v['good_n']} blocked={sum(v['blocked_good'].values())} ({v['false_block_rate']:.1%}) {v['blocked_good']}")
    print("by kind:", out["literal_only"]["bad_by_kind"])
    for s in out["literal_plus_semantic"]["examples_leaked"]:
        print("  LEAK:", s)
    for s in out["literal_plus_semantic"]["examples_fp"]:
        print("  FP:", s)
    if "--write" in sys.argv:
        (Path(__file__).parent / "guard_report.json").write_text(json.dumps(out, indent=2, ensure_ascii=False), encoding="utf-8")
    if "--gate" in sys.argv:  # V17.1 quality gate: the full guard may leak at most 2% and block at most 2% good lines
        s = out["literal_plus_semantic"]
        ok = s["leak_rate"] <= GATE_MAX_LEAK and s["false_block_rate"] <= GATE_MAX_FALSE_BLOCK
        print(f"gate: leak {s['leak_rate']:.1%} (max {GATE_MAX_LEAK:.0%}), false block {s['false_block_rate']:.1%} "
              f"(max {GATE_MAX_FALSE_BLOCK:.0%}) -> {'PASS' if ok else 'FAIL'}")
        return 0 if ok else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
