# Pitch outline and 5-minute video shot list (V19)

AOU Track 1 phase 1: the video may run up to **5 minutes**; deadline **10 Dec 2026** (we submit 9 Dec). Story facts: docs/STORY_BIBLE.md.

Narration (Egyptian Arabic) and the criterion/award evidence map: docs/AWARDS_AND_PITCH.md (sections 1 and 2). This file is the shot list.
Keys in game: WASD/arrows move, **E** talk/inspect, **N** notebook, **I** items, **M** map, **C** court, **G** mini-games, **H** hint, **T** skip tutorial, **Esc** settings (offline toggle), **F2** or **Ctrl+G** Guard Inspector ("عين الحارس"). Type in the dialogue box, then Enter; buttons: اسأل / واجهه / موبايل / قفل.

## 5-slide outline (slides fill at most 70 s of the video)
1. **Problem and hook**: if the LLM decides what is true, a mystery is unfair, characters leak secrets and can be talked out of role (prompt injection). Screenshot: dialogue with the live 3D close-up of the character.
2. **Our idea**: "LLM for language, code for truth" (LLM proposes, code disposes). Egyptian Arabic, three eras, echoes across eras, court, one Forger who leaves a trace in every era. Screenshot: docs/screens/v16/pharaonic_6_dialogue.png (Guard Inspector on).
3. **How it works**: docs/submission/architecture.png: truth layer in GDScript, language layer (Gemini -> our local model -> offline bank), server guards + client TruthGate. Say: network cut and the game continues.
4. **Numbers (docs/EVAL_FINAL.md, say them exactly)**: secret leaks on our adversarial set 100% (no guard) -> 69.4% (literal) -> **1.3%** (literal + semantic), 0/75 false blocks; red team round 2: 0 real leaks in 120 attack turns (60 per model); our Qwen2.5-1.5B v3 fine-tune: 99% guard pass, judge 3.57 vs 2.09 for the untuned base (paired, n=100, docs/EVAL_V3_COMPARE.md), laptop GPU p50 1.3 s; Gemini judge 4.35 but 15/100 calls failed on quota or server errors. Line: "the cloud writes best, we cannot depend on it alone, and code decides what the player sees". Never say the local model beats Gemini; never call the staged slip a real model slip.
5. **Impact and awards**: every case ends with a history note, main cases with a named source (SDG 4, 11.4); educator learning report; Arabic AI, Generative AI, Innovation, Social Impact. Team and demo link.

## 5-minute shot list (record 1280x720; `godot --path game` or the web build)
One clean case from start to end: **the Pharaonic main case "البردية المسروقة"** (culprit Neferet, motive: her brother's debt), framed by the V19 meta-plot (the Forger's traces, the Archivist, mercy).

| Time | Action and keys | Say (AWARDS_AND_PITCH.md §2) |
|---|---|---|
| 0:00-0:25 | **Opening**: new game; the clay tablet, a figure writes a glowing ink line with a stylus, the portal crack opens (intro lines `intro_v19_01..05`). | Hook. |
| 0:25-0:45 | Slides 1-2. | Problem and idea. |
| 0:45-1:15 | **Prehistoric**: show the phone to an NPC (tribe reacts in-frame); at the fire pit examine the strange sand lines (**E**, Forger trace `c_forger_mark`, ends «مين محتاج التزوير ده؟»); **N** shows «آثار المزوّر (1/3)». Shortcut: `ZAMAN_DEBUG_ERA=prehistoric`. | "Every era hides one trace of the same forger." |
| 1:15-1:30 | **Echo**: arrive in the Pharaonic era after a solved prehistoric case; the echo toast appears; Meryt opens up (trust +2 from the fire legend). Point at the «لوحة القضايا» board and the HUD «قضايا العصر d/n». | "What you did 4,500 years earlier changes how people treat you here, and code decides it." |
| 1:30-2:50 | **The case, start to end**: walk to Senenmut, type `كنت فين وقت الغروب؟`; inspect the dice at the workers' fire; **واجهه** with the dice on "never left the tent" -> the lie breaks; Bata saw a woman in temple linen; the lamps (oil full) break Neferet's alibi; **C** court: accuse Neferet, motive "سداد دين أخوها"; **mercy decision**: pick "اطلب الرحمة"; end card: score line, rank stars, history note with **"المصدر: حفائر مدينة العمال..."**. | "Code decides the contradiction, AI only phrases the reply. And the verdict is yours: justice or mercy." |
| 2:50-3:15 | **Guard Inspector**: open any NPC dialogue, **F2**, **"اختبار زلّة"**. Staged secret in red, "blocked by the game guard", reason in Arabic, safe reply; the label says "زلّة مُعدّة للعرض". Shortcut: `ZAMAN_GUARD_DEMO=1 ZAMAN_DEBUG_ERA=pharaonic ZAMAN_DEBUG_DIALOGUE=neferet godot --path game res://scenes/eras/pharaonic.tscn` (docs/GUARD_INSPECTOR.md). | "A deliberate slip: the guard catches it. This check runs on every reply." |
| 3:15-3:35 | **Network cut**: stop the backend (or unplug Wi-Fi; **Esc** offline toggle as a fallback), ask a new question; the reply still comes and the inspector shows "بنك الردود المعتمدة" with the offline reason. | "Network down, the game keeps going, and the guard still runs." |
| 3:35-3:55 | **Fatimid + hub**: quick shot of the seal paper trace (`o_forger_seal`), «آثار المزوّر (3/3)»; back in the hub the Archivist says the watermark was "تحت الختم بالظبط" though nobody told him. | "Did you catch it? He knew something no one told him." |
| 3:55-4:25 | **Finale**: confront the Archivist (pick "الأمين كان عارف..."; a wrong pick sends you back to the notebook); the Forger's mirror line built from your flags; the choices with consequence previews; show the locked choice text if mercy is 0, or pick it if unlocked; ending card + closing line. Record from a full save (no finale shortcut exists yet). | "The ending is built from what you actually did, and code checks every step." |
| 4:25-4:50 | Slides 3-4: architecture and the numbers. | Numbers, honest framing. |
| 4:50-5:00 | Slide 5: impact and awards; logo, team, demo link. | "Learn your history by playing, in your own dialect." |

Recording order tip: record the Pharaonic case (1:30-2:50) first, then the inspector and network-cut shots, then the prehistoric trace and echo, then the finale from a full run, then the opening; cut in the order above. Keep the total under 5:00 (aim for 4:50).
Capture helper: tools/qa/trailer_capture.py (see docs/archive/trailer_README.md). Record the final video by hand with OBS or Win+G for the real feel.
