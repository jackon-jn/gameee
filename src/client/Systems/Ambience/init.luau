--!strict
-- Client-only sky: ClockTime from the server's CycleStart, palettes, weather blends, rain, shooting stars, lightning.
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Palettes = require(script.Palettes)

local Ambience = {}

local BLEND_SECONDS = 6
local RAIN_RATE = 220
local STORM_RATE = 520
local RAIN_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local function ensure<T>(parent: Instance, className: string, name: string?): T
	local found = parent:FindFirstChildOfClass(className)
	if found then
		return found :: any
	end
	local made = Instance.new(className)
	if name then
		made.Name = name
	end
	made.Parent = parent
	return made :: any
end

local weights: { [string]: number } = { Rain = 0, Storm = 0, Fog = 0, Starfall = 0 }

local function currentWeather(): string
	local id = workspace:GetAttribute("Weather")
	return if type(id) == "string" then id else "Clear"
end

local function buildRain(): (Part, ParticleEmitter)
	local part = Instance.new("Part")
	part.Name = "RainEmitter"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(70, 1, 70)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = RAIN_TEXTURE
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Lifetime = NumberRange.new(0.9, 1.1)
	emitter.Speed = NumberRange.new(90, 110)
	emitter.Size = NumberSequence.new(2.5)
	emitter.Squash = NumberSequence.new(-0.85)
	emitter.Transparency = NumberSequence.new(0.55)
	emitter.LightEmission = 0.3
	emitter.Color = ColorSequence.new(Color3.fromRGB(190, 205, 225))
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Parent = part
	return part, emitter
end

local function streak(camera: Camera)
	local angle = math.random() * math.pi * 2
	local elevation = math.rad(25 + math.random() * 45)
	local dir =
		Vector3.new(math.cos(angle) * math.cos(elevation), math.sin(elevation), math.sin(angle) * math.cos(elevation))
	local from = camera.CFrame.Position + dir * 420
	local travel = Vector3.new(math.random() - 0.5, -0.35, math.random() - 0.5).Unit * 160
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 232, 170)
	part.Size = Vector3.new(0.8, 0.8, 22)
	part.CFrame = CFrame.lookAt(from, from + travel)
	part.Parent = camera
	TweenService
		:Create(part, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { CFrame = part.CFrame + travel, Transparency = 1 })
		:Play()
	Debris:AddItem(part, 1)
end

function Ambience.start()
	local atmosphere = ensure(Lighting, "Atmosphere", nil) :: Atmosphere
	local grade = Lighting:FindFirstChild("Grade")
	if not (grade and grade:IsA("ColorCorrectionEffect")) then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "Grade"
		made.Parent = Lighting
		grade = made
	end
	local colorGrade = grade :: ColorCorrectionEffect
	local clouds = ensure(workspace.Terrain, "Clouds", nil) :: Clouds

	local camera = workspace.CurrentCamera :: Camera
	local rainPart, rain = buildRain()
	rainPart.Parent = camera
	local nextStar = 0

	RunService.RenderStepped:Connect(function(dt: number)
		local cycleStart = workspace:GetAttribute("CycleStart")
		if type(cycleStart) ~= "number" then
			return
		end
		local cam = workspace.CurrentCamera
		if cam and cam ~= camera then -- camera object replaced (respawn quirks): follow it
			camera = cam
			rainPart.Parent = camera
		end

		local clockTime = WorldClock.phaseAt(workspace:GetServerTimeNow() - cycleStart)
		Lighting.ClockTime = clockTime
		local look = Palettes.at(clockTime)

		local active = currentWeather()
		local step = dt / BLEND_SECONDS
		for id, weight in weights do
			local target = if id == active then 1 else 0
			weights[id] = weight + math.clamp(target - weight, -step, step)
			local overlay = Palettes.OVERLAYS[id]
			if overlay and weights[id] > 0.001 then
				look = Palettes.lerp(look, Palettes.overlayTarget(look, overlay), weights[id])
			end
		end

		Lighting.Ambient = look.ambient
		Lighting.OutdoorAmbient = look.outdoor
		Lighting.Brightness = look.brightness
		Lighting.ExposureCompensation = look.exposure
		atmosphere.Density = look.density
		atmosphere.Haze = look.haze
		atmosphere.Color = look.atmoColor
		atmosphere.Decay = look.decay
		atmosphere.Glare = look.glare
		colorGrade.TintColor = look.tint
		colorGrade.Saturation = look.saturation
		colorGrade.Contrast = look.contrast
		clouds.Cover = look.cover
		clouds.Density = look.cloudDensity
		clouds.Color = look.cloudColor

		local rate = RAIN_RATE * weights.Rain + STORM_RATE * weights.Storm
		rain.Rate = rate
		rain.Enabled = rate > 1
		rainPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 45, 0))

		if weights.Starfall > 0.5 then
			nextStar -= dt
			if nextStar <= 0 then
				nextStar = 0.5 + math.random()
				streak(camera)
			end
		end
	end)

	Net.onClient("World.Lightning", function(position: any)
		if typeof(position) ~= "Vector3" then
			return
		end
		colorGrade.Brightness = 0.35
		TweenService:Create(colorGrade, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		local top = position + Vector3.new(0, 160, 0)
		local points = { top }
		local segments = 7
		for i = 1, segments - 1 do
			local base = top:Lerp(position, i / segments)
			table.insert(points, base + Vector3.new((math.random() - 0.5) * 24, 0, (math.random() - 0.5) * 24))
		end
		table.insert(points, position)
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local bolt = Instance.new("Part")
			bolt.Anchored = true
			bolt.CanCollide = false
			bolt.CanQuery = false
			bolt.CanTouch = false
			bolt.CastShadow = false
			bolt.Material = Enum.Material.Neon
			bolt.Color = Color3.fromRGB(200, 220, 255)
			bolt.Size = Vector3.new(1.2, 1.2, (b - a).Magnitude)
			bolt.CFrame = CFrame.lookAt((a + b) / 2, b)
			bolt.Parent = camera
			TweenService:Create(bolt, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			Debris:AddItem(bolt, 0.3)
		end
	end)
end

return Ambience
