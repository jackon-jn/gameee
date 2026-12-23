--!strict
-- Checks the vine numbers and the pure pendulum helpers (step, catch state, offsets, release velocity).
local VineConfig = require(script.Parent.VineConfig)

local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) < (eps or 1e-4)
end

return function()
	local C = VineConfig
	local g = 196.2
	local look = Vector3.new(0, 0, -1)
	assert(C.CATCH_RADIUS > 0 and C.REGRAB_COOLDOWN > C.ANY_COOLDOWN and C.MAX_ANGLE < math.pi / 2, "number sanity")
	assert(C.LENGTH_MIN <= C.LENGTH_DEFAULT and C.LENGTH_DEFAULT <= C.LENGTH_MAX, "length range")
	assert(C.clampLength(nil) == C.LENGTH_DEFAULT and C.clampLength(1) == C.LENGTH_MIN, "length default and floor")
	assert(C.clampLength(500) == C.LENGTH_MAX and C.clampLength(30) == 30, "length ceiling and pass-through")

	-- Without pump and damping the swing returns near its start height (and at 15 fps too: substeps).
	local L = 27
	for _, dt in { 1 / 60, 1 / 15 } do
		local startTheta = math.rad(40)
		local startY = -math.cos(startTheta)
		local theta, omega = startTheta, 0
		local top = -2
		for _ = 1, math.round(2 * math.pi * math.sqrt(L / g) / dt) do
			theta, omega = C.step(theta, omega, dt, g, L, 0, 0)
			top = math.max(top, -math.cos(theta))
		end
		assert(math.abs(-math.cos(theta) - startY) < 0.02, "returns near its start after one period")
		assert(top <= startY + 0.01, "never rises above its start height")
	end

	-- Damping loses energy.
	local td, od = math.rad(40), 0
	for _ = 1, 600 do
		td, od = C.step(td, od, 1 / 60, g, L, 0)
	end
	local amplitude = 0
	for _ = 1, 120 do
		td, od = C.step(td, od, 1 / 60, g, L, 0)
		amplitude = math.max(amplitude, math.abs(td))
	end
	assert(amplitude < math.rad(40), "default damping shrinks the swing")

	-- A held key (forward, or back for a player facing the other way) pumps from rest to both stops, never past them;
	-- a steady push that only tilted the swing would leave one side low. It turns at the stops: a swing still moving
	-- fast when it meets one stops dead in a frame.
	for _, m in { 1, -1 } do
		local tp, op = 0, 0
		local front, back = 0, 0
		local jolt = 0
		for _ = 1, 60 * 30 do
			local before = op
			tp, op = C.step(tp, op, 1 / 60, g, L, m)
			front, back = math.max(front, tp), math.min(back, tp)
			assert(math.abs(tp) <= C.MAX_ANGLE + 1e-9, "pumping stops at MAX_ANGLE")
			if math.abs(tp) >= C.MAX_ANGLE - 1e-9 then
				jolt = math.max(jolt, math.abs(before) * L)
			end
		end
		assert(
			near(front, C.MAX_ANGLE, 0.03) and near(back, -C.MAX_ANGLE, 0.03),
			`a held pump ({m}) reaches both stops`
		)
		assert(jolt < 10, `a held pump ({m}) turns at the stops (met one at {math.round(jolt)} studs/s)`)
	end
	local ts, os2 = C.step(C.MAX_ANGLE, 5, 1 / 60, g, L, 1)
	assert(ts <= C.MAX_ANGLE and os2 <= 0, "at the stop the outward speed is lost")

	-- Catch state round-trips through the offset.
	local look2 = Vector3.new(1, 0, 1).Unit
	for _, theta in { -1, -0.4, 0, 0.3, 1.1 } do
		local offset = C.offset(theta, L, look2)
		assert(near(offset.Magnitude, L), "offset is length away")
		assert(near(C.angleOf(offset, look2), theta), "angleOf inverts offset")
		local v = C.swingVelocity(theta, 1.7, L, look2)
		local t2, o2 = C.catchState(offset, v, look2, L)
		assert(near(t2, theta) and near(o2, 1.7), "catch state recovers theta and omega")
		assert(near(v.Magnitude, 1.7 * L), "swing speed is omega * L")
	end
	assert(near(C.angleOf(C.offset(2, L, look), look), C.MAX_ANGLE), "angle is clamped")
	local _, side = C.catchState(Vector3.new(0, -L, 0), Vector3.new(30, 0, 0), look, L)
	assert(near(side, 0), "motion across the swing plane adds no speed")

	-- Release velocity has the lift.
	local rv = C.releaseVelocity(0, 0, L, look)
	assert(near(rv.Y, C.RELEASE_UP) and near(rv.X, 0) and near(rv.Z, 0), "at rest: only the lift")
	local fast = C.releaseVelocity(0, 1, L, look)
	assert(near(fast.Z, -L * C.RELEASE_MULT) and near(fast.Y, C.RELEASE_UP), "swing speed times RELEASE_MULT plus lift")

	-- Catch distance: on the catchable part is 0, above it is the gap, beside it is the horizontal gap.
	assert(near(C.catchDistance(Vector3.new(0, -L, 0), L), 0), "at the hanging height")
	assert(near(C.catchDistance(Vector3.new(0, -L * 0.5, 0), L), 0), "inside the span")
	assert(near(C.catchDistance(Vector3.new(0, -L * 0.3, 0), L), L * 0.1), "above the span")
	assert(near(C.catchDistance(Vector3.new(2, -L * 0.8, 0), L), 2), "beside the span")
	assert(C.catchDistance(Vector3.new(0, -L * 0.8, C.CATCH_RADIUS + 1), L) > C.CATCH_RADIUS, "too far to the side")

	-- Sway stays inside SWAY_ANGLE and differs by id.
	for i = 0, 20 do
		assert(math.abs(C.sway("a", i * 0.7)) <= C.SWAY_ANGLE + 1e-9, "sway stays small")
	end
	assert(C.sway("a", 1) ~= C.sway("b", 1), "sway is phased by VineId")
end
