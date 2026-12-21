--!strict
-- Checks the Movement numbers and the pure helpers (press classification, stamina steps).
local MovementConfig = require(script.Parent.MovementConfig)

return function()
	local C = MovementConfig
	assert(
		C.classifyPress(0.05) == "dash" and C.classifyPress(C.HOLD_THRESHOLD) == "sprint",
		"tap dashes, hold sprints"
	)
	assert(
		C.SPRINT_MIN < C.STAMINA_MAX and C.DASH_COST < C.STAMINA_MAX and C.DOUBLE_JUMP_COST < C.STAMINA_MAX,
		"costs fit in the bar"
	)
	assert(
		C.DASH_COOLDOWN > C.DASH_TIME and C.GLIDE_FALL > 0 and C.GLIDE_DRAIN < C.SPRINT_DRAIN,
		"cooldown, glide and drain sanity"
	)

	assert(
		C.walkSpeed(24, false, false) == 24 and C.walkSpeed(24, true, false) == 24 * C.SPRINT_MULT,
		"walk and sprint speed"
	)
	assert(C.walkSpeed(24, true, true) == 12 and C.walkSpeed(24, false, true) == 12, "crouch walks at half, no sprint")

	assert(C.stepStamina(50, 12, 0.5, 0, true) == 44, "drain 12/s over 0.5 s")
	assert(C.stepStamina(1, 12, 1, 0, false) == 0, "drain stops at 0")
	assert(C.stepStamina(50, 0, 1, C.REGEN_DELAY - 0.1, true) == 50, "no regen before the delay")
	assert(C.stepStamina(50, 0, 1, C.REGEN_DELAY, false) == 50, "no regen in the air")
	assert(C.stepStamina(50, 0, 0.5, C.REGEN_DELAY, true) == 64, "regen 28/s on the ground")
	assert(C.stepStamina(99, 0, 1, 5, true) == C.STAMINA_MAX, "regen caps at max")
end
