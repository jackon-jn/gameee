# Aevrathos: full pass, W1 to W9

Draft. Every missing number is marked `PENDING:`. The numbers below are the state before the anime pass (Phase 2).

- Integration branch: `feat/aevrathos-full-complete`, head af18cac0. Draft PR #306 (integration to `main`) is open for the owner.
- Checks at that head: all five pass (117/117 specs, contract 147 remotes / 25 save keys), CI green. `main` has nothing the branch lacks (checked 27 Dec). PENDING: final head, and the run of all five checks on it.
- The place was not published. Nothing from this branch was synced into Gameeee. Nothing was force-pushed.

Proof classes: **PLAYED** (normal play in Studio), **HARNESS** (staged or simulated), **READ** (code read only), **NOT CHECKED**. Most Studio results come from builder sessions; the lead did not rerun them.

## 1. Finished work

"Open" means not merged, so it is not in the integration branch. #308, #312 and #316 came in through the villages branch (#247). Merged PRs not tied to one item: #202, #204, #206, #321.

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
| 286 unclear sounds (229 are footsteps) | The other 57 (286 minus 229) replaced and merged; credits updated. The 229 footstep replacements exist only in the unmerged #220 | #209, #217; #220 (open, omivie) | HARNESS (ids load) |
| Buses, cross-fade, underwater filter | `AudioMix.BUSES`; capital bell; music 60 % in storm and eclipse | #209, #299 | HARNESS (window before #299; #299 itself NOT CHECKED) |
| Drizzle, windmill, blizzard | New ids; drizzle replaced again | #299, #303, #314 | HARNESS (ids load) |
| Second candidates (footsteps, sword, hit) | In the listening script `tools/audio/listen.luau` | #217 | NOT CHECKED |
| One-click listening script | The file `tools/audio/listen.luau`, 43 categories | #217 | NOT CHECKED |
| Footsteps; weapon-pack sounds (159 ids, every id loads) | Separate PRs | #220, #307 (open, omivie) | NOT CHECKED |
| Bell and windmill loops | One bell, one windmill | #247 | NOT CHECKED |

Nobody has heard any sound. All volumes are computed. The weapon packs from #193 brought sounds with no licence text; #307 replaces them.

### W3 and W9: Sky, weather, quality

| Item | Built | PR | Proof |
|---|---|---|---|
| Same weather on all servers | Unix time, about 38 %, never twice in a row; eclipse every 90 to 120 min; one time of day for all | #216, #259 | NOT CHECKED |
| Cloud sets (golden, night, storm) | Structure only, empty | #297 | NOT CHECKED |
| Night and rain readability | Night floor, eclipse ground colour, a blue floor from dusk to dawn, a blue rainy dusk in the lantern towns | #269, #271, #290, #319, #322 | #322 HARNESS (hill at 0 h); #319 NOT CHECKED; others READ |
| Dusk and Noctis nights | Dusk floor from 18.1 to 19.5 h (ambient 150,160,188, exposure 0.60; before 100,114,150 and 0.30). Noctis at 0 h 170,160,235 and 1.10 (before 100,114,150 and about 0.45, computed) | #328 | HARNESS (PC, cold join on a branch build, weather Clear) |
| Surf, dash, zipline, fall damage | Dash landing safe | #246, #252 | HARNESS (dash landing) |
| Zipline or ragdoll blocks dash | Refused | #297 | READ |
| Low / Balanced / High, PC and phone | Saved per device kind. A game script cannot switch `Terrain.Decoration` (the write is refused in Play, so #264 had no effect); #320 moves the grass terrain slots to LeafyGrass on Low and on touch Balanced: arrival hill 928k to 603k triangles (PC, Performance, dusk, without #317; no phone) | #223, #226, #210, #264, #320 | #320 HARNESS; others NOT CHECKED |
| Far trees hidden on Low (and Balanced on touch) | Gone at 500 studs; hill 899k to 742k | #317 | HARNESS (test window, Low set by attribute) |
| Surf sword over long grass | Rides 1.2 studs higher | #318 | NOT CHECKED |
| Far players skip pose math | 0.108 to 0.069 ms per player (Ultra) | #260 | HARNESS (2 clients, Performance range only) |
| Sleeping bosses | Golem 4 steps/s; others poll every 0.5 s | #266 | HARNESS (saving at normal server speed not measured) |
| Far World Tree copy | Tapered trunk and three-lobe crowns in place of stacked boxes; the real tree's crowns no longer burn white at noon; three-frame crowns change with the light again; crowns up close keep their own material and colour (#336). Left: the real tree's front crowns merge into one bright mass at 13 h, the copy turns mauve-brown at 16 h. It failed the first art gate as #324 left it | #324, #332, #333, #336 | #332 HARNESS (builders' test copy, PC; no phone); #333 and #336 NOT CHECKED (not run in Studio). Pictures from before #332: `p1-capital\polish\f_worldtree_*.jpg` |
| Far Book Tower outline | One tapered outline in the sky's haze. At dusk its top is still a flat gold block | #305 | HARNESS (PC, pictures) |
| Eclipse repaint skips a grass slot an older map lacks | No error on each eclipse step | #326 | NOT CHECKED (the five checks only) |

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
| First arrival on the west hill | Camera from the title book into play | #203, #247 | PLAYED (with the older tilt); final tilt HARNESS |
| Fifth independent review of the late merges (2 important, 5 minor, 4 notes) | Ten points fixed: the first arrival always ends, its camera follows a moved player, a held key ends the shot, no plateau sound on sky islands, eclipse track and oasis bank over the plateau, spec and text. The eleventh, a ground step at the plateau's edge, belongs to #327 | #329 | READ (not run in Studio) |
| Sixth independent review (0 important, 7 minor, 3 nits; code read only) | All ten fixed | #333, #331 | READ (lead read both diffs; not run in Studio) |
| Seventh independent review (1 important, 2 minor, 5 nits; code read only) | The important one: World Tree crowns kept their far colour up close. Also a safer landing for an invited friend, plant recolour only in our own areas, texts. Seven of eight fixed; left: a new crown leaf can keep its raw colour for up to 3 s | #336, #337 | READ (not run in Studio) |
| Eighth independent review, of #336 and #337 (0 important, 2 minor, 5 nits; code read only) | Both minor points are in the invited friend's landing: a part a player walks through, or water, counted as ground. Fixed, with the sealed-region case and the spec text. Left, three nits: the 3 s raw leaf colour above, and two in the listening script (a sound's length can show as 0.0 s for a moment, or not at all, when it is stopped within 1.5 s) | #338 | READ (not run in Studio; no second reader for #338) |
| Wet dusk and night, eclipse after dark, light shafts | Rain and storm at 18 h and 0 h: own floor light 145,155,180, exposure 0.60 (was nearly black). Eclipse after dark: floor 225,140,125, exposure 1. Soft light shafts, no hard-edged wedge | #332 | HARNESS (test copy, PC; one phone-size picture of the rainy hill, dim but readable) |
| Three-layer view | Grass, bridge, wall and gate; tower top not in frame | #247 | HARNESS (art review of pictures: pass) |
| Surf line moved north of the lake | 615 samples, no water or solid | #247 | HARNESS |
| Arrival walk production | 321 to 1,019 parts | #312 (through #247) | NOT CHECKED (Blender pictures only) |
| Capital district | Forge and tavern-door sounds (one bell only, on the clock tower: the second one was removed), wet paving, leaded windows | #249 | READ |
| Capital polish | Lanterns, gate ivy, stalls, hill plants | #327 | HARNESS (builder's window in a test copy; lead read the diff) |
| Plateau east end | Plateau rocks, East Lookout, the ground step at its edge (at x 3496/3504, z -676: 57.5 and 49.7 before, 57.5 and 53.6 after); then three sea stacks, dry tufts and stones at the oasis, one sandstone kerb. The stacks always stream (18 cheap meshes). The saved test map does not have the last version yet (the Plateau and HillPlants steps must run again) | #243, #327, #331 | #243 HARNESS (art review), #327 HARNESS; #331 NOT CHECKED (no picture: captures came out white) |
| Surf hint | No "Ride your sword" hint while on the stag | #330 | NOT CHECKED (not run in Studio) |
| MeshPart placeholder table | Table and villages table | #214, #213, #247 | NOT CHECKED |
| Invited first-timer | The body moves to the friend first, the arrival shot ends second. With a wall in between, no solid ground or a sealed region beside the friend, the player lands on the friend's own spot. A friend swimming in water deeper than 8 studs counts as in mid-air: no landing | #335, #336, #338 | NOT CHECKED (step 0b of the two-client probe tests it) |

### W6: Four villages

| Item | Built | PR | Proof |
|---|---|---|---|
| Pinehollow, Ashford, Millbrook | Built; art review pass | #247 | HARNESS |
| Riverbend | Dry pond fixed; art review pass on the later build | #316, #247 | HARNESS |
| Riverbend polish | Three house outlines, two of each. Pond level fixed (`Terrain:FillCylinder` fills to the brim: water stood at 44, now 42). A fall of streaks and foam, a lamp per deck. 697 parts, about 8,130 triangles. The middle of the pond is still hardly darker from above | #325 | HARNESS (small local place, not the full map) |
| Village production and finishes | Details and lights | #308, #312, #316 (through #247) | NOT CHECKED (estimates) |
| Walk tests | 10/12, 11/12, 10/12, 11/13 points | #247 | HARNESS |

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
| Sandstone plateau with the chapter 6 place | Opens in Week 1; palms added; its own day light; art review pass | #243, #261 | HARNESS (art review; #261's light: the builder's look on PC at 13 h) |

## 2. Test numbers

### Admin block (2 test clients, local copy; a harness, not a cold join)

| Test | Result |
|---|---|
| Not on the list: 23 valid and 115 invalid commands, old remotes, forged attributes | 0 replies, 0 of 158 watched values changed |
| 200 calls in 1.7 s | mean frame 16.8 ms, worst 43 ms (idle 16.7 / 19) |
| On the list | 23 of 23 worked, 0 of 115 invalid ran |
| Removed from the list while flying | fly, noclip, speed off within 1.5 s |

### Triangles, FPS, memory

Before (`main`, full map copy, PC 1128x548, render quality Level04, 16.5 h, clear; source: PR #201). Each cell is the range over the three quality tiers, which differed by about 5 % at most in triangles. FPS and memory are Studio's.

| Point | Triangles | Draws | FPS | Memory |
|---|---|---|---|---|
| hill | 1,257.6-1,257.8k | 932-936 | 36-55 (36 on Performance) | 3,657-3,658 MB |
| plaza | 766.0-775.1k | 680-684 | 54-60 | 3,680-3,682 MB |
| street | 453.8-477.5k | 452-477 | 47-58 | 3,688-3,690 MB |
| west meadow | 583.1-584.8k | 442-450 | 48 | 3,688 MB |
| Noctis road | 497.5-508.6k | 405-406 | 49-60 | 3,707-3,708 MB |

After the full map rebuild and #327 (fresh Play, 16.5 to 17.7 h, Clear, PC window). Studio's render quality level changes every triangle number, so each one names its level. Triangles / draw calls:

| Point | Low, Level08 | High, Level08 | Low, Level21 | High, Level21 |
|---|---|---|---|---|
| hill | 519k / 691 | 1,228k / 830 | 2,148k / 2,334 | 5,502k / 2,812 |
| square | 797k / 954 | 1,177k / 1,008 | 2,846k / 2,991 | 5,065k / 3,342 |
| gate street | 569k / 844 | 1,112k / 957 | 2,357k / 2,674 | 5,413k / 3,148 |
| Ashford east | 202k / 423 | 635k / 462 | 904k / 1,273 | 1,948k / 1,379 |

After, on build 6a263b0a at Level04, the same measuring script and window size as "Before" (PC, 1127x547, Clear, 16.6 to 17.1 h; the lookout at 18.4 h). Triangles / draws / FPS / memory in MB:

| Point | High | Balanced | Low |
|---|---|---|---|
| hill | 1,103k / 774 / 58 / 2,847 | 1,052k / 771 / 60 / 2,802 | 597k / 679 / 58 / 2,813 |
| plaza (square) | 677k / 676 / 56 / 2,917 | 673k / 684 / 54 / 2,958 | 607k / 663 / 40 / 2,964 |
| street | 584k / 410 / 36 / 2,987 | 585k / 415 / 46 / 2,985 | 256k / 396 / 47 / 2,776 |
| west meadow | 653k / 444 / 46 / 2,795 | 630k / 457 / 49 / 2,797 | 311k / 393 / 43 / 2,805 |
| Noctis road | 448k / 379 / 46 / 2,864 | 422k / 391 / 44 / 2,939 | 381k / 398 / 54 / 2,935 |
| Ashford east | 385k / 314 / 56 / 2,985 | 400k / 323 / 41 / 2,992 | 188k / 308 / 52 / 2,977 |
| gate street | 635k / 682 / 54 / 3,033 | 632k / 713 / 42 / 3,048 | 452k / 654 / 48 / 3,039 |
| plateau lookout | 267k / 479 / 52 / 3,064 | 267k / 467 / 59 / 3,058 | 183k / 463 / 50 / 3,069 |

- Against "Before", Low now draws 53 % fewer triangles on the hill, 21 % on the plaza, 44 % on the street, 47 % on the west meadow and 24 % on the Noctis road. High draws 12 % fewer on the hill and the plaza, but the street (+22 % and more) and the west meadow (+12 %) are heavier than before: the capital street and the meadow have more in them.
- FPS on this PC in Studio stays in the same 36 to 60 band as before. It moves by 10 to 15 between readings, so it proves no gain. Memory is about 0.7 to 0.9 GB lower, but it was read in another Studio session, so treat that as an indication.

- The finished plateau at Level04 (builder's measurement, triangles / draws): phone size 844x390 simulated on this PC, Low: East Lookout 196k / 473, eye height 172k / 444, oasis 145k / 311. PC, High, 1530x548: 363k / 513, 306k / 488, 274k / 394.
- Phone target: 500,000 triangles, judged on Low at Level08. **The hill (519k), the gate street (569k) and the square (797k) are over it**; Ashford east (202k) is under.
- Why: on the hill the largest parts are the houses (92k), the west district (70k) and the kit dressing (67k), measured before the last cuts at a level that was not written down. Houses were kept on purpose: lighter house meshes need an upload, and fewer houses would leave the capital bare. No split was measured for the square or the gate street.
- Lone oaks now fade out far away: hill Low 536k to 494k, 20 draws fewer (level not written down).
- Earlier numbers for this map (hill 538k, square 611k, gate 492k, Ashford 171k on Low) did not record the level and are replaced by this table. Compare the "Before" table only with the Level04 table.
- At Level01 (Studio had fallen to it after a crash) the town and the Book Tower are not drawn from the hill.
- Phone after (iPhone 14 simulated on this PC, 749x388, touch on, Level04, build 6a263b0a, triangles / draws): hill Low 379,638 / 493, Balanced 403,720 / 544; plaza Low 539,597 / 574, Balanced 617,969 / 679. **The plaza is over the 500,000 target on both.**
- NOT RUN: the other 12 of the 16 phone rows (High, and the street, west meadow and Noctis road). Studio used 7.6 GB with 0.6 GB left on this PC, so the run was stopped. A real phone was never measured.
- Single changes, measured before the rebuild on other camera points: hiding far trees 899k to 742k (#317); grass blades off 928k to 603k (#320).
- #323 (hide more small parts) was closed: it saved nothing (Low 552k with it, 553k without).
- The "Noctis road" point (-2100, 392) lies outside the Noctis region (centre (-3000, 300), radius 700), so its numbers and pictures do not show the Noctis mood.
- The pines that became one oak model (`tools/world/swap_pines.luau`) stay: fewer tree styles on the hill, not the cause of the Low number.
- Taken on the OLD map, so not evidence for the new one: the Studio check of #290, the first capital table (withdrawn), and the night readings at 18.4 h and 20 h.
- The rebuild's step 18 ends with a strict FAIL (188 marked props gone between marking and applying). By design: steps 16 and 17 clear the frontier watch and the old plateau folder.

### Art gate (finished world)

First verdict: 7 passed, 2 failed. Passed: arrival hill, gate street and square, Ashford (narrowly), Pinehollow, Millbrook, Riverbend, Noctis at 0 h. Failed: the plateau's east end (the East Lookout looks at nothing, the oasis bank ends in a hard jagged line, dark slabs in a flat sea) and the World Tree's far copy (flat disc crowns on a stepped trunk). Fixes are merged (#331, #332, #333).

Second verdict (22 pictures): the plateau (narrowly), the World Tree's far copy, rain at dusk and at night, the eclipse after dark and Ashford at eye level (narrowly) passed. A thunderstorm at midnight failed on mood: its sky was a pale grey, lighter than plain rain and than a clear night. #339 gives a night storm the rain's dark blue sky and less exposure. **Final run on build 6a263b0a: still a FAIL.** At midnight the storm is lighter than plain rain (`shots/final/g1-*.jpg`). It is being fixed again in the effects work (#349).

The tree, rain, storm and eclipse pictures of that round were taken before #333 and #336. Taken again on build 6a263b0a at Level04: the eclipse after dark is red but readable (pass); **the World Tree's crowns are not gold (fail)**: the far copy is a pale sand colour at 13 h and a dusty mauve at 17.6 h (`c7-*.jpg`); the storm failed as written above.

Not judged by the gate: golden light on the plateau (its sky is held at late afternoon by design), the dark slabs in the sea, phone performance, motion, sound.

### UI recount (same tool, `main` 53c2e35 and 2677d4d6; unchanged at 9b82ae7c; #338 after it changes no client file)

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

All under `C:\dev\gameee-testplace\shots\`. All folders in this table are **from before the final run**.

| Folder or file | Shows |
|---|---|
| `p1-sky\v4` | golden hill, eclipse hill |
| `final\sky\w4` | dusk and Noctis night (#328) |
| `p1-ui\sheet-1` to `sheet-4` | UI screens |
| `p1-surf\sword-ride-west-hill.jpg` | sword surf |
| `p1-capital` (`window3`, `window4`, `window5\table.md`) | capital and villages |
| `plateau\window3\table.md` | plateau |
| `p1-npc\riverbend-noon.jpg`, `p1-npc\riverbend-keeper-buy.jpg` | NPCs |
| `p1-story\` | ranks, tablets, hunts, tracks, sea |

Final pictures, build 6a263b0a, Level04, kept outside the repo in `C:\dev\gameee-testplace\shots\final\`:

- Five moods (clear noon, golden hour, rainy evening, night, eclipse) from the hill and the gate street, PC 1530x548 and phone 749x388: 20 files, `1-` to `5-hill|street-pc|844x390.jpg`. The HUD is readable in all of them and nothing is blown out. The rainy evening is the darkest and is still readable.
- UI at three phone sizes and on PC: 120 files in `ui\`, results in `ui\results.md`. Open failures from it: the temporary green "Weapons" test button covers the menu buttons on a phone, enemy health bars cover "Powers" (#248 removes it), the time chip runs past the right edge at 1280x720, and the zone banner, narrator and toasts can cover the hotbar at 872x547.
- Not run in that pass: the World Tree close up at the highest render level, and the lines of the sky list that needed a second Play session (memory).

## 4. Owner checklist (most important first)

1. **Save live work before any sync.** 36 live scripts are in no GitHub commit (18 only in never-pushed local commits, 18 nowhere). A sync would roll them back. List: `C:\dev\references\phase1-prompts\LIVE-SYNC.md`, part 1.
2. **The live place is behind on server checks**; the open remotes are listed for the owner privately. Sync soon after item 1.
3. **Listen to the sounds** with `tools/audio/listen.luau` (43 categories): open any place in Studio and stay in Edit mode; View > Command Bar; paste the whole file and press Enter; click a row to play it, click another to stop it; X removes everything. Include drizzle (quiet), blizzard, windmill, storm and eclipse music. Waystone hum and Snow wind have two candidates, not three (no third measured take fits). The footstep `*` marks are the picks of the unmerged [omivie] #220. The script is outside the luau-lsp check (`tools/` is not covered) and nobody has run or heard it yet.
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

5. **PRs:** #243, #247, #249, #261, #290, #305 and #324 to #338 are merged (#331 art-gate plateau fixes, #332 and #333 sky, #334 listening marks, #335 invite order, #336 and #337 seventh review, #338 eighth review). Still open: the [omivie] drafts #208, #220, #224, #225, #248, #251 and #307, which stay unmerged on purpose. Each of the seven merges cleanly into the branch alone (tried again at af18cac0). Merged one after another (tried at e963c36f), only #251 conflicts, in the text of `docs/CREDITS.md` and `docs/MVP-SPEC.md`: keep both sides. The other six together pass all five checks; they were not run in Studio together.

    **Issues:** merging #306 closes #197, #198, #199, #218, #219 and #238. #195 stays open until #208 removes the old Blink scripts, #196 until #220 replaces the footsteps.

    Live compare (integration 713754ac against the live copy): 3 scripts only in live, 195 new, 250 differ, 389 the same, 265 outside the Rojo folders. The counts are at 713754ac: #334 after it changes docs and tools only, #335 and #336 change one more server system (`Referral`), #336 also `Ambience/Skyline.luau` and the `HillPlants` world script.


6. **Release steps:** run the world scripts in order (`LIVE-SYNC.md`, part 2; the full order has not been run in one go). Delete old live scripts by hand (part 1a). Then **restart all servers**: the save step 5 to 6 (#272) makes old servers reject new saves. Running the capital street builder's "build" over the live district doubles every model: run the live builder's "revert" first (`LIVE-SYNC.md`, step 0b, not run).
7. **Uploads:** cloud sets in `C:\dev\references\uploads\clouds\<golden|night|storm>\dome_1..8.png`, ids in order into `CloudAtmosphereConfig.TEXTURES.sets.<name>[1..8]`.
8. **Settings switch:** EditableMesh / EditableImage access (Experience Settings, Security).
9. **Decisions waiting:** `CLAUDE.md` line 24 (needs a yes, not edited); draft #306.
10. **Lessons PRs** in `jackon-jn/roblox`: #247, #248, #249, #250, merge in this order, then one last lessons PR that is not opened yet.
11. Last two-client probe (27 Dec, build af18cac0): 11 passed, 0 failed, 14 not run, 0 script errors of the game. One server and two clients no longer fitted in this PC's 16 GB, on the full map (0.55 GB left) or on the small copy (1.08 GB left), so it ran with one client. Not run, because each needs a second player: the shared narrator line heard by the other player, shares of the golem and of the event boss, a hunt handed in together, the arrest seen by the other player, the same hour, weather and eclipse side by side, the far-player pose range, and a real friend's arrival. PENDING: player persona runs.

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
| Grass blades are removed by moving the grass terrain slots to LeafyGrass, not by the terrain switch | A game script cannot write `Terrain.Decoration` (refused in Play) |
| One save step 5 to 6 for all new fields | Old servers refuse instead of dropping fields |
| A locked item can still be crafted, eaten or worn | The lock only stops losing it by drop or listing |
| Fishing rating computed on the server | The client's own rating could be faked for gold |
| Boss pay needs 2 %, mend or relight | Reward by real contribution |
| 22 waystones stay; village buildings moved | Keep the coordinates |
| Capital windmill dropped | Millbrook's is the biggest |
| One set of sound buses | No second fader tree |
| Only the starter may change or stop a sparring fight (#224, open, omivie) | Otherwise anybody can end another player's fight |
| Far players skip only joint math | Saves about 0.04 ms per player per frame |
| Plateau has its own material slot | Shared sand and sandstone stay |
| Bag repair uses the standing price | So Wanted is refused |
| After a respawn the crosshair comes back only while the mouse is locked to the screen centre (shift lock or first person) | The HUD hider uses the same rule as the crosshair's own code, which is omivie's file |
| Dialogue text one step bigger on tall screens | 16 px is small on 1080p |
| Arrival camera in two beats, tilt fixed at 26 degrees | One angle cannot show both; computed tilt showed only sky |
| A first-timer is held on the hill for at most 60 s after the save load | A failed menu step left the player stuck for good |
| Without `IntroDone` the arrival ends 600 s after the save load; reaching the capital ends it at once | Character creation can take minutes |
| Dusk is lifted above the 20 h floor | With the 20 h values the slope still looked dimmer than at 20 h |
| Global grass colour stays; arrival ground has its own slot | Other areas use the global colour |
| Cathedral ruins behind Riverbend stay | A named discovery |
| Hunter may swap a hunt; cap counts paid hand-ins | A failed rally should not cost a turn |
| Sea mood 0.25 on the shore, 1 out at sea | Same as the south coast |
| No rematch marker at boss doors | Not in the checklist |
| Cyber ore left out | Week 2 content |

## 7. Leftovers

- Checklist audit (15 gaps): 2 to 12 and 15 fixed (part of 11 only in #247). Report only: 1 (lab buttons), 13 (raw remotes), 14 (`PlayerIsland.Shop` has no caller).
- Look: grey village paving, plain capital wall with no lit windows, Riverbend water, orange patches at Ashford, flat Pinehollow crowns, two flat crags at sea. Some have later fixes not seen.
- Art review asks: two wall variants, bridge end posts, three tree styles, stalls, lit windows, sea wedges at EastLookout.
- Night: the lake at 3.9 h is a black hole (cause not explained).
- An eclipse after dark was nearly black-red; #332 gave it a red floor (seen once at 19:18). The warden fight during an eclipse was not checked.
- Dusk and Noctis values (#328) not checked on a phone, on Balanced, in the cathedral interiors (they get the brighter ambient too) or in an eclipse inside Noctis.
- First arrival (#329): a device with no ground 60 s after the save load can still fall (`docs/spec/PHASE1.md` names the 60 s and 600 s limits). To check in play: first join without a fall, walking at once after the title, a failing menu step, an invited first-timer (2 clients), W held through the title, the eclipse on the oasis bank, the plateau at night and an island above it.
- Float check: one flower clump (Flowers_A) floats 6.7 studs at (3513, -547).
- Seen after #327: flat brown land and a flat cyan sea band at the East Lookout (#331 is for this; not seen since), blocky plateau arches and rock stacks, lumpy mesa edges, round disc edges on the gate wall ivy.
- Not checked after #331, #333 and #336: how the review fixes look on screen (the World Tree crowns when a player crosses 400 studs, noon and dusk), the phone cost of the always-streamed sea stacks, a plateau picture and its triangle count.
- Console: three asset delivery hashes answer "Place universe not found" in the test copy, source unknown.
- The Surf button by touch was not checked.
- Studio 0.751 crashed twice during the map build (access violation). Both times the map was rebuilt from auto-recovery and the lost terrain step was run again.
- The builder's last window did not check 2 or more clients, a real phone, FPS, or the walk from a cold join past the spawn hill.
- Two pale spikes in the sky at the East Lookout; cause unknown.
- CinderScar's two spikes are a safe spot for players; the boss stays home and heals.
- A warden can be drawn by a player out of reach above it. A boss keeps group health until the next hit.
- Suggestion: move warden homes to flat ground (Thornmaw -1150, -900; Ashen Warden 50, -1900).
- Long walks back after death (up to about 1,300 studs to Thornmaw and golem).
- Cost of the 0.2 s water check near players is not measured.
- Pinehollow's black walls behind the village are the volcano region's own basalt cliffs. Kept: the volcano keeps its own colours.
- The upper sky is a deeper blue than the target.
- The far Book Tower on phones is a flat gold block at dusk (seen on PC pictures; no phone check).
- A narrator zone line can come late: lines are told one at a time and wait during combat or with the Bag or map open.
- Mesa edges are left: they need a WorldTerrain rebuild.
- The surf slope north of the arrival path stays plain grass, so surfing works on it.
- The cart's apples stay scenery: no tag gives an apple from builder data alone, and there is no apple item.
- No rematch marker at the boss doors.
- A cast while running may rate differently on server and client. A player can avoid drowning by not reporting the intro done (no gain over others).
- A player put on the admin list later keeps the old ranking row.
- `tools/world` shows about 50 luau-lsp messages; the checks cover `src/` only.
- `docs/anims/soulsword.md` describes old sounds. `PixelArt.draw` has no caller after #251.
- The local `meadow` branch (#185) is not merged; its unsaved files were not touched.
- Open issues this work touches but does not close: #148 (phone budget: the triangle target is still missed, see the numbers above), #177 (sound replacement, part 1) and #185 (capital and meadow, phase 1). The owner decides what is left of each.
