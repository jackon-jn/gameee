# Gameeee (Roblox)

Fresh start of 2026-12-13: universe 10786522329, shared place **Gameeee** (92802777016008). The old repo `jackon-jn/roblox` and its places are legacy: never copy its game design back in. The game design lives in the private Google Doc (summary outside the repo); the server/client contract lives in `docs/MVP-SPEC.md`, written before the code it describes.

Architecture rules: the server owns every number; the client sends intent only. Content lives in code-free data tables in `src/shared/` checked by a `.spec`.

## Code layout

```
src/shared/   -> ReplicatedStorage.Shared   pure modules both sides use (Loader, Net, RateLimiter, data tables)
src/server/Main.server.luau                 the ONLY server Script
src/server/Systems/<Feature>/init.luau      one folder per server feature
src/client/Main.client.luau                 the ONLY client LocalScript
src/client/Systems/<Feature>/init.luau      one folder per client feature, same name as its server half
src/client/Theme.luau                       UI tokens and helpers; every screen is built from it
src/server/Packages/                        vendored libraries; never edit
```

- A system returns a table with an optional `start()`. `Loader` requires every system, then runs each `start()` in its own thread. Never rely on another system's `start()` having run.
- No other Scripts or LocalScripts, and none inside Workspace: tag instances with CollectionService and let the system find them.
- Code two systems need goes to `src/shared/` (pure) in its own small PR; tell the other person first.
- Every file starts with `--!strict` and a comment saying what it does. Systems and modules `PascalCase`, functions and variables `camelCase`, constants `UPPER_SNAKE`.
- Remotes only through `src/shared/Net.luau`, named `Feature.Action`. `Net.on` needs a `check` (types, ranges, ownership) and rate-limits each player.
- Saved data (none yet): one top-level key per system, written only by that system; dev places never touch real player data.

### Ownership

Only the owner changes a system; anyone else asks first or opens a PR the owner reviews.

| System | Owner |
|---|---|
| `src/shared/` infra (Loader, Net, RateLimiter), entry scripts, project files, this file | both: small PR, the other reviews |
| Skills and combat: `Combat` (ported from the old repo), `src/shared/Abilities` and anything they need | omivie |
| `WorldClock`, `Forge`, `Market`, `TrainingYard`, `Intro`, `Ambience`, `Banners`, `Theme.luau`, `src/shared/WorldClock`, `Forge`, `Mutations`, `Market` | jackon-jn |

## Team

| GitHub login | Who | Dev place |
|---|---|---|
| `jackon-jn` | repo and game owner | not made yet |
| `omivie` | friend, builds skills and combat | not made yet |

Find out who you are working with: `gh api user --jq .login`. Decisions that change the game for both (concept, scope, monetization, publishing) need both people.

### Places and the world

- **Gameeee is the shared place.** The world (terrain, parts, lighting, models) is built there, each person in their own area: every built object lives in `Workspace.Map.<Area>` whose attribute `Owner` is a GitHub login. Build only in your user's areas. Terrain, Lighting, Atmosphere, Sky and SpawnLocation are shared: change them only after telling the other person. Before any Studio MCP edit, read the `Owner` of the area.
- Code finds world objects by CollectionService tag or attribute, never by path or name. Every tag is listed in `docs/MVP-SPEC.md`.
- **Dev places:** each person gets one in this universe (Studio, Asset Manager, Places, Add New Place); add its id to `servePlaceIds` in `default.project.json` and to the table above. **Until they exist, Rojo serves into Gameeee** (bootstrap, 2026-12-13); remove Gameeee from `servePlaceIds` once both dev places exist, then `main` reaches Gameeee only by a release after a merge.

### Git and GitHub

- Branch `<github-login>/<topic>` from `origin/main`; small PRs with the template filled in. `main` is protected: PR with green CI, no force-push. Merge only when your user says so.
- The repo is public: commits use the GitHub no-reply email; no secrets, cookies or private design files.
- Before two people build halves of one feature, write its contract in `docs/MVP-SPEC.md` and merge that first.

## Workflow

- Files in `src/` are the source of truth; Rojo syncs them into Studio. Never edit a synced script in Studio.
- Studio MCP is for reading the DataModel, playtests, console output, screenshots and building non-script instances in your user's area.
- Plan before code: open questions first, answers into `docs/MVP-SPEC.md`, then build.
- UI: build from `src/client/Theme.luau`, never default rounded buttons or the default font; check phone size in the Device Simulator.
- Playtests: `get_studio_state` before every `start_stop_play`; verify with `execute_luau` state reads and `get_console_output`, not screenshots alone. `execute_luau` gets its own module copies, so read what the game exposes (attributes, instances). Multiplayer needs Server & Clients with 2+ clients.

## Commands

Tools are pinned in `rokit.toml` (binaries in `~/.rokit/bin`).

```sh
rojo serve                      # then Connect in Studio's Rojo plugin
rojo sourcemap -o sourcemap.json
lune run test                   # headless specs (src/shared)
stylua src
selene src
luau-lsp analyze --platform roblox --sourcemap sourcemap.json --defs @roblox=globalTypes.d.luau --ignore "src/server/Packages/**" src
```

`globalTypes.d.luau` is gitignored: `curl -sSfL https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau -o globalTypes.d.luau`. The `luau-check` PostToolUse hook runs StyLua, Selene and luau-lsp on every edited `.luau` file.

Done means: StyLua, Selene, luau-lsp and `lune run test` clean (CI runs all four), a Studio playtest with no errors in `get_console_output`, and the feature reached from a cold join through the normal player flow (or the report names the gate that keeps it out).
