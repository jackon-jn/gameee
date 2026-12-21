--!strict
-- Numbers for the client Movement system (dash, sprint, double jump, glide, stamina, Windstream, GuidancePage) and the
-- small pure helpers it uses, so the spec can test them. Contract: docs/MVP-SPEC.md "Movement".
local MovementConfig = {
	HOLD_THRESHOLD = 0.2, -- a Shift/ButtonB press shorter than this is a dash, longer a sprint
	SPRINT_MULT = 1.45,
	CROUCH_MULT = 0.5, -- walk speed share while the character attribute Crouching is true (set by CharacterAnims)
	SPRINT_DRAIN = 12, -- stamina per second
	SPRINT_MIN = 10, -- stamina needed to start a sprint
	DASH_SPEED = 72,
	DASH_TIME = 0.22,
	DASH_BLEND = 0.15, -- seconds the dash speed blends back to walking
	DASH_COST = 18,
	DASH_COOLDOWN = 0.45,
	DOUBLE_JUMP_SPEED = 52,
	DOUBLE_JUMP_COST = 15,
	JUMP_DEBOUNCE = 0.15, -- JumpRequest can fire several times per press
	GLIDE_FALL = 9,
	GLIDE_SPEED = 30,
	GLIDE_DRAIN = 9,
	STAMINA_MAX = 100,
	REGEN = 28,
	REGEN_DELAY = 0.8,
	WINDSTREAM_LIFT = 18,
	WINDSTREAM_DEFAULT_STRENGTH = 40,
	PAGE_STAMINA = 25,
	PAGE_RADIUS = 6,
	PAGE_HIDE = 20,
	CULL_DISTANCE = 250,
	CULL_TICK = 0.5,
}

-- The WalkSpeed for a base speed: sprint wins over walking, crouching walks slower and never sprints.
function MovementConfig.walkSpeed(base: number, sprinting: boolean, crouching: boolean): number
	if crouching then
		return base * MovementConfig.CROUCH_MULT
	end
	return base * (if sprinting then MovementConfig.SPRINT_MULT else 1)
end

-- "dash" for a short press, "sprint" once held for HOLD_THRESHOLD.
function MovementConfig.classifyPress(heldSeconds: number): "dash" | "sprint"
	return if heldSeconds < MovementConfig.HOLD_THRESHOLD then "dash" else "sprint"
end

-- One stamina step: drains while drainPerSecond > 0, otherwise regenerates on the ground after REGEN_DELAY.
function MovementConfig.stepStamina(
	stamina: number,
	drainPerSecond: number,
	dt: number,
	sinceSpend: number,
	grounded: boolean
): number
	if drainPerSecond > 0 then
		return math.max(0, stamina - drainPerSecond * dt)
	end
	if grounded and sinceSpend >= MovementConfig.REGEN_DELAY then
		return math.min(MovementConfig.STAMINA_MAX, stamina + MovementConfig.REGEN * dt)
	end
	return stamina
end

return MovementConfig
