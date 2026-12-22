--!strict
-- How the rigged things of abilities move that are no animals: a beating heart and a healing hand.
-- Pure: seconds in, one CFrame per bone out. Sources and own choices: docs/anims/props.md.
local PropPoses = {}

export type Pose = { [string]: CFrame }

PropPoses.BEAT = 0.34 -- seconds of one heartbeat; the rest until the next one is the pause
PropPoses.PRESS = 0.17 -- seconds until the palm lands
PropPoses.LIFT = 0.62 -- seconds until it peels off again

local function ease(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 up to 1 at `top`, and back to 0 at `stop`.
local function squeeze(start: number, top: number, stop: number, x: number): number
	return ease(start, top, x) * (1 - ease(top, stop, x))
end

-- `since`: seconds since the last beat began. The two small chambers squeeze first, then the big ones wring toward the tip.
function PropPoses.heart(since: number, clock: number): Pose
	local small = squeeze(0, 0.05, 0.16, since)
	local big = squeeze(0.05, 0.13, PropPoses.BEAT, since)
	local idle = math.sin(clock * 2.1) * 0.015 -- it is never quite still
	return {
		Base = CFrame.new(0, -0.12 * small + 0.1 * big, 0) * CFrame.Angles(0, 0.2 * big, 0),
		Left = CFrame.new(0.32 * big - 0.12 * small - idle, 0.1 * big, 0) * CFrame.Angles(0, -0.45 * big, -0.16 * big),
		Right = CFrame.new(-0.32 * big + 0.12 * small + idle, 0.1 * big, 0) * CFrame.Angles(0, -0.45 * big, 0.16 * big),
		Apex = CFrame.new(0.08 * big, 0.45 * big - 0.14 * small, 0) * CFrame.Angles(0, -0.9 * big, 0),
		AtriumL = CFrame.new(0.26 * small - 0.16 * big, -0.2 * small + 0.12 * big, 0),
		AtriumR = CFrame.new(-0.26 * small + 0.16 * big, -0.2 * small + 0.12 * big, 0),
	}
end

local FINGERS = {
	{ name = "Index", out = 0.17, late = 0 },
	{ name = "Middle", out = 0.05, late = 0.008 },
	{ name = "Ring", out = -0.08, late = 0.018 },
	{ name = "Little", out = -0.24, late = 0.03 },
}

-- A joint's bend: dragged back on the way in, a small bounce on contact, holding, then trailing as the hand leaves.
-- + bends the fingertips away from the palm.
local function bend(seconds: number, late: number, drag: number, hold: number, trail: number): number
	local t = seconds - late
	local landed = math.max(t - PropPoses.PRESS, 0)
	local bounce = 0.35 * drag * math.sin(landed * 34) * math.exp(-landed * 13)
	return drag * (1 - ease(PropPoses.PRESS * 0.35, PropPoses.PRESS + 0.03, t))
		- bounce
		+ hold * ease(PropPoses.PRESS, PropPoses.PRESS + 0.1, t)
		+ trail * ease(PropPoses.LIFT, PropPoses.LIFT + 0.22, t)
end

-- `seconds` since the hand appeared. The wrist leads; palm, knuckles and tips follow one after the other.
function PropPoses.hand(seconds: number): Pose
	local splay = ease(PropPoses.PRESS - 0.03, PropPoses.PRESS + 0.09, seconds)
		- 0.7 * ease(PropPoses.LIFT, PropPoses.LIFT + 0.25, seconds)
	local pose: Pose = {
		Wrist = CFrame.Angles(bend(seconds, 0, -0.35, 0, 0.3), 0, 0),
		Palm = CFrame.Angles(bend(seconds, 0.015, 0.75, 0, -0.35), 0, 0),
		Thumb1 = CFrame.Angles(bend(seconds, 0.03, 0.3, -0.1, -0.2), 0, 0.32 * splay),
		Thumb2 = CFrame.Angles(bend(seconds, 0.045, 0.15, -0.12, -0.2), 0, 0.1 * splay),
		Thumb3 = CFrame.Angles(bend(seconds, 0.06, 0.1, -0.12, -0.2), 0, 0),
	}
	for _, finger in FINGERS do
		local name, out, late = finger.name, finger.out, finger.late
		pose[name .. "1"] = CFrame.Angles(bend(seconds, 0.03 + late, 0.3, -0.12, -0.2), 0, out * splay)
		pose[name .. "2"] = CFrame.Angles(bend(seconds, 0.05 + late, 0.22, -0.16, -0.3), 0, 0)
		pose[name .. "3"] = CFrame.Angles(bend(seconds, 0.07 + late, 0.16, -0.14, -0.3), 0, 0)
	end
	return pose
end

-- How far the hand still is from the body, in studs: it rushes in, presses, and draws back slowly.
function PropPoses.reach(seconds: number): number
	local left = 1 - math.clamp(seconds / PropPoses.PRESS, 0, 1)
	return 5 * left * left
		- 0.25 * squeeze(PropPoses.PRESS, PropPoses.PRESS + 0.06, PropPoses.LIFT, seconds)
		+ 1.6 * ease(PropPoses.LIFT, PropPoses.LIFT + 0.4, seconds)
end

return PropPoses
