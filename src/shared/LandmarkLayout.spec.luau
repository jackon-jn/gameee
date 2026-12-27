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
end
