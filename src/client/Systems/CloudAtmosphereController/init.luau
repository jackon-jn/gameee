--!strict
-- The sky by height, client only: painted cumulus round the horizon at ground level, a whiteout inside the cloud
-- layer, a sunlit cloud sea above it and black, starry space over a curved planet. Ambience stays the only writer of
-- Lighting: it passes its finished look through `step`, which below the clouds only thins the engine's cloud cover, so
-- the day and night cycle is simply still there on the way down. Heights and counts: shared/CloudAtmosphereConfig.
--
-- Trigger the breach effect from any client system (a flight skill, a finisher, the Tower's climb):
--   CloudAtmosphereController.breach(position, velocity)        -- strength follows the speed
--   CloudAtmosphereController.breach(position, velocity, 0.6)   -- or a fixed 0 to 1
-- Players who cross the layer's edges fast enough trigger it by themselves.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local Palettes = require(script.Parent.Ambience.Palettes)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local Breach = require(script.Breach)
local Cumulus = require(script.Cumulus)
local Looks = require(script.Looks)
local Planet = require(script.Planet)
local Whiteout = require(script.Whiteout)

local STEP = 0.1 -- seconds between looks at the player's height

local Controller = {}

local daySky: Sky? = nil
local starSky: Sky? = nil
local starry = false
local baseSpread = 0.8

local function makeStars(day: Sky): Sky
	local stars = day:Clone()
	for _, face in { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" } do
		(stars :: any)[face] = Config.TEXTURES.stars
	end
	stars.Name = "StarSky"
	stars.SunAngularSize = 5
	stars.MoonAngularSize = 9 -- not the day sky's: a Blood Moon shrinks that one to 0
	return stars
end

-- The Book Tower's cloud glows (Neon) so it reads through the ground's haze. In the clear air above it would burn out
-- to flat white, so there it is lit by the sun like the other clouds. Only on this client.
local function lightCrown(sunlit: boolean)
	for _, model in CollectionService:GetTagged("Skyline") do
		if model:GetAttribute("SkylineFloating") then
			for _, puff in model:GetDescendants() do
				if puff:IsA("BasePart") then
					puff.Material = if sunlit then Enum.Material.SmoothPlastic else Enum.Material.Neon
				end
			end
		end
	end
end

-- Swaps the Sky object inside the whiteout, where nobody can see it happen.
local function showStars(on: boolean)
	if on == starry then
		return
	end
	local day = daySky or Lighting:FindFirstChildOfClass("Sky")
	if not day then
		return
	end
	local stars = starSky or makeStars(day)
	daySky, starSky, starry = day, stars, on
	lightCrown(on)
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if on then
		day.Parent = nil
		stars.Parent = Lighting
		if rays then
			baseSpread = rays.Spread
			rays.Spread = 0.35
		end
	else
		stars.Parent = nil
		day.Parent = Lighting
		if rays then
			rays.Spread = baseSpread
		end
	end
end

-- Called by Ambience about ten times a second with the finished look; returns the look for the height of `eye`.
function Controller.step(look: Palettes.Look, eye: Vector3): Palettes.Look
	local mist, above, space = Config.weights(eye.Y)
	local low = Players.LocalPlayer:GetAttribute("QualityTier") == "Performance"
	local painted = Cumulus.update(eye, look, mist, eye.Y < Config.middle())
	look.cover *= 1 - (1 - Config.HERO_CLOUDS.thin) * painted
	local over = eye.Y > Config.middle()
	showStars(over)
	Planet.floor(eye.Y, over)
	Planet.update(eye, space, low)
	local clock = Lighting.ClockTime
	Whiteout.update(mist, Looks.daylight(clock), Config.lowSun(clock))
	if mist == 0 and above == 0 then
		return look
	end
	return Looks.at(look, clock, mist, above, space)
end

-- Clouds part round `position` along `velocity`. `amount` 0 to 1; left out, it follows the speed.
function Controller.breach(position: Vector3, velocity: Vector3, amount: number?)
	Breach.play(position, velocity, math.clamp(amount or Config.strength(velocity.Magnitude), 0, 1))
end

function Controller.start()
	Breach.start()
	local elapsed, quietUntil, lastEdge = 0, 0, 0
	local lastRoot: BasePart? = nil
	local last = Vector3.zero
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < STEP then
			return
		end
		local character = Players.LocalPlayer.Character
		local root = character and character.PrimaryPart
		if root and root == lastRoot then
			-- measured, not AssemblyLinearVelocity: lifts and scripted flights move the character by CFrame
			local at = root.Position
			local velocity = (at - last) / elapsed
			local edge = Config.crossing(at.Y, velocity.Y, elapsed)
			if edge and (edge ~= lastEdge or os.clock() > quietUntil) then
				lastEdge = edge
				quietUntil = os.clock() + Config.BREACH.cooldown
				local ahead = math.max((edge - at.Y) / velocity.Y, 0.12) -- always in front, or the camera never sees it
				Controller.breach(at + velocity * ahead, velocity)
			end
		end
		lastRoot = root
		last = if root then root.Position else Vector3.zero
		elapsed = 0
	end)
	assert(VisualDirection.TIERS.Performance, "the low tier was renamed: Controller.step checks for it by name")
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(Breach.stopCamera)
end

return Controller
