--!strict
-- Checks that a storm lifts who it caught without a jump and has them on the floor when the blow falls.
local StormLift = require(script.Parent.StormLift)
local WeaponPowers = require(script.Parent.WeaponPowers)

return function()
	assert(StormLift.spot(1, 3) == Vector3.zero, "the first one hangs in the eye")
	assert((StormLift.spot(2, 3) - StormLift.spot(3, 3)).Magnitude > 3, "the others hang apart")
	for id, power in WeaponPowers.DATA :: { [string]: any } do
		local storm = power.burst and power.burst.storm
		if storm then
			local delay = storm.delay
			assert(delay >= StormLift.PULL + StormLift.RISE + StormLift.SLAM + 0.2, `{id}: they hang in the air first`)
			local _, before = StormLift.pose(StormLift.PULL, delay)
			local _, top = StormLift.pose(delay - StormLift.SLAM, delay)
			local pull, floor, flat = StormLift.pose(delay, delay)
			local held, up = StormLift.pose(StormLift.STAFF, delay)
			assert(held == 1 and up == 1, `{id}: in the middle before the staff forms`)
			assert(before == 0 and top == 1, `{id}: dragged in, then thrown up`)
			assert(pull == 1 and floor == 0 and flat == 1, `{id}: on the floor as the blow falls`)
			local _, _, last = StormLift.pose(delay + StormLift.DOWN + StormLift.UP, delay)
			assert(last < 1e-6, `{id}: stands again`)
			local old = 0
			for t = 0, delay + 1, 1 / 60 do
				local _, high = StormLift.pose(t, delay)
				assert(math.abs(high - old) < 0.25, `{id}: no jump at {t}`)
				old = high
			end
		end
	end
end
