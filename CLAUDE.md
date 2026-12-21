# Gameeee (Roblox)

Fresh start of 2026-12-13: universe 10786522329, shared place **Gameeee** (92802777016008). The old repo `jackon-jn/roblox` and its places are legacy: never copy its game design back in. The game design lives in the private Google Doc (summary outside the repo). The server/client contract lives in `docs/MVP-SPEC.md` and is written before the code it describes. `docs/spec/` (HUB, SYSTEMS, WORLD) holds the build specs, and `docs/design/` holds the plans and `PROPOSED_*` standards.

The shared Claude tooling (project skills, the `playtester` and `reviewer` agents, the Studio lock) lives in `jackon-jn/roblox`, and Claude sessions usually start there, so this file does not load by itself: read it before any Gameeee work. The roblox `CLAUDE.md` gives the session start, including how to open a worktree of this repo.

Architecture rules: the server owns every number; the client sends intent only. Content lives in code-free data tables in `src/shared/` checked by a `.spec`.

## Code layout

```
src/shared/   -> ReplicatedStorage.Shared   pure modules both sides use (Loader, Net, RateLimiter, data tables)
src/server/Main.server.luau                 the ONLY server Script
src/server/Systems/<Feature>/init.luau      one folder per server feature
src/client/Main.client.luau                 the ONLY client LocalScript
src/client/Systems/<Feature>/init.luau      one folder per client feature, same name as its server half
src/client/Theme.luau                       UI tokens and helpers; every screen is built from it
src/server/Packages/                        vendored libraries (ProfileStore); never edit
```

- A system returns a table with an optional `start()`. `Loader` requires every system, then runs each `start()` in its own thread, so one broken system never stops the others. Systems use each other with a normal `require`. Never rely on another system's `start()` having run.
- No other Scripts or LocalScripts, and none inside Workspace: tag instances with CollectionService and let the system find them. Exception today: the combat scripts that came from the live place in #23 (`src/server/Blink`, `Fireball`, `Sword`, `TestDummies` `.server.luau` and `src/client/Blink`, `Fireball` `.client.luau`) are not systems yet. Don't add more.
- A system's private helpers live inside its folder. Code two systems need goes to `src/shared/` (pure) in its own small PR; tell the other person first.
- Every file starts with `--!strict` and a comment saying what it does. Systems and modules `PascalCase`, functions and variables `camelCase`, constants `UPPER_SNAKE`.
- Remotes only through `src/shared/Net.luau`, named `Feature.Action`. `Net.on` needs a `check` (types, ranges, ownership) and rate-limits each player.
- Saved data goes through the `PlayerData` system (ProfileStore):
  - One top-level key per system. The system registers it with `PlayerData.register(key, default)` and is the only one that writes it.
  - The store name carries the PlaceId, and Studio gets a store of its own (`PlayerData_Studio_<PlaceId>`), so playtests and test copies never touch live saves.
  - A change to the saved shape or a saved id is a new step in `src/shared/SaveMigrations.luau` and its spec.
  - Every remote and save key, with its fields, is listed in `src/shared/CombatAndStoryContract.luau`, and `tools/check_contract` fails when they drift.

### Ownership

Only the owner changes a system; anyone else asks first or opens a PR the owner reviews. Add a row when you create a system.

| System | Owner |
|---|---|
| `src/shared/` infra (Loader, Net, RateLimiter, SaveMigrations, CombatAndStoryContract), `PlayerData`, entry scripts, project files, this file | both: small PR, the other reviews |
| Skills and combat and anything they need: the combat scripts above, `src/client/FireballFx`, `src/shared/Fireball`, `src/shared/SwordCombo`. Also omivie's live-place work from #23: `MapFog`, `MapPins`, `Settings` (server), `SettingsPanel` (client), `src/client/Settings.luau`, `src/client/MapArt.luau`, `src/shared/MapFog`, `src/shared/PlayerSettings`. Character animation: `CharacterAnims` (server and client), `src/shared/AnimSets`; parkour: `Parkour` (client), `src/shared/Parkour`; the center cursor: `Crosshair` (client) | omivie |
| Every other system in `src/server/Systems/` and `src/client/Systems/`, its data tables in `src/shared/`, `Theme.luau` and the other `src/client/*.luau` helpers, `tools/world` | jackon-jn |

## Team

| GitHub login | Who | Dev place |
|---|---|---|
| `jackon-jn` | repo and game owner | not made yet |
| `omivie` | friend, builds skills and combat | not made yet |

Find out who you are working with: `gh api user --jq .login`. Decisions that change the game for both (concept, scope, monetization, publishing) need both people.

### Places and the world

- **Gameeee is the shared place.** The world (terrain, parts, lighting, models) is built there, each person in their own area: every built object lives in `Workspace.Map.<Area>` whose attribute `Owner` is a GitHub login.
  - Build, move or delete only in your user's areas. Before any Studio MCP edit, read the `Owner` of the area; if it isn't your user, stop and ask.
  - If two people (or two Claudes) change the same object at once, one edit is lost and Team Create gives no warning.
  - A new area: agree its name with the other person, then create the folder and set `Owner` before building in it.
  - Terrain, Lighting, Atmosphere, Sky and SpawnLocation are shared: change them only after telling the other person.
- Code finds world objects by CollectionService tag or attribute, never by path or name. Every tag is listed in `docs/MVP-SPEC.md`.
- **Dev places:** each person gets one in this universe (Studio, Asset Manager, Places, Add New Place). Add its id to `servePlaceIds` in `default.project.json` and to the table above. Until both exist, Rojo serves into Gameeee (bootstrap, 2026-12-13); remove Gameeee from `servePlaceIds` once both dev places exist, and from then on `main` reaches Gameeee only by a release after a merge.
- **Syncing code into Gameeee while it is the only place:** the place can hold the other person's live, unmerged scripts, and a plain `rojo serve` of `default.project.json` deletes every script that is not on your branch. Never do that. Instead:
  1. **Fingerprint first.** In `execute_luau`, read every script under the Rojo-managed folders (name, length and a hash of `Source`) and compare them with your branch (or `origin/main` for a release). A script that is in no commit, or only on someone else's unmerged branch, is never overwritten.
  2. **Sync only your files.** Serve a temporary project file that maps only the files your PR changes (before the merge, to playtest) or the merged PR's files (after it), with `$ignoreUnknownInstances: true` on every parent. `rojo serve` reads its project file once: restart it after editing that file. For a single-client test that leaves the place alone, build the branch with `rojo build`, swap its code folders into a downloaded copy of the place, and open that file instead.
  3. Read the synced scripts back and playtest. Then save the place (`save_place`, the same as File → Save). Never Publish: it goes live to players and needs both people. Write the place version in the PR.

### Git and GitHub

- Branch `<github-login>/<topic>` from `origin/main`; small PRs with the template filled in. `main` is protected: PR with green CI, no force-push. Merge only when your user says so.
- The repo is public: commits use the GitHub no-reply email; no secrets, cookies or private design files.
- Before two people build halves of one feature, write its contract in `docs/MVP-SPEC.md` and merge that first.

## Workflow

- Files in `src/` are the source of truth; Rojo syncs them into Studio. Never edit a synced script in Studio.
- Studio MCP is for reading the DataModel, playtests, console output, screenshots and building non-script instances in your user's area. Read back every MCP edit.
- Plan before code: open questions first, answers into `docs/MVP-SPEC.md`, then build.
- UI: build in code from `src/client/Theme.luau`, never default rounded buttons or the default font; check phone size in the Device Simulator.
- Playtests: `get_studio_state` before every `start_stop_play`; verify with `execute_luau` state reads and `get_console_output`, not screenshots alone. `execute_luau` gets its own module copies, so read what the game exposes (attributes, instances). Multiplayer needs Server & Clients with 2+ clients.
- 3D assets: follow `docs/modeling-asset-spec.md`. The look comes from the design doc, `docs/art-direction-research.md` and `docs/ROBLOX_VISUAL_AND_FPS_SPEC.md`.

## Commands

Tools are pinned in `rokit.toml` (binaries in `~/.rokit/bin`). Run every check from the root of this repo (or its worktree): Rokit, `.styluaignore` and `selene.toml` are read from the folder you run in.

```sh
rojo serve                      # then Connect in Studio's Rojo plugin (Gameeee: see "Syncing code" above)
rojo sourcemap -o sourcemap.json
lune run test                   # headless specs (src/shared)
lune run tools/check_contract   # remotes and save keys match src/shared/CombatAndStoryContract.luau
stylua src
selene src
luau-lsp analyze --platform roblox --sourcemap sourcemap.json --defs @roblox=globalTypes.d.luau --ignore "src/server/Packages/**" src
```

`globalTypes.d.luau` is gitignored. Download it from the luau-lsp tag that matches `rokit.toml`, as CI does: `curl -sSfL https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.70.1/scripts/globalTypes.d.luau -o globalTypes.d.luau`. Don't use `main`: it moves ahead of the pinned luau-lsp. The `luau-check` PostToolUse hook runs StyLua, Selene and luau-lsp on every edited `.luau` file.

Done means: StyLua, Selene, luau-lsp, `lune run test` and `check_contract` clean (CI runs all five), a Studio playtest with no errors in `get_console_output`, and the feature reached from a cold join through the normal player flow (or the report names the gate that keeps it out).
