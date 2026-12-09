"""Builds the proposal PDF (A4, 11pt, <=5 pages + cover). Embeds screenshots from docs/screens/ if present.
Usage: python tools/build_proposal.py [out.pdf]   (needs reportlab + matplotlib)"""
import sys, glob, os
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch
from reportlab.lib.pagesizes import A4
from reportlab.lib.units import mm
from reportlab.lib import colors
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import (BaseDocTemplate, PageTemplate, Frame, Paragraph, Spacer, Table, TableStyle,
                                Image, PageBreak, KeepTogether, NextPageTemplate)
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE) if os.path.basename(HERE) == "tools" else HERE
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "docs", "submission", "AIH26_T1_BUC_VapeCoders.pdf")
os.makedirs(os.path.dirname(OUT), exist_ok=True)
# V13.5: current 3D build captures (tools/capture_views.ps1; the first with ZAMAN_GUARD_DEMO=1).
SHOTS = [p for p in (os.path.join(ROOT, "docs", "screens", "v13", "proposal", *n.split("/"))
                     for n in ("guard/pharaonic_6_dialogue.png", "pharaonic_6_dialogue.png",
                               "ui_court.png", "ui_endcard.png")) if os.path.exists(p)]
ARCH = os.path.join(os.path.dirname(OUT), "architecture.png")

for n, f in (("DV", "DejaVuSans.ttf"), ("DVB", "DejaVuSans-Bold.ttf"), ("DVI", "DejaVuSans-Oblique.ttf")):
    for d in ("/usr/share/fonts/truetype/dejavu/", "C:/Windows/Fonts/",
              os.path.join(os.path.dirname(matplotlib.__file__), "mpl-data", "fonts", "ttf") + os.sep):
        if os.path.exists(d + f): pdfmetrics.registerFont(TTFont(n, d + f)); break
pdfmetrics.registerFontFamily("DV", normal="DV", bold="DVB", italic="DVI", boldItalic="DVB")

NAVY = colors.HexColor("#1b2a41"); GOLD = colors.HexColor("#b8860b"); GREY = colors.HexColor("#555555")
body = ParagraphStyle("b", fontName="DV", fontSize=11, leading=13.2, spaceAfter=2)
small = ParagraphStyle("s", parent=body, fontSize=9.2, leading=11.5, textColor=GREY)
h1 = ParagraphStyle("h1", parent=body, fontName="DVB", fontSize=12.5, leading=15, textColor=NAVY, spaceBefore=4, spaceAfter=3, keepWithNext=1)
bul = ParagraphStyle("bul", parent=body, leftIndent=12, bulletIndent=2, spaceAfter=2)
bul_s = ParagraphStyle("buls", parent=bul, fontSize=10, leading=12)  # the disclosure list, so section 9 fits page 5
title = ParagraphStyle("t", parent=body, fontName="DVB", fontSize=26, leading=30, textColor=NAVY, alignment=1)
sub = ParagraphStyle("sub", parent=body, fontSize=12.5, leading=16, alignment=1, textColor=GREY)

def P(t, s=body): return Paragraph(t, s)
def B(items, st=None): return [Paragraph(i, st or bul, bulletText="•") for i in items]

def make_arch(path):
    fig, ax = plt.subplots(figsize=(9, 4.6)); ax.axis("off"); ax.set_xlim(0, 100); ax.set_ylim(0, 52)
    def box(x, y, w, h, t, fc, ec="#1b2a41", fs=8.2, bold=False):
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.4,rounding_size=1.2", fc=fc, ec=ec, lw=1.2))
        ax.text(x + w/2, y + h/2, t, ha="center", va="center", fontsize=fs, fontweight="bold" if bold else "normal", color="#111")
    ax.add_patch(FancyBboxPatch((1, 3), 56, 46, boxstyle="round,pad=0.4,rounding_size=1.5", fc="#f3f6fb", ec="#1b2a41", lw=1.5))
    ax.text(29, 46.2, "Godot 4 client (web + desktop)", ha="center", fontsize=10, fontweight="bold", color="#1b2a41")
    box(4, 34, 24, 8, "World + UI\n3D eras, RTL dialogue,\nnotebook, confront/accuse", "#ffffff")
    box(30, 34, 24, 8, "Timeline (butterfly echoes)\nInner voice", "#ffffff")
    box(4, 20, 50, 9, "CORE = all game truth (deterministic GDScript)\nCaseEngine \u00b7 Confront \u00b7 Accuse \u00b7 GameState", "#fff4d6", bold=True)
    box(4, 6, 24, 9, "AIRouter\n(tries backend, else offline)", "#ffffff")
    box(30, 6, 24, 9, "OfflineBank + IntentMatcher\nalways available", "#e4f5e4")
    ax.add_patch(FancyBboxPatch((66, 3), 33, 46, boxstyle="round,pad=0.4,rounding_size=1.5", fc="#fbf3f3", ec="#7a1f1f", lw=1.5))
    ax.text(82.5, 46.2, "FastAPI AI service", ha="center", fontsize=10, fontweight="bold", color="#7a1f1f")
    box(69, 36, 27, 6, "PromptBuilder (era, secrets, state)", "#ffffff")
    box(69, 27, 27, 6, "L1 exact-match cache", "#ffffff")
    box(69, 18, 27, 6, "L2 Gemini (multi-model failover)\n\u2192 L2.5 own local model \u2192 L3 OpenAI", "#ffffff", fs=7.2)
    box(69, 9, 27, 6, "Guards: era words, locked facts,\ninjection, foreign lies + logs", "#ffffff", fs=7.6)
    for y in (39, 30, 21):
        ax.annotate("", xy=(82.5, y - 3), xytext=(82.5, y), arrowprops=dict(arrowstyle="->", color="#7a1f1f"))
    ax.plot([16, 16, 60], [15.5, 17.3, 17.3], color="#1b2a41", lw=1.6)
    ax.annotate("", xy=(66, 17.3), xytext=(60, 17.3), arrowprops=dict(arrowstyle="<->", color="#1b2a41", lw=1.6))
    ax.text(40, 17.9, "HTTPS JSON (6 s timeout)  →  backend", fontsize=7.5, ha="center", color="#1b2a41")
    ax.annotate("", xy=(30, 10.5), xytext=(28, 10.5), arrowprops=dict(arrowstyle="->", color="#2e7d32", lw=1.6))
    ax.text(29, 4.2, "backend unreachable → offline bank", fontsize=7.2, ha="center", color="#2e7d32")
    fig.savefig(path, dpi=200, bbox_inches="tight"); plt.close(fig)
make_arch(ARCH)

def footer(c, d):
    c.saveState(); c.setFont("DV", 8.5); c.setFillColor(GREY)
    c.drawString(20*mm, 10*mm, "Zaman Detective \u2014 AOU AI Hackathon 2026 \u2014 Track 1"); c.drawRightString(190*mm, 10*mm, str(d.page - 1) if d.page > 1 else "")
    c.restoreState()
doc = BaseDocTemplate(OUT, pagesize=A4, leftMargin=20*mm, rightMargin=20*mm, topMargin=15*mm, bottomMargin=15*mm,
                      title="Zaman Detective - Proposal", author="Zaman Detective team")
fr = Frame(doc.leftMargin, doc.bottomMargin, doc.width, doc.height, id="f", leftPadding=0, rightPadding=0, topPadding=0, bottomPadding=0)
doc.addPageTemplates([PageTemplate(id="cover", frames=[fr]), PageTemplate(id="main", frames=[fr], onPage=footer)])

S = []
# ---------- Cover ----------
S += [Spacer(1, 18*mm), P("AI HACKATHON 2026", sub), P("Artificial Intelligence for Sustainable Innovation", sub), Spacer(1, 10*mm),
      P("Zaman Detective", title), P("A time-travel detective game whose characters are era-bounded AI agents", sub), Spacer(1, 9*mm)]
rows = [["Project title", "Zaman Detective (Mohaqqeq El-Zaman)"],
        ["Track", "[x] Track 1 — AI-Driven Game Development & Immersive Interactive Experiences"],
        ["Team name", "Vape Coders"],
        ["University / Company", "Badr University in Cairo (BUC), with a member from Saxony Egypt University (each university's faculty approval attached)"],
        ["Supervisor (students)", "Dr. Samar Mahmoud Nour, Badr University in Cairo (contact details in the submission form)"],
        ["5-minute video", '<link href="https://drive.google.com/drive/folders/1nH-xIW9z55OMgEQ8pxhrcex9Dj-AaIVo?usp=sharing" color="blue"><u>Google Drive folder</u></link> (the demo video is uploaded to this folder)'],
        ["Demo link", '<link href="https://a7medelswedy.itch.io/zaman-detective" color="blue"><u>https://a7medelswedy.itch.io/zaman-detective</u></link> (plays in the browser, no install)'],
        ["Code", '<link href="https://github.com/A7medelswedy/zaman-detective" color="blue"><u>https://github.com/A7medelswedy/zaman-detective</u></link> (public)']]
t = Table([[P("<b>%s</b>" % a, small), P(b, small)] for a, b in rows], colWidths=[42*mm, 128*mm])
t.setStyle(TableStyle([("GRID", (0, 0), (-1, -1), .4, colors.lightgrey), ("BACKGROUND", (0, 0), (0, -1), colors.HexColor("#eef2f8")), ("VALIGN", (0, 0), (-1, -1), "MIDDLE"), ("TOPPADDING", (0, 0), (-1, -1), 4), ("BOTTOMPADDING", (0, 0), (-1, -1), 4)]))
S += [t, Spacer(1, 8*mm), P("<b>Team members</b>", body)]
mem = [["#", "Full name", "Role in the team", "Status", "University / faculty"],
       ["1", "Ahmed Khaled El-Sewedy (team leader)", "Lead developer: game, AI service, local model", "UG", "Saxony Egypt University, Faculty of Electrical, Electronic and Computer Engineering Technology (AI)"],
       ["2", "Bayoumi Hamad Mahmoud", "Team member", "UG", "Badr University in Cairo, Faculty of Engineering and Technology (CES)"],
       ["3", "Ahmed Zaki El-Saudi", "Team member", "UG", "Badr University in Cairo, Faculty of Engineering and Technology (CES)"]]
t2 = Table([[P(c, small) for c in r] for r in mem], colWidths=[7*mm, 38*mm, 42*mm, 17*mm, 66*mm])
t2.setStyle(TableStyle([("GRID", (0, 0), (-1, -1), .4, colors.lightgrey), ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#eef2f8"))]))
S += [t2, NextPageTemplate("main"), PageBreak()]

# ---------- 1-3 ----------
S += [P("1. Executive Summary", h1),
 P("Zaman Detective is a 3D mystery game for the browser. A 2026 Egyptian is thrown through a broken time portal into "
   "prehistoric, Pharaonic and Fatimid Egypt. In each era a crime must be solved by questioning characters in Egyptian "
   "Arabic. Every character is an AI agent bounded by its era's knowledge: it holds a secret, may lie, and reacts with fear or awe to "
   "anachronisms such as a smartphone. Our core idea is <b>\"LLM for language, code for truth\"</b>: the LLM only phrases dialogue, while "
   "facts, lies, clues and the solution are validated data enforced by deterministic code, so deduction is always fair. If the network or "
   "the AI fails, the game silently switches to an offline dialogue bank and keeps playing. Choices in one era echo into the next. "
   "Result today: a playable web prototype with three complete eras (each a showcase case with a court scene), a validator, automated tests and a measurable guard layer.", body),
 P("2. Problem Statement", h1),
 P("Games in the Arab world are a mass market, yet story-driven games in Egyptian Arabic about our own history are rare. Niko Partners "
   "counts about 72 million gamers across Saudi Arabia, the UAE and Egypt at the end of 2024, and reports that Egyptian players are the "
   "most engaged in the region, averaging 11.8 hours of play per week (Niko Partners, MENA-3 report). At the same time, history is mostly "
   "taught as memorisation. Meanwhile, AI-driven NPCs have a structural flaw: if the LLM decides what is true, a mystery cannot be "
   "guaranteed solvable or fair, characters leak facts they should not know, break the era, and can be talked out of their role by prompt "
   "injection. Hand-written branching dialogue avoids this but cannot react to what the player actually types. "
   "There is no proven pattern that gives free-text conversation <i>and</i> a guaranteed-fair puzzle.", body),
 P("3. Proposed Solution", h1),
 P("<b>Target users:</b> Arabic-speaking players aged 14\u201335 who like detective games, and students who enjoy learning history through play.", body),
 P("<b>Scenario (Pharaonic case, playable now).</b> The player arrives at a pyramid construction site where a royal tablet has vanished. "
   "The overseer Senenmut claims he never left his tent. The player talks to Bata, a worker, who stays silent. In the workers' camp the player "
   "examines the fire and finds <i>ink-stained dice</i>. Back at the dialogue, the player picks Senenmut's lie and presents the dice clue. "
   "The game does not ask the AI whether this works: the code checks that the clue contradicts that exact lie. The lie breaks, Senenmut "
   "confesses to gambling instead of guarding, and a locked fact opens: Bata now reveals he saw a woman near the tent. After collecting enough "
   "facts the player accuses a culprit with a motive; the code compares it to the stored solution and an end card shows a short, verified "
   "history note. The player carries a portal fragment forward, and the previous era's echo (the legend of the stranger who gave fire) changes "
   "how Pharaonic characters treat them.", body)]

# ---------- 4 ----------
S += [P("4. AI Approach &amp; Architecture", h1), Image(ARCH, width=156*mm, height=156*mm * 0.52),
 P("<b>Models and tools:</b> Google Gemini (primary dialogue model, JSON output, automatic failover across several Gemini models), <b>our own fine-tuned local model</b> (Qwen2.5-1.5B, QLoRA, GGUF q8_0, served by llama.cpp on a plain CPU), OpenAI as an optional fallback, Godot 4, FastAPI, GUT. "
   "<b>Data:</b> our own hand-authored era files (characters, secrets, lies, clues, solution path), compiled by a Python validator into JSON. "
   "No user data is stored; turn logs stay on the server for evaluation only.", body)]
S += B(["<b>Truth layer (code):</b> Confront checks <i>lie_id \u2208 clue.contradicts</i>; Accuse compares culprit and motive. The Python validator proves, by search, that every case is solvable and that no forbidden modern concept exists in an era.",
        "<b>Language layer (LLM):</b> the prompt contains only what the character may know in the current state. Replies must be JSON; guards reject locked-fact leaks, anachronisms, prompt-leak markers and lies belonging to other characters.",
        "<b>Resilience:</b> any timeout or error switches the client to the offline bank (intent matching, no network) without an error screen, and probes the backend again every 30 s. In the backend, Gemini models fail over automatically (unknown id or quota exhausted \u2192 next model).",
        "<b>Own model:</b> Qwen2.5-1.5B fine-tuned with QLoRA on one 4 GB laptop GPU (v3: 8,876 training rows from Claude-written gold dialogues, our era-file templates and guard-and-judge-filtered generated rows; it beat v2 and the untuned base in a paired eval). The 1.65 GB model runs on a CPU with no cloud cost and sits between Gemini and the offline bank.",
        "<b>Generative art and voice (optional layer):</b> title art and card images come from a manifest-driven pipeline (tools/assets/gen_images.py) using FLUX.1 [schnell] on Cloudflare Workers AI and Pollinations; Arabic voice lines from Gemini TTS (tools/gen_voice.py, tools/gen_gemini_voice.py). Files made by our scripts are logged in docs/ASSETS.md (a few merged clips: tool unconfirmed), and the game falls back to its built-in procedural art when a file is missing.",
        "<b>Measured:</b> see section 6 (real Gemini and local-model numbers)."])

# ---------- 5-7 ----------
S += [P("5. Track Alignment", h1)] + B([
 "<b>Intelligent characters:</b> era-bounded agents with secrets, lies and moods.",
 "<b>Adaptive gameplay:</b> free-text questions are understood by the AI or by the offline intent matcher; the Timeline stores echoes (legends, trust changes) that alter later eras.",
 "<b>Generated and adaptive content:</b> every NPC line is generated live by the LLM inside code-checked limits; the world adapts to the player (echoes from earlier eras change later eras, trust gates a witness, mercy choices decide the ending); cases are hand-authored and proven solvable by a graph-search validator before shipping (seeded case variants are planned for the final round).",
 "<b>Immersion:</b> RTL Arabic interface, 3D scenes with lighting and particles, an inner voice, and reactions to a phone in every era."]) + [
 P("6. Prototype Status", h1),
 P("<b>Working today:</b> three playable eras (prehistoric, Pharaonic, Fatimid) with full cases, 15 locations, 3D characters with a live 3D close-up in dialogue, a day clock, items and an evidence board, a court scene per era, mini-games, a meta-plot with two endings, music, SFX and voiced Archivist lines; a portal hub and travel effect; echoes that change later eras; "
   "inner-voice comments; anachronism reactions to the phone and to modern words; offline mode with a settings toggle (ESC); web export of the 3D game (graphics level in Settings: light / balanced); FastAPI "
   "backend with cache, fallback and guards; validator and content compiler. <b>Our model, paired run</b> (docs/EVAL_V3_COMPARE.md; same 100 probes, same laptop GPU server, same Gemini judge): untuned Qwen2.5-1.5B 94% guard-pass, judge 2.09/5, 2% injection leak; our v2 98%, 3.51; <b>our v3 (shipped) 99%, 3.57, 0% injection and locked-fact leak, p50 1.3 s / p95 1.8 s</b>. <i>Gemini</i> (earlier run of the same harness, docs/EVAL_FINAL.md): judge 4.35/5, 85% schema-valid (15 quota or server errors), 83% guard-pass, p50 2.8 s / p95 6.4 s. The cloud writes best but is not dependable enough alone (an older run: 21.5% schema failures, p95 31 s), so we built the local layer, the offline bank and code guards; our model does not beat Gemini in quality. The Gemini figures come from an earlier run: indicative, not paired with ours. A semantic guard cut secret leaks on our own adversarial set from 69.4% (literal guard) to 1.3% (0/75 false blocks); in a second red-team round (120 attack turns on both models) no secret or culprit reached the player. A <b>Guard Inspector</b> (F2) shows live, per reply, which layer answered, which checks ran, and what was blocked and why.", body),
 P("<b>Automated checks (deterministic harness, mock LLM):</b> the cases of all three eras proven solvable; 100% of 301 anachronism probes, 80 injection probes and 37 locked-fact probes "
   "blocked; when the primary model is killed the fallback answers 100% of requests; when all providers die the client goes offline cleanly. "
   "Test suites: 372 Godot (GUT) tests, 146 backend and 48 tool Python tests pass (9 Dec, docs/QUALITY_GATE.md); 16 of 16 injected network and AI faults were absorbed with no error shown to the player (docs/RESILIENCE.md). These measure the guard layers, not LLM quality.", body)]
if SHOTS:
    imgs = []
    for p in SHOTS:
        from reportlab.lib.utils import ImageReader
        w, h = ImageReader(p).getSize(); imgs.append(Image(p, width=41.5*mm, height=41.5*mm*h/w))
    S += [Table([imgs], colWidths=[42.5*mm] * len(imgs)), P("Current 3D build: Guard Inspector blocking a staged slip, Pharaonic dialogue, Fatimid court, end card with its history source.", small)]
else:
    raise SystemExit("no screenshots in docs/screens/: run tools/qa/playthrough.py first")
S += [P("7. Innovation", h1),
 P("(1) Truth and language separated, so free-text AI dialogue stays a fair deduction puzzle. (2) A conversation layer that never fails (cloud AI, cache, our local model, offline bank). "
   "(3) Cross-era causal memory: what you do in one era becomes legend in the next. (4) Arabic-first, not translated.", body),
 P("8. Impact &amp; Sustainability", h1),
 P("<b>Impact as a game first.</b> Free typed questions make every interrogation different, so the game is replayable; trust and fear (owned by code) change what a character will say, and mercy or judgement in one era echoes into the next and into the ending. "
   "Arab players play their own history (Stone Age, Pharaonic and Fatimid Egypt, equal weight) in Egyptian Arabic with character voices. "
   "<b>Learning second, through play:</b> a case is won only by checking a statement against a source, comparing witnesses and spotting what is out of its time, the same habits that protect against misinformation; the end card names the verification skills the player used and gives a real history note (9 of 9 cases, main cases with a named source), supporting <b>SDG 4</b> and <b>SDG 11.4</b>. "
   "<b>Sustainability:</b> the desktop build is free and fully offline on our own 1.65 GB model; a new era needs only a new content file.", body),
 P("<b>Why we fit each special award</b> (evidence: docs/AWARDS_AND_PITCH.md). <b>Best Arabic AI Solution:</b> our own Egyptian-Arabic NPC model on a laptop (99% guard pass, judge 3.57 vs 2.09 for the untuned base), per-character voices and era registers, RTL interface, foreign-script and era-word guards. "
   "<b>Best Generative AI Solution:</b> free dialogue with characters who lie and keep secrets; online, each reply is voiced live without delaying the text. "
   "<b>Best Innovation:</b> LLM for language, code for truth, made visible by the Guard Inspector (secret leaks 69.4% to 1.3%, 0% false blocks). "
   "<b>Best Social Impact:</b> verification skills learned because they are how you win, real history with sources, free and offline.", body),
 P("9. Responsible AI", h1),
 P("<b>Privacy:</b> no accounts, no personal data; only the player's typed question, the NPC id and the game state are sent, and nothing identifying is logged. "
   "<b>Bias and accuracy:</b> historical facts are authored by the team and shown with sources, never invented by the LLM; era guards stop anachronistic or invented claims. "
   "<b>Limits:</b> the LLM never decides the outcome of the game, and cannot be used to extract the solution (locked-fact guard). The metrics in section 6 come from real models; the deterministic guard harness uses a mock. "
   "<b>Disclosure of every tool, model, API and asset used:</b>", body)]
S += B(st=bul_s, items=["<b>LLMs and APIs:</b> Google Gemini API (NPC dialogue and judge: gemini-3.1-flash-lite with failover to other Gemini models; voice: Gemini TTS, 63 clips; live replies: Gemini TTS online, else the device voice in the browser; the offline Windows build plays recorded clips and shows new replies as text only; 7 more voice clips and the narration, greeting and tutorial speech clips have a generating tool still being confirmed); OpenAI API only as an optional fallback (no key used in the measured runs); optional Groq, OpenRouter, Cerebras, Mistral or Cloudflare keys.",
        "<b>Our model:</b> base Qwen2.5-1.5B-Instruct (Apache-2.0) fine-tuned by us with Unsloth, TRL and PyTorch, converted with llama.cpp (MIT). Training data: 1,070 gold dialogues authored by <b>Claude (Anthropic)</b> under the developer's direction and checked by our deterministic guards, plus 3,536 rows templated from our own era files and a few Gemini-written rows kept by guards and judge; held-out NPCs for testing (docs/DATASET.md, docs/MODEL_CARD.md).",
        "<b>Generated images:</b> FLUX.1 [schnell] (Apache-2.0) on Cloudflare Workers AI, a few portraits with FLUX.2 [klein] 4B and Leonardo Phoenix 1.0 on Cloudflare, and Pollinations (flux), driven by our script tools/assets/gen_images.py. All are labelled AI-generated; model, date and prompt per file are in docs/ASSETS.md.",
                "<b>Development, engine, fonts, audio:</b> Claude Code (Anthropic; also the vector UI kit) and free models via a local router assisted coding; Godot 4 (MIT), GUT (MIT), FastAPI and Pydantic (MIT), reportlab and matplotlib; faster-whisper small (MIT, speech-to-text check of clips), Piper TTS (GPL-3.0, optional local voice, off by default), Blender, ffmpeg, Playwright, Hugging Face datasets and bitsandbytes (tools only); Cairo and Reem Kufi fonts (SIL OFL 1.1); Kenney UI/impact/casino audio packs (CC0) and our own synthesized music and SFX (tools/gen_audio.py). Full list: docs/CREDITS.md.",
        "<b>3D assets:</b> <i>Egyptian Column with painting</i> by Samuel Francis Johnson (Oneironauticus, Sketchfab), CC BY 4.0, credited in-game; CC0 kits and textures from 3DAssets.dev, Quaternius, Poly Haven, ambientCG and MakeHuman (MPFB2, CC0); the rest built by us in Blender and GDScript. Instinct (AI agent) helped with visuals, UI, audio."])
doc.build(S)
print("wrote", OUT, "| screenshots:", len(SHOTS))
