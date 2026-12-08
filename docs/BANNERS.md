# Transient on-screen text (V14.3)

Common rule: opening any panel in the era scene (dialogue, notebook, inventory, trade, confront, accuse, end card, settings, journey map, court, mini-game, case board) dismisses all transient banners (`era_scene._on_panel_visibility`). Esc with no panel open opens settings, so it dismisses them too. A scene change frees them with the scene. Test: `game/tests/test_banners.gd`.

| Banner | Owner | Timeout | Replaced / dismissed by |
|---|---|---|---|
| Toast (clue, arrival at a place, hint, items, skills, trade) | `era_scene._toast` | 3.5 s, restarts on a new message | next toast, panel |
| Tutorial bar | `era_scene._tut_auto` | 12 s per step (the step itself stays; T skips) | next step, panel; hidden during the intro tour |
| "E" prompt | `era_scene._process` | while something is in reach | leaving reach, panel |
| Era title card | `ScreenFX.title_card` | about 2.7 s | next card, inner voice, paper, memory, panel |
| Inner voice | `InnerVoice` | 4 to 9 s by length | next line, paper, memory, panel; arrival line waits for the card |
| Ground paper | `era_scene._show_paper` | 9 s | movement / accept keys, panel (a memory waits its turn) |
| Memory flashback | `era_scene._on_w3d_flashback` | 6.3 s | panel (a paper waits its turn) |
| Quality notice | `Realm3D._notice` | 4 s | next notice, other centre text, panel |
| Objection banner, clue popup | `Juice` | about 1 s / 2.7 s | self (the era scene now reports clues through the toast) |

Not transient (persistent by design): top bar, case card, compass, minimap, name tags (hidden beyond 14 m and under the HUD), hub archivist text, panel contents, intro tour cards (button or Esc).
