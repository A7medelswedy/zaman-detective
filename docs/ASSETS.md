# ASSETS (v2 art pipeline)

Rule: only CC0 / own / AI-generated assets. Log every pack here and in CREDITS.md.

## V8.5 audio (own, CC0)
- game/assets/audio/amb_*.wav (wind, river, fire, lanterns, crowd, market): procedural ambience loops from tools/gen_audio.py.
- music_*.wav regenerated as layered 32-beat loops (pad, arpeggio, lead over a drone; pentatonic and hijaz-like scales).
- V17.3 live voice (run time, nothing new shipped): backend `/tts` speaks validated NPC replies with Gemini TTS (`gemini-3.8-flash-tts`, prebuilt voices, Google API terms); output is generated per request and cached only on the server (`backend/cache/tts`, git-ignored). Device fallback: the player's own OS/browser voice via Godot `DisplayServer.tts_speak` (nothing bundled). edge-tts is disabled unless `ENABLE_EDGE_TTS=1`. Per-character voice table: `content/voice_live.yaml` (own).
- V18.1 voices (2026-12-05): `tools/gen_gemini_voice.py` (Gemini TTS `gemini-3.8-flash-tts`, Google API terms) replaced all 19 edge-tts clips of V17.2 under the same file names: 13 `voice/voice_HASH.ogg` (voice Kore: Clock Room Archivist, hub lines, inner voice, 2 history notes) and 6 `voice/npc/*_t.ogg` (tariq Orus, umm_hamdan Aoede, ayyub Algenib, hasan Fenrir, qadi_ibrahim Charon, nassim Iapetus). -16 LUFS in the file, faster-whisper small 19/19 pass (`docs/VOICE_STT.md`). Manifest: `tools/audio/free_audio_manifest.json`; one source/licence row per audio file: `docs/AUDIO_SOURCES.md`.
- V19 local voice (2026-12-08): Piper TTS 1.9 (GPL-3.0 engine, separate process) with voice ar_JO-kareem-medium (licence unspecified on its model card; disclosed in CREDITS.md). Optional only (`start_stack.ps1 -LocalVoice`); no shipped clip uses it. The 7 V19 clips `voice/intro/intro_v19_01..05.ogg` (Gemini TTS voice Algieba) and `voice/voice_266da5a1e6.ogg`, `voice/voice_984770dafb.ogg` (Kore) come from `tools/gen_gemini_voice.py`, -16 LUFS, faster-whisper read-back, listed in `tools/audio/free_audio_manifest.json`. Samples and the MMS-TTS comparison: `docs/voice_samples/`.
- Voice-over: tools/gen_voice.py (Gemini TTS; env GEMINI_TTS_MODEL=gemini-3.8-flash-tts, GEMINI_TTS_VOICE=Kore) writes game/assets/audio/voice/voice_HASH.wav for 37 lines. **Generated 2026-11-30**. Seven more voice_HASH.wav files arrived with the 3 Dec merge; their tool is not recorded (ids in CREDITS.md, open in NEEDS_HUMAN.md).
- Drop-in: tools/assets/_raw_audio/ plus ATTRIBUTION.txt, then python tools/import_raw_audio.py (CC0/CC-BY only; files go to game/assets/audio/raw/ and override the synth sounds). V12.7: a music/amb drop-in shorter than 8 s is ignored (the Kenney raw/music_*, raw/amb_* clips are 0.1-1.3 s one-shots).
- V12.7 (own code, no new assets): tools/audio/decode_audio.gd (Godot decodes every clip to WAV) + tools/audio/loudness.py (numpy BS.1770 loudness) write docs/AUDIO_LOUDNESS.md and game/data/audio_levels.json (per-clip gain the game applies). The footstep clips raw/sfx_footstep_{grass,concrete,wood}.ogg (Kenney CC0, already credited) are now used in 3D.

## Audit (V1.1)
- (V1.1, historical) At that point art was procedural/placeholder only. Superseded by V8: all portraits, backdrops and title art are now AI-generated (see "Generated art") and the vector kit is authored in code.
- Image generation does **not** use Gemini. Final art was made with FLUX.1 [schnell] on Cloudflare Workers AI (plus 1 image each from FLUX.2 [klein] 4B and Leonardo Phoenix 1.0, which the router used as fallbacks) and with Pollinations (flux) for about 30 portraits and the title key art.
- `backend/.env` exists and contains GEMINI_API_KEY; Gemini TTS (gemini-3.8-flash-tts, Kore voice) was used for 37 voice clips.
- Third-party content added to the repo: Kenney CC0 audio packs (UI, impact, casino) via `tools/import_raw_audio.py`, credited in `docs/CREDITS.md`. No third-party art.

## Source options (ranked)
| Need | Option | License | Status |
|---|---|---|---|
| Iso ground/walls/props (pharaonic, Fatimid interiors) | Kenney "Isometric Miniature Dungeon" / "Library" (kenney.nl) | CC0 | page URLs in `PACKS`; download manually |
| Characters 4-dir idle/walk | Generate with Gemini image API (needs `backend/.env`), then pixelate + quantize | own/AI | blocked on key |
| Prehistoric props (rock, fire, hides) | OpenGameArt CC0 search, or Gemini | CC0 / AI | not started |
| Fallback | Procedural pixel art in GDScript with era palettes | own | usable now |

Always check the license on the pack page; if not CC0, do not use it.

## Era palettes (20 colors each)
Defined in `tools/assets/palettes.json` (single source of truth):
- **prehistoric**: dusk violets, firelight oranges, reed greens, river teal, bone/stone neutrals.
- **pharaonic**: gold and sandstone, Nile blue, lapis/turquoise, palm green, terracotta/red ochre.
- **fatimid**: night indigo, lantern amber, wine/crimson, teal tiles, cream plaster.

## Pipeline (`tools/assets/asset_pipeline.py`)
1. `validate`: checks every palette has 16-24 unique valid hex colors (all three pass).
2. `fetch <pack>`: downloads a pack into `tools/assets/_raw/<pack>/` (needs the direct zip URL in `PACKS`; zip-slip guarded; treat contents as untrusted).
3. `quantize <era> in.png out.png`: remaps pixels to the era palette (needs Pillow), so mixed sources share one look per era.
4. Copy results into `game/assets/{tiles,sprites,portraits}/` and add a row below + CREDITS.md.

Run: `C:\venvs\zaman\Scripts\python.exe tools/assets/asset_pipeline.py validate`

## Asset log
| Asset | Source | License | Date |
|---|---|---|---|
| Cairo font | Google Fonts | OFL | baseline |
| `main_theme.tres` (UI theme: Cairo font, sizes) | own work (Godot resource) | project licence | baseline |

## Audio (V4.1)
- game/assets/audio/*.wav: 4 music loops + 7 SFX, synthesized by tools/gen_audio.py (own work, CC0).

- Reem Kufi (game/assets/fonts/ReemKufi.ttf): SIL OFL 1.1, google/fonts repo ofl/reemkufi; licence in game/assets/fonts/OFL_ReemKufi.txt. Used for titles (V8.4).

## Generated art (V8)
Provenance summary (2026-11-30): `@cf/black-forest-labs/flux-1-schnell` on Cloudflare Workers AI for the 15 backdrops and about 10 base portraits; `@cf/black-forest-labs/flux-2-klein-4b` and `@cf/leonardo/phoenix-1.0` one image each; `pollinations/flux` for about 30 portraits and the title key art. All outputs are AI-generated by the team's own script (`tools/assets/gen_images.py`), prompts below, no real people or copyrighted characters requested. Cloudflare Workers AI and Pollinations terms apply; FLUX.1 [schnell] is Apache-2.0. Some portraits contain decorative architectural ornament that resembles script; it is decoration, not text.

| id | era | model | date | license | prompt |
|---|---|---|---|---|---|
| test_prehistoric_cave | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a rock-shelter cave by the Nile with a small tribal fire, hand-print paintings on the wall. wide location scene, empty f |
| test_prehistoric_elder | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust of a tribal elder with ochre face paint, bone necklace, wise tired eyes. bust portrait, centred, plain soft backgro |
| test_prehistoric_river | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a Nile river bank at dawn with reeds and drying fish racks. wide location scene, empty foreground for characters. Style: |
| test_pharaonic_pyramid | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a pyramid construction site at Giza with the pyramid rising, ramps, workers, stone blocks. wide location scene, empty fo |
| test_pharaonic_priest | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust of a high priest with shaved head, leopard skin and gold collar, solemn gaze. bust portrait, centred, plain soft ba |
| test_pharaonic_temple | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | temple interior with tall painted columns, incense smoke and shafts of light. wide location scene, empty foreground for  |
| test_fatimid_market | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a Fatimid Cairo spice market at dusk with lanterns, mashrabiya balconies and stalls. wide location scene, empty foregrou |

## Claude-authored vector kit (V8.8)
Original, authored by Claude (hand-written SVG, no third-party material). Generator: tools/assets/svg_kit.py; sources in game/assets/art/svg/, PNG (resvg-py) in game/assets/art/vector/. 55 assets: 13 props (stepped pyramid with ramps/scaffolding, obelisk, pylon, Nile boat, lamp, scroll, scarab, scales, lantern, mashrabiya, astrolabe, cave painting, fire pit), 5 costume silhouettes, per-era UI panels/dividers/buttons, title + OBJECTION banners, 18 icons. License: project-owned.
| test_fatimid_qadi | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust of a qadi (judge) with white turban and embroidered robe, stern fair expression. bust portrait, centred, plain soft |

Per-item icons (36, icon_it_<item_id>.png, generated by tools/assets/svg_items.py): original, authored by Claude.
| portrait_oba | prehistoric | @cf/black-forest-labs/flux-2-klein-4b | 2026-11-30 | AI-generated (own) | bust portrait of a lean young hunter with a flint spear, scarred forearm, animal-hide cloak, alert eyes. bust portrait,  |
| portrait_oba_afraid | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a lean young hunter with a flint spear, scarred forearm, animal-hide cloak, alert eyes, suspicious and  |
| portrait_tita | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a gatherer woman with a woven reed basket of roots and berries, braided hair, shell earrings. bust port |
| portrait_tita_afraid | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a gatherer woman with a woven reed basket of roots and berries, braided hair, shell earrings, suspiciou |
| portrait_mimo | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a small curious child with messy hair and a tiny bone necklace, wide eyes. bust portrait, centred, plai |
| portrait_mimo_afraid | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a small curious child with messy hair and a tiny bone necklace, wide eyes, suspicious and afraid expres |
| portrait_kabo | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a tribal elder with ochre face paint, long grey beard, feather headdress, bone necklace. bust portrait, |
| portrait_kabo_afraid | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a tribal elder with ochre face paint, long grey beard, feather headdress, bone necklace, suspicious and |
| test_fatimid_courtyard | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | an arabesque-tiled courtyard with a fountain and lanterns, emerald and gold. wide location scene, empty foreground for c |
| portrait_sosa | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a healer woman with herb bundles, clay paint stripes on cheeks, calm deep gaze. bust portrait, centred, |
| portrait_sosa_afraid | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a healer woman with herb bundles, clay paint stripes on cheeks, calm deep gaze, suspicious and afraid e |
| portrait_ramo | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a muscular toolmaker holding a flint core and a hammerstone, dusty hands, leather apron. bust portrait, |
| portrait_ramo_afraid | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a muscular toolmaker holding a flint core and a hammerstone, dusty hands, leather apron, suspicious and |
| portrait_gaba | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a mysterious stranger with a hooded fur cloak, unfamiliar tattoos, guarded look. bust portrait, centred |
| portrait_gaba_afraid | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a mysterious stranger with a hooded fur cloak, unfamiliar tattoos, guarded look, suspicious and afraid  |
| portrait_senenmut | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | bust portrait of a scribe with a papyrus scroll and reed pen palette, short wig, linen kilt, precise proud look. bust po |
| backdrop_fire_pit | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a tribal fire pit camp at night on the Nile bank, ring of stones, glowing embers, huts of reeds. wide location scene, em |
| backdrop_cave | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a rock-shelter cave interior with soot-stained walls, hand-print paintings, herb bundles, dim firelight. wide location s |
| backdrop_fish_rack | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | wooden racks of drying fish beside a reed-lined Nile channel, warm morning light. wide location scene, empty foreground  |
| backdrop_riverbank | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a Nile river bank at dawn with reeds, muddy shore with small footprints, papyrus and distant hills. wide location scene, |
| backdrop_hunting_ridge | prehistoric | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a rocky hunting ridge above the Nile valley, flint-knapping spot with stone chips, wide sunset sky. wide location scene, |
| backdrop_workers_fire | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a workers' camp at dusk near the Giza pyramid site, cooking fire, linen tents, the unfinished pyramid rising behind. wid |
| backdrop_scribe_tent | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | the interior of a scribe's linen tent with papyrus scrolls, reed pens, ink palettes and a low table, lamp light. wide lo |
| backdrop_pyramid_ramp | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a pyramid construction site at Giza with the pyramid rising, long mudbrick ramp, workers hauling stone blocks. wide loca |
| backdrop_temple_corner | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a temple interior corner with tall painted columns, incense smoke, oil lamps, shafts of light. wide location scene, empt |
| backdrop_nile_dock | pharaonic | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | an ancient Egyptian Nile dock with reed boats, stacked grain jars, cargo being unloaded, palm trees. wide location scene |
| backdrop_spice_market | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a Fatimid Cairo spice market at dusk with lanterns, mashrabiya balconies, sacks of spices and stalls. wide location scen |
| backdrop_qadi_court | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a Fatimid qadi's court hall with carved wooden screens, cushions, arches and a raised seat, soft light. wide location sc |
| backdrop_waqf_house | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a Fatimid courtyard house with a fountain, arched arcade, shuttered windows and writing desk. wide location scene, empty |
| backdrop_mosque_corner | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a quiet corner beside a Fatimid mosque with a carved stone arch, calligraphy panel and lamps. wide location scene, empty |
| backdrop_river_dock | fatimid | @cf/black-forest-labs/flux-1-schnell | 2026-11-30 | AI-generated (own) | a medieval Cairo river dock on the Nile with dhows, cargo bales, merchants and warm evening sky. wide location scene, em |
| portrait_neferet | pharaonic | @cf/leonardo/phoenix-1.0 | 2026-11-30 | AI-generated (own) | bust portrait of a temple attendant woman in a pleated white linen dress, incense bowl, kohl eyes, pious calm. bust port |
| portrait_bata | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a thin young pyramid worker with dusty skin, simple linen loincloth, frightened honest eyes. bust portr |
| portrait_hori | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a burly overseer with a leather whip, striped kilt, broad gold-trimmed collar, harsh scowl. bust portra |
| portrait_meryt | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a market vendor woman with a basket of figs and bread, headscarf, sharp friendly eyes. bust portrait, c |
| portrait_khenti | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a high priest with shaved head, ceremonial leopard skin over one shoulder, gold collar, solemn gaze. bu |
| portrait_ptahmose | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a rival steward in fine pleated linen, heavy gold jewellery, ring seal, cunning smile. bust portrait, c |
| portrait_tariq | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a spice merchant with a rich striped robe, turban, small brass scale, shrewd smile. bust portrait, cent |
| portrait_umm_hamdan | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a widow in a dark embroidered veil and shawl, worn hands, sad dignified eyes. bust portrait, centred, p |
| portrait_ayyub | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a scribe with ink-stained fingers, round turban, reed pens in his sash, careful eyes. bust portrait, ce |
| portrait_hasan | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a sailor with a weathered face, patterned head cloth, rope belt, salt-bleached tunic. bust portrait, ce |
| portrait_qadi_ibrahim | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a qadi judge with a tall white turban, embroidered robe and a small scale of justice, stern and fair. b |
| portrait_nassim | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a muhtasib market inspector with a green turban, measuring rod and ledger, strict expression. bust port |
| portrait_archivist | shared | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of an ageless archivist of time in a starry indigo robe holding an hourglass and glowing book, gentle myst |
| portrait_forger | shared | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a sly forger in a patched cloak with ink-stained fingers holding a forged seal, nervous grin. bust port |
| portrait_player | shared | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a young Egyptian student from 2026 in a hoodie and jeans with a backpack and phone, curious worried fac |
| title_key_art | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | epic key art: a glowing swirling time portal in the middle of ancient Egyptian pyramids and a Fatimid minaret skyline at |
| portrait_senenmut_afraid | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a scribe with a papyrus scroll and reed pen palette, short wig, linen kilt, precise proud look, suspici |
| portrait_neferet_afraid | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a temple attendant woman in a pleated white linen dress, incense bowl, kohl eyes, pious calm, suspiciou |
| portrait_bata_afraid | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a thin young pyramid worker with dusty skin, simple linen loincloth, frightened honest eyes, suspicious |
| portrait_hori_afraid | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a burly overseer with a leather whip, striped kilt, broad gold-trimmed collar, harsh scowl, suspicious  |
| portrait_meryt_afraid | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a market vendor woman with a basket of figs and bread, headscarf, sharp friendly eyes, suspicious and a |
| portrait_khenti_afraid | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a high priest with shaved head, ceremonial leopard skin over one shoulder, gold collar, solemn gaze, su |
| portrait_ptahmose_afraid | pharaonic | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a rival steward in fine pleated linen, heavy gold jewellery, ring seal, cunning smile, suspicious and a |
| portrait_tariq_afraid | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a spice merchant with a rich striped robe, turban, small brass scale, shrewd smile, suspicious and afra |
| portrait_umm_hamdan_afraid | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a widow in a dark embroidered veil and shawl, worn hands, sad dignified eyes, suspicious and afraid exp |
| portrait_ayyub_afraid | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a scribe with ink-stained fingers, round turban, reed pens in his sash, careful eyes, suspicious and af |
| portrait_hasan_afraid | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a sailor with a weathered face, patterned head cloth, rope belt, salt-bleached tunic, suspicious and af |
| portrait_qadi_ibrahim_afraid | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a qadi judge with a tall white turban, embroidered robe and a small scale of justice, stern and fair, s |
| portrait_nassim_afraid | fatimid | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a muhtasib market inspector with a green turban, measuring rod and ledger, strict expression, suspiciou |
| portrait_archivist_afraid | shared | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of an ageless archivist of time in a starry indigo robe holding an hourglass and glowing book, gentle myst |
| portrait_forger_afraid | shared | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a sly forger in a patched cloak with ink-stained fingers holding a forged seal, nervous grin, suspiciou |
| portrait_player_afraid | shared | pollinations/flux | 2026-11-30 | AI-generated (own) | bust portrait of a young Egyptian student from 2026 in a hoodie and jeans with a backpack and phone, curious worried fac |

## V10.7 disclosure audit (2026-12-01)
Every third-party asset, model and tool is listed with author, URL and licence in `docs/CREDITS.md` (sections: AI models and APIs, Training and inference software, Application libraries, Fonts, Art, Audio, Imported audio, V10.7 audit). Instinct's 3D and audio additions are listed in the V10.1 section of `docs/CREDITS.md`.

V12.3 sky, water and light-shaft shaders, particle textures, birds and lanterns: made by us, procedural, in `game/scripts/world3d/era_look.gd` (no external assets).

## V12.5 characters (3 Dec 2026)
| Asset | Source | Licence |
|---|---|---|
| Base mesh hm08, body shape targets, game_engine rig and weights | MPFB2 2.0.18 data files, https://extensions.blender.org/add-ons/mpfb/ (add-on code is GPL and is NOT run or shipped; only its data is read) | CC0 (MakeHuman assets) |
| Skins, eyes, eyebrows, eyelashes, hair meshes | makehuman_system_assets_cc0.zip, https://files.makehumancommunity.org/asset_packs/ | CC0 |
| Costumes, headgear, beards, hand props, fabric textures: the 21 characters in game/assets/3d/characters/cast | our own: tools/blender/make_characters.py + cast_spec.py | made by us |
| Animation clips baked onto the cast | Quaternius Universal Animation Library (anims/ual1.glb) | CC0 |

Removed: Quaternius mannequin and Universal Base Characters, props/face_kit.glb (no longer used).

### V15.2 additions: MakeHuman community assets (4 Dec 2026)
Packs from https://static.makehumancommunity.org/assets/assetpacks.html (files at https://files.makehumancommunity.org/asset_packs/<pack>/<pack>_cc0.zip).
Only assets whose own `.mhclo` header says CC0 are used (several CC0-pack items still carry an AGPL3 header; those are skipped).

| Asset | Pack / author | Used for | Licence |
|---|---|---|---|
| donitz_monk_robe (mesh, diffuse, normal map) | suits02 / Donitz | long robes: tariq, qadi_ibrahim, nassim, umm_hamdan | CC0 |
| donitz_monk_robe_hood (hood up) | suits02 / Donitz | umm_hamdan veil | CC0 |
| donitz_monk_robe_hood_off (hood on the back) | suits02 / Donitz | shoulder mantle: tariq, nassim | CC0 |
| rehmanpolanski_beard_viking, rehmanpolanski_moustache_viking | bodyparts05 / rehmanpolanski | strand beards: tariq, qadi_ibrahim, hasan, oba, kabo | CC0 |
| toigo_blunt_bob_with_bangs, toigo_blunt_bob | hair01 / MargaretToigo | Egyptian wigs: neferet, ptahmose | CC0 |

Textures are re-saved as grey luminance (tinted per character in the glTF) and normal maps scaled to 1024 by the build script.
Fetch: `python tools/assets/mh_packs.py list <filter>`; zips go to `.dl_v125/zips`, unpacked to `.dl_v125/community/<pack>` (not in git).
Rebuild: unpack the add-on's data/ folder and the asset pack, then `blender -b -P tools/blender/make_characters.py -- <data> <assets>` and `godot --headless --path game --import` (run both twice for new textures, so mipmaps apply).

## V12.4 environment art: prehistoric camp (3 Dec 2026)
Models (huts, cave, rocks, standing stones, acacias, shrubs, grass, reeds, campfire, log, canoe, fish rack, granary, spear stand) and the textures in `game/assets/3d/props/prehistoric/` are our own work, generated by `tools/blender/make_prehistoric.py` (Blender 4.2, GPL tool; script written with Claude). No third-party mesh or image in that folder. Rock surfaces and ground reuse ambientCG Rock064 and Ground080 (CC0), already listed.

## V12.4: Pharaonic environment (own work)

Models (mudbrick houses, unfinished pyramid, hauling ramp, awning, pavilion, sledge, dressed blocks, drying bricks, jar rack, bread oven, mats and stools, sacks, temple wall, pylon, pier, boats, rubble) and the textures in `game/assets/3d/props/pharaonic/` are our own work, generated by `tools/blender/make_pharaonic.py` (Blender 4.2, GPL tool; script written with Claude). No third-party mesh or image in that folder. The pier planks reuse ambientCG Planks040 (CC0); the camp also reuses our prehistoric campfire, reeds and grass.

## V12.4: Fatimid environment (own work)

Models (five houses with mashrabiya bays and shopfronts, street gate, court arcade, qadi iwan, market cloth roof, lantern post, flagstone patch, felucca) and the paving and lattice textures in `game/assets/3d/props/fatimid/` are our own work, generated by `tools/blender/make_fatimid.py` (Blender, GPL tool; script written with Claude). No third-party mesh or image in that folder. Surfaces reuse our Pharaonic plaster, mudbrick and linen textures, our bark texture and ambientCG Planks040 (CC0); the dock reuses our Pharaonic pier, sacks and jar rack.

Dev dependency added 2026-12-03: python-dotenv 1.2.4 (BSD-3-Clause), lets uvicorn read backend/.env.

## V10.1 Instinct additions (audited 2026-12-05)
Rows with author, URL and licence: `docs/CREDITS.md` section "V10.1" and `game/assets/3d/CREDITS.md`.
Folders: `game/assets/3d/buildings/` (Sketchfab CC BY 4.0, only column_painted ships; 3DAssets.dev CC0 kits madrasa, prehist, bazaar), `3d/props/{animals,trees,ph}`, `3d/models/animals`, `3d/pbr`, `3d/anims`: all CC0 except the Sketchfab folders.
`game/assets/audio/voice/{intro,npc,tutorial}`: speech clips, tool and terms NOT recorded (open item in NEEDS_HUMAN.md).
Removed: `3d/buildings/giza_complex` (commercial-game content).

### V20 clean-up of four generated backdrops (8 Dec)
QA found artefacts of the image model: power lines and a pole over the pyramid (`backdrop_workers_fire`), pseudo-Latin
shop signs (`backdrop_spice_market`), and fake signatures/watermarks (`backdrop_cave`, `backdrop_riverbank`, and the
bottom-right of `backdrop_workers_fire`). They were removed with OpenCV inpainting (Telea; OpenCV is Apache-2.0) using
masks drawn by script; nothing else in the pictures changed. Scripts: one-off, recorded in docs/qa/QA_V20.md.
