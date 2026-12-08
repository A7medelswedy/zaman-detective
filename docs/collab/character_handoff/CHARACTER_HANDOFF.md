# Zaman Detective — 3D Character Pipeline Handoff

**For:** the Claude session rebuilding/improving the 3D character graphics.
**From:** the Instinct task agent that built the current pipeline (v4, commit `93899b1`, 2026-12-02).
**Scope of your job:** the 20 NPCs + the detective's 3D look. Nothing else in the repo is yours.

---

## 1. Ahmed's bar (the owner, verbatim)

He rejected three rounds of character work. His words, translated and quoted:

- (1:32) «عمتا انا معترض علي لبس معظم الشخصيات وعايز اشكالهم تبقي مختلفه مش لبسهم بس + ميبقوش كمان نفس لون البشره يعني» — "I object to most characters' outfits; I want their SHAPES to be different, not just their clothes, and they must not all be the same skin color."
- (1:38) Every character is "the same man/woman in different clothes". Wider skin range INCLUDING light tones: «في ناس بيضاء عادي» ("there are light-skinned people, normally"). Costume per character must express appearance, job, era AND gender. Proportions per character, not just scale. Faces must differ by whatever means.
- (1:45) "You didn't style each character individually. The colors are still the same — why are they all dark? Why are the Fatimid characters all wearing the SAME outfit in different colors?"

**The bar:** in a lineup screenshot, 20 visibly different PEOPLE at a glance — different silhouette, garment type, body, headgear, face marks, and a skin range from light (#eec9a2) to dark (#7c4e30). Garment type must signal role/job/era/gender (qadi ≠ merchant ≠ sailor ≠ old woman). He judges screenshots himself, front and back, per era. He does not accept "same body, recolored".

**His standing style rule:** never answer "can't be done". If he references a GTA-like effect, project the principle onto this game and deliver the best achievable version; report limits briefly after trying.

## 2. Where things live (repo: `game/`)

| Path | Role |
|---|---|
| `scripts/world3d/looks.gd` | THE per-character design table. One dict per character (class `Looks3D`, const `LOOKS`). All design work starts here. |
| `scripts/world3d/actor3d.gd` | Builds one character from a look dict: UBC body, bone-level proportions, skinned cloth shader, rigid garment pieces, hair/headgear, face marks, props. |
| `scripts/world3d/builder3d.gd` | `Builder3D` static helpers: `box/cyl/sphere/prism/pyramid(parent, …, color, rot_deg)`. `cyl` pos = BASE center, height grows up; args `(parent, r_top, r_bot, h, pos, col, seg, rot_deg)`. |
| `scripts/world3d/showcase.gd` + `scenes/showcase.tscn` | Lineup renderer for review screenshots (env-var driven, see §6). |
| `scripts/ui/bust3d.gd` | Dialogue-UI busts; reuses LOOKS. Keep it working if you change the look schema. |
| `scripts/world3d/realm3d.gd` | Game world; spawns `Actor3D` per NPC (`a.setup(look, name)`). Do not edit — it consumes your API. |
| `assets/3d/characters/ubc/` | Quaternius Universal Base Characters, Standard free, CC0 (license file included in this package). Male/female full-body gltf + `hair0/` hair meshes. |
| `assets/3d/anims/ual1.glb` | Universal Animation Library (43 clips; `Idle_Loop`, `Idle_Talking_Loop`, `Walk_Loop`, `Interact`, …). Clip mapping: `Actor3D._clip_library()`. |
| `assets/3d/CREDITS.md` | Attribution log. **Every** new asset gets a row: name, author, link, license. CC0/CC-BY only. |

**Stay inside:** `looks.gd`, `actor3d.gd`, `builder3d.gd`, `showcase.gd/tscn`, `bust3d.gd`, `assets/3d/characters/`. Do NOT touch `data/`, `docs/`, backend, or other `scripts/` areas — other workstreams own them.

## 3. Data → mesh: how a character is built

1. `realm3d` (or showcase) calls `Actor3D.setup(Looks3D.LOOKS[id], display_name)`.
2. `_setup_ubc()` instantiates `Superhero_Male/Female_FullBody.gltf`, slims the muscular pack build (`0.93`), applies per-person `build/height/head` scale and **bone-level proportions** via `Skeleton3D.set_bone_pose_scale/rotation`: `shoulders` (clavicle_l/r, spine_03), `belly` (spine_02), `legs` (thigh/calf), `stoop` (spine_01 rotation, degrees). Skin: body material albedo = `skin.lerp(WHITE, 0.35)`.
3. `_garment()` adds SKINNED cloth layers: the body mesh re-drawn through `CLOTH_SHADER` bands — `y_min/y_max` keep only that height band (mesh-local Y), `sleeves` keeps arms, `inflate` puffs it out. Layers: tunic (default 0.80–1.46), trousers (0.12–0.98), kilt (waist 0.98 down to `kilt_ymin`). These deform with animation.
4. `_ubc_hair()` pins hair0 meshes to the Head bone (`BoneAttachment3D`, offset `-UBC_HEAD`).
5. `_dress_rigid()` adds RIGID pieces parented to `model` (no deformation): robe cylinder, coat, cape, mantle, apron, pouch, penbox, sashes, headgear meshes, face marks (kohl/wrinkles/scar/earrings on the Head bone), props (staff/scroll/jar/spear/notebook).
6. `play(clip)` animates; `set_carry`, `face_to` are the rest of the public API. Keep these signatures stable.

### LOOKS schema (v4 keys)

`skin, cloth, cloth2, hair` (hex); `female, height, build, head, shoulders, legs, belly, stoop`; garment flags `kilt (+kilt_ymin), tunic (+tunic_ymin/tunic_ymax, sleeves 0/1), trousers, robe (+robe_flare/robe_len/robe_panel), coat, cape, mantle, apron, pouch, penbox, bandolier, shoulder_pad, sash, usekh, leopard, pelt, shawl, collar, satchel, sidelock`; `headgear`: `wig/nemes/turban/turban2/imama/kufi/khimar/headband/hair/long_hair/scarf/brimhat/none`; `beard, beard_long`; face marks `kohl, wrinkles, scar, earrings`; `prop`: `staff/scroll/jar/spear/notebook`.

## 4. Traps (each cost a rejection or a bug — read before designing)

1. **One base face mesh per gender.** Faces differ only via marks/proportions/head size. If you can do better (blend shapes, mesh edits, a second CC0 pack), that's the single biggest upgrade available — but keep the 43-clip skeleton compatibility.
2. **Rigid robe vs walk pose:** legs poke through robe cylinders. Fix in place: `trousers: true` under robes (sirwal, period-accurate) + robe z-scale 0.92. If you reshape robes, re-check the back view walking.
3. **hair0 meshes are front shells** (doubleSided but no back): any headgear/hair style needs a `Hair_Buzzed*` base under it or the skull shows from behind. (`_ubc_hair` already does this per headgear type — extend the match for new types.)
4. **Small rigid headpieces float** if placed by guesswork: head-top reference is `top := 1.80 - HEAD_Y` relative to the Head bone; verify every new piece in a back-view screenshot.
5. **Skinned bands are height bands, not garments:** shortening `tunic_ymax` bares the chest (the band covers waist→collar only). A knee tunic = `tunic_ymin 0.45`, not a lower `tunic_ymax`.
6. **Skin reads darker in-engine than the hex** (lighting + albedo lerp). Judge only via screenshots, and push the light end harder than feels necessary.
7. After adding any script with `class_name`: run `--headless --import` once or GUT/runs break.
8. The UBC pack is a muscular superhero build; the 0.93 slim + per-person bone proportions are load-bearing for "different bodies". Don't remove them.

## 5. Hard constraints

- **GUT stays green:** `1694/1700` asserts, exactly 6 known failures, all "Unexpected Errors: Failed loading resource …ogg" (headless has no audio). Any other failure = you broke something.
- **Period accuracy with named sources** in code comments (v4 looks.gd has the pattern). Thin evidence → label "reconstruction". No donkeys in the 7000 BC era (domesticated ~4th millennium BC).
- **CC0/CC-BY assets only**, logged in `assets/3d/CREDITS.md`. No paid assets. No keys/tokens anywhere.
- **Performance:** RTX 3050 Ti 4 GB, opengl3, logical viewport 640×360. Keep added geometry low-poly; no textures above 1K.
- **Truth-in-code:** visuals must not imply facts the case data doesn't support.

## 6. Validate your own work (do this before reporting)

```bash
# tests (from game/): expect 1694/1700, 6 known audio failures
ZAMAN_NO_TOUR=1 godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit

# showcase lineups (Linux/xvfb pattern; on Windows set the env vars and run the scene):
ZAMAN_NO_TOUR=1 ZAMAN_SHOWCASE=ayyub,hasan,tariq,umm_hamdan,qadi_ibrahim,nassim ZAMAN_SHOWCASE_YAW=0 \
  godot --rendering-driver opengl3 --path . res://scenes/showcase.tscn
# YAW=180 for backs. Era sets:
#   pharaonic:  senenmut,neferet,bata,hori,meryt,khenti,ptahmose
#   prehistoric: oba,tita,mimo,kabo,sosa,ramo,gaba
#   fatimid:    ayyub,hasan,tariq,umm_hamdan,qadi_ibrahim,nassim
#   detective:  "detective" (special key in showcase.gd)
```

Deliver front+back screenshots per era with your report — Ahmed approves or rejects from those images.

## 7. Current state (v4, commit 93899b1) — what you're starting from

See `shots/` (front/back per era) and `pipeline/looks.gd` (verbatim table, per-character sources in comments). One line each:

- **Fatimid:** qadi_ibrahim = wide white jubba + dark front panel + tall imama w/ back tail + long grey beard; ayyub = knee tunic + sirwal + kufi + belt pen-box, clean-shaven; hasan = sleeveless vest on bare arms + sirwal, big belly; tariq = purple robe + gold kaftan over-coat + pouch + low turban; umm_hamdan = khimar (head+shoulders) + apron; nassim = rust robe + dark shoulder mantle + pouch + staff.
- **Pharaonic:** senenmut = long white scribe kilt + sash + wig + scroll; hori = short coarse kilt, bare chest, headcloth, staff, broadest shoulders; ptahmose = long robe + usekh + wig; khenti = white robe + leopard-pelt sash, shaved; neferet = sheath dress + usekh + wig + kohl; meryt = working dress + shawl + amphora; bata = boy, short kilt + sidelock.
- **Prehistoric:** oba = biggest, pelt sash + spear; ramo = leaner, bone bandolier + shoulder fur pad; kabo = heavy fur robe + fur collar, grey, stooped; gaba = heaviest, darkest skin, shawl; tita = hide wrap + pouch; sosa = leather robe + apron; mimo = kid.

**Known remaining weaknesses (his likely next critiques):** faces still one base mesh per gender; meryt/gaba show a small leg-through-dress artifact on the walk pose; the khimar/apron pieces are primitive-built (a real modeled veil would be better). Upgrade paths: better CC0 character base with facial variety, modeled (not primitive) garment meshes, blend-shape faces. All must keep §5 constraints.
