--!strict
-- Code-driven body poses for R15 and R6 (no uploaded animation assets). A clip is a list of timed key poses; the
-- player blends between them and writes each joint's Transform after the Animator has run, so a pose overrides the
-- default walk/idle only on the joints it names. Two layers per character: "base" (a looping stance) and "action"
-- (one-shots such as a swing or a dash); action wins where both name a joint. Only the local client sees them.
--
-- Joint keys: Root, Waist, Neck, RA/LA (shoulders), RE/LE (elbows), RW/LW (wrists), RL/LL (hips), RK/LK (knees),
-- RF/LF (ankles). R6 has only Root, Neck, RA, LA, RL, LL and skips the rest. A clip that names a limb but not the
-- joints below it holds those at rest (a straight arm or leg), so the default walk does not leak into the pose.
-- On the ground the knees bend by themselves so a foot never sinks below the floor, and a planted foot stays flat.
--
-- Pose numbers, in degrees and studs:
--   joints: { raise, yaw, side, twist } in the parent part's axes. raise lifts the limb forward (a knee bends the
--     shin back with a negative raise, an elbow bends the forearm forward with a positive one), side lifts it out to
--     the right (use negative for the left limbs), yaw turns it about the vertical, twist rolls it about its own
--     length first (twist 0 holds the sword pointing forward from the fist, -90 to the right).
--   Root: { pitch, yaw, roll, x, y, z }: the hips against the root (pitch < 0 leans forward), then a move in studs.
--   Waist: { pitch, yaw, roll }: the chest against the hips (R15 only).

local RunService = game:GetService("RunService")

export type Pose = { [string]: { number } }
export type Key = { t: number, pose: Pose, ease: string? } -- ease: "out" (default, a snap), "in", "linear", "smooth"
export type Clip = { keys: { Key }, fadeIn: number?, fadeOut: number?, loop: boolean? }

local R6_JOINTS: { [string]: string } = {
	Root = "RootJoint",
	Neck = "Neck",
	RA = "Right Shoulder",
	LA = "Left Shoulder",
	RL = "Right Hip",
	LL = "Left Hip",
}
local R15_JOINTS: { [string]: string } = {
	Root = "Root",
	Waist = "Waist",
	Neck = "Neck",
	RA = "RightShoulder",
	LA = "LeftShoulder",
	RE = "RightElbow",
	LE = "LeftElbow",
	RW = "RightWrist",
	LW = "LeftWrist",
	RL = "RightHip",
	LL = "LeftHip",
	RK = "RightKnee",
	LK = "LeftKnee",
	RF = "RightAnkle",
	LF = "LeftAnkle",
}
-- a joint the clip leaves out sits at rest when its parent limb is posed
local PARENT: { [string]: string } = {
	Waist = "Root",
	RE = "RA",
	LE = "LA",
	RW = "RA",
	LW = "LA",
	RK = "RL",
	LK = "LL",
	RF = "RL",
	LF = "LL",
}
local LEGS = { { hip = "RL", knee = "RK", ankle = "RF" }, { hip = "LL", knee = "LK", ankle = "LF" } }
local MAX_KNEE = math.rad(150)

-- a Motor6D (R6) or an AnimationConstraint (R15): c0/c1 are its two pivot frames, get/set its Transform
type Joint = { c0: CFrame, c1: CFrame, get: () -> CFrame, set: (CFrame) -> () }

type Playing = { clip: Clip, started: number, speed: number, stopAt: number? }
type Rig = {
	humanoid: Humanoid,
	joints: { [string]: Joint },
	ground: { [string]: number }, -- per hip key: the ankle height at rest, in root space (the floor under a foot)
	layers: { [string]: Playing? },
	written: { [string]: CFrame },
	connection: RBXScriptConnection,
}

local rigs: { [Model]: Rig } = {}

local BodyPose = {}

local function eased(kind: string?, x: number): number
	if kind == "linear" then
		return x
	elseif kind == "in" then
		return x * x
	elseif kind == "smooth" then
		return x * x * (3 - 2 * x)
	end
	return 1 - (1 - x) * (1 - x)
end

local function clipLength(clip: Clip): number
	return clip.keys[#clip.keys].t
end

local function names(clip: Clip, key: string): boolean
	for _, k in clip.keys do
		if k.pose[key] then
			return true
		end
	end
	return false
end

-- Joint numbers at time t (seconds into the clip); a key that leaves a joint out holds it at rest.
local function sample(clip: Clip, key: string, t: number): { number }?
	if not names(clip, key) then
		local parent = PARENT[key]
		return if parent and names(clip, parent) then {} else nil
	end
	local keys = clip.keys
	local rest = {}
	local function at(i: number): { number }
		return keys[i].pose[key] or rest
	end
	if t <= keys[1].t then
		return at(1)
	end
	for i = 2, #keys do
		if t <= keys[i].t then
			local a, b = at(i - 1), at(i)
			local span = keys[i].t - keys[i - 1].t
			local x = eased(keys[i].ease, if span > 0 then (t - keys[i - 1].t) / span else 1)
			local out = table.create(math.max(#a, #b), 0)
			for j = 1, #out do
				local va, vb = a[j] or 0, b[j] or 0
				out[j] = va + (vb - va) * x
			end
			return out
		end
	end
	return at(#keys)
end

-- The Transform that puts Part1 where the pose wants it: rotate about the joint's pivot in Part0's axes.
local function transformFor(joint: Joint, key: string, v: { number }): CFrame
	local r = math.rad
	local rotation, move
	if key == "Root" or key == "Waist" then
		rotation = CFrame.fromEulerAnglesYXZ(r(v[1] or 0), r(v[2] or 0), r(v[3] or 0))
		move = Vector3.new(v[4] or 0, v[5] or 0, v[6] or 0)
	else
		rotation = CFrame.fromEulerAnglesYXZ(r(v[1] or 0), r(v[2] or 0), r(v[3] or 0)) -- yaw * raise * side
			* CFrame.Angles(0, r(v[4] or 0), 0) -- twist first
		move = Vector3.zero
	end
	local c0, c1 = joint.c0, joint.c1
	local pivot = CFrame.new(c0.Position + move)
	local offset = pivot * rotation * CFrame.new(-c0.Position) * c0 * c1:Inverse()
	return c0:Inverse() * offset * c1
end

local function weightOf(playing: Playing, now: number): (number, number)
	local clip = playing.clip
	local t = (now - playing.started) * playing.speed
	local length = clipLength(clip)
	if clip.loop and length > 0 then
		t %= length
	end
	local w = 1
	local fadeIn = clip.fadeIn or 0.05
	local age = now - playing.started
	if fadeIn > 0 then
		w = math.min(w, age / fadeIn)
	end
	if playing.stopAt then
		w = math.min(w, 1 - (now - playing.stopAt) / (clip.fadeOut or 0.12))
	elseif not clip.loop then
		local fadeOut = clip.fadeOut or 0.12
		w = math.min(w, (length / playing.speed - age) / fadeOut + 1)
	end
	return t, math.clamp(w, 0, 1)
end

local function yawOnly(cf: CFrame): CFrame
	local look = cf.LookVector
	return CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
end

-- On the ground, bend each knee just enough that the ankle stays at or above its rest height, and lay a planted foot
-- flat. Solves y(k) = ground for the knee angle k about its X axis: A cos k + B sin k = C.
local function plantFeet(rig: Rig, out: { [string]: CFrame })
	local j = rig.joints
	local root = j.Root
	local hips = root.c0 * out.Root * root.c1:Inverse()
	for _, leg in LEGS do
		local hip, knee, ankle = j[leg.hip], j[leg.knee], j[leg.ankle]
		if not (hip and knee and ankle and out[leg.hip]) then
			continue
		end
		local frame = hips * hip.c0 * out[leg.hip] * hip.c1:Inverse() * knee.c0
		local d = (knee.c1:Inverse() * ankle.c0).Position
		local ground = rig.ground[leg.hip]
		if (frame * out[leg.knee] * d).Y >= ground - 0.01 then
			continue
		end
		local gx, gy, gz = frame.XVector.Y, frame.YVector.Y, frame.ZVector.Y
		local a = d.Y * gy + d.Z * gz
		local b = d.Y * gz - d.Z * gy
		local c = ground - frame.Y - d.X * gx
		local r = math.sqrt(a * a + b * b)
		local phi = math.atan2(b, a)
		local spread = math.acos(math.clamp(c / math.max(r, 1e-6), -1, 1))
		local best = nil
		for _, k in { phi + spread, phi - spread } do
			k = (k + math.pi) % (2 * math.pi) - math.pi
			if k <= 0.02 and k >= -MAX_KNEE and (best == nil or k > best) then
				best = k
			end
		end
		local bend = CFrame.Angles(best or math.clamp(phi, -MAX_KNEE, 0), 0, 0)
		out[leg.knee] = bend
		local ankleFrame = frame * bend * knee.c1:Inverse() * ankle.c0
		out[leg.ankle] = ankleFrame.Rotation:Inverse() * yawOnly(hips) * ankle.c1.Rotation
	end
end

local function step(rig: Rig)
	local now = os.clock()
	for name, playing in rig.layers do
		if playing == nil then
			continue
		end
		local _, w = weightOf(playing, now)
		local over = if playing.stopAt
			then w <= 0
			else (
				not playing.clip.loop
				and now - playing.started
					> clipLength(playing.clip) / playing.speed + (playing.clip.fadeOut or 0.12)
			)
		if over then
			rig.layers[name] = nil
		end
	end
	local out: { [string]: CFrame } = {}
	local legsPosed = false
	for key, joint in rig.joints do
		-- the Animator rewrites Transform each frame on joints it animates; one it leaves alone (the R6 root) still
		-- holds our last pose, which must not carry over
		local current = if joint.get() == rig.written[key] then CFrame.identity else joint.get()
		for _, layer in { "base", "action" } do
			local playing = rig.layers[layer]
			if playing then
				local t, w = weightOf(playing, now)
				local v = sample(playing.clip, key, t)
				if v and w > 0 then
					current = current:Lerp(transformFor(joint, key, v), w)
					legsPosed = legsPosed or key == "RL" or key == "LL"
				end
			end
		end
		out[key] = current
	end
	if legsPosed and rig.joints.Root and rig.humanoid.FloorMaterial ~= Enum.Material.Air then
		plantFeet(rig, out)
	end
	for key, cf in out do
		(rig.joints[key] :: Joint).set(cf)
		rig.written[key] = cf
	end
end

local function jointOf(character: Model, name: string): Joint?
	local found = character:FindFirstChild(name, true)
	if found and found:IsA("Motor6D") then
		return {
			c0 = found.C0,
			c1 = found.C1,
			get = function()
				return found.Transform
			end,
			set = function(cf)
				found.Transform = cf
			end,
		}
	elseif found and found:IsA("AnimationConstraint") then
		local a0, a1 = found.Attachment0, found.Attachment1
		if a0 and a1 then
			return {
				c0 = a0.CFrame,
				c1 = a1.CFrame,
				get = function()
					return found.Transform
				end,
				set = function(cf)
					found.Transform = cf
				end,
			}
		end
	end
	return nil
end

local function rigOf(character: Model): Rig?
	local existing = rigs[character]
	if existing then
		return existing
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return nil
	end
	local map: { [string]: string } = if humanoid.RigType == Enum.HumanoidRigType.R15 then R15_JOINTS else R6_JOINTS
	local joints: { [string]: Joint } = {}
	for key, name in map do
		local joint = jointOf(character, name)
		if joint then
			joints[key] = joint
		end
	end
	if joints.Root == nil then
		return nil
	end
	local ground = {}
	for _, leg in LEGS do
		local hip, knee, ankle = joints[leg.hip], joints[leg.knee], joints[leg.ankle]
		if hip and knee and ankle then
			local chain = joints.Root.c0 * joints.Root.c1:Inverse() * hip.c0 * hip.c1:Inverse() * knee.c0
			ground[leg.hip] = (chain * knee.c1:Inverse() * ankle.c0).Y
		end
	end
	local rig: Rig
	rig = {
		humanoid = humanoid,
		joints = joints,
		ground = ground,
		layers = {},
		written = {},
		connection = RunService.PreSimulation:Connect(function()
			if character.Parent == nil then
				rig.connection:Disconnect()
				rigs[character] = nil
				return
			end
			step(rig)
		end),
	}
	rigs[character] = rig
	return rig
end

-- Plays `clip` on a layer ("base" or "action"), replacing what was there. Returns false on a body it cannot pose.
function BodyPose.play(character: Model, clip: Clip, layer: string?, speed: number?): boolean
	local rig = rigOf(character)
	if rig == nil then
		return false
	end
	rig.layers[layer or "action"] = { clip = clip, started = os.clock(), speed = speed or 1 }
	return true
end

-- Fades a layer out.
function BodyPose.stop(character: Model, layer: string?)
	local rig = rigs[character]
	local playing = rig and rig.layers[layer or "action"]
	if playing and not playing.stopAt then
		playing.stopAt = os.clock()
	end
end

return BodyPose
