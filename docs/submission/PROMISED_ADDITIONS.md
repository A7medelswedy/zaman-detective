# Additions we promise the committee (Zaman Detective, team Vape Coders)

> بالعربي: دي الإضافات اللي نقدر نوعد بيها اللجنة في التقديم. كل واحدة ليها **سبب** (بتخدم إيه في اللعبة أو في معيار تحكيم)، و**طريقة إثبات** (رقم أو حاجة تتشاف)، و**ميعاد**. مفيش حاجة هنا "زيادة وخلاص": لو مش هتخدم اللاعب أو معيار، مش موجودة في القايمة.

Rule for this list: an addition is here only if it (1) makes the game better to play or (2) answers a judging criterion or special award, and (3) we can show it working or measure it. Dates: phase A = 10-27 Dec, phase B = 28-29 Dec (live, in front of the judges). Details of the phases: `docs/ROADMAP_FINALS.md`.

| # | Addition | Why it matters (purpose) | How we will prove it | When |
|---|---|---|---|---|
| 1 | **The forger's thread through all three eras**: one trace per era that the player can connect, paid off in the Clock Room finale | Story: turns three cases into one mystery; gives the finale a reason to exist (Impact as a game, Innovation) | A playthrough video: each trace found, the finale question answered from the three traces; a GUT test that every trace is findable | A |
| 2 | **Our own model v3** (Qwen2.5-1.5B + QLoRA on a larger Egyptian-Arabic dialogue set) | The game keeps working without the cloud, in our dialect (Best Arabic AI, AI technical quality) | Same 100 probes as v2 plus the untuned base model: guard pass, era leak, judge score, latency on a laptop GPU. Published even if v3 loses; shipped only if it wins | A |
| 3 | **Natural Egyptian voices for every line** (NileTTS, per-character voice, tashkeel and a pronunciation lexicon), checked by a transcript and approved by ear | Arabic players hear their own dialect; voices make characters believable (Best Arabic AI, Generative AI) | Character-error rate per clip (Whisper), list of clips approved by ear | A |
| 4 | **Live local voice in the Windows build** (no cloud) | Free dialogue is spoken even offline (Generative AI, Social Impact: free and offline) | Time to first audio on our laptop, target 1.5 s or less; if we miss it we keep pre-generated lines and say so | A |
| 5 | **Equal depth in the three eras** (one more side case where an era is thinner) | The three eras carry equal weight; more replay value | Case count and clue count per era in the README | A |
| 6 | **Human evaluation** of NPC replies (2 raters, 30 replies) next to the automatic judge | Shows our quality numbers are not only machine-judged (AI technical quality, Clarity) | `docs/HUMAN_EVAL.md` filled, agreement score | A |
| 7 | **Teacher / learning report** shown at the end of a play session: which verification skills the player used | Social impact: the skill is visible to a teacher, not just to the player | Screenshot + the code that builds it from play data | A |
| 8 | **Live case authoring**: write a new short case in YAML on stage, validate (solvable, no anachronisms), play it | Proves "code for truth": content is data, checked by a validator | Done live in front of the judges | B |
| 9 | **Break-the-NPC challenge**: judges type their own questions and prompt injections; the Guard Inspector shows each decision | Proves the guards live, not only in our numbers (Innovation, AI technical quality) | Done live; leaks counted on screen | B |
| 10 | **Network cut on stage**: Wi-Fi off mid-conversation, the game continues on our local model and the offline bank | Proves "the game never stops because of the AI or the network" (Working demo) | Done live | B |

What we will **not** promise: features we cannot measure or show (for example "smarter NPCs" without a number), new eras before the three are equally deep, or anything that needs a paid service to work.
