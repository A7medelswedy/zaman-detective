# Costume research (who wears what, per era)
Purpose: characters must match their era. Each rule below has a source. Where the evidence is thin, the doc says so and the game uses the most defensible choice. Status column: DONE (in the build), PLANNED (not yet built).

## Pharaonic (Giza, about 2500 BC, Old Kingdom)
Sources: World History Encyclopedia, "Fashion & Dress in Ancient Egypt" https://www.worldhistory.org/article/1037/fashion--dress-in-ancient-egypt/ (quotes Strudwick); UCL Petrie Museum, "Egyptian Life" https://www.ucl.ac.uk/3dpetriemuseum/stories/ancient-life/egyptian-life.html ; Wikipedia, "Clothing in ancient Egypt" https://en.wikipedia.org/wiki/Clothing_in_ancient_Egypt (overview only).
| Rule from the sources | Used for | Status |
|---|---|---|
| Men and lower-class women wore a plain knee-length linen kilt on a cloth or rope belt, no top | workers, scribe, foreman (Hori, Bata, Senenmut) | DONE (skinned kilt layer) |
| Upper-class women wore a long sheath dress from below the breasts to the ankles; lower-class women a waist-to-knee skirt, bare top | Neferet (temple woman) sheath dress; Meryt kilt-skirt | Neferet DONE as long dress; Meryt PLANNED (still has a top) |
| Women's hair in the Old Kingdom ends just below the ears; wigs worn by the upper class | Neferet, Senenmut wigs | PLANNED (wig mesh is a stand-in) |
| The nemes headcloth is the king's headdress, not a priest's | Khenti (priest) | FIXED: no nemes, shaved head instead |
| Shepherds, ferrymen, fishermen: leather sash with a reed curtain, some worked naked; children of both sexes wore nothing until puberty | Bata (boy) | Game shows a loincloth. Decision: modesty for a young character, noted here as a deliberate departure |
| Linen is the main cloth, white or light | all cloth colours stay pale, accents muted | DONE in looks.gd palette |
Not yet sourced: sandals, jewellery per class, make-up (kohl). Marked PLANNED.

## Fatimid Cairo (about 969 AD)
Sources: Discover Islamic Art (Museum With No Frontiers), "Sartorial Splendour: Tiraz and Contemporary Costume" https://islamicart.museumwnf.org/exhibitions/ISL/fatimids/exhibition.php?theme=4 ; The Met, "Tiraz: Inscribed Textiles from the Early Islamic Period" https://www.metmuseum.org/essays/tiraz-inscribed-textiles-from-the-early-islamic-period ; Stillman, "Arab Dress" https://archive.org/stream/ArabDress.FromTheDawnOfIslamToModernTimesByYedidaKalfonStillman/Arab%20Dress.%20From%20the%20Dawn%20of%20Islam%20to%20Modern%20Times%20by%20Yedida%20Kalfon%20Stillman_djvu.txt ; Lugatism summary https://lugatism.com/2022/03/04/history-of-islamic-costume-the-fatimid-caliphate-2/ (secondary).
| Rule from the sources | Used for | Status |
|---|---|---|
| Fatimid Egypt was famous for tiraz workshops (Damietta, Tanis, Alexandria and others); tiraz are textiles with inscribed bands, given as robes of honour | trim bands on sleeves and hems of the rich (Ayyub, Qadi, Tariq) | PLANNED (a plain trim band exists) |
| Caliph and court wore white ceremonial robes with gold or silver embroidery | court figures | PLANNED |
| Men: long robes, turbans (imama); shawl-like headcloth (taylasan) existed as a garment | Qadi, scribe, merchants: robe plus turban | Robe and turban DONE (turban is still a primitive shape). Taylasan for the Qadi: PLANNED, to verify before use |
| Women: long dress and veil or headcloth | Umm Hamdan | Long dress and headcloth DONE (headcloth is a hair mesh stand-in) |
Not yet sourced: footwear, children, craft professions' working dress (muhtasib, dock workers). PLANNED.

## Prehistoric (Nabta Playa, Neolithic, about 7000 to 5000 BC)
Sources: Schild, "The Megaliths" (already cited by the case) https://journals.pan.pl/Content/129859/PDF/5_ACADEMIA_EN_1_1_2004_Schild_The_Megaliths.pdf ; Jordeczka et al., African Archaeological Review 2013 https://link.springer.com/article/10.1007/s10437-013-9136-1 (Nabta settlement evidence).
Honest limit: textiles and hides do not survive in the Sahara, so there is no direct find of Nabta clothing. The game uses a reasoned reconstruction: wraps and skirts of hide, ornaments from beads and shells (found with burials, see New Scientist https://www.newscientist.com/article/1858877-moo-age-travellers/), no woven cloth. The proposal and the in-game codex must say "reconstruction".
| Choice | Status |
|---|---|
| Hide wraps and short skirts, bare arms; elders with a longer hide cloak | DONE (kilt and robe layers, brown palette) |
| Bead and shell necklaces | PLANNED |
| Long unbound hair, simple beard for older men | DONE (hair meshes) |

## Built in V12.5 (supersedes the Status columns above)
Every character has its own body and its own cut garments (tools/blender/cast_spec.py). Bata and Mimo are child bodies. Usekh, wigs, tiraz bands, taylasan, bead necklaces and turbans are modelled (still simple shapes).
Departures, on purpose: all women keep a covered torso (Meryt too, though the sources allow a bare top); Bata wears a short kilt (the sources say children wore nothing); footwear and the taylasan remain unsourced choices; beards and the cut of the Fatimid garments are our reconstruction.

## Rule for new characters
Before a character ships: pick the garment and headgear from the era table above, cite the row, and record any departure here.
