---
description: Design, render and wire a procedural sound effect for Aevrathos (myth or cyber theme)
argument-hint: <cue or system, e.g. waystone_activate | "boss roar">
---

Make one sound effect with `scripts/sfx_engine.py` (Python standard library only; run it as `py -3`, never `python`). Cues: run `py -3 scripts/sfx_engine.py --list`. Request: $ARGUMENTS

1. Find where the sound plays. Run `graphify query "<cue or system>"` (graph: graphify-out/graph.json), then read the code and data that trigger it. Take the timing (windup, active, travel durations) from the data tables. Do not guess it. Pick the closest cue; if none fits, say so and use the nearest one.
2. Interview the user with AskUserQuestion, one question each, with a recommended default marked:
   - Theme: myth (Noctis and the west: dark fantasy, arcane, organic), cyber (the Cyber Zone in the east: synth, mechanical, glitch), or "by region" (pick from where the sound plays).
   - Cue, weight (light to heavy), brightness (dark to bright), tail (dry to long reverb), grit (clean to crushed), and how many variations (default 3).
3. Render: `py -3 scripts/sfx_engine.py --cue X --theme Y --weight .. --brightness .. --tail .. --grit .. --variations 3`. Files land in `build/sfx/` (git-ignored). Report each file's duration, peak and RMS. If the duration does not fit the timing from step 1, change `--tail` or the recipe (`--dump-recipe > r.json`, edit `duration`, then `--recipe r.json`). You cannot listen: say so, and let the user pick the variation by ear.
4. Import: tell the user to open Studio > Asset Manager > Bulk Import and pick the chosen .wav, then give you the asset id. Use an Open Cloud asset upload only if the user explicitly allows it. Never put keys or cookies in the repo.
5. Final step: run the same command with `--luau NAME --asset-id N`. It writes `<file>.luau.txt` with a command-bar test and the `Sounds.IDS` line. Run the test snippet in Studio and prove the asset: `IsLoaded` is true and `TimeLength` matches the rendered duration. Only then wire it.
   - Wire only into systems the user owns (Ownership table in CLAUDE.md). Combat and Abilities are omivie's: hand over the asset id, the `Sounds.IDS` line and the `Sounds.play("Name", partOrPosition)` call instead of editing.
   - For a system the user owns, add the line to `Sounds.IDS` in `src/client/Sounds.luau` in the existing style and call `Sounds.play`. Run the repo checks (stylua, selene, luau-lsp, lune) afterwards.

Report what was verified in Studio and what was not (for example, how it sounds in game).
