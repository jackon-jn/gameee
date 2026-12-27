--!strict
-- Numbers for the client Movement system (dash, auto-sprint, double jump, stamina, Windstream, GuidancePage) and the
-- small pure helpers it uses, so the spec can test them. Contract: docs/MVP-SPEC.md "Movement".
local MovementConfig = {
	SPRINT_AFTER = 1, -- seconds of moving before the character sprints by itself; stopping resets it
	SPRINT_MULT = 1.45,
	SPRINT_UP = 0.65, -- seconds from walking to full sprint speed
	SPRINT_DOWN = 1, -- seconds back to walking speed
	CROUCH_MULT = 0.5, -- walk speed share while the character attribute Crouching is true (set by CharacterAnims)
	DASH_SPEED = 72,
	DASH_TIME = 0.22,
	DASH_BLEND = 0.15, -- seconds the dash speed blends back to walking
	DASH_COST = 20,
	DASH_COOLDOWN = 0.45,
	DOUBLE_JUMP_SPEED = 52,
	DOUBLE_JUMP_COST = 15,
	JUMP_DEBOUNCE = 0.15, -- JumpRequest can fire several times per press
	CRAWL_MULT = 0.25, -- while the character attribute Crawling is true
	STAMINA_MAX = 100,
	SPRINT_DRAIN = 1, -- stamina per second of sprinting
	RECOVERED = 50, -- an empty bar must refill to this before sprinting again (sprint is automatic, so a low value stutters)
	REGEN = 14,
	REGEN_DELAY = 1.2,
	PAGE_STAMINA = 25,
	PAGE_RADIUS = 6,
	PAGE_HIDE = 20,
	CULL_DISTANCE = 250,
	CULL_TICK = 0.5,
	SLOW_MOST = 0.5, -- slows together never take more than this share, unless one alone does
	SHARE_MAX = 2.5, -- the most the Humanoid attribute SpeedShare can multiply a speed by
}
-- Studs per second along the ground from which the server takes a body for dashing: a dash is the client's own move, so
-- the server only sees its speed. The fastest boosted sprint is 58.
MovementConfig.DASH_SEEN = MovementConfig.DASH_SPEED * 0.9

-- A SpeedShare attribute as a multiplier: 1 when unset or not a real number, clamped to 0..SHARE_MAX.
function MovementConfig.speedShare(value: any): number
	return if type(value) == "number" and value == value then math.clamp(value, 0, MovementConfig.SHARE_MAX) else 1
end

-- Several named slows and boosts on one body multiply.
function MovementConfig.combineShares(shares: { [string]: number }): number
	local slow, slowest, boost = 1, 1, 1
	for _, share in shares do
		if share < 1 then
			slow *= math.max(share, 0)
			slowest = math.min(slowest, math.max(share, 0))
		else
			boost *= share
		end
	end
	return MovementConfig.speedShare(math.max(slow, math.min(MovementConfig.SLOW_MOST, slowest)) * boost)
end

-- One step of the sprint ramp, 0 (walking) to 1 (full sprint).
function MovementConfig.stepRamp(ramp: number, sprinting: boolean, dt: number): number
	local change = if sprinting then dt / MovementConfig.SPRINT_UP else -dt / MovementConfig.SPRINT_DOWN
	return math.clamp(ramp + change, 0, 1)
end

-- Walk speed multiplier at a ramp: most of the speed comes early, as in a push-off.
function MovementConfig.sprintMult(ramp: number): number
	return 1 + (MovementConfig.SPRINT_MULT - 1) * (1 - (1 - ramp) ^ 2)
end

-- The WalkSpeed for a base speed: the sprint ramp raises walking, crouching walks slower and never sprints, crawling
-- slowest.
function MovementConfig.walkSpeed(base: number, ramp: number, crouching: boolean, crawling: boolean?): number
	if crawling then
		return base * MovementConfig.CRAWL_MULT
	end
	if crouching then
		return base * MovementConfig.CROUCH_MULT
	end
	return base * MovementConfig.sprintMult(ramp)
end

-- Sprint once the character has kept moving for SPRINT_AFTER seconds; never while crouching.
function MovementConfig.autoSprint(movingFor: number, crouching: boolean): boolean
	return not crouching and movingFor >= MovementConfig.SPRINT_AFTER
end

-- Out of breath: starts when the bar is empty and lasts until it has refilled to RECOVERED.
function MovementConfig.exhausted(was: boolean, stamina: number): boolean
	return stamina <= 0 or (was and stamina < MovementConfig.RECOVERED)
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
