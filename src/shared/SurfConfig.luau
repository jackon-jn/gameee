--!strict
-- Numbers for the client Surf system (the page board on the sea) and the small pure helpers it uses, so the spec can
-- test them. Contract: docs/MVP-SPEC.md "Surfing".
local SurfConfig = {
	SPEED = 58, -- studs per second at full speed
	ACCEL = 45, -- studs per second squared while there is input
	COAST = 20, -- studs per second squared lost without input
	TURN_RATE = 2.2, -- radians per second the heading can turn
	MIN_DEPTH = 2.5, -- studs of water needed under the board
	START_TOLERANCE = 5, -- studs the root may be off the ride height when starting
	HOP_SPEED = 34, -- upward speed of a jump hop
	FOV_ADD = 10, -- degrees of field of view added at full speed (eased in from a third of it)
	LOOK_RANGE = 300, -- studs from the camera within which a surfing character gets its board
	TELEPORT_JUMP = 60, -- studs moved in one frame that ends a ride
	PROBE_AHEAD = 6, -- studs looked ahead beyond speed * 0.25
	BOARD_LIFT = 0.3, -- thickness of the board under the feet
}

local EPSILON = 0.01

-- `heading` (flat unit) turned toward `wish` by at most `maxTurn` radians. A wish of no length keeps the heading.
function SurfConfig.steer(heading: Vector3, wish: Vector3, maxTurn: number): Vector3
	local h = Vector3.new(heading.X, 0, heading.Z)
	local w = Vector3.new(wish.X, 0, wish.Z)
	if h.Magnitude < EPSILON then
		return if w.Magnitude < EPSILON then Vector3.zAxis else w.Unit
	end
	h = h.Unit
	if w.Magnitude < EPSILON then
		return h
	end
	w = w.Unit
	local angle = math.atan2(h.X * w.Z - h.Z * w.X, h.X * w.X + h.Z * w.Z) -- signed, -pi..pi
	local turn = math.clamp(angle, -maxTurn, maxTurn)
	local c, s = math.cos(turn), math.sin(turn)
	local x, z = h.X * c - h.Z * s, h.X * s + h.Z * c
	return Vector3.new(x, 0, z).Unit
end

-- Speed after `dt` seconds: eases up to SPEED with input, coasts down to 0 without.
function SurfConfig.nextSpeed(speed: number, hasInput: boolean, dt: number): number
	if hasInput then
		return math.min(SurfConfig.SPEED, speed + SurfConfig.ACCEL * dt)
	end
	return math.clamp(speed - SurfConfig.COAST * dt, 0, SurfConfig.SPEED)
end

-- rideGap = root height minus the ride height over the sea surface.
function SurfConfig.canStart(depth: number, rideGap: number): boolean
	return depth >= SurfConfig.MIN_DEPTH and math.abs(rideGap) <= SurfConfig.START_TOLERANCE
end

-- Root height above the water while riding: from the root down to the feet, plus the board.
function SurfConfig.rideOffset(rigType: string, hipHeight: number, rootHeight: number): number
	local feet = if rigType == "R6" then 3 else hipHeight + rootHeight / 2
	return feet + SurfConfig.BOARD_LIFT
end

return SurfConfig
