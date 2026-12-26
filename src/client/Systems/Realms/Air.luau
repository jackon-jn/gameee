--!strict
-- What floats in the air of three places, in boxes that go with the camera: gold dust on the sky isles, embers rising
-- over the volcano and in the underworld, and red mist low over the underworld's floor. Realms steps it ten times a
-- second. Off under a roof. Rates: shared/EffectBudget.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Realms)
local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)

local DOT = "rbxassetid://126019832229202"
local PUFF = "rbxassetid://140176376084070"
local GLINT = "rbxasset://textures/particles/sparkles_main.dds"

local FLOOR = Config.UNDERWORLD.centre.Y - Config.UNDERWORLD.size.Y / 2
local ROOF, ROOF_SECONDS = 40, 0.5 -- studs over the eye that count as indoors, and how often it is looked at

local Air = {}

local layers: { [string]: ParticleEmitter } = {}
local running = false
local roofed, nextLook = false, 0

local function layer(name: string, size: Vector3, texture: string): ParticleEmitter
	local part = Instance.new("Part")
	part.Name = "Air" .. name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Rate, e.Enabled = 0, false
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = part
	part.Parent = Workspace
	return e
end

local function fade(clearest: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, clearest),
		NumberSequenceKeypoint.new(0.6, clearest),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function build(): { [string]: ParticleEmitter }
	local embers = layer("Embers", Vector3.new(50, 20, 50), DOT)
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 150, 64), Color3.fromRGB(190, 60, 30))
	embers.Size = NumberSequence.new(0.25, 0)
	embers.Lifetime = NumberRange.new(2.5, EffectBudget.LIFE.Embers)
	embers.Speed = NumberRange.new(2, 5)
	embers.SpreadAngle = Vector2.new(30, 30)
	embers.Acceleration = Vector3.new(0.8, 0.3, 0.4) -- the drift
	embers.LightEmission, embers.LightInfluence = 1, 0

	local dust = layer("SkyDust", Vector3.new(50, 20, 50), GLINT)
	dust.Color = ColorSequence.new(Color3.fromRGB(255, 236, 190))
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.27, 0.07),
		NumberSequenceKeypoint.new(1, 0.27, 0.07),
	})
	dust.Transparency = fade(0.2)
	dust.Lifetime = NumberRange.new(5, EffectBudget.LIFE.SkyDust)
	dust.Speed = NumberRange.new(0.3, 0.8)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.LightEmission, dust.LightInfluence = 0.6, 0

	local mist = layer("RedMist", Vector3.new(110, 4, 110), PUFF)
	mist.Color = ColorSequence.new(Color3.fromRGB(150, 40, 50))
	mist.Size = NumberSequence.new(14, 24)
	mist.Transparency = fade(0.85)
	mist.Lifetime = NumberRange.new(EffectBudget.LIFE.RedMist)
	mist.Speed = NumberRange.new(0.5, 1.5)
	mist.SpreadAngle = Vector2.new(80, 80)
	mist.Rotation, mist.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-4, 4)
	mist.LightInfluence = 0.5
	mist.ZOffset = -8 -- behind whoever stands in it
	return { Embers = embers, SkyDust = dust, RedMist = mist }
end

local function underRoof(eye: Vector3): boolean
	local now = os.clock()
	if now >= nextLook then
		nextLook = now + ROOF_SECONDS
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		local character = Players.LocalPlayer.Character
		params.FilterDescendantsInstances = if character then { character } else {}
		roofed = Workspace:Raycast(eye, Vector3.new(0, ROOF, 0), params) ~= nil
	end
	return roofed
end

-- `volcano`: embers per second there; `isles`, `underworld`: 0..1 of being in it; `scale`: WeatherConfig.particleScale.
function Air.step(eye: Vector3, volcano: number, isles: number, underworld: number, scale: number)
	local wanted = volcano > 0 or isles > 0 or underworld > 0
	if not wanted and not running then
		return
	end
	running = wanted
	if next(layers) == nil then
		layers = build()
	end
	local open = if wanted and not underRoof(eye) then 1 else 0
	local rates = {
		Embers = math.max(volcano, EffectBudget.rate("Embers", scale) * underworld),
		SkyDust = EffectBudget.rate("SkyDust", scale) * isles,
		RedMist = EffectBudget.rate("RedMist", scale) * underworld,
	}
	for name, e in layers do
		e.Rate = rates[name] * open
		e.Enabled = e.Rate > 0
		local at = if name == "RedMist" then Vector3.new(eye.X, math.max(FLOOR + 7, eye.Y - 14), eye.Z) else eye;
		(e.Parent :: Part).CFrame = CFrame.new(at)
	end
end

return Air
