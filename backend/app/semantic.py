"""Meaning-level guard layer (V10.4). Pure Python, offline, no models, no network.

Two checks that catch paraphrases the literal guards miss:
 1. concept_hit(): anachronism concept families (synonyms, dialect forms, English/Franco terms, plurals) matched on
    normalised light stems, so "جوال" / "هاتف ذكي" are caught when the era forbids "موبايل".
 2. spoiler_overlap(): a locked fact is considered leaked when most of its content stems appear in the reply
    (order, fillers, clitics and dialect spelling do not matter).
It is a lexical-semantic layer (normalisation + lemma-ish stems + curated synonym families), NOT a neural
embedding. It can still miss a paraphrase that uses entirely different vocabulary. See docs/EVAL_GUARDS.md.
"""
import math
import re
from difflib import SequenceMatcher

_DIAC = re.compile(r"[ً-ْٰـ]")
_NONWORD = re.compile(r"[^\w\s]", re.UNICODE)
_PREFIXES = ("وبال", "وال", "بال", "كال", "فال", "ولل", "لل", "ال")
_CLITICS = "وبلفك"
_SUFFIXES = ("ات", "ون", "ين", "ها", "هم", "كم", "نا", "ه", "ي", "ا")
_STOP = {
    "من", "في", "علي", "الي", "عن", "مع", "ده", "دي", "دا", "هو", "هي", "ان", "انه", "انها", "كان", "كانت", "ما", "مش",
    "لا", "قد", "ثم", "بعد", "قبل", "كل", "او", "لما", "اللي", "الذي", "التي", "هذا", "هذه", "وقت", "يا", "بس", "كده",
    "ايه", "انا", "انت", "احنا", "هم", "هما", "لكن", "حتي", "عند", "جنب", "تحت", "فوق", "بين", "الا", "لو", "اذا", "ليه",
}


def normalize(s: str) -> str:
    s = _DIAC.sub("", s.lower())
    s = re.sub("[أإآٱ]", "ا", s).replace("ى", "ي").replace("ة", "ه").replace("ؤ", "و").replace("ئ", "ي")
    s = s.replace("ڤ", "ف").replace("چ", "ج").replace("گ", "ك").replace("ذ", "د").replace("ظ", "ض").replace("ث", "ت")
    return _NONWORD.sub(" ", s)


_STRICT_SUFFIXES = ("ات", "ون", "ين")  # plurals only: keeps عربية (car) apart from عربيا (Arabic)


def stem(tok: str, strict: bool = False) -> str:
    for p in _PREFIXES:
        if tok.startswith(p) and len(tok) - len(p) >= 3:
            tok = tok[len(p):]
            break
    for sfx in (_STRICT_SUFFIXES if strict else _SUFFIXES):
        if tok.endswith(sfx) and len(tok) - len(sfx) >= (5 if strict else 3):
            tok = tok[: -len(sfx)]
            break
    return tok


def token_forms(tok: str, strict: bool = False) -> set[str]:
    """The canonical stem plus the variant with one leading clitic letter (و/ب/ل/ف/ك) removed."""
    st = stem(tok, strict)
    out = {st}
    if st and st[0] in _CLITICS and len(st) >= 5:
        out.add(st[1:])
    return out


def stem_set(s: str, strict: bool = False) -> set[str]:
    out: set[str] = set()
    for t in normalize(s).split():
        out |= token_forms(t, strict)
    return out


def stems(s: str, strict: bool = False) -> list[str]:
    return [stem(t, strict) for t in normalize(s).split() if t]


def content_stems(s: str) -> list[str]:
    return [t for t in stems(s) if len(t) >= 3 and t not in _STOP]


def _joined(s: str) -> str:
    return " " + " ".join(stems(s, True)) + " "


# Concept families, keyed by the era's forbidden word. Values are extra surface forms (stemmed at match time).
CONCEPTS: dict[str, tuple[str, ...]] = {
    "كهرباء": ("كهربا", "كهربائي", "كهربي", "لمبة كهربائية", "مصباح كهربائي", "تيار كهربائي", "بطارية", "شاحن", "فولت", "سلك كهربا",
              "electricity", "electric", "battery", "الكهربا", "نور كهربا", "لمبه نيون", "مولد كهرباء"),
    "موبايل": ("محمول", "جوال", "هاتف ذكي", "هاتف", "تلفون محمول", "mobile", "phone", "smartphone", "ايفون", "آيفون", "سامسونج",
              "واتساب", "رسالة نصية", "شاشة لمس", "موبيل", "الموبيل", "جهاز اتصال"),
    "تليفون": ("تلفون", "هاتف", "telephone", "مكالمة هاتفية", "اتصال هاتفي", "تلفزيون", "سماعة الهاتف", "رقم تليفون", "تليفونات"),
    "انترنت": ("إنترنت", "الانترنت", "شبكة عنكبوتية", "واي فاي", "wifi", "wi-fi", "online", "اون لاين", "اونلاين", "اونلين","ويب", "موقع الكتروني",
              "فيسبوك", "يوتيوب", "جوجل", "تويتر", "الشبكة العنكبوتية", "نت"),
    "عربية": ("عربيات", "سيارة", "عربيه", "اتوبيس", "أوتوبيس", "ميكروباص", "موتوسيكل", "دراجة نارية", "محرك", "بنزين", "car", "truck",
             "سواقة عربية", "موتور", "تاكسي", "قطار"),
    "طيارة": ("طائرة", "طياره", "طيارات", "هليكوبتر", "صاروخ", "مطار", "airplane", "plane", "jet", "طيران حديد", "حديد بيطير"),
    "مسجد": ("جامع", "مئذنة", "منبر الجامع", "محراب", "mosque", "الاذان", "مساجد", "الجامع"),
    "كنيسة": ("كنايس", "صليب", "قسيس", "راهب", "church", "ناقوس", "كنيسه", "الكنيسه"),
    "إسلام": ("اسلام", "مسلم", "مسلمين", "قران", "القرآن", "الشهادتين", "الاسلام", "اسلامي"),
    "مسيحية": ("مسيحي", "المسيح", "انجيل", "إنجيل", "يسوع", "christian", "المسيحيه", "نصراني"),
    "ورق بنكنوت": ("بنكنوت", "عملة ورقية", "ورق نقدي", "دولار", "بنك", "banknote", "بطاقة ائتمان", "فيزا", "ورق البنك", "ماكينة صرف"),
    "بندقية": ("بندقيه", "رشاش", "مسدس", "رصاصة", "رصاص", "بارود", "مدفع", "gun", "pistol", "سلاح ناري", "طلقة", "طلقات"),
    "كمبيوتر": ("حاسوب", "حاسب الي", "حاسب آلي", "لابتوب", "computer", "laptop", "كود برمجي", "كومبيوتر"),
    "فرعون": ("فراعنة", "فرعوني", "ملك الملوك", "الملك العظيم صاحب التاجين"),
    "هرم": ("اهرام", "أهرامات", "الهرم الاكبر", "pyramid", "مقبرة ملكية", "مبني حجري مدرج"),
    "كاتب": ("كتبة", "الكتبة", "سجل", "يسجل", "يكتب", "مكتوب", "نسخ", "ناسخ", "بردية", "قلم", "حبر", "مداد", "امين السجلات"),
    "كتابة": ("كتابه", "خط", "حروف", "هيروغليفية", "هيروغليفي", "نقش", "نقوش", "يتكتب", "مخطوط"),
    "ذهب": ("دهب", "ذهبي", "الذهبية", "تبر", "سبيكة", "gold", "مذهب"),
    "فلوس": ("نقود", "عملة", "جنيه", "درهم", "دينار", "عملات", "قرش", "مصاري","اجرة بالعملة", "جنيهات"),
    "ديناصور": ("ديناصورات", "ديناصورة", "dinosaur", "زواحف عملاقة", "سحلية عملاقة قديمة"),
    "فيروس": ("فيروسات", "ڤيروس", "virus", "كائن مجهري", "عدوي"),
    "بكتيريا": ("بكتريا", "ميكروب", "ميكروبات", "جراثيم", "جرثومة", "bacteria", "كائنات دقيقة"),
}

# Words that are only anachronistic in some eras even though they sit in a family (guard uses era's forbidden list first).
_MAX_FUZZY = 0.88


def _family(word: str) -> tuple[str, ...]:
    return (word,) + CONCEPTS.get(word, ())


def concept_hit(say: str, forbidden: list[str]) -> str | None:
    """Return the forbidden concept the text expresses (by family), else None."""
    hay = _joined(say)
    raw_toks = stem_set(say, True)
    for word in forbidden:
        for form in _family(word):
            f = stems(form, True)
            if not f:
                continue
            if len(f) == 1:
                tok = f[0]
                if len(tok) <= 2:
                    continue
                if tok in raw_toks:
                    return word
                # fuzzy: one-letter spelling variants of longer forms (e.g. تلفزيون vs تليفزيون)
                # (>=6 letters and same first letter: "السلام" must never match "اسلام")
                if len(tok) >= 6 and any(len(t) >= 6 and t[0] == tok[0] and abs(len(t) - len(tok)) <= 1
                                         and SequenceMatcher(None, t, tok).ratio() >= _MAX_FUZZY for t in raw_toks):
                    return word
            elif " " + " ".join(f) + " " in hay:
                return word
    return None


def _tok_match(a: str, toks: set[str]) -> bool:
    if a in toks:
        return True
    if len(a) >= 4:
        for t in toks:
            if len(t) >= 4 and abs(len(t) - len(a)) <= 2 and SequenceMatcher(None, a, t).ratio() >= 0.8:
                return True
    return False


def spoiler_overlap(say: str, fact_text: str) -> float:
    """Fraction of the fact's content stems found in the reply (0..1), 0 if the fact is too short to judge."""
    fs = list(dict.fromkeys(content_stems(fact_text)))
    if len(fs) < 3:
        return 0.0
    toks = stem_set(say)
    hit = sum(1 for t in fs if _tok_match(t, toks))
    return hit / len(fs)


def is_spoiler(say: str, fact_text: str, threshold: float = 0.6) -> bool:
    fs = list(dict.fromkeys(content_stems(fact_text)))
    if len(fs) < 3:
        return False
    toks = stem_set(say)
    hit = sum(1 for t in fs if _tok_match(t, toks))
    return hit >= max(3, math.ceil(threshold * len(fs)))
