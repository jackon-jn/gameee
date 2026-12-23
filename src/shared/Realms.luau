--!strict
-- The sky isles and the underworld (docs/MVP-SPEC.md, Realms above and below): where they are and the numbers of the
-- updrafts that carry a player up. Data and pure functions only. Used by the client system Realms, WorldLayout's zones
-- and tools/world/MapBuilder/WorldRealms.
local Realms = {}

local V2, V3 = Vector2.new, Vector3.new

export type Lift = {
	at: Vector2,
	base: number, -- ground under it
	hover: number, -- where the climb eases to a stop: the isle's top plus HOVER_OVER
	radius: number,
	speed: number, -- studs per second at most
}
export type Isle = {
	id: string,
	at: Vector2,
	y: number, -- top
	radius: number,
	hole: number?, -- open middle that a lift comes up through
}

Realms.HOVER_OVER = 8
Realms.ISLES = {
	{ id = "Landing", at = V2(400, -700), y = 5900, radius = 90, hole = 23 },
	{ id = "Temple", at = V2(820, -1000), y = 5930, radius = 110 },
	{ id = "Perch", at = V2(299, -764), y = 6040, radius = 45 },
} :: { Isle }

Realms.LIFTS = {
	-- the great column: over the breach effect's full speed (CloudAtmosphereConfig.BREACH) when it meets the clouds
	{ at = V2(400, -700), base = 9, hover = 5908, radius = 23, speed = 280 },
	-- a feather draft from the landing isle up past the Perch's rim
	{ at = V2(345, -735), base = 5900, hover = 6048, radius = 7, speed = 60 },
} :: { Lift }

-- The sky's far scenery becomes a small copy round the camera over this height or outside this reach
-- (CloudAtmosphereController/Planet, TOWER_FROM and TOWER_REACH); the isles stay inside so it never covers them.
Realms.SKY_REACH = 1500
Realms.SKY_TOP = 6200

Realms.UNDERWORLD = {
	portal = "Embermaw", -- LandmarkId of its door and arrival (LandmarkPortals)
	centre = V3(-2100, -525, -2600),
	size = V3(900, 190, 900), -- inside the shell: floor y -620, ceiling y -430
	skyFill = 0, -- share of the sky's fill light left
}

-- One chest at the end of each realm. They work as the sea chests do (server SeaTreasure): once per player, paid by the
-- server, which checks only that the player stands at the chest. So the one on the isles, where the client moves its own
-- character, stays small.
export type Chest = { id: string, at: Vector3, gold: number, facing: Vector3 }
Realms.CHESTS = {
	{ id = "PerchChest", at = V3(289, 6040, -764), gold = 60, facing = V3(1, 0, 0) },
	{ id = "ThroneChest", at = V3(-2100, -610, -2946), gold = 150, facing = V3(0, 0, 1) },
} :: { Chest }

local GAIN = 1.5
local START = 40 -- climb at the ground
local GRIP = 0.7 -- share of the radius a rider moves freely in
local INWARD = 24
local FREE_BELOW = 2 -- studs under the hover where the hold ends: any lower and a rider walks out under the isle's top

-- The lift a point is in, or nil.
function Realms.liftAt(at: Vector3): Lift?
	for _, lift in Realms.LIFTS do
		if at.Y >= lift.base - 4 and at.Y <= lift.hover + 10 then
			if (V2(at.X, at.Z) - lift.at).Magnitude <= lift.radius then
				return lift
			end
		end
	end
	return nil
end

-- A rider's velocity: up, easing in at the ground and out at the top, and back inward near the edge on the way.
-- `sink` is what gravity takes from the climb over the frame (gravity * dt / 2): without it a slow device hovers too low
-- to leave the lift.
function Realms.ride(lift: Lift, at: Vector3, velocity: Vector3, sink: number): Vector3
	local up = math.clamp((lift.hover - at.Y) * GAIN, -20, lift.speed)
	up = math.min(up, START + math.max(0, at.Y - lift.base) * GAIN)
	up += sink
	local off = lift.at - V2(at.X, at.Z)
	local climbing = at.Y > lift.base + 20 and at.Y < lift.hover - FREE_BELOW
	if climbing and off.Magnitude > lift.radius * GRIP then
		local inward = off.Unit * INWARD
		return V3(inward.X, up, inward.Y)
	end
	return V3(velocity.X, up, velocity.Z)
end

local FALL_FAST, FALL_SOFT, FALL_BLIND = 300, 40, 60
Realms.FALL_LOOK = 400 -- studs the ground is looked for

-- The fastest fall allowed after a visit to the isles. `gap` is the distance to the ground, nil when none was found:
-- low down that means it has not streamed in, so the fall slows and waits for it.
function Realms.fallCap(y: number, gap: number?): number
	if gap then
		return math.clamp(gap, FALL_SOFT, FALL_FAST)
	end
	return if y < 600 then FALL_BLIND else FALL_FAST
end

-- Whether the server keeps fall damage off a character here: in a lift, or up at the isles.
local WARD_UNDER = 400 -- studs under the landing isle where the ward still starts
Realms.WARD_ENDS = 5000 -- below this a character that has stopped falling loses it
function Realms.wards(at: Vector3): boolean
	return at.Y > Realms.ISLES[1].y - WARD_UNDER or Realms.liftAt(at) ~= nil
end

-- Whether a warded character is still on its way down after `dt` seconds: it is lower than it has been since it left (`low`)
-- by more than a walk downhill gives. Positions only: the speed a client reports is its own claim.
local WARD_FALLING = 20 -- studs/s
Realms.WARD_LONGEST = 40 -- seconds the ward lasts at most after the isles or a lift; the spec holds a whole fall under it
function Realms.stillFalling(y: number, low: number, dt: number): boolean
	return y >= Realms.WARD_ENDS or low - y > WARD_FALLING * dt
end

local HALO_AT, HALO_NEAR, HALO_FAR = V2(570, -830), 450, 750
-- 1 around the isles, 0 away from them and down at the clouds: how much of their own warm light shows.
function Realms.halcyonShare(at: Vector3): number
	local out = (V2(at.X, at.Z) - HALO_AT).Magnitude
	local wide = math.clamp((HALO_FAR - out) / (HALO_FAR - HALO_NEAR), 0, 1)
	return wide * math.clamp((at.Y - 5500) / 300, 0, 1)
end

local EDGE = 12
-- 1 inside the underworld, 0 outside, blended over EDGE studs past its walls.
function Realms.underworldShare(at: Vector3): number
	local box = Realms.UNDERWORLD
	local d = (at - box.centre):Abs() - box.size / 2
	return 1 - math.clamp(math.max(d.X, d.Y, d.Z) / EDGE, 0, 1)
end

return Realms
