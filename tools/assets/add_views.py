"""V8.3: add `view:` blocks to era yaml locations and backdrop entries to art_manifest.yaml.

view = positions on the 640x360 illustrated screen as 0..1 fractions, derived from the isometric cells
(figures stand in the lower half; exits sit on the screen edge nearest their cell). Idempotent.
Edit the generated numbers by hand afterwards to match the painted backdrops.
"""
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = Path(__file__).parent / "art_manifest.yaml"

PROMPTS = {
    "fire_pit": "a tribal fire pit camp at night on the Nile bank, ring of stones, glowing embers, huts of reeds",
    "cave": "a rock-shelter cave interior with soot-stained walls, hand-print paintings, herb bundles, dim firelight",
    "fish_rack": "wooden racks of drying fish beside a reed-lined Nile channel, warm morning light",
    "riverbank": "a Nile river bank at dawn with reeds, muddy shore with small footprints, papyrus and distant hills",
    "hunting_ridge": "a rocky hunting ridge above the Nile valley, flint-knapping spot with stone chips, wide sunset sky",
    "workers_fire": "a workers' camp at dusk near the Giza pyramid site, cooking fire, linen tents, the unfinished pyramid rising behind",
    "scribe_tent": "the interior of a scribe's linen tent with papyrus scrolls, reed pens, ink palettes and a low table, lamp light",
    "pyramid_ramp": "a pyramid construction site at Giza with the pyramid rising, long mudbrick ramp, workers hauling stone blocks",
    "temple_corner": "a temple interior corner with tall painted columns, incense smoke, oil lamps, shafts of light",
    "nile_dock": "an ancient Egyptian Nile dock with reed boats, stacked grain jars, cargo being unloaded, palm trees",
    "spice_market": "a Fatimid Cairo spice market at dusk with lanterns, mashrabiya balconies, sacks of spices and stalls",
    "qadi_court": "a Fatimid qadi's court hall with carved wooden screens, cushions, arches and a raised seat, soft light",
    "waqf_house": "a Fatimid courtyard house with a fountain, arched arcade, shuttered windows and writing desk",
    "mosque_corner": "a quiet corner beside a Fatimid mosque with a carved stone arch, calligraphy panel and lamps",
    "river_dock": "a medieval Cairo river dock on the Nile with dhows, cargo bales, merchants and warm evening sky",
}


def frac(c: int, grid: int, lo: float, hi: float) -> float:
    return round(lo + (hi - lo) * c / (grid - 1), 2)


def exit_pos(cell: list, grid: int) -> list:
    x, y = cell
    if x == 0:
        return [0.05, round(0.45 + 0.35 * y / (grid - 1), 2)]
    if x == grid - 1:
        return [0.95, round(0.45 + 0.35 * y / (grid - 1), 2)]
    if y == 0:
        return [frac(x, grid, 0.15, 0.85), 0.3]
    return [frac(x, grid, 0.15, 0.85), 0.93]


def view_for(loc: dict, grid: int) -> dict:
    def fig(c: list) -> list:
        return [frac(c[0], grid, 0.12, 0.88), frac(c[1], grid, 0.5, 0.88)]
    return {
        "backdrop": f"backdrop_{loc['id']}",
        "npcs": {k: fig(c) for k, c in (loc.get("npc_cells") or {}).items()},
        "objects": {k: fig(c) for k, c in (loc.get("object_cells") or {}).items()},
        "exits": {e["to"]: exit_pos(e["cell"], grid) for e in loc.get("exits", [])},
    }


def flow(v) -> str:
    return yaml.dump(v, default_flow_style=True, allow_unicode=True, width=10000).strip()


def main() -> None:
    manifest = yaml.safe_load(MANIFEST.read_text(encoding="utf-8"))
    have = {a["id"] for a in manifest["assets"]}
    add = []
    for era in ("prehistoric", "pharaonic", "fatimid"):
        p = ROOT / "content/eras" / f"{era}.yaml"
        text = p.read_text(encoding="utf-8")
        data = yaml.safe_load(text)
        grid = data["map"]["grid"]
        for loc in data["map"]["locations"]:
            lid = loc["id"]
            if "view" not in loc:
                v = view_for(loc, grid)
                # insert after the spawn line inside this location block
                start = text.index(f"    - id: {lid}\n")
                sp = text.index("      spawn:", start)
                eol = text.index("\n", sp) + 1
                text = text[:eol] + f"      view: {flow(v)}\n" + text[eol:]
            if f"backdrop_{lid}" not in have:
                add.append({"id": f"backdrop_{lid}", "era": era, "kind": "backdrop", "aspect": "16:9",
                            "prompt": PROMPTS[lid]})
        p.write_text(text, encoding="utf-8")
    if add:
        with MANIFEST.open("a", encoding="utf-8") as f:
            for a in add:
                f.write(f"  - id: {a['id']}\n    era: {a['era']}\n    kind: backdrop\n    aspect: \"16:9\"\n"
                        f"    prompt: \"{a['prompt']}\"\n")
    print("backdrops added:", len(add))


if __name__ == "__main__":
    main()
