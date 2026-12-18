--!strict
-- Code-driven poses for the R6 body (no uploaded animation assets). A clip is a list of timed key poses; the player
-- blends between them and writes each joint's Motor6D.Transform after the Animator has run, so a pose overrides the
-- default walk/idle only on the joints it names. Two layers per character: "base" (a looping stance) and "action"
-- (one-shots such as a swing or a dash); action wins where both name a joint. Only the local client sees them.
--
-- Pose numbers, in degrees and studs:
--   limbs (RA, LA, RL, LL, Neck): { raise, yaw, side, twist } in torso axes. raise lifts the limb forward, side lifts
--     it out to the right (use negative for the left limbs), yaw turns it about the torso's vertical, twist rolls it
--     about its own length first (twist 0 holds the sword pointing forward from the fist, -90 to the right).
--   Root: { pitch, yaw, roll, x, y, z }: the torso against the root (pitch < 0 leans forward), then a move in studs.

local RunService = game:GetService("RunService")

export type Pose = { [string]: { number } }
export type Key = { t: number, pose: Pose, ease: string? } -- ease: "out" (default, a snap), "in", "linear", "smooth"
export type Clip = { keys: { Key }, fadeIn: number?, fadeOut: number?, loop: boolean? }

local JOINTS: { [string]: string } = {
	Root = "RootJoint",
	Neck = "Neck",
	RA = "Right Shoulder",
	LA = "Left Shoulder",
	RL = "Right Hip",
	LL = "Left Hip",
}

type Playing = { clip: Clip, started: number, speed: number, stopAt: number? }
type Rig = {
	motors: { [string]: Motor6D },
	layers: { [string]: Playing? },
	written: { [string]: CFrame },
	connection: RBXScriptConnection,
}

local rigs: { [Model]: Rig } = {}

local R6Pose = {}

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

-- Joint numbers at time t (seconds into the clip); a key that leaves a joint out holds it at rest.
local function sample(clip: Clip, key: string, t: number): { number }?
	local keys = clip.keys
	local named = false
	for _, k in keys do
		if k.pose[key] then
			named = true
			break
		end
	end
	if not named then
		return nil
	end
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
local function transformFor(motor: Motor6D, key: string, v: { number }): CFrame
	local r = math.rad
	local rotation, move
	if key == "Root" then
		rotation = CFrame.fromEulerAnglesYXZ(r(v[1] or 0), r(v[2] or 0), r(v[3] or 0))
		move = Vector3.new(v[4] or 0, v[5] or 0, v[6] or 0)
	else
		rotation = CFrame.fromEulerAnglesYXZ(r(v[1] or 0), r(v[2] or 0), r(v[3] or 0)) -- yaw * raise * side
			* CFrame.Angles(0, r(v[4] or 0), 0) -- twist first
		move = Vector3.zero
	end
	local c0, c1 = motor.C0, motor.C1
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
	for key, motor in rig.motors do
		-- the Animator rewrites Transform each frame on joints it animates; one it leaves alone (the R6 root) still
		-- holds our last pose, which must not carry over
		local current = if motor.Transform == rig.written[key] then CFrame.identity else motor.Transform
		for _, layer in { "base", "action" } do
			local playing = rig.layers[layer]
			if playing then
				local t, w = weightOf(playing, now)
				local v = sample(playing.clip, key, t)
				if v and w > 0 then
					current = current:Lerp(transformFor(motor, key, v), w)
				end
			end
		end
		motor.Transform = current
		rig.written[key] = current
	end
end

local function rigOf(character: Model): Rig?
	local existing = rigs[character]
	if existing then
		return existing
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return nil
	end
	local motors: { [string]: Motor6D } = {}
	for key, name in JOINTS do
		local motor = character:FindFirstChild(name, true)
		if motor and motor:IsA("Motor6D") then
			motors[key] = motor
		end
	end
	local rig: Rig
	rig = {
		motors = motors,
		layers = {},
		written = {},
		connection = RunService.Stepped:Connect(function()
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

-- Plays `clip` on a layer ("base" or "action"), replacing what was there. Returns false on a non-R6 body.
function R6Pose.play(character: Model, clip: Clip, layer: string?, speed: number?): boolean
	local rig = rigOf(character)
	if rig == nil then
		return false
	end
	rig.layers[layer or "action"] = { clip = clip, started = os.clock(), speed = speed or 1 }
	return true
end

-- Fades a layer out.
function R6Pose.stop(character: Model, layer: string?)
	local rig = rigs[character]
	local playing = rig and rig.layers[layer or "action"]
	if playing and not playing.stopAt then
		playing.stopAt = os.clock()
	end
end

function R6Pose.isR6(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.RigType == Enum.HumanoidRigType.R6
end

return R6Pose
