--!strict
-- Numbers and recipes of the living ecosystem (docs/MVP-SPEC.md, Ecosystem): species, counts, speeds, radii, where
-- they live, and the part-built look a client uses when the Blender kit model is missing. No creature starts a fight:
-- wolves and knights only fight back (`attack`). Times are seconds, distances studs, speeds studs per second.
local Eco = {}

Eco.TICK = 0.2 -- seconds between server decisions
Eco.LEG = 40 -- longest straight leg; every waypoint gets its own ground raycast
Eco.RENDER_R = 650 -- clients animate only creatures this close to the camera
Eco.SMOOTH = 8 -- client easing per second toward the server's position
Eco.CAUGHT_FADE = 1.5 -- seconds a caught stag fades out before it reappears at its herd
Eco.DEAD_RESPAWN = 20 -- seconds an Enemy creature whose Humanoid died stays gone
Eco.LEASH = 70 -- an angry creature fights only players this close to where it was struck
Eco.PACK = 60 -- wolves of the same pack this close to a struck one join it
Eco.CALM = 6 -- seconds without a player it can reach before it calms down and heals; hits alone do not count
Eco.FOLLOW = 0.4 -- seconds a creature holds still after its blow
Eco.MAX_SLOPE_Y = 0.7 -- the ground normal's Y must be at least this (about 45 degrees)

-- How a struck creature fights back. The blow lands `windup` after it stops, on players still in front of it.
export type Attack = {
	source: string, -- Limbs.SOURCES: which limb it hurts
	damage: number,
	range: number, -- flat studs the blow reaches; it stops to strike at START of this
	windup: number,
	cooldown: number, -- seconds from one blow to the next windup
	run: number, -- charge speed; a player walks 16
}

export type Species = {
	id: string,
	groups: number, -- herds, packs or patrol groups
	size: number, -- creatures per group
	zones: { string }, -- WorldLayout.ZONES ids, taken in turn by group (group n: zones[(n - 1) % #zones + 1])
	minOrigin: number, -- keep this far from the world origin (the hub safe meadow)
	walk: number,
	run: number, -- flee or chase speed
	graze: { number }, -- min, max seconds standing
	radius: number, -- wander radius around the group home
	enemy: boolean, -- tagged Enemy and given a Humanoid for the future Combat
	height: number, -- model height, for the server root
	fleeRadius: number?, -- stag: a wolf this close sends it running
	herdRun: number?, -- stag: herd mates this close to a fleeing stag run too
	sight: number?, -- wolf: a stag this close is chased
	catchRadius: number?,
	chaseMax: number?, -- wolf: seconds of chase before it tires
	rest: { number }?, -- wolf: min, max seconds resting
	stalk: number?, -- wolf: a pack in a zone with stag herds keeps its home within this of a herd's home
	villages: { string }?, -- warhorse: WorldLayout.POI ids
	offset: number?, -- warhorse: studs from the village centre
	step: number?, -- knight: patrol waypoint spacing
	lateral: number?, -- knight: share of the road's half width it may stand off the centreline
	altitude: { number }?, -- drake: studs above the ground at the circle's centre
	omega: { number }?, -- drake: radians per second
	attack: Attack?, -- wolf and knight: fights back when struck
}

Eco.SPECIES = {
	Stag = {
		id = "Stag",
		groups = 6,
		size = 5,
		zones = { "RealmSylvana", "DawnMeadow" },
		minOrigin = 700,
		walk = 4,
		run = 19,
		graze = { 4, 10 },
		radius = 70,
		enemy = false,
		height = 10,
		fleeRadius = 90, -- a wolf this close sends the stag running
		herdRun = 130, -- herd mates within this of a fleeing stag run too
	},
	Wolf = {
		id = "Wolf",
		groups = 3,
		size = 3,
		zones = { "RealmNoctis", "RealmSylvana" },
		minOrigin = 1600,
		walk = 6,
		run = 20,
		graze = { 5, 12 },
		radius = 90,
		enemy = true,
		height = 4,
		sight = 110, -- a stag this close is chased: beyond the stag's fleeRadius, so the wolf charges first
		catchRadius = 5,
		chaseMax = 7, -- seconds of chase before the wolf tires
		rest = { 8, 14 }, -- seconds resting after a catch or a tired chase
		stalk = 200,
		attack = { source = "Bite", damage = 8, range = 8, windup = 0.5, cooldown = 1.6, run = 20 } :: Attack,
	},
	Warhorse = {
		id = "Warhorse",
		groups = 4,
		size = 3,
		zones = {},
		minOrigin = 0,
		walk = 4,
		run = 14,
		graze = { 6, 14 },
		radius = 55,
		enemy = false,
		height = 9,
		villages = { "villageMillbrook", "villageRiverbend", "villagePinehollow", "villageAshford" }, -- WorldLayout.POI
		offset = 120, -- studs from the village centre, so the horses graze outside its streets
	},
	Knight = {
		id = "Knight",
		groups = 8, -- patrols; skirmish knights come from Eco.SKIRMISH
		size = 1,
		zones = {},
		minOrigin = 0,
		walk = 5,
		run = 5,
		graze = { 0, 0 },
		radius = 0,
		enemy = true,
		height = 22,
		step = 30, -- patrol waypoint spacing along the road
		lateral = 0.3, -- share of the road's half width a knight may stand off the centreline
		attack = { source = "Blade", damage = 18, range = 14, windup = 0.9, cooldown = 2.5, run = 12 } :: Attack,
	},
	Drake = {
		id = "Drake",
		groups = 4,
		size = 1,
		zones = { "RealmDraconic", "Cinderhold" },
		minOrigin = 0,
		walk = 18,
		run = 18,
		graze = { 0, 0 },
		radius = 150, -- circling radius
		enemy = false,
		height = 24,
		altitude = { 110, 170 }, -- studs above the ground at the circle's centre
		omega = { 0.08, 0.13 }, -- radians per second
	},
} :: { [string]: Species }

-- Faction skirmishes: pairs of knights trade blows at an anchor (x, z), no health involved. Anchors are on the roads
-- between the two realms' lands, never in the hub.
Eco.SKIRMISH = {
	{ at = Vector2.new(-2600, 530), a = "Noctis", b = "Solarian", pairs = 2, gap = 7, spread = 16 }, -- Pilgrim Road ford
	{ at = Vector2.new(1100, -1100), a = "Solarian", b = "Noctis", pairs = 2, gap = 7, spread = 16 }, -- royal causeway
}
Eco.FACTION_COLOR = {
	Noctis = Color3.fromRGB(92, 52, 140),
	Solarian = Color3.fromRGB(230, 190, 80),
} :: { [string]: Color3 }

-- Roads walked by patrol knights (indexes into WorldLayout.ROADS), eight patrols spread over them.
Eco.PATROL_ROADS = { 1, 2, 3, 4, 5, 7, 8, 9 }

-- Client ambience.
export type Flyer = {
	kind: string, -- "wyvern" | "eagle" | "raven"
	centre: Vector2, -- world X, Z of the circle
	radius: number,
	altitude: number, -- world Y
	omega: number, -- radians per second; negative circles the other way
	span: number, -- wingspan in studs
	count: number, -- flyers on this circle, spaced evenly
	tint: Color3,
	time: string?, -- "day" | "night"; nil = always
}
local EMBER_DARK = Color3.fromRGB(46, 34, 40)
Eco.AMBIENT = {
	birdFlocks = 3,
	birdsPerFlock = 7,
	butterflies = 14,
	fireflies = 28,
	moteRange = 70, -- studs round the camera in which butterflies and fireflies hover
	birdRange = 260,
	waterMargin = 45, -- fireflies hover this close to a lake rim or river bank
	spinRange = 250, -- SpitRoast parts spin and ForgeSparks emit only this close to the camera
	spitSpeed = 0.9, -- radians per second
	-- sky life: every flyer circle, one or more per region, drawn only within skyRange of the camera (at most skyMax
	-- flyers at once). The World Tree wyvern's centre is WorldLayout.POI.worldTree * 0.4: nearer than the tree, because
	-- low graphics quality draws only a short way.
	skyRange = 3000, -- flat studs from the camera to a circle's centre within which it is drawn
	skyMax = 10,
	flyers = {
		{
			kind = "wyvern",
			centre = Vector2.new(920, 800),
			radius = 300,
			altitude = 450,
			omega = 0.07,
			span = 120,
			count = 1,
			tint = EMBER_DARK,
		}, -- World Tree
		{
			kind = "wyvern",
			centre = Vector2.new(-2200, -2200),
			radius = 520,
			altitude = 720,
			omega = 0.06,
			span = 140,
			count = 2,
			tint = EMBER_DARK,
		}, -- Cinderhold
		{
			kind = "wyvern",
			centre = Vector2.new(-2541, -1705),
			radius = 260,
			altitude = 330,
			omega = -0.09,
			span = 110,
			count = 1,
			tint = EMBER_DARK,
		}, -- Cinder Scar
		{
			kind = "wyvern",
			centre = Vector2.new(1104, -2669),
			radius = 200,
			altitude = 420,
			omega = 0.1,
			span = 90,
			count = 3,
			tint = Color3.fromRGB(58, 44, 40),
		}, -- Wyvern Roost
		{
			kind = "wyvern",
			centre = Vector2.new(-60, -3006),
			radius = 150,
			altitude = 440,
			omega = -0.08,
			span = 100,
			count = 2,
			tint = Color3.fromRGB(66, 50, 48),
		}, -- Sunken Nave: round its belfry spire, as in the reference's dragons over spires
		{
			kind = "eagle",
			centre = Vector2.new(2150, -2150),
			radius = 380,
			altitude = 950,
			omega = 0.08,
			span = 40,
			count = 2,
			tint = Color3.fromRGB(226, 200, 130),
			time = "day",
		}, -- White Castle
		{
			kind = "raven",
			centre = Vector2.new(-2900, 300),
			radius = 180,
			altitude = 320,
			omega = 0.12,
			span = 7,
			count = 8,
			tint = Color3.fromRGB(14, 14, 18),
		}, -- Noctis
		{
			kind = "wyvern",
			centre = Vector2.new(-2900, 300),
			radius = 600,
			altitude = 800,
			omega = -0.05,
			span = 160,
			count = 1,
			tint = Color3.fromRGB(78, 66, 104), -- moonlit violet: a darker one is lost against the night sky
			time = "night",
		}, -- Noctis
		{
			kind = "eagle",
			centre = Vector2.new(2700, 2400),
			radius = 450,
			altitude = 1500,
			omega = 0.07,
			span = 40,
			count = 2,
			tint = Color3.fromRGB(120, 92, 60),
			time = "day",
		}, -- Sylvana
		{
			kind = "raven",
			centre = Vector2.new(-2008, 2219),
			radius = 150,
			altitude = 260,
			omega = -0.14,
			span = 7,
			count = 6,
			tint = Color3.fromRGB(18, 18, 22),
		}, -- Barrow Camp
	} :: { Flyer },
}

Eco.TAGS = {
	creature = "EcoCreature",
	enemy = "Enemy",
	spit = "SpitRoast",
	sparks = "ForgeSparks",
}

export type Box = {
	size: Vector3,
	offset: Vector3,
	color: Color3,
	material: string?,
	wing: number?,
	faction: boolean?,
}

local function box(sx: number, sy: number, sz: number, x: number, y: number, z: number, color: Color3, extra: any?): Box
	local b: any = { size = Vector3.new(sx, sy, sz), offset = Vector3.new(x, y, z), color = color }
	if extra then
		for k, v in extra do
			b[k] = v
		end
	end
	return b :: Box
end

-- Part-built looks, feet at y 0, facing -Z. `wing` is -1 or 1: the side that flaps.
local C = Color3.fromRGB
local STAG, WOLF, HORSE, STONE, OBS =
	C(120, 200, 230), C(110, 110, 120), C(120, 80, 50), C(120, 118, 125), C(35, 30, 40)
Eco.LOOK = {
	Stag = {
		box(2.4, 2.6, 6, 0, 4.7, 0, STAG, { material = "Glass" }),
		box(1, 3, 1.2, 0, 6.8, -3, STAG),
		box(1.1, 1.1, 2, 0, 8.4, -3.8, STAG),
		box(0.3, 2.6, 0.3, -0.6, 10, -3.4, C(255, 230, 150), { material = "Neon" }),
		box(0.3, 2.6, 0.3, 0.6, 10, -3.4, C(255, 230, 150), { material = "Neon" }),
		box(0.6, 3.4, 0.6, -0.8, 1.7, -2, STAG),
		box(0.6, 3.4, 0.6, 0.8, 1.7, -2, STAG),
		box(0.6, 3.4, 0.6, -0.8, 1.7, 2, STAG),
		box(0.6, 3.4, 0.6, 0.8, 1.7, 2, STAG),
	},
	Wolf = {
		box(1.8, 2, 4.2, 0, 2.8, 0, WOLF),
		box(1.1, 1.1, 1.6, 0, 3.7, -2.8, WOLF),
		box(0.5, 0.5, 1, 0, 3.4, -3.8, C(60, 60, 66)),
		box(0.4, 0.4, 2, 0, 3.2, 3, WOLF),
		box(0.5, 2, 0.5, -0.6, 1, -1.4, WOLF),
		box(0.5, 2, 0.5, 0.6, 1, -1.4, WOLF),
		box(0.5, 2, 0.5, -0.6, 1, 1.4, WOLF),
		box(0.5, 2, 0.5, 0.6, 1, 1.4, WOLF),
	},
	Warhorse = {
		box(2.4, 3, 6.5, 0, 6, 0, HORSE),
		box(1.2, 4, 1.4, 0, 8.6, -3.4, HORSE),
		box(1.1, 1.3, 2.6, 0, 10.4, -4.6, HORSE),
		box(2.6, 0.5, 2.6, 0, 7.7, 0.3, C(150, 40, 40)),
		box(0.5, 0.5, 2.4, 0, 6.6, 4.4, C(40, 30, 25)),
		box(0.9, 4.4, 0.9, -0.8, 2.2, -2.2, HORSE),
		box(0.9, 4.4, 0.9, 0.8, 2.2, -2.2, HORSE),
		box(0.9, 4.4, 0.9, -0.8, 2.2, 2.2, HORSE),
		box(0.9, 4.4, 0.9, 0.8, 2.2, 2.2, HORSE),
	},
	Knight = {
		box(1.8, 5, 1.8, -1.2, 2.5, 0, STONE),
		box(1.8, 5, 1.8, 1.2, 2.5, 0, STONE),
		box(5, 6.5, 3, 0, 8.3, 0, STONE, { faction = true }),
		box(2.6, 2.6, 2.6, 0, 12.9, 0, STONE),
		box(0.7, 0.4, 0.2, 0, 13.1, -1.4, C(255, 120, 40), { material = "Neon" }),
		box(1.6, 5, 1.6, -3.3, 8.8, 0, STONE),
		box(1.6, 5, 1.6, 3.3, 8.8, 0, STONE),
		box(0.5, 0.5, 9, 3.3, 9, -5, C(70, 70, 80), { material = "Metal" }),
		box(0.5, 5.5, 4, -4.4, 8.3, -1, C(50, 50, 60), { faction = true }),
	},
	Drake = {
		box(4, 3.2, 14, 0, 0, 0, OBS),
		box(1.6, 1.6, 6, 0, 1.6, -9, OBS),
		box(2, 1.6, 3, 0, 1.8, -13, OBS),
		box(1.4, 1.4, 12, 0, 0, 12, OBS),
		box(1, 0.2, 14, 0, 2.2, 0, C(255, 90, 20), { material = "Neon" }),
		box(18, 0.4, 8, -11, 1.6, -1, C(60, 40, 45), { wing = -1 }),
		box(18, 0.4, 8, 11, 1.6, -1, C(60, 40, 45), { wing = 1 }),
	},
} :: { [string]: { Box } }
-- Drake looks hover: its model origin is the body centre, not the feet.
Eco.LOOK_HOVER = { Drake = true } :: { [string]: boolean }

Eco.START = 0.75 -- share of the range at which it stops to strike, so stepping back in time avoids the blow

-- True if a blow from `from`, facing `yaw`, reaches a player at `at`: within `range`, no higher or lower than `tall`,
-- and in front (about 70 degrees to each side) unless they stand on top of it.
function Eco.strikes(from: Vector3, yaw: number, at: Vector3, range: number, tall: number): boolean
	local x, z = at.X - from.X, at.Z - from.Z
	local dist = math.sqrt(x * x + z * z)
	if not (dist <= range) or math.abs(at.Y - from.Y) > tall then
		return false
	end
	return dist < 2 or (-math.sin(yaw) * x - math.cos(yaw) * z) / dist > 0.34
end

return Eco
