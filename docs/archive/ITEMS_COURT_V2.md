# ITEMS_COURT_V2 — items, found objects, tools, minigames and the courtroom (design brief for V0.1 / V3.7 / V3.8)

Inspiration for tone: item tooltips with a rarity color, a name, a witty one-or-two-line description and a "value". Items should be fun to read, era-flavored, sometimes funny (tasteful), and often useful. The Egyptian-Arabic voice of the inner voice can comment on items.

## 1. Principles
- **Nobody memorizes anything.** Everything found goes to the inventory/evidence board and is auto-summarized in the notebook. The player's job is to THINK: notice, combine, connect, doubt, choose.
- **Discovery should feel accidental and earned:** torn papyrus under a table, an ostracon (pottery shard note) in a pile of trash, a ledger page tucked in a book, footprints, a smell, a bead in a pocket, a stain on a sleeve, a key hidden in a jar.
- **Never soft-lock.** Every REQUIRED clue has at least 2 acquisition paths (e.g. an item on the ground OR an NPC reveals it after a rumor/trust step). Validator enforces this and also checks solvability before the deadline. Optional finds give bonuses (codex pages, trust, shortcuts, loophole options).
- **Items can lie.** Red herrings and planted/forged items exist; examining reveals tells (material, ink, seal, wear). Forged items are inadmissible in court once detected.
- **Junk is not always junk:** a harmless-looking object becomes important later (another era, another case, a side quest).

## 2. Item data model (items.yaml per era, compiled to JSON like cases)
id, name_ar, name_en, description_ar (witty tooltip), rarity (common/uncommon/rare/relic/forged), type (clue | tool | trade | lore | key | junk | forged), era, value (era currency), weight/slot (optional), examine (text + small zoomed drawing + hidden details unlocked by tools), clue_links (which lies it contradicts, which facts it unlocks), combine (recipes: torn halves of papyrus, seal + wax, key + chest), uses (for tools), admissibility (court rules: legitimate, coerced, forged, hearsay), source (ground spot | NPC | trade | quest), respawn: never.

## 3. What to collect (examples per era; refine in V0.1, keep it historically careful)
- **Prehistoric:** flint tools, ochre pigment (marks who touched what), shell beads (trade), a totem stone, bone needle, an ember pouch, odd footprints, mud-brick shard, a child's toy with a clue.
- **Pharaonic:** papyrus fragments (join them), ostraca with work records, scarab seals, deben weights (barter value units), a **Feather of Ma'at** (oath tool), **Wedjat Eye amulet** (limited uses: reveals hidden marks/traces), kohl pots, bread tokens, a ration list with a missing name.
- **Fatimid Cairo:** a Kufic ledger page, a qadi's seal, an **astrolabe** (predicts NPC whereabouts/time windows), spice samples (smell test), a fanous lantern (reveals tracks at night), coin hoard clipping (forged coins), a waqf deed with a suspicious signature.
- **Hub / cross-era:** **the Ring of Truth (خاتم الحقيقة)**: use on an NPC to force ONE honest answer, costs time and leaves a mark; testimony obtained this way is COERCED = inadmissible in court unless corroborated. A powerful shortcut with a legal price. Also the Archivist's keys, memory shards, and a cat (always there, never explained).

## 4. Features every good adventure game has (build the useful ones)
Inventory + item tooltips with rarity colors; examine/zoom view; combine items; keys, locks, hidden compartments; evidence board (corkboard with auto-links the player can rearrange and connect with strings: thinking, not memorizing); quest log and map with fast travel between unlocked places; barter/currency per era (deben in Pharaonic Egypt) and traders; **mini-games**: Senet (the real ancient board game) to win trust or info, dice/knucklebones at the workers' fire, simple lock puzzle, weighing (scales/deben) puzzle, reading a damaged text by matching fragments; skill checks lightly flavored by choices (observation, persuasion, intimidation) without grind; companions/helpers per era; achievements; collectibles and a codex; photo/screenshot mode; autosave; accessibility options; easter eggs.

## 5. The courtroom (defense, prosecution and loopholes)
- **Roles:** sometimes you PROSECUTE a culprit, sometimes you DEFEND an innocent person who is about to be convicted (stakes: someone's life/exile/lost job). Choosing a side can also be moral, not only mechanical.
- **Flow (Ace-Attorney-like, but our own):** opening → witnesses give numbered statements → you can PRESS a statement (ask for more) → PRESENT evidence on a contradiction → OBJECT to inadmissible evidence or procedure → cross-examine → closing argument → verdict computed by CODE (evidence strength + era law + procedure + your moral choices). The LLM only voices the judge, witnesses and crowd.
- **Per-era law:** prehistoric tribal council (custom, oath, elders vote); Pharaonic court (vizier/qenbet, oath by the ruler, witness rules, tomb-robbery trial style); Fatimid qadi + muhtasib (documents, two-witness rule, seals, notaries). Real inspiration only; mark invented rules as fiction in the codex.
- **Loopholes feel like clever discoveries:** wrong court/jurisdiction, chain of evidence broken, forged or coerced evidence, witness with a conflict of interest, sanctuary/temple immunity, expired claim, oath wording trap. The validator proves each case has a normal solution and at least one loophole solution.
- **Plant evidence** is allowed but risky (see forgery detection per era); it changes trust, the inner voice and endings.
- **Consequences:** verdicts change the next era (echoes), the hub, and who helps you later.

## 6. Technical notes
- Items, laws and loopholes are DATA (yaml + JSON) with deterministic GDScript engines (ItemEngine, EvidenceBoard, CourtEngine) like CaseEngine; the LLM may describe or voice them but never decides truth or admissibility.
- Extend the validator: item-sourced clues, 2-paths rule, no-softlock, admissibility rules, deadline solvability, loophole solutions, forbidden-concept scan on item text.
- UI: inventory grid with tooltips, examine view, evidence board, court screen; all RTL; gamepad-friendly later.
