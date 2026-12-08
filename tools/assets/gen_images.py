"""Generate art with the Gemini image API from art_manifest.yaml (V8.1).

Usage: python tools/assets/gen_images.py [--list] [--dry-run] [--era E] [--only ID] [--force]
Backend: env GEN_IMAGE_BACKEND = freellmapi (default, local free router, tools/providers.local.json,
model env FREELLM_IMAGE_MODEL, default @cf/black-forest-labs/flux-1-schnell), pollinations (env POLLINATIONS_API_KEY,
POLLINATIONS_MODEL default flux) or gemini (needs billing).
Keys are never printed. Existing files are skipped (resume). Flags: --pause SECONDS, --limit N.
"""
import argparse
import base64
import datetime
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import yaml


def _as_png(data: bytes) -> bytes:
    """Godot needs real PNG bytes behind a .png name; the APIs often return JPEG."""
    if data[1:4] == b"PNG":
        return data
    import io

    from PIL import Image

    out = io.BytesIO()
    Image.open(io.BytesIO(data)).convert("RGB").save(out, "PNG")
    return out.getvalue()

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "tools/assets/art_manifest.yaml"
OUT = ROOT / "game/assets/art/generated"
ASSETS_MD = ROOT / "docs/ASSETS.md"
BACKEND = os.environ.get("GEN_IMAGE_BACKEND", "freellmapi")
MODEL = (os.environ.get("FREELLM_IMAGE_MODEL", "@cf/black-forest-labs/flux-1-schnell")
         if BACKEND == "freellmapi" else os.environ.get("GEMINI_IMAGE_MODEL", "gemini-2.5-flash-image"))
PROVIDERS = ROOT / "tools/providers.local.json"

BASE = ("illustrated storybook, hand-painted gouache and ink, rich detail, soft painterly light, "
        "clear readable silhouette, no text, no letters, no calligraphy, no signs or signboards, no logos, no watermark, "
        "no real people, no modern objects")
STYLES = {
    "prehistoric": "cave-painting ochre and charcoal palette, warm firelight against deep dark blues, "
                   "rough pigment textures, hand-print motifs, Nile valley reeds and rock shelters",
    "pharaonic": "golden sandstone, lapis blue and turquoise accents, bold black outlines, papyrus paper "
                 "texture, Egyptian mural influence with depth, bright desert sun",
    "fatimid": "arabesque patterns, mashrabiya screens, hanging brass lanterns, emerald and gold, "
               "warm dusk glow, carved stone and tile, bustling medieval Cairo",
    "shared": "timeless mystical palette of indigo, gold and warm parchment, faint star motifs",
}
KIND = {
    "portrait": "bust portrait, centred, plain soft background",
    "backdrop": "wide location scene, empty foreground for characters",
    "icon": "single object centred on a plain background",
}


def load_key() -> str:
    key = os.environ.get("GEMINI_API_KEY", "")
    env = ROOT / "backend/.env"
    if not key and env.exists():
        for line in env.read_text(encoding="utf-8").splitlines():
            if line.startswith("GEMINI_API_KEY="):
                key = line.split("=", 1)[1].strip().strip('"')
    return key


def build_prompt(a: dict) -> str:
    return f"{a['prompt']}. {KIND.get(a['kind'], '')}. Style: {STYLES[a['era']]}. {BASE}."


def generate_router(prompt: str, retries: int = 5, model: str = "") -> bytes:
    cfg = json.loads(PROVIDERS.read_text(encoding="utf-8"))
    url = cfg["base_url"].rstrip("/") + "/images/generations"
    body = json.dumps({"model": model or MODEL, "prompt": prompt}).encode()
    last = None
    for i in range(retries):
        req = urllib.request.Request(url, body, {
            "Content-Type": "application/json", "Authorization": "Bearer " + cfg["api_key"]})
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                item = json.load(r)["data"][0]
            if item.get("b64_json"):
                return base64.b64decode(item["b64_json"])
            if item.get("url"):
                with urllib.request.urlopen(item["url"], timeout=120) as r:
                    return r.read()
            last = "no image in reply"
        except urllib.error.HTTPError as e:
            try:
                detail = e.read().decode("utf-8", "replace").replace("\n", " ")[:220]
            except Exception:
                detail = ""
            last = f"HTTP {e.code} {detail}".strip()
            if e.code not in (429, 500, 502, 503, 504):
                break
        except Exception as e:
            last = type(e).__name__
        time.sleep(min(120, 10 * 2 ** i))
    raise RuntimeError(f"generation failed: {last}")


FALLBACKS = [m.strip() for m in os.environ.get(
    "FREELLM_IMAGE_FALLBACKS",
    "@cf/black-forest-labs/flux-2-klein-4b,@cf/leonardo/lucid-origin,@cf/leonardo/phoenix-1.0,"
    "@cf/black-forest-labs/flux-2-klein-9b").split(",") if m.strip()]
USED_MODEL = MODEL
_IMG_HINT = r"flux|sdxl|stable[-_ ]?diffusion|diffusion|imagen|dall|lucid|phoenix|kolors|hidream|playground|recraft|ideogram|seedream|image"
_IMG_SKIP = r"pollinations|sana|embed|tts|whisper|video|vision|ocr|rerank|chat|instruct|llama|qwen|gemma|gpt-oss"
_DISCOVERED: list = []


def discover_router_image_models() -> list:
    """Ask the router which other image-capable models it lists (any provider, not only Cloudflare).
    Pollinations/sana are skipped on purpose: watermarked and 1 image per 45 s."""
    import re
    global _DISCOVERED
    if _DISCOVERED:
        return _DISCOVERED
    try:
        cfg = json.loads(PROVIDERS.read_text(encoding="utf-8"))
        req = urllib.request.Request(cfg["base_url"].rstrip("/") + "/models",
                                     headers={"Authorization": "Bearer " + cfg["api_key"]})
        with urllib.request.urlopen(req, timeout=30) as r:
            ids = [m.get("id", "") for m in json.load(r).get("data", [])]
    except Exception:
        return []
    found = [i for i in ids if re.search(_IMG_HINT, i, re.I) and not re.search(_IMG_SKIP, i, re.I)]
    _DISCOVERED = [i for i in found if i != MODEL and i not in FALLBACKS]
    if _DISCOVERED:
        print("  [router] extra image-capable models found:", ", ".join(_DISCOVERED))
    return _DISCOVERED


def generate_router_any(prompt: str) -> bytes:
    """Primary model first; if it keeps failing, try the other free router image models once each."""
    global USED_MODEL
    USED_MODEL = MODEL
    try:
        return generate_router(prompt, retries=3)
    except RuntimeError as first:
        for m in FALLBACKS + discover_router_image_models():
            if m == MODEL:
                continue
            try:
                data = generate_router(prompt, retries=1, model=m)
            except RuntimeError:
                continue
            USED_MODEL = m
            print(f"  (fallback model used: {m})")
            return data
        raise first


def generate_pollinations(prompt: str, aspect: str, retries: int = 4) -> bytes:
    """Pollinations (gen.pollinations.ai). Key only from env POLLINATIONS_API_KEY (never stored in code)."""
    import urllib.parse
    key = os.environ.get("POLLINATIONS_API_KEY", "").strip()
    if not key:
        raise RuntimeError("POLLINATIONS_API_KEY not set")
    w, h = (1280, 720) if aspect == "16:9" else (1024, 1024)
    model = os.environ.get("POLLINATIONS_MODEL", "flux")
    url = ("https://gen.pollinations.ai/image/" + urllib.parse.quote(prompt[:1500], safe="")
           + f"?model={model}&width={w}&height={h}&nologo=true&seed={int(time.time()) % 100000}")
    last = None
    for i in range(retries):
        req = urllib.request.Request(url, headers={"Authorization": "Bearer " + key,
                                                   "User-Agent": "zaman-detective/1.0"})
        try:
            with urllib.request.urlopen(req, timeout=180) as r:
                data = r.read()
            if data[:4] in (b"\x89PNG", b"\xff\xd8\xff\xe0", b"\xff\xd8\xff\xe1") or data[:3] == b"\xff\xd8\xff":
                return data
            last = "reply is not an image"
        except urllib.error.HTTPError as e:
            try:
                detail = e.read().decode("utf-8", "replace").replace("\n", " ")[:200]
            except Exception:
                detail = ""
            last = f"HTTP {e.code} {detail}".strip()
            if e.code in (401, 402, 403):
                break
        except Exception as e:
            last = type(e).__name__
        time.sleep(min(60, 8 * 2 ** i))
    raise RuntimeError(f"generation failed: {last}")


def generate(prompt: str, aspect: str, key: str, retries: int = 3) -> bytes:
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent"
    body = {"contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {"responseModalities": ["IMAGE"],
                                 "imageConfig": {"aspectRatio": aspect}}}
    req = urllib.request.Request(url, json.dumps(body).encode(), {
        "Content-Type": "application/json", "x-goog-api-key": key})
    last = None
    for i in range(retries):
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                data = json.load(r)
            for p in data["candidates"][0]["content"]["parts"]:
                inline = p.get("inlineData") or p.get("inline_data")
                if inline:
                    return base64.b64decode(inline["data"])
            last = "no image part in reply"
        except urllib.error.HTTPError as e:
            last = f"HTTP {e.code}"
        except Exception as e:  # network / parse
            last = type(e).__name__
        time.sleep(2 ** (i + 1))
    raise RuntimeError(f"generation failed: {last}")


def log_asset(a: dict, prompt: str) -> None:
    row = (f"| {a['id']} | {a['era']} | {USED_MODEL if BACKEND == 'freellmapi' else ('pollinations/' + os.environ.get('POLLINATIONS_MODEL', 'flux')) if BACKEND == 'pollinations' else MODEL} | {datetime.date.today()} | "
           f"AI-generated (own) | {prompt[:120]} |\n")
    text = ASSETS_MD.read_text(encoding="utf-8")
    if "## Generated art" not in text:
        text += ("\n## Generated art (V8)\n| id | era | model | date | license | prompt |\n"
                 "|---|---|---|---|---|---|\n")
    ASSETS_MD.write_text(text + row, encoding="utf-8")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--era")
    ap.add_argument("--only")
    ap.add_argument("--force", action="store_true")
    ap.add_argument("--pause", type=float, default=4.0)
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--models", action="store_true", help="print the router image models this script can fall back to, then exit")
    ap.add_argument("--auto", action="store_true", help="never stop: retry failed assets with growing waits until all exist")
    args = ap.parse_args()
    if args.models:
        print("primary:", MODEL)
        print("built-in fallbacks:", ", ".join(FALLBACKS))
        extra = discover_router_image_models()
        print("discovered on the router:", ", ".join(extra) if extra else "(none beyond the above)")
        return 0
    assets = yaml.safe_load(MANIFEST.read_text(encoding="utf-8"))["assets"]
    assets = [a for a in assets
              if (not args.era or a["era"] == args.era) and (not args.only or a["id"] == args.only)]
    # Quota is scarce (~25 images/day on the free Cloudflare plan): backdrops first, then base portraits,
    # then the optional "_afraid" variants, then test images. Existing files are skipped anyway.
    def _prio(a):
        i = a["id"]
        return 0 if i.startswith("backdrop_") else 2 if i.endswith("_afraid") else 3 if i.startswith("test_") else 1
    assets.sort(key=_prio)
    offline = args.list or args.dry_run
    key = "" if (offline or BACKEND in ("freellmapi", "pollinations")) else load_key()
    if not offline and not key and BACKEND not in ("freellmapi", "pollinations"):
        print("GEMINI_API_KEY missing (backend/.env); nothing generated.")
        return 2
    global PASS_DONE
    PASS_DONE = 0
    done = 0
    failed = 0
    consec = 0
    for a in assets:
        path = OUT / a["era"] / f"{a['id']}.png"
        prompt = build_prompt(a)
        if args.list:
            print(a["id"], a["era"], a["kind"], "exists" if path.exists() else "missing")
        elif path.exists() and not args.force:
            print("skip", a["id"])
        elif args.dry_run:
            print(a["id"], "->", prompt)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            try:
                if BACKEND == "pollinations":
                    path.write_bytes(_as_png(generate_pollinations(prompt, a.get("aspect", "1:1"))))
                elif BACKEND == "freellmapi":
                    path.write_bytes(_as_png(generate_router_any(prompt)))
                else:
                    path.write_bytes(_as_png(generate(prompt, a.get("aspect", "1:1"), key)))
            except RuntimeError as e:
                print("FAIL", a["id"], e, "(continuing; re-run to retry the failed ones)")
                failed += 1
                consec += 1
                if consec >= 3:
                    print("3 failures in a row -> ending this pass early (quota or outage); the caller waits and retries")
                    break
                time.sleep(args.pause)
                continue
            log_asset(a, prompt)
            print("ok", a["id"])
            done += 1
            PASS_DONE = done
            consec = 0
            if args.limit and done >= args.limit:
                break
            time.sleep(args.pause)
    if failed:
        print(f"{failed} asset(s) failed; run the same command again to retry them.")
    return 1 if failed else 0


PASS_DONE = 0

if __name__ == "__main__":
    if "--auto" in sys.argv:
        sys.argv.remove("--auto")
        wait = 120
        rc = 1
        for rnd in range(1, 61):
            rc = main()
            if rc in (0, 2):
                break
            if PASS_DONE:
                wait = 120   # progress was made: retry soon
            print(f"[auto] round {rnd}: some assets still missing; waiting {wait // 60} min, then retrying (Ctrl+C to stop)")
            time.sleep(wait)
            wait = min(1800, wait * 2)
        print("[auto] finished" if rc == 0 else "[auto] stopped with assets still missing; run again later")
        sys.exit(rc)
    sys.exit(main())
