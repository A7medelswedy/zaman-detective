# Roadmap to the finals (Zaman Detective, team Vape Coders)

Commitments only: each line is something we will deliver and can show. Dates are Cairo time.
Eras: Stone Age (prehistoric Nile valley), Pharaonic (Giza pyramid site), Fatimid (Cairo). The three have equal weight.

## Phase 0: phase-1 submission (by 9 Dec, reserve 10 Dec)
- Playable web demo (light 2D build) and Windows desktop build (3D, works fully offline).
- Three eras, one showcase case each plus side cases, court scene, a meta-plot about a forger across the eras, and two endings.
- Our own Egyptian-Arabic NPC model (Qwen2.5-1.5B + QLoRA, v2) running locally through llama.cpp, plus a cloud layer, an offline bank and code guards.
- 5-page proposal, video of up to 5 minutes, and a GitHub repository (private until the organisers ask for it).

## Phase A: 10-27 Dec (after submission, before the final)
1. **Game fixes** from our QA lists (`docs/qa/`) and from anything the judges' feedback names.
2. **Story and plot polish:** make the forger's thread run through all three eras with one clue per era that the player can connect, and a finale that pays off the choices made (mercy or judgement, trust, echoes).
3. **Additions:** one more side case per era where a case is thinner than the others, so the three eras stay equal.
4. **Next model version (v3):** trained on a larger dataset (`data/dialogues/dataset_v3/`), then the same 100-probe evaluation as v2, plus the untuned base model as a baseline. Results are published in `docs/MODEL_CARD.md` and `docs/EVAL_FINAL.md` even if v3 loses. v3 ships only if it wins.
5. **Live voices:** the remaining voice lines in NileTTS (Egyptian Arabic, cloned per character, with tashkeel and a pronunciation lexicon), each checked with a transcript and approved by ear. Then a live local voice in the Windows build, with a target of at most 1.5 s to first audio, or we keep the pre-generated lines.
6. **Report and evidence:** the 10-page report, slides, the 5-minute video, and the AI model documentation with evaluation metrics, all built from files in the repo.

## Phase B: 28-29 Dec (hackathon days, in front of the judges)
1. **Author a new case live** in a YAML file, run the validator (it proves the case is solvable and has no anachronisms), compile it, and play it in the game in minutes.
2. **Break-the-NPC challenge:** judges type their own questions and prompt-injection attempts. The Guard Inspector (F2) shows live what each reply passed or failed.
3. **Network cut on stage:** unplug or turn off Wi-Fi mid-conversation; the game continues on our local model and the offline bank.
4. **Live evaluation run:** start the evaluation harness on the laptop and show the numbers being produced, not just quoted.
5. Fix-and-ship loop: any bug found by the judges during the days gets fixed, tested and rebuilt on the spot when it is small enough.
