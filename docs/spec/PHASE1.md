# Phase 1 contract: five sessions at once

Approved 2026-12-26. One capital district, the hill the player first arrives on, four skies, new sound, a clean UI core,
one locked admin panel, and measured frame budgets. This file fixes what the sessions share, so they can build at the
same time. A session changes its own section of `docs/MVP-SPEC.md` in its own PR; anything in this file changes only
through the lead.

North is -Z, east is +X. Every server number stays on the server; a client sends intent only.

## Who owns which file

One file, one session. A module in the table includes its folder and its `.spec`. A file that is not listed belongs to
nobody in Phase 1: ask the lead first. "(own small PR)" means a pull request with nothing else in it.

| Session (branch) | Files |
|---|---|
| Lead (`p1-contract`) | this file, `CombatAndStoryContract.luau`, `SaveMigrations.luau`, `PlayerSettings.luau`, `CLAUDE.md`, project files; removes the old remotes and panels once #193 is merged |
| S1 admin (`p1-admin`) | new `src/server/Admins.luau`; server `DevTools`, `Frontier`, `WorldEvent`, `RoamingBoss`, `RoamingMiniBoss` (force and reset functions only), `Reputation` (one new function that sets the score), `Funnel` (one guard: an admin is not logged); server `WeaponLab` and `SparringBot` (only who may call their remotes; own small PR); shared `Frontier`; new client folder `AdminPanel`; both `Blink` scripts (own small PR) |
| S2 audio (`p1-audio`) | shared `AudioMix`, `Kingdoms` (sound beds only); client `Sounds`, `SoundData`, `Soundscape`, `FireballFx/Kit`, `AbilityFx/SoundBank`, `docs/CREDITS.md`; new `tools/audio/`; `StepSounds`, `CharacterAnims/MoveFx` and `SettingsPanel` (one Music row only) (own small PR) |
| S3 sky and frame rate (`p1-sky`) | shared `LightingPresetConfig`, `CloudAtmosphere*`, `WorldClock`, `WeatherConfig`, `VisualDirection`, `SurfConfig`; server `WorldClock`, `LightingSetup`, `Surf`; client `Ambience`, `CloudAtmosphereController`, `LightingSetup`, `Quality`, `Breeze`, `WindSway`, `Surf`, `StoryQuest` (guiding light and its ray only); `tools/world/MapBuilder/SkyClouds` |
| S4 UI (`p1-ui`) | client `Theme`, `Icons`, `Dialogue`, `Chronicler`, `Readables`, `Townsfolk`, `Civilians/Talk`; new `docs/research/ui-modern-rpg.md`; new `tools/ui_audit.luau` |
| S5 capital and villages (`p1-capital`) | `tools/world/**` except `SkyClouds`; `tools/pbr/**`; shared `CapitalLayout`, `HubLayout`, `GoldenValeConfig`, `PBRMaterialRegistry`, `WorldLayout`, `CivilianConfig`, `Townsfolk` (places only), new `Villages.luau`; server `Arrivals`, `HubSafeZone`, `Ecosystem` (its hub test only); shared `Pvp` and server `FallDamage` (the hill test only; own small PR); client `VistaReveal`; `docs/spec/HUB.md`, `docs/spec/WORLD.md`, `docs/spec/MEADOW_DRESSING.md` |

S5 keeps every name that other files read: `CapitalLayout.LANES`, `CapitalLayout.ahead`, `HubLayout.FORGE`,
`HubLayout.STORY`, `HubLayout.HALF`, `HubLayout.ARRIVAL`.

**Nobody touches:**

- The horse work (#192): server and client `Mount`, client `Controls`, `R6Pose`, `MountConfig`, `HorseBones`, `AssetIds`,
  `docs/spec/SYSTEMS.md`, `art/mounts/`, `art/README.md`, client `CombatHud`, the stable lines of `docs/spec/HUB.md`, and
  `showProse` in client `Chronicler` (S4 changes that one function only after #192 is merged).
- What the open weapon PR (#193) changes: client `DevTools`, `WeaponLab`, `Combat`, `WeaponFx`, `WeaponModels`,
  `WeaponPacks`; server `Combat`; shared `Abilities/Casting`, `MoveAnims`, `StormLift`, `StyleMoves`, `Weapon*`;
  `.lune/test.luau`.
- `AudioMix.luau` and `MVP-SPEC.md` are also changed by #192: add or change only your own lines, never reorder or reformat.

**Committed work on the unmerged local branch `jackon-jn/meadow` (#185):** do not merge the branch. Take the committed
version of a file only if it is yours (`git checkout jackon-jn/meadow -- <file>`), read it, and change what this contract
overrides. The uncommitted files in the `gameee-meadow` worktree are not to be read, copied or changed.

## Shared signals

### Admin list

`src/server/Admins.luau`: a frozen list of UserIds and `Admins.has(player): boolean`. Server only, so a client can never
read or change it. It replaces the group-role check in `DevTools` and the list in shared `Frontier`. In Studio the same
list applies; the only addition is a local test account (`UserId < 0`) named in the workspace attribute `AdminTestUser`,
and that line runs only when `RunService:IsStudio()`. `isBypass` in server `Frontier` keeps answering false in Studio, so
that playtests still meet the barriers.

### Admin commands

One remote pair. The client half is only a screen.

- `DevTools.Run(command: string, args: table)` to the server, 5 a second.
- `DevTools.Reply(command: string, ok: boolean, message: string)` to that one admin.

The order in the server never changes: rate limit, `Admins.has(player)` **on every call**, known command, exact argument
check, run, log, reply. The stub on `main` still reads the `Developer` attribute, which is set once at join: S1 replaces it
with `Admins.has`. A call from anyone else is dropped in `check`: no reply, no error, one log line per player per
minute. Hiding the button is not a defence and never counts as one.

| Command | Arguments | Rule |
|---|---|---|
| `fly`, `noclip` | `{ on: boolean }` | server sets the caller's attribute `AdminFly` / `AdminNoclip`; the client moves itself; turning it off calls `FallDamage.forget` |
| `speed` | `{ mult: 1..10 }` | attribute `AdminSpeed`; `HubSafeZone` already multiplies the base speed by it |
| `goto` | `{ x, y, z }` or `{ place: id }` or `{ player: UserId }` | finite numbers inside the world box; `place` from a server table (landmarks, waystones, villages, `SkyRealm`, `Underworld`, `CyberIsland` once it exists); preloads the area, then moves only the caller |
| `weapon` | `{ id }` | a known `WeaponStyles` / Weapon Lab id, `""` puts it away |
| `give`, `take` | `{ item, n: 1..999 }` | a known item id; only to the caller; answers "full" instead of losing items. A story item completes its story step, as if found |
| `gear` | `{ id }` | a known body, limb or weapon id |
| `gold` | `{ n: whole, -1e6..1e6, not 0 }` | only the caller; a negative number takes at most what they have; kept out of every ranking and funnel count |
| `stat` | `{ stat: "Health" \| "Mana" \| "Alignment", value }` | inside the stat's own range; alignment through `Reputation` |
| `hour` | `{ hour: 0..24 }` | `WorldClock.forceHour` |
| `weather` | `{ id }` | `WorldClock.forceWeather` |
| `eclipse` | `{ on: boolean }` | `WorldEvent/Eclipse.force` |
| `boss` | `{ id, action: "spawn" \| "reset" }` | new functions on the boss systems; "random" is an id |
| `event` | `{ site, action: "start" \| "stop" }` | new functions on `WorldEvent`; `start` is refused while an event runs |

There are no levels in this game, so there is no level command. No command targets another player. The world commands
(`hour`, `weather`, `eclipse`, `boss`, `event`) change the server for everyone on it and are always logged. None runs code
that was sent to it.

**The old doors.** The client panels that use them are frozen until #193 is merged, so S1 keeps `DevTools.Clock`,
`DevTools.Weapon` and `WeaponLab.Pick` registered, each with `Admins.has` in its `check`. Blink becomes admin-only and its
raw `BlinkTo` event is removed: `goto` does the same job. After #193 the lead deletes the three remotes and the old panels.

Abuse cases the review tries, each from an account that is not on the list, with two or more clients: every command with
good arguments; NaN, infinity, huge, negative and missing numbers; a table with extra or cyclic keys; a string as the
table; 100 calls a second; a client that sets `Developer` on itself; the old remotes `DevTools.Clock`, `DevTools.Weapon`,
`WeaponLab.Pick` and `BlinkTo`.

### Clock, weather and eclipse (S3 writes; S1, S2 and S5 read)

- Server functions, usable on a live server: `WorldClock.forceHour(hour: number)`, `WorldClock.forceWeather(id: string):
  boolean` (false for an unknown id), `WorldClock.forceEclipse(on: boolean)`.
- Workspace attributes, written by the server only: `CycleStart`, `Weather`, `WeatherEndsAt`, `NextWeather`,
  `NextWeatherAt`, and new `Eclipse` (number 0..1, missing means 0; clients ease towards it).
- The workspace attributes `WorldEvent`, `EventState`, `EventSite`, `EventAt` and the boss models' `BossId` stay as they are.
- `Ambience` is the only client writer of the base Lighting, Atmosphere, Sky, Clouds and its own colour grade. A short
  effect (death, boss intro, waystone travel, border, weapon cinema) keeps its own instance and removes it afterwards.

### Quality (S3 writes; everybody reads)

Tier ids stay `Ultra`, `Balanced`, `Performance`, in the LocalPlayer attribute `QualityTier`. The names on screen are
High, Balanced and Low: `Quality.tier()` and `Quality.cycle()` keep their signatures and return one of Auto,
High, Balanced or Low (Auto is the default), because only the settings window reads them.
Distance culling reads the tag `FarCull` or a table in `VisualDirection`, never a name or a path.

### Theme (S4 writes; everybody uses)

Every name `Theme` exports today keeps its name, arguments and meaning, because about 40 screens use them. New tokens may
be added. Rules for every screen:

- **Dark glass** for the HUD, menus and windows. **Cream paper and serif** only for dialogue, narrator lines and readables.
- Five text sizes, in `Theme` tokens. Nothing under 12 px on a phone.
- A gold line only on the one thing selected or most important. No black text outline: a soft backing instead.
- A touch target is at least 44 x 44 px, with at least 8 px between two of them.
- No choice buttons in dialogue. While a line is still being written, T only finishes it, so nobody accepts by accident.
  After that, one short line at the bottom of the banner says what T does. On a phone the banner's own touch area is T.

| Who | T | Hold T | Walk away |
|---|---|---|---|
| Townsfolk with a request | take it | | not now |
| Townsfolk, request done | hand in | | later |
| Guard, a fine the player can pay | pay it (the line names the amount) | | not now |
| Lost traveller | follow me | carry | not now |
| Lost traveller who follows this player | wait here | carry | keep going |
| Everybody else | close | | close |

The remotes and their server checks stay as they are.

### Sound (S2 writes; S5 places)

A place in the world makes sound through the tag `AmbientLoop` on a BasePart, with the attributes `Loop` (a name below)
and `Range` (studs). S5 places the tags; S2 makes the names work; an unknown name warns once and stays silent.

`FountainLoop`, `FireLoop`, `CrowdLoop`, `BirdsLoop` (exist); new: `ForgeLoop`, `WindmillLoop`, `TavernLoop`,
`StreamLoop`, `CoastLoop`, `WaterfallLoop`, `BellTower`, `WaystoneHum`.

Music goes through the `Music` bus with its own slider (`MusicVolume`, see below); at most one music track plays, with a
cross-fade. Every id names its creator, title, licence and date in `docs/CREDITS.md`. Allowed creators: Roblox (1), APM
Music (7462718749), Pro Sound Effects (7462895450), DistroKid (7135127272), or our own work.

### First arrival (S5 writes; S3 and S2 read)

The server decides in `PlayerData.onLoaded`, never earlier: `PlayerData.isFirstSession` is false until the save has loaded.
On a first session it places the player on the west hill (-985, 0) and sets the player attribute `FirstArrival = true`. It
clears it when they reach the capital, or 60 seconds after the server's own `IntroDone`, whichever comes first (the title
screen does not count), or when a friend's invite moves them to that friend. Two limits hold without `IntroDone`: 600 seconds after the save loaded the arrival ends anyway, and
the body is held on the hill for at most 60 seconds while its ground streams in. While it is set, Ambience shows this client a golden hour and Soundscape plays the capital day
theme. The world clock itself does not change.

The hill is safe from players, enemies and falls. It lies outside the hub square, and a bigger `HubLayout.HALF` would ban
sword riding there, so S5 adds `HubLayout.HILL = { at, radius }` and `Pvp.safe`, `FallDamage` and `Ecosystem` read it.
`HALF` and `ARRIVAL` stay as they are.

### Saved data

No new top-level key in Phase 1. One new field, already in the contract: `Settings.MusicVolume` (0 to 100, default 100).
No migration is needed: a save without it reads the default. Nothing else may be added to a save without the lead.

## Frame budget

A phone draws at most **500,000 triangles** in any view, everything counted. Ceilings by kind: land 180k, houses 160k,
trees 70k, landmarks 60k, props 30k. They are ceilings, not shares to fill: characters, enemies, water and effects need
about 60k, so the five together stay under 440k in any one view.

S3 measures, with one script (`tools/perf/measure.luau`) that every session may run. In Play mode, never in Edit mode, at
the same six camera points before and after: the first arrival on the hill, the hill looking west over the catacombs, the
capital plaza, the finished street, the meadow outside the west gate, the Noctis road.
Each row states device, tier, triangles, draw calls, FPS and memory. A number from a PC in phone emulation is labelled so;
it proves triangles, not phone FPS.

## Feel checklist

Measured frame by frame from two reference clips (59 fps and 30 fps). "Guess" means the clip suggests it but does not
prove it. A decision by the owner wins over a clip.

| Moment | Target | Source |
|---|---|---|
| Hit glow / slash arc / impact ring | 0.10 s / 0.17 s / 0.26 s with 20 to 30 short sparks | measured |
| Enemy red flash | 0.08 s solid, 0.05 s fade | measured |
| Hit-stop, normal hit | 0.04 to 0.06 s, last hit 0.07 s; none on every tiny hit | owner |
| Hit-stop, big rock or boss part breaking | up to 0.10 s, about 20 impact lines for 4 frames, dust fills in 3 frames | measured |
| Perfect parry | 3 white-gold bursts and one flat streak gone in 0.26 s, 10 to 20 shards for 0.6 s, pose held 0.3 s | measured |
| Boss warning ring to lunge | about 0.3 s | measured |
| Surf, straight | torso leans 15 to 25 degrees, arms settle in 0.37 s | measured |
| Surf, turning | leans 25 to 40 degrees within 0.15 s, slight overshoot | guess |
| Surf, speed | field of view +8 to 10 degrees, eased over 0.2 s | guess |
| Surf, mount | ring grows to 2 to 2.5 body widths in 0.47 s; hotbar fades out within 0.8 s | measured |
| Surf over water | long white foam line behind the board, 1 to 3 thin white lines in the air | measured |
| Grass | near blades sway about once a second | measured |
| Wind lines | 1 or 2 white curved ribbons on screen, 1 to 1.5 body heights, at least 0.6 s | guess |
| Windmill | one turn in about 11.5 s | measured |
| Talking to someone | camera push 0.1 s, banner pops 0.1 s, out in 0.2 s | measured |
| Leaving a dark place | brightness eases back over 0.9 s | measured |

The clips do **not** show a carving turn, camera lag, people reacting to the player, grass parting behind the board, or
any sound. Those come from the owner's written brief and are judged in our own playtests.

## Looks made by a person, not by a machine

A reviewer rejects a change that shows any of these: neon trims; glow without a flame, crystal or magic source; evenly
spaced identical props; the same house twice in one view without a change of height, roof or dressing; perfectly flat or
mirror-symmetric ground; grey untextured parts in a finished area; rounded pill buttons; a gold frame around everything;
an icon repeated for two meanings; a wall of explaining text.

## Checks before a PR

1. `stylua --check src`, `selene src`, `luau-lsp analyze`, `lune run test`, `lune run tools/check_contract`, all from the
   root of your worktree.
2. A Play-mode run with no error in the console, reached from a cold join.
3. For anything with a remote: a call from a client that is not allowed, with two or more clients.
4. For anything visible: a phone-size and a PC-size picture, before and after.
5. The report keeps apart: proven (with the evidence), seen only in a test setup, not checked.
