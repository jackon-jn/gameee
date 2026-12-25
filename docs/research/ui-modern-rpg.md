# UI numbers from modern fantasy RPGs

Tags: MEASURED = pixels read off a downloaded screenshot (by eye, about ±3 px). READ = stated by the source. "Not found" = no usable source.
W/H = share of screen width/height. Text sizes are **cap height**, not font size. Fandom images and wiki.gg refused automated access; Deepwoken and a second Roblox RPG were measured later from public video frames (section 7).

## Screenshots

- [ER-boss] 3840x2160 https://interfaceingame.com/wp-content/uploads/elden-ring/elden-ring-boss-fight.png
- [ER-talk] 3840x2160 https://interfaceingame.com/wp-content/uploads/elden-ring/elden-ring-dialogue.png
- [ER-read] 3840x2160 https://interfaceingame.com/wp-content/uploads/elden-ring/elden-ring-read-message.png
- [ER-item] 3840x2160 https://interfaceingame.com/wp-content/uploads/elden-ring/elden-ring-pick-item.png
- [ER-area] 3840x2160 https://interfaceingame.com/wp-content/uploads/elden-ring/elden-ring-new-area.png
- [ER-menu] 3840x2160 https://interfaceingame.com/wp-content/uploads/elden-ring/elden-ring-menu-in-game.png
- [GI-loot] 1920x1080 (phone) https://interfaceingame.com/wp-content/uploads/genshin-impact-mobile/genshin-impact-mobile-loot.png
- [GI-time] 1920x1080 (phone) https://interfaceingame.com/wp-content/uploads/genshin-impact-mobile/genshin-impact-mobile-current-time.png
- [GI-bag] 1920x1080 (phone) https://interfaceingame.com/wp-content/uploads/genshin-impact-mobile/genshin-impact-mobile-weapons-2.png
- [GI-pick] 1920x1080 (phone) https://interfaceingame.com/wp-content/uploads/genshin-impact-mobile/genshin-impact-mobile-new-ingredient.png

## 1. Screen-edge margins

| Game | Element | Pixels | Share | Tag |
|---|---|---|---|---|
| Elden Ring | portrait frame, left / top [ER-boss] | 98 / 55 | 2.6% W / 2.6% H | MEASURED |
| Elden Ring | currency box, right / bottom [ER-boss] | 98 / 55 | 2.6% W / 2.6% H | MEASURED |
| Elden Ring | equipment cluster, bottom [ER-boss] | 128 | 5.9% H | MEASURED |
| Genshin phone | menu avatar, left / top [GI-loot] | 33 / 20 | 1.7% W / 1.9% H | MEASURED |
| Genshin phone | top-right icons, right / top [GI-loot] | 60 / 30 | 3.1% W / 2.8% H | MEASURED |
| Genshin phone | outer action buttons, right / bottom [GI-loot] | 82 / 82 | 4.3% W / 7.6% H | MEASURED |
| Deepwoken, Arcane Odyssey | side margin | 0.4% W (Deepwoken) | | MEASURED, section 7 |

Roblox `ScreenGui` defaults to `CoreUISafeInsets` (READ, no size given): https://create.roblox.com/docs/reference/engine/enums/ScreenInsets

## 2. Text levels (cap height)

| Level | Elden Ring, 2160 high | Genshin phone, 1080 high | Tag |
|---|---|---|---|
| 1 display | area name 113 px = 5.2% H [ER-area] | large stat number 44 px = 4.1% H [GI-bag] | MEASURED |
| 2 heading / speech | subtitle 41 px = 1.9% H [ER-talk] | panel title 33 px = 3.1% H [GI-bag] | MEASURED |
| 3 title | boss name 32 px = 1.5% H [ER-boss] | dialogue line 28 px = 2.6% H [GI-loot] | MEASURED |
| 4 body | item name 31 px = 1.4% H [ER-item] | quest title 21 px = 2.0% H [GI-loot] | MEASURED |
| 5 small | "NEW" label 21 px = 1.0% H [ER-item] | quest distance 17.5 px = 1.6% H [GI-loot] | MEASURED |

- Ratios, level 1:2:3:4:5 from the rows above (derived, not counted): Elden Ring 2.8, 1.28, 1.03, 1.48 between neighbours; Genshin 1.33, 1.18, 1.33, 1.2.
- Neither game publishes a type scale: not found. The five rows are our pick from several screens.
- Minimum body height (READ, https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101): console 26 px at 1080p; PC 18 px at 1080p; mobile 18 px at 100 DPI, 36 px at 200 DPI. Text should scale to 200%.
- Same page (READ): line width at most 80 characters, line spacing at least 1.5.

## 3. Glass and paper

| Surface | Where | Size | Tag |
|---|---|---|---|
| Dark glass panel | Elden Ring readable message [ER-read] | 43% W x 17% H | MEASURED |
| Dark glass popup | Elden Ring new item [ER-item] | 34% W x 24% H | MEASURED |
| No box, soft text shadow | Elden Ring speech [ER-talk], Genshin speech [GI-loot] | | |
| Dark gradient over the world | Genshin time panel [GI-time] | from about 36% W to the right edge | MEASURED |
| Cream paper, looks opaque | Genshin item detail card [GI-bag] | 32% W x 72% H | MEASURED |
| Grey see-through toast | Genshin new ingredient [GI-pick] | 30% W x 14% H | MEASURED |

- Opacity of any game surface: not found (cannot be sampled without knowing what is behind it).
- Subtitle background opacity should be adjustable 0 to 100% (READ): https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/104
- Our split: glass for HUD and menus, paper with serif for dialogue, narrator and readables. The references put paper on item detail and put speech on no box.

## 4. Hotbar and thumb reach

- A six-slot hotbar in any reference: not found. Section 7 measured five and ten slots.
- Elden Ring: four-slot diamond, bottom left; each slot 168x204 px = 4.4% W x 9.4% H (MEASURED [ER-boss]).
- Arcane Odyssey: 10-slot hotbar above a bottom-centre HUD (READ): https://roblox-arcane-odyssey.fandom.com/wiki/User_Interface
- Deepwoken: 12 hotbar key bindings, keys 1 to =, and a settings icon top left (READ): https://deepwoken.fandom.com/wiki/Settings
- Genshin phone [GI-loot], MEASURED: attack button 180 px = 16.7% H, centre 17.4% W from right and 23.6% H from bottom; skill and jump buttons 135 px = 12.5% H; smallest buttons 80 to 100 px = 7.4 to 9.3% H; leftmost right-hand control 38% W from the right edge; health bar 19.8% W, bottom centre.
- Thumb travel in mm for those games: not found (screenshots carry no device size).
- One-handed thumb targets: 9.2 mm single tap, 9.6 mm for a series (READ): https://www.microsoft.com/en-us/research/publication/target-size-study-for-one-handed-thumb-use-on-small-touchscreen-devices/
- Android: 48x48 dp targets, about 9 mm, 8 dp apart (READ): https://support.google.com/accessibility/android/answer/7101858
- Apple: at least 44x44 pt (READ): https://developer.apple.com/design/tips

## 5. Panel open and close

- Elden Ring, Genshin, Deepwoken, Roblox RPG durations: not found.
- Material, mobile: enter 225 ms, leave 195 ms; desktop 150 to 200 ms (READ): https://m1.material.io/motion/duration-easing.html
- A modal moving into view: 200 to 300 ms can be appropriate; a popup example leaves in 200 to 250 ms (READ): https://www.nngroup.com/articles/animation-duration/
- Our 0.1 s in is faster than both on purpose; 0.2 s out matches.

## 6. Hidden until needed

- Genshin hides the combat HUD behind a full panel [GI-time] (seen in screenshot).
- Elden Ring keeps bars and compass during speech [ER-talk] and its menu [ER-menu]; the item name under the quick slot is faded (seen in screenshot).
- Item gain and area name are temporary overlays [ER-item] [ER-area] [GI-pick].
- Arcane Odyssey shows its renown meter only when renown changes; hints can be turned off (READ): https://roblox-arcane-odyssey.fandom.com/wiki/User_Interface

## Typewriter and banner

- Typewriter characters per second in Elden Ring, Genshin, Deepwoken, Roblox RPGs: not found. Elden Ring's captured line is a plain subtitle.
- Subtitles: avoid lines of more than 40 characters, show at most 2 lines, 3 in exceptional cases (READ, XAG 104 above).
- Area banner [ER-area] (MEASURED): backing 220 px = 10.2% H, text 41% W, centred at 50% H, one thin gold line under it.
- Speech position (MEASURED): Elden Ring subtitle centre 89% H [ER-talk]; Genshin name plus two lines 142 px = 13% H, ending about 18% H above the bottom [GI-loot].

## 7. Roblox action RPG HUDs (video frames)

All MEASURED on 1280x720 public video frames (about ±2 px). This adds what the intro and sections 1 and 4 could not get. Recording resolution and UI settings are unknown, so pixel-sized UI may differ elsewhere. Second game: Blox Fruits, because the public games API showed 1,033,147 playing against Deepwoken's 2,437 (READ 2026-12-26: https://games.roblox.com/v1/games?universeIds=994732206,1359573625).

- [DW] Deepwoken, PC, game build may differ from today's: https://i.ytimg.com/vi/PgCIyTHak3s/maxres2.jpg
- [DW10] Deepwoken, PC, fuller hotbar, letterboxed: https://i.ytimg.com/vi/ZhCjWnKZEds/maxres1.jpg
- [BF] Blox Fruits, PC: https://i.ytimg.com/vi/BNLd9J_HAh8/maxres2.jpg
- [BF-ph] Blox Fruits, phone, 1278x578 game area inside black bars: https://i.ytimg.com/vi/OffwqtR5Pc0/maxres2.jpg

| Element | Deepwoken PC [DW] | Blox Fruits PC [BF] | Blox Fruits phone [BF-ph] |
|---|---|---|---|
| Hotbar slot, square | 6.0% H, gap 0.4% W | 5.5% H, gap 0.3% W | 16% H, gap 0.6% W |
| Slots shown | 5; 10 keyed 1 to 0 in [DW10] | 2 (equipped items only) | 2 |
| Hotbar, bottom margin | 1.5% H | 1.0% H | 2.7% H |
| Health bar, W x H | 25.6% x 3.1%, centre above hotbar | 19.3% x 5.1%, bottom left | 17.9% x 5.5%, centre above hotbar |
| Second bar, W x H | mana 24.6% x 1.5% | energy 19.3% x 5.1% | energy 17.9% x 5.5% |
| Side margin | three vertical bars: 0.4% W, each 24.8% H | left stack: 0.4% W | not measured |
| Menu button, W x H | not measured | 9.2% x 5.1% | about 8.5% x 5.5% |
| Text cap height | slot name about 0.8% H | health 2.5%, level 2.9% H | health 2.1% H |

## Rules for our game

Numbers are our choices, informed by the sections above. The first column of sizes is what `src/client/Theme.luau` holds.

1. Screen-edge margin: **3%**, inside the Roblox safe area.
2. Smallest phone text: **12 px**, the Phase 1 floor. It is below the Xbox mobile guideline in section 2: check it on a real phone.
3. Five text sizes: **12, 14, 16, 20, 26 px**.
4. Touch target: at least **44 px** square.
5. Gap between touch targets: at least **8 px**.
6. Six hotbar slots, bottom centre or under the right thumb; thumb targets at least 44 px (the hotbar belongs to the combat HUD, not measured here).
7. Gold lines on screen: **1**, on the selected or most important thing.
8. A panel appears over about **0.1 s**; with reduce motion on, at once.
9. The dialogue banner leaves over **0.2 s**; with reduce motion on, at once.
10. The narrator types **15** letters a second.
11. Spoken lines sit on paper with no black outline; other text over the world gets a soft shade.
12. Hidden until needed: the dialogue hides the hotbar and vitals on a phone.

## Audit counts

`lune run tools/ui_audit`, run on the tree before any change (0a2eed6) and again after. It reads source text: a size or colour worked out at run time shows as "computed" or not at all.

| Count | Before | After PR 1 and 2 |
|---|---|---|
| Fonts | 5 families named, 5 places | 5 families named, 5 places |
| Text sizes | 22 values (computed counts as one), 225 places | 16 values (computed counts as one), 230 places |
| Icons | 92 names on 61 pictures | 91 names on 76 pictures |
| Pictures with two or more names | 14 pictures, 45 places | 10 pictures, 25 places |
| Other images set by id outside Icons | 32 ids, 33 places | 32 ids, 33 places |
| Gold lines | 7 ways, 139 places | 4 ways, 58 places |
| Black text outlines | 2 ways, 170 places | 1 ways, 20 places |
| Buttons with a fixed side under 44 px | 2 sizes, 2 places | 0 sizes, 0 places |

Pictures still shared, all but the last on purpose:

- Unidentified herbs (`Raw…`) look exactly like their poison twin: telling them apart is the herb rule.
- `Blade` and `Sword` are one thing (the fallback and the tool's name).
- On the maps, one picture means one kind of place (mine, dungeon, sealed rift), and `BOOK` is the story chapter's own picture.
- Open: the four villages and the "Your Island" chapter both use the house. There is no uploaded picture to give either.

An axe (drawn as a blade, tinted brown) and a pickaxe (drawn as gold nuggets, tinted steel) have no picture of their own.

### Still breaking the rules, by file (Phase 2)

Sizes are the ones set directly, past Theme's helpers. `Chronicler`'s prose line waits for #192.

| File | Gold lines | Black outlines | Under 44 px | Sizes outside the five |
|---|---|---|---|---|
| `Systems/WorldMap/init.luau` | 4 |  |  | 3 |
| `Systems/Fishing/Reel.luau` | 2 | 3 |  | 1 |
| `Systems/Minimap/init.luau` | 5 | 1 |  |  |
| `Systems/ZoneDiscovery/init.luau` | 1 | 1 |  | 4 |
| `Systems/Intro/HeroPanel.luau` | 4 | 1 |  |  |
| `Systems/Banners/init.luau` | 1 | 1 |  | 1 |
| `Systems/Chronicler/init.luau` |  | 2 |  | 1 |
| `Systems/Limbs/Figure.luau` | 2 | 1 |  |  |
| `Systems/MemoryBook/QuestsTab.luau` | 3 |  |  |  |
| `Systems/SettingsPanel/init.luau` | 3 |  |  |  |
| `Systems/Abilities/Map.luau` | 1 | 1 |  |  |
| `Systems/CombatHud/Vitals.luau` | 1 | 1 |  |  |
| `Systems/CombatHud/init.luau` | 1 | 1 |  |  |
| `Systems/Forge/StrikePanel.luau` | 2 |  |  |  |
| `Systems/Intro/BloodlineTab.luau` | 2 |  |  |  |
| `Systems/Intro/StageSet.luau` | 2 |  |  |  |
| `Systems/MemoryBook/init.luau` | 1 |  |  | 1 |
| `Systems/Mining/Fx.luau` |  | 1 |  | 1 |
| `Systems/Mount/Hud.luau` | 2 |  |  |  |
| `Systems/Objective/init.luau` | 2 |  |  |  |
| `Systems/PlayerIsland/Shop.luau` | 2 |  |  |  |
| `Systems/StoryQuest/init.luau` | 2 |  |  |  |
| `Fireball.client.luau` |  | 1 |  |  |
| `Systems/Bag/InventoryUIBuilder.luau` |  |  |  | 1 |
| `Systems/Bloodline/init.luau` |  |  |  | 1 |
| `Systems/CombatHud/Menu.luau` | 1 |  |  |  |
| `Systems/Fishing/Panels.luau` | 1 |  |  |  |
| `Systems/Fishing/Shake.luau` | 1 |  |  |  |
| `Systems/Frontier/init.luau` |  |  |  | 1 |
| `Systems/Herbs/init.luau` |  | 1 |  |  |
| `Systems/Intro/TomeMenu.luau` |  | 1 |  |  |
| `Systems/MemoryBook/CollectionsTab.luau` | 1 |  |  |  |
| `Systems/MemoryBook/Ui.luau` |  | 1 |  |  |
| `Systems/Minimap/BeaconMark.luau` |  | 1 |  |  |
| `Systems/Mining/Bar.luau` |  | 1 |  |  |
| `Systems/Mining/Mark.luau` | 1 |  |  |  |
| `Systems/Mount/init.luau` | 1 |  |  |  |
| `Systems/PhotoSpot/init.luau` | 1 |  |  |  |
| `Systems/Secrets/init.luau` | 1 |  |  |  |
| `Systems/SparringBot/init.luau` | 1 |  |  |  |
| `Systems/Underwater/init.luau` | 1 |  |  |  |
| `Systems/VistaReveal/init.luau` | 1 |  |  |  |
| `Systems/WorldEvent/init.luau` | 1 |  |  |  |
