--!strict
-- Where the landmarks of the environment pass stand, in world studs (x, z): read by their builders in
-- tools/world/MapBuilder, by the client's moods and by LandmarkLayout.spec, which keeps them off the roads and off the
-- Stone Golem's path. Numbers only.
local V2 = Vector2.new

local LandmarkLayout = {}

-- The chained crystal on the road south of the hub: it hovers over the road, held by four pillars on a ring round it.
-- The ring may turn between 82 and 91 degrees: past that a pillar comes too near the road's second leg.
LandmarkLayout.CRYSTAL = {
	centre = V2(426, 1038),
	road = math.rad(35.6), -- the way the road runs under it, from +X to +Z
	lift = 34, -- from the road to its lowest point
	height = 156,
	ring = 60,
	turn = 88,
	base = 12, -- a pillar's base across its corners: its edge keeps 40 from the golem's path
	tops = { 52, 40, 56, 44 }, -- the pillars' heights
}

-- The swamp trail: from the Riverbend road past Mirror Tarn's west shore, through the ribs, to the World Tree road.
LandmarkLayout.SWAMP = {
	points = {
		V2(700, 1105),
		V2(695, 1200),
		V2(730, 1305),
		V2(820, 1362),
		V2(892, 1415),
		V2(900, 1480),
		V2(896, 1560),
		V2(905, 1650),
		V2(930, 1730),
		V2(1010, 1768),
		V2(1080, 1772),
		V2(1150, 1770),
		V2(1230, 1730),
		V2(1290, 1650),
		V2(1380, 1590),
		V2(1460, 1540),
		V2(1530, 1500),
	},
	width = 16,
	clear = 9, -- nothing a rider can bump into stands this near the middle of the path
	ribs = V2(1080, 1772), -- the ribcage's middle; it lies along X
	moodFar = 150, -- studs from the path where its mist begins, and where it is full
	moodNear = 40,
}

-- The giant clovers beside the trail: place, stem height, radius of a leaf's lobe, and how near they stand:
-- 2 beside the path with a lit rim, 1 beside the path, 0 behind.
LandmarkLayout.CLOVERS = {
	{ at = V2(913.5, 1481), height = 25, lobe = 3.2, kind = 2 },
	{ at = V2(886, 1492), height = 23, lobe = 2.9, kind = 2 },
	{ at = V2(911, 1463), height = 20, lobe = 2.3, kind = 1 },
	{ at = V2(912, 1512), height = 28, lobe = 3.2, kind = 1 },
	{ at = V2(944, 1487), height = 34, lobe = 4.4, kind = 0 },
	{ at = V2(872, 1438), height = 26, lobe = 3.4, kind = 0 },
	{ at = V2(874, 1532), height = 31, lobe = 4.0, kind = 0 },
	{ at = V2(909, 1536), height = 33, lobe = 4.2, kind = 0 },
	{ at = V2(924, 1482), height = 9, lobe = 1.7, kind = 0 },
	{ at = V2(878, 1513), height = 10, lobe = 1.9, kind = 0 },
}

function LandmarkLayout.crystalPillars(): { Vector2 }
	local c = LandmarkLayout.CRYSTAL
	local out = {}
	for i = 0, 3 do
		local a = math.rad(c.turn + i * 90)
		table.insert(out, c.centre + V2(math.cos(a), math.sin(a)) * c.ring)
	end
	return out
end

-- Studs from (x, z) to a line of points; `closed` joins its last point to the first.
function LandmarkLayout.distance(points: { Vector2 }, x: number, z: number, closed: boolean?): number
	local p, best = V2(x, z), math.huge
	for i = 1, if closed then #points else #points - 1 do
		local a = points[i]
		local ab = points[i % #points + 1] - a
		local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		best = math.min(best, (p - a - ab * t).Magnitude)
	end
	return best
end

-- Two places with an air of their own (Ambience/Moods): full within `near` studs of the centre, gone at `far`.
LandmarkLayout.AIR = {
	Vale = { centre = V2(-1267, 312), near = 300, far = 480 },
	Tarn = { centre = V2(1050, 1600), near = 130, far = 260 },
}

-- How far the air of `id` is up at (x, z), 0..1.
function LandmarkLayout.air(id: string, x: number, z: number): number
	local air = LandmarkLayout.AIR[id]
	return math.clamp((air.far - (V2(x, z) - air.centre).Magnitude) / (air.far - air.near), 0, 1)
end

-- How far the swamp trail's mist is up at (x, z), 0..1.
function LandmarkLayout.swampMist(x: number, z: number): number
	local swamp = LandmarkLayout.SWAMP
	local away = LandmarkLayout.distance(swamp.points, x, z)
	return math.clamp((swamp.moodFar - away) / (swamp.moodFar - swamp.moodNear), 0, 1)
end

return LandmarkLayout
