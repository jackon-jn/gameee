--!strict
-- Checks the Movement numbers and the pure helpers (auto-sprint, sprint ramp, stamina steps).
local MovementConfig = require(script.Parent.MovementConfig)

return function()
	local C = MovementConfig
	assert(
		not C.autoSprint(C.SPRINT_AFTER - 0.01, false) and C.autoSprint(C.SPRINT_AFTER, false),
		"sprint after SPRINT_AFTER s of moving"
	)
	assert(not C.autoSprint(10, true), "no sprint while crouching")
	assert(C.DASH_COST < C.STAMINA_MAX and C.DOUBLE_JUMP_COST < C.STAMINA_MAX, "costs fit in the bar")
	assert(C.DASH_COOLDOWN > C.DASH_TIME, "cooldown outlasts the dash")

	assert(C.walkSpeed(24, 0, false) == 24 and C.walkSpeed(24, 1, false) == 24 * C.SPRINT_MULT, "walk and sprint speed")
	assert(C.walkSpeed(24, 1, true) == 12 and C.walkSpeed(24, 0, true) == 12, "crouch walks at half, no sprint")

	assert(C.walkSpeed(24, 1, true, true) == 6, "crawl walks at a quarter")
	local ramp, last, biggest, frames = 0, C.sprintMult(0), 0, 0
	while ramp < 1 do
		ramp = C.stepRamp(ramp, true, 1 / 60)
		local mult = C.sprintMult(ramp)
		assert(mult >= last, "the ramp up never slows down")
		biggest, last, frames = math.max(biggest, mult - last), mult, frames + 1
	end
	assert(math.abs(frames / 60 - C.SPRINT_UP) < 0.05, `full speed after {frames / 60} s`)
	assert(biggest < 0.05 * C.SPRINT_MULT, `no jump in speed: at most {biggest} of the base in a frame`)
	assert(C.stepRamp(1, false, C.SPRINT_DOWN / 2) == 0.5 and C.stepRamp(0, false, 1) == 0, "ramps down, not below 0")
	assert(C.exhausted(false, 0) and C.exhausted(true, C.RECOVERED - 1), "empty bar: out of breath until RECOVERED")
	assert(not C.exhausted(true, C.RECOVERED) and not C.exhausted(false, 1), "recovered, or never empty")

	assert(C.stepStamina(50, 12, 0.5, 0, true) == 44, "drain 12/s over 0.5 s")
	assert(C.stepStamina(1, 12, 1, 0, false) == 0, "drain stops at 0")
	assert(C.stepStamina(50, 0, 1, C.REGEN_DELAY - 0.1, true) == 50, "no regen before the delay")
	assert(C.stepStamina(50, 0, 1, C.REGEN_DELAY, false) == 50, "no regen in the air")
	assert(C.stepStamina(50, 0, 0.5, C.REGEN_DELAY, true) == 57, "regen 14/s on the ground")
	assert(C.stepStamina(99, 0, 1, 5, true) == C.STAMINA_MAX, "regen caps at max")

	assert(
		C.speedShare(nil) == 1 and C.speedShare("2") == 1 and C.speedShare(0 / 0) == 1,
		"no real number: normal speed"
	)
	assert(C.speedShare(-1) == 0 and C.speedShare(0.6) == 0.6 and C.speedShare(9) == C.SHARE_MAX, "clamped")
	assert(C.combineShares({}) == 1 and C.combineShares({ slow = 0.5, haste = 1.5 }) == 0.75, "shares multiply")
	assert(C.combineShares({ a = 0.6, b = 0.6, c = 0.6 }) == 0.5, "small slows never add up to more than half")
	assert(C.combineShares({ a = 0.3, b = 0.6 }) == 0.3, "one strong slow keeps its own strength")
	assert(C.combineShares({ root = 0, haste = 2 }) == 0, "rooted stays rooted")
	assert(C.combineShares({ a = 2, b = 2 }) == C.SHARE_MAX, "boosts are capped together")
end
