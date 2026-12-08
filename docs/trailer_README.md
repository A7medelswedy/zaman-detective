# Trailer capture (V6.2)

Script of beats: docs/AWARDS_AND_PITCH.md (3-minute demo).

1. `godot --headless --path game --export-release "Web" ../dist/web/index.html`
2. `python tools/qa/trailer_capture.py --headed` (on a GPU machine for smooth footage)
3. Raw clips land in `docs/trailer/raw/*.webm`, stills in `docs/trailer/shots/`.
4. Cut the clips, add Arabic voice-over, upload Unlisted.

The scripted run covers: title, new game, era arrival, walk to NPC, dialogue, notebook, offline toggle. Court, echoes and the other eras must be filmed by hand (the 3-minute script lists them).
