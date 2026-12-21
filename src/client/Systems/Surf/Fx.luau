--!strict
-- Local-only surf feel: the field of view widens with speed, the camera banks a little into carved turns, wind specks
-- stream past a camera-attached emitter, and the WindLoop plus sea FountainLoop follow the speed. begin() starts it,
-- setMotion() feeds it, finish() fades it all out (restoring the field of view it began from) and tears itself down.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local AudioMix = require(ReplicatedStorage.Shared.AudioMix)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local Sounds = require(script.Parent.Parent.Parent.Sounds)

local LOOPS = { "WindLoop", "FountainLoop" }
local FADE = 4 -- per second, for the volume and speed smoothing
local FOV_EASE = 6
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
local wind: Part? = nil
local windEmitter: ParticleEmitter? = nil
local folder: Folder? = nil
local players: { [string]: AudioPlayer } = {}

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
	for _, name in LOOPS do
		local p = makeLoop(name)
		if p then
			players[name] = p
		end
	end
	local part = Instance.new("Part")
	part.Name = "SurfWind"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(30, 14, 30)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Enabled = false
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Lifetime = NumberRange.new(0.3, 0.5)
	e.Speed = NumberRange.new(70, 90)
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(4, 4)
	e.Size = NumberSequence.new(1.2)
	e.Squash = NumberSequence.new(-0.9)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = 0.4
	e.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
	e.Parent = part
	part.Parent = workspace.CurrentCamera
	wind, windEmitter = part, e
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
	if wind then
		wind:Destroy()
		wind, windEmitter = nil, nil
	end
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
	local full = SurfConfig.SPEED
	local k = 1 - math.exp(-FADE * dt)
	shownSpeed += ((if active then targetSpeed else 0) - shownSpeed) * k
	local frac = math.clamp(shownSpeed / full, 0, 1)
	local fast = active and frac > 0.5
	local goal = startFov + SurfConfig.FOV_ADD * math.clamp((frac - FOV_FROM) / (1 - FOV_FROM), 0, 1)
	camera.FieldOfView += (goal - camera.FieldOfView) * (1 - math.exp(-FOV_EASE * dt))

	if wind and windEmitter then
		local look = camera.CFrame
		wind.CFrame = look
			* CFrame.new(0, 0, -6) -- ahead of the camera, streaming toward it
			* CFrame.Angles(0, math.pi, 0)
		windEmitter.Enabled = fast
		windEmitter.Rate = if fast then 40 * shownSpeed / full else 0
	end

	local gain = Sounds.ambienceGain()
	for name, p in players do
		local cue = AudioMix.CUES[name]
		p.Volume = cue.volume * AudioMix.BUSES[cue.bus] * gain * frac
	end

	if
		not active
		and shownSpeed < 0.5
		and math.abs(camera.FieldOfView - startFov) < 0.05
		and math.abs(shownBank) < 0.002
	then
		camera.FieldOfView = startFov
		teardown()
	end
end

function Fx.begin()
	if conn == nil then
		startFov = workspace.CurrentCamera.FieldOfView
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

return Fx
