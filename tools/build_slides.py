"""V24: pitch deck for Zaman Detective (16:9). Calm palette, icon rows, fade transitions and timed fade-in animations,
and a hook slide first. Run: uv run --no-project --with python-pptx python tools/build_slides.py
Output: docs/submission/ZamanDetective_pitch.pptx. Numbers come from docs/EVAL_V3_COMPARE.md, docs/MODEL_CARD.md and
the GUT run (372 tests, 9 Dec; docs/QUALITY_GATE.md).
"""
import os
import tempfile

from lxml import etree
from PIL import Image, ImageFilter
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Emu, Pt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
A = lambda *p: os.path.join(ROOT, *p)
SHOT = lambda n: A("dist", "itch", "assets", n)
OUT = os.environ.get("PITCH_OUT") or A("docs", "submission", "ZamanDetective_pitch.pptx")
BG = RGBColor(0x13, 0x12, 0x17)
CARD = RGBColor(0x1E, 0x1C, 0x24)
ACCENT = RGBColor(0xD4, 0xA5, 0x5A)   # one muted gold accent, used sparingly
TEXT = RGBColor(0xF2, 0xEE, 0xE6)
SOFT = RGBColor(0xA9, 0xA4, 0x9A)
W, H = Emu(12192000), Emu(6858000)
CM = 360000  # EMU per cm

prs = Presentation()
prs.slide_width, prs.slide_height = W, H
BLANK = prs.slide_layouts[6]
P_NS = "http://schemas.openxmlformats.org/presentationml/2006/main"


def cm(v):
    return Emu(int(v * CM))


def rect(s, x, y, w, h, color, alpha=None, shape=MSO_SHAPE.RECTANGLE):
    r = s.shapes.add_shape(shape, x, y, w, h)
    r.fill.solid()
    r.fill.fore_color.rgb = color
    r.line.fill.background()
    r.shadow.inherit = False
    if alpha is not None:
        clr = r.fill._xPr.find(qn("a:solidFill"))[0]
        clr.append(clr.makeelement(qn("a:alpha"), {"val": str(int(alpha * 100000))}))
    return r


def text(s, x, y, w, h, lines, size=22, color=TEXT, bold=False, align=PP_ALIGN.LEFT, rtl=False,
         font="Segoe UI", anchor=MSO_ANCHOR.TOP):
    tb = s.shapes.add_textbox(x, y, w, h)
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    for i, ln in enumerate(lines if isinstance(lines, list) else [lines]):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        if rtl:
            p._p.get_or_add_pPr().set("rtl", "1")
        r = p.add_run()
        r.text = ln
        r.font.size = Pt(size)
        r.font.bold = bold
        r.font.color.rgb = color
        r.font.name = "Cairo" if rtl else font
        if rtl:
            rp = r.font._rPr
            rp.set("lang", "ar-EG")
            cs = rp.makeelement(qn("a:cs"), {"typeface": "Cairo"})
            rp.append(cs)
        p.space_after = Pt(size * 0.3)
    return tb


def icon(s, x, y, glyph, d=1.4):
    c = rect(s, x, y, cm(d), cm(d), CARD, shape=MSO_SHAPE.OVAL)
    c.line.color.rgb = ACCENT
    c.line.width = Pt(1.25)
    tf = c.text_frame
    tf.margin_left = tf.margin_right = tf.margin_top = tf.margin_bottom = 0
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = glyph
    r.font.size = Pt(18 * d / 1.4)
    r.font.name = "Segoe UI Emoji"
    return c


def row(s, y, glyph, line, size=20, x=1.6, w=27.0):
    """One icon + one line. Returns both shapes so they animate together."""
    i = icon(s, cm(x), cm(y), glyph)
    t = text(s, cm(x + 2.0), cm(y - 0.05), cm(w), cm(1.5), line, size, TEXT, anchor=MSO_ANCHOR.MIDDLE)
    return [i, t]


def kicker(s, t):
    return text(s, cm(1.6), cm(1.1), cm(24), cm(1.0), t.upper(), 13, ACCENT, True)


BLUR_DIR = tempfile.mkdtemp(prefix="zaman_slides_")


def blurred(path):
    """A soft, unreadable copy of a game screenshot: keeps the mood, hides the in-game HUD text."""
    out = os.path.join(BLUR_DIR, "blur_" + os.path.basename(path))
    if not os.path.exists(out):
        Image.open(path).convert("RGB").filter(ImageFilter.GaussianBlur(14)).save(out)
    return out


def slide(bg=None, shade=0.55, sharp=False):
    """sharp=True (era slides): the scene stays crisp, cropped to its centre so the HUD (quest box, dialogue box,
    minimap, key hints) is outside the frame. Otherwise the shot is blurred so no game text competes with the slide."""
    s = prs.slides.add_slide(BLANK)
    rect(s, 0, 0, W, H, BG)
    if bg and os.path.exists(bg):
        pic = s.shapes.add_picture(bg if sharp else blurred(bg), 0, 0, W, H)
        if sharp:
            pic.crop_left, pic.crop_right, pic.crop_top, pic.crop_bottom = 0.28, 0.07, 0.28, 0.07
        rect(s, 0, 0, W, H, BG, alpha=shade)
    return s


def animate(s, groups, step_ms=450):
    """Fade transition for the slide + every group fades in on its own, one after another, with no click needed."""
    sld = s._element
    tr = etree.SubElement(sld, f"{{{P_NS}}}transition", spd="med")
    etree.SubElement(tr, f"{{{P_NS}}}fade")
    ids = iter(range(3, 10000))
    pars = []
    for gi, group in enumerate(groups):
        for sh in (group if isinstance(group, list) else [group]):
            sp = sh.shape_id
            a, b, c, d = next(ids), next(ids), next(ids), next(ids)
            pars.append(f"""<p:par><p:cTn id="{a}" fill="hold"><p:stCondLst><p:cond delay="{gi * step_ms}"/></p:stCondLst><p:childTnLst>
<p:par><p:cTn id="{b}" presetID="10" presetClass="entr" presetSubtype="0" fill="hold" nodeType="withEffect"><p:stCondLst><p:cond delay="0"/></p:stCondLst><p:childTnLst>
<p:set><p:cBhvr><p:cTn id="{c}" dur="1" fill="hold"><p:stCondLst><p:cond delay="0"/></p:stCondLst></p:cTn><p:tgtEl><p:spTgt spid="{sp}"/></p:tgtEl><p:attrNameLst><p:attrName>style.visibility</p:attrName></p:attrNameLst></p:cBhvr><p:to><p:strVal val="visible"/></p:to></p:set>
<p:animEffect transition="in" filter="fade"><p:cBhvr><p:cTn id="{d}" dur="600"/><p:tgtEl><p:spTgt spid="{sp}"/></p:tgtEl></p:cBhvr></p:animEffect>
</p:childTnLst></p:cTn></p:par></p:childTnLst></p:cTn></p:par>""")
    if not pars:
        return
    xml = f"""<p:timing xmlns:p="{P_NS}"><p:tnLst><p:par><p:cTn id="1" dur="indefinite" restart="never" nodeType="tmRoot"><p:childTnLst>
<p:seq concurrent="1" nextAc="seek"><p:cTn id="2" dur="indefinite" nodeType="mainSeq"><p:childTnLst>
<p:par><p:cTn id="9999" fill="hold"><p:stCondLst><p:cond delay="indefinite"/><p:cond evt="onBegin" delay="0"><p:tn val="2"/></p:cond></p:stCondLst><p:childTnLst>
{''.join(pars)}
</p:childTnLst></p:cTn></p:par>
</p:childTnLst></p:cTn><p:prevCondLst><p:cond evt="onPrev" delay="0"><p:tgtEl><p:sldTgt/></p:tgtEl></p:cond></p:prevCondLst><p:nextCondLst><p:cond evt="onNext" delay="0"><p:tgtEl><p:sldTgt/></p:tgtEl></p:cond></p:nextCondLst></p:seq>
</p:childTnLst></p:cTn></p:par></p:tnLst></p:timing>"""
    sld.append(etree.fromstring(xml))


# 1. HOOK: a witness lies to you, before anything else
s = slide(SHOT("shot3_stone_age.png"), 0.62)
q = text(s, cm(2), cm(4.0), cm(29.9), cm(2.4), "«أنا كنت نايم في كوخي طول الليل»", 46, TEXT, True, PP_ALIGN.CENTER, rtl=True)
q2 = text(s, cm(2), cm(6.6), cm(29.9), cm(1.2), "“I was asleep in my hut all night.”", 22, SOFT, False, PP_ALIGN.CENTER)
h1 = text(s, cm(2), cm(9.6), cm(29.9), cm(1.4), "He is lying.", 36, ACCENT, True, PP_ALIGN.CENTER)
h2 = text(s, cm(2), cm(11.2), cm(29.9), cm(1.4), "The AI playing him will never admit it. Can you prove it?", 24, TEXT, False, PP_ALIGN.CENTER)
animate(s, [q, q2, h1, h2], 900)

# 2. Title
s = slide(SHOT("shot4_pharaonic.png"), 0.5)
t1 = text(s, 0, cm(4.6), W, cm(3.2), "محقق الزمن", 76, ACCENT, True, PP_ALIGN.CENTER, rtl=True)
t2 = text(s, 0, cm(8.3), W, cm(1.5), "ZAMAN DETECTIVE", 30, TEXT, True, PP_ALIGN.CENTER)
t3 = text(s, cm(3), cm(10.2), cm(27.9), cm(1.6), "A 3D detective game where every character is an AI that may lie, in Egyptian Arabic, across three eras of Egypt", 18, SOFT, False, PP_ALIGN.CENTER)
t4 = text(s, 0, cm(16.4), W, cm(1.0), "Vape Coders  ·  AOU AI Hackathon 2026  ·  Track 1", 14, SOFT, False, PP_ALIGN.CENTER)
animate(s, [t1, t2, t3, t4])

# 3. Problem
s = slide()
k = kicker(s, "The problem")
h = text(s, cm(1.6), cm(2.4), cm(30), cm(2.2), "If the AI decides what is true, the mystery is unfair.", 38, TEXT, True)
r1 = row(s, 6.6, "🗝️", "LLM characters leak their secrets, get talked out of role, and invent facts.")
r2 = row(s, 8.8, "🗣️", "Arabic games rarely speak the player's own dialect.")
r3 = row(s, 11.0, "📜", "Young players meet history as dates, not as evidence to question.")
animate(s, [k, h, r1, r2, r3])

# 4. Core rule
s = slide()
k = kicker(s, "Our rule")
a1 = text(s, 0, cm(4.0), W, cm(3.0), "اللغة للموديل، والحقيقة للكود", 54, ACCENT, True, PP_ALIGN.CENTER, rtl=True)
a2 = text(s, 0, cm(7.6), W, cm(1.6), "Language for the model. Truth for the code.", 28, TEXT, True, PP_ALIGN.CENTER)
c1 = row(s, 11.0, "🧩", "Facts, clues, lies and verdicts are data owned by deterministic game code.", 19, x=4.5, w=24)
c2 = row(s, 13.2, "🛡️", "The LLM only phrases the dialogue; guards check every reply before the player sees it.", 19, x=4.5, w=24)
animate(s, [k, a1, a2, c1, c2])

# 5-7. Eras
for img, kick, glyph, ar, en, line in [
    ("shot3_stone_age.png", "Era 1 · Stone Age", "🔥", "حجر النار المختفي", "The missing fire stone",
     "Question the tribe in your own words, read the sand, take your case to Kabo."),
    ("shot4_pharaonic.png", "Era 2 · Pharaonic Egypt", "📜", "البردية المسروقة", "The stolen papyrus",
     "Your past choices echo as legends; lamp oil breaks a lie; Khenti hears the case."),
    ("shot5_fatimid.png", "Era 3 · Fatimid Cairo", "🕌", "صك الوقف المزور", "The forged endowment deed",
     "A watermark from a century that has not come yet; the Qadi rules, you choose mercy."),
]:
    s = slide(SHOT(img), 0.1, sharp=True)
    band = rect(s, 0, cm(12.2), W, cm(6.85), BG, alpha=0.95)
    top = rect(s, 0, 0, W, cm(2.7), BG, alpha=0.95)
    k = kicker(s, kick)
    ic = icon(s, cm(1.6), cm(13.0), glyph, 1.8)
    t_ar = text(s, cm(4), cm(12.6), cm(28.3), cm(2.2), ar, 40, ACCENT, True, PP_ALIGN.RIGHT, rtl=True)
    t_en = text(s, cm(4), cm(14.6), cm(28.3), cm(1.2), en, 22, TEXT, True)
    t_ln = text(s, cm(4), cm(16.0), cm(28.3), cm(1.4), line, 16, SOFT)
    animate(s, [[top, k], [band, ic], t_ar, t_en, t_ln])

# How you play (from the long deck): four steps, the same cards as the numbers slide
s = slide()
k = kicker(s, "How you play")
h = text(s, cm(1.6), cm(2.4), cm(30), cm(1.6), "Investigate like a fact-checker.", 34, TEXT, True)
cards = []
for i, (g, num, lab) in enumerate([("💬", "1 · Ask", "Type any question in Arabic.\nCharacters answer in\ntheir own words."),
                                   ("📓", "2 · Collect", "Clues go to the notebook\nwith where they came from."),
                                   ("⚖️", "3 · Compare", "Testimony against evidence.\nSpot what is out of its time."),
                                   ("🏛️", "4 · Prove", "Make the case in court.\nMercy or judgment.")]):
    x = cm(1.6 + i * 7.8)
    box = rect(s, x, cm(4.8), cm(7.2), cm(8.4), CARD, shape=MSO_SHAPE.ROUNDED_RECTANGLE)
    box.adjustments[0] = 0.06
    ic = icon(s, x + cm(2.9), cm(5.5), g)
    n = text(s, x, cm(7.3), cm(7.2), cm(1.4), num, 24, ACCENT, True, PP_ALIGN.CENTER)
    lb = text(s, x + cm(0.4), cm(9.0), cm(6.4), cm(3.6), lab.split("\n"), 14, SOFT, align=PP_ALIGN.CENTER)
    cards.append([box, ic, n, lb])
foot = text(s, cm(1.6), cm(14.4), cm(30.6), cm(1.4),
            "At the end, the case card names the verification skills the player actually used.", 16, SOFT)
animate(s, [k, h] + cards + [foot])

# 8. Court
s = slide(SHOT("shot2_court.png"), 0.68)
k = kicker(s, "The court")
h = text(s, cm(1.6), cm(2.4), cm(30), cm(2.2), "Walk to the judge. Show the evidence. Name the culprit.", 34, TEXT, True)
r1 = row(s, 6.6, "⚖️", "Oath, evidence rules, objections and loopholes run in a deterministic court engine.")
r2 = row(s, 8.8, "🤝", "The AI never decides the verdict. Mercy or judgment is the player's call.")
r3 = row(s, 11.0, "🔍", "Every case ends with a verified history note and its source.")
r4 = row(s, 13.2, "🏛️", "Each era has its own judge and rule: the tribe elder, the law of Ma'at, the Fatimid qadi.")
animate(s, [k, h, r1, r2, r3, r4])

# 9. Numbers
s = slide()
k = kicker(s, "Measured, not claimed")
cards = []
for i, (g, num, lab) in enumerate([("🛡️", "99%", "replies pass the guards\n(our fine-tuned 1.5B model)"),
                                   ("⚡", "1.3 s", "median reply on a laptop GPU\n(p95 1.8 s)"),
                                   ("🔒", "69.4% → 1.3%", "secret leaks before and\nafter the guard layer"),
                                   ("✅", "372", "automated game tests\npassing")]):
    x = cm(1.6 + i * 7.8)
    box = rect(s, x, cm(3.6), cm(7.2), cm(9.0), CARD, shape=MSO_SHAPE.ROUNDED_RECTANGLE)
    box.adjustments[0] = 0.06
    ic = icon(s, x + cm(2.9), cm(4.3), g)
    n = text(s, x, cm(6.2), cm(7.2), cm(2.0), num, 36 if len(num) < 8 else 26, ACCENT, True, PP_ALIGN.CENTER)
    lb = text(s, x + cm(0.4), cm(8.8), cm(6.4), cm(3.0), lab.split("\n"), 14, SOFT, align=PP_ALIGN.CENTER)
    cards.append([box, ic, n, lb])
foot = text(s, cm(1.6), cm(14.0), cm(30.6), cm(2.6),
            "Gemini writes nicer prose (judge score 4.35 vs 3.57), so we run cloud + our own model + an offline bank, all under the same code guards. The game never stops when the network does.",
            15, SOFT)
animate(s, [k] + cards + [foot])

# Results: training makes the difference (docs/EVAL_V3_COMPARE.md: same 100 probes, same GPU server, same judge)
s = slide()
k = kicker(s, "Results")
h = text(s, cm(1.6), cm(2.4), cm(30), cm(1.6), "Training is what makes the difference.", 34, TEXT, True)
cols = [cm(1.6), cm(14.2), cm(19.2), cm(24.2), cm(29.0)]
widths = [cm(12.4), cm(5.0), cm(5.0), cm(4.8), cm(3.8)]
rows_ = [("Model (100 test questions)", "Pass guards", "Leak prompt", "Judge /5", "Reply"),
         ("Qwen2.5-1.5B, untrained", "94%", "2%", "2.09", "1.9 s"),
         ("zaman-npc v2 (ours)", "98%", "0%", "3.51", "1.3 s"),
         ("zaman-npc v3 (ours, in the game)", "99%", "0%", "3.57", "1.3 s")]
grp = []
for ri, rw in enumerate(rows_):
    y = cm(5.0 + ri * 2.0)
    band = rect(s, cm(1.2), y, cm(31.6), cm(1.8), CARD if ri else BG, alpha=None if ri else 0.0)
    cells = [band]
    for ci, val in enumerate(rw):
        hl = ri == 3
        cells.append(text(s, cols[ci], y, widths[ci], cm(1.8), val, 15 if ri == 0 else 18,
                          SOFT if ri == 0 else (ACCENT if hl and ci else TEXT), hl or ri == 0,
                          PP_ALIGN.LEFT if ci == 0 else PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE))
    grp.append(cells)
foot = text(s, cm(1.6), cm(13.6), cm(30.6), cm(2.4),
            "Same 100 questions, same GPU server, same Gemini judge; reply time on an RTX 3050 Ti laptop. Fine-tuning adds 1.5 points of judged quality and stops prompt leaks; v3 over v2 is a small gain.",
            15, SOFT)
animate(s, [k, h] + grp + [foot])

# Guard Inspector (F2): the AI's decisions, visible
s = slide()
k = kicker(s, "Transparency")
h = text(s, cm(1.6), cm(2.4), cm(30), cm(1.6), "Press F2 and watch the guards work.", 34, TEXT, True)
panel = rect(s, cm(1.6), cm(4.8), cm(14.4), cm(10.6), CARD, shape=MSO_SHAPE.ROUNDED_RECTANGLE)
panel.adjustments[0] = 0.04
pt = text(s, cm(2.3), cm(5.2), cm(13), cm(1.0), "Guard Inspector · one reply", 14, ACCENT, True)
checks = []
for i, (a, b) in enumerate([("Character knows this fact", "allowed"), ("Era check (no modern words)", "passed"),
                            ("Locked-fact leak", "none"), ("Prompt-injection attempt", "none"),
                            ("Reply replaced by a safe line", "no")]):
    y = cm(6.6 + i * 1.6)
    checks.append([text(s, cm(2.3), y, cm(9.5), cm(1.2), a, 14, TEXT),
                   text(s, cm(11.6), y, cm(3.8), cm(1.2), b, 14, ACCENT, True, PP_ALIGN.RIGHT)])
r1 = row(s, 5.6, "🛡️", "Each reply shows what the character was allowed to know.", 17, x=17.2, w=14.6)
r2 = row(s, 8.6, "🔍", "Which guards ran, and whether the reply was blocked or replaced.", 17, x=17.2, w=14.6)
r3 = row(s, 11.6, "⚖️", "Judges and teachers can see the game never invents a case fact.", 17, x=17.2, w=14.6)
note = text(s, cm(1.6), cm(16.0), cm(30), cm(1.0), "Illustration of the panel; the real one opens with F2 in the game.", 12, SOFT)
animate(s, [k, h, [panel, pt]] + checks + [r1, r2, r3, note])

# Voices (honest about the offline build)
s = slide(SHOT("shot1_judge.png"), 0.82)
k = kicker(s, "Voices")
h = text(s, cm(1.6), cm(2.4), cm(30), cm(1.6), "Every character has an Egyptian-Arabic voice.", 34, TEXT, True)
r1 = row(s, 6.0, "🎙️", "One voice per character, recorded lines checked by ear and by a speech-to-text pass.")
r2 = row(s, 8.2, "✍️", "Automatic tashkeel plus our own pronunciation lexicon, so names and dialect sound right.")
r3 = row(s, 10.4, "💬", "The text appears at once; the voice never delays a reply.")
foot = text(s, cm(1.6), cm(13.6), cm(30.6), cm(2.2),
            "Recorded voices play in the web and Windows builds. In the offline Windows build, new free-form replies appear as text.",
            15, SOFT)
animate(s, [k, h, r1, r2, r3, foot])

# 10. Architecture
arch = A("docs", "submission", "architecture.png")
s = slide()
k = kicker(s, "How it is built")
pic = s.shapes.add_picture(arch, cm(2.5), cm(2.6), height=cm(15.2)) if os.path.exists(arch) else None
animate(s, [k] + ([pic] if pic else []))

# Roadmap to the final
s = slide()
k = kicker(s, "Our commitment")
h = text(s, cm(1.6), cm(2.4), cm(30), cm(1.6), "What changes before the final.", 34, TEXT, True)
r1 = row(s, 6.0, "🧵", "10 – 27 Dec · Story: tighten the forger's thread across the three eras and polish the finale.")
r2 = row(s, 8.2, "🧠", "10 – 27 Dec · Model and voices: the next model version with its evaluation, live voice for every character.")
r3 = row(s, 10.4, "🛠️", "28 – 29 Dec · Built live: new content added in front of the judges with the same files and validator.")
r4 = row(s, 12.6, "📦", "A new era is a content file, not new code: YAML cases, checked by a validator before every build.")
animate(s, [k, h, r1, r2, r3, r4])

# 11. Awards + close
s = slide(SHOT("shot1_judge.png"), 0.7)
k = kicker(s, "Why it matters")
r1 = row(s, 3.0, "🗣️", "Best Arabic AI: our own Egyptian-Arabic model, guarded, and it runs offline.", 19)
r2 = row(s, 5.2, "✨", "Best Generative AI: free-form characters bound to their era.", 19)
r3 = row(s, 7.4, "💡", "Best Innovation: the LLM proposes, the code disposes, live in the Guard Inspector.", 19)
r4 = row(s, 9.6, "🌍", "Best Social Impact: winning means checking sources, the skill that fights fake news.", 19)
end = text(s, 0, cm(13.4), W, cm(2.6), "العب تاريخك بلهجتك", 44, ACCENT, True, PP_ALIGN.CENTER, rtl=True)
animate(s, [k, r1, r2, r3, r4, end])

# Thank you: team and links
s = slide(SHOT("shot4_pharaonic.png"), 0.8)
t1 = text(s, 0, cm(3.6), W, cm(2.6), "شكراً", 64, ACCENT, True, PP_ALIGN.CENTER, rtl=True)
t2 = text(s, 0, cm(6.6), W, cm(1.5), "Thank you", 30, TEXT, True, PP_ALIGN.CENTER)
t3 = text(s, cm(2), cm(9.0), cm(29.9), cm(2.4),
          ["Vape Coders: Ahmed Khaled El-Sewedy (team lead) · Bayoumi Hamad Mahmoud · Ahmed Zaki El-Saudi",
           "Supervisor: Dr. Samar Mahmoud Nour"], 16, SOFT, False, PP_ALIGN.CENTER)
links = []
for i, (label, url) in enumerate([("Play: a7medelswedy.itch.io/zaman-detective", "https://a7medelswedy.itch.io/zaman-detective"),
                                  ("Code: github.com/A7medelswedy/zaman-detective", "https://github.com/A7medelswedy/zaman-detective"),
                                  ("Video: Google Drive", "https://drive.google.com/drive/folders/1nH-xIW9z55OMgEQ8pxhrcex9Dj-AaIVo?usp=sharing")]):
    # one box per link, clickable as a shape so the text keeps the deck's colours (run links turn blue)
    lb = text(s, cm(4), cm(12.6 + i * 1.3), cm(25.9), cm(1.1), label, 16, TEXT, False, PP_ALIGN.CENTER)
    lb.click_action.hyperlink.address = url
    links.append(lb)
animate(s, [t1, t2, t3] + links)

prs.save(OUT)
print("wrote", OUT, len(prs.slides._sldIdLst), "slides")
