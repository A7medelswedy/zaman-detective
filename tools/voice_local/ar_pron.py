"""V22 pronunciation pass: turn a (partly) diacritized Arabic line into the text NileTTS reads best.

The owner picked hand-written tashkeel by ear (docs/voice_samples/v21_tashkeel) but heard three kinds of slips:
a vowel on a final ه / ة, a wrong "al-" (الليل, الخيل), and vowels at the end of a phrase. Rules, in order:

1. lexicon   : frequent game words get a hand-checked spelling (names, eras, الليل, الخيل, النيل ...).
2. article   : ال + sun letter -> bare lam + shadda on the letter (اللَّيْل); ال + moon letter -> لْ (الْخَيْل).
               Also after the clitics و ب ف ك ل (والْ, بالْ, ...).
3. h endings : a word-final ه or ة never carries a mark (Egyptian says -a / -u, not -ah with a vowel); the letter
               before ة gets a fatha so it is read "-a".
4. pause     : the last word of each phrase (before . ، ? ! ؛ : or the end) loses its case vowel / tanween and takes
               a sukun, unless it ends in a long vowel (ا و ي ى) or in ه / ة (rule 3).
   MSA lines keep their internal i'rab; dialect lines are written with Egyptian vowels in the source.

    from ar_pron import prepare; prepare("أَنَا كُنْت فِي الْمَعْبَدِ وَقْتَ الْغُرُوبِ.")
"""
from __future__ import annotations

import re

HARAKAT = "ًٌٍَُِّْ"  # tanween x3, fatha, damma, kasra, shadda, sukun
SHORT = "ًٌٍَُِْ"  # every mark except shadda
FATHA, SHADDA, SUKUN = "َ", "ّ", "ْ"
SUN = set("تثدذرزسشصضطظلن")
LONG = set("اويى")
PAUSE = ".،?!؛:؟…"
CLITICS = ("و", "ف", "ب", "ك", "ل")
_mark = re.compile(f"[{HARAKAT}]")

# hand-checked spellings; key = the bare word (no marks). Dialect forms, because most game lines are Egyptian.
LEXICON = {
    "الليل": "اللَّيْل", "ليل": "لَيْل", "الخيل": "الْخَيْل", "خيل": "خَيْل", "النيل": "النِّيل",
    "الهرم": "الْهَرَم", "الأهرام": "الْأَهْرَام", "فرعون": "فِرْعَوْن", "القاهرة": "الْقَاهْرَة",
    "ده": "دَه", "دي": "دِي", "دول": "دُول", "إيه": "إِيه", "ليه": "لِيه", "فين": "فِين", "مين": "مِين",
    "بيت": "بَيْت", "البيت": "الْبَيْت", "يوم": "يَوْم", "اليوم": "الْيَوْم", "عشان": "عَشَان",
    "أوبا": "أُوبَا", "نفرت": "نِفِرْت", "ماعت": "مَاعَت", "حمدان": "حَمْدَان", "طارق": "طَارِق",
    "أيوب": "أَيُّوب", "حسن": "حَسَن", "القاضي": "الْقَاضِي", "الخليفة": "الْخَلِيفَة", "المحتسب": "الْمُحْتَسِب",
    "البردي": "الْبَرْدِي", "بردية": "بَرْدِيَّة", "المعبد": "الْمَعْبَد", "الكاهن": "الْكَاهِن",
}


def bare(word: str) -> str:
    return _mark.sub("", word)


def _split_clitic(word: str) -> tuple[str, str]:
    """('و', 'الليل') for 'والليل'; ('', word) when there is no clitic before 'ال'."""
    b = bare(word)
    if b.startswith("ال"):
        return "", word
    if len(b) > 3 and b[0] in CLITICS and b[1:3] == "ال":
        i = 1
        while i < len(word) and word[i] in HARAKAT:
            i += 1
        return word[:i], word[i:]
    if b.startswith("لل") and len(b) > 3:  # لل = ل + ال with the alif dropped
        return "", word
    return "", word


def fix_article(word: str) -> str:
    pre, w = _split_clitic(word)
    if not bare(w).startswith("ال") or len(bare(w)) < 3:
        return word
    letters = [(c, "") for c in w if c not in HARAKAT]
    marks = []  # marks after each base letter
    for c in w:
        if c in HARAKAT:
            marks[-1] += c
        else:
            marks.append("")
    # letters[0] = ا, letters[1] = ل, letters[2] = first letter of the noun
    first = letters[2][0]
    marks[0] = ""  # hamzat wasl: no mark
    if first in SUN:
        marks[1] = ""
        if SHADDA not in marks[2]:
            marks[2] = SHADDA + marks[2]
    else:
        marks[1] = SUKUN
    return pre + "".join(c + m for (c, _), m in zip(letters, marks))


def fix_h_ending(word: str) -> str:
    m = re.match(f"^(.*?)([هة])([{HARAKAT}]*)$", word)
    if not m or len(bare(word)) < 2:
        return word
    head, h = m.group(1), m.group(2)
    if h == "ة":
        head = re.sub(f"[{SHORT}]*$", "", head)
        if not head.endswith(SHADDA):
            head += FATHA
    return head + h


def pause_form(word: str) -> str:
    b = bare(word)
    if not b or b[-1] in LONG or b[-1] in "هة":
        return word
    stem = re.sub(f"[{SHORT}]*$", "", word)  # drop the case vowel / tanween, keep a shadda
    return stem + SUKUN


def prepare(text: str, lexicon: dict[str, str] | None = None) -> str:
    lex = LEXICON if lexicon is None else lexicon
    out = []
    tokens = re.findall(rf"[^\s{re.escape(PAUSE)}]+|[{re.escape(PAUSE)}]+|\s+", text)
    words_at = [i for i, t in enumerate(tokens) if t.strip() and t[0] not in PAUSE]
    last_in_phrase = set()
    for n, i in enumerate(words_at):
        nxt = words_at[n + 1] if n + 1 < len(words_at) else len(tokens)
        if n + 1 == len(words_at) or any(tokens[j][0] in PAUSE for j in range(i + 1, nxt) if tokens[j].strip()):
            last_in_phrase.add(i)
    for i, t in enumerate(tokens):
        if i not in words_at:
            out.append(t)
            continue
        pre, w = _split_clitic(t)
        key = bare(w)
        if key in lex:
            t = pre + lex[key]
        elif not pre and len(key) > 2 and key[0] in "وفب" and key[1:] in lex:  # وده, فين ...
            t = t[0] + lex[key[1:]] if t[1] not in HARAKAT else t[:2] + lex[key[1:]]
        t = fix_article(t)
        t = fix_h_ending(t)
        if i in last_in_phrase:
            t = pause_form(t)
        out.append(t)
    return "".join(out)
