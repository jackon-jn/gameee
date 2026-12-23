--!strict
-- Numbers and the pure pendulum maths for the swing vines (docs/MVP-SPEC.md, Playground, "Vines"). The client Vine
-- module integrates the swing with `step`, the server only reads the lengths and distances. Angle theta is measured
-- from straight down, positive toward the anchor's LookVector.
local VineConfig = {
	CATCH_RADIUS = 3.5, -- studs from the root to the catchable part of a resting vine
	CATCH_SPAN = 0.6, -- the lower fraction of the vine that can be caught
	REGRAB_COOLDOWN = 0.6, -- seconds before the same vine can be caught again
	ANY_COOLDOWN = 0.1, -- seconds before any vine can be caught again (short: the next vine is often 30 studs on)
	CATCH_BLEND = 0.15, -- seconds the root eases onto the swing
	HANG = 3, -- studs from the hands to the root, added to Length
	DAMPING = 0.15, -- per second
	PUMP = 2.4, -- radians per second squared at full push
	MAX_ANGLE = math.rad(75),
	RELEASE_MULT = 1.1,
	RELEASE_UP = 22, -- studs per second added upward on letting go
	CARRY_TIME = 1.5, -- seconds the flat release speed is held in the air (the Humanoid's air control would cut it)
	NEAR_RANGE = 60, -- studs: vines tested for a catch
	NEAR_REFRESH = 0.25, -- seconds between near-list refreshes
	DRAW_RANGE = 300, -- studs from the camera: a swinger turns its rope
	SWAY_RANGE = 150, -- studs from the camera: a resting vine sways
	SWAY_ANGLE = math.rad(3),
	SWAY_RATE = 0.35, -- hertz
	OTHER_SLACK = 6, -- studs: another swinger's root may be this far beyond the hang before it is ignored
	HINT_RANGE = 40,
	LENGTH_MIN = 8,
	LENGTH_MAX = 60,
	LENGTH_DEFAULT = 24,
	TELEPORT_JUMP = 20, -- studs moved in one step that ends the swing
	BODY_RADIUS = 2, -- studs: the sphere round the root that a swing pushes off solid things with
	BOUNCE = 0.3, -- the share of the swing speed kept, reversed, on pushing off
	SERVER_SLACK = 15, -- studs the server accepts beyond Length + HANG
	MAX_SUBSTEP = 1 / 120,
	ARM_RAISE = 2.8, -- radians the R6 shoulders lift the arms
}

function VineConfig.clampLength(value: any): number
	if type(value) ~= "number" or value ~= value then
		return VineConfig.LENGTH_DEFAULT
	end
	return math.clamp(value, VineConfig.LENGTH_MIN, VineConfig.LENGTH_MAX)
end

-- One frame of the pendulum, in substeps of at most MAX_SUBSTEP (symplectic Euler, so no energy drift). `m` is the
-- input along the swing in [-1, 1]: any input pumps the way the swing already moves, so a held key or stick grows it
-- whichever way the player faces (a steady push would only tilt it); from rest it starts the way the input points. The
-- pump stops once the swing has the energy to reach MAX_ANGLE, so it slows to a turn there instead of hitting the stop.
-- Returns the new theta and omega.
function VineConfig.step(
	theta: number,
	omega: number,
	dt: number,
	gravity: number,
	length: number,
	m: number,
	damping: number?
): (number, number)
	local C = VineConfig
	local damp = damping or C.DAMPING
	local n = math.max(1, math.ceil(dt / C.MAX_SUBSTEP - 1e-9))
	local h = dt / n
	local pull = gravity / length
	local full = pull * (1 - math.cos(C.MAX_ANGLE))
	for _ = 1, n do
		local energy = 0.5 * omega * omega + pull * (1 - math.cos(theta))
		local push = if energy >= full then 0 elseif math.abs(omega) > 0.05 then math.sign(omega) * math.abs(m) else m
		omega += (-pull * math.sin(theta) - damp * omega + C.PUMP * push) * h
		theta += omega * h
		if theta > C.MAX_ANGLE then
			theta, omega = C.MAX_ANGLE, math.min(omega, 0)
		elseif theta < -C.MAX_ANGLE then
			theta, omega = -C.MAX_ANGLE, math.max(omega, 0)
		end
	end
	return theta, omega
end

-- The offset from the anchor to the root (length = Length + HANG) at angle theta; `look` is the anchor's LookVector.
function VineConfig.offset(theta: number, length: number, look: Vector3): Vector3
	return (look * math.sin(theta) - Vector3.yAxis * math.cos(theta)) * length
end

-- The angle of a root at `offset` from the anchor, clamped to MAX_ANGLE.
function VineConfig.angleOf(offset: Vector3, look: Vector3): number
	local theta = math.atan2(offset:Dot(look), -offset.Y)
	return math.clamp(theta, -VineConfig.MAX_ANGLE, VineConfig.MAX_ANGLE)
end

-- The unit direction the root moves in when theta grows.
local function tangent(theta: number, look: Vector3): Vector3
	return look * math.cos(theta) + Vector3.yAxis * math.sin(theta)
end

-- The swing state (theta, omega) on catching: the angle of the root's offset and the part of its velocity along the swing.
function VineConfig.catchState(offset: Vector3, velocity: Vector3, look: Vector3, length: number): (number, number)
	local theta = VineConfig.angleOf(offset, look)
	return theta, velocity:Dot(tangent(theta, look)) / length
end

-- The velocity of the root on the swing.
function VineConfig.swingVelocity(theta: number, omega: number, length: number, look: Vector3): Vector3
	return tangent(theta, look) * (omega * length)
end

-- The velocity on letting go: the swing velocity times RELEASE_MULT plus the lift.
function VineConfig.releaseVelocity(theta: number, omega: number, length: number, look: Vector3): Vector3
	return VineConfig.swingVelocity(theta, omega, length, look) * VineConfig.RELEASE_MULT
		+ Vector3.yAxis * VineConfig.RELEASE_UP
end

-- Distance from a root (offset from the anchor) to the catchable part of a resting vine of `length` (Length + HANG):
-- the straight line below the anchor from CATCH_SPAN of the length up from the root's hanging height, down to it.
function VineConfig.catchDistance(offset: Vector3, length: number): number
	local top = -length * (1 - VineConfig.CATCH_SPAN) -- the vine is caught between y = -length and y = top
	local dy = math.max(0, math.max(-length - offset.Y, offset.Y - top))
	local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
	return math.sqrt(flat * flat + dy * dy)
end

-- Rest sway angle of a vine at time `t` seconds, phased by its VineId.
function VineConfig.sway(vineId: string, t: number): number
	local phase = 0
	for i = 1, #vineId do
		phase = (phase * 31 + string.byte(vineId, i)) % 997
	end
	return VineConfig.SWAY_ANGLE * math.sin(2 * math.pi * (VineConfig.SWAY_RATE * t + phase / 997))
end

return VineConfig
