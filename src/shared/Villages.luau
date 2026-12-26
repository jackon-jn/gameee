--!strict
-- The four villages (pure data): who lives there, its roof, when its people are about and where they stand (their
-- words are in VillagerLines). Keys are WorldLayout.POI names
-- (docs/spec/PHASE1.md). Spots are world X and Z on walkable ground: the builder and the people read the same ones, so a
-- home's spot is its door and a stall's spot is where its keeper stands. Heights come from a ray onto the ground.
local WorldLayout = require(script.Parent.WorldLayout)

export type Village = {
	race: string,
	accent: Color3, -- banners, doors, lantern glass, the map point
	roof: string,
	hours: { wake: number, work: number, sleep: number }, -- WorldClock hours, 0 to 24
	centre: Vector2,
	radius: number, -- every spot lies inside this
	meeting: Vector2,
	homes: { Vector2 },
	work: { Vector2 },
	stalls: { Vector2 },
	guards: { Vector2 },
}

local RADIUS = 160

-- World positions from offsets round a village's centre (x east, z south).
local function around(centre: Vector2, offsets: { { number } }): { Vector2 }
	local spots = {}
	for i, o in offsets do
		spots[i] = centre + Vector2.new(o[1], o[2])
	end
	return spots
end

local millbrook = WorldLayout.POI.villageMillbrook
local pinehollow = WorldLayout.POI.villagePinehollow
local riverbend = WorldLayout.POI.villageRiverbend
local ashford = WorldLayout.POI.villageAshford

local Villages: { [string]: Village } = {
	villageMillbrook = {
		race = "humans",
		accent = Color3.fromRGB(226, 186, 74), -- wheat yellow
		roof = "steep thatch over timber gables",
		hours = { wake = 5, work = 7, sleep = 21 },
		centre = millbrook,
		radius = RADIUS,
		meeting = millbrook + Vector2.new(10, 14),
		homes = around(millbrook, { { -74, -46 }, { -30, -78 }, { 36, -70 }, { 84, -30 }, { 70, 58 }, { -62, 62 } }),
		-- the mill, the bakery, the inn and three places in the wheat
		work = around(millbrook, { { -8, -30 }, { 46, -8 }, { -42, 6 }, { -110, 24 }, { -96, 88 }, { -128, -20 } }),
		stalls = around(millbrook, { { 30, 34 }, { 6, 46 }, { -20, 38 } }),
		guards = around(millbrook, { { 118, -50 }, { -118, -34 } }),
	},
	villagePinehollow = {
		race = "elves and fairies",
		accent = Color3.fromRGB(226, 160, 60), -- amber
		roof = "tall curved moss roofs with pointed tips",
		hours = { wake = 8, work = 10, sleep = 2 },
		centre = pinehollow,
		radius = RADIUS,
		meeting = pinehollow + Vector2.new(16, 42),
		-- at the feet of the five house trees, and one under the mother tree's gallery
		homes = around(pinehollow, { { 61, 22 }, { 8, 55 }, { -63, 36 }, { -50, -34 }, { 37, -65 }, { -38, 4 } }),
		work = around(pinehollow, { { 44, -8 }, { -14, -46 }, { -86, -4 }, { -22, 90 }, { 96, -30 } }),
		stalls = around(pinehollow, { { 40, 58 }, { -6, 70 } }),
		guards = around(pinehollow, { { 40, 118 }, { 58, 112 } }),
	},
	villageRiverbend = {
		race = "beastfolk",
		accent = Color3.fromRGB(52, 140, 132), -- teal
		roof = "low overturned-boat roofs of tarred plank",
		hours = { wake = 4, work = 5, sleep = 20 },
		centre = riverbend,
		radius = RADIUS,
		meeting = riverbend + Vector2.new(0, -18),
		homes = around(riverbend, { { -72, -20 }, { -48, 30 }, { -6, 48 }, { 44, 38 }, { 76, -6 }, { 56, -54 } }),
		work = around(riverbend, { { -92, 46 }, { -24, 82 }, { 24, 84 }, { 92, 44 }, { -40, -52 } }),
		stalls = around(riverbend, { { -20, -38 }, { 16, -40 }, { 34, -14 } }),
		guards = around(riverbend, { { -112, -32 }, { -112, -5 } }),
	},
	villageAshford = {
		race = "dwarves",
		accent = Color3.fromRGB(190, 108, 52), -- copper orange
		roof = "flat slate slabs weighted with stone",
		hours = { wake = 6, work = 6, sleep = 23 },
		centre = ashford,
		radius = RADIUS,
		meeting = ashford + Vector2.new(0, 28),
		-- the forge stands on the centre; the houses close a ring round it
		homes = around(ashford, { { -64, -30 }, { -26, -68 }, { 34, -64 }, { 68, -16 }, { 52, 50 }, { -48, 54 } }),
		work = around(ashford, { { 0, 16 }, { -20, -6 }, { 22, -8 }, { 92, 20 }, { 90, 52 } }),
		stalls = around(ashford, { { -22, 48 }, { 16, 52 } }),
		guards = around(ashford, { { -55, -96 }, { -77, -80 } }),
	},
}

return Villages
