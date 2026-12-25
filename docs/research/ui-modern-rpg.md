# UI numbers from modern fantasy RPGs

Tags: MEASURED = pixels read off a downloaded screenshot (by eye, about ±3 px). READ = stated by the source. "Not found" = no usable source.
W/H = share of screen width/height. Text sizes are **cap height**, not font size. Fandom images and wiki.gg refused automated access, so no Deepwoken or Roblox RPG screenshot was measured.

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
| Deepwoken, Arcane Odyssey | any margin | | | Not found |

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

- A six-slot hotbar in any reference: not found.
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
| Icons | 92 names on 61 pictures | 91 names on 60 pictures |
| Pictures with two or more names | 14 pictures, 45 places | 14 pictures, 45 places |
| Other images set by id outside Icons | 32 ids, 33 places | 32 ids, 33 places |
| Gold lines | 7 ways, 139 places | 4 ways, 58 places |
| Black text outlines | 2 ways, 170 places | 1 ways, 20 places |
| Buttons with a fixed side under 44 px | 2 sizes, 2 places | 2 sizes, 2 places |

### Still breaking the rules, by file (Phase 2)

Sizes are the ones set directly, past Theme's helpers. `Chronicler`'s prose line waits for #192.

| File | Gold lines | Black outlines | Under 44 px | Sizes outside the five |
|---|---|---|---|---|
| `Systems/WorldMap/init.luau` | 4 |  | 2 | 3 |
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

### Full count before any change

#### Fonts: 5 families named, 5 places
- **Antique** (1): Systems/ZoneDiscovery/init.luau:96
- **Arcade** (1): Systems/Death/init.luau:17
- **Garamond** (1): Theme.luau:57
- **GothamBlack** (1): Fireball.client.luau:41
- **Merriweather** (1): Theme.luau:58

#### Text sizes: 22 values (computed counts as one), 225 places
- **8** (3): Systems/Minimap/init.luau:236, Theme.luau:343, Theme.luau:366
- **10** (3): Systems/Minimap/init.luau:581, Systems/ZoneDiscovery/init.luau:93, Systems/ZoneDiscovery/init.luau:111
- **11** (6): Systems/Bag/InventoryUIBuilder.luau:103, Systems/Bag/InventoryUIBuilder.luau:330, Systems/CombatHud/Menu.luau:79, Systems/CombatHud/init.luau:132, Systems/CombatHud/init.luau:140, Systems/CombatHud/init.luau:177
- **12** (8): Systems/Bag/InventoryUIBuilder.luau:546, Systems/Bag/InventoryUIBuilder.luau:96, Systems/Bag/InventoryUIBuilder.luau:184, Systems/Chronicler/init.luau:95, Systems/CombatHud/Vitals.luau:174, Systems/Fishing/Panels.luau:102, Systems/Fishing/Reel.luau:204, Systems/Hotbar/init.luau:105
- **13** (21): Systems/Abilities/Map.luau:262, Systems/Bag/InventoryUIBuilder.luau:379, Systems/BossPresentation/init.luau:250, Systems/Chronicler/init.luau:62, Systems/Civilians/Seal.luau:75, Systems/Dialogue/init.luau:210, Systems/Forge/AltarPanel.luau:130, Systems/Forge/AltarPanel.luau:134, Systems/Hotbar/init.luau:109, Systems/Limbs/Figure.luau:147, Systems/Minimap/init.luau:293, Systems/Objective/init.luau:234, Systems/PlayerIsland/Build.luau:287, Systems/StoryQuest/init.luau:84, Systems/TrainingYard/init.luau:141, Systems/WorldMap/init.luau:1100, Systems/WorldMap/init.luau:1106, Systems/WorldMap/init.luau:1386, Systems/WorldMap/init.luau:1390, Systems/WorldMap/init.luau:1551, Systems/WorldMap/init.luau:1554
- **14** (35): Fireball.client.luau:42, Systems/Abilities/Map.luau:296, Systems/Bag/InventoryUIBuilder.luau:291, Systems/Bag/InventoryUIBuilder.luau:298, Systems/Banners/init.luau:159, Systems/Civilians/Bubbles.luau:46, Systems/Civilians/Seal.luau:126, Systems/CombatHud/Vitals.luau:172, Systems/DevTools/init.luau:27, Systems/DevTools/init.luau:90, Systems/Fishing/Panels.luau:71, Systems/Fishing/Panels.luau:130, Systems/Forge/AltarPanel.luau:102, Systems/Forge/StrikePanel.luau:245, Systems/Forge/StrikePanel.luau:308, Systems/Forge/init.luau:420, Systems/Mining/Bar.luau:27, Systems/Mount/Hud.luau:82, Systems/Mount/init.luau:365, Systems/PlayerIsland/Build.luau:261, Systems/PlayerIsland/Build.luau:305, Systems/PlayerIsland/Shop.luau:62, Systems/PlayerIsland/Shop.luau:95, Systems/PlayerIsland/Shop.luau:213, Systems/PlayerIsland/Shop.luau:98, Systems/PlayerIsland/Shop.luau:128, Systems/SettingsPanel/init.luau:178, Systems/SettingsPanel/init.luau:366, Systems/Starfall/init.luau:163, Systems/StoryQuest/init.luau:101, Systems/Underwater/init.luau:79, Systems/WorldEvent/init.luau:57, Systems/WorldEvent/init.luau:60, Systems/WorldMap/init.luau:673, Systems/WorldMap/init.luau:1118
- **15** (19): Systems/Abilities/Map.luau:156, Systems/Abilities/Map.luau:346, Systems/Bag/InventoryUIBuilder.luau:553, Systems/Bag/InventoryUIBuilder.luau:288, Systems/Bag/InventoryUIBuilder.luau:312, Systems/Bag/InventoryUIBuilder.luau:333, Systems/Bloodline/init.luau:58, Systems/Dialogue/init.luau:108, Systems/Herbs/init.luau:165, Systems/Intro/Picker.luau:129, Systems/Intro/Picker.luau:133, Systems/MemoryBook/Ui.luau:168, Systems/Minimap/init.luau:314, Systems/PlayerIsland/Build.luau:204, Systems/SettingsPanel/init.luau:152, Systems/Waystones/init.luau:45, Systems/WorldMap/init.luau:1183, Systems/WorldMap/init.luau:1653, Systems/ZoneDiscovery/init.luau:87
- **16** (35): Systems/Abilities/Map.luau:231, Systems/Abilities/Map.luau:338, Systems/Abilities/Map.luau:439, Systems/Bag/InventoryUIBuilder.luau:360, Systems/Bloodline/init.luau:43, Systems/CombatHud/init.luau:162, Systems/Forge/StrikePanel.luau:228, Systems/Forge/StrikePanel.luau:239, Systems/Forge/StrikePanel.luau:332, Systems/Intro/Page.luau:49, Systems/Intro/init.luau:66, Systems/MemoryBook/Ui.luau:157, Systems/MemoryBook/Ui.luau:236, Systems/MemoryBook/init.luau:242, Systems/Mount/Hud.luau:48, Systems/Objective/init.luau:232, Systems/PlayerIsland/Build.luau:235, Systems/PlayerIsland/Shop.luau:87, Systems/PlayerIsland/Shop.luau:114, Systems/PlayerIsland/Shop.luau:140, Systems/PlayerIsland/Shop.luau:157, Systems/PlayerIsland/init.luau:68, Systems/Readables/init.luau:73, Systems/SettingsPanel/init.luau:110, Systems/SettingsPanel/init.luau:149, Systems/SparringBot/init.luau:45, Systems/Underwater/init.luau:76, Systems/WayHome/init.luau:59, Systems/Waystones/init.luau:112, Systems/WorldMap/init.luau:1314, Systems/WorldMap/init.luau:1206, Systems/WorldMap/init.luau:1221, Systems/WorldMap/init.luau:1235, Theme.luau:326, Theme.luau:456
- **17** (4): Systems/Dialogue/init.luau:217, Systems/SettingsPanel/init.luau:473, Systems/StoryQuest/init.luau:96, Systems/VistaReveal/init.luau:57
- **18** (21): Systems/BossPresentation/init.luau:230, Systems/DevTools/init.luau:65, Systems/Dialogue/init.luau:204, Systems/Forge/AltarPanel.luau:127, Systems/Forge/AltarPanel.luau:137, Systems/Forge/StrikePanel.luau:237, Systems/Forge/StrikePanel.luau:296, Systems/Forge/init.luau:575, Systems/Intro/HeroPanel.luau:102, Systems/MemoryBook/init.luau:353, Systems/MemoryBook/init.luau:427, Systems/MemoryBook/init.luau:434, Systems/Moments/init.luau:85, Systems/Moments/init.luau:89, Systems/PlayerIsland/init.luau:59, Systems/PlayerIsland/init.luau:73, Systems/SparringBot/init.luau:166, Systems/SparringBot/init.luau:172, Systems/Waystones/init.luau:39, Systems/WeaponLab/init.luau:22, Systems/ZoneDiscovery/init.luau:102
- **19** (1): Systems/MemoryBook/init.luau:363
- **20** (7): Systems/Banners/init.luau:222, Systems/Chronicler/init.luau:85, Systems/Fishing/Shake.luau:57, Systems/Forge/init.luau:418, Systems/TrainingYard/init.luau:106, Systems/WorldMap/init.luau:1335, Systems/ZoneDiscovery/init.luau:103
- **22** (4): Systems/Forge/AltarPanel.luau:95, Systems/Forge/StrikePanel.luau:225, Systems/WorldMap/init.luau:1166, Systems/WorldMap/init.luau:1092
- **24** (9): Systems/Chronicler/init.luau:49, Systems/Fishing/Reel.luau:99, Systems/Forge/StrikePanel.luau:328, Systems/Frontier/init.luau:63, Systems/PlayerIsland/Shop.luau:206, Systems/SettingsPanel/init.luau:302, Systems/SparringBot/init.luau:122, Systems/TrainingYard/init.luau:33, Systems/WorldMap/init.luau:698
- **26** (8): Systems/Bag/InventoryUIBuilder.luau:283, Systems/Fishing/Panels.luau:99, Systems/Intro/HeroPanel.luau:84, Systems/PhotoSpot/init.luau:80, Systems/PlayerIsland/init.luau:39, Systems/Readables/init.luau:66, Systems/VistaReveal/init.luau:48, Systems/Waystones/init.luau:80
- **28** (3): Systems/Abilities/Map.luau:242, Systems/Forge/init.luau:127, Systems/WorldMap/init.luau:1576
- **30** (1): Systems/Abilities/Map.luau:245
- **34** (2): Systems/MemoryBook/init.luau:339, Systems/Mining/Fx.luau:80
- **40** (2): Systems/Banners/init.luau:212, Systems/Frontier/init.luau:55
- **48** (2): Systems/Bloodline/init.luau:51, Systems/Fishing/Reel.luau:144
- **58** (1): Systems/ZoneDiscovery/init.luau:94
- **computed** (30): Systems/Abilities/Map.luau:93, Systems/Bag/InventoryUIBuilder.luau:102, Systems/Banners/init.luau:150, Systems/Banners/init.luau:336, Systems/Death/init.luau:67, Systems/Finest/init.luau:119, Systems/Fishing/Panels.luau:49, Systems/Fishing/Panels.luau:262, Systems/Intro/BloodlineTab.luau:84, Systems/Intro/HeroStage.luau:640, Systems/Intro/MenuSpread.luau:79, Systems/Intro/Page.luau:157, Systems/Intro/Page.luau:216, Systems/Intro/Page.luau:275, Systems/Intro/Picker.luau:27, Systems/Intro/Picker.luau:26, Systems/Intro/TomeMenu.luau:243, Systems/Intro/TomeSet.luau:216, Systems/Intro/init.luau:72, Systems/Limbs/Figure.luau:75, Systems/MemoryBook/Ui.luau:161, Systems/MemoryBook/init.luau:86, Systems/Minimap/BeaconMark.luau:59, Systems/WayHome/init.luau:73, Systems/WorldEvent/init.luau:86, Systems/WorldMap/init.luau:589, Systems/WorldMap/init.luau:1403, Theme.luau:440, Theme.luau:350, Theme.luau:378

#### Icons: 92 names on 61 pictures

#### Pictures with two or more names: 14 pictures, 45 places
- **bag sheet cell 0** (4): BAG.Moonpetal, BAG.Palebane, BAG.RawMoonpetal, BAG.RawPalebane
- **bag sheet cell 1** (7): BAG.Blackwood, BAG.Cinderthorn, BAG.Emberroot, BAG.Heartwood, BAG.RawCinderthorn, BAG.RawEmberroot, BAG.Timber
- **bag sheet cell 13** (2): BAG.Mana, BAG.StarlightPhial
- **bag sheet cell 18** (2): BAG.Blade, BAG.Sword
- **bag sheet cell 2** (4): BAG.Glowcap, BAG.RawGlowcap, BAG.RawRotcap, BAG.Rotcap
- **bag sheet cell 28** (3): BAG.Bandage, BAG.Health, BAG.Splint
- **bag sheet cell 3** (2): BAG.IronOre, BAG.Pickaxe
- **bag sheet cell 6** (4): BAG.RawWidowleaf, BAG.RawWildHerb, BAG.Widowleaf, BAG.WildHerb
- **bag sheet cell 8** (2): BAG.Fish, BAG.Fishing Rod
- **rbxassetid://113777888742845** (3): POI.crystalMineGate, POI.sableveinMine, POI.whisperdeepCave
- **rbxassetid://132909828919485** (2): POI.catacombs, POI.cinderhold
- **rbxassetid://81001197979051** (3): POI.sealCircleSouth, POI.sealCircleWest, POI.templeRuins
- **rbxassetid://89776247364655** (5): CHAPTER.Your Island, POI.villageAshford, POI.villageMillbrook, POI.villagePinehollow, POI.villageRiverbend
- **rbxassetid://93055834037799** (2): BOOK, CHAPTER.The Story

#### Other images set by id outside Icons: 32 ids, 33 places
- **176533208** (1): Systems/DamageScreen/init.luau:9
- **180426354** (1): Systems/Intro/HeroStage.luau:50
- **528256032** (2): WeaponFx/SandFloat.luau:37, WeaponFx/Sandstorm.luau:49
- **3746956704** (1): Systems/CharacterAnims/MoveFx.luau:20
- **5340755835** (1): Systems/CameraFeel/init.luau:18
- **9113468907** (1): Systems/CharacterAnims/MoveFx.luau:21
- **9113469292** (1): Systems/CharacterAnims/MoveFx.luau:23
- **9113819689** (1): Systems/CharacterAnims/MoveFx.luau:24
- **9113820124** (1): Systems/CharacterAnims/MoveFx.luau:25
- **9660494013** (1): Systems/CharacterAnims/MoveFx.luau:129
- **72495845036245** (1): Systems/CharacterAnims/MoveFx.luau:22
- **78029762925958** (1): Systems/Intro/TomeArt.luau:11
- **87853619177681** (1): Systems/MemoryBook/init.luau:31
- **87889798954421** (1): Systems/Intro/StageSet.luau:12
- **92694466270380** (1): Systems/MemoryBook/init.luau:30
- **98202625274204** (1): Systems/Intro/TomeArt.luau:7
- **98277791541493** (1): Systems/MemoryBook/init.luau:34
- **99683579455701** (1): MapArt.luau:11
- **100626644516760** (1): Systems/Intro/TomeArt.luau:8
- **105530148096311** (1): Systems/Intro/StageSet.luau:15
- **106446059892699** (1): Systems/Intro/TomeArt.luau:9
- **108353777487901** (1): Systems/MemoryBook/init.luau:29
- **108990488210688** (1): MapArt.luau:13
- **110384716090093** (1): MapArt.luau:10
- **115330566745452** (1): MapArt.luau:14
- **117803043074277** (1): MapArt.luau:12
- **119438087785517** (1): Systems/Intro/TomeArt.luau:10
- **122834640287053** (1): Systems/Intro/StageSet.luau:13
- **123876688664286** (1): Systems/WorldMap/init.luau:53
- **126373075984455** (1): Systems/MemoryBook/init.luau:32
- **126537894215649** (1): Systems/MemoryBook/init.luau:33
- **137195540844694** (1): Theme.luau:33

#### Gold lines: 7 ways, 139 places
- **Theme.brown (1 line)** (6): Systems/CombatHud/Menu.luau:74, Systems/CombatHud/Vitals.luau:43, Systems/CombatHud/init.luau:118, Systems/Mount/Hud.luau:43, Systems/Mount/Hud.luau:88, Systems/Mount/init.luau:368
- **Theme.button (1 line)** (45): Systems/Abilities/Map.luau:156, Systems/Abilities/Map.luau:231, Systems/Abilities/Map.luau:262, Systems/Abilities/Map.luau:296, Systems/Abilities/Map.luau:338, Systems/Abilities/Map.luau:346, Systems/Abilities/Map.luau:439, Systems/Bag/InventoryUIBuilder.luau:291, Systems/Bag/InventoryUIBuilder.luau:379, Systems/DevTools/init.luau:27, Systems/DevTools/init.luau:90, Systems/Dialogue/init.luau:108, Systems/Fishing/Panels.luau:71, Systems/Fishing/Panels.luau:130, Systems/Forge/AltarPanel.luau:137, Systems/Forge/StrikePanel.luau:328, Systems/Forge/StrikePanel.luau:332, Systems/MemoryBook/Ui.luau:168, Systems/MemoryBook/init.luau:427, Systems/MemoryBook/init.luau:434, Systems/Moments/init.luau:89, Systems/Mount/Hud.luau:82, Systems/Mount/init.luau:365, Systems/PlayerIsland/Build.luau:204, Systems/PlayerIsland/Build.luau:235, Systems/PlayerIsland/Build.luau:287, Systems/PlayerIsland/Shop.luau:98, Systems/PlayerIsland/Shop.luau:128, Systems/PlayerIsland/Shop.luau:157, Systems/PlayerIsland/init.luau:59, Systems/PlayerIsland/init.luau:73, Systems/SettingsPanel/init.luau:178, Systems/SettingsPanel/init.luau:366, Systems/SettingsPanel/init.luau:473, Systems/SparringBot/init.luau:45, Systems/SparringBot/init.luau:166, Systems/SparringBot/init.luau:172, Systems/WayHome/init.luau:59, Systems/Waystones/init.luau:112, Systems/WeaponLab/init.luau:22, Systems/WorldMap/init.luau:1206, Systems/WorldMap/init.luau:1221, Systems/WorldMap/init.luau:1235, Theme.luau:350, Theme.luau:456
- **Theme.panel (2 lines)** (29): Systems/Abilities/Map.luau:225, Systems/Bag/InventoryUIBuilder.luau:275, Systems/Bag/InventoryUIBuilder.luau:320, Systems/Bag/InventoryUIBuilder.luau:340, Systems/Banners/init.luau:330, Systems/Bloodline/init.luau:33, Systems/Civilians/Seal.luau:124, Systems/DevTools/init.luau:42, Systems/Dialogue/init.luau:176, Systems/Fishing/Panels.luau:90, Systems/Fishing/Panels.luau:256, Systems/Forge/AltarPanel.luau:85, Systems/Forge/AltarPanel.luau:124, Systems/Forge/StrikePanel.luau:201, Systems/Intro/init.luau:64, Systems/Moments/init.luau:72, Systems/PhotoSpot/init.luau:72, Systems/PlayerIsland/Build.luau:244, Systems/PlayerIsland/Shop.luau:92, Systems/PlayerIsland/Shop.luau:197, Systems/PlayerIsland/init.luau:31, Systems/Readables/init.luau:39, Systems/SettingsPanel/init.luau:289, Systems/SparringBot/init.luau:115, Systems/Starfall/init.luau:154, Systems/Underwater/init.luau:72, Systems/Waystones/init.luau:70, Systems/WorldEvent/init.luau:84, Systems/WorldMap/init.luau:1065
- **Theme.slot (2 lines)** (1): Systems/Hotbar/init.luau:94
- **Theme.strip (1 bar)** (2): Systems/Objective/init.luau:231, Systems/StoryQuest/init.luau:83
- **Theme.stroke in gold** (44): Systems/Abilities/Map.luau:54, Systems/Banners/init.luau:145, Systems/Chronicler/init.luau:79, Systems/Dialogue/init.luau:194, Systems/Fishing/Panels.luau:65, Systems/Fishing/Reel.luau:77, Systems/Fishing/Reel.luau:187, Systems/Fishing/Shake.luau:64, Systems/Forge/StrikePanel.luau:258, Systems/Forge/StrikePanel.luau:317, Systems/Intro/BloodlineTab.luau:70, Systems/Intro/HeroPanel.luau:54, Systems/Intro/HeroPanel.luau:66, Systems/Intro/HeroPanel.luau:100, Systems/Intro/HeroPanel.luau:186, Systems/Limbs/Figure.luau:127, Systems/Limbs/Figure.luau:135, Systems/MemoryBook/CollectionsTab.luau:110, Systems/MemoryBook/QuestsTab.luau:229, Systems/MemoryBook/QuestsTab.luau:256, Systems/MemoryBook/init.luau:318, Systems/Minimap/init.luau:201, Systems/Minimap/init.luau:235, Systems/Minimap/init.luau:271, Systems/Minimap/init.luau:290, Systems/PhotoSpot/init.luau:68, Systems/PlayerIsland/Shop.luau:65, Systems/PlayerIsland/Shop.luau:122, Systems/SettingsPanel/init.luau:175, Systems/SettingsPanel/init.luau:261, Systems/SettingsPanel/init.luau:413, Systems/SparringBot/init.luau:32, Systems/Underwater/init.luau:75, Systems/WorldEvent/init.luau:56, Systems/WorldMap/init.luau:672, Systems/WorldMap/init.luau:725, Systems/WorldMap/init.luau:1143, Systems/WorldMap/init.luau:1661, Systems/ZoneDiscovery/init.luau:121, Theme.luau:119, Theme.luau:248, Theme.luau:257, Theme.luau:269, Theme.luau:363
- **stroke or gradient .Color = gold** (12): Systems/Intro/BloodlineTab.luau:403, Systems/Intro/StageSet.luau:164, Systems/Intro/StageSet.luau:399, Systems/MemoryBook/QuestsTab.luau:260, Systems/Minimap/init.luau:359, Systems/Mining/Mark.luau:30, Systems/Objective/init.luau:182, Systems/Secrets/init.luau:43, Systems/StoryQuest/init.luau:121, Systems/VistaReveal/init.luau:34, Theme.luau:131, Theme.luau:194

#### Black text outlines: 2 ways, 170 places
- **TextStrokeTransparency under 1 or computed** (22): Fireball.client.luau:44, Systems/Abilities/Map.luau:50, Systems/Banners/init.luau:346, Systems/Chronicler/init.luau:58, Systems/Chronicler/init.luau:129, Systems/CombatHud/Vitals.luau:180, Systems/CombatHud/init.luau:144, Systems/Fishing/Reel.luau:105, Systems/Fishing/Reel.luau:146, Systems/Fishing/Reel.luau:208, Systems/Herbs/init.luau:169, Systems/Intro/HeroPanel.luau:310, Systems/Intro/TomeMenu.luau:254, Systems/Limbs/Figure.luau:148, Systems/MemoryBook/Ui.luau:180, Systems/Minimap/BeaconMark.luau:70, Systems/Minimap/init.luau:322, Systems/Mining/Bar.luau:32, Systems/Mining/Fx.luau:83, Systems/ZoneDiscovery/init.luau:95, Theme.luau:337, Theme.luau:361
- **Theme.label (its own faint black stroke)** (148): Systems/Abilities/Map.luau:93, Systems/Abilities/Map.luau:242, Systems/Abilities/Map.luau:245, Systems/Bag/InventoryUIBuilder.luau:96, Systems/Bag/InventoryUIBuilder.luau:103, Systems/Bag/InventoryUIBuilder.luau:184, Systems/Bag/InventoryUIBuilder.luau:283, Systems/Bag/InventoryUIBuilder.luau:288, Systems/Bag/InventoryUIBuilder.luau:312, Systems/Bag/InventoryUIBuilder.luau:330, Systems/Bag/InventoryUIBuilder.luau:333, Systems/Bag/InventoryUIBuilder.luau:360, Systems/Banners/init.luau:150, Systems/Banners/init.luau:159, Systems/Banners/init.luau:212, Systems/Banners/init.luau:222, Systems/Banners/init.luau:336, Systems/Bloodline/init.luau:43, Systems/Bloodline/init.luau:51, Systems/Bloodline/init.luau:58, Systems/BossPresentation/init.luau:230, Systems/BossPresentation/init.luau:250, Systems/Chronicler/init.luau:49, Systems/Chronicler/init.luau:85, Systems/Civilians/Bubbles.luau:46, Systems/Civilians/Seal.luau:75, Systems/Civilians/Seal.luau:126, Systems/CombatHud/Menu.luau:79, Systems/CombatHud/Vitals.luau:172, Systems/CombatHud/Vitals.luau:174, Systems/CombatHud/init.luau:132, Systems/CombatHud/init.luau:140, Systems/CombatHud/init.luau:162, Systems/CombatHud/init.luau:177, Systems/DevTools/init.luau:65, Systems/Dialogue/init.luau:204, Systems/Dialogue/init.luau:210, Systems/Dialogue/init.luau:217, Systems/Finest/init.luau:119, Systems/Fishing/Panels.luau:49, Systems/Fishing/Panels.luau:99, Systems/Fishing/Panels.luau:102, Systems/Fishing/Panels.luau:262, Systems/Fishing/Reel.luau:99, Systems/Fishing/Reel.luau:144, Systems/Fishing/Reel.luau:204, Systems/Forge/AltarPanel.luau:95, Systems/Forge/AltarPanel.luau:102, Systems/Forge/AltarPanel.luau:127, Systems/Forge/AltarPanel.luau:130, Systems/Forge/AltarPanel.luau:134, Systems/Forge/StrikePanel.luau:225, Systems/Forge/StrikePanel.luau:228, Systems/Forge/StrikePanel.luau:237, Systems/Forge/StrikePanel.luau:239, Systems/Forge/StrikePanel.luau:245, Systems/Forge/StrikePanel.luau:296, Systems/Forge/StrikePanel.luau:308, Systems/Forge/init.luau:127, Systems/Forge/init.luau:418, Systems/Forge/init.luau:420, Systems/Forge/init.luau:575, Systems/Frontier/init.luau:55, Systems/Frontier/init.luau:63, Systems/Herbs/init.luau:165, Systems/Hotbar/init.luau:105, Systems/Hotbar/init.luau:109, Systems/Intro/BloodlineTab.luau:84, Systems/Intro/HeroPanel.luau:84, Systems/Intro/HeroPanel.luau:102, Systems/Intro/HeroStage.luau:640, Systems/Intro/MenuSpread.luau:79, Systems/Intro/Page.luau:49, Systems/Intro/Picker.luau:129, Systems/Intro/Picker.luau:133, Systems/Intro/TomeMenu.luau:243, Systems/Intro/TomeSet.luau:216, Systems/Intro/init.luau:66, Systems/Limbs/Figure.luau:147, Systems/MemoryBook/Ui.luau:157, Systems/MemoryBook/init.luau:242, Systems/MemoryBook/init.luau:339, Systems/MemoryBook/init.luau:353, Systems/MemoryBook/init.luau:363, Systems/Minimap/BeaconMark.luau:59, Systems/Minimap/init.luau:236, Systems/Minimap/init.luau:293, Systems/Minimap/init.luau:314, Systems/Minimap/init.luau:581, Systems/Mining/Bar.luau:27, Systems/Mining/Fx.luau:80, Systems/Moments/init.luau:85, Systems/Mount/Hud.luau:48, Systems/Objective/init.luau:232, Systems/Objective/init.luau:234, Systems/PhotoSpot/init.luau:80, Systems/PlayerIsland/Build.luau:261, Systems/PlayerIsland/Build.luau:305, Systems/PlayerIsland/Shop.luau:87, Systems/PlayerIsland/Shop.luau:95, Systems/PlayerIsland/Shop.luau:114, Systems/PlayerIsland/Shop.luau:140, Systems/PlayerIsland/Shop.luau:206, Systems/PlayerIsland/Shop.luau:213, Systems/PlayerIsland/init.luau:39, Systems/PlayerIsland/init.luau:68, Systems/Readables/init.luau:66, Systems/Readables/init.luau:73, Systems/SettingsPanel/init.luau:110, Systems/SettingsPanel/init.luau:149, Systems/SettingsPanel/init.luau:152, Systems/SettingsPanel/init.luau:302, Systems/SparringBot/init.luau:122, Systems/Starfall/init.luau:163, Systems/StoryQuest/init.luau:84, Systems/StoryQuest/init.luau:96, Systems/StoryQuest/init.luau:101, Systems/TrainingYard/init.luau:33, Systems/TrainingYard/init.luau:106, Systems/TrainingYard/init.luau:141, Systems/Underwater/init.luau:76, Systems/Underwater/init.luau:79, Systems/VistaReveal/init.luau:48, Systems/VistaReveal/init.luau:57, Systems/Waystones/init.luau:39, Systems/Waystones/init.luau:45, Systems/Waystones/init.luau:80, Systems/WorldEvent/init.luau:57, Systems/WorldEvent/init.luau:60, Systems/WorldEvent/init.luau:86, Systems/WorldMap/init.luau:589, Systems/WorldMap/init.luau:673, Systems/WorldMap/init.luau:698, Systems/WorldMap/init.luau:1092, Systems/WorldMap/init.luau:1100, Systems/WorldMap/init.luau:1106, Systems/WorldMap/init.luau:1118, Systems/WorldMap/init.luau:1386, Systems/WorldMap/init.luau:1390, Systems/WorldMap/init.luau:1403, Systems/WorldMap/init.luau:1551, Systems/WorldMap/init.luau:1554, Systems/WorldMap/init.luau:1653, Systems/ZoneDiscovery/init.luau:87, Systems/ZoneDiscovery/init.luau:94, Systems/ZoneDiscovery/init.luau:103, Theme.luau:326, Theme.luau:440

#### Buttons with a fixed side under 44 px: 2 sizes, 2 places
- **36 x 34** (1): Systems/WorldMap/init.luau:1137
- **40 x 40** (1): Systems/WorldMap/init.luau:950
