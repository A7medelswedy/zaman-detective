"""Append the V8.2 portrait entries (calm + afraid) to art_manifest.yaml. Idempotent."""
from pathlib import Path

import yaml

M = Path(__file__).parent / "art_manifest.yaml"
P = {
    "prehistoric": {
        "oba": "a lean young hunter with a flint spear, scarred forearm, animal-hide cloak, alert eyes",
        "tita": "a gatherer woman with a woven reed basket of roots and berries, braided hair, shell earrings",
        "mimo": "a small curious child with messy hair and a tiny bone necklace, wide eyes",
        "kabo": "a tribal elder with ochre face paint, long grey beard, feather headdress, bone necklace",
        "sosa": "a healer woman with herb bundles, clay paint stripes on cheeks, calm deep gaze",
        "ramo": "a muscular toolmaker holding a flint core and a hammerstone, dusty hands, leather apron",
        "gaba": "a mysterious stranger with a hooded fur cloak, unfamiliar tattoos, guarded look",
    },
    "pharaonic": {
        "senenmut": "a scribe with a papyrus scroll and reed pen palette, short wig, linen kilt, precise proud look",
        "neferet": "a temple attendant woman in a pleated white linen dress, incense bowl, kohl eyes, pious calm",
        "bata": "a thin young pyramid worker with dusty skin, simple linen loincloth, frightened honest eyes",
        "hori": "a burly overseer with a leather whip, striped kilt, broad gold-trimmed collar, harsh scowl",
        "meryt": "a market vendor woman with a basket of figs and bread, headscarf, sharp friendly eyes",
        "khenti": "a high priest with shaved head, ceremonial leopard skin over one shoulder, gold collar, solemn gaze",
        "ptahmose": "a rival steward in fine pleated linen, heavy gold jewellery, ring seal, cunning smile",
    },
    "fatimid": {
        "tariq": "a spice merchant with a rich striped robe, turban, small brass scale, shrewd smile",
        "umm_hamdan": "a widow in a dark embroidered veil and shawl, worn hands, sad dignified eyes",
        "ayyub": "a scribe with ink-stained fingers, round turban, reed pens in his sash, careful eyes",
        "hasan": "a sailor with a weathered face, patterned head cloth, rope belt, salt-bleached tunic",
        "qadi_ibrahim": "a qadi judge with a tall white turban, embroidered robe and a small scale of justice, stern and fair",
        "nassim": "a muhtasib market inspector with a green turban, measuring rod and ledger, strict expression",
    },
    "shared": {
        "archivist": "an ageless archivist of time in a starry indigo robe holding an hourglass and glowing book, gentle mysterious look",
        "forger": "a sly forger in a patched cloak with ink-stained fingers holding a forged seal, nervous grin",
        "player": "a young Egyptian student from 2026 in a hoodie and jeans with a backpack and phone, curious worried face",
    },
}
doc = yaml.safe_load(M.read_text(encoding="utf-8"))
have = {a["id"] for a in doc["assets"]}
txt = ""
for era, d in P.items():
    for k, desc in d.items():
        for mood, extra in (("", ""), ("_afraid", ", suspicious and afraid expression, eyes darting")):
            i = f"portrait_{k}{mood}"
            if i in have:
                continue
            txt += (
                f'  - id: {i}\n    era: {era}\n    kind: portrait\n    aspect: "1:1"\n'
                f'    prompt: "bust portrait of {desc}{extra}"\n'
            )
if txt:
    M.write_text(M.read_text(encoding="utf-8").rstrip("\n") + "\n" + txt, encoding="utf-8")
print("added", txt.count("- id:"))
