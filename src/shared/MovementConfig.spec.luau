--!strict
-- Checks the Movement numbers and the pure helpers (auto-sprint, stamina steps).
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
