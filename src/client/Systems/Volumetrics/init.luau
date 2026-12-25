--!strict
-- Layered fog: rings of soft beams that keep the camera at their centre, lit by the lamps and the sun, thicker at dawn
-- and in bad weather. Reads the Atmosphere that Ambience writes and changes no lighting itself. Off by day in clear
-- weather, under water, under ground, above the clouds, in the tome menu, on the Performance tier and on touch devices.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local CloudAtmosphereConfig = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local VolumetricConfig = require(ReplicatedStorage.Shared.VolumetricConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Underwater = require(script.Parent.Underwater)

local UPDATE_SECONDS = 0.1
local EASE_SECONDS = 6 -- the same as Ambience's weather blend

local Volumetrics = {}

local rings: { { Beam } } = {}

local function buildRing(host: Part, index: number): { Beam }
	local ring = VolumetricConfig.RINGS[index]
	local sides = VolumetricConfig.SIDES
	local corners: { Attachment } = {}
	for i = 1, sides do
		local angle = 2 * math.pi * (i - 1 + index * 0.4) / sides -- turned a little per ring, so corners never line up
		local corner = Instance.new("Attachment")
		corner.Position = Vector3.new(math.cos(angle), 0, math.sin(angle)) * ring.radius
		corner.Parent = host
		corners[i] = corner
	end
	local beams: { Beam } = {}
	for i = 1, sides do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = corners[i], corners[i % sides + 1]
		beam.CurveSize0, beam.CurveSize1 = 0, 0
		beam.Segments = 1
		beam.FaceCamera = true
		beam.Width0, beam.Width1 = ring.height, ring.height
		beam.Texture = VolumetricConfig.TEXTURE
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1 / ring.repeats
		beam.TextureSpeed = ring.drift
		beam.LightInfluence = VolumetricConfig.LIGHT_INFLUENCE
		beam.LightEmission = 0
		beam.Enabled = false
		beam.Parent = host
		beams[i] = beam
	end
	return beams
end

local function ringsAllowed(): number
	local player = Players.LocalPlayer
	if player:GetAttribute("VolumetricFog") == false or player:GetAttribute("InTome") == true then
		return 0
	end
	local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string] or VisualDirection.TIERS.Ultra
	if UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		return math.min(tier.fogRings, VolumetricConfig.TOUCH_RINGS)
	end
	return tier.fogRings
end

-- How much of the fog reaches this camera: none over the clouds, under water or under the ground.
local function reach(at: Vector3): number
	if at.Y < WorldLayout.UNDER_Y / 2 then
		return 0
	end
	return CloudAtmosphereConfig.groundShare(at.Y) * (1 - Underwater.share()) * (1 - CaveLayout.gloomAt(at))
end

function Volumetrics.start()
	if not VolumetricConfig.ENABLED then
		return
	end
	local host = Instance.new("Part")
	host.Name = "VolumetricFog"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.one
	for index in VolumetricConfig.RINGS do
		rings[index] = buildRing(host, index)
	end
	host.Parent = workspace.CurrentCamera

	local weatherFog = 0
	local pending = 0
	RunService:BindToRenderStep("VolumetricFog", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		if host.Parent ~= camera then
			host.Parent = camera
		end
		local position = camera.CFrame.Position
		host.CFrame = CFrame.new(position)
		pending += dt
		if pending < UPDATE_SECONDS then
			return
		end
		local firstArrival = Players.LocalPlayer:GetAttribute("FirstArrival") == true -- a new player's vista stays clear
		local id = if firstArrival then "Clear" else workspace:GetAttribute("Weather")
		local goal = VolumetricConfig.THICKNESS[if type(id) == "string" then id else "Clear"] or 0
		weatherFog += math.clamp(goal - weatherFog, -pending / EASE_SECONDS, pending / EASE_SECONDS)
		pending = 0

		local count = ringsAllowed()
		local thickness = math.max(weatherFog, VolumetricConfig.hourly(Lighting.ClockTime)) * reach(position)
		local drawn = thickness >= VolumetricConfig.LEAST
		local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		local tint = VolumetricConfig.TINT
		local air = if atmosphere then atmosphere.Color else Color3.new(1, 1, 1)
		local color = ColorSequence.new(Color3.new(air.R * tint.R, air.G * tint.G, air.B * tint.B))
		local clear = NumberSequence.new(1 - VolumetricConfig.layer(thickness, count))
		for index, beams in rings do
			local on = drawn and index <= count
			for _, beam in beams do
				beam.Enabled = on
				if on then
					beam.Color = color
					beam.Transparency = clear
				end
			end
		end
	end)
end

return Volumetrics
