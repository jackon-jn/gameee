# Aevrathos: full pass, W1 to W9

Draft. Every missing number is marked `PENDING:`.

- Integration branch: `feat/aevrathos-full-complete`, head e5f30693 (#318). Draft PR #306 (integration to `main`) is open for the owner.
- Checks at that head: 116/116 specs, contract 147 remotes / 25 save keys. PENDING: final run of all five checks on the final head.
- The place was not published. Nothing from this branch was synced into Gameeee. Nothing was force-pushed.

Proof classes: **PLAYED** (normal play in Studio), **HARNESS** (staged or simulated), **READ** (code read only), **NOT CHECKED**. Most Studio results come from builder sessions; the lead did not rerun them.

## 1. Finished work

"Open" means not merged, so it is not in the integration branch. #308, #312 and #316 are merged into the villages branch (#247), not into integration. Merged PRs not tied to one item: #202, #204, #206.

### W1: Admin

| Item | Built | PR | Proof |
|---|---|---|---|
| Admin list, server check on every command | Two ids; 23 valid commands work, 115 invalid ones do nothing, others get no reply | #211 | HARNESS (2 test clients) |
| `WeaponLab.Pick` closed | Admin only, not deleted; also `DevTools.Clock` and `.Weapon` | #207 | HARNESS |
| Panel, goto (37 places), fly, noclip, speed | Works on PC and phone size; buttons at least 44 px | #211, #279, #283, #284 | PLAYED (one client; 3 of 6 tabs seen by eye) |
| Give weapon, item, gold; force weather, time, boss | Admin commands; forced hour, weather, eclipse | #211, #205 | HARNESS |
| Blink folded in | Not in the integration branch | #208 (open, omivie) | NOT CHECKED |

Not checked: the two real admin ids on a live server.

### W2: Audio

| Item | Built | PR | Proof |
|---|---|---|---|
| 286 unclear sounds (229 are footsteps) | The other 57 (286 minus 229) replaced and merged; credits updated. The 229 footsteps are ready in #220, **not merged** | #209, #217; #220 (open, omivie) | HARNESS (ids load) |
| Buses, cross-fade, underwater filter | `AudioMix.BUSES`; capital bell; music 60 % in storm and eclipse | #209, #299 | HARNESS (window before #299; #299 itself NOT CHECKED) |
| Drizzle, windmill, blizzard | New ids; drizzle replaced again | #299, #303, #314 | HARNESS (ids load) |
| Second candidates (footsteps, sword, hit) | In the listening script | #217 | NOT CHECKED |
| One-click listening script | In the body of #217 | #217 | NOT CHECKED |
| Footsteps; weapon-pack sounds (159 ids, every id loads) | Separate PRs | #220, #307 (open, omivie) | NOT CHECKED |
| Bell and windmill loops | One bell, one windmill | #247 (open) | NOT CHECKED |

Nobody has heard any sound. All volumes are computed. The weapon packs from #193 brought sounds with no licence text; #307 replaces them.

### W3 and W9: Sky, weather, quality

| Item | Built | PR | Proof |
|---|---|---|---|
| Same weather on all servers | Unix time, about 38 %, never twice in a row; eclipse every 90 to 120 min; one time of day for all | #216, #259 | NOT CHECKED |
| Cloud sets (golden, night, storm) | Structure only, empty | #297 | NOT CHECKED |
| Night and rain readability | Night floor; eclipse ground colour | #269, #271; #290 (open into the villages branch) | READ |
| Surf, dash, zipline, fall damage | Dash landing safe | #246, #252 | HARNESS (dash landing) |
| Zipline or ragdoll blocks dash | Refused | #297 | READ |
| Low / Balanced / High, PC and phone | Saved per device kind; the grass switch of #264 has no effect (game scripts cannot write `Terrain.Decoration`). A blade-free terrain slot is coming: hill 928k to 603k on Low | #223, #226, #210, #264 | NOT CHECKED |
| Far trees hidden on Low (and Balanced on touch) | Gone at 500 studs; hill 899k to 742k | #317 | HARNESS (test window, Low set by attribute) |
| Surf sword over long grass | Rides 1.2 studs higher | #318 | NOT CHECKED |
| Far players skip pose math | 0.108 to 0.069 ms per player (Ultra) | #260 | HARNESS (2 clients, Performance range only) |
| Sleeping bosses | Golem 4 steps/s; others poll every 0.5 s | #266 | HARNESS (saving at normal server speed not measured) |
| Far Book Tower outline | Draft | #305 (open) | READ |

### W4: UI

| Item | Built | PR | Proof |
|---|---|---|---|
| Fonts, sizes, icons, gold, outlines | Cut; see section 2 | #204 and later | READ (scripted recount) |
| Title, creation, minimap, dialogue at phone size | Pass at 667x375 | several | HARNESS (device simulator) |
| HUD hiding, map and NPC pins | One hider; new pins and markers | #215, #281 | #215 HARNESS; #281 NOT CHECKED |
| Book and ranking tabs | Old lines dropped | #285 | NOT CHECKED |
| Menu title, bag lock, minimap pictures, prices by name, "Rain" wording, T everywhere, boss page | Built | #212, #222, #227, #233, #275, #256, #268 | NOT CHECKED (per item) |
| Held paper on top, fewer gold lines, overlaps | Fixed | #293, #298 and later fixes | READ |
| Banner over minimap caption at 872x547 | Fixed | #310 | HARNESS (spec, 6 sizes) |
| Camera and prompt fixes, shared card flag | Fixed | #313 | READ |

### W5: Arrival and capital

| Item | Built | PR | Proof |
|---|---|---|---|
| First arrival on the west hill | Camera from the title book into play | #203, #247 (open) | PLAYED (with the older tilt); final tilt HARNESS |
| Three-layer view | Grass, bridge, wall and gate; tower top not in frame | #247 (open) | HARNESS (art review of pictures: pass) |
| Surf line moved north of the lake | 615 samples, no water or solid | #247 (open) | HARNESS |
| Arrival walk production | 321 to 1,019 parts | #312 (merged into the villages branch) | NOT CHECKED (Blender pictures only) |
| Capital district | Lights, sound points, paving | #249 (open) | READ |
| MeshPart placeholder table | Table and villages table | #214, #213, #247 (open) | NOT CHECKED |

### W6: Four villages

| Item | Built | PR | Proof |
|---|---|---|---|
| Pinehollow, Ashford, Millbrook | Built; art review pass | #247 (open) | HARNESS |
| Riverbend | Art review fail (dry pond); later fix not built | #247 (open) | READ (fix) |
| Village production and finishes | Details and lights | #308, #312, #316 (merged into the villages branch), #247 | NOT CHECKED (estimates) |
| Walk tests | 10/12, 11/12, 10/12, 11/13 points | #247 (open) | HARNESS |

### W7: NPCs

| Item | Built | PR | Proof |
|---|---|---|---|
| Speech per people, keepers, meeting spots | Built | #229, #233, #234, #236, #237, #240, #242, #245 | NOT CHECKED (per item) |
| Arrest, unpaid fine as debt, prices by standing | Works on a new save; state set by test | #231 and others | HARNESS |
| Daily routine of 10 townspeople | Door, work, plaza, indoors | #300 | HARNESS (2 clients) |
| Debt paid in parts | One line with the full sum | #309 | NOT CHECKED |
| Server review fixes (IntroDone, keepers, error guards) | Fixed | #311 | READ |

Not checked: walled-in guard, reset or rejoin while kneeling, the four peoples side by side.

### W8: Bosses, events, story

| Item | Built | PR | Proof |
|---|---|---|---|
| Pay by real contribution | 2 % damage, mend or relight | #239, #268, #244, #254, #257, #263 | HARNESS |
| Events chosen by story and book | Rally after 3 to 8 min, then 10 to 20 | #301 and story PRs | HARNESS |
| Bosses reach slopes | Real map: 14 hits in 45 s | #283 | HARNESS |
| Sea monsters pay by ledger | Fighter paid, surface hits not | #301 | HARNESS (2 clients) |
| Loop: bounty, rally, record, ranking | Hunts and ranking tab | #230, #232, #250, #255, #266, #274, #277, #278, #280, #287, #292 | HARNESS |
| Sea colour, chapter 6 (`seal:cyber`) | Built | #274, #298 | HARNESS (teleport) |
| Exploration save, map bounds before Islands | Spec bounds fixed | #298 | NOT CHECKED |
| New save fields | One step, 5 to 6 | #272 | NOT CHECKED |
| Night-hunter hint on the Town Bulletin | Mirefang, southern marsh | #318 | NOT CHECKED |
| Sea, fishing rating, mining | Server rating, eclipse fish | #228, #270 | #228 HARNESS; #270 eclipse fish NOT CHECKED |
| Sandstone plateau with the chapter 6 place | Opens in Week 1 through this PR | #243, #261 (open) | HARNESS (old head); latest changes NOT CHECKED. Art review: fail (palms missing) |

## 2. Test numbers

### Admin block (2 test clients, local copy; a harness, not a cold join)

| Test | Result |
|---|---|
| Not on the list: 23 valid and 115 invalid commands, old remotes, forged attributes | 0 replies, 0 of 158 watched values changed |
| 200 calls in 1.7 s | mean frame 16.8 ms, worst 43 ms (idle 16.7 / 19) |
| On the list | 23 of 23 worked, 0 of 115 invalid ran |
| Removed from the list while flying | fly, noclip, speed off within 1.5 s |

### Triangles, FPS, memory

Before (`main`, full map copy, PC 1128x548, 16.5 h, clear). The three quality tiers differed by under 5 %.

| Point | Triangles | Draws | FPS | Memory |
|---|---|---|---|---|
| hill | about 1,257.6k | 932 | 54-55 | 3,657 MB |
| plaza | about 767k | PENDING: draws | PENDING: FPS | PENDING: memory |
| street | 454-478k | PENDING: draws | PENDING: FPS | PENDING: memory |
| west meadow | about 585k | PENDING: draws | PENDING: FPS | PENDING: memory |
| Noctis road | 497-508k | PENDING: draws | PENDING: FPS | PENDING: memory |

After (first build of the rebuilt map, older rules; Performance, 20 s still). Camera points differ a little from "before". Grass was switched off through the test tool, which a game script cannot do, so every number here is too good.

| Point | Triangles | Draws | FPS | Memory |
|---|---|---|---|---|
| hill (first build, older rules) | 748,747 | 721 | PENDING: FPS | PENDING: memory |
| hill (next map build) | PENDING: triangles | PENDING: draws | PENDING: FPS | PENDING: memory |
| gate street | 180,255 | 357 | PENDING: FPS | PENDING: memory |
| square | 633,601 | 710 | PENDING: FPS | PENDING: memory |
| Ashford east | 129,255 | 279 | PENDING: FPS | PENDING: memory |
| west meadow | PENDING: triangles | PENDING: draws | PENDING: FPS | PENDING: memory |
| Noctis road | PENDING: triangles | PENDING: draws | PENDING: FPS | PENDING: memory |

- PENDING: Low, Balanced and High on PC, after.
- PENDING: Low, Balanced and High on phone, after.
- Phone target: 500,000 triangles. The hill is over it. Caps per folder compute to 467,990 at the hill. PENDING: measured hill with the caps.
- No house is removed: lighter house meshes would need an upload.
- A deeper cut gained nothing (hill 773,486 to 784,267, another build): 2,922 choppable trees must stay, and some rules matched nothing. New rules are computed only (107/107 terrace walls, 194/194 fences, 42/94 road lanterns).

### UI recount (same tool, `main` 53c2e35 and 2677d4d6)

| Measure | Before | After |
|---|---|---|
| Text sizes | 16 | 7 values: 5 steps (12/14/16/20/26), one 48 billboard mark, computed |
| Font families | 5 | 4 |
| Places with text | 230 | 248 |
| Icon names / pictures | 91 / 76 | 77 / 71 |
| Pictures with two names | 10 (25 places) | 6 (12 places) |
| Gold lines (places) | 58 | 29 |
| Black outlines | 20 | 2 (both in omivie's files) |
| Fixed-size buttons under 44 px | 0 | 0 |

## 3. Pictures

All under `C:\dev\gameee-testplace\shots\`.

| Folder or file | Shows |
|---|---|
| `p1-sky\v4` | golden hill, eclipse hill |
| `p1-ui\sheet-1` to `sheet-4` | UI screens |
| `p1-surf\sword-ride-west-hill.jpg` | sword surf |
| `p1-capital` (`window3`, `window4`, `window5\table.md`) | capital and villages |
| `plateau\window3\table.md` | plateau |
| `p1-npc\riverbend-noon.jpg`, `p1-npc\riverbend-keeper-buy.jpg` | NPCs |
| `p1-story\` | ranks, tablets, hunts, tracks, sea |

PENDING: final pictures (5 moods, hill and street, PC and 844x390). PENDING: final UI capture and sky/night run.

## 4. Owner checklist (most important first)

1. **Save live work before any sync.** 37 live scripts are in no GitHub commit (19 only in never-pushed local commits, 18 nowhere). A sync would roll them back. List: `C:\dev\references\phase1-prompts\LIVE-SYNC.md`, part 1.
2. **The live place still runs the old admin and blink code.** The fixes arrive only with a sync (blink also needs #208). Do this soon after item 1.
3. **Listen to the sounds:** open #217, "Listening script". Include drizzle (quiet), blizzard, windmill, storm and eclipse music.
4. **omivie's PRs** (agree together; all open, separate):

| PR | Files | Note |
|---|---|---|
| #208 | Blink client and server, MVP-SPEC | blink server check |
| #220 | step sounds, movement animation, CREDITS | footsteps |
| #224 | SparringBot, MVP-SPEC | until merged, anybody can stop a sparring fight |
| #225 | MapFog | |
| #248 | `Abilities/Map.luau` | |
| #251 | death screen, MVP-SPEC, CREDITS | |
| #307 | CREDITS, FireballFx kit, weapon-pack sounds | licences |

Also tell omivie: PRs of this pass changed their files (settings #226 and #210, WeaponLab #207, Pvp, FallDamage, PvpNotice in #202 and #203, CharacterAnims #260). For omivie, not changed: lab weapon buttons still show to everybody, old `DevTools` calls, raw remotes in `Fireball.client`, gold lines, two screens not hidden by the HUD hider, a camera move without a type check in `FireballFx/Feel.luau`.

5. **Merge the open PRs** you want: #243, #247 (with #290), #249, #261, #305. Then compare the live place again (PENDING: live compare after #247, #243 and #249).
6. **Release steps:** run the world scripts in order (`LIVE-SYNC.md`, part 2; the full order has not been run in one go). Delete old live scripts by hand (part 1a). Then **restart all servers**: the save step 5 to 6 (#272) makes old servers reject new saves.
7. **Uploads:** cloud sets in `C:\dev\references\uploads\clouds\<golden|night|storm>\dome_1..8.png`, ids in order into `CloudAtmosphereConfig.TEXTURES.sets.<name>[1..8]`.
8. **Settings switch:** EditableMesh / EditableImage access (Experience Settings, Security).
9. **Decisions waiting:** `CLAUDE.md` line 24 (needs a yes, not edited); draft #306.
10. **Lessons PRs** in `jackon-jn/roblox`: #247, #248, #249, merge in this order.
11. PENDING: final two-client probe (14 steps). PENDING: player persona runs.

## 5. [BLOCKED]

| Item | Reason |
|---|---|
| Uploads (cloud sets, meshes, icons) | No go-ahead for uploads; code falls back to what exists |
| Hearing the sounds | Nobody in this run can hear audio |
| Zipline refusal while surfing | Both ziplines stand where the board is off; code read, not played |
| Gamepad | Simulated keys do not reach InputActions; needs a real pad |
| Frame cost with four busy villages | Needs more clients than this PC holds |

## 6. Decisions taken without asking

| Decision | Reason |
|---|---|
| Merges go to integration only | One PR to `main` stays for the owner |
| Old dev remotes locked, not deleted | Frozen files of #193 still call them |
| Blink left as it is | Changes with #208 and a sync |
| Weather and clock from unix time | Same on every server; a new player sees golden sky for the first minute while the chip shows the real time |
| Snow in the hot area shows as rain | The area is hot |
| Grass length is a place setting | A game script's write has no effect in Play |
| One save step 5 to 6 for all new fields | Old servers refuse instead of dropping fields |
| A locked item can still be crafted, eaten or worn | The lock only stops losing it by drop or listing |
| Fishing rating computed on the server | No reason recorded |
| Boss pay needs 2 %, mend or relight | Reward by real contribution |
| 22 waystones stay; village buildings moved | Keep the coordinates |
| Capital windmill dropped | Millbrook's is the biggest |
| One set of sound buses | No second fader tree |
| Only the starter can change a sparring fight | No reason recorded |
| Far players skip only joint math | Saves about 0.04 ms per player per frame |
| Plateau has its own material slot | Shared sand and sandstone stay |
| Bag repair uses the standing price | So Wanted is refused |
| Crosshair not re-shown after respawn unless shift lock | No reason recorded |
| Dialogue text one step bigger on tall screens | 16 px is small on 1080p |
| Arrival camera in two beats, tilt fixed at 26 degrees | One angle cannot show both; computed tilt showed only sky |
| Global grass colour stays; arrival ground has its own slot | Other areas use the global colour |
| Cathedral ruins behind Riverbend stay | A named discovery |
| Hunter may swap a hunt; cap counts paid hand-ins | A failed rally should not cost a turn |
| Sea mood 0.25 on the shore, 1 out at sea | Same as the south coast |
| No rematch marker at boss doors | Not in the checklist |
| Cyber ore left for Week 2 | No reason recorded |

## 7. Leftovers

- Checklist audit (15 gaps): 2 to 12 and 15 fixed (part of 11 only in #247). Report only: 1 (lab buttons), 13 (raw remotes), 14 (`PlayerIsland.Shop` has no caller).
- Look: grey village paving, plain capital wall with no lit windows, Riverbend water, orange patches at Ashford, flat Pinehollow crowns, two flat crags at sea. Some have later fixes not seen.
- Art review asks: two wall variants, bridge end posts, three tree styles, stalls, lit windows, sea wedges at EastLookout.
- Night at 3.9 h: the lake is a black hole and the hill is very dark.
- Two pale spikes in the sky at the East Lookout; cause unknown.
- CinderScar's two spikes are a safe spot for players; the boss stays home and heals.
- A warden can be drawn by a player out of reach above it. A boss keeps group health until the next hit.
- Suggestion: move warden homes to flat ground (Thornmaw -1150, -900; Ashen Warden 50, -1900).
- Long walks back after death (up to about 1,300 studs to Thornmaw and golem).
- Cost of the 0.2 s water check near players is not measured.
- A cast while running may rate differently on server and client. A player can avoid drowning by not reporting the intro done (no gain over others).
- A player put on the admin list later keeps the old ranking row.
- `tools/world` shows about 50 luau-lsp messages; the checks cover `src/` only.
- `docs/anims/soulsword.md` describes old sounds. `PixelArt.draw` has no caller after #251.
- The local `meadow` branch (#185) is not merged; its unsaved files were not touched.
