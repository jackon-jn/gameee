--!strict
-- Open-world and underground anchors (docs/design/GRAND_HUB_PLAN.md). North = world -Z, east = +X. The overworld is
-- 12,288 x 12,288 centred on the origin (hub at the centre, ground Y about 0); the underground layer sits at Y -600.
-- Surface Y of an overworld point comes from the terrain, so POIs here are (x, z) only.
local V2 = Vector2.new
local V3 = Vector3.new

local W = {}

W.HALF = 6144
W.PLAY_HALF = 5600 -- FrontierSeal lore barriers stand on this square; the future kingdoms lie beyond it
W.UNDER_Y = -600
W.DAWN_MEADOW_R = 1500 -- beginner safe meadow around the hub; the Golem never enters it

W.POI = {
	hilltopShrine = V2(760, -760),
	castle = V2(1980, -1980), -- the White Royal Castle on its cliff, 2,800 NE
	greatWaterfall = V2(1840, -2160),
	cinderhold = V2(-2400, -2400), -- NW Ashfall caldera keep
	worldTree = V2(3800, 0), -- the Golden World Tree, 1,200+ tall, sky islands around its crown
	wellHouse = V2(-900, 900), -- in the SW forest; its elevator drops to the Starlight Abyss
	villageMillbrook = V2(-1900, 500), -- windmill
	villageRiverbend = V2(1300, 1700), -- waterwheel
	villagePinehollow = V2(-600, -2000),
	villageAshford = V2(2700, 900),
	templeRuins = V2(1300, -500), -- overgrown temple, sealing-circle arena (mini-boss)
	sealCircleWest = V2(-1400, -1000),
	sealCircleSouth = V2(700, 1600),
	catacombs = V2(-1700, -300), -- behind a golden seal gate
	crystalMineGate = V2(1900, -900), -- behind a golden seal gate
	trapRuinsWest = V2(-1100, -500), -- trap chests and obelisks
	trapRuinsEast = V2(1500, 500),
}

-- Underground pockets: floor centre and size (x, z); floor Y and ceiling Y.
W.UNDER = {
	starlightAbyss = { c = V2(-900, 900), size = V2(1600, 1600), floorY = -600, ceilY = -420 },
	amethystMine = { c = V2(2200, 1800), size = V2(500, 500), floorY = -600, ceilY = -500 },
	crimsonMire = { c = V2(-2600, -1800), size = V2(500, 500), floorY = -600, ceilY = -500 },
}

-- Colossal Stone Golem: a closed patrol loop outside the Dawn Meadow, walked at `speed` studs/s.
W.GOLEM = {
	speed = 14,
	circuit = {
		V2(1900, 0),
		V2(1500, -1300),
		V2(0, -2000),
		V2(-1500, -1300),
		V2(-1900, 0),
		V2(-1400, 1400),
		V2(0, 2000),
		V2(1400, 1400),
	},
}

-- Roaming mini-bosses (hidden from the map): home point and roam radius.
W.MINIBOSSES = {
	{ id = "Thornmaw", home = V2(-2100, -1200), roam = 260 },
	{ id = "Ashen Warden", home = V2(300, -2700), roam = 260 },
	{ id = "Mirefang", home = V2(2300, 2200), roam = 260 },
}

-- Zones named on discovery (ZoneDiscovery) and labelled on the map once found. Boxes are min/max corners; the first
-- box that contains the player wins, so small zones come before the big ones around them.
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
local P, U = W.POI, W.UNDER
W.ZONES = {
	zone("Hub", "Aevrathos Spawn", "Overworld", V2(0, 0), 550, -60, 1400, true),
	zone("StarlightAbyss", "Starlight Abyss", "Underground", U.starlightAbyss.c, 800, -700, -380, false),
	zone("AmethystMine", "Amethyst Hollow", "Underground", U.amethystMine.c, 250, -700, -460, false),
	zone("CrimsonMire", "Crimson Mire", "Underground", U.crimsonMire.c, 250, -700, -460, false),
	zone("HilltopShrine", "Hilltop Shrine", "Overworld", P.hilltopShrine, 120, -100, 900, false),
	zone("Castle", "White Royal Castle", "Overworld", P.castle, 420, -100, 1400, false),
	zone("Cinderhold", "Cinderhold Manor", "Overworld", P.cinderhold, 420, -200, 1400, false),
	zone("Solarian", "Solarian Sanctum", "Overworld", V2(1855, -1445), 320, -100, 1400, false),
	zone("Noctis", "Noctis Cathedrals", "Overworld", V2(-3678, 436), 480, -100, 1400, false),
	zone("WorldTree", "Golden World Tree", "Overworld", P.worldTree, 500, -100, 2000, false),
	zone("WellHouse", "Forest Well", "Overworld", P.wellHouse, 90, -100, 900, false),
	zone("Millbrook", "Millbrook", "Overworld", P.villageMillbrook, 220, -100, 900, false),
	zone("Riverbend", "Riverbend", "Overworld", P.villageRiverbend, 220, -100, 900, false),
	zone("Pinehollow", "Pinehollow", "Overworld", P.villagePinehollow, 220, -100, 900, false),
	zone("Ashford", "Ashford", "Overworld", P.villageAshford, 220, -100, 900, false),
	zone("TempleRuins", "Overgrown Temple", "Overworld", P.templeRuins, 200, -100, 900, false),
	zone("Catacombs", "Sealed Catacombs", "Overworld", P.catacombs, 150, -300, 900, false),
	zone("CrystalMineGate", "Crystal Mine Gate", "Overworld", P.crystalMineGate, 150, -300, 900, false),
	zone("DawnMeadow", "Dawn Meadow", "Overworld", V2(0, 0), W.DAWN_MEADOW_R, -100, 1400, true),
	zone("Wilds", "The Wildlands", "Overworld", V2(0, 0), W.PLAY_HALF, -100, 2400, false),
}

-- Flat build pads (terrain flattened to the local ground at the centre plus `raise`, then blended out over `blend`
-- studs) so the later wave of architecture builders find level ground. The castle stands on a plateau whose cliff face
-- carries the Great Waterfall. Solarian comes before the castle so the castle's plateau wins where their blends meet;
-- its terrace stands at the height road 1 reaches beside it on the climb to the castle, so the sanctum ramp meets the road.
export type Pad = { id: string, c: Vector2, r: number, blend: number, raise: number }
W.PADS = {
	{ id = "Solarian", c = V2(1855, -1445), r = 310, blend = 180, raise = 38.5 },
	{ id = "Castle", c = P.castle, r = 200, blend = 80, raise = 110 },
	{ id = "WorldTree", c = P.worldTree, r = 450, blend = 200, raise = 60 },
	{ id = "Cinderhold", c = P.cinderhold, r = 510, blend = 200, raise = -20 },
	{ id = "Noctis", c = V2(-3678, 436), r = 470, blend = 150, raise = 16 },
	{ id = "HilltopShrine", c = P.hilltopShrine, r = 90, blend = 60, raise = 30 },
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
	{ id = "GreatWaterfall", c = V2(1797, -2215), r = 130 },
	{ id = "WorldTree", c = P.worldTree, r = 450 },
	{ id = "Cinderhold", c = P.cinderhold, r = 510 },
	{ id = "Noctis", c = V2(-3678, 436), r = 470 }, -- the cathedral precinct, west of its east-facing ramp
	{ id = "Solarian", c = V2(1855, -1445), r = 310 }, -- the sanctum, south-east of its ramp off the causeway
} :: { Footprint }

-- Water: lakes (centre, radius, bed depth) and rivers (width, centreline from source to mouth). River levels fall
-- downstream; the first river starts in the plunge pool under the Great Waterfall cliff.
export type Lake = { id: string, c: Vector2, r: number, depth: number }
W.LAKES = {
	{ id = "PlungePool", c = V2(1797, -2215), r = 80, depth = 16 },
	{ id = "SilverMouth", c = V2(2200, 4300), r = 280, depth = 20 },
	{ id = "MossHead", c = V2(-3000, -800), r = 200, depth = 16 },
	{ id = "MossMouth", c = V2(-800, 4900), r = 300, depth = 20 },
	{ id = "MirrorTarn", c = V2(900, 2700), r = 170, depth = 14 },
} :: { Lake }
export type River = { id: string, width: number, depth: number, points: { Vector2 } }
W.RIVERS = {
	{
		id = "Silverrun",
		width = 46,
		depth = 9,
		points = {
			V2(1797, -2215),
			V2(1900, -2400), -- bends away so the river skirts the castle plateau
			V2(2400, -2150),
			V2(2350, -1500),
			V2(2400, -700),
			V2(2200, 0),
			V2(2000, 700),
			V2(1650, 1750),
			V2(1500, 2600),
			V2(1900, 3500),
			V2(2200, 4300),
		},
	},
	{
		id = "Mossrun",
		width = 38,
		depth = 8,
		points = {
			V2(-3000, -800),
			V2(-2900, 0),
			V2(-2700, 800),
			V2(-2900, 1800),
			V2(-2300, 2800),
			V2(-1500, 3600),
			V2(-800, 4900),
		},
	},
} :: { River }

-- Dirt roads (width, polyline) joining the hub avenues to the villages and landmarks; no foliage grows on them.
W.ROADS = {
	-- the royal causeway: straight up the castle's axis to its gate (south-west face), ramped onto the plateau
	{ width = 20, points = { V2(389, -389), P.hilltopShrine, V2(1300, -1300), V2(1880, -1880) } },
	{ -- to the tree's west ramp, swinging north of the root tip that lands in front of it
		width = 20,
		points = { V2(550, 0), P.templeRuins, V2(2000, 100), V2(3380, 42), V2(3432, 26), V2(3447, 0) },
	},
	{ width = 18, points = { V2(2000, 100), V2(2400, 500), P.villageAshford } },
	{ width = 20, points = { V2(0, 550), V2(0, 1100), P.sealCircleSouth, P.villageRiverbend } },
	{ width = 20, points = { V2(-550, 0), V2(-1200, 200), P.villageMillbrook } },
	{ width = 18, points = { V2(-1200, 200), V2(-1000, 600), P.wellHouse } },
	{ width = 20, points = { V2(0, -560), V2(-300, -1200), P.villagePinehollow } },
	-- Cinderhold road: from the west gate past the western seal circle, then on the keep's axis to the foot of its
	-- ramp; the north road starts on the mesa above the hub's cliff, so it cannot be the way there
	{
		width = 20,
		points = { V2(-550, 0), P.sealCircleWest, P.cinderhold + V2(520, 520), P.cinderhold + V2(255, 255) },
	},
	-- the Pilgrim Road west: Millbrook to the foot of the Noctis cathedrals' ramp, fording the Mossrun
	{ width = 20, points = { P.villageMillbrook, V2(-3352, 560) } },
} :: { { width: number, points: { Vector2 } } }

-- Waystones (Waystones system): id, label, (x, z), layer. Overworld stones stand on the terrain surface; underground
-- ones on their pocket's floor. "Hub" is the gazebo pedestal (HubLayout.GAZEBO), the only stone unlocked from the start.
export type WaystoneSite = { id: string, label: string, at: Vector2, layer: string }
W.WAYSTONES = {
	{ id = "Hub", label = "Aevrathos Spawn", at = V2(0, 0), layer = "Overworld" },
	-- field camp beside the south road (road 4) at its turn, the Golem's southern loop in view
	{ id = "DawnCamp", label = "Dawn Meadow Camp", at = V2(-70, 1180), layer = "Overworld" },
	{ id = "HilltopShrine", label = "Hilltop Shrine", at = P.hilltopShrine, layer = "Overworld" },
	{ id = "WellHouse", label = "Forest Well", at = P.wellHouse + V2(40, 0), layer = "Overworld" },
	{ id = "StarlightAbyss", label = "Starlight Abyss", at = U.starlightAbyss.c + V2(60, 0), layer = "Underground" },
	-- at the foot of the causeway ramp, beside the road (the plateau edge on the axis is the road itself)
	{ id = "Castle", label = "White Royal Castle", at = P.castle + V2(-460, 340), layer = "Overworld" },
	-- beside the road, outside the caldera rim and the tree's west ramp
	{ id = "Cinderhold", label = "Cinderhold Manor", at = P.cinderhold + V2(420, 380), layer = "Overworld" },
	{ id = "WorldTree", label = "Golden World Tree", at = P.worldTree + V2(-400, -60), layer = "Overworld" },
	{ id = "Millbrook", label = "Millbrook", at = P.villageMillbrook, layer = "Overworld" },
	{ id = "Riverbend", label = "Riverbend", at = P.villageRiverbend, layer = "Overworld" },
	{ id = "Pinehollow", label = "Pinehollow", at = P.villagePinehollow, layer = "Overworld" },
	{ id = "Ashford", label = "Ashford", at = P.villageAshford, layer = "Overworld" },
	{ id = "TempleRuins", label = "Overgrown Temple", at = P.templeRuins + V2(0, 160), layer = "Overworld" },
} :: { WaystoneSite }

-- Frontier lore barriers: the future kingdom beyond each side of the play square (ids from Frontier.REGIONS).
W.FRONTIER = { north = "solarian", east = "cyber", south = "sea", west = "noctis" }

return W
