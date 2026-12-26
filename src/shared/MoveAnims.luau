--!strict
-- Plays the keyframed R6 clips in Shared.MoveClips, FlowClips and FistClips (specs: docs/anims/walk-sprint.md,
-- jump-land.md, parkour.md, fists.md). Pure:
-- samples a clip at a time or stride phase, mixes poses, and turns a stride toward the move direction. Every pose is a
-- CFrame in its joint's Part0 space about the joint's pivot (X right, Y up, -Z forward), as in Shared.AnimSets.
local FistClips = require(script.Parent.FistClips)
local FlowClips = require(script.Parent.FlowClips)
local MoveClips = require(script.Parent.MoveClips)
local SwordClips = require(script.Parent.SwordClips)
local WeaponPacks = require(script.Parent.WeaponPacks)

local MoveAnims = {}

-- A missing part means the clip leaves that part alone. Head is the head's turn in HumanoidRootPart space (not Torso
-- space), so leaning or turning the body afterwards does not drag the head along.
export type Pose = {
	Root: CFrame?,
	Head: CFrame?,
	Grip: CFrame?, -- sword clips only: how the handle turns in the right hand
	LeftHip: CFrame?,
	RightHip: CFrame?,
	LeftShoulder: CFrame?,
	RightShoulder: CFrame?,
}

type Track = { times: { number }, poses: { CFrame } }
type Clip = { length: number, loop: boolean, leftFront: number, tracks: { [string]: Track } }

local KEY = 7 -- numbers per key in MoveClips

local clips: { [string]: Clip } = {}
local function load(name: string, raw: any)
	local clip: Clip = { length = raw.length, loop = raw.loop, leftFront = raw.leftFront, tracks = {} }
	for joint, flat in raw.tracks :: { [string]: { number } } do
		local track: Track = { times = {}, poses = {} }
		for i = 1, #flat, KEY do
			local turn = Vector3.new(flat[i + 4], flat[i + 5], flat[i + 6])
			local rotation = if turn.Magnitude < 1e-5
				then CFrame.new()
				else CFrame.fromAxisAngle(turn.Unit, turn.Magnitude)
			table.insert(track.times, flat[i])
			table.insert(track.poses, CFrame.new(flat[i + 1], flat[i + 2], flat[i + 3]) * rotation)
		end
		clip.tracks[joint] = track
	end
	clips[name] = clip
end
for _, file in { MoveClips :: any, FlowClips :: any, FistClips :: any, SwordClips :: any } do
	for name, raw in file :: { [string]: any } do
		load(name, raw)
	end
end
for _, pack in WeaponPacks do
	for name, raw in pack.motion do
		load(name, raw)
	end
end

-- Seconds a clip lasts.
function MoveAnims.length(name: string): number
	return clips[name].length
end

local function at(track: Track, t: number): CFrame
	local times, poses = track.times, track.poses
	local lo, hi = 1, #times
	if t <= times[lo] then
		return poses[lo]
	elseif t >= times[hi] then
		return poses[hi]
	end
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if times[mid] <= t then
			lo = mid
		else
			hi = mid
		end
	end
	return poses[lo]:Lerp(poses[hi], (t - times[lo]) / (times[hi] - times[lo]))
end

-- Pose of a clip at t seconds: loops wrap, the others hold their first and last pose.
function MoveAnims.sample(name: string, t: number): Pose
	local clip = clips[name]
	if clip.loop then
		t %= clip.length
	end
	local parts: { [string]: CFrame } = {}
	for joint, track in clip.tracks do
		parts[joint] = at(track, t)
	end
	local neck, root = parts.Neck, parts.Root
	return {
		Root = root,
		Head = if neck
			then CFrame.new(neck.Position) * (if root then root.Rotation else CFrame.new()) * neck.Rotation
			else nil,
		Grip = parts.Grip,
		LeftHip = parts.LeftHip,
		RightHip = parts.RightHip,
		LeftShoulder = parts.LeftShoulder,
		RightShoulder = parts.RightShoulder,
	}
end

-- Where a weapon's handle is in a sword clip's pose, in the HumanoidRootPart's space: Y runs along the blade.
function MoveAnims.grip(pose: Pose): CFrame
	local arm = CFrame.new(1, 0.5, 0) * (pose.RightShoulder or CFrame.new()) * CFrame.new(0.5, -0.5, 0)
	local turn = if pose.Grip then pose.Grip.Rotation else CFrame.new()
	return (pose.Root or CFrame.new()) * arm * CFrame.new(0, -1, 0) * turn
end

-- Pose of a stride clip at a stride phase (0..1): every stride has its left leg in front at 0.25 and its right leg at
-- about 0.75, so walk, run and crouch strides blend without the legs crossing. The hips keep only part of the clip's slide
-- off the body (HIP_SLIDE), so the legs stay attached at the biggest stride.
local HIP_SLIDE: { [string]: number } = { walk = 0.6, run = 0.6 }
function MoveAnims.stride(name: string, phase: number): Pose
	local clip = clips[name]
	local pose = MoveAnims.sample(name, (phase - 0.25 + clip.leftFront) * clip.length)
	local cut = (HIP_SLIDE[name] or 1) - 1
	if cut ~= 0 and pose.LeftHip and pose.RightHip then
		pose.LeftHip = pose.LeftHip + pose.LeftHip.Position * cut
		pose.RightHip = pose.RightHip + pose.RightHip.Position * cut
	end
	return pose
end

local PARTS = { "Root", "Head", "Grip", "LeftHip", "RightHip", "LeftShoulder", "RightShoulder" }

-- over on top of under at weight w (0..1); a part only one of them has comes from that one.
function MoveAnims.mix(under: Pose, over: Pose, w: number): Pose
	if w <= 0 then
		return under
	end
	local out: any = {}
	for _, part in PARTS do
		local a, b = (under :: any)[part], (over :: any)[part]
		out[part] = if a and b then (a :: CFrame):Lerp(b, math.min(w, 1)) else a or b
	end
	return out
end

local function mirrored(cf: CFrame?): CFrame?
	if not cf then
		return nil
	end
	local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	return CFrame.new(-x, y, z, a, -b, -c, -d, e, f, -g, h, i)
end

-- The pose with left and right swapped (bare hands: no Grip).
function MoveAnims.mirror(pose: Pose): Pose
	return {
		Root = mirrored(pose.Root),
		Head = mirrored(pose.Head),
		LeftHip = mirrored(pose.RightHip),
		RightHip = mirrored(pose.LeftHip),
		LeftShoulder = mirrored(pose.RightShoulder),
		RightShoulder = mirrored(pose.LeftShoulder),
	}
end

-- The sprint start clip runs on the stride phase, not on time, so its steps match the ground: it begins at stride phase
-- `from` and one stride of it is `stride` seconds of the clip. Mirrored it begins half a stride later.
MoveAnims.LAUNCH = { from = 0.69, stride = 0.66 }

-- Pose of the sprint start `strides` strides in, and its weight over the running stride.
function MoveAnims.launch(strides: number, mirror: boolean): (Pose, number)
	local l = MoveAnims.LAUNCH
	local pose = MoveAnims.sample("sprintStart", strides * l.stride)
	local left = clips.sprintStart.length / l.stride - strides
	local w = math.clamp(math.min(strides / 0.2, left / 0.35), 0, 1)
	return if mirror then MoveAnims.mirror(pose) else pose, w * w * (3 - 2 * w)
end

-- The dash kick `t` seconds in: one leg pushes off straight behind while the body goes `yaw` radians to the left of where it
-- looks. The clip is an upright leap; KICK_LEAN tips the whole body into the dash, which lifts the pushing leg off the ground.
local KICK_LEAN = math.rad(35)
function MoveAnims.kick(t: number, yaw: number): Pose
	local pose = MoveAnims.sample("dashKick", t)
	local turn = CFrame.Angles(0, yaw, 0)
	pose.Root = turn * CFrame.Angles(-KICK_LEAN, 0, 0) * (pose.Root :: CFrame)
	pose.Head = if pose.Head then CFrame.new(pose.Head.Position) * turn * pose.Head.Rotation else nil
	return pose
end

-- The slide's pose `t` seconds in: going down, then the loop. `slope` is the angle of the ground ahead, uphill positive;
-- the body lies along it, turned about the feet.
function MoveAnims.slide(t: number, slope: number): Pose
	local down = clips.slideStart.length
	local low = MoveAnims.sample("slideLoop", math.max(t - down, 0))
	local pose = MoveAnims.mix(MoveAnims.sample("slideStart", t), low, (t - down) / 0.12 + 1)
	-- 0.35 up: the clip lies a little under the floor.
	pose.Root = CFrame.new(0, -3, 0) * CFrame.Angles(slope, 0, 0) * CFrame.new(0, 3.35, 0) * (pose.Root :: CFrame)
	return pose
end

-- Turning a stride toward the move direction, and leaning into it. Radians and studs, from the pack: the torso turns
-- part of the way, the hips the rest; moving diagonally each turns less. Leans are at full speed for each gait.
MoveAnims.TURN = { side = 0.698, diagonal = 0.349, hipShift = 0.286 }
MoveAnims.LEAN = { walk = 0.24, run = 0.19, crouch = 0.15 }
-- Ours, not the pack's: moving forward, the body leans less (lean, share of LEAN) and both legs swing further forward
-- (legs, radians), so the front leg lands ahead of the torso instead of the legs trailing behind it.
MoveAnims.FORWARD = { lean = 0.4, legs = 0.25 }

-- A stride pose moving along (x right, z back: the share of full speed each way), leaning `lean` radians that way.
function MoveAnims.steer(pose: Pose, x: number, z: number, lean: number): Pose
	local t = MoveAnims.TURN
	local flip = if z > 0.1 then -1 else 1 -- moving back, the body turns the other way and the stride plays backwards
	local turn = x * (t.side - math.abs(z) * t.diagonal) * flip
	local shift = x * t.hipShift * (1 - math.abs(z) * 0.5) * flip
	local yaw = CFrame.Angles(0, -turn, 0)
	local ahead = math.clamp(-z, 0, 1)
	local pitch = z * lean * (1 - ahead * (1 - MoveAnims.FORWARD.lean))
	local legs = yaw * CFrame.Angles(ahead * MoveAnims.FORWARD.legs, 0, 0)
	local out = table.clone(pose)
	local root = pose.Root or CFrame.new()
	out.Root = yaw * CFrame.Angles(pitch, 0, -x * lean) * root
	if pose.LeftHip and pose.RightHip then
		out.LeftHip = CFrame.new(0, 0, -shift) * legs * pose.LeftHip
		out.RightHip = CFrame.new(0, 0, shift) * legs * pose.RightHip
	end
	return out
end

-- Landings by the height fallen (studs), as the pack picks them.
MoveAnims.LAND = { normal = 4, short = 15 }

-- The landing clip for a fall of `drop` studs.
function MoveAnims.landing(drop: number): string
	local l = MoveAnims.LAND
	return if drop <= l.normal then "landNormal" elseif drop <= l.short then "landShort" else "landLong"
end

return MoveAnims
