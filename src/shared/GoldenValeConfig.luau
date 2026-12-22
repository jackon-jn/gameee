--!strict
-- The Golden Vale (docs/MVP-SPEC.md, Golden Vale): the meadow west of the hub, around Millbrook. Every position and size the
-- builder (tools/world/MapBuilder/GoldenVale.luau) uses, plus lift(), the rolling hills WorldHeight adds to the ground,
-- and the client's drifting air and clouds (Systems/Breeze). Pure data and math; x and z are world studs.
local GoldenValeConfig = {}

export type Hill = { x: number, z: number, r: number, h: number }
export type Site = { x: number, z: number, scale: number }

-- Smooth round hills with flat grass between them: long clear slopes to run and surf down. The spec keeps
-- every slope the hills add under 25 degrees.
GoldenValeConfig.HILLS = {
	{ x = -1050, z = 5, r = 180, h = 35 }, -- the windmill's hill
	{ x = -1000, z = -240, r = 190, h = 30 },
	{ x = -950, z = 470, r = 150, h = 22 },
	{ x = -880, z = 740, r = 160, h = 26 }, -- the far windmill's hill
	{ x = -1410, z = -190, r = 170, h = 30 },
} :: { Hill }

-- Flat ground the hills must leave alone: { from, to } studs past the edge over which the lift grows from 0 to full.
GoldenValeConfig.ROAD_EASE = { 8, 140 }
GoldenValeConfig.PAD_EASE = { 5, 140 }
GoldenValeConfig.GOLEM_EASE = { 10, 140 }

-- The Pilgrim Road leaves the village west through the arch; the pillars stand either side of it and of the low sun.
GoldenValeConfig.PILLARS = {
	{ x = -1475, z = 158, wide = 0.75, tall = 1.2 }, -- scales of the kit's 200-stud mesa
	{ x = -1485, z = 545, wide = 0.78, tall = 1.05 },
}
GoldenValeConfig.ARCH = { x = -1475, z = 347.5, half = 46, rise = 66, rocks = 13, rock = 32 } -- half span and crown height
GoldenValeConfig.WINDMILLS = {
	{ x = -1050, z = 8, scale = 1.25 },
	{ x = -888, z = 742, scale = 1.05 },
} :: { Site }
GoldenValeConfig.SAIL_SPIN = 20 -- degrees per second
GoldenValeConfig.SAIL_RANGE = 1400 -- studs from the camera within which the sails turn

GoldenValeConfig.PLAZA = { x = -1267, z = 312, r = 38 } -- packed-dirt square round the waystone; NPCs stand here
GoldenValeConfig.HOUSES = { -- half-timbered, doors toward the plaza (`door` is the z side)
	{ x = -1222, z = 250, w = 30, d = 22, door = 1 },
	{ x = -1290, z = 236, w = 26, d = 20, door = 1 },
	{ x = -1350, z = 266, w = 24, d = 20, door = 1 },
}
-- Kit props round the plaza, clear of the road through it: `yaw` in degrees.
GoldenValeConfig.PROPS = {
	{ asset = "Cart_A", x = -1246, z = 277, yaw = 25 },
	{ asset = "Cart_A", x = -1318, z = 300, yaw = -70 },
	{ asset = "HayBale_A", x = -1309, z = 286, yaw = 10 },
	{ asset = "Crates_A", x = -1262, z = 268, yaw = -15 },
	{ asset = "Barrels_A", x = -1272, z = 256, yaw = 0 },
	{ asset = "MarketStall_A", x = -1286, z = 286, yaw = 180 },
	{ asset = "BrokenStoneWall", x = -1190, z = 268, yaw = 65 },
	{ asset = "BrokenStoneWall", x = -1192, z = 244, yaw = 95 },
	{ asset = "Fence_A", x = -1256, z = 236, yaw = 90 },
	{ asset = "Fence_A", x = -1320, z = 246, yaw = 90 },
}
-- Round clumped trees in groups, along the road and on the hills' shoulders (never on the crests: those stay open).
GoldenValeConfig.GROVES = {
	{ x = -905, z = 95, n = 5 },
	{ x = -960, z = 290, n = 6 },
	{ x = -1110, z = 110, n = 4 },
	{ x = -860, z = -90, n = 5 },
	{ x = -1150, z = -35, n = 6 },
	{ x = -900, z = 430, n = 5 },
	{ x = -1120, z = 600, n = 6 },
	{ x = -1420, z = -40, n = 5 },
}
GoldenValeConfig.GROVE_R = 34

-- Client air (Systems/Breeze). Rates are per second on the Ultra tier; lower tiers scale them by VisualDirection.TIERS.motes.
GoldenValeConfig.LEAVES = { rate = 5, runRate = 14, runSpeed = 60, burst = 18 }
GoldenValeConfig.HERO_CLOUDS = {
	enabled = true, -- off: only the engine's Clouds layer
	count = 7,
	bands = 3, -- long thin streaks low on the horizon
	distance = 2600, -- studs from the camera
	drift = 0.12, -- degrees per second round the horizon
	dayFrom = 6, -- ClockTimes between which they show: the night sky belongs to the stars
	dayTo = 18.8,
	hideCover = 0.8, -- storm and night skies (Clouds.Cover at or above this) take them away
}

local function smooth(a: number, b: number, v: number): number
	local t = math.clamp((v - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function segment(x: number, z: number, a: Vector2, b: Vector2): number
	local dx, dz = b.X - a.X, b.Y - a.Y
	local t = math.clamp(((x - a.X) * dx + (z - a.Y) * dz) / (dx * dx + dz * dz), 0, 1)
	return math.sqrt((x - a.X - dx * t) ^ 2 + (z - a.Y - dz * t) ^ 2)
end

-- Studs the hills add to the ground at (x, z). `layout` is the WorldLayout module: its roads, pads and the Golem's
-- circuit stay exactly as they were.
function GoldenValeConfig.lift(x: number, z: number, layout: any): number
	local lift = 0
	for _, hill in GoldenValeConfig.HILLS do
		local d2 = (x - hill.x) ^ 2 + (z - hill.z) ^ 2
		if d2 < hill.r * hill.r then
			lift += hill.h * (1 - smooth(0, hill.r, math.sqrt(d2)))
		end
	end
	if lift == 0 then
		return 0
	end
	local ease = GoldenValeConfig.ROAD_EASE
	for _, road in layout.ROADS do
		for i = 1, #road.points - 1 do
			local edge = segment(x, z, road.points[i], road.points[i + 1]) - road.width / 2
			lift *= smooth(ease[1], ease[2], edge)
		end
	end
	ease = GoldenValeConfig.PAD_EASE
	for _, pad in layout.PADS do
		local edge = math.sqrt((x - pad.c.X) ^ 2 + (z - pad.c.Y) ^ 2) - pad.r
		lift *= smooth(ease[1], ease[2], edge)
	end
	ease = GoldenValeConfig.GOLEM_EASE
	local circuit = layout.GOLEM.circuit
	for i, a in circuit do
		lift *= smooth(ease[1], ease[2], segment(x, z, a, circuit[i % #circuit + 1]))
	end
	return lift
end

return GoldenValeConfig
