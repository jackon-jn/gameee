--!strict
-- Client-only sky: ClockTime from the server's CycleStart, palettes, weather blends, rain, shooting stars, lightning.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local CloudAtmosphereConfig = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local CloudAtmosphereController = require(script.Parent.CloudAtmosphereController)
local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Islands = require(ReplicatedStorage.Shared.Islands)
local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local LightingPresetConfig = require(ReplicatedStorage.Shared.LightingPresetConfig)
local Moods = require(script.Moods)
local Palettes = require(script.Palettes)
local LandmarkLayout = require(ReplicatedStorage.Shared.LandmarkLayout)
local PlateauLayout = require(ReplicatedStorage.Shared.PlateauLayout)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local WorldEraConfig = require(ReplicatedStorage.Shared.WorldEraConfig)
local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Aurora = require(script.Aurora)
local ChainedMoon = require(script.ChainedMoon)
local EclipseRays = require(script.EclipseRays)
local Skyline = require(script.Skyline)
local Weather = require(script.Weather)
local WetPaving = require(script.WetPaving)
local Sounds = require(script.Parent.Parent.Sounds)
local Realms = require(script.Parent.Realms)
local Underwater = require(script.Parent.Underwater)

local Ambience = {}

local localPlayer = game:GetService("Players").LocalPlayer
local FLOOR = VisualDirection.AMBIENT_FLOOR
local AMBIENT_SCALE = VisualDirection.AMBIENT_SCALE

-- Scales the palette fill down (full PBR sky lighting fills the shade) but keeps canopy undersides from going black.
local function floorColor(c: Color3, floor: Color3): Color3
	local k = AMBIENT_SCALE
	return Color3.new(math.max(c.R * k, floor.R), math.max(c.G * k, floor.G), math.max(c.B * k, floor.B))
end

-- How much of the open sky's weather reaches a camera: none over the clouds, under water or under the ground.
local function openAir(at: Vector3): number
	if at.Y < WorldLayout.UNDER_Y / 2 then
		return 0
	end
	return CloudAtmosphereConfig.groundShare(at.Y) * (1 - Underwater.share()) * (1 - CaveLayout.gloomAt(at))
end

local HIDE_SECONDS = 1.2 -- fade to black and back, around the jump from the golden first minute to the real hour
local ZONE_BLEND_SECONDS = 4 -- a region's mood
local STUDY_AMBIENT = Color3.fromRGB(58, 48, 42)
-- the tome menu's character stage: always the same clear moonlit night, whatever the world's hour and weather
local STAGE = { clock = 18.8, ambient = Color3.fromRGB(46, 54, 74), density = 0.42, haze = 2, exposure = 0.3 }
local SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local UPDATE_SECONDS = 0.1 -- lighting writes at 10 Hz; a 20-minute day moves too slowly to see the steps
local DUSK, DAWN = 18.5, 6
local WAVE_SPEED = 40 -- studs per second, NightGlow wave from the WeatherCentre
local TOLLS, TOLL_GAP, TOLL_VOLUME = 3, 2.4, 0.35

-- NightGlow: windows and lanterns. The day look is whatever the build set; night is Neon in GlowColor, or the glowing
-- MaterialVariant that the part's GlowVariant attribute names (leaded panes instead of a flat slab).
type DayLook = { material: Enum.Material, variant: string, color: Color3, lights: { Light } }
local glows: { [BasePart]: DayLook } = {}
local WINDOW_PANE = "Cap_LitWindow" -- every window without a variant of its own: Neon slabs burn out to lemon yellow
local RAIN_EARLY = 0.9 -- hours: under rain clouds the lamps are lit before dusk
local lit = false
local waveId = 0

local function setGlow(part: BasePart, on: boolean)
	local day = glows[part]
	if not day then
		return
	end
	local glowColor = part:GetAttribute("GlowColor")
	local name = part:GetAttribute("GlowVariant") or (glowColor == GlowConfig.NIGHT_WINDOW and WINDOW_PANE)
	local pane = if on and type(name) == "string" then MaterialService:FindFirstChild(name) else nil
	if pane and pane:IsA("MaterialVariant") then
		part.Material, part.MaterialVariant = pane.BaseMaterial, pane.Name
	else
		part.Material = if on then Enum.Material.Neon else day.material
		part.MaterialVariant = day.variant
	end
	part.Color = if on and typeof(glowColor) == "Color3" then glowColor else day.color
	for _, light in day.lights do
		light.Enabled = on
	end
end

local function trackGlow(inst: Instance)
	if not inst:IsA("BasePart") or glows[inst] then
		return
	end
	local lights = {} -- shortcut: lights are read once here; a Light added to a glow part later is not switched
	for _, child in inst:GetDescendants() do
		if child:IsA("Light") then
			table.insert(lights, child)
		end
	end
	glows[inst] = { material = inst.Material, variant = inst.MaterialVariant, color = inst.Color, lights = lights }
	setGlow(inst, lit)
end

-- FarGlow: a landmark that turns Neon in GlowColor only beyond FAR_GLOW studs, so it reads through the mist from
-- afar without looking flat up close. A part's FarGlowAt attribute moves its switch distance (the World Tree crown).
local FAR_GLOW = 1500
-- A mini-boss lair's mood fades in from LAIR_FAR studs of its home and is full at LAIR_NEAR.
local LAIR_FAR, LAIR_NEAR = 400, 150
-- The Sea mood fades in toward the south and east coasts (+Z, +X): none SEA_FROM out, full past the cliff foot.
local SEA_FROM, SEA_FULL = WorldLayout.PLAY_HALF - 300, WorldLayout.PLAY_HALF + 100
type FarLook = { material: Enum.Material, color: Color3, on: boolean, at: number }
local farGlows: { [BasePart]: FarLook } = {}

local function setFar(part: BasePart, look: FarLook, on: boolean)
	look.on = on
	local glowColor = part:GetAttribute("GlowColor")
	part.Material = if on then Enum.Material.Neon else look.material
	part.Color = if on and typeof(glowColor) == "Color3" then glowColor else look.color
end

local function centrePosition(): Vector3
	local centre = CollectionService:GetTagged("WeatherCentre")[1]
	if centre and centre:IsA("BasePart") then
		return centre.Position
	elseif centre and centre:IsA("Model") then
		return centre:GetPivot().Position
	end
	return Vector3.zero
end

local function switchGlows(on: boolean, wave: boolean)
	lit = on
	waveId += 1
	local id = waveId
	local centre = centrePosition()
	local queue: { { part: BasePart, at: number } } = {}
	for part in glows do
		local delay = if wave then (part.Position - centre).Magnitude / WAVE_SPEED else 0
		if delay <= 0 then
			setGlow(part, on)
		else
			table.insert(queue, { part = part, at = delay })
		end
	end
	if #queue == 0 then
		return
	end
	table.sort(queue, function(a, b)
		return a.at < b.at
	end)
	-- One thread walks the sorted queue instead of one task.delay per part; each part flips at its own delay.
	task.spawn(function()
		local started = os.clock()
		local index = 1
		while index <= #queue and waveId == id do
			local elapsed = os.clock() - started
			while index <= #queue and queue[index].at <= elapsed do
				setGlow(queue[index].part, on)
				index += 1
			end
			if index <= #queue then
				task.wait(queue[index].at - elapsed)
			end
		end
	end)
end

local function tolls()
	for i = 0, TOLLS - 1 do
		task.delay(i * TOLL_GAP, function()
			Sounds.play("Bell", nil, TOLL_VOLUME)
		end)
	end
end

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

local weights: { [string]: number } = { Rain = 0, Storm = 0, Fog = 0, Snow = 0, Starfall = 0 }

local function currentWeather(): string
	local id = workspace:GetAttribute("Weather")
	if localPlayer:GetAttribute("FirstArrival") == true then
		return "Clear" -- a first-time player sees the golden hour (client only; the world clock runs on)
	end
	return if type(id) == "string" then id else "Clear"
end

local function emitterPart(name: string, size: Vector3): (Part, ParticleEmitter)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARKLE_TEXTURE
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Parent = part
	return part, emitter
end

-- Warm dust drifting in the air around the camera (day and golden hour).
local function buildMotes(): (Part, ParticleEmitter)
	local part, emitter = emitterPart("MoteEmitter", Vector3.new(40, 16, 40))
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Lifetime = NumberRange.new(6, 9)
	emitter.Speed = NumberRange.new(0.3, 1)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0.3),
		NumberSequenceKeypoint.new(0.8, 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new(0.35)
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 226, 170))
	return part, emitter
end

-- One emitter per kingdom, attached to the camera: pollen, ash, motes. Its rate follows that realm's mood weight.
local function buildRealmFx(fx: Kingdoms.Fx): (Part, ParticleEmitter)
	local part, emitter = emitterPart("RealmFx", Vector3.new(60, 30, 60))
	emitter.Texture = fx.texture
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Lifetime = NumberRange.new(5, 8)
	emitter.Speed = NumberRange.new(fx.speed * 0.5, fx.speed)
	emitter.EmissionDirection = if fx.drift < 0 then Enum.NormalId.Bottom else Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Acceleration = Vector3.new(0.6, fx.drift, 0.3) -- drift < 0 falls (ash), > 0 rises (pollen)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, fx.size),
		NumberSequenceKeypoint.new(0.8, fx.size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new(0.3)
	emitter.LightEmission = if fx.drift < 0 then 0 else 1 -- below 1 the spark picture's black edge shows as a smudge
	emitter.Color = ColorSequence.new(fx.color)
	return part, emitter
end

-- Petals falling round the camera under the World Tree: Breeze's leaf (a round dot squashed to a sliver) in pink.
local function buildPetals(): (Part, ParticleEmitter)
	local part, emitter = buildRealmFx({
		texture = "rbxasset://textures/whiteCircle.png",
		color = GlowConfig.CROWN_TONES.WtCrownD,
		rate = 0,
		speed = 2,
		size = 0.5,
		drift = -0.7,
	})
	emitter.Name = "Petals"
	emitter.Squash = NumberSequence.new(-0.9)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-120, 120)
	emitter.LightInfluence = 0.6 -- not black at night: the crown above them glows
	return part, emitter
end

-- Noctis Blood Moon: a crimson disc on a billboard far out along the moon's direction (no image asset). The real moon
-- shrinks away under it while that realm's weight is up. Hills nearer than the billboard still hide it.
local BLOOD_MOON_DISTANCE = 2000
local NIGHT_SKY_COVER = 0.9 -- Clouds.Cover that hides the moon's chains and the northern light whole
local ECLIPSE_SUN_DISTANCE = 900 -- nearer than the moon: at 2,000 the red haze swallows the ring
-- about 35 degrees high in the south-west (south is +Z, west is -X)
local ECLIPSE_NIGHT_DIRECTION =
	Vector3.new(-math.cos(math.rad(35)), math.sin(math.rad(35)), math.cos(math.rad(35))).Unit

-- A far, unlit billboard on an invisible part that follows the camera; `degrees` is the disc's size in the sky.
local function buildSkyDisc(name: string, degrees: number, distance: number): (Part, BillboardGui)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	local size = 2 * distance * math.tan(math.rad(degrees / 2))
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size * 1.6, size * 1.6) -- scale is studs on a BillboardGui; the outer 0.6 is the halo
	gui.LightInfluence = 0
	gui.Brightness = 4 -- the night grade darkens world GUIs too; at 1 the moon reads as a dim maroon smudge
	gui.Enabled = false
	gui.Parent = part
	return part, gui
end

local function disc(gui: BillboardGui, scale: number, color: Color3): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(scale, scale)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = f
	f.Parent = gui
	return f
end

-- The eclipse's black sun: a black disc, a thin bright red ring just outside it, a soft dark red halo and a fan of rays.
local function buildEclipseSun(degrees: number): (Part, (number, number) -> ())
	local part, gui = buildSkyDisc("EclipseSun", degrees, ECLIPSE_SUN_DISTANCE)
	local halo = disc(gui, 1, Color3.fromRGB(110, 10, 14))
	local ring = disc(gui, 1.07 / 1.6, Color3.fromRGB(255, 56, 36))
	local sun = disc(gui, 1 / 1.6, Color3.new(0, 0, 0))
	local showRays = EclipseRays.build(part, ECLIPSE_SUN_DISTANCE * math.tan(math.rad(degrees / 2)))
	return part,
		function(visible: number, particleScale: number)
			showRays(visible, particleScale)
			gui.Enabled = visible > 0.01
			halo.BackgroundTransparency = 1 - visible * 0.35
			ring.BackgroundTransparency = 1 - visible
			sun.BackgroundTransparency = 1 - visible
		end
end

local function buildBloodMoon(degrees: number): (Part, (number) -> ())
	local part, gui = buildSkyDisc("BloodMoon", degrees, BLOOD_MOON_DISTANCE)
	local halo = disc(gui, 1, Color3.fromRGB(150, 20, 28))
	local moon = disc(gui, 1 / 1.6, Color3.new(1, 1, 1))
	local shade = Instance.new("UIGradient") -- lit upper-left limb, dark lower-right
	shade.Color = ColorSequence.new(Color3.fromRGB(236, 84, 64), Color3.fromRGB(96, 10, 18))
	shade.Rotation = 40
	shade.Parent = moon
	return part,
		function(visible: number)
			gui.Enabled = visible > 0.01
			moon.BackgroundTransparency = 1 - visible
			halo.BackgroundTransparency = 1 - visible * 0.22
		end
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
	-- the underworld's fog: it draws only while the Atmosphere is out of Lighting (below)
	Lighting.FogColor, Lighting.FogStart, Lighting.FogEnd = Realms.FOG.color, Realms.FOG.from, Realms.FOG.to
	-- the server's LightingSetup creates Grade; this system only drives its values
	local grade = Lighting:WaitForChild("Grade", 10)
	if not (grade and grade:IsA("ColorCorrectionEffect")) then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "Grade"
		made.Parent = Lighting
		grade = made
	end
	local colorGrade = grade :: ColorCorrectionEffect
	local clouds = ensure(workspace.Terrain, "Clouds", nil) :: Clouds
	local sunRays = ensure(Lighting, "SunRaysEffect", "SunRays") :: SunRaysEffect

	local camera = workspace.CurrentCamera :: Camera
	Skyline.start()
	Weather.start(camera)
	WetPaving.start()
	local wind = 1 -- last strength written to GlobalWind
	local motePart, motes = buildMotes()
	motePart.Parent = camera
	local nextStar = 0
	local moodWeights: { [string]: number } = {} -- mood zone id -> 0..1; the zone we are in eases up, the rest ease down
	local swampWeight = 0 -- eases the same way, along the swamp trail
	local valeWeight, tarnWeight = 0, 0 -- the same, in the Golden Vale and round Mirror Tarn
	local lairWeight = 0 -- eases like the zone moods, so a waystone arrival or respawn near a lair does not pop
	local seaWeight = 0 -- the same, for the coast
	local plateauWeight = 0 -- the same, for the sandstone plateau
	local capitalWeight, townWeight = 0, 0 -- the same, for the capital and for every lantern town (Moods.capital)
	local realmFx: { [string]: ParticleEmitter } = {}
	local realmParts: { Part } = {}
	for id, kingdom in Kingdoms.BY_ID do
		local fxPart, fxEmitter = buildRealmFx(kingdom.fx)
		fxPart.Parent = camera
		realmFx[id] = fxEmitter
		table.insert(realmParts, fxPart)
	end
	local petalPart, petals = buildPetals()
	petalPart.Parent = camera
	table.insert(realmParts, petalPart)
	local sky = Lighting:FindFirstChildOfClass("Sky")
	local baseMoon = if sky then sky.MoonAngularSize else 9
	local bloodScale = 0
	for _, kingdom in Kingdoms.BY_ID do
		bloodScale = math.max(bloodScale, kingdom.mood.moonScale or 0)
	end
	local bloodPart, showBlood = buildBloodMoon(baseMoon * math.max(bloodScale, 1))
	bloodPart.Parent = camera
	local chainPart, showChains, followChains = ChainedMoon.build()
	chainPart.Parent = camera
	local auroraPart, showAurora, followAurora = Aurora.build()
	auroraPart.Parent = camera
	local eraRate = 0 -- workspace CyberisationRate (server-set, nil = 0)
	local function readEra()
		local value = workspace:GetAttribute("CyberisationRate")
		eraRate = if type(value) == "number" then value else 0
	end
	readEra()
	workspace:GetAttributeChangedSignal("CyberisationRate"):Connect(readEra)
	-- The Eclipse look: workspace attribute `Eclipse` (0..1, server-set, nil = 0); the weight eases toward it.
	local baseSun = if sky then sky.SunAngularSize else 14
	local eclipseGoal, eclipseWeight, sunHidden = 0, 0, false
	local grassPaint = 0
	local eclipsePart, showEclipse = buildEclipseSun(baseSun)
	eclipsePart.Parent = camera
	local function readEclipse()
		local value = workspace:GetAttribute("Eclipse")
		eclipseGoal = if type(value) == "number" then math.clamp(value, 0, 1) else 0
	end
	readEclipse()
	workspace:GetAttributeChangedSignal("Eclipse"):Connect(readEclipse)
	local arrival = 0 -- 1 while a first-time player is held at golden hour, eased back to 0
	local arrivalOffset = 0 -- hours from the real clock to the golden hour; frozen on release so it cannot flip sides
	local hiding = false
	local pending = UPDATE_SECONDS -- first frame updates at once
	local clockSeen = false
	local tolledNight = false

	for _, inst in CollectionService:GetTagged("NightGlow") do
		trackGlow(inst)
	end
	CollectionService:GetInstanceAddedSignal("NightGlow"):Connect(trackGlow)
	CollectionService:GetInstanceRemovedSignal("NightGlow"):Connect(function(inst: Instance)
		if inst:IsA("BasePart") then
			setGlow(inst, false) -- restore the day look first in case the same instance streams back in
			glows[inst] = nil
		end
	end)

	local function trackFar(inst: Instance)
		if inst:IsA("BasePart") and not farGlows[inst] then
			local at = inst:GetAttribute("FarGlowAt")
			farGlows[inst] = {
				material = inst.Material,
				color = inst.Color,
				on = false,
				at = if type(at) == "number" then at else FAR_GLOW,
			}
		end
	end
	for _, inst in CollectionService:GetTagged("FarGlow") do
		trackFar(inst)
	end
	CollectionService:GetInstanceAddedSignal("FarGlow"):Connect(trackFar)
	CollectionService:GetInstanceRemovedSignal("FarGlow"):Connect(function(inst: Instance)
		local look = if inst:IsA("BasePart") then farGlows[inst] else nil
		if look then
			setFar(inst :: BasePart, look, false) -- restore first in case the same instance streams back in
			farGlows[inst :: BasePart] = nil
		end
	end)

	RunService.RenderStepped:Connect(function(frameDt: number)
		local cam = workspace.CurrentCamera
		if cam and cam ~= camera then -- camera object replaced (respawn quirks): follow it
			camera = cam
			Weather.reparent(camera)
			motePart.Parent = camera
			for _, fxPart in realmParts do
				fxPart.Parent = camera
			end
			bloodPart.Parent = camera
			chainPart.Parent = camera
			auroraPart.Parent = camera
			eclipsePart.Parent = camera
		end
		bloodPart.CFrame = CFrame.new(camera.CFrame.Position + Lighting:GetMoonDirection() * BLOOD_MOON_DISTANCE)
		followChains(camera.CFrame.Position, Lighting:GetMoonDirection())
		followAurora(camera.CFrame.Position)
		if eclipseWeight > 0.001 then
			local sunDir = Lighting:GetSunDirection()
			-- once the sun is down the black one still hangs in the south-west; it slides there, never jumps
			sunDir = ECLIPSE_NIGHT_DIRECTION:Lerp(sunDir, math.clamp(sunDir.Y / 0.2, 0, 1)).Unit
			local eye = camera.CFrame.Position
			eclipsePart.CFrame = CFrame.lookAt(eye + sunDir * ECLIPSE_SUN_DISTANCE, eye) -- its rays fan out facing the eye
		end
		Weather.follow(camera, frameDt)
		motePart.CFrame = CFrame.new(camera.CFrame.Position)
		for _, fxPart in realmParts do
			fxPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 8, 0))
		end
		Skyline.cull(camera)

		pending += frameDt
		if pending < UPDATE_SECONDS then
			return
		end
		local dt = pending
		pending = 0
		local cycleStart = workspace:GetAttribute("CycleStart")
		if type(cycleStart) ~= "number" then
			return
		end

		local realClock = WorldClock.phaseAt(workspace:GetServerTimeNow() - cycleStart)
		local clockTime = realClock
		-- a realm with its own hour (Solarian's late afternoon) turns the shown sky to it as you walk in, the short way
		-- round the dial; WorldClock still runs the real cycle
		for id, kingdom in Kingdoms.BY_ID do
			local hold, w = kingdom.mood.clock, moodWeights[id]
			if hold and w and w > 0.001 then
				clockTime = (clockTime + ((hold - clockTime + 12) % 24 - 12) * w) % 24
			end
		end
		local onStage = localPlayer:GetAttribute("InStage") == true
		if onStage then
			clockTime = STAGE.clock
		else
			if localPlayer:GetAttribute("FirstArrival") == true then
				arrival = 1
				arrivalOffset = (LightingPresetConfig.HERO_CLOCK - clockTime + 12) % 24 - 12
			elseif arrival > 0 and not hiding and localPlayer:GetAttribute("Cinematic") ~= true then -- the sun never moves in sight: the screen darkens, then it jumps
				hiding = true
				local fade = TweenInfo.new(HIDE_SECONDS, Enum.EasingStyle.Sine)
				TweenService:Create(colorGrade, fade, { Brightness = -1 }):Play()
				task.delay(HIDE_SECONDS, function()
					arrival, hiding = 0, false
					TweenService:Create(colorGrade, fade, { Brightness = 0 }):Play()
				end)
			end
			clockTime = (clockTime + arrivalOffset * arrival) % 24
		end
		local night = clockTime >= DUSK or clockTime < DAWN
		local rain = math.min(1, weights.Rain + weights.Snow) -- the Snow weather is rain that falls as snow
		local lampsOn = clockTime >= DUSK - RAIN_EARLY * math.min(1, rain + weights.Storm) or clockTime < DAWN
		-- the bells follow the world's clock, not a held realm sky, so crossing Solarian's border never rings them
		local realNight = realClock >= DUSK or realClock < DAWN
		if not clockSeen then
			clockSeen = true
			tolledNight = realNight
			switchGlows(lampsOn, false)
		elseif lampsOn ~= lit then
			switchGlows(lampsOn, true)
		end
		if realNight ~= tolledNight then
			tolledNight = realNight
			tolls()
		end
		Lighting.ClockTime = clockTime
		local look = Palettes.at(clockTime)

		local active = currentWeather()
		local heat = moodWeights.RealmDraconic or 0 -- too hot for snow
		local step, zoneStep = dt / WeatherConfig.BLEND_SECONDS, dt / ZONE_BLEND_SECONDS
		for id, weight in weights do
			local target = if id == active then 1 else 0
			weights[id] = weight + math.clamp(target - weight, -step, step)
			local share = weights[id]
			if id == "Rain" then -- where it is too hot to snow, the Snow weather is rain
				share = math.min(1, share + weights.Snow * math.clamp(heat, 0, 1))
			end
			if id ~= "Snow" and share > 0.001 and not onStage then -- snow's look goes on below
				look = Palettes.lerp(look, Moods.weather(look, id, clockTime), share)
			end
		end

		-- on high cold ground rain is snow and a storm is a blizzard: a whiter, brighter sky than rain's
		local falling = math.max(0.001, weights.Snow + weights.Rain + weights.Storm)
		local snow = math.max(
			WeatherConfig.snowShare(camera.CFrame.Position.Y, heat),
			weights.Snow / falling * (1 - math.clamp(heat, 0, 1))
		)
		local snowing = snow * math.min(1, rain + weights.Storm)
		if snowing > 0.001 and not onStage then
			look = Palettes.lerp(look, Moods.weather(look, "Snow", clockTime), snowing)
		end

		-- A small zone with its own mood wins; otherwise the kingdom around the camera. Moods crossfade: the old one eases
		-- out while the new one eases in, so a border is one smooth blend, not a dip through neutral.
		local camPos = camera.CFrame.Position
		-- night fog and weather clouds: zone moods may tint them, never thin them (Noctis starlight excepted at night)
		local fogDensity, fogHaze = look.density, look.haze
		local weatherCover, weatherClouds, weatherRays = look.cover, look.cloudDensity, look.rays
		for part, farLook in farGlows do
			local far = (part.Position - camPos).Magnitude > farLook.at
			if far ~= farLook.on then
				setFar(part, farLook, far)
			end
		end
		local zone = ZoneRules.zoneAt(WorldLayout.ZONES, camPos)
		local zoneId: string? = if zone and Moods.BY_ZONE[zone.id]
			then zone.id
			else Kingdoms.realmAt(WorldLayout.ZONES, camPos)
		for id in Moods.BY_ZONE do
			local w = moodWeights[id] or 0
			local target = if id == zoneId then 1 else 0
			w += math.clamp(target - w, -zoneStep, zoneStep)
			moodWeights[id] = w
			if w > 0.001 then
				-- the home meadow is only a sunny tint: it gives way to rain, storm and fog, so they look alike everywhere
				local fair = 1 - math.min(1, rain + weights.Storm + weights.Fog)
				look = Moods.apply(look, id, if id == "DawnMeadow" then w * fair else w)
			end
		end
		-- only where the coast is near, so new land out east keeps its own look
		local sea = math.min(
			math.clamp((math.max(camPos.X, camPos.Z) - SEA_FROM) / (SEA_FULL - SEA_FROM), 0, 1),
			math.clamp(1 - Islands.shore(camPos.X, camPos.Z) / (SEA_FULL - SEA_FROM), 0, 1)
		)
		seaWeight += math.clamp(sea - seaWeight, -zoneStep, zoneStep)
		if seaWeight > 0.001 then
			look = Moods.apply(look, "Sea", seaWeight)
		end
		-- rain, storm, fog, snow and starfall look the same here as everywhere else
		local clearSky = math.max(0, 1 - rain - weights.Storm - weights.Fog - weights.Snow - weights.Starfall)
		local plateau = PlateauLayout.weight(camPos.X, camPos.Z) * clearSky
		plateauWeight += math.clamp(plateau - plateauWeight, -zoneStep, zoneStep)
		if plateauWeight > 0.001 then
			look = Moods.apply(look, "Plateau", plateauWeight)
		end
		local lair, swamp, vale, tarn = 0, 0, 0, 0
		if camPos.Y > WorldLayout.UNDER_Y / 2 then -- overworld only: the Crimson Mire cave lies under Thornmaw's home
			swamp = LandmarkLayout.swampMist(camPos.X, camPos.Z) * clearSky
			tarn = LandmarkLayout.air("Tarn", camPos.X, camPos.Z) * (clearSky - swamp)
			if arrival == 0 then -- the arrival hill stands in the vale: a new player's first view keeps its own clear air
				vale = LandmarkLayout.air("Vale", camPos.X, camPos.Z) * clearSky
			end
			local camXZ = Vector2.new(camPos.X, camPos.Z)
			for _, boss in WorldLayout.MINIBOSSES do
				local d = (camXZ - boss.home).Magnitude
				lair = math.max(lair, math.clamp((LAIR_FAR - d) / (LAIR_FAR - LAIR_NEAR), 0, 1))
			end
		end
		valeWeight += math.clamp(vale - valeWeight, -zoneStep, zoneStep)
		if valeWeight > 0.001 then
			look = Moods.apply(look, "Vale", valeWeight)
		end
		tarnWeight += math.clamp(tarn - tarnWeight, -zoneStep, zoneStep)
		if tarnWeight > 0.001 then
			look = Moods.apply(look, "Tarn", tarnWeight)
		end
		swampWeight += math.clamp(swamp - swampWeight, -zoneStep, zoneStep)
		if swampWeight > 0.001 then
			look = Moods.apply(look, "Swamp", swampWeight)
		end
		lairWeight += math.clamp(lair - lairWeight, -zoneStep, zoneStep)
		if lairWeight > 0.001 then
			look = Moods.apply(look, "Lair", lairWeight)
		end
		local inCapital = if zone and zone.id == "Hub" and not onStage then 1 else 0
		local inTown = if zone and LightingPresetConfig.LANTERN_TOWNS[zone.id] and not onStage then 1 else 0
		capitalWeight += math.clamp(inCapital - capitalWeight, -zoneStep, zoneStep)
		townWeight += math.clamp(inTown - townWeight, -zoneStep, zoneStep)
		local calm =
			LightingPresetConfig.townCalm(clockTime, weights.Storm, weights.Fog + weights.Snow + weights.Starfall)
		if townWeight > 0.001 then -- the capital is a lantern town too
			look = Moods.capital(
				look,
				clockTime,
				capitalWeight * calm,
				townWeight * calm,
				rain * (1 - snow),
				weights.Storm
			)
		end
		local blood = 0 -- the Blood Moon rises while the weight of a realm with moonScale (Noctis) is up
		local tier = VisualDirection.TIERS[localPlayer:GetAttribute("QualityTier") :: string]
			or VisualDirection.TIERS.Ultra
		local sunShift = LightingPresetConfig.sunShift(clockTime)
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		local particleScale = WeatherConfig.particleScale(tier.weather, touch)
		local embers = 0 -- a second, over the volcano
		local starlit = 0 -- a realm with its own night look (Noctis starlight) clears the night fog as you walk in
		for id, kingdom in Kingdoms.BY_ID do
			local w = moodWeights[id] or 0
			local fxEmitter = realmFx[id]
			local here = w * CloudAtmosphereConfig.groundShare(camPos.Y)
			if id == "RealmDraconic" then
				fxEmitter.Rate, embers = EffectBudget.volcano(
					kingdom.fx.rate * particleScale,
					here,
					math.min(1, rain + weights.Storm),
					particleScale
				)
			else
				fxEmitter.Rate = kingdom.fx.rate * here * particleScale
			end
			fxEmitter.Enabled = w > 0.05
			if kingdom.mood.sunShift then
				sunShift = sunShift:Lerp(kingdom.mood.sunShift, w)
			end
			if kingdom.mood.moonScale then
				blood = math.max(blood, w)
			end
			if kingdom.mood.night then
				starlit = math.max(starlit, w)
			end
		end
		if sky then
			sky.MoonAngularSize = ChainedMoon.DEGREES * (1 - blood)
		end
		local moonUp = math.clamp(Lighting:GetMoonDirection().Y * 10 + 0.5, 0, 1) -- sets behind the horizon
		showBlood(blood * moonUp * CloudAtmosphereConfig.groundShare(camPos.Y) * (0.4 + 0.6 * Moods.nightAt(clockTime)))
		local wet = math.min(1, rain + weights.Storm + weights.Fog) -- rain, storm and fog show in every realm
		local keep = if night then 1 - math.max(starlit * (1 - wet), townWeight * calm) else weights.Fog
		look.density += math.max(0, fogDensity - look.density) * keep
		look.haze += math.max(0, fogHaze - look.haze) * keep
		look.cover += math.max(0, weatherCover - look.cover) * wet
		look.cloudDensity += math.max(0, weatherClouds - look.cloudDensity) * wet
		-- a cloud sheet hides the hazy sky but not the far towers, which then stand out as cut-outs: fog thins the clouds
		-- (and Starfall keeps its clear sky under a realm's clouds)
		look.cover += (weatherCover - look.cover) * math.min(1, weights.Fog + weights.Starfall)
		look.cloudDensity += (weatherClouds - look.cloudDensity) * weights.Fog
		look.rays += math.min(0, weatherRays - look.rays) * wet -- a realm's sun rays never shine through rain
		local open = openAir(camPos)
		local indoors = localPlayer:GetAttribute("InTome") == true -- the tome menu's study has a roof
		-- the chains and the northern light leave with the day, thick clouds, the Blood Moon and an eclipse, under a roof
		-- or water, and with height: above the cloud layer another Sky is shown, with a moon of its own size
		local nightSky = Moods.nightAt(clockTime)
			* math.clamp((NIGHT_SKY_COVER - look.cover) / 0.2, 0, 1)
			* (1 - blood)
			* (1 - eclipseWeight)
			* (if indoors and not onStage then 0 else open)
		showChains(nightSky * moonUp)
		showAurora(nightSky * clearSky, particleScale)
		look.saturation += Moods.BASE_SATURATION
		look.contrast += VisualDirection.GRADE_CONTRAST
		look.haze += Moods.BASE_HAZE
		-- The eclipse goes after weather and every added grade, so its numbers are what shows; heights, caves and water
		-- below still change it. The tome study and the character stage keep their own light.
		local eclipseTo = if onStage or indoors then 0 else eclipseGoal
		eclipseWeight += math.clamp(
			eclipseTo - eclipseWeight,
			-dt / LightingPresetConfig.ECLIPSE_SECONDS,
			dt / LightingPresetConfig.ECLIPSE_SECONDS
		)
		local eclipsed = eclipseWeight > 0.001
		-- painted on this client only, in 20 steps so the terrain is not repainted every frame
		local paint = math.round(eclipseWeight * 20) / 20
		if paint ~= grassPaint then
			grassPaint = paint
			local terrain: any = workspace.Terrain
			local color = VisualDirection.GRASS:Lerp(VisualDirection.ECLIPSE_GRASS, paint)
			terrain:SetMaterialColor(Enum.Material.Grass, color)
			-- Quality may hold these slots on LeafyGrass (no blades): each keeps the material it has now.
			-- Grass's colour reaches neither the default slot then, nor the slots with a grass of their own at all.
			for slot, own in
				{
					[VisualDirection.DEFAULT_GRASS_SLOT] = VisualDirection.GRASS,
					[VisualDirection.ARRIVAL_GRASS_SLOT] = VisualDirection.ARRIVAL_GRASS,
					[VisualDirection.BANK_GRASS_SLOT] = VisualDirection.BANK_GRASS,
				}
			do
				local material = terrain:GetMaterialSlot(slot)
				if material then -- a map built before the slot has none, and writing nil throws
					terrain:SetMaterialSlot(slot, material, "", own:Lerp(VisualDirection.ECLIPSE_GRASS, paint))
				end
			end
		end
		if eclipsed then
			look = Moods.eclipse(look, eclipseWeight)
			sunShift = sunShift:Lerp(LightingPresetConfig.ECLIPSE_SUN_SHIFT, eclipseWeight)
		else
			eclipseWeight = 0 -- the ease's last sliver: the real sun comes back at exactly its own size
		end
		if eclipsed or sunHidden then -- once more after it ends, to bring the real sun and the hidden disc back
			if sky then
				sky.SunAngularSize = baseSun * (1 - eclipseWeight * CloudAtmosphereConfig.groundShare(camPos.Y)) -- gives way to the black one, where that one shows
			end
			showEclipse(eclipseWeight * CloudAtmosphereConfig.groundShare(camPos.Y), particleScale)
			sunHidden = eclipsed
		end
		-- above the clouds the height decides (below them only the cloud cover changes); the ground's weather stays on the ground
		look = CloudAtmosphereController.step(look, camPos)
		local ground = CloudAtmosphereConfig.groundShare(camPos.Y)
		-- then the underworld and the water: both go darker than the ambient floor and the sky's fill light allow
		local caveFill, waterFill = 1, 1
		look, caveFill = Realms.step(look, camPos, embers, particleScale)
		atmosphere.Parent = if caveFill < 0.5 then nil else Lighting
		look, waterFill = Underwater.step(look, camera, particleScale, (1 - weights.Storm) * (1 - eclipseWeight))
		local skyFill = caveFill * waterFill

		-- the eclipse has its own red floor below
		local nightFill = LightingPresetConfig.nightFloorShare(clockTime) * ground * (1 - eclipseWeight)
		local nightColour, minExposure =
			LightingPresetConfig.nightFloor(clockTime, wet, townWeight * calm, weights.Storm)
		local floor = FLOOR:Lerp(nightColour, nightFill)
		local eclipseFill = LightingPresetConfig.nightFloorShare(clockTime) * ground * eclipseWeight
		floor = floor:Lerp(LightingPresetConfig.ECLIPSE_NIGHT_FLOOR, eclipseFill)
		Lighting.Ambient = look.ambient:Lerp(floorColor(look.ambient, floor), skyFill)
		Lighting.OutdoorAmbient = look.outdoor:Lerp(floorColor(look.outdoor, floor), skyFill)
		Lighting.Brightness = look.brightness
		Lighting.ColorShift_Top = Color3.new():Lerp(sunShift, skyFill * (1 - 0.8 * wet * ground * (1 - eclipseWeight)))
		Lighting.ExposureCompensation = look.exposure
			+ (
					math.max(0, minExposure - look.exposure) * nightFill
					+ math.max(0, LightingPresetConfig.ECLIPSE_NIGHT_EXPOSURE - look.exposure) * eclipseFill
				)
				* skyFill
		atmosphere.Density = look.density
		atmosphere.Haze = look.haze
		-- the clear foreground belongs to thin daytime haze; thick fog (lairs, fog weather) starts at the camera
		local air = atmosphere :: any -- luau-lsp's API dump has no StartDistance yet
		air.StartDistance = VisualDirection.HAZE_START * math.clamp((0.4 - look.density) / 0.12, 0, 1)
		atmosphere.Color = look.atmoColor
		atmosphere.Decay = look.decay
		atmosphere.Glare = look.glare
		local eraTint = math.clamp(eraRate / 0.5, 0, 1) * WorldEraConfig.TINT_AT_MAX
		colorGrade.TintColor = if eraTint > 0 then look.tint:Lerp(WorldEraConfig.CYBER_TINT, eraTint) else look.tint
		colorGrade.Saturation = look.saturation
		colorGrade.Contrast = look.contrast
		clouds.Cover = look.cover
		clouds.Density = look.cloudDensity
		clouds.Color = look.cloudColor
		sunRays.Intensity = look.rays
		local bloom = Lighting:FindFirstChildOfClass("BloomEffect") -- the server creates it
		if bloom then
			bloom.Intensity = look.bloom
		end
		local moteRate = look.motes
			* math.min(tier.motes, EffectBudget.pick(EffectBudget.MOTES, particleScale))
			* ground
			* (1 - math.min(1, rain + weights.Storm))
		motes.Rate = moteRate
		motes.Enabled = moteRate > 0.5
		-- on foot only: a ride's own spray and dust need their room on a phone (EffectBudget.TAKEN)
		local onFoot = localPlayer:GetAttribute("Surfing") == nil and localPlayer:GetAttribute("Riding") ~= true
		local underTree = math.max(moodWeights.WorldTree or 0, moodWeights.SeedkeeperLedge or 0)
		petals.Rate = if onFoot and not GuiService.ReducedMotionEnabled
			then EffectBudget.rate("Petals", particleScale) * underTree * clearSky * open
			else 0
		petals.Enabled = petals.Rate > 0.5

		if indoors then -- lit by its own lamps, whatever the hour and weather outside
			motes.Enabled = false
			petals.Enabled = false
			Lighting.Ambient = STUDY_AMBIENT
			Lighting.OutdoorAmbient = STUDY_AMBIENT
			Lighting.Brightness = 0.6
			Lighting.ColorShift_Top = Color3.new()
			Lighting.ExposureCompensation = 0
			-- the outdoor grade turns the leather and wood flat red
			colorGrade.TintColor = Color3.new(1, 1, 1)
			colorGrade.Saturation = -0.1
			colorGrade.Contrast = 0
		end
		if onStage then -- open air: the sky and the moon stay, the stage's own lamps light the character
			Lighting.Ambient = STAGE.ambient
			Lighting.OutdoorAmbient = STAGE.ambient
			Lighting.Brightness = look.brightness
			Lighting.ExposureCompensation = STAGE.exposure
			atmosphere.Density = STAGE.density
			atmosphere.Haze = STAGE.haze
		end
		-- after the study and the stage, so the far copies are lit like the real models
		Skyline.update(camera.CFrame.Position, Lighting.OutdoorAmbient)
		Lighting.EnvironmentDiffuseScale = if indoors then 0.2 else VisualDirection.ENV_DIFFUSE * skyFill
		local reach = if indoors then 0 else open
		Weather.step(dt, camera, rain * reach, weights.Storm * reach, snow, particleScale)
		WetPaving.step(dt, rain, weights.Storm, snow)
		-- this client's wind only: terrain grass, clouds, leaves (Breeze) and WindSway all read GlobalWind
		local gust = WeatherConfig.gust(rain * reach, weights.Storm * reach, os.clock())
		if math.abs(gust - wind) > 0.03 then
			wind = gust
			workspace.GlobalWind = VisualDirection.WIND * gust
		end

		if weights.Starfall > 0.5 and open > 0.5 then
			nextStar -= dt
			if nextStar <= 0 then
				nextStar = 0.5 + math.random()
				streak(camera)
			end
		end
	end)

	Net.onClient("World.Lightning", function(position: any)
		if typeof(position) ~= "Vector3" or openAir(camera.CFrame.Position) < 0.5 then
			return -- the storm stays under the clouds and out of the water and the caves
		end
		if
			localPlayer:GetAttribute("FirstArrival") == true
			or arrival > 0 -- nor over the fade out of it
			or localPlayer:GetAttribute("Cinematic") == true
		then
			return
		end
		colorGrade.Brightness = 0.35
		task.delay(0.4 + math.random() * 2.1, Sounds.play, "Thunder")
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
