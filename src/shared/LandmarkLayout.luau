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

return LandmarkLayout
