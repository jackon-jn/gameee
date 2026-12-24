--!strict
-- The 3D stage behind the hero panel: the game's own R6 character on a rune platform in a ruin, lit and framed per step,
-- with an orbit camera the player can drag and zoom, poses for the roll, and the arrival and exit flights.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Dress = require(ReplicatedStorage.Shared.Dress)
local Looks = require(ReplicatedStorage.Shared.Looks)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local StageSet = require(script.Parent.StageSet)
local Theme = require(script.Parent.Parent.Parent.Theme)

local YAW = math.rad(95) -- turns the whole set, so the moon (latitude 28, Ambience STAGE clock) stands behind the arch
local HOME = CFrame.new(-7000, 200, -5600) * CFrame.Angles(0, YAW, 0)
local FOV = 40
local CHARACTER_HEIGHT = 3 -- the root part's height above the floor
local FRAMINGS = { -- focus height above the floor, distance in studs, pitch in degrees
	Face = { focus = 4.7, dist = 6, pitch = 4 },
	Attire = { focus = 3.2, dist = 13.5, pitch = 6 },
	Bloodline = { focus = 3.1, dist = 12, pitch = -5 },
	Final = { focus = 3.9, dist = 9.5, pitch = 5 },
} :: { [string]: { focus: number, dist: number, pitch: number } }
local SETTLE_RATE = 8.5 -- 1 / seconds: about 0.35 s to settle
local FRAME_RATE = 4.3 -- about 0.7 s for a step's framing
local DRAG_DEGREES = 0.35 -- a pixel at REFERENCE_WIDTH
local REFERENCE_WIDTH = 1280
local PITCH_MIN, PITCH_MAX = -8, 35
local DIST_MIN, DIST_MAX = 4.5, 18
local STICK_DEADZONE = 0.15
local STICK_TURN = 120 -- degrees a second at full tilt
local STICK_ZOOM = 8 -- studs a second
local FLOOR_CLEARANCE = 0.6
local DRIFT = 0.15 -- studs
local PARALLAX = 1.5 -- degrees
local INERTIA = 4 -- 1 / seconds the coasting after a drag dies in
local ARRIVE_SECONDS = 2.2
local LEAVE_SECONDS = 1.1
local ARRIVE_FROM = { dist = 89, pitch = 38, focus = 0, turn = math.pi / 2 } -- 55 up, 70 back
local LEAVE_TO = { dist = 2.6, pitch = 0, focus = 3.4 }
local RUN_SPEED = 1.8
local FADE = 0.2 -- seconds of a clip cross-fade
local TONE_RATE = 7
local KICK = 0.8 -- studs the camera pushes in on a reveal
local WALK_ID = "rbxassetid://180426354"
local MAX_REVEAL_RANK = 5
-- Joint turns of the poses, laid over the animation. Negative neck and root turns lift the head and chest.
local function right(forward: number, out: number): CFrame
	return CFrame.Angles(0, 0, forward) * CFrame.Angles(-out, 0, 0)
end
local function left(forward: number, out: number): CFrame
	return CFrame.Angles(0, 0, -forward) * CFrame.Angles(-out, 0, 0)
end
local POSES = {
	charge = {
		["Right Shoulder"] = right(-0.3, 0.8),
		["Left Shoulder"] = left(-0.3, 0.8),
		Neck = CFrame.Angles(-0.3, 0, 0),
		RootJoint = CFrame.Angles(-0.12, 0, 0),
	},
	reveal = {
		["Right Shoulder"] = right(2.8, 0.5),
		["Left Shoulder"] = left(2.8, 0.5),
		Neck = CFrame.Angles(-0.35, 0, 0),
		RootJoint = CFrame.Angles(-0.1, 0, 0),
	},
	lean = { RootJoint = CFrame.Angles(0.14, 0, 0) },
} :: { [string]: { [string]: CFrame } }
local POSE_SECONDS = { -- in and out
	charge = { 0.25, 0.25 },
	reveal = { 0.2, 0.4 },
	lean = { 0.2, 0.2 },
} :: { [string]: { number } }
local REVEAL_HOLD = 0.9

export type Step = "Face" | "Attire" | "Bloodline" | "Final"
export type Clip = "Idle" | "Walk" | "Run"
export type Stage = {
	show: (look: Looks.Look, blood: Bloodlines.Bloodline?) -> (),
	inset: (share: number) -> (),
	frame: (step: Step) -> (),
	arrive: () -> (),
	preview: (clip: Clip) -> (),
	flourish: () -> (),
	charge: (on: boolean) -> (),
	reveal: (entry: Bloodlines.Bloodline) -> (),
	leave: () -> (),
	destroy: () -> (),
}
type View = { yaw: number, pitch: number, dist: number, focus: number } -- angles in radians
type Flight = { start: number, seconds: number, from: View, to: View?, ease: (number) -> number, done: (() -> ())? }

local TAU = 2 * math.pi
local HeroStage = {}

local function easeOut(t: number): number
	return 1 - (1 - t) ^ 3
end
local function easeIn(t: number): number
	return t * t
end
local function viewOf(framing: { focus: number, dist: number, pitch: number }, yaw: number): View
	return { yaw = yaw, pitch = math.rad(framing.pitch), dist = framing.dist, focus = framing.focus }
end

function HeroStage.new(surface: GuiObject): Stage
	local still = GuiService.ReducedMotionEnabled
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera :: Camera
	local oldFov = camera.FieldOfView
	local model, set = StageSet(HOME)
	model.Parent = workspace -- before the clips load: one loaded outside the world never gets its length
	local conns: { RBXScriptConnection } = {}
	local alive = true

	-- The body: the game's own starter rig, the same for every player. Never the player's Roblox avatar.
	local body: Model? = nil
	local tracks: { [string]: AnimationTrack } = {}
	local joints: { [string]: Motor6D } = {}
	local source = StarterPlayer:FindFirstChild("StarterCharacter")
	if not (source and source:IsA("Model")) then
		warn("HeroStage: no StarterCharacter rig to show")
	else
		local wasArchivable = source.Archivable
		source.Archivable = true
		local copy = source:Clone() :: Model
		source.Archivable = wasArchivable
		local function animationId(name: string, fallback: string): string
			local found = copy:FindFirstChild(name, true)
			return if found and found:IsA("Animation") and found.AnimationId ~= "" then found.AnimationId else fallback
		end
		local ids: { [string]: string } = {
			Idle = animationId("Animation1", ""),
			Walk = animationId("WalkAnim", WALK_ID),
			Run = animationId("RunAnim", animationId("WalkAnim", WALK_ID)),
		}
		for _, item in copy:GetDescendants() do
			if item:IsA("LuaSourceContainer") then
				item:Destroy()
			end
		end
		local root = copy:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root.Anchored = true
			copy.PrimaryPart = root
		end
		local function quiet(item: Instance)
			if item:IsA("BasePart") then
				item.CanCollide = false
				item.CanQuery = false
				item.CanTouch = false
			end
		end
		for _, item in copy:GetDescendants() do
			quiet(item)
		end
		copy.DescendantAdded:Connect(quiet)
		copy:PivotTo(HOME * CFrame.new(0, CHARACTER_HEIGHT, 0)) -- an R6 body faces -Z, toward the camera
		copy.Parent = model
		body = copy
		for _, name in { "RootJoint", "Neck", "Right Shoulder", "Left Shoulder" } do
			local joint = copy:FindFirstChild(name, true)
			if joint and joint:IsA("Motor6D") then
				joints[name] = joint
			end
		end
		local humanoid = copy:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
			animator.Parent = humanoid
			for name, id in ids do
				if id ~= "" then
					local animation = Instance.new("Animation")
					animation.AnimationId = id
					animation.Parent = copy
					local ok, track = pcall(function(): AnimationTrack
						return (animator :: Animator):LoadAnimation(animation)
					end)
					if ok then
						track.Looped = true
						tracks[name] = track
					end
				end
			end
			if tracks.Idle then
				tracks.Idle:Play()
			end
		end
	end
	player:SetAttribute("InStage", true)

	-- Colour: rings, floor light and aura ease toward the bloodline's colour (gold without one).
	local tone, toneGoal = Theme.GOLD, Theme.GOLD
	set.tint(tone)

	-- Camera state: every number eases toward its goal.
	local cur: View = viewOf(FRAMINGS.Attire, 0)
	local goal: View = table.clone(cur)
	local rate = SETTLE_RATE
	local shift, shiftGoal = 0, 0 -- the panel's share of the screen
	local flight: Flight? = nil
	local kick = 0
	local calm = if still then 0 else 1 -- 1 when drift and parallax may show
	local pendingYaw, coast = 0, 0
	local dragging: InputObject? = nil
	local dragAt = Vector3.zero -- a free mouse reports no Delta, so drags are measured from positions
	local pinchStart = 0
	local stick = Vector2.zero
	local flare = 0 -- extra light that dies away

	local function locked(): boolean
		return flight ~= nil or not alive
	end
	local function turnOf(pixels: number): number
		return math.rad(DRAG_DEGREES * pixels * REFERENCE_WIDTH / math.max(camera.ViewportSize.X, 320))
	end
	local function limit()
		goal.pitch = math.clamp(goal.pitch, math.rad(PITCH_MIN), math.rad(PITCH_MAX))
		goal.dist = math.clamp(goal.dist, DIST_MIN, DIST_MAX)
	end

	local function sameDrag(input: InputObject): boolean
		local drag = dragging
		if not drag then
			return false
		end
		if drag.UserInputType == Enum.UserInputType.Touch then
			return input == drag
		end
		return input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	table.insert(
		conns,
		surface.InputBegan:Connect(function(input: InputObject)
			if
				not dragging
				and not locked()
				and (
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				dragging = input
				dragAt = input.Position
				coast = 0
				rate = SETTLE_RATE
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if sameDrag(input) and not locked() and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
				local moved = input.Position - dragAt
				dragAt = input.Position
				pendingYaw += turnOf(moved.X)
				goal.pitch += turnOf(moved.Y)
				limit()
			elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
				stick = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			local drag = dragging
			if
				drag
				and (
					input == drag
					or (
						drag.UserInputType == Enum.UserInputType.MouseButton1
						and input.UserInputType == drag.UserInputType
					)
				)
			then
				dragging = nil
			end
		end)
	)
	table.insert(
		conns,
		surface.InputChanged:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.MouseWheel and not locked() then
				rate = SETTLE_RATE
				goal.dist *= 0.9 ^ input.Position.Z
				limit()
			end
		end)
	)
	table.insert(
		conns,
		surface.TouchPinch:Connect(function(_, scale: number, _, state: Enum.UserInputState)
			if locked() then
				return
			end
			dragging = nil -- a second finger ends the drag, so the camera never jumps
			if state == Enum.UserInputState.Begin then
				pinchStart = goal.dist
			elseif pinchStart > 0 then
				rate = SETTLE_RATE
				goal.dist = pinchStart / math.max(scale, 0.05)
				limit()
			end
		end)
	)

	-- Poses are written to Motor6D.Transform after the Animator, at PreSimulation deferred as R6Pose does, never to C0/C1.
	local weights: { [string]: number } = { charge = 0, reveal = 0, lean = 0 }
	local aims: { [string]: number } = { charge = 0, reveal = 0, lean = 0 }
	local base: { [Motor6D]: CFrame } = {} -- the animation's own turn of each joint we pose
	local written: { [Motor6D]: CFrame } = {}
	local function poseStep(dt: number)
		if not alive then
			return
		end
		local used: { [Motor6D]: { { turn: CFrame, weight: number } } } = {}
		for name, weight in weights do
			local aim = aims[name]
			weight = math.clamp(
				weight + (aim - weight) * math.min(1, dt / POSE_SECONDS[name][if aim > weight then 1 else 2] * 2),
				0,
				1
			)
			if math.abs(aim - weight) < 0.01 then
				weight = aim
			end
			weights[name] = weight
			if weight > 0 then
				for jointName, turn in POSES[name] do
					local joint = joints[jointName]
					if joint then
						used[joint] = used[joint] or {}
						table.insert(used[joint], { turn = turn, weight = weight })
					end
				end
			end
		end
		for joint, previous in written do
			if not used[joint] then
				if joint.Transform == previous then
					joint.Transform = base[joint]
				end
				written[joint] = nil
			end
		end
		for joint, layers in used do
			local now = joint.Transform
			local last = written[joint]
			if not last or now ~= last then
				base[joint] = now -- the Animator wrote this frame
			end
			local result = base[joint]
			for _, layer in layers do
				result = result:Lerp(layer.turn, layer.weight)
			end
			joint.Transform = result
			written[joint] = joint.Transform
		end
	end
	table.insert(
		conns,
		RunService.PreSimulation:Connect(function(dt: number)
			task.defer(poseStep, dt)
		end)
	)

	local chargeLevel, chargeAim = 0, 0
	local function preview(next: Clip)
		aims.lean = if next == "Run" then 1 else 0
		for name, track in tracks do
			if name == next then
				track:Play(FADE)
				track:AdjustSpeed(if name == "Run" then RUN_SPEED else 1)
			else
				track:Stop(FADE)
			end
		end
	end

	-- One frame of the stage: camera, rings, lights.
	local function step(dt: number)
		camera.CameraType = Enum.CameraType.Scriptable -- the player scripts take it back on a respawn
		camera.FieldOfView = FOV
		local blend = 1 - math.exp(-dt * rate)

		if dragging == nil and coast ~= 0 then
			pendingYaw += coast * dt
			coast *= math.exp(-dt * INERTIA)
			if math.abs(coast) < 0.001 then
				coast = 0
			end
		end
		if dragging then
			coast = pendingYaw / math.max(dt, 1 / 240)
		end
		goal.yaw += pendingYaw
		pendingYaw = 0
		if stick.Magnitude > STICK_DEADZONE and not locked() then
			goal.yaw -= math.rad(stick.X * STICK_TURN) * dt
			goal.dist -= stick.Y * STICK_ZOOM * dt
			limit()
		end

		local live = flight
		if live then
			local u = math.clamp((os.clock() - live.start) / live.seconds, 0, 1)
			local to = live.to or goal
			local e = live.ease(u)
			cur.yaw = live.from.yaw + (to.yaw - live.from.yaw) * e
			cur.pitch = live.from.pitch + (to.pitch - live.from.pitch) * e
			cur.dist = live.from.dist + (to.dist - live.from.dist) * e
			cur.focus = live.from.focus + (to.focus - live.from.focus) * e
			if u >= 1 then
				flight = nil
				if live.to then
					goal = table.clone(live.to)
				end
				if live.done then
					live.done()
				end
			end
		else
			cur.yaw += (goal.yaw - cur.yaw) * blend
			cur.pitch += (goal.pitch - cur.pitch) * blend
			cur.dist += (goal.dist - cur.dist) * blend
			cur.focus += (goal.focus - cur.focus) * blend
		end
		shift += (shiftGoal - shift) * (if still then 1 else 1 - math.exp(-dt * SETTLE_RATE))
		kick *= math.exp(-dt * 4)
		calm += ((if dragging or flight or still then 0 else 1) - calm) * math.min(1, dt * 3)

		local dist = cur.dist - kick * KICK
		local direction = Vector3.new(
			math.sin(cur.yaw) * math.cos(cur.pitch),
			math.sin(cur.pitch),
			-math.cos(cur.yaw) * math.cos(cur.pitch)
		)
		local focus = Vector3.new(0, cur.focus, 0)
		local at = focus + direction * dist
		at = Vector3.new(at.X, math.max(at.Y, FLOOR_CLEARANCE), at.Z)
		local frame = CFrame.lookAt(HOME:PointToWorldSpace(at), HOME:PointToWorldSpace(focus))
		local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
		frame += frame.RightVector * (-shift * dist * math.tan(math.rad(FOV / 2)) * aspect)
		if calm > 0.001 then
			local now = os.clock()
			frame *= CFrame.new(math.sin(now * 0.31) * DRIFT * calm, math.sin(now * 0.23) * DRIFT * calm, 0)
			if UserInputService.MouseEnabled then
				local m, size = UserInputService:GetMouseLocation(), camera.ViewportSize
				local nx = math.clamp(m.X / math.max(size.X, 1) * 2 - 1, -1, 1)
				local ny = math.clamp(m.Y / math.max(size.Y, 1) * 2 - 1, -1, 1)
				frame *= CFrame.Angles(-ny * math.rad(PARALLAX) * calm, -nx * math.rad(PARALLAX) * calm, 0)
			end
		end
		camera.CFrame = frame

		if tone ~= toneGoal then
			tone = tone:Lerp(toneGoal, 1 - math.exp(-dt * TONE_RATE))
			if math.abs(tone.R - toneGoal.R) + math.abs(tone.G - toneGoal.G) + math.abs(tone.B - toneGoal.B) < 0.01 then
				tone = toneGoal
			end
			set.tint(tone)
		end
		-- Ruins between the camera and the character step aside, so an orbit never hides them.
		local flat = Vector3.new(1, 0, 1)
		local toHero = (HOME.Position - frame.Position) * flat
		local way = toHero.Unit
		for _, p in set.tall do
			local rel = (p.Position - frame.Position) * flat
			local along = rel:Dot(way)
			local reach = if p.Shape == Enum.PartType.Cylinder then p.Size.Y / 2 else math.max(p.Size.X, p.Size.Z) / 2
			local blocks = along > -reach
				and along < toHero.Magnitude - 1.5
				and (rel - way * along).Magnitude < reach + 1.5
			local want = if blocks then 1 else 0
			p.LocalTransparencyModifier += (want - p.LocalTransparencyModifier) * math.min(1, dt * 8)
		end

		chargeLevel += (chargeAim - chargeLevel) * math.min(1, dt * 8)
		local turn = if still then 0 else 1 + 4 * chargeLevel
		for _, ring in set.rings do
			ring.image.Rotation = (ring.image.Rotation + ring.speed * turn * dt) % 360
		end
		set.gather.Enabled = chargeLevel > 0.05 and not still
		flare *= math.exp(-dt * 3)
		local now = os.clock()
		for i, entry in set.lights do
			-- the flicker also forces a redraw: a lamp built while the camera was far away is not drawn until it changes
			local lift = if entry.light == set.floor then chargeLevel + flare * 3 else 0
			entry.light.Brightness = entry.base * (1 + lift) * (1 + math.sin(now * (5.1 + i)) * 0.03)
		end
	end
	RunService:BindToRenderStep("HeroStage", Enum.RenderPriority.Camera.Value + 1, step)

	local function burst(count: number)
		if not still then
			set.sparks:Emit(count)
		end
	end
	local function pulse(wave: { part: Part, stroke: UIStroke }, size: number, seconds: number)
		if still then
			return
		end
		local gui = wave.part:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
		wave.part.Size = Vector3.new(2, 0.05, 2)
		wave.stroke.Transparency = 0.1
		gui.Enabled = true
		local grow = TweenService:Create(
			wave.part,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(size, 0.05, size) }
		)
		local fade =
			TweenService:Create(wave.stroke, TweenInfo.new(seconds, Enum.EasingStyle.Quad), { Transparency = 1 })
		grow:Play()
		fade:Play()
		task.delay(seconds, function()
			if alive then
				gui.Enabled = false
			end
		end)
	end
	local function fly(seconds: number, to: View?, ease: (number) -> number)
		local finished = false
		flight = {
			start = os.clock(),
			seconds = seconds,
			from = table.clone(cur),
			to = to,
			ease = ease,
			done = function()
				finished = true
			end,
		}
		dragging, coast, pendingYaw = nil, 0, 0
		while not finished and alive do
			task.wait()
		end
	end

	local stage = {} :: Stage
	function stage.show(look: Looks.Look, blood: Bloodlines.Bloodline?)
		if body then
			Dress(body, look, blood and blood.color)
		end
		toneGoal = if blood then blood.color else Theme.GOLD
		set.aura(blood ~= nil)
	end
	function stage.inset(share: number)
		shiftGoal = math.clamp(share, 0, 0.6)
	end
	function stage.frame(name: Step)
		local framing = FRAMINGS[name]
		goal = viewOf(framing, math.round(cur.yaw / TAU) * TAU) -- the nearest front, so no turn is unwound
		rate = FRAME_RATE
		coast, pendingYaw = 0, 0
		if still then
			cur = table.clone(goal)
		end
		preview("Idle")
	end
	function stage.arrive()
		if still then
			return
		end
		Sounds.play("Whoosh")
		local from: View = {
			yaw = goal.yaw + ARRIVE_FROM.turn,
			pitch = math.rad(ARRIVE_FROM.pitch),
			dist = ARRIVE_FROM.dist,
			focus = ARRIVE_FROM.focus,
		}
		cur = from
		fly(ARRIVE_SECONDS, nil, easeOut)
	end
	stage.preview = preview
	function stage.flourish()
		pulse(set.waves[1], 18, 0.9)
		burst(10)
		flare = 1
	end
	function stage.charge(on: boolean)
		chargeAim = if on then 1 else 0
		aims.charge = chargeAim
	end
	function stage.reveal(entry: Bloodlines.Bloodline)
		local rarity = Bloodlines.RARITIES[entry.rarity]
		local rank = if rarity then rarity.rank else 1
		local color = if rarity then rarity.color else Theme.GOLD
		flare = 2
		kick = if still then 0 else 1
		burst(24 + rank * 6)
		pulse(set.waves[1], 24, 1.1)
		if rank >= 3 and not still then
			set.pillar.Transparency = 0.5
			set.pillar.Size = Vector3.new(70, 4, 4)
			TweenService:Create(set.pillar, TweenInfo.new(1.4), { Transparency = 1, Size = Vector3.new(70, 1, 1) })
				:Play()
		end
		if rank >= MAX_REVEAL_RANK and not still then
			task.delay(0.35, function()
				if alive then
					pulse(set.waves[2], 30, 1.3)
					set.streaks:Emit(14)
				end
			end)
		end
		aims.reveal = 1
		task.delay(REVEAL_HOLD, function()
			aims.reveal = 0
		end)
		local head = if body then body:FindFirstChild("Head") else nil
		if head and head:IsA("BasePart") then
			local old = head:FindFirstChild("RevealName")
			if old then
				old:Destroy()
			end
			local gui = Instance.new("BillboardGui")
			gui.Name = "RevealName"
			gui.Adornee = head
			gui.AlwaysOnTop = true
			gui.LightInfluence = 0
			gui.Size = UDim2.fromOffset(360, 90)
			gui.StudsOffset = Vector3.new(0, 2.6, 0)
			gui.Parent = head
			local labels: { TextLabel } = {}
			local lines: { { text: string, size: number, color: Color3 } } = {
				{ text = entry.name, size = 40, color = color },
				{ text = entry.rarity, size = 20, color = color:Lerp(Color3.new(1, 1, 1), 0.4) },
			}
			for i, line in lines do
				local label = Theme.label(gui, line.text, { size = line.size, title = true, color = line.color })
				label.AnchorPoint = Vector2.new(0.5, 0)
				label.Position = UDim2.fromScale(0.5, if i == 1 then 0 else 0.58)
				label.Size = UDim2.fromScale(1, if i == 1 then 0.58 else 0.36)
				label.TextXAlignment = Enum.TextXAlignment.Center
				label.TextTransparency = 1
				local stroke = Theme.stroke(label, Theme.SHADOW, 2, 1)
				table.insert(labels, label)
				stroke.Transparency = 1
			end
			local function fade(to: number, seconds: number)
				for _, label in labels do
					local info = TweenInfo.new(seconds)
					TweenService:Create(label, info, { TextTransparency = to }):Play()
					local stroke = label:FindFirstChildOfClass("UIStroke")
					if stroke then
						TweenService:Create(stroke, info, { Transparency = to }):Play()
					end
				end
			end
			fade(0, 0.3)
			task.delay(3.3, function()
				if gui.Parent then
					fade(1, 0.5)
				end
			end)
			task.delay(3.9, function()
				gui:Destroy()
			end)
		end
	end
	function stage.leave()
		Sounds.play("Whoosh")
		flare = 3
		burst(20)
		pulse(set.waves[1], 20, 0.8)
		if still then
			return
		end
		set.wisps:Emit(16)
		fly(
			LEAVE_SECONDS,
			{ yaw = cur.yaw, pitch = math.rad(LEAVE_TO.pitch), dist = LEAVE_TO.dist, focus = LEAVE_TO.focus },
			easeIn
		)
	end
	function stage.destroy()
		if not alive then
			return
		end
		alive = false
		RunService:UnbindFromRenderStep("HeroStage")
		for _, conn in conns do
			conn:Disconnect()
		end
		camera.FieldOfView = oldFov
		player:SetAttribute("InStage", nil)
		model:Destroy()
	end
	return stage
end

return HeroStage
