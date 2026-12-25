--!strict
-- Rules and paths for the parkour moves (spec: docs/anims/parkour.md), pure so a spec can check them: which obstacle
-- height is a ledge climb, when a wall run may start, the ledge pull-up path and the slide's speed. Heights are studs above
-- the feet, speeds studs/s, times seconds. Client.Systems.Parkour does the raycasts and moves the character.
local Parkour = {}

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
	reach = 3, -- side ray length from the root
	spread = 1.25, -- studs ahead of and behind the root where two more side rays start, so gaps do not end the run
	keep = 1.8, -- distance from the wall the root holds
	duration = 2.5,
	holdSpeed = 22, -- speed along the wall, at least
	maxSpeed = 32, -- and at most, however fast the jump onto it was
	rise = 0.8, -- studs above the start that the run climbs to, then holds
	pull = 8, -- how fast the height error closes, per second
	maxVy = 14,
	snap = 14, -- the same for the distance to the wall
	maxSnap = 30,
	jumpOut = 30, -- wall jump: away from the wall
	jumpUp = 45,
	jumpAlong = 0.8, -- share of the run speed kept along the wall
	kickTime = 0.25, -- seconds the push away from the wall is held, so air control does not cancel it at once
	cooldown = 0.35,
}

-- Speeds are shares of the running speed at the start.
Parkour.SLIDE = {
	from = 1.55,
	to = 0.9,
	duration = 1,
	burst = 0.08, -- extra speed at the very start, gone after burstTime
	burstTime = 0.16,
	turn = 3.2, -- how fast the slide turns toward the move keys, per second
	slope = 0.8, -- how much a slope slows or speeds it
	longer = 2.2, -- how much a way down stretches its time
	minClock = 0.3, -- its time never runs slower than this share
	minSlope = 0.7,
	maxSlope = 1.4,
	air = 0.15, -- seconds off the ground that end it
	blocked = 0.35, -- ends when the body moves at less than this share of the slide speed
	cooldown = 0.65,
	jumpAlong = 1.7, -- slide jump: speed ahead, held for jumpHold seconds
	jumpHold = 0.3,
	jumpUp = 56,
	jumpSteer = 0.4, -- share of the move keys' direction in the jump
	jumpCooldown = 1.5,
}

export type Kind = "ledge" | "wallL" | "wallR" | "slide"
Parkour.KINDS = { "ledge", "wallL", "wallR", "slide" }

function Parkour.isKind(x: any): boolean
	return table.find(Parkour.KINDS, x) ~= nil
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Obstacle height (top above the feet) to the move it allows. Lower walls are jumped over by hand.
function Parkour.classify(height: number): Kind?
	local l = Parkour.LEDGE
	return if height > l.minHeight and height <= l.maxHeight then "ledge" else nil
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

-- Upward speed of a wall run `below` studs under the height it holds.
function Parkour.wallLift(below: number): number
	local w = Parkour.WALL
	return math.clamp(below * w.pull, -w.maxVy, w.maxVy)
end

-- Slide speed t seconds in, as a share of the running speed. `rise` is the Y of the unit direction along the ground:
-- negative downhill.
function Parkour.slideSpeed(t: number, rise: number): number
	local s = Parkour.SLIDE
	local left = 1 - math.clamp(t / s.duration, 0, 1)
	local burst = 1 + s.burst * (1 - math.clamp(t / s.burstTime, 0, 1))
	return (s.to + (s.from - s.to) * left ^ 1.15) * burst * math.clamp(1 - rise * s.slope, s.minSlope, s.maxSlope)
end

-- How fast a slide's time runs on that slope: slower downhill, so a slide down a hill lasts longer.
function Parkour.slideClock(rise: number): number
	return math.clamp(1 + rise * Parkour.SLIDE.longer, Parkour.SLIDE.minClock, 1)
end

return Parkour
