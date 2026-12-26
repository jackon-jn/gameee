--!strict
-- Headless spec for breath, rings and moorings (`lune run test`).
local SeaLayout = require(script.Parent.SeaLayout)
local SwimConfig = require(script.Parent.SwimConfig)

return function()
	-- breath
	local oxygen = SwimConfig.OXYGEN
	for _ = 1, 1000 do
		oxygen = SwimConfig.breathe(oxygen, true, SwimConfig.TICK)
	end
	assert(oxygen == 0, "breath runs out and stops at zero")
	assert(SwimConfig.breathe(0, false, SwimConfig.REFILL) == SwimConfig.OXYGEN, "refills in REFILL seconds")
	assert(SwimConfig.danger(SwimConfig.LOW) == 0 and SwimConfig.danger(0) == 1, "the red edge grows below LOW")
	assert(SwimConfig.SHOW_BELOW < SwimConfig.OXYGEN and SwimConfig.LOW < SwimConfig.OXYGEN, "breath marks")

	-- a dive to the Inkdeep's floor and back fits in one breath with a spin dash whenever it is ready
	local deepest = SeaLayout.SEA_Y - SeaLayout.INKDEEP.steps[3].y
	assert(deepest * 2 / 16 < SwimConfig.OXYGEN, "the floor can be reached and left on one breath")

	-- leaping
	assert(SwimConfig.leaps(2, Vector3.new(0, 1, 0)), "straight up near the surface leaps")
	assert(not SwimConfig.leaps(20, Vector3.new(0, 1, 0)), "too deep")
	assert(not SwimConfig.leaps(2, Vector3.new(0, 0, 1)), "level push")

	-- rings hang in open water
	for i, ring in SwimConfig.RINGS do
		local floor = SeaLayout.groundAt(ring.at.X, ring.at.Z)
		assert(ring.at.Y - floor > SwimConfig.RING_RADIUS + 2, `ring {i} touches the bed ({floor})`)
		assert(ring.at.Y < SeaLayout.SEA_Y - 5, `ring {i} stands out of the water`)
		assert(math.abs(ring.dir.Magnitude - 1) < 1e-4, `ring {i}: direction`)
		local reach = SwimConfig.RING_SPEED / 2 * SwimConfig.RING_TIME -- the push fades evenly
		local after = SwimConfig.RINGS[i + 1]
		if after and after.dir:Dot(ring.dir) > 0 and (after.at - ring.at).Magnitude < 150 then
			assert((after.at - ring.at).Magnitude <= reach * 1.15, `ring {i} does not reach the next`)
		end
	end

	-- skiffs float at their moorings and stay in the sea
	for i, mooring in SwimConfig.MOORINGS do
		if mooring.at.Y > SeaLayout.HALF - 200 then -- groundAt knows only the Southern Sea
			local floor = SeaLayout.groundAt(mooring.at.X, mooring.at.Y)
			assert(SeaLayout.SEA_Y - floor > SwimConfig.BOAT_DRAFT, `mooring {i} is too shallow ({floor})`)
		end
		assert(SwimConfig.sails(mooring.at.X, mooring.at.Y), `mooring {i} is out of bounds`)
	end
	-- the west coast is a lane with a skiff at both ends of its route; its edge, its ends and the shore are out
	local lane, west = SwimConfig.WEST_LANE, 0
	for _, mooring in SwimConfig.MOORINGS do
		west += if mooring.at.X < lane.east and mooring.at.Y < lane.south then 1 else 0
	end
	assert(west == 2, "a skiff at the Ember Landing and one at the Mossmouth")
	for z = lane.north + 1, lane.south - 1, 50 do
		assert(SwimConfig.sails(lane.east - 1, z), `the west lane is broken at {z}`)
		assert(not SwimConfig.sails(SeaLayout.WEST + SwimConfig.BOAT_EDGE, z), `the west edge is open at {z}`)
	end
	assert(not SwimConfig.sails(lane.east - 1, lane.north), "the lane ends in the north")
	assert(not SwimConfig.sails(lane.east - 1, lane.south), "the lane ends before the sandbar")
	assert(
		not SwimConfig.sails(lane.east, 0) and not SwimConfig.sails(SeaLayout.EAST - 100, 0),
		"land and the east are out"
	)
	assert(not SwimConfig.sails(0, 0) and not SwimConfig.sails(0, SeaLayout.SOUTH), "land and the edge are out")
	for t = 0, 20 do
		local rise = SwimConfig.wave(t, 100 * t, 50 * t)
		assert(math.abs(rise) <= SwimConfig.WAVE_HEIGHT, "the swell stays small")
	end
end
