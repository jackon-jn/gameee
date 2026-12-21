--!strict
-- Checks the Surf numbers and the pure helpers (steering, speed, start rule, ride height).
local SurfConfig = require(script.Parent.SurfConfig)

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4
end

return function()
	local C = SurfConfig
	local fwd = Vector3.new(0, 0, -1)
	assert(C.COAST < C.ACCEL and C.HOP_SPEED > 0 and C.MIN_DEPTH > 0, "number sanity")

	-- steer
	local same = C.steer(fwd, Vector3.zero, 1)
	assert((same - fwd).Magnitude < 1e-4, "zero wish keeps the heading")
	local right = C.steer(fwd, Vector3.new(1, 0, 0), 0.3)
	assert(near(right.Magnitude, 1) and right.Y == 0, "result is a flat unit vector")
	assert(near(math.acos(math.clamp(right:Dot(fwd), -1, 1)), 0.3), "turns by exactly maxTurn when the wish is farther")
	assert(right.X > 0, "turns toward the wish")
	local left = C.steer(fwd, Vector3.new(-1, 0, 0), 0.3)
	assert(left.X < 0, "turns the other way for a wish on the left")
	local exact = C.steer(fwd, Vector3.new(1, 0, 0), 3)
	assert((exact - Vector3.new(1, 0, 0)).Magnitude < 1e-4, "reaches the wish when within maxTurn")
	local back = C.steer(fwd, Vector3.new(0, 0, 1), 0.3)
	assert(near(math.acos(math.clamp(back:Dot(fwd), -1, 1)), 0.3), "opposite wish still turns by maxTurn")
	local tilted = C.steer(Vector3.new(0, 5, -2), Vector3.new(0, 3, -1), 0.3)
	assert(tilted.Y == 0 and near(tilted.Magnitude, 1), "vertical parts are ignored")

	-- nextSpeed
	assert(near(C.nextSpeed(0, true, 0.5), C.ACCEL * 0.5), "accelerates with input")
	assert(C.nextSpeed(C.SPEED - 1, true, 10) == C.SPEED, "clamps to SPEED")
	assert(near(C.nextSpeed(30, false, 0.5), 30 - C.COAST * 0.5), "coasts down without input")
	assert(C.nextSpeed(1, false, 10) == 0, "clamps to 0")

	-- canStart
	assert(C.canStart(C.MIN_DEPTH, 0), "exactly the minimum depth starts")
	assert(not C.canStart(C.MIN_DEPTH - 0.1, 0), "too shallow does not start")
	assert(C.canStart(20, C.START_TOLERANCE) and C.canStart(20, -C.START_TOLERANCE), "gap limit is inclusive")
	assert(not C.canStart(20, C.START_TOLERANCE + 0.1) and not C.canStart(20, -C.START_TOLERANCE - 0.1), "gap too big")

	-- rideOffset
	assert(near(C.rideOffset("R6", 0, 2), 3 + C.BOARD_LIFT), "R6 feet are 3 below the root")
	assert(near(C.rideOffset("R15", 2, 2), 3 + C.BOARD_LIFT), "R15: hip height plus half the root")
	assert(C.rideOffset("R15", 2.5, 2) > C.rideOffset("R15", 2, 2), "taller hips ride higher")
end
