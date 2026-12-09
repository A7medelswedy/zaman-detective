"""Title, problem, numbers and end cards for the video (1920x1080 PNG in video/cards/), in the game's palette.

Rendered as HTML in Chrome through Playwright, because the browser shapes Arabic correctly (Pillow without
libraqm does not). Fonts: the game's Cairo and Reem Kufi (SIL OFL).
Numbers come from docs/MODEL_CARD.md and docs/EVAL_FINAL.md; update them here if those files change.
  python tools/video/make_cards.py
"""
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "video" / "cards"
FONTS = (ROOT / "game/assets/fonts").as_uri()

CSS = f"""
@font-face {{ font-family: Cairo; src: url('{FONTS}/Cairo.ttf'); }}
@font-face {{ font-family: Kufi; src: url('{FONTS}/ReemKufi.ttf'); }}
html, body {{ margin: 0; width: 1920px; height: 1080px; background: #17120d; color: #f0e6d2; font-family: Cairo; }}
.f {{ position: absolute; inset: 40px; border: 4px solid #d6a84a; outline: 2px solid #5a4623; outline-offset: -18px;
      display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 28px; text-align: center; }}
.k {{ font-family: Kufi; color: #d6a84a; }}
.dim {{ color: #aa9b82; }} .gold {{ color: #d6a84a; }}
table {{ border-collapse: collapse; width: 1560px; font-size: 48px; direction: rtl; }}
td {{ padding: 22px 0; border-bottom: 1px solid #3a2e1c; }} td.v {{ color: #d6a84a; text-align: left; direction: ltr; }}
td.l {{ text-align: right; direction: rtl; width: 52%; padding-left: 40px; padding-right: 20px; }}
"""

CARDS = {
    "title": """<div class=f><div class=k style="font-size:200px;line-height:1">محقق الزمن</div>
      <div style="font-size:84px">Zaman Detective</div>
      <div dir=rtl style="font-size:52px">لعبة تحقيق بالعربي المصري في تلات عصور من تاريخ مصر</div>
      <div class=dim style="font-size:40px;margin-top:40px">AOU AI Hackathon 2026 &nbsp;|&nbsp; Track 1 &nbsp;|&nbsp; Vape Coders</div></div>""",
    "problem": """<div class=f dir=rtl><div class=k style="font-size:84px">المشكلة</div>
      <div style="font-size:56px">لو الذكاء الاصطناعي هو اللي بيقرر الحقيقة:</div>
      <div class=dim style="font-size:56px">اللغز مش عادل، والشخصية تتخدع وتقول السر</div>
      <div class=k style="font-size:84px;margin-top:60px">الحل</div>
      <div style="font-size:76px">اللغة للموديل... والحقيقة للكود</div></div>""",
    "numbers": """<div class=f><div class=k dir=rtl style="font-size:66px">أرقام متقاسة من ملفات التقييم في الريبو</div><table>
      <tr><td class=l>تسريب الأسرار مع حراس الكود</td><td class=v>69.4% → 1.3% (0% false blocks)</td></tr>
      <tr><td class=l>موديلنا المصري على كارت لابتوب</td><td class=v>1.3 s (p50, RTX 3050 Ti)</td></tr>
      <tr><td class=l>ردود موديلنا اللي عدّت الحراس</td><td class=v>99% (100 probes; base 94%)</td></tr>
      <tr><td class=l>بنك الردود الأوفلاين</td><td class=v>986 lines · 100% pass</td></tr>
      <tr><td class=l>جودة الكلام (حَكَم Gemini، من 5)</td><td class=v>ours 3.57 · base 2.09</td></tr></table>
      <div class=dim style="font-size:30px">docs/EVAL_V3_COMPARE.md · docs/EVAL_FINAL.md</div></div>""",
    "end": """<div class=f><div class=k dir=rtl style="font-size:120px">العب تاريخك بلهجتك</div>
      <div style="font-size:76px">Vape Coders</div>
      <div style="font-size:40px">Ahmed Khaled El-Sewedy (lead) · Bayoumi Hamad Mahmoud · Ahmed Zaki El-Saudi</div>
      <div class=dim style="font-size:36px">Supervisor: Dr. Samar Mahmoud Nour, Badr University in Cairo</div>
      <div class=gold style="font-size:44px;margin-top:50px">Demo: see the proposal cover</div></div>""",
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(channel="chrome")
        pg = b.new_page(viewport={"width": 1920, "height": 1080})
        for name, body in CARDS.items():
            tmp = OUT / "_card.html"  # a file page, so the file:// fonts are allowed to load
            tmp.write_text(f"<html><head><meta charset=utf-8><style>{CSS}</style></head><body>{body}</body></html>",
                           encoding="utf-8")
            pg.goto(tmp.as_uri())
            pg.evaluate("document.fonts.ready")
            pg.wait_for_timeout(300)
            pg.screenshot(path=str(OUT / f"{name}.png"))
            print("wrote", OUT / f"{name}.png")
        b.close()
    (OUT / "_card.html").unlink(missing_ok=True)
