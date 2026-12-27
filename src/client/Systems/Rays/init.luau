--!strict
-- Light shafts and valley mist from invisible anchor parts. `GodRay` parts get a Beam from their top face to their
-- bottom face, faded out between dusk and dawn; `ValleyMist` parts get a soft Box smoke emitter (parts that already
-- carry an emitter, like the ravine mist, keep it). Twice a second only anchors within CULL_DISTANCE of the camera and
-- allowed by the QualityTier attribute are switched on, nearest first while the beam budget lasts (shared/EffectBudget);
-- the rest cost nothing. On a phone only the nearest mist box runs, with fewer, larger and softer puffs, and only the
-- nearest few emitters of the world's fires (Fires).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local Fires = require(script.Fires)
local LightShaft = require(script.Parent.Parent.LightShaft)
local TaggedSet = require(script.Parent.Parent.TaggedSet)

local STEP = 0.5 -- seconds between culling passes (2 Hz)
local SHAFT_COLOR = ColorSequence.new(Color3.fromRGB(255, 228, 170))
local MIST_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local OPACITY = 0.5 -- peak beam opacity in the middle of its length, at full daylight
local PHONE_SIZE, PHONE_OPACITY = 1.5, 0.7 -- a phone's few puffs of valley mist, as shares of the box's own

-- `rate`, `size` and `fade` are the emitter's own; `thin`: it wears the phone's now.
type Mist = { emitter: ParticleEmitter, rate: number, size: NumberSequence, fade: NumberSequence, thin: boolean }

local Rays = {}

local beams: { [BasePart]: Beam } = {}
local serials: { [BasePart]: number } = {}
local mists: { [BasePart]: Mist } = {}
local made: { [BasePart]: { Instance } } = {} -- instances this system created, destroyed when the anchor leaves
local nextSerial = 0

-- 0 at night, 1 by mid-morning, back to 0 by dusk (Ambience: dusk 18.5, dawn 6).
local function dayFade(clock: number): number
	return math.clamp((clock - 6) / 2, 0, 1) * math.clamp((18.5 - clock) / 2, 0, 1)
end

local function addRay(part: BasePart)
	local half = part.Size.Y / 2
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, half, 0)
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -half, 0)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = top, bottom
	beam.Width0, beam.Width1 = part.Size.X, part.Size.X
	beam.Texture = MIST_TEXTURE -- a soft smoke card: an untextured beam draws a hard-edged wedge over the ground
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength = 1
	beam.TextureSpeed = 0
	beam.Color = SHAFT_COLOR
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Enabled = false
	top.Parent, bottom.Parent, beam.Parent = part, part, part
	beams[part] = beam
	made[part] = { top, bottom, beam }
	nextSerial += 1
	serials[part] = nextSerial
end

local function keep(part: BasePart, e: ParticleEmitter)
	e.Enabled = false
	mists[part] = { emitter = e, rate = e.Rate, size = e.Size, fade = e.Transparency, thin = false }
end

local function mapped(sequence: NumberSequence, change: (value: number) -> number): NumberSequence
	local points = {}
	for i, point in sequence.Keypoints do
		points[i] = NumberSequenceKeypoint.new(point.Time, change(point.Value), point.Envelope)
	end
	return NumberSequence.new(points)
end

local function setThin(mist: Mist, thin: boolean)
	if mist.thin == thin then
		return
	end
	mist.thin = thin
	local e = mist.emitter
	e.Rate = if thin then EffectBudget.RATES.ValleyMist.phone else mist.rate
	e.Size = if thin
		then mapped(mist.size, function(studs)
			return studs * PHONE_SIZE
		end)
		else mist.size
	e.Transparency = if thin
		then mapped(mist.fade, function(clear)
			return 1 - (1 - clear) * PHONE_OPACITY
		end)
		else mist.fade
end

local function addMist(part: BasePart)
	local existing = part:FindFirstChildOfClass("ParticleEmitter")
	if existing then
		keep(part, existing)
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Texture = MIST_TEXTURE
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Color = ColorSequence.new(Color3.fromRGB(156, 182, 178)) -- teal valley fog (reference look)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 24), NumberSequenceKeypoint.new(1, 46) })
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.75),
		NumberSequenceKeypoint.new(0.7, 0.8),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(12, 16)
	e.Rate = EffectBudget.RATES.ValleyMist.pc
	e.Speed = NumberRange.new(0.3, 1)
	e.SpreadAngle = Vector2.new(60, 60)
	e.RotSpeed = NumberRange.new(-6, 6)
	e.LightInfluence = 1
	e.Parent = part
	keep(part, e)
	made[part] = { e }
end

local function remove(part: BasePart)
	local mist = mists[part]
	if mist then
		setThin(mist, false) -- the ravine's own emitter may stream in again
	end
	local list = made[part]
	if list then
		for _, inst in list do
			inst:Destroy()
		end
	end
	beams[part], serials[part], mists[part], made[part] = nil, nil, nil, nil
end

function Rays.start()
	local rays = TaggedSet.watch("GodRay", addRay, remove)
	local boxes = TaggedSet.watch("ValleyMist", addMist, remove)
	Fires.start()
	local camera = workspace.CurrentCamera :: Camera
	local player = Players.LocalPlayer
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		acc = 0
		local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string] or VisualDirection.TIERS.Ultra
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local scale = WeatherConfig.particleScale(tier.weather, touch)
		local origin = camera.CFrame.Position
		local cull = VisualDirection.CULL_DISTANCE
		local fade = dayFade(Lighting.ClockTime)
		local sequence = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 1 - OPACITY * fade),
			NumberSequenceKeypoint.new(0.7, 1 - OPACITY * fade),
			NumberSequenceKeypoint.new(1, 1),
		})
		local near: { { beam: Beam, away: number } } = {}
		for _, part in rays.parts do
			local allowed = tier.godRays == "all" or (tier.godRays == "half" and serials[part] % 2 == 0)
			local away = (part.Position - origin).Magnitude
			if allowed and fade > 0.01 and away <= cull then
				table.insert(near, { beam = beams[part], away = away })
			else
				beams[part].Enabled = false
			end
		end
		table.sort(near, function(a, b)
			return a.away < b.away
		end)
		local room = EffectBudget.godRays(LightShaft.count(), scale)
		for i, ray in near do
			ray.beam.Enabled = i <= room
			ray.beam.Transparency = sequence
		end

		-- on a phone only the nearest box emits; the one left behind fades out over its puffs' 16 s
		local phone = scale <= WeatherConfig.TOUCH_SCALE
		local nearest, least = nil, math.huge
		for _, part in boxes.parts do
			local away = (part.Position - origin).Magnitude
			if away < least then
				nearest, least = part, away
			end
		end
		for _, part in boxes.parts do
			local mist = mists[part]
			setThin(mist, phone)
			mist.emitter.Enabled = tier.mist
				and (part.Position - origin).Magnitude <= cull
				and (not phone or part == nearest)
		end
		Fires.step(origin, phone)
	end)
end

return Rays
