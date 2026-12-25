# Systems spec: story, discovery, map, bloodlines, sky islands, lighting

Server owns every number; clients send intent only. Saved data is one top-level key per system (PlayerData).
All remotes go through `src/shared/Net.luau`; every `Net.on` has a `check` (types, whole numbers, NaN, ranges) and a
`perSecond` rate limit. On any refusal nothing changes (no gold or item is lost or duplicated).

## ZoneDiscovery
- Server `ZoneDiscovery`: every 0.5 s, `ZoneDiscovery.zoneAt(WorldLayout.ZONES, rootPosition)` per living player.
- Saved key `ZoneDiscovery` = `{ found = { zoneId, ... } }` (ids sanitized against `WorldLayout.ZONES` on load).
- Player attributes (set by server): `Zone` (current id), `ZonesDiscovered` (comma-separated ids).
- Server -> client `ZoneDiscovery.Entered(zoneId: string, first: boolean)` when the zone changes.
- Client: banner (tween in 0.6 s, hold 2.5 s, out 0.8 s), "NEW LOCATION DISCOVERED" header when `first`, never two
  at once (a newer replaces the older). Chime: `Sounds` "ShardTake".

## WorldMap (client only)
- Opens with M (InputAction `ToggleMap`, also gamepad Select), the bottom-right Map button, or the client
  ProximityPrompt "Open map" added to every instance tagged `MapKiosk`. Closes with M, Escape / gamepad B
  (a sinking high-priority InputContext enabled only while open) or the Close button.
- Reads: player attributes `ZonesDiscovered`, `WaystonesUnlocked` (comma-separated, "Hub" always unlocked);
  workspace attributes `GolemPos` (Vector3 or Vector2, x/z used) and `GolemAlive` (icon hidden unless true).
- Zones named only once discovered; undiscovered are dimmed. POIs show only inside discovered zones.
  Mini-bosses are never drawn.
- Clicking an unlocked waystone asks to confirm, then `Net.fireServer("Waystones.Travel", id, true)`; the
  Waystones server system validates it as before.
- Pan: drag. Zoom: wheel (about the cursor), pinch (`TouchPinch`). Gamepad pan is not implemented.

## MiniBossHeartbeat (client only)
- Reads models tagged `MiniBoss` with attribute `Alive == true` and a `PrimaryPart`. Starts at 300 studs, strongest at
  50. BPM 50..140. Edge vignette pulses on each beat. The boss beat stops when none are near or the player is dead.
- Also beats, faintly and without the vignette, for the player's own injuries (`Limbs.heartbeat`, `docs/MVP-SPEC.md`
  "Limb injuries"); the stronger of the two sets the pace and volume.
- No heartbeat sample exists in `Sounds.IDS`, so the looping "Rumble" asset (pitched down, volume pulsed lub-dub)
  stands in. Replace with a real heartbeat id when one is proven.

## Bloodline
- Six bloodlines in `src/shared/Bloodlines.luau`, each with a rarity, a weight and a small passive (at most a few percent
  run speed and a little max health). First-roll chances: Common 48%, Rare 28%, Epic 14%, Legendary 8%, Mythic 2%.
- Every save has `START_SPINS` (1) free roll; after that a roll costs `Bloodlines.REROLL_COST` (300) gold. No cooldown, no
  pity, no Robux. If gold or spins are ever sold for Robux, gate rolls with PolicyService first.
- A roll never repeats the current line; the other weights are scaled up to 100% and the menu shows those numbers.
- Epic or better (`GUARD_RANK`) locks itself. A locked line cannot be rolled; only the tome menu locks and unlocks.
- Rolled in the tome menu (docs/MVP-SPEC.md "Tome menu") or at a part tagged `BloodlineShrine` (prompt "Reroll
  bloodline", hold 1.5 s; save loaded, live character, within 24 studs, 1 s use gap).
- Saved key `Bloodline` = `{ id, at = os.time() of the last roll, spins, locked }`. Player attributes `BloodlineSpins`,
  `BloodlineLocked` and `Bloodline` (nil = loading, `""` = loaded without one).
- Client -> server `Bloodline.Roll(seenId, payGold)` (2/s; dropped unless `seenId` is the current line) and
  `Bloodline.Lock(locked)` (4/s). Server -> client `Bloodline.Revealed(id, isNew)` and
  `Bloodline.Refused("gold" | "locked")`.
- Max health is applied by `Bloodline`, run speed by `HubSafeZone`.

## StoryQuest
- Saved key `StoryQuest` = `{ step = 1..8, unlocks = { WindSlash = true, Mount = true } }` (8 = finished).
- Player attributes: `StoryStep`, `StoryHits`, `WindSlash`, `MountUnlocked`.
- Steps (gold from `src/shared/StoryQuest.luau`, paid with `Inventory.addGold`; step is advanced before gold is paid):
  1. Get a bloodline (completes on the first `Bloodline` roll, or at load if one exists).
  2. Wind Shrine prompt "Learn Wind Slash" (tag `WindShrine`, within 20 studs): sets flag `WindSlash`.
  3. Hit a training dummy 3 times.
  4. Mount Stable prompt "Claim the rune stag" (tag `MountStable`, within 20 studs of the part and 50 studs
     (flat) of `HubLayout.STORY[4]`): sets flag `Mount`. Every other player sees the `Mount` system's "Stable"
     prompt on the same part instead.
  5. Own the timber, 6. own the iron ore that the first tool upgrade costs (`GatheringConfig.TIERS[2].cost`).
  7. Raise the pickaxe or the axe above Worn at the forge. This also finishes 5 and 6 if they are open.
     Steps 5 to 7 are checked on load and on `Inventory.onChanged`; `StoryHits` holds the count shown.
- Server -> client `StoryQuest.Done(step, gold)`.
- **Step 3 hit detection.** `TrainingYard` exposes no hit hook and names no attacker. It sets the attribute
  `LastHitAt` on the dummy Model (tag `TrainingDummy`) each time the Humanoid health drops. StoryQuest listens to
  `GetAttributeChangedSignal("LastHitAt")` on every `TrainingDummy`, credits the nearest living player within
  40 studs of the dummy, and counts at most one hit per 0.4 s per player. A player far away cannot score; the
  nearest-player attribution is the known limit (two players side by side: the nearer one is credited).
- Client: tracker top-left in the TopbarSafeInsets area (title, hint, hit counter) and a GuidingLight (drifting
  motes + a faint pillar at the current `HubLayout.STORY[step]` point; hides within 14 studs).
- Steps 1 to 4 finish well under 3 minutes: their points are inside the hub. Steps 5 and 6 lead 700 studs north to four
  trees and the iron veins of Whisperdeep Cave beside them, step 7 back to the forge.

## PlayerIsland
- Same-server private sky islands. Slot `i` origin from `IslandCatalog.slotOrigin(i)`: Y 4000, 1000-stud
  spacing, 28 slots, inside `WorldLayout.HALF`, away from the World Tree. Built on join in
  `Workspace.PlayerIslands.<UserId>`: stone body, grass top, rim, return portal (prompt "Return to Aevrathos"),
  landing. Torn down when the owner leaves; anyone still on it is sent to the hub. Player attribute `IslandOrigin`
  (Vector3) is set for the owner.
- Saved key `PlayerIsland` = `{ pieces = { {id, x, z, level, rot}, ... }, shop = { {item=, price=, amount=}, ... } }` (shop rows are keyed; changing that shape drops escrowed stock).
  Rows are re-validated (catalog id, grid, occupancy, support, 300 limit, one counter) on every rebuild.
- Piece model attributes (replicated): `IslandPiece`, `Owner` (UserId), `Id`, `X`, `Z`, `Level`, `Slot`.
- Remotes (all server-checked; "near" = alive character in range):
  - `PlayerIsland.Menu(list)` server -> client, opened by the prompt on tag `IslandPortal` (within 30 studs). The prompt
    sits on an attachment 4 studs above the portal's foot (a prompt shows only while its parent is on screen). Players
    sent back to the hub land 14 studs out of the portal face that looks toward the hub centre, on the ground below.
    `list` = `{ {userId, displayName, isMine}, ... }`.
  - `PlayerIsland.Visit(userId)`: needs a live island, the caller near the hub portal (60 studs), 2 s teleport gap; streams
    the area (`RequestStreamAroundAsync`) then `PivotTo`. 2/s.
  - `PlayerIsland.Archipelago()` (2026-12-16): the menu's first button, "Sky Archipelago", shown to everyone. Needs the
    caller near the hub portal (60 studs) and the 2 s teleport gap; lands 18 studs out along the LookVector of the
    `SkyGate` part, on the floor a raycast finds, 3.5 up (refused when there is no `SkyGate`). 2/s. The `SkyGate` part
    gets a prompt "Return to Aevrathos" (used within 30 studs) that sends the player to the hub landing. `WorldSky`
    builds the part in front of the portal arch on the central island, and a stone book-bridge (two ramps at about
    15 degrees and a landing) from there up to the north island, the only one without a bridge.
  - `PlayerIsland.Place(id, x, z, level, rot)`: own island only (caller within 90 studs of own origin), `IslandCatalog.valid`,
    free cells, a floor/stand piece under every cell above level 0, <= 300 pieces, one shop counter, then
    `Inventory.spendGold(cost)` (refunded if the build errors). 10/s.
  - `PlayerIsland.Remove(x, z, level, slot)`: own island only; refuses if a piece sits on top or (shop counter) the stock
    cannot be returned; refunds 50% via `addGold`. 10/s.
  - `PlayerIsland.Result(ok, text)` server -> client.
- Shop (counter piece `ShopCounter`; prompt "Browse shop" within 12 studs; actions within 24 studs of the counter):
  - `PlayerIsland.Shop(ownerId)` refresh view, 4/s. `PlayerIsland.ShopView(ownerId, rows)` server -> client, rows
    `{ {item, price, amount} }`.
  - `PlayerIsland.ShopList(item, price, amount)` owner only: item in `Items`, whole price 1..100000, amount 1..999, max
    6 listings (same item + price merges, max 999). Stock is escrowed out of the inventory with `Inventory.remove`
    before it is listed. 3/s.
  - `PlayerIsland.ShopUnlist(index)` owner only: stock goes back with `Inventory.add` (refused if the stack is full).
  - `PlayerIsland.ShopBuy(ownerId, index, amount, item, price)`: the row at `index` must still hold that item at that price (else a fresh view is sent), buyer must not be the owner, owner present, buyer near the counter,
    stock and gold sufficient. Order: `add` item to buyer, `spendGold` buyer, `addGold` owner (each failure undoes
    the earlier steps), then stock is decremented. 3/s.
  - Stock left in a shop with no counter (after a rebuild) is returned to the owner; rows that do not fit stay.
- NPC customers: while the owner is in the server, every 240 s (+-30%) one Food or Potion listing sells one unit at
  `min(listed price, floor(Items sell * 1.5))`, max 12 sales per hour per island; the owner is paid with `addGold`.
  A small figure walks to the counter (visual only).
- Client build mode (button / key B on your own island): 4-stud grid ghost, Rotate (R), level -/+, Place (click or
  button), Remove toggle. Touch: tap moves the ghost, Place commits. Menu and shop windows are built from `Theme`.

## LightingSetup
- Server: sets latitude and environment scales and creates any missing `Sky`, `Atmosphere`, `BloomEffect`,
  `SunRaysEffect` ("SunRays") and `ColorCorrectionEffect` ("Grade") with golden-hour values. It does not drive the
  clock: `Ambience` (client) keeps updating Lighting from WorldClock, so the day/night cycle is not frozen.
- Client: listens to the existing `Starfall.Fall` remote and adds a few thin neon shooting-star streaks.
