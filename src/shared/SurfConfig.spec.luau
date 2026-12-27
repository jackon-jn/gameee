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

	-- sword: slope pull
	local S = C.SWORD
	local g = 196.2
	local slope = math.rad(15)
	local n = Vector3.new(math.sin(slope), math.cos(slope), 0) -- ground falling toward +X
	assert(C.slopeAccel(n, Vector3.new(1, 0, 0), g) > 0, "downhill pulls")
	assert(C.slopeAccel(n, Vector3.new(-1, 0, 0), g) < 0, "uphill slows")
	assert(near(C.slopeAccel(n, Vector3.new(0, 0, 1), g), 0), "across the slope: no pull")
	assert(C.slopeAccel(Vector3.yAxis, Vector3.new(1, 0, 0), g) == 0, "flat ground: no pull")
	local pull = C.slopeAccel(n, Vector3.new(1, 0, 0), g)
	assert(pull > S.FRICTION, "a 15 degree run beats friction")

	-- sword: speed
	assert(C.nextSwordSpeed(0, 0, 1) == 0, "flat from a stop stays stopped")
	assert(C.nextSwordSpeed(20, 0, 0.5) < 20, "flat slows")
	assert(C.nextSwordSpeed(20, -40, 1) == 0, "uphill stops, never negative")
	assert(C.nextSwordSpeed(20, pull, 0.5) > 20, "downhill speeds up")
	local v = 0
	for _ = 1, 600 do
		v = C.nextSwordSpeed(v, pull * 3, 1 / 60)
	end
	assert(v <= S.MAX_SPEED, "clamps to MAX_SPEED")

	assert(S.GRASS_LIFT > 0 and S.GRASS_LIFT < S.GROUND_REACH, "the lift over grass keeps the ground in reach")

	-- sword: crash damage
	assert(C.crashDamage(S.CRASH_SPEED - 0.1) == 0, "below the crash speed costs nothing")
	assert(C.crashDamage(S.CRASH_SPEED) == S.DAMAGE_MIN, "the crash speed costs the minimum")
	assert(C.crashDamage(S.MAX_SPEED) <= S.DAMAGE_MAX and C.crashDamage(1e9) <= S.DAMAGE_MAX, "capped")
	assert(C.crashDamage(70) > C.crashDamage(50), "faster hurts more")
	assert(C.crashDamage(0 / 0) == 0, "NaN costs nothing")
	assert(S.DAMAGE_MAX < 100 / 3, "small damage: a full-health rider survives three worst crashes")

	-- sword: hub
	assert(C.inHub(Vector3.new(0, 40, 0)), "the hub centre is in the hub")
	assert(not C.inHub(Vector3.new(5000, 40, 0)), "far out is not")
	assert(C.noSword(Vector3.new(0, 40, 0)), "no sword in the hub")
	assert(C.noSword(Vector3.new(-172, 11, -800)), "nor in a cave")
	assert(not C.noSword(Vector3.new(-172, 60, -800)), "but on the hill above it")
	assert(not C.noSword(Vector3.new(-305, 17, -790)), "and past its mouth")

	-- the capital's west wall, and the server's travel check
	assert(C.noSword(Vector3.new(-600, 20, 0)), "no sword by the west wall")
	assert(not C.noSword(Vector3.new(-1000, 100, 0)), "the vista hill stays open")
	assert(not C.noSword(Vector3.new(-600, 20, 700)), "nor is the wall strip past the hub's side")
	assert(not C.tooFar("Sword", S.MAX_SPEED, 1), "full speed is fine")
	assert(not C.tooFar("Page", C.SPEED * 1.2 + 25, 1), "and a late packet")
	assert(C.tooFar("Page", 200, 1), "a fly-hack is not")
end
