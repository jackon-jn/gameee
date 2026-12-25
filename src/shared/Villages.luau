--!strict
-- The four villages (pure data): who lives there, how the place looks, how its people talk, when they are about, how
-- they answer a player who keeps order or sows chaos, and where they stand. Keys are WorldLayout.POI names
-- (docs/spec/PHASE1.md). Spots are world X and Z on walkable ground: the builder and the people read the same ones, so a
-- home's spot is its door and a stall's spot is where its keeper stands. Heights come from a ray onto the ground.
local WorldLayout = require(script.Parent.WorldLayout)

export type Village = {
	race: string,
	accent: Color3, -- banners, doors, lantern glass, the map point
	roof: string,
	wall: string,
	materials: { string },
	speech: { style: string, greeting: string },
	hours: { wake: number, work: number, sleep: number }, -- WorldClock hours, 0 to 24
	toOrder: string,
	toChaos: string,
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
		wall = "limewashed plaster in a dark timber frame",
		materials = { "thatch", "timber", "plaster", "fieldstone" },
		speech = {
			style = "plain and hearty, talks about weather and bread",
			greeting = "Morning. Mill's turning, so all's well.",
		},
		hours = { wake = 5, work = 7, sleep = 21 },
		toOrder = "Waves you over and offers a meal at the table.",
		toChaos = "Shutters close; the miller calls for the guard.",
		centre = millbrook,
		radius = RADIUS,
		meeting = millbrook + Vector2.new(10, 14),
		homes = around(millbrook, { { -74, -46 }, { -52, -72 }, { 36, -70 }, { 90, -30 }, { 70, 58 }, { -62, 62 } }),
		-- the mill, the bakery, the inn and three places in the wheat
		work = around(millbrook, { { -8, -30 }, { 44, 0 }, { -42, 18 }, { -110, 34 }, { -96, 88 }, { -128, -23 } }),
		stalls = around(millbrook, { { 30, 34 }, { 6, 46 }, { -14, 52 } }),
		guards = around(millbrook, { { 118, -66 }, { -118, -44 } }),
	},
	villagePinehollow = {
		race = "elves and fairies",
		accent = Color3.fromRGB(226, 160, 60), -- amber
		roof = "tall curved moss roofs with pointed tips",
		wall = "woven living wood round the trunk",
		materials = { "bark", "moss", "woven wood", "amber glass" },
		speech = {
			style = "slow and formal, names the trees and seasons",
			greeting = "The pines saw you coming, traveller.",
		},
		hours = { wake = 8, work = 10, sleep = 2 },
		toOrder = "Lights a second lantern and shares a path through the boughs.",
		toChaos = "Voices stop; rope bridges are drawn up until you leave.",
		centre = pinehollow,
		radius = RADIUS,
		meeting = pinehollow + Vector2.new(16, 42),
		-- at the doors of the five house trees and of the mother tree, which stands north of the waystone's square
		homes = around(pinehollow, { { 66, 24 }, { 8, 56 }, { -66, 38 }, { -53, -36 }, { 41, -71 }, { -4, -46 } }),
		work = around(pinehollow, { { 44, -8 }, { -30, -14 }, { -86, -4 }, { -22, 90 }, { 96, -30 } }),
		stalls = around(pinehollow, { { 40, 58 }, { -14, 66 } }),
		guards = around(pinehollow, { { 40, 112 }, { 62, 106 } }),
	},
	villageRiverbend = {
		race = "beastfolk",
		accent = Color3.fromRGB(52, 140, 132), -- teal
		roof = "low overturned-boat roofs of tarred plank",
		wall = "weathered boards on stilts",
		materials = { "driftwood", "tarred plank", "rope", "river stone" },
		speech = {
			style = "quick and joking, everything is a bargain",
			greeting = "Ho there! Buying, selling or just dripping?",
		},
		hours = { wake = 4, work = 5, sleep = 20 },
		toOrder = "Cuts the price and saves you the good catch.",
		toChaos = "Doubles the price and pushes the boats off the bank.",
		centre = riverbend,
		radius = RADIUS,
		meeting = riverbend + Vector2.new(0, -18),
		homes = around(riverbend, { { -70, -30 }, { -56, 22 }, { -6, 40 }, { 44, 38 }, { 76, -6 }, { 56, -54 } }),
		work = around(riverbend, { { -92, 46 }, { -30, 90 }, { 24, 91 }, { 92, 44 }, { -52, -52 } }),
		stalls = around(riverbend, { { -20, -38 }, { 16, -40 }, { 34, -2 } }),
		guards = around(riverbend, { { -112, -32 }, { -112, -5 } }),
	},
	villageAshford = {
		race = "dwarves",
		accent = Color3.fromRGB(190, 108, 52), -- copper orange
		roof = "flat slate slabs weighted with stone",
		wall = "thick cut stone set half into the ground",
		materials = { "cut stone", "slate", "iron", "black oak" },
		speech = { style = "blunt and short, counts and measures", greeting = "State your business. Quickly." },
		hours = { wake = 6, work = 6, sleep = 23 },
		toOrder = "Nods, opens the forge and calls you by name.",
		toChaos = "Bars the doors and stands shoulder to shoulder.",
		centre = ashford,
		radius = RADIUS,
		meeting = ashford + Vector2.new(-16, 8),
		-- two groups of three houses face each other across the road; the forge stands behind the waystone's square
		homes = around(ashford, { { -9, -36 }, { -28, -61 }, { -48, -87 }, { -35, -24 }, { -54, -49 }, { -74, -75 } }),
		work = around(ashford, { { 8, 20 }, { 17, 13 }, { 2, 43 }, { 72, 4 }, { 92, -14 } }),
		stalls = around(ashford, { { 34, -14 }, { 30, -36 } }),
		guards = around(ashford, { { -64, -99 }, { -77, -90 } }),
	},
}

return Villages
