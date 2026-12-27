--!strict
-- The landmarks of the environment pass keep clear of the roads, the Stone Golem's path and each other.
local LandmarkLayout = require(script.Parent.LandmarkLayout)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local distance = LandmarkLayout.distance
	local golem = WorldLayout.GOLEM.circuit
	local function toRoads(p: Vector2): number
		local best = math.huge
		for _, road in WorldLayout.ROADS do
			best = math.min(best, distance(road.points, p.X, p.Y))
		end
		return best
	end
	assert(distance({ Vector2.zero, Vector2.new(10, 0) }, 14, 3) == 5, "distance: past the end")
	assert(distance({ Vector2.zero, Vector2.new(10, 0), Vector2.new(10, 10) }, 4, 5) == 5, "distance: open")
	assert(distance({ Vector2.zero, Vector2.new(10, 0), Vector2.new(10, 10) }, 5, 5, true) < 0.01, "distance: closed")

	local crystal = LandmarkLayout.CRYSTAL
	assert(toRoads(crystal.centre) < 2, "the crystal hangs over the road")
	assert(crystal.turn >= 82 and crystal.turn <= 91, "the ring of pillars is turned too far")
	for i, p in LandmarkLayout.crystalPillars() do
		local free = distance(golem, p.X, p.Y, true)
		assert(free >= 45, `pillar {i}: {free} from the golem's path`)
		assert(free - crystal.base / 2 >= 40, `pillar {i}: its base is in the golem's way`)
		assert(toRoads(p) >= 30, `pillar {i}: {toRoads(p)} from the road`)
		assert(crystal.tops[i] >= 40, `pillar {i}: its chain hangs low over the road`)
	end

	local swamp = LandmarkLayout.SWAMP
	local trail: { Vector2 } = swamp.points
	assert(toRoads(trail[1]) < 12 and toRoads(trail[#trail]) < 12, "the swamp trail starts and ends on a road")
	for _, lake in WorldLayout.LAKES do
		local free = distance(trail, lake.c.X, lake.c.Y) - lake.r - swamp.width / 2
		assert(free >= 10, `the swamp trail runs {free} from the water of {lake.id}`)
	end
	for _, boss in WorldLayout.MINIBOSSES do
		local free = distance(trail, boss.home.X, boss.home.Y) - boss.roam
		assert(free >= 10, `the swamp trail runs {free} from where {boss.id} roams`)
	end
	assert(distance(trail, swamp.ribs.X, swamp.ribs.Y) < 1, "the trail runs through the ribs")
	assert(LandmarkLayout.swampMist(swamp.ribs.X, swamp.ribs.Y) == 1, "mist: full between the ribs")
	assert(LandmarkLayout.swampMist(0, 0) == 0, "mist: none in the capital")
	local places: { [string]: string } = { Vale = "GoldenVale", Tarn = "MirrorTarn" }
	for id, zoneId in places do
		local air = LandmarkLayout.AIR[id]
		for _, zone in WorldLayout.ZONES do
			local centre = (zone.min + zone.max) / 2
			local off = (Vector2.new(centre.X, centre.Z) - air.centre).Magnitude
			assert(zone.id ~= zoneId or off < 1, `{zoneId} has moved: move the air of {id} with it`)
		end
		assert(LandmarkLayout.air(id, air.centre.X, air.centre.Y) == 1, `air of {id}: full in the middle`)
		assert(LandmarkLayout.air(id, air.centre.X + air.far, air.centre.Y) == 0, `air of {id}: gone outside`)
		assert(LandmarkLayout.air(id, 0, 0) == 0, `air of {id}: none in the capital`)
	end
	for i, clover in LandmarkLayout.CLOVERS do
		local off = distance(trail, clover.at.X, clover.at.Y)
		assert(off >= swamp.clear + 1, `clover {i} stands {off} from the middle of the path`)
	end
end
