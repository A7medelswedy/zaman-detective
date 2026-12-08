# VISION_V2 — Zaman Detective: the game we want to ship (creative brief, read before V0.1)

One line: **You are the only person alive who can read the world's history as it is being forged.** An unseen forger is rewriting Egypt's past, one era at a time; you travel the Nile through time, solve the crimes that are the stitches of the forgery, and decide which version of history survives.

## 1. The hook and the big story (3 acts + finale)
- **Hub = "غرفة الساعة" (the Clock Room)** under an old Cairo archive: a huge brass-and-sand clock with a portal door per era. The hub is a living place: it changes as you progress (restored shelves, new doors, a notice board of leads, your trophy wall of "recovered truths").
- **The Forger ("المُزوِّر")**: someone leaves tiny anachronistic clues in each era (a ink that does not belong, a title used 500 years early). Each case looks like a local crime (stolen tablet, poisoned vizier, burnt granary, forged waqf deed) but is one stitch of a bigger edit. Reveal the Forger's identity and motive only in the finale; plant 2 red herrings; the twist should recontextualise earlier cases (e.g. a helper you trusted in era 1 is the Forger's ancestor/descendant).
- **Acts:** I Prehistoric (learn the rules, small stakes, first echo) → II Pharaonic (grand scale, the tomb-robbery trial) → III Fatimid Cairo (political intrigue, the forged deed) → Finale in the Clock Room (argue the final case; two endings: restore the true past, or accept a merciful lie).
- **Emotional spine:** the inner voice (the player's own 2026 mind) grows from sarcastic outsider to someone who loves these people; each era leaves a memory you carry.

## 2. A semi-open world that pulls you in
- Each era is a **small living district, not a room**: 5-8 locations (market, workshop, temple/mosque, river dock, houses, a forbidden place), day/night and NPC schedules, shortcuts, locked places that open later, hidden spots with history fragments.
- **Main case + side cases**: 3-5 small optional mysteries per era (a lost child's amulet, a cheating grain merchant, a ghost story that is a smuggler). They reward clues, allies, trust, codex pages, and sometimes the missing piece of the main case.
- **Rumors and gossip**: NPCs tell each other things; talk to the right person at the right hour to hear a rumor that unlocks a question. A rumor board in the notebook.
- **Trust and factions** per era (workers, priests, officials; or tribe elders, hunters, healers): your reputation changes what people tell you, and what they hide.
- **Descendants and legacy**: people you help become legends and surnames in later eras (the butterfly effect you can SEE: a shrine, a street name, a family that greets you).
- **Codex**: every discovered real fact (tools, food, law, daily life) becomes a short illustrated codex entry with source; collecting them is optional but fuels the SDG/education story. Keep entries historically careful (no invented facts presented as real).

## 3. Cases that feel like cases (time and law)
- A **clock** drives pressure: each case has a deadline (a trial at sunset, a ship leaving at dawn). You choose how to spend hours: interview, search, follow someone, rest. Missing a deadline changes the story, it does not end the game.
- **The courtroom is the set-piece**: at the end of each case you argue before a judge using the legal logic of that era. Inspiration, real and documented: Deir el-Medina workers' court (qenbet) and the tomb-robbery trial papyri (Abbott/Amherst) for the Pharaonic era; tribal council by custom and oath for prehistoric; the Fatimid qadi and the muhtasib (hisba) for Cairo. You can win by catching lies **or by a loophole** (inadmissible witness, broken chain of evidence, wrong court, sanctuary, oath rules, expired claim). Loopholes should feel like clever discoveries, never random.
- The LLM only phrases; code decides truth, evidence and verdicts (keep this principle everywhere; it is our technical edge).

## 4. Characters worth caring about
- 6-8 per era, each with: a want, a fear, a secret, a lie they tell, a schedule, a way they speak (era vocabulary, Egyptian-Arabic voice), a relationship web, and an arc that changes if you help or betray them.
- Recurring figures: **the Archivist** (a mysterious mentor at the hub, voice of the tutorial, hides something), **a rival investigator** from another time, **the Forger's messenger**.
- Moods in portraits, small animations, and reactions to the phone and modern words (comedy relief and anachronism lore).

## 5. Tutorial and onboarding (important)
- **First 5 minutes are a guided story, not a text wall**: wake in the Clock Room, the Archivist teaches by doing. Step prompts appear only when needed and are skippable: move (WASD/click) → talk (E) → ask (free text, with 3 suggested questions) → notebook (N) → find a clue → confront a lie (pick lie + clue) → accuse. A tiny **tutorial case in the prehistoric camp** (a missing fire stone, low stakes) walks through the whole loop.
- **Contextual hints** later: a Hint button (costs in-game time, never blocks), a quest log with the current goal, a notebook that auto-summarizes what you know, an optional "detective vision" that highlights interactables. Difficulty options: Story (more hints), Detective (default), Hard (strict clock).
- Title screen, controls overlay, settings (text size, language flip, offline/AI toggle, volume), save/load, and a codex to read without pressure.

## 6. Look and feel
- Pixel-art isometric with HD-2D lighting: golden Nile light, firelit caves, lantern-lit Cairo nights; parallax, particles, bloom; one color palette per era; animated characters and props; era-specific music and ambience; screen shake and a "objection" flash when a lie breaks; satisfying UI sounds.
- Set pieces: the pyramid under construction at dawn; the portal travel sequence; the night procession in Fatimid Cairo; the courtroom confrontations; the finale in the Clock Room.

## 7. Our own AI model
- Every NPC dialogue turn is logged; synthetic + filtered data trains a small Egyptian-Arabic NPC model (LoRA) that runs locally; the game works fully offline and the AI makes it richer, never required.

## Priorities (do not lose these under pressure)
1. Fun moment-to-moment (talk, deduce, confront, argue). 2. Story and characters. 3. World feel and look. 4. Tutorial clarity. 5. Own model and metrics. Breadth (more eras) comes after depth in the 3 we have.

## 8. Creative wildcards (the "nobody knows how this ends" layer) — design these in V0.1 and build the best ones
1. **(REPLACED — do not use 'the Forger is the player'.)** The Forger is a sympathetic, morally gray figure with a motive that makes players hesitate (design in V0.1; e.g. a conservator from a possible future who forges the past to save treasures or people from a loss, and the Archivist is tied to them). The reveal must recontextualise earlier cases and allow endings from 'stop the Forger' to 'finish the Forger's work'.
2. **Plant evidence (the moral mirror).** The player can fabricate or alter a clue to frame someone who is "morally guilty but legally untouchable". Each era's forensics can detect forgery differently (seal check, witness recognition, ink/material). Getting away with it changes your trust, your inner voice and the ending. Ties directly to the legal-loophole engine.
3. **The ghost of your last run.** On a New Game+ (or after a loss), the rival investigator in the Clock Room is a ghost made from the player's previous run: it repeats their choices, brags, or lies about what it "found". Cheap to build (store a run summary) and spooky.
4. **Truth seeds.** At new game, a seed decides some hidden truths (which of 2-3 plausible culprits, which witness lies) inside validated templates; every seed is proved solvable by the validator. Players compare codes ("did your case end differently?"), and we can run a "daily case" seed. Even we do not know every ending.
5. **Memory tax on time travel.** Each portal jump you forget one non-essential clue/relationship detail (the notebook remembers, your inner voice does not), so you must read your own notes; locals from other eras sometimes remember you better than you remember them.
6. **Anachronism as a weapon with a price.** Showing the phone can break a lie by terror, but leaves a permanent echo (a cult, a legend, a street name later), feeding twist #1.
7. **The open final trial.** The last courtroom is an open argument: the player makes claims and presents evidence in free text; code computes the verdict from evidence + the law of that era + moral weights (what you did across eras); the LLM only narrates it. Many endings (target 6+), no "correct" one; an epilogue shows what each character becomes.
8. **A hidden fourth era.** Secret codex pages unlock a short "era that should not exist" (the Forger's origin; could be Cairo 2126). Post-credits reveal that leaves a question mark.
9. **Living hub.** The Clock Room physically changes with your choices (restored/forged shelves, a growing wall of faces, doors that appear), so the hub tells your story at a glance.
10. **Cheap but memorable details:** a recurring cat that appears in every era (never explained), NPCs who gossip about what you did in other eras, a quirky Archivist who contradicts himself on purpose (a tell that he hides something), era-accurate puns and proverbs in Egyptian Arabic.

## 9. Items, loot, tools, mini-games, courtroom roles
See docs/ITEMS_COURT_V2.md (companion brief): found objects on the ground (papyri, ostraca, seals, ledger pages), the Ring of Truth (coerced testimony is inadmissible), era tools, barter, Senet and dice mini-games, evidence board, and prosecution/defense courtroom.
