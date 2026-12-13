# MVP spec: the Spawn Hub

The first thing a player sees: a high Arrival Vista, then a round plaza with the Forge at its centre, the Market and the Training Yard around it, and a bridge north to the Wilds. Day/night and weather run the mood; forging during weather or at night can roll a mutation. Prototype scope (2026-12-13): **no saving, no inventory, no gold**. Everything below is session-only.

Owner of every system in this file: **jackon-jn**, except where a line names omivie's Combat.

## Tags and attributes the code reads

| Tag | On | Attributes | Read by |
|---|---|---|---|
| `IntroCamera` | invisible anchored Part, its CFrame is a camera pose | `Step` (1, 2, 3) | Intro (client) |
| `ForgeAnvil` | BasePart, top of the anvil | `Forger` string, `ForgeUntil` number (server writes) | Forge |
| `MarketStall` | BasePart at the stall counter | `StallId` string, a key of `Market.STALLS` | Market (client) |
| `TrainingDummy` + `Enemy` | Model with Humanoid and HumanoidRootPart | `Counter` bool (optional); server writes `Dps`, `LastHitAt`, `TelegraphAt`, `TelegraphRadius`; Combat writes `Statuses` | TrainingYard, Combat (omivie) |
| `ElementSource` | BasePart | `Element` ("Pyro", "Hydro", "Electro"), `Radius` number | Combat (omivie, after the port); nothing yet |
| `WeatherCentre` | BasePart or Model (first one found) | none; storm lightning lands within 200 studs of it, else of the world origin | WorldClock |
| `LightningRod` | BasePart, the rod tip (also `ElementSource` Electro) | `ChargedUntil` number (server writes) | WorldClock |

World objects live in `Workspace.Map.SpawnHub` (attribute `Owner` = `jackon-jn`). `ReplicatedStorage.Assets.ForgeDisplay` is a Model (PrimaryPart set) the Forge client clones to show a result.

## WorldClock (server) and Ambience, Banners (client)

Numbers live in `src/shared/WorldClock.luau`.

- **Day/night:** one cycle is 1200 s: day 780 s (ClockTime 6:00 to 18:30, linear), night 420 s (18:30 to 6:00). `WorldClock.phaseAt(elapsed)` returns `{ clockTime, isNight }` for `elapsed = now - CycleStart`.
- **Weather:** common `Rain`, `Storm`, `Fog` last 300 s each, with 1200 to 1800 s of `Clear` between them. Rare `Starfall` lasts 480 s; a slot rolls it with chance 0.25 once 2 h have passed since the last rare (or server start), and always once 4 h have passed.
- Workspace attributes the server writes: `CycleStart` (server time of cycle 0), `Weather`, `WeatherEndsAt` (0 while Clear), `NextWeather`, `NextWeatherAt` (chosen as soon as the previous weather ends, so a rare one is announced up to 30 min ahead).
- `World.Lightning` (server to all): `(position: Vector3)`, every 8 to 16 s during Storm, within 200 studs of the `WeatherCentre` (world origin if none); half the strikes hit a random `LightningRod` tip and set its `ChargedUntil = now + 20`.
- Server API for other systems: `WorldClock.conditions(): { string }`: the active conditions, from `"Night"` and the current non-Clear weather.
- Studio-only debug (ignored outside Studio): setting workspace attribute `DebugWeather` (a weather id) on the server starts that weather now; `DebugClock` (a ClockTime 0 to 24) shifts `CycleStart` so the clock reads that time. Clients cannot set server attributes.
- Clients: Ambience works out the clock locally every frame from `CycleStart` and blends Lighting, Atmosphere, Clouds and weather effects (rain, storm flashes, fog, falling stars) from its palettes. Banners shows a toast when night falls, day breaks, a weather starts, and when a rare weather is announced, plus a small chip with the time of day, the weather and the countdown to the next one.

## Forge

Numbers live in `src/shared/Forge.luau` and `src/shared/Mutations.luau`.

- The server puts a ProximityPrompt ("Forge", distance 10) on each `ForgeAnvil`. One forger per anvil; a player waits 2 s between forges.
- Trigger: the server sets `Forger` (display name) and `ForgeUntil`, then sends `Forge.Begin` to the player: `(anvil: BasePart, beats: { number }, pityLeft: number)`, three server times from `Forge.beats(rng)`: the first at start + 1.2 to 1.6 s, then two gaps of 0.6 to 1.0 s. `pityLeft` is the number of forges before the guaranteed one (`PITY - 1 - pity`, at least 0); 0 means this forge is guaranteed Epic or better. Pity counts forges in a row below Epic and resets on Epic or better. The client draws a closing ring for each beat with `workspace:GetServerTimeNow()`.
- `Forge.Strike` (client to server): no arguments, 6 per second. The server times the strike itself (`GetServerTimeNow()` minus the player's `GetNetworkPing()`), first counts every beat whose Good window has fully passed as a Miss (each sends its own `Forge.Spark`), then matches the strike to the next beat and grades it: Perfect within 0.10 s, Good within 0.25 s, else Miss. It sends `Forge.Spark` to all: `(anvil: BasePart, grade: string)`. Extra strikes are ignored. Each Perfect raises Rare-and-up weights by 40% (Good: 10%).
- `Forge.Cancel` (server to that player): `(anvil: BasePart)`, when a session ends without a result (out of range, died, respawned, left, anvil removed). The server clears `Forger` and `ForgeUntil`. A respawn (new Character) ends the session.
- Result 0.7 s after the last beat: `Forge.roll(rng, perfects, goods, pity)` picks the rarity and a base; `Mutations.roll(rng, WorldClock.conditions())` may add a mutation. `Forge.Result` to all: `(anvil: BasePart, result: { name: string, userId: number, rarity: string, base: string, mutation: string? })`. Every client floats `ForgeDisplay`, tinted by rarity, over the anvil for 6 s; Epic or better, or any mutation, also shows a toast to the whole server.
- Rarity weights: Common 56, Uncommon 26, Rare 12, Epic 5, Legendary 1. Each Perfect multiplies Rare-and-up weights by +25%, each Good by +10%. Pity: the 10th forge in a row without Epic-or-better is at least Epic (counted per player per server, reset on Epic+).
- Mutations: Night "Moonlit" 10%, Rain "Tide-kissed" 15%, Storm "Storm-touched" 20%, Fog "Veiled" 15%, Starfall "Starforged" 35%. Rarest condition rolls first; the first hit wins. Monster drops will use the same `Mutations.roll`.
- Cancel without a result: the player leaves, their character dies or is removed, or they are more than 14 studs away when the result is due.
- A cheater can at most time every strike perfectly (+75% on Rare-and-up weights); the server ignores everything else they send.

## Market (client only)

- The client adds a ProximityPrompt ("Browse", distance 9) to each `MarketStall` and opens that stall's catalogue from `src/shared/Market.luau`: name, line of text, price in gold. Buying shows "Soon" (no gold yet).
- Stalls: `Weaponsmith`, `Alchemist`, `Curio` (lists every mutation with its condition and chance, read from `Mutations`), `Provisioner`.

## TrainingYard (server and client) and the Combat port

- Dummies carry `TrainingDummy` and `Enemy`, so omivie's ported Combat (old repo: targets are Models with a Humanoid, tag `Enemy`; damage lowers `Humanoid.Health`; statuses go in the `Statuses` attribute as a comma list) hits them with no change on either side.
- Server: MaxHealth 5000, the Dead state disabled, health refilled after 4 s without damage or when it drops under 10%. Writes `Dps` (damage in the last 5 s divided by 5) and `LastHitAt`.
- Counter dummy (`Counter = true`): while a player is within 30 studs, every 6 s (start to start) it sets `TelegraphAt = now + 1.2` and `TelegraphRadius = 10`; at that time every character within the radius takes 12 damage through `Combat.enemyHit(dummy, character, 12)` when the server system `Combat` exists, else `Humanoid:TakeDamage(12)`; the hit never takes a player below 25% of MaxHealth (damage is cut to fit, skipped if nothing is left). Dummy parts have no network owner. A player inside the circle at the windup and outside at the strike and still alive, or whose hit Combat reports as avoided, gets `TrainingYard.Dodged` (server to that player): `(kind: string)`, `"Dodge"` or `"Parry"`.
- Client: a billboard over each dummy (DPS, status chips from `Statuses`), damage numbers from its health drops, the red ground circle that fills until `TelegraphAt`, and a "Dodged!" or "Parried!" popup.
- Element props (`ElementSource`): brazier Pyro, water trough Hydro, lightning rod Electro. Their effect on fighters is Combat's job after the port; until then they are visual, and rods are struck during Storm.
- Gate: until omivie's Combat is ported, players have no attack, so only the counter dummy and the visuals work in normal play.

## Intro (client)

On every join (no saves yet, so no "seen it" flag): about 7 s. The camera falls from `IntroCamera` Step 1 into the open book at Step 2, a white page flash, then Step 3 shows the vista; one Narrator line types out; a Skip button ends it at once. Control returns to the player at the vista spawn.
