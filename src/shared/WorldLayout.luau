--!strict
-- Open-world and underground anchors (docs/design/GRAND_HUB_PLAN.md). North = world -Z, east = +X. The overworld is
-- 8,192 x 8,192 centred on the origin (hub at the centre, ground Y about 0): the golden Dawn Meadow round the hub, a
-- ring of ridges, ravines and early sites, then the four sealed kingdoms (Solarian NE, Sylvana SE, Noctis W,
-- Draconic NW). The underground layer sits at Y -600. Surface Y of an overworld point comes from the terrain, so POIs
-- here are (x, z) only.
local V2 = Vector2.new
local V3 = Vector3.new

local W = {}

W.HALF = 4096
W.PLAY_HALF = 3700 -- the play square; the seal mountains rise beyond it
W.UNDER_Y = -600
W.DAWN_MEADOW_R = 1000 -- beginner safe meadow around the hub; the Golem never enters it
W.SEA_Y = -8 -- sea level: terrain water on the coast band past the seals, the client ocean (Seascape) beyond HALF
-- The coast past the seals (WorldHeight): every side falls into the sea just past PLAY_HALF, as a sea cliff with a beach
-- at its foot (the cliff line starting COAST_CLIFF_MIN..+COAST_CLIFF_VAR past PLAY_HALF), or, on the west shore from
-- Noctis south and the south-west corner, as a gentle beach (#53).
W.COAST_CLIFF_MIN = 0
W.COAST_CLIFF_VAR = 40

local CASTLE = V2(2150, -2150)
local SANCTUM = CASTLE + V2(-125, 535) -- the Solarian Sanctum terrace below the castle, on the causeway
local NOCTIS = V2(-2900, 300) -- the Noctis cathedral precinct

W.POI = {
	hilltopShrine = V2(760, -760), -- stays out of the hub square and the hub mountain's skirt
	castle = CASTLE, -- the White Royal Castle on its cliff, NE in the Solarian lands
	greatWaterfall = V2(2048, -2531), -- the water gate in the citadel's outer wall, where its river comes out
	cinderhold = V2(-2200, -2200), -- NW Ashfall caldera keep (Draconic)
	worldTree = V2(2300, 2000), -- the Golden World Tree (Sylvana, SE), 1,200+ tall
	wellHouse = V2(-450, 1900), -- in the south forest; its elevator drops to the Starlight Abyss
	villageMillbrook = V2(-1267, 333), -- windmill
	villageRiverbend = V2(867, 1133), -- waterwheel
	villagePinehollow = V2(-600, -2000), -- at the foot of the hub mountain's road (HubLayout.TRAIL ends here)
	villageAshford = V2(1800, 600),
	templeRuins = V2(867, -333), -- overgrown temple, sealing-circle arena (mini-boss)
	sealCircleWest = V2(-933, -667),
	sealCircleSouth = V2(467, 1067),
	catacombs = V2(-1073, -240), -- behind a golden seal gate
	crystalMineGate = V2(1267, -600), -- behind a golden seal gate
	trapRuinsWest = V2(-790, -340), -- trap chests and obelisks
	trapRuinsEast = V2(1000, 333),
	whisperdeepCave = V2(-292, -790), -- the mouths of the two places to mine (src/shared/CaveLayout.luau)
	sableveinMine = V2(128, 1604),
}

-- Underground pockets: floor centre and size (x, z); floor Y and ceiling Y. The abyss lies under the forest well.
W.UNDER = {
	starlightAbyss = { c = W.POI.wellHouse, size = V2(1600, 1600), floorY = -600, ceilY = -420 },
	amethystMine = { c = V2(1467, 1200), size = V2(500, 500), floorY = -600, ceilY = -500 },
	crimsonMire = { c = V2(-1733, -1200), size = V2(500, 500), floorY = -600, ceilY = -500 },
}

-- Colossal Stone Golem: a closed patrol loop outside the Dawn Meadow, walked at `speed` studs/s.
W.GOLEM = {
	speed = 14,
	circuit = {
		V2(1267, 0),
		V2(1000, -867),
		V2(500, -1550), -- the north loop bends round the hub mountain and crosses its road below the trail's foot
		V2(0, -1750),
		V2(-470, -1680),
		V2(-1000, -867),
		V2(-1267, 0),
		V2(-933, 933),
		V2(0, 1333),
		V2(933, 933),
	},
}

-- Roaming mini-bosses (hidden from the map): home point and roam radius.
W.MINIBOSSES = {
	{ id = "Thornmaw", home = V2(-1400, -800), roam = 260 },
	{ id = "Ashen Warden", home = V2(250, -2050), roam = 260 }, -- north of the Golem's loop, its roam short of the Solarian seal
	{ id = "Mirefang", home = V2(700, 1900), roam = 260 }, -- west of Mirror Tarn, clear of Riverbend and the Sylvana seal
}

-- Zones named on discovery (ZoneDiscovery) and labelled on the map once found. Boxes are min/max corners; the first
-- box that contains the player wins, so small zones come before the big ones around them. The four Realm boxes lie
-- inside their kingdom's Frontier region (Kingdoms keys its mood and banner on their ids).
export type Zone = { id: string, name: string, layer: string, min: Vector3, max: Vector3, safe: boolean }
local function zone(
	id: string,
	name: string,
	layer: string,
	c: Vector2,
	half: number,
	y0: number,
	y1: number,
	safe: boolean
): Zone
	return {
		id = id,
		name = name,
		layer = layer,
		min = V3(c.X - half, y0, c.Y - half),
		max = V3(c.X + half, y1, c.Y + half),
		safe = safe,
	}
end
-- Secret spots up a climb vine, each the top of its floor (tools/world/MapBuilder/WorldVines builds them; docs/MVP-SPEC.md,
-- Playground, "Vines"): a ledge under an overhang in the Sylvana wall of the Mistfall Ravine, and a deck on the World Tree.
W.VINE_SPOTS = {
	MistfallHollow = V3(1683, 42, 1172),
	SeedkeeperLedge = V3(2155, 215, 1989),
}
local P, U, VS = W.POI, W.UNDER, W.VINE_SPOTS
W.ZONES = {
	zone("Hub", "Aevrathos Spawn", "Overworld", V2(0, 0), 550, -60, 1400, true),
	zone("HalcyonIsles", "The Halcyon Isles", "Overworld", V2(400, -700), 540, 5700, 6300, false), -- centred on the updraft
	zone("Embermaw", "The Embermaw", "Underground", V2(-2100, -2600), 460, -640, -420, false),
	zone("StarlightAbyss", "Starlight Abyss", "Underground", U.starlightAbyss.c, 800, -700, -380, false),
	zone("AmethystMine", "Amethyst Hollow", "Underground", U.amethystMine.c, 250, -700, -460, false),
	zone("CrimsonMire", "Crimson Mire", "Underground", U.crimsonMire.c, 250, -700, -460, false),
	zone("HilltopShrine", "Hilltop Shrine", "Overworld", P.hilltopShrine, 120, -100, 900, false),
	zone("Castle", "White Royal Castle", "Overworld", P.castle, 420, -100, 1400, false),
	zone("Cinderhold", "Cinderhold Manor", "Overworld", P.cinderhold, 420, -200, 1400, false),
	zone("Solarian", "Solarian Sanctum", "Overworld", SANCTUM, 320, -100, 1400, false),
	zone("Noctis", "Noctis Cathedrals", "Overworld", NOCTIS, 480, -100, 1400, false),
	-- the vine spots, before the zones that hold them (zoneAt takes the first match)
	zone(
		"MistfallHollow",
		"Mistfall Hollow",
		"Overworld",
		V2(VS.MistfallHollow.X, VS.MistfallHollow.Z),
		14,
		VS.MistfallHollow.Y - 4,
		VS.MistfallHollow.Y + 20,
		false
	),
	zone(
		"SeedkeeperLedge",
		"Seedkeeper's Ledge",
		"Overworld",
		V2(VS.SeedkeeperLedge.X, VS.SeedkeeperLedge.Z),
		19,
		VS.SeedkeeperLedge.Y - 3,
		VS.SeedkeeperLedge.Y + 30,
		false
	),
	-- under the hills, each box below the ground over it, so the meadow above keeps its own zone
	zone("WhisperdeepCave", "Whisperdeep Cave", "Underground", V2(-155, -840), 85, -110, 40, true),
	zone("SableveinMine", "Sablevein Mine", "Underground", V2(285, 1775), 142, -20, 130, false),
	zone("WorldTree", "Golden World Tree", "Overworld", P.worldTree, 500, -100, 2000, false),
	zone("WellHouse", "Forest Well", "Overworld", P.wellHouse, 90, -100, 900, false),
	zone("Millbrook", "Millbrook", "Overworld", P.villageMillbrook, 220, -100, 900, false),
	zone("Riverbend", "Riverbend", "Overworld", P.villageRiverbend, 220, -100, 900, false),
	zone("Pinehollow", "Pinehollow", "Overworld", P.villagePinehollow, 220, -100, 900, false),
	zone("Ashford", "Ashford", "Overworld", P.villageAshford, 220, -100, 900, false),
	zone("TempleRuins", "Overgrown Temple", "Overworld", P.templeRuins, 200, -100, 900, false),
	zone("Catacombs", "Sealed Catacombs", "Overworld", P.catacombs, 150, -300, 900, false),
	zone("CrystalMineGate", "Crystal Mine Gate", "Overworld", P.crystalMineGate, 150, -300, 900, false),
	-- the coasts past the seals (#53): ahead of the realm zones, which they lie in
	zone("MossmouthStrand", "Mossmouth Strand", "Overworld", V2(-3620, 1100), 320, -100, 600, false),
	zone("LanternSands", "Lantern Sands", "Overworld", V2(700, 3700), 300, -100, 600, false),
	zone("SylvanStrand", "Sylvan Strand", "Overworld", V2(3650, 2700), 320, -100, 600, false),
	zone("StormwatchLight", "Stormwatch Light", "Overworld", V2(-1400, -3700), 160, 100, 900, false),
	zone("RealmSolarian", "Solarian Dominion", "Overworld", V2(2650, -2650), 1050, -200, 2400, false),
	zone("RealmSylvana", "Sylvana Wildwood", "Overworld", V2(2700, 2400), 1000, -200, 2400, false),
	zone("RealmNoctis", "Noctis Reach", "Overworld", V2(-3000, 300), 700, -200, 2400, false),
	zone("RealmDraconic", "Draconic Ashlands", "Overworld", V2(-2650, -2650), 1050, -200, 2400, false),
	-- the Southern Sea past the old south edge (src/shared/SeaLayout.luau holds the islands; the spec checks these match)
	zone("Gullstone", "Gullstone Cay", "Overworld", V2(-750, 4340), 190, -100, 600, false),
	zone("QuillStacks", "The Quill Stacks", "Overworld", V2(570, 4800), 260, -100, 600, false),
	zone("Driftwood", "Driftwood Key", "Overworld", V2(-2400, 5050), 330, -100, 600, false),
	zone("Inkwell", "Inkwell Atoll", "Overworld", V2(1900, 5150), 390, -100, 600, false),
	zone("Farshore", "Farshore", "Overworld", V2(-150, 5600), 420, -100, 600, false),
	zone("Inkdeep", "The Inkdeep", "Overworld", V2(3050, 5080), 526, -299, 600, false),
	zone("DawnMeadow", "Dawn Meadow", "Overworld", V2(0, 0), W.DAWN_MEADOW_R, -100, 1400, true),
	zone("Wilds", "The Wildlands", "Overworld", V2(0, 0), W.PLAY_HALF, -100, 2400, false),
}

-- Wild sites (2026-12-22, #85): destinations in the ring between the villages and the kingdoms, where the map was
-- empty, each on a flat, open spot clear of roads, rivers and zones (measured in Gameeee; bridges sit on their river's
-- centreline and span `across`; any other site with `across` faces it instead of the hub). `tier` is the zone tier
-- (W.tierAt). Beacon sites hold the world event's arena, levelled by WorldSites, and a waystone outside the arena.
-- Each site is a zone, listed just before the realms: it wins over them and the Wilds, and the towns, landmarks and
-- coasts listed earlier keep their own ground.
export type Site = {
	id: string,
	name: string,
	kind: string,
	at: Vector2,
	half: number,
	tier: number,
	beacon: boolean?,
	across: Vector2?,
}
W.WILD_SITES = {
	{
		id = "SunkenNave",
		name = "The Sunken Nave",
		kind = "nave",
		at = V2(-110, -3006),
		half = 150,
		tier = 2,
		beacon = true,
		across = V2(1, 0), -- the nave lies along its valley, its door and waystone on the low east side
	},
	{ id = "WyvernRoost", name = "Wyvern Roost", kind = "roost", at = V2(1104, -2669), half = 110, tier = 3 },
	{ id = "Sunwatch", name = "Sunwatch Tower", kind = "tower", at = V2(1061, -1221), half = 80, tier = 1 },
	{
		id = "FrontierWatch",
		name = "Frontier Watch",
		kind = "fort",
		at = V2(1800, -150), -- 300 studs short of the eastern seal, so its arena stays in open land
		half = 150,
		tier = 2,
		beacon = true,
	},
	{
		id = "SilverrunBridge",
		name = "Silverrun Bridge",
		kind = "bridge",
		at = V2(2685, -2160),
		half = 70,
		tier = 3,
		across = V2(0.812, -0.584),
	},
	{ id = "LanternCaps", name = "Lantern Caps", kind = "fungal", at = V2(131, 2762), half = 130, tier = 1 },
	{
		id = "BarrowCamp",
		name = "Barrow Camp",
		kind = "barrow",
		at = V2(-2008, 2219),
		half = 150,
		tier = 2,
		beacon = true,
	},
	{ id = "PilgrimsRest", name = "Pilgrim's Rest", kind = "shrine", at = V2(-2104, 107), half = 80, tier = 1 },
	{
		id = "MosswaterBridge",
		name = "Mosswater Bridge",
		kind = "bridge",
		at = V2(-3325, 1485),
		half = 70,
		tier = 3,
		across = V2(0.874, -0.486),
	},
	{ id = "AshenOssuary", name = "Ashen Ossuary", kind = "fossil", at = V2(-1570, -1350), half = 120, tier = 2 },
	{
		id = "CinderScar",
		name = "Cinder Scar",
		kind = "scar",
		at = V2(-2541, -1705),
		half = 150,
		tier = 3,
		beacon = true,
	},
	{ id = "HollowrootGate", name = "Hollowroot Undercroft", kind = "gate", at = V2(1319, 2827), half = 100, tier = 2 },
} :: { Site }
do
	local realmAt = #W.ZONES
	for i, z in W.ZONES do
		if string.sub(z.id, 1, 5) == "Realm" then
			realmAt = i
			break
		end
	end
	for i, site in W.WILD_SITES do
		local z = zone(site.id, site.name, "Overworld", site.at, site.half, -100, 1400, false)
		table.insert(W.ZONES, realmAt + i - 1, z)
	end
end

-- Places with a name card and a narrator line of their own but no zone: only client ZoneDiscovery reads them
-- (ShotRules.placeAt), and AudioMix.heardAt for the ones with a sound of their own, so the map, the moods, the saves, the
-- tiers and the shards for a new place never see them. Smaller places come first. The spec checks the tower against
-- HubLayout and the halls against OpenWorld.DELVES.
-- shortcut: each is new once per session, card and line, because only zones are saved; save the ids if that gets old.
local DELVE_LOW, DELVE_HIGH = -1000, -700 -- the halls stand at Y -900 under their doors (WorldPortals)
W.PLACES = {
	zone("RootHollow", "The Root Hollow", "Underground", V2(2344, 2015), 40, DELVE_LOW, DELVE_HIGH, false),
	zone("NoctisCrypt", "The Crypt of Vigils", "Underground", V2(-3000, 424), 40, DELVE_LOW, DELVE_HIGH, false),
	zone("SunVault", "The Sun Vault", "Underground", V2(2025, -1615), 40, DELVE_LOW, DELVE_HIGH, false),
	zone("DragonForge", "The Dragon Forge", "Underground", V2(-2201, -2208), 40, DELVE_LOW, DELVE_HIGH, false),
	zone("BookTower", "The Book Tower", "Overworld", V2(0, -260), 90, -60, 1400, false),
	-- the camp in the hollow under the northern ridge: below the snow line, so the Snow Heights never name it
	zone("SnowCamp", "Snowfield Camp", "Overworld", V2(-900, -3265), 80, -100, 400, false),
	zone("TrapRuinsWest", "The West Ruins", "Overworld", P.trapRuinsWest, 80, -100, 400, false),
	zone("TrapRuinsEast", "The East Ruins", "Overworld", P.trapRuinsEast, 80, -100, 400, false),
	-- the water gate, its pool and the bank to see them from; clear of the citadel's first terrace (radius 369)
	zone("GreatWaterfall", "The Great Waterfall", "Overworld", V2(1962, -2654), 130, -100, 400, false),
	zone("EmbermawGate", "The Embermaw Gate", "Overworld", V2(-2100, -3168), 120, -100, 300, false), -- the way down
	zone("EmberLanding", "The Ember Landing", "Overworld", V2(-3850, -1450), 120, -100, 200, false),
	zone("HarbourReach", "Harbour Reach", "Overworld", V2(-2894, 2926), 130, -100, 400, false),
	zone("TwinEnclave", "Astral & Abyssal Enclave", "Overworld", V2(-404, 2898), 130, -100, 400, false),
	zone("LotusShore", "Lotus Shore", "Overworld", V2(905, 1650), 80, -100, 300, false),
	zone("GreatRibs", "The Great Ribs", "Overworld", V2(1080, 1772), 80, -100, 300, false),
	zone("ChainedCrystal", "Chained Crystal", "Overworld", V2(426, 1038), 80, -100, 400, false),
	zone("MirrorTarn", "Mirror Tarn", "Overworld", V2(1050, 1600), 140, -100, 300, false),
	zone("SilverMouth", "The Silvermouth", "Overworld", V2(3050, -1800), 270, -100, 300, false),
	zone("SkyArchipelago", "The Sky Archipelago", "Overworld", V2(3800, -801), 300, 850, 1300, false), -- up in the air
	zone("MossHead", "Mosshead Water", "Overworld", V2(-3250, -700), 200, -100, 300, false),
	-- the ravines from inside: each box ends below the rims
	zone("MistfallRavine", "Mistfall Ravine", "Overworld", V2(1580, 1170), 180, -140, 25, false),
	zone("SunderGorge", "The Sunder Gorge", "Overworld", V2(1245, -1260), 130, -140, 25, false),
	zone("Hollowmere", "Hollowmere", "Overworld", V2(-1697, 290), 200, -140, 25, false),
	zone("GoldenVale", "The Golden Vale", "Overworld", V2(-1267, 312), 450, -100, 400, false),
	zone("SunscarPlateau", "The Sunscar Plateau", "Overworld", V2(2750, 0), 600, -100, 900, false),
	{ -- the snow over the northern heights: from the snow line up (WorldTerrain)
		id = "SnowHeights",
		name = "The Snow Heights",
		layer = "Overworld",
		min = V3(-1600, 330, -3900),
		max = V3(1600, 1400, -2400),
		safe = false,
	},
} :: { Zone }

-- Zone tiers: how dangerous and how rewarding a place is. 0 = safe (the hub and the Dawn Meadow), 1 = the meadows,
-- villages and the Wilds, 2 = underground and the far wild sites, 3 = the kingdoms. A zone not named here takes its
-- layer's default. Combat (owner omivie) reads W.tierAt for enemy strength and loot tier.
W.TIER_OF = {
	Hub = 0,
	DawnMeadow = 0,
	RealmSolarian = 3,
	RealmSylvana = 3,
	RealmNoctis = 3,
	RealmDraconic = 3,
	Castle = 3,
	Cinderhold = 3,
	Solarian = 3,
	Noctis = 3,
	WorldTree = 3,
} :: { [string]: number }
for _, site in W.WILD_SITES do
	W.TIER_OF[site.id] = site.tier
end
local LAYER_TIER: { [string]: number } = { Overworld = 1, Underground = 2 }

-- The tier of the first zone holding `p` (the order ZoneDiscovery uses), or 1 outside every zone.
function W.tierAt(p: Vector3): number
	for _, z in W.ZONES do
		if
			p.X >= z.min.X
			and p.X <= z.max.X
			and p.Y >= z.min.Y
			and p.Y <= z.max.Y
			and p.Z >= z.min.Z
			and p.Z <= z.max.Z
		then
			return W.TIER_OF[z.id] or if z.safe then 0 else LAYER_TIER[z.layer] or 1
		end
	end
	return 1
end

-- Flat build pads (terrain flattened to the local ground at the centre plus `raise`, then blended out over `blend`
-- studs) so the architecture builders find level ground. The castle stands on a plateau whose cliff face carries the
-- Great Waterfall. Solarian comes before the castle so the castle's plateau wins where their blends meet; its terrace
-- stands at the height road 1 reaches beside it on the climb to the castle, so the sanctum ramp meets the road.
export type Pad = { id: string, c: Vector2, r: number, blend: number, raise: number }
W.PADS = {
	{ id = "Solarian", c = SANCTUM, r = 310, blend = 180, raise = 38.5 },
	{ id = "Castle", c = P.castle, r = 200, blend = 80, raise = 110 },
	{ id = "WorldTree", c = P.worldTree, r = 450, blend = 200, raise = 60 },
	{ id = "Cinderhold", c = P.cinderhold, r = 510, blend = 200, raise = -20 },
	{ id = "Noctis", c = NOCTIS, r = 470, blend = 150, raise = 16 },
	{ id = "HilltopShrine", c = P.hilltopShrine, r = 90, blend = 60, raise = 15 },
	{ id = "WellHouse", c = P.wellHouse, r = 70, blend = 50, raise = 0 },
	{ id = "Millbrook", c = P.villageMillbrook, r = 200, blend = 80, raise = 0 },
	{ id = "Riverbend", c = P.villageRiverbend, r = 200, blend = 80, raise = 0 },
	{ id = "Pinehollow", c = P.villagePinehollow, r = 200, blend = 80, raise = 0 },
	{ id = "Ashford", c = P.villageAshford, r = 200, blend = 80, raise = 0 },
	{ id = "TempleRuins", c = P.templeRuins, r = 170, blend = 60, raise = 0 },
	{ id = "SealCircleWest", c = P.sealCircleWest, r = 90, blend = 40, raise = 0 },
	{ id = "SealCircleSouth", c = P.sealCircleSouth, r = 90, blend = 40, raise = 0 },
	{ id = "Catacombs", c = P.catacombs, r = 120, blend = 50, raise = 0 },
	{ id = "CrystalMineGate", c = P.crystalMineGate, r = 120, blend = 50, raise = 0 },
	{ id = "TrapRuinsWest", c = P.trapRuinsWest, r = 80, blend = 40, raise = 0 },
	{ id = "TrapRuinsEast", c = P.trapRuinsEast, r = 80, blend = 40, raise = 0 },
} :: { Pad }

-- Landmark footprints (centre, radius): WorldFoliage never scatters inside them and WorldLandmarks clears what is there.
export type Footprint = { id: string, c: Vector2, r: number }
W.LANDMARKS = {
	{ id = "Castle", c = P.castle, r = 210 },
	{ id = "GreatWaterfall", c = CASTLE + V2(-183, -235), r = 130 },
	{ id = "WorldTree", c = P.worldTree, r = 450 },
	{ id = "Cinderhold", c = P.cinderhold, r = 510 },
	{ id = "Noctis", c = NOCTIS, r = 470 }, -- the cathedral precinct, west of its east-facing ramp
	{ id = "Solarian", c = SANCTUM, r = 310 }, -- the sanctum, south-east of its ramp off the causeway
} :: { Footprint }

-- Water: lakes (centre, radius, bed depth) and rivers (width, centreline from source to mouth). River levels fall
-- downstream; the Silverrun starts in the plunge pool under the Great Waterfall cliff. No river crosses a road.
export type Lake = { id: string, c: Vector2, r: number, depth: number }
W.LAKES = {
	{ id = "PlungePool", c = CASTLE + V2(-183, -235), r = 80, depth = 16 },
	{ id = "SilverMouth", c = V2(3050, -1800), r = 250, depth = 20 },
	{ id = "MossHead", c = V2(-3250, -700), r = 180, depth = 16 },
	{ id = "MossMouth", c = V2(-3150, 1800), r = 240, depth = 20 },
	{ id = "MirrorTarn", c = V2(1050, 1600), r = 120, depth = 14 },
} :: { Lake }
export type River = { id: string, width: number, depth: number, points: { Vector2 } }
W.RIVERS = {
	{
		id = "Silverrun",
		width = 46,
		depth = 9,
		points = {
			CASTLE + V2(-183, -235),
			CASTLE + V2(-80, -420), -- bends away so the river skirts the castle plateau
			CASTLE + V2(420, -170),
			V2(2800, -2000),
			V2(3050, -1800),
		},
	},
	{
		id = "Mossrun",
		width = 38,
		depth = 8,
		points = {
			V2(-3250, -700),
			V2(-3480, -350),
			V2(-3570, 200),
			V2(-3560, 800),
			V2(-3400, 1350),
			V2(-3150, 1800),
		},
	},
} :: { River }

-- Lava rivers of the Draconic ashlands (carved like rivers, filled with CrackedLava; WorldLava tags them `Lava`).
W.LAVA_RIVERS = {
	{
		id = "Emberflow",
		width = 30,
		depth = 6,
		points = { V2(-2950, -1500), V2(-3150, -1900), V2(-3200, -2500), V2(-3050, -3100) },
	},
	{ id = "Cinderrun", width = 26, depth = 6, points = { V2(-1700, -3000), V2(-2200, -3150), V2(-2700, -3300) } },
} :: { River }

-- Misty ravines (width at the rim, depth below the ground either side), each crossed by a road on a stone viaduct
-- (WorldGorge). The ends rise back to the surface; a creek runs where the floor is level (WorldHeight).
export type Ravine = { id: string, width: number, depth: number, points: { Vector2 } }
W.RAVINES = {
	-- the Sunder Gorge: the Solarian border, crossed by the royal causeway
	{
		id = "SunderGorge",
		width = 110,
		depth = 95,
		points = { V2(800, -1720), V2(1050, -1440), V2(1240, -1270), V2(1480, -1010), V2(1700, -840) },
	},
	-- Mistfall Ravine: the Sylvana border, crossed by the World Tree road
	{
		id = "Mistfall",
		width = 100,
		depth = 85,
		points = { V2(1260, 1230), V2(1500, 1180), V2(1800, 1130), V2(2150, 1060) },
	},
	-- Hollowmere: the Noctis border, crossed by the Pilgrim Road west
	{
		id = "Hollowmere",
		width = 100,
		depth = 100,
		points = { V2(-1730, -380), V2(-1700, 100), V2(-1690, 600), V2(-1660, 1150) },
	},
} :: { Ravine }

-- Waterfalls: a sheet from `top` (a cliff rim) down to `bottom` (its foot), built by WorldTerrain "dress". `heard`: where
-- its water comes down now, when a later builder has moved it (client Soundscape).
export type Fall = { id: string, top: Vector2, bottom: Vector2, width: number, heard: Vector2? }
local function wallFall(id: string, ravine: Ravine, seg: number, u: number, side: number): Fall
	local a, b = ravine.points[seg], ravine.points[seg + 1]
	local dir = (b - a).Unit
	local n = V2(-dir.Y, dir.X) * side
	local p = a + (b - a) * u
	return { id = id, top = p + n * (ravine.width / 2 + 6), bottom = p + n * (ravine.width * 0.12), width = 26 }
end
do
	-- the old cliff, inside the citadel's first terrace since the citadel stands there; the water leaves by the gate
	local fallDir = V2(-140, -180).Unit
	W.FALLS = {
		{
			id = "GreatWaterfall",
			top = CASTLE + fallDir * 188,
			bottom = CASTLE + fallDir * 290,
			width = 34,
			heard = W.POI.greatWaterfall + V2(-13, -31), -- the pool at the foot of the gate
		},
		wallFall("MistfallCascade", W.RAVINES[2], 3, 0.55, -1),
		wallFall("HollowmereFalls", W.RAVINES[3], 3, 0.5, 1),
	} :: { Fall }
end

-- Roads (width, polyline) joining the hub avenues to the villages and to each kingdom's entrance; mossy cobbles,
-- graded for walking, no foliage. `calm`: studs beside the road within which the wild ridges come down to it (320 if
-- not given; MapBuilder/WorldHeight). Indexes matter (Ecosystem.PATROL_ROADS; road 1 starts at the hub's north-east avenue).
W.ROADS = {
	-- the royal causeway: straight up the castle's axis to its gate (south-west face), ramped onto the plateau
	{ width = 20, points = { V2(389, -389), P.hilltopShrine, CASTLE + V2(-680, 680), CASTLE + V2(-100, 100) } },
	{ -- to the tree's west ramp, swinging north of the root tip that lands in front of it
		width = 20,
		points = {
			V2(550, 0),
			P.templeRuins,
			V2(1333, 67),
			V2(1480, 900),
			V2(1530, 1500),
			V2(1600, 1900),
			P.worldTree + V2(-600, 30),
			P.worldTree + V2(-420, 42),
			P.worldTree + V2(-368, 26),
			P.worldTree + V2(-353, 0),
		},
	},
	{ width = 18, points = { V2(1333, 67), V2(1600, 333), P.villageAshford } },
	{ width = 20, points = { V2(0, 550), V2(0, 733), P.sealCircleSouth, P.villageRiverbend } },
	-- roads 5 and 9 pass north of Millbrook's waystone
	{
		width = 20,
		points = { V2(-550, 0), V2(-800, 133), P.villageMillbrook + V2(18, -4), P.villageMillbrook + V2(0, -14) },
	},
	{ width = 18, points = { V2(-800, 133), V2(-760, 700), V2(-600, 1300), P.wellHouse } },
	{ width = 20, points = { V2(0, -560), V2(-300, -1200), P.villagePinehollow } },
	-- Cinderhold road: from the west gate past the western seal circle, then on the keep's axis to the foot of its
	-- ramp; the north road starts on the mesa above the hub's cliff, so it cannot be the way there
	{
		width = 20,
		points = { V2(-550, 0), P.sealCircleWest, P.cinderhold + V2(520, 520), P.cinderhold + V2(255, 255) },
	},
	-- the Pilgrim Road west: Millbrook over the Hollowmere viaduct to the foot of the Noctis cathedrals' ramp
	{
		width = 20,
		points = { P.villageMillbrook + V2(0, -14), P.villageMillbrook + V2(-18, 0), NOCTIS + V2(326, 124) },
	},
	-- the shepherds' road: leaves the Pilgrim Road at the Noctis edge, passes Barrow Camp and ends at the Forest Well
	-- (road 6), so the old trees stay where they stand; its stops are MapBuilder/RoadStops
	{
		width = 18,
		calm = 160,
		points = {
			V2(-1915, 377),
			V2(-1920, 454),
			V2(-2047, 809),
			V2(-2155, 1078),
			V2(-2141, 1479),
			V2(-2058, 1721),
			V2(-1950, 1993),
			V2(-1885, 2030),
			V2(-1683, 1991),
			V2(-1496, 2025),
			V2(-1199, 2124),
			V2(-940, 2060),
			V2(-713, 2037),
			V2(-595, 1915),
			P.wellHouse,
		},
	},
} :: { { width: number, points: { Vector2 }, calm: number? } }

-- Waystones (Waystones system): id, label, (x, z), layer. Overworld stones stand on the terrain surface; underground
-- ones on their pocket's floor. "Hub" is the gazebo pedestal (HubLayout.GAZEBO), the only stone unlocked from the start.
export type WaystoneSite = { id: string, label: string, at: Vector2, layer: string }
W.WAYSTONES = {
	{ id = "Hub", label = "Aevrathos Spawn", at = V2(0, 0), layer = "Overworld" },
	-- the first stone, on the meadow lip below the spawn terrace; unlocking it reveals the three roads (VistaLandmark)
	{ id = "Meadowgate", label = "Meadowgate", at = V2(470, 480), layer = "Overworld" },
	-- field camp beside the south road (road 4) at its turn, the Golem's southern loop in view
	{ id = "DawnCamp", label = "Dawn Meadow Camp", at = V2(-70, 790), layer = "Overworld" },
	{ id = "HilltopShrine", label = "Hilltop Shrine", at = P.hilltopShrine, layer = "Overworld" },
	{ id = "WellHouse", label = "Forest Well", at = P.wellHouse + V2(40, 0), layer = "Overworld" },
	{ id = "StarlightAbyss", label = "Starlight Abyss", at = U.starlightAbyss.c + V2(60, 0), layer = "Underground" },
	-- at the foot of the causeway ramp, beside the road (the plateau edge on the axis is the road itself)
	{ id = "Castle", label = "White Royal Castle", at = P.castle + V2(-460, 340), layer = "Overworld" },
	-- beside the road, outside the caldera rim
	{ id = "Cinderhold", label = "Cinderhold Manor", at = P.cinderhold + V2(420, 380), layer = "Overworld" },
	{ id = "WorldTree", label = "Golden World Tree", at = P.worldTree + V2(-400, -60), layer = "Overworld" },
	{ id = "Millbrook", label = "Millbrook", at = P.villageMillbrook, layer = "Overworld" },
	{ id = "Riverbend", label = "Riverbend", at = P.villageRiverbend, layer = "Overworld" },
	{ id = "Pinehollow", label = "Pinehollow", at = P.villagePinehollow, layer = "Overworld" },
	{ id = "Ashford", label = "Ashford", at = P.villageAshford, layer = "Overworld" },
	{ id = "TempleRuins", label = "Overgrown Temple", at = P.templeRuins + V2(0, 160), layer = "Overworld" },
	-- on the sand under the south cliff, past the Astral forest: players glide down, this stone takes them back
	{ id = "SouthShore", label = "Southern Shore", at = V2(-300, 3832), layer = "Overworld" },
	-- on the west beach by the Mossmouth, where swimmers and surfers come ashore (#53)
	{ id = "Mossmouth", label = "Mossmouth Strand", at = V2(-3620, 950), layer = "Overworld" },
	-- where the Pilgrim Road meets the Noctis cathedrals' ramp, south of the road: the west road had no stone for
	-- 1,200 studs past Millbrook (owner's answer, 2026-12-23)
	{ id = "PilgrimsRamp", label = "Pilgrim's Ramp", at = NOCTIS + V2(366, 154), layer = "Overworld" },
	-- on the far island of the Southern Sea, by the Sunken Tome: surfers ride out and warp home (SeaLayout.WAYSTONE)
	{ id = "Farshore", label = "Farshore", at = V2(0, 5480), layer = "Overworld" },
} :: { WaystoneSite }
-- a waystone on the entrance side of each beacon site (`across`, else toward the hub), at the edge of its zone and
-- outside the event boss's reach and swipe (WorldLayout.spec), so arrivals and respawns are never in the fight
for _, site in W.WILD_SITES do
	if site.beacon then
		local out = site.across or -site.at.Unit
		table.insert(
			W.WAYSTONES,
			{ id = site.id, label = site.name, at = site.at + out * site.half * 0.98, layer = "Overworld" }
		)
	end
end

return W
