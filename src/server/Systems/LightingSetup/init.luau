--!strict
-- Muted golden-hour baseline for Lighting, and the ONLY creator of the Grade effect (client Ambience drives its values).
-- Creates the Sky, Bloom and the Atmosphere / SunRays / Grade effects only when the place has none, with muted warm
-- starting values. Ambience (client) then drives them from WorldClock's cycle every frame,
-- so nothing here freezes time or fights the day cycle. The sky's shooting stars are in the client LightingSetup.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local LightingSetup = {}

local function ensure(className: string, name: string?): Instance
	local found = Lighting:FindFirstChildOfClass(className)
	if found then
		return found
	end
	local made = Instance.new(className)
	if name then
		made.Name = name
	end
	made.Parent = Lighting
	return made
end

function LightingSetup.start()
	Lighting.GeographicLatitude = 28 -- a low, long sun arc: more of the day is gold, the cycle still runs in full
	Lighting.EnvironmentDiffuseScale = VisualDirection.ENV_DIFFUSE
	Lighting.EnvironmentSpecularScale = VisualDirection.ENV_SPECULAR
	pcall(function()
		workspace.Terrain.GrassLength = VisualDirection.GRASS_LENGTH
	end)
	workspace.GlobalWind = VisualDirection.WIND
	Lighting.ShadowSoftness = VisualDirection.SHADOW_SOFTNESS

	local sky = ensure("Sky", nil) :: Sky
	sky.StarCount = 3000
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9

	local atmosphere = ensure("Atmosphere", nil) :: Atmosphere
	atmosphere.Color = Color3.fromRGB(236, 196, 150)
	atmosphere.Decay = Color3.fromRGB(240, 150, 90)
	atmosphere.Density = 0.34
	atmosphere.Haze = 1.7
	atmosphere.Glare = 0.35
	atmosphere.Offset = 0.3 -- far landmarks keep their colour against the sky
	(atmosphere :: any).StartDistance = VisualDirection.HAZE_START -- Ambience pulls it in as the fog thickens

	local bloom = ensure("BloomEffect", nil) :: BloomEffect
	bloom.Intensity = VisualDirection.BLOOM.intensity
	bloom.Size = VisualDirection.BLOOM.size
	bloom.Threshold = VisualDirection.BLOOM.threshold

	local rays = ensure("SunRaysEffect", "SunRays") :: SunRaysEffect
	rays.Intensity = 0.14
	rays.Spread = 0.8

	if not Lighting:FindFirstChild("Grade") then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "Grade"
		grade.TintColor = Color3.fromRGB(255, 240, 222)
		grade.Saturation = 0.04
		grade.Contrast = 0.08
		grade.Parent = Lighting
	end
end

return LightingSetup
