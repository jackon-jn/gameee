--!strict
-- Numbers for the client Surf system (the page board on the sea, the sword on grass slopes) and the small pure helpers
-- it uses, so the spec can test them. Contract: docs/MVP-SPEC.md "Surfing" and "Sword surfing".
local CaveLayout = require(script.Parent.CaveLayout)
local HubLayout = require(script.Parent.HubLayout)
local WorldLayout = require(script.Parent.WorldLayout)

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
	FALLING = 20, -- studs per second downward: falling this fast, no ride starts
	WATCH_SECONDS = 1, -- the server's check window for a surfer
	LAG_STUDS = 30, -- extra travel allowed per window for late packets
	BAN_SECONDS = 5, -- no new ride for this long after the server ends one
}

-- The sword on land (owner's sword-surf reference, 2026-12-21): speed only from the slope, a crash into a wall at
-- speed ragdolls the rider and costs a little health (the server's numbers: CRASH_SPEED, crashDamage, RAGDOLL_SECONDS).
SurfConfig.SWORD = {
	MAX_SPEED = 96, -- studs per second
	PULL = 0.35, -- fraction of gravity that pulls along the slope: about 18 studs/s^2 on a 15 degree run
	FRICTION = 6, -- studs per second squared lost on any ground
	DRAG = 0.0012, -- per stud: speed^2 * DRAG more lost, so the top speed comes on gently
	TURN_RATE = 1.8, -- radians per second the heading can turn
	FALL_LINE_TURN = 0.5, -- radians per second the heading drifts downhill without input
	STOP_SPEED = 4, -- below this for STOP_SECONDS the rider steps off
	STOP_SECONDS = 1,
	GRASS_LIFT = 1.2, -- studs higher over grass, so the long blades don't hide the sword
	GROUND_REACH = 6, -- studs under the board within which the ground still holds it; farther is air
	FOV_ADD = 14,
	CRASH_SPEED = 40, -- studs per second into a wall: at or above this the rider crashes, below it the board stops
	RAGDOLL_SECONDS = 1.8,
	CRASH_COOLDOWN = 1.5, -- seconds after getting up before the next ride
	DAMAGE_MIN = 6,
	DAMAGE_MAX = 25,
	DAMAGE_PER_SPEED = 0.4, -- health per stud/s above CRASH_SPEED
	WALL_X = -620, -- no sword from here east to the hub: the capital's west wall
}

-- Studs per second squared along a flat unit `heading` on ground with unit `normal`: positive downhill, negative uphill.
-- The normal leans toward the downhill side, so its flat part dotted with the heading gives the slope's pull.
function SurfConfig.slopeAccel(normal: Vector3, heading: Vector3, gravity: number): number
	return gravity * SurfConfig.SWORD.PULL * (normal.X * heading.X + normal.Z * heading.Z)
end

-- Sword speed after `dt` seconds with slope pull `accel`: friction and drag slow it, it never goes below 0.
function SurfConfig.nextSwordSpeed(speed: number, accel: number, dt: number): number
	local S = SurfConfig.SWORD
	local next = speed + (accel - S.FRICTION - speed * speed * S.DRAG) * dt
	return math.clamp(next, 0, S.MAX_SPEED)
end

-- Health a crash at `speed` (studs per second into the wall) costs; 0 below CRASH_SPEED.
function SurfConfig.crashDamage(speed: number): number
	local S = SurfConfig.SWORD
	if speed ~= speed or speed < S.CRASH_SPEED then
		return 0
	end
	local raw = S.DAMAGE_MIN + (math.min(speed, S.MAX_SPEED) - S.CRASH_SPEED) * S.DAMAGE_PER_SPEED
	return math.clamp(math.floor(raw + 0.5), S.DAMAGE_MIN, S.DAMAGE_MAX)
end

-- True inside the hub square (the same box as server HubSafeZone): no sword riding there.
function SurfConfig.inHub(pos: Vector3): boolean
	return math.abs(pos.X) <= HubLayout.HALF and math.abs(pos.Z) <= HubLayout.HALF and pos.Y > WorldLayout.UNDER_Y / 2
end

-- Why no sword can be ridden at `pos`, for the player to read; nil where it can.
function SurfConfig.noSword(pos: Vector3): string?
	if SurfConfig.inHub(pos) then
		return "The hub is no place for sword riding"
	end
	local half = HubLayout.HALF
	if pos.X >= SurfConfig.SWORD.WALL_X and pos.X < -half and math.abs(pos.Z) <= half then
		return "The city wall is close: no sword riding here"
	end
	return if CaveLayout.gloomAt(pos) > 0 then "It is too narrow in here to ride a sword" else nil
end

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

-- True when a surfer moved `flat` studs in `dt` seconds, farther than the board and the lag allowance explain.
function SurfConfig.tooFar(mode: string, flat: number, dt: number): boolean
	local top = if mode == "Sword" then SurfConfig.SWORD.MAX_SPEED else SurfConfig.SPEED
	return flat > top * 1.3 * dt + SurfConfig.LAG_STUDS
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
