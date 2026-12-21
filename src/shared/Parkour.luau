--!strict
-- Rules and paths for the parkour moves (spec: docs/anims/parkour.md), pure so a spec can check them: which obstacle
-- height is a vault or a ledge climb, when a wall run may start, and the ledge pull-up path. Heights are studs above
-- the feet, speeds studs/s, times seconds. Client.Systems.Parkour does the raycasts and moves the character.
local Parkour = {}

Parkour.VAULT = {
	minHeight = 1, -- lower is a step the Humanoid climbs by itself
	maxHeight = 3.5,
	minSpeed = 10,
	reach = 3, -- studs ahead of the body checked for an obstacle, plus `reachPerSpeed` per stud/s
	reachPerSpeed = 0.1,
	clear = 0.6, -- the feet pass this far above the top
	riseRate = 16, -- 1/s: how fast the body closes the gap to the vault height
	maxRise = 40,
	duration = 0.5,
	minForward = 20, -- forward speed kept over the obstacle
}

Parkour.LEDGE = {
	minHeight = 3.5,
	maxHeight = 8,
	reach = 2.6,
	hang = 0.15, -- seconds holding the edge
	pull = 0.42, -- seconds pulling up onto the top
	inset = 1.4, -- studs past the edge where the body ends
	hangBelow = 3, -- the root hangs this far below the top (hands on the edge)
	maxSpeed = 60,
}

Parkour.WALL = {
	minSpeed = 14,
	minAir = 0.1, -- seconds off the ground: a wall run starts only from a jump
	maxAlong = 0.5, -- |cos| between the move direction and the wall normal; more is running into the wall
	reach = 2.4, -- side ray length from the root
	keep = 1.8, -- distance from the wall the root holds
	duration = 1.2,
	holdSpeed = 22, -- speed along the wall, at least
	lift = 0.7, -- share of gravity cancelled while running
	minVy = -6,
	startVy = 6, -- a small hop up the wall when the run starts
	maxStartVy = 12, -- a full jump's rise is cut to this, so the run follows the wall instead of climbing it
	jumpOut = 30, -- wall jump: away from the wall
	jumpUp = 45,
	jumpAlong = 0.8, -- share of the run speed kept along the wall
	kickTime = 0.25, -- seconds the push away from the wall is held, so air control does not cancel it at once
	cooldown = 0.35,
}

export type Kind = "vault" | "ledge" | "wallL" | "wallR"
Parkour.KINDS = { "vault", "ledge", "wallL", "wallR" }

function Parkour.isKind(x: any): boolean
	return table.find(Parkour.KINDS, x) ~= nil
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Obstacle height (top above the feet) to the move it allows, on the ground or in the air.
function Parkour.classify(height: number, onGround: boolean): Kind?
	local v, l = Parkour.VAULT, Parkour.LEDGE
	if onGround and height >= v.minHeight and height <= v.maxHeight then
		return "vault"
	end
	if height > l.minHeight and height <= l.maxHeight then
		return "ledge"
	end
	return nil
end

-- Wall run start: in the air long enough after a jump, fast, and moving along the wall, not into it.
-- `cosToNormal` is the dot of the flat move direction with the wall normal.
function Parkour.canWallRun(speed: number, cosToNormal: number, airTime: number): boolean
	local w = Parkour.WALL
	return airTime >= w.minAir and speed >= w.minSpeed and math.abs(cosToNormal) <= w.maxAlong
end

-- Ledge climb path at time t since the grab, from the hang point to the top: (up 0..1, in 0..1). The body rises
-- first and moves in only once its hips are near the edge, so the torso does not hit the corner.
function Parkour.ledgePath(t: number): (number, number)
	local l = Parkour.LEDGE
	if t < l.hang then
		return 0, 0
	end
	local p = (t - l.hang) / l.pull
	return smooth(p / 0.7), smooth((p - 0.45) / 0.55)
end

function Parkour.ledgeDone(t: number): boolean
	return t >= Parkour.LEDGE.hang + Parkour.LEDGE.pull
end

return Parkour
