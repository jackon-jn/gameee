--!strict
-- How a four-legged creature moves: stands, trots and gallops. Pure: a mood in, one rotation per bone out.
-- Footfall order, duty and the two moments in the air of a gallop follow the sources in docs/anims/hound.md.
-- Joints are found from the feet (two-bone IK), so a paw on the ground does not slide. Angles: + swings a leg forward.
local Quadruped = {}

export type BoneInfo = { name: string, parent: string, at: Vector3 }
export type Mood = {
	speed: number, -- studs a second
	phase: number, -- 0 to 1, one full cycle of all four legs
	clock: number, -- seconds, for breath, ears and tail
	turn: number?, -- -1 (left) to 1 (right)
	bite: number?, -- 0 to 1 through one snap of the jaws
	joy: number?, -- 0 to 1, how much it wags
	leap: number?, -- 0 to 1, how far the legs are drawn up in a jump
	swing: Vector2?, -- the hanging lantern: x to the side, y forward (radians)
}
export type Pose = { [string]: CFrame }

local TAU = 2 * math.pi
local PAW = 0.3 -- a paw joint above the ground, standing
-- When each leg leaves the ground, as a part of the cycle: a trot moves diagonal pairs, a dog's gallop runs round the body.
local LEGS = {
	{ side = "L", hind = true, trot = 0, gallop = 0 },
	{ side = "R", hind = true, trot = 0.5, gallop = 0.1 },
	{ side = "R", hind = false, trot = 0, gallop = 0.5 },
	{ side = "L", hind = false, trot = 0.5, gallop = 0.6 },
}
Quadruped.LEGS = LEGS

local function ease(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- How much of a gallop a speed is, how much of any gait, and the studs one cycle covers.
function Quadruped.gait(speed: number): (number, number, number)
	local gallop = ease(11, 18, speed)
	return gallop, ease(0, 4, speed), mix(2.6 + 0.3 * math.min(speed, 12), 5.5 + 0.22 * speed, gallop)
end

-- The phase after `dt` seconds at `speed`: driven by the distance covered, so the feet keep up with the ground.
function Quadruped.advance(phase: number, speed: number, dt: number): number
	local _, _, stride = Quadruped.gait(speed)
	return (phase + speed * dt / stride) % 1
end

-- One foot: how far ahead of its standing place (studs), how high, how folded (0 to 1), and whether it is down.
function Quadruped.foot(leg: number, phase: number, speed: number): (number, number, number, boolean)
	local gallop, move, stride = Quadruped.gait(speed)
	local duty = mix(0.4, 0.24, gallop)
	local q = (phase - mix(LEGS[leg].trot, LEGS[leg].gallop, gallop)) % 1
	local reach = stride * duty / 2 * move
	if q >= 1 - duty then
		return reach * (1 - 2 * (q - 1 + duty) / duty), 0, 0, true
	end
	local u = q / (1 - duty)
	local fold = math.sin(math.pi * u) ^ 2
	-- the foot still trails a little as it lifts, and is already coming back when it lands
	local ahead = -math.cos(math.pi * u) - 0.22 * math.sin(TAU * u)
	return reach * ahead, fold * mix(0.75, 1.15, gallop) * move, fold * move, false
end

-- Angles of the two upper pieces of a leg so that it ends at (forward, down); `knee` says which way the joint bends.
local function twoBone(forward: number, down: number, a: number, b: number, knee: number): (number, number)
	local far = math.clamp(math.sqrt(forward * forward + down * down), math.abs(a - b) + 0.05, (a + b) * 0.995)
	local line = math.atan2(forward, down)
	local first = math.acos(math.clamp((a * a + far * far - b * b) / (2 * a * far), -1, 1))
	local second = math.acos(math.clamp((b * b + far * far - a * a) / (2 * b * far), -1, 1))
	return line + knee * first, line - knee * second
end

local function flat(way: Vector3): (number, number, number)
	return -way.Z, -way.Y, math.atan2(-way.Z, -way.Y)
end

function Quadruped.pose(bones: { BoneInfo }, mood: Mood): Pose
	local at: { [string]: Vector3 } = {}
	for _, bone in bones do
		at[bone.name] = bone.at
	end
	local speed, phase, clock = mood.speed, mood.phase, mood.clock
	local bite, joy, leap, turn = mood.bite or 0, mood.joy or 0, mood.leap or 0, mood.turn or 0
	local gallop, move = Quadruped.gait(speed)
	local rest = 1 - move
	local trot = move * (1 - gallop)
	gallop *= move
	local snap = math.sin(math.pi * bite) ^ 2
	local breath = math.sin(clock * 2.1)
	local pose: Pose = {}

	-- Trunk. Gathered (0.68): the loin folds and the hind feet come under. Stretched (0.18): the back opens again.
	local gathered = gallop * (0.09 + 0.25 * math.cos(TAU * (phase - 0.68)))
	local rock = gallop * -0.09 * math.cos(TAU * (phase - 0.43)) -- chest down while the fore feet carry it
	local bounce = gallop * 0.17 * math.cos(2 * TAU * (phase - 0.18)) + trot * 0.09 * math.cos(2 * TAU * (phase - 0.05))
	local low = move * 0.12 + gallop * 0.18 + snap * 0.35 + leap * -0.1
	local sway = trot * 0.05 * math.sin(TAU * phase) + rest * 0.02 * math.sin(clock * 0.9)
	local hips = rock + gathered * 0.9 - snap * 0.12 + leap * 0.12
	pose.Hips = CFrame.new(0, bounce - low + rest * 0.015 * breath, 0)
		* CFrame.Angles(0, 0, -turn * 0.22 * move)
		* CFrame.Angles(hips, sway * 0.6 - turn * 0.1, sway)
	pose.Loin = CFrame.Angles(-gathered * 1.1 + rest * 0.012 * breath, -turn * 0.1 - sway * 0.6, -sway * 0.7)
	pose.Chest = CFrame.Angles(-gathered * 0.75 - rest * 0.012 * breath, -turn * 0.12 - sway * 0.6, -sway * 0.6)
	local chest = hips - gathered * 1.85 -- pitch of the chest in the world

	-- Head: kept level against the rocking, reaches forward at speed, looks round at rest.
	local look = rest * (0.32 * math.sin(clock * 0.53) + 0.14 * math.sin(clock * 1.31 + 1))
	local reach = gallop * 0.42 + trot * 0.12
	local nod = gallop * 0.07 * math.sin(TAU * (phase - 0.5)) + trot * 0.03 * math.sin(2 * TAU * phase)
	local neck = -chest * 0.6 - reach + nod - snap * 1.05 + joy * 0.14 + rest * 0.02 * breath
	pose.Neck = CFrame.Angles(neck, look * 0.5 - turn * 0.25, 0)
	pose.Head = CFrame.Angles(
		-chest * 0.4 + reach * 0.85 - nod + snap * 0.45 + joy * 0.1,
		look * 0.6 - turn * 0.2,
		look * 0.2 + joy * 0.1 * math.sin(clock * 7)
	)
	local pant = 0.06 + gallop * 0.12 + 0.05 * math.sin(clock * (6 + 5 * move))
	pose.Jaw = CFrame.Angles(-pant - 0.75 * math.sin(math.pi * math.clamp(bite * 1.8, 0, 1)) - joy * 0.12, 0, 0)
	for _, side in { "L", "R" } do
		local sign = if side == "L" then -1 else 1
		local flick = rest * 0.25 * math.max(0, math.sin(clock * 1.7 + sign * 1.3)) ^ 12 * math.sin(clock * 24)
		pose["Ear" .. side] = CFrame.Angles(gallop * 0.75 + trot * 0.2 + nod * 1.5 - snap * 0.3 + joy * 0.35, 0, flick)
	end

	-- Mane, tail and lantern follow late. The tail balances: up while the hind end drops, against the turn.
	for index = 1, 2 do
		pose["Mane" .. index] = CFrame.Angles(
			-gallop * 0.1 + 0.07 * math.sin(clock * 5 - index) + gallop * 0.12 * math.sin(TAU * phase - index),
			0,
			0.08 * math.sin(clock * 3.3 - index * 1.4) + turn * 0.2
		)
	end
	for index = 1, 4 do
		local late = index * 0.85
		local lift = gallop * (0.16 - 0.1 * index + 0.17 * math.sin(TAU * phase - late))
		local wag = (0.05 + 0.04 * index)
			* (rest * math.sin(clock * 2.4 - late) + joy * 3.4 * math.sin(clock * 15 - late * 0.6))
		pose["Tail" .. index] =
			CFrame.Angles(-lift - trot * 0.04, wag + turn * 0.2 + trot * 0.08 * math.sin(TAU * phase - late), 0)
	end
	local swing = mood.swing or Vector2.zero
	pose.Lantern = CFrame.Angles(-chest - neck + swing.Y, 0, swing.X)

	-- Legs: where the paw must be, then the joints above it.
	local trunk = CFrame.new(at.Hips) * pose.Hips
	local loin = trunk * CFrame.new(at.Loin - at.Hips) * pose.Loin
	local front = loin * CFrame.new(at.Chest - at.Loin) * pose.Chest
	for index, leg in LEGS do
		local side = leg.side
		local names = if leg.hind then { "Hip", "Knee", "Hock", "Toe" } else { "Shoulder", "Elbow", "Wrist", "Paw" }
		local top, mid, ankle, paw =
			at[names[1] .. side], at[names[2] .. side], at[names[3] .. side], at[names[4] .. side]
		local parent, home, pitch = front, at.Chest, chest
		if leg.hind then
			parent, home, pitch = trunk, at.Hips, hips
		end
		local ahead, lift, fold = Quadruped.foot(index, phase, speed)
		fold = math.max(fold, leap * 0.8)
		lift += leap * 0.9
		ahead += leap * (if leg.hind then -0.7 else 0.8)
		if snap > 0 and not leg.hind then
			ahead += snap * 0.35 * rest
		end
		local _, _, bind1 = flat(mid - top)
		local _, _, bind2 = flat(ankle - mid)
		local _, _, bind3 = flat(paw - ankle)
		local a, b, c = (mid - top).Magnitude, (ankle - mid).Magnitude, (paw - ankle).Magnitude
		-- the shoulder blade slides with the leg, which is what gives a dog its long stride
		local slide = if leg.hind then 0 else math.clamp(ahead * 0.22, -0.35, 0.35)
		local target = parent:PointToObjectSpace(Vector3.new(paw.X, PAW + lift, paw.Z - ahead)) + home
		local forward, down = flat(target - top)
		forward -= slide
		local lean = math.atan2(ahead, 3)
		local third = bind3 + lean * 0.5 - fold * (if leg.hind then 0.75 else 1.55) - pitch
		local first, second =
			twoBone(forward - math.sin(third) * c, down - math.cos(third) * c, a, b, if leg.hind then 1 else -1)
		local toe = -fold * (if leg.hind then 1.3 else 1.7) - pitch
		pose[names[1] .. side] = CFrame.new(0, 0, -slide) * CFrame.Angles(first - bind1, 0, 0)
		pose[names[2] .. side] = CFrame.Angles((second - bind2) - (first - bind1), 0, 0)
		pose[names[3] .. side] = CFrame.Angles((third - bind3) - (second - bind2), 0, 0)
		pose[names[4] .. side] = CFrame.Angles(toe - (third - bind3), 0, 0)
	end
	return pose
end

-- Where every bone is in the creature's own space (for the spec and for effects that sit on a bone).
function Quadruped.place(bones: { BoneInfo }, pose: Pose): { [string]: CFrame }
	local frames: { [string]: CFrame } = {}
	local at: { [string]: Vector3 } = {}
	for _, bone in bones do
		at[bone.name] = bone.at
		local base = if bone.parent == ""
			then CFrame.new(bone.at)
			else frames[bone.parent] * CFrame.new(bone.at - at[bone.parent])
		frames[bone.name] = base * (pose[bone.name] or CFrame.new())
	end
	return frames
end

return Quadruped
