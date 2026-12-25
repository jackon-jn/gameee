--!strict
-- Local-only surf feel: the field of view widens with speed, the camera banks a little into carved turns, wind specks
-- stream past a camera-attached emitter, and the WindLoop (plus the sea FountainLoop on a page) follow the speed.
-- begin(mode) starts it, setMotion() feeds it, finish() fades it all out (restoring the field of view it began from)
-- and tears itself down. crash() bursts dust, grass and sparks where a sword rider hit a wall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local Debris = game:GetService("Debris")
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)

type Mode = { full: number, fovAdd: number, loops: { string } }
local MODES: { [string]: Mode } = {
	Page = { full = SurfConfig.SPEED, fovAdd = SurfConfig.FOV_ADD, loops = { "WindLoop", "FountainLoop" } },
	Sword = { full = SurfConfig.SWORD.MAX_SPEED, fovAdd = SurfConfig.SWORD.FOV_ADD, loops = { "WindLoop" } },
}
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local PUFF = "rbxasset://textures/particles/smoke_main.dds"
local FADE = 4 -- per second, for the volume and speed smoothing
local FOV_EASE = 6
local HOME_FOV = 70 -- the resting view; the camera's own value may still be easing back from a gallop
local WIND_FROM = 1 / 3 -- fraction of full speed where the wind lines start
local WIND_RATE = 70 -- lines per second in all, at full speed (before the quality scale)
local WIND_SOFT = "rbxasset://textures/glow.png" -- built-in soft dot; stretched it is a soft line
local WIND_SIDE = 11 -- studs left and right of the view's centre line where the strips sit
local FOV_FROM = 0.3 -- fraction of full speed where the field of view starts to widen
local BANK = 0.05 -- radians of camera roll per radian per second of turning (the body leans 0.15)
local MAX_BANK = math.rad(6)
local BANK_EASE = 5
local BANK_STEP = "SurfBank"

local Fx = {}

local conn: RBXScriptConnection? = nil
local active = false
local targetSpeed, shownSpeed = 0, 0
local targetTurn, shownBank = 0, 0
local startFov = 70
local wind: { Part } = {} -- two strips, left and right, so the middle where the player looks stays clear
local windEmitters: { ParticleEmitter } = {}
local folder: Folder? = nil
local players: { [string]: AudioPlayer } = {}
local mode: Mode = MODES.Page

local function makeLoop(name: string): AudioPlayer?
	local asset = Sounds.IDS[name]
	if not asset or asset == "" then
		return nil
	end
	local p = Instance.new("AudioPlayer")
	p.Name = "Surf_" .. name
	p.Asset = asset
	p.Looping = true
	p.Volume = 0
	local output = Instance.new("AudioDeviceOutput")
	local w = Instance.new("Wire")
	w.SourceInstance, w.TargetInstance = p, output
	p.Parent = folder
	output.Parent = p
	w.Parent = p
	p:Play()
	return p
end

local function build()
	local f = Instance.new("Folder")
	f.Name = "SurfFx"
	f.Parent = SoundService
	folder = f
	for _, name in mode.loops do
		local p = makeLoop(name)
		if p then
			players[name] = p
		end
	end
	for _ = 1, 2 do
		local part = Instance.new("Part")
		part.Name = "SurfWind"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Transparency = 1
		part.Size = Vector3.new(9, 14, 30)
		local e = Instance.new("ParticleEmitter")
		e.Texture = WIND_SOFT
		e.Rate = 0
		e.Enabled = false
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Lifetime = NumberRange.new(0.3, 0.5)
		e.Speed = NumberRange.new(70, 90)
		e.EmissionDirection = Enum.NormalId.Front
		e.SpreadAngle = Vector2.new(2, 2)
		e.Size = NumberSequence.new(7) -- long
		e.Squash = NumberSequence.new(-0.97) -- and thin
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.LightEmission = 0.5
		e.Color = ColorSequence.new(Color3.fromRGB(240, 246, 255))
		e.Parent = part
		part.Parent = workspace.CurrentCamera
		table.insert(wind, part)
		table.insert(windEmitters, e)
	end
end

local function teardown()
	if conn then
		conn:Disconnect()
		conn = nil
		RunService:UnbindFromRenderStep(BANK_STEP)
	end
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(players)
	for _, part in wind do
		part:Destroy()
	end
	table.clear(wind)
	table.clear(windEmitters)
end

-- After the camera script (as Feel's shake): roll the camera it placed into the turn.
local function bank(dt: number)
	local goal = if active then math.clamp(targetTurn * BANK, -MAX_BANK, MAX_BANK) else 0
	shownBank += (goal - shownBank) * (1 - math.exp(-BANK_EASE * dt))
	local camera = workspace.CurrentCamera
	camera.CFrame *= CFrame.Angles(0, 0, shownBank)
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	local full = mode.full
	local k = 1 - math.exp(-FADE * dt)
	shownSpeed += ((if active then targetSpeed else 0) - shownSpeed) * k
	local frac = math.clamp(shownSpeed / full, 0, 1)
	local fast = active and frac > WIND_FROM and Players.LocalPlayer:GetAttribute("InTome") ~= true -- not in the menu
	local goal = startFov + mode.fovAdd * math.clamp((frac - FOV_FROM) / (1 - FOV_FROM), 0, 1)
	local base = ViewAngle.base()
	base += (goal - base) * (1 - math.exp(-FOV_EASE * dt))
	ViewAngle.setBase(base)

	if #wind == 2 then
		local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
			or VisualDirection.TIERS.Ultra
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local rate = WIND_RATE * frac * WeatherConfig.particleScale(tier.weather, touch) / 2 -- per strip
		for i, part in wind do
			part.CFrame = camera.CFrame
				* CFrame.new(if i == 1 then -WIND_SIDE else WIND_SIDE, 0, -6) -- ahead of the camera, streaming toward it
				* CFrame.Angles(0, math.pi, 0)
			windEmitters[i].Enabled = fast
			windEmitters[i].Rate = if fast then rate else 0
		end
	end

	local gain = Sounds.ambienceGain()
	for name, p in players do
		local cue = AudioMix.CUES[name]
		p.Volume = cue.volume * AudioMix.BUSES[cue.bus] * gain * frac
	end

	if not active and shownSpeed < 0.5 and math.abs(base - startFov) < 0.05 and math.abs(shownBank) < 0.002 then
		ViewAngle.setBase(startFov)
		teardown()
	end
end

function Fx.begin(modeName: string)
	if conn == nil then
		mode = MODES[modeName] or MODES.Page
		startFov = HOME_FOV
		build()
		shownSpeed, shownBank = 0, 0
		conn = RunService.Heartbeat:Connect(step)
		RunService:BindToRenderStep(BANK_STEP, Enum.RenderPriority.Camera.Value + 1, bank)
	end
	active = true
end

-- Speed in studs/s and turning in radians/s, as the ride steers this frame.
function Fx.setMotion(speed: number, turn: number)
	targetSpeed, targetTurn = speed, turn
end

function Fx.finish()
	active = false
end

local function burst(
	parent: Attachment,
	texture: string,
	color: ColorSequence,
	count: number,
	speed: NumberRange,
	size: number
)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Rate = 0
	e.Color = color
	e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Speed = speed
	e.SpreadAngle = Vector2.new(70, 70)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Drag = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Parent = parent
	e:Emit(count)
end

-- A sword crash at `at` against a wall facing `normal`: a puff of dust, flung grass bits and a ring of bright sparks.
function Fx.crash(at: Vector3, normal: Vector3)
	local holder = Instance.new("Part")
	holder.Name = "SurfCrash"
	holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch, holder.CastShadow =
		true, false, false, false, false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.lookAt(at, at + normal) * CFrame.Angles(-math.pi / 2, 0, 0) -- local Y (emit) faces off the wall
	holder.Parent = workspace
	local a = Instance.new("Attachment")
	a.Parent = holder
	burst(a, PUFF, ColorSequence.new(Color3.fromRGB(214, 190, 150)), 18, NumberRange.new(6, 14), 3)
	burst(a, PUFF, ColorSequence.new(Color3.fromRGB(150, 190, 80)), 14, NumberRange.new(14, 24), 0.8)
	burst(a, SPARK, ColorSequence.new(Color3.fromRGB(255, 236, 180)), 24, NumberRange.new(20, 34), 0.9)
	Debris:AddItem(holder, 1.5)
end

return Fx
