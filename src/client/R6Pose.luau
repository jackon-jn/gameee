--!strict
-- Body motions for the field systems on any nearby R6 figure (docs/MVP-SPEC.md "Field systems"). When Shared.AssetIds
-- holds a published animation it plays; until then the joints are moved here, on this client only: every client that
-- should see the motion starts it. Writes Motor6D.Transform after the Animator, never C0 or C1.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AssetIds = require(ReplicatedStorage.Shared.AssetIds)
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local SwimConfig = require(ReplicatedStorage.Shared.SwimConfig)

local RANGE = 150 -- studs from the camera; past this nobody can tell
local EASE = 0.2 -- seconds in and out

local TAU = 2 * math.pi
local sin, cos = math.sin, math.cos

type Turns = { [string]: CFrame } -- joint name to its turn
type Motion = { at: (t: number) -> Turns, length: number? } -- a motion with a length plays once
type Active =
	{ name: string, motion: Motion, t: number, rate: number, weight: number, ending: boolean, halted: number? }
type Rig = { joints: { [string]: Motor6D }, root: BasePart, active: { Active }, tracks: { [string]: AnimationTrack } }

-- A limb swung `forward` and spread `out` from hanging straight down, in radians.
local function right(forward: number, out: number): CFrame
	return CFrame.Angles(0, 0, forward) * CFrame.Angles(-out, 0, 0)
end
local function left(forward: number, out: number): CFrame
	return CFrame.Angles(0, 0, -forward) * CFrame.Angles(-out, 0, 0)
end

local HIT_SHARE = MiningConfig.HIT_AT / MiningConfig.SWING_TIME

local MOTIONS = {
	MineSwing = {
		length = MiningConfig.SWING_TIME,
		at = function(t)
			local u = t / MiningConfig.SWING_TIME
			local arm = if u < HIT_SHARE * 0.6
				then math.lerp(1.6, 2.8, u / (HIT_SHARE * 0.6))
				elseif u < HIT_SHARE then math.lerp(2.8, 0.7, (u - HIT_SHARE * 0.6) / (HIT_SHARE * 0.4))
				else math.lerp(0.7, 1.6, (u - HIT_SHARE) / (1 - HIT_SHARE))
			return {
				["Right Shoulder"] = right(arm, 0),
				["Left Shoulder"] = left(arm * 0.7, -0.35),
				RootJoint = CFrame.Angles((1.6 - arm) * 0.12, 0, 0),
			}
		end,
	},
	RideTrot = {
		at = function(t)
			local bob = 0.06 * sin(t * TAU * 2)
			return {
				["Right Hip"] = right(1 + bob, 0.55),
				["Left Hip"] = left(1 + bob, 0.55),
				["Right Shoulder"] = right(0.85 - bob, 0),
				["Left Shoulder"] = left(0.85 - bob, 0),
				RootJoint = CFrame.Angles(0.06 + bob, 0, 0),
			}
		end,
	},
	RideGallop = {
		at = function(t)
			local rock = sin(t * TAU * 2)
			return {
				["Right Hip"] = right(0.8 + rock * 0.08, 0.5),
				["Left Hip"] = left(0.8 + rock * 0.08, 0.5),
				["Right Shoulder"] = right(1.25 - rock * 0.15, 0),
				["Left Shoulder"] = left(1.25 - rock * 0.15, 0),
				RootJoint = CFrame.Angles(0.42 + rock * 0.08, 0, 0),
				Neck = CFrame.Angles(-0.3, 0, 0),
			}
		end,
	},
	RideRear = { -- both hands on the reins while the mount stands on its hind legs
		length = MountConfig.REAR_TIME,
		at = function(t)
			local shake = 0.05 * sin(t * TAU * 3)
			return {
				["Right Hip"] = right(1.15, 0.5),
				["Left Hip"] = left(1.15, 0.5),
				["Right Shoulder"] = right(1.35 + shake, -0.15),
				["Left Shoulder"] = left(1.35 - shake, -0.15),
				RootJoint = CFrame.Angles(0.22 + shake, 0, 0),
			}
		end,
	},
	SwimIdle = {
		at = function(t)
			local scull, kick = sin(t * TAU * 0.5), sin(t * TAU * 0.8)
			return {
				["Right Shoulder"] = right(0.5 + scull * 0.25, 0.9 - scull * 0.2),
				["Left Shoulder"] = left(0.5 + scull * 0.25, 0.9 - scull * 0.2),
				["Right Hip"] = right(0.15 + kick * 0.3, 0.12),
				["Left Hip"] = left(0.15 - kick * 0.3, 0.12),
				RootJoint = CFrame.Angles(0.12, 0, 0),
			}
		end,
	},
	SwimStroke = {
		at = function(t)
			local pull, kick = (t * TAU * 0.9) % TAU, sin(t * TAU * 2.4)
			return {
				["Right Shoulder"] = right(1.6 + 1.4 * cos(pull), 0.25),
				["Left Shoulder"] = left(1.6 - 1.4 * cos(pull), 0.25),
				["Right Hip"] = right(kick * 0.35, 0.05),
				["Left Hip"] = left(-kick * 0.35, 0.05),
				RootJoint = CFrame.Angles(0, 0, 0.18 * sin(pull)), -- the engine lays a moving swimmer flat by itself
				Neck = CFrame.Angles(-0.8, 0, 0),
			}
		end,
	},
	SpinDash = {
		length = SwimConfig.SPIN_TIME,
		at = function(t)
			return {
				["Right Shoulder"] = right(3, 0),
				["Left Shoulder"] = left(3, 0),
				["Right Hip"] = right(0, 0),
				["Left Hip"] = left(0, 0),
				RootJoint = CFrame.Angles(0, 0, 2 * TAU * t / SwimConfig.SPIN_TIME),
			}
		end,
	},
	BoatSit = {
		at = function(t)
			local sway = 0.05 * sin(t * TAU * 0.3)
			return {
				["Right Shoulder"] = right(0.9 + sway, -0.2),
				["Left Shoulder"] = left(0.9 - sway, -0.2),
				["Right Hip"] = right(1.5, 0.1),
				["Left Hip"] = left(1.5, 0.1),
			}
		end,
	},
	CarryHold = {
		at = function()
			return { ["Right Shoulder"] = right(1.35, -0.1), ["Left Shoulder"] = left(1.35, -0.1) }
		end,
	},
	Carried = {
		at = function(t)
			local breath = 0.05 * sin(t * TAU * 0.4)
			return {
				RootJoint = CFrame.Angles(-1.45, 0, 0),
				["Right Shoulder"] = right(0.5 + breath, 0.1),
				["Left Shoulder"] = left(0.7 + breath, 0),
				["Right Hip"] = right(0.45, 0.05),
				["Left Hip"] = left(0.6, 0.05),
			}
		end,
	},
	CivilianIdle = {
		at = function(t)
			local breath = 0.04 * sin(t * TAU * 0.25)
			return {
				["Right Shoulder"] = right(breath, 0.05),
				["Left Shoulder"] = left(-breath, 0.05),
				["Right Hip"] = CFrame.identity,
				["Left Hip"] = CFrame.identity,
				RootJoint = CFrame.identity,
				Neck = CFrame.Angles(0, 0, 0.12 * sin(t * TAU * 0.07)),
			}
		end,
	},
	CivilianWalk = {
		at = function(t)
			local step = 0.6 * sin(t * TAU)
			return {
				["Right Shoulder"] = right(-step, 0),
				["Left Shoulder"] = left(step, 0),
				["Right Hip"] = right(step, 0),
				["Left Hip"] = left(-step, 0),
			}
		end,
	},
	CivilianSalute = {
		length = 2,
		at = function()
			return { ["Right Shoulder"] = right(2.5, -0.35) }
		end,
	},
} :: { [string]: Motion }

local rigs: { [Model]: Rig } = {}
local stepping: RBXScriptConnection? = nil

local R6Pose = {}

local function rigOf(model: Model): Rig?
	local known = rigs[model]
	if known and known.root:IsDescendantOf(model) then
		return known
	end
	local root, torso = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Torso")
	if not root or not root:IsA("BasePart") or not torso then
		return nil
	end
	local joints = {}
	for _, parent in { root :: Instance, torso } do
		for _, child in parent:GetChildren() do
			if child:IsA("Motor6D") then
				joints[child.Name] = child
			end
		end
	end
	local rig: Rig = { joints = joints, root = root, active = {}, tracks = {} }
	rigs[model] = rig
	return rig
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	for model, rig in rigs do
		if (#rig.active == 0 and not next(rig.tracks)) or not model:IsDescendantOf(Workspace) then
			rigs[model] = nil
			continue
		end
		local seen = camera ~= nil and (rig.root.Position - camera.CFrame.Position).Magnitude <= RANGE
		for i = #rig.active, 1, -1 do
			local active = rig.active[i]
			local length = active.motion.length
			local halted = active.halted or 0
			active.halted = halted - dt
			if halted <= 0 then
				active.t += dt * active.rate
			end
			if length and active.t >= length then
				active.ending = true
			end
			active.weight = math.clamp(active.weight + (if active.ending then -dt else dt) / EASE, 0, 1)
			if active.ending and active.weight == 0 then
				table.remove(rig.active, i)
			end
		end
		if not seen then
			continue
		end
		for _, active in rig.active do
			for name, turn in active.motion.at(math.min(active.t, active.motion.length or math.huge)) do
				local joint = rig.joints[name]
				if joint then
					joint.Transform = joint.Transform:Lerp(turn, active.weight)
				end
			end
		end
	end
	if not next(rigs) and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function load(animator: Animator, id: string, looped: boolean): AnimationTrack
	local animation = Instance.new("Animation")
	animation.AnimationId = id
	local track = animator:LoadAnimation(animation)
	track.Looped = looped
	track.Priority = Enum.AnimationPriority.Action
	return track
end

-- Plays the published animation. False when there is no id or no Animator to play it on.
local function playTrack(model: Model, rig: Rig, name: string, rate: number): boolean
	local id = AssetIds.animation(name)
	local animator = if id then model:FindFirstChildWhichIsA("Animator", true) else nil
	if not id or not animator then
		return false
	end
	local track = rig.tracks[name] or load(animator, id, MOTIONS[name].length == nil)
	rig.tracks[name] = track
	if not track.IsPlaying or not track.Looped then
		track:Play(EASE)
	end
	track:AdjustSpeed(rate)
	return true
end

-- Starts a motion on a figure, or changes its pace when it is already running. Later motions cover earlier ones where
-- both move a joint. A motion that plays once starts again from its beginning.
function R6Pose.play(model: Model, name: string, rate: number?)
	local rig, motion = rigOf(model), MOTIONS[name]
	assert(motion, name)
	if not rig then
		return
	end
	if not stepping then
		-- PreSimulation runs after the Animator has written the joints for this frame. Deferred, so it also comes after
		-- the other systems that pose players in the same event (CharacterAnims) and still before physics. It forgets
		-- models that have left, so it runs for published tracks too.
		stepping = RunService.PreSimulation:Connect(function(dt)
			task.defer(step, dt)
		end)
	end
	if playTrack(model, rig, name, rate or 1) then
		return
	end
	for _, active in rig.active do
		if active.name == name then
			active.rate = rate or 1
			active.ending = false
			if motion.length then
				active.t = 0
			end
			return
		end
	end
	table.insert(rig.active, { name = name, motion = motion, t = 0, rate = rate or 1, weight = 0, ending = false })
end

-- Holds a running motion where it is for a moment: the jar of a blow that bit.
function R6Pose.halt(model: Model, name: string, seconds: number)
	local rig = rigs[model]
	if not rig then
		return
	end
	local track = rig.tracks[name]
	if track and track.IsPlaying and track.Speed > 0 then
		local speed = track.Speed
		track:AdjustSpeed(0)
		task.delay(seconds, track.AdjustSpeed, track, speed)
	end
	for _, active in rig.active do
		if active.name == name then
			active.halted = seconds
		end
	end
end

-- Eases a motion out. Safe to call when it is not running.
function R6Pose.stop(model: Model, name: string)
	local rig = rigs[model]
	if not rig then
		return
	end
	local track = rig.tracks[name]
	if track then
		track:Stop(EASE)
	end
	for _, active in rig.active do
		if active.name == name then
			active.ending = true
		end
	end
end

return R6Pose
