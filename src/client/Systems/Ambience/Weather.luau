--!strict
-- Rain, snow, ground splashes, storm mist and a blizzard's wind lines around the camera. Ambience owns it: it calls
-- `start` once, `follow` every frame and `step` ten times a second with the eased weather weights. Numbers and textures
-- live in Shared.WeatherConfig, the wind lines' in Shared.EffectBudget.
-- Under a roof the box moves in front of the camera, so rain falls outside the window and not in the room.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local windLines = require(script.Parent.Parent.Parent.WindLines)

local BOX = 70 -- studs, width of the falling box
local HEIGHT = 28 -- studs the box is above the camera, along the fall
local ROOF_SECONDS = 0.25 -- between roof checks
local ROOF_REACH = 150
local AHEAD = 48 -- studs the box moves forward under a roof: past its own half width
local MAX_LEAD = 30 -- studs the box runs ahead of a fast mount

local SPLASH_SPREAD = 30
local WIND_DIRECTION = VisualDirection.WIND.Unit

local Weather = {}

local fallPart: Part
local mistPart: Part
local host: Part
local drops: ParticleEmitter
local flakes: ParticleEmitter
local mist: ParticleEmitter
local galePart: Part
local gale: ParticleEmitter
local splashes: { ParticleEmitter } = {}

local lean = 0
local offset = Vector3.zero -- eased move of the box, forward under a roof
local offsetGoal = Vector3.zero
local shelter, covered = 0, false -- shelter eases to 1 when neither here nor ahead is open sky
local sheltered = false
local heard = { drizzle = 0, downpour = 0, snowWind = 0, blizzard = 0, wind = 1, pitch = 1 } -- for Soundscape
local roofWait = 0
local splashDebt, splashIndex = 0, 0
local lastPosition: Vector3? = nil
local lead = Vector3.zero

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true -- leaves and grass do not stop rain

local function hiddenPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

local function emitterIn(parent: Instance, texture: string): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.LightInfluence = 0.8 -- darkens with the night, but stays readable
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.SpreadAngle = Vector2.zero
	emitter.Parent = parent
	return emitter
end

-- In at the start, out at the end: a sprite never pops.
local function fade(clearest: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, clearest),
		NumberSequenceKeypoint.new(0.85, clearest),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function buildSplash(): ParticleEmitter
	local at = Instance.new("Attachment")
	at.Parent = host
	local emitter = emitterIn(at, WeatherConfig.TEXTURES.SPLASH)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular -- flat on the ground
	emitter.Speed = NumberRange.new(0.05)
	emitter.Lifetime = NumberRange.new(0.25, 0.4)
	emitter.Size = NumberSequence.new(0.2, 1.5)
	emitter.Transparency = NumberSequence.new(0.35, 1)
	return emitter
end

function Weather.start(camera: Camera)
	fallPart = hiddenPart("WeatherFall", Vector3.new(BOX, 1, BOX))
	drops = emitterIn(fallPart, WeatherConfig.TEXTURES.RAIN)
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.Rotation = NumberRange.new(90) -- the engine lays a sprite's width along the fall; our streaks run up it
	drops.Speed = NumberRange.new(90, 110)
	drops.Lifetime = NumberRange.new(0.5, 0.65)
	drops.Size = NumberSequence.new(9) -- longer or more solid, a drop by the lens reads as a beam of light
	drops.Transparency = fade(0.65)
	drops.LightEmission = 0.15
	drops.Color = ColorSequence.new(Color3.fromRGB(200, 214, 232))

	flakes = emitterIn(fallPart, WeatherConfig.TEXTURES.SNOW)
	flakes.Size = NumberSequence.new(10)
	flakes.Transparency = fade(0.1)
	flakes.Rotation = NumberRange.new(0, 360)
	flakes.RotSpeed = NumberRange.new(-12, 12)
	flakes.SpreadAngle = Vector2.new(12, 12)

	mistPart = hiddenPart("WeatherMist", Vector3.new(110, 14, 110))
	mist = emitterIn(mistPart, WeatherConfig.TEXTURES.MIST)
	mist.Shape = Enum.ParticleEmitterShape.Box
	mist.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	mist.EmissionDirection = Enum.NormalId.Front
	mist.Speed = NumberRange.new(14, 24)
	mist.Lifetime = NumberRange.new(3, 4)
	mist.Size = NumberSequence.new(22, 34)
	mist.Transparency = fade(0.78) -- few, thick puffs: each one covers much of the screen
	mist.Rotation = NumberRange.new(0, 360)
	mist.LightInfluence = 1

	galePart = hiddenPart("WeatherGale", Vector3.new(70, 24, 4))
	gale = windLines(galePart, Color3.fromRGB(225, 236, 250))

	host = hiddenPart("WeatherSplashes", Vector3.one)
	host.CFrame = CFrame.identity
	for _ = 1, EffectBudget.SPLASHES.pc do
		table.insert(splashes, buildSplash())
	end
	Weather.reparent(camera)
end

function Weather.reparent(camera: Camera)
	fallPart.Parent = camera
	mistPart.Parent = camera
	galePart.Parent = camera
	host.Parent = camera
end

-- Every frame: keeps the boxes on the camera, tilted so the fall comes in on the wind.
function Weather.follow(camera: Camera, dt: number)
	local position = camera.CFrame.Position
	local ease = 1 - math.exp(-4 * dt)
	local moved = if lastPosition and dt > 0 then (position - lastPosition) / dt else Vector3.zero
	lastPosition = position
	if moved.Magnitude > 400 then -- a teleport, not a mount
		moved = Vector3.zero
	end
	local ahead = moved * 0.3
	if ahead.Magnitude > MAX_LEAD then
		ahead = ahead.Unit * MAX_LEAD
	end
	lead = lead:Lerp(ahead, ease)
	offset = offset:Lerp(offsetGoal, ease)

	local up = (Vector3.yAxis * math.cos(lean) - WIND_DIRECTION * math.sin(lean)).Unit
	local right = up:Cross(Vector3.zAxis).Unit
	fallPart.CFrame = CFrame.fromMatrix(position + offset + lead + up * HEIGHT, right, up)
	mistPart.CFrame = CFrame.lookAlong(position + offset + lead - WIND_DIRECTION * 40, WIND_DIRECTION)
	-- a little ahead and upwind, so the lines cross the view
	galePart.CFrame =
		CFrame.lookAlong(position + camera.CFrame.LookVector * 16 + lead - WIND_DIRECTION * 22, WIND_DIRECTION)
end

local function openSky(from: Vector3): boolean
	return workspace:Raycast(from, Vector3.new(0, ROOF_REACH, 0), rayParams) == nil
end

local function checkRoof(camera: Camera)
	local character = Players.LocalPlayer.Character
	rayParams.FilterDescendantsInstances = if character then { camera, character } else { camera }
	local position = camera.CFrame.Position
	covered = not openSky(position)
	offsetGoal, sheltered = Vector3.zero, false
	if covered then
		local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		local forward = if look.Magnitude > 0.05 then look.Unit * AHEAD else Vector3.zero
		if forward ~= Vector3.zero and openSky(position + forward) then
			offsetGoal = forward
		else
			sheltered = true
		end
	end
end

-- `pool`: how many of the emitters take turns.
local function splash(camera: Camera, pool: number)
	local from = camera.CFrame.Position
		+ camera.CFrame.LookVector * Vector3.new(18, 0, 18)
		+ Vector3.new((math.random() - 0.5) * 2 * SPLASH_SPREAD, 20, (math.random() - 0.5) * 2 * SPLASH_SPREAD)
	local hit = workspace:Raycast(from, Vector3.new(0, -90, 0), rayParams)
	if not hit or hit.Normal.Y < 0.3 or not openSky(hit.Position + Vector3.yAxis) then
		return
	end
	splashIndex = splashIndex % pool + 1
	local emitter = splashes[splashIndex]
	local at = emitter.Parent :: Attachment
	local side = if math.abs(hit.Normal.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	at.WorldCFrame = CFrame.fromMatrix(hit.Position + hit.Normal * 0.08, hit.Normal:Cross(side).Unit, hit.Normal)
	emitter:Emit(1)
end

local function setRate(emitter: ParticleEmitter, rate: number)
	emitter.Rate = rate
	emitter.Enabled = rate > 0.5
end

-- Ten times a second. rain, storm: eased weather weights already cut to 0 where no weather reaches; snow: 0 rain .. 1
-- snow; particleScale: WeatherConfig.particleScale.
function Weather.step(dt: number, camera: Camera, rain: number, storm: number, snow: number, particleScale: number)
	local wet = rain + storm
	heard.drizzle, heard.downpour, heard.snowWind, heard.blizzard = WeatherConfig.bedSounds(rain, storm, snow, shelter)
	heard.wind, heard.pitch = WeatherConfig.windSound(rain, storm, snow, shelter)
	if wet <= 0.01 then
		setRate(drops, 0)
		setRate(flakes, 0)
		setRate(mist, 0)
		setRate(gale, 0)
		splashDebt = 0
		return
	end
	roofWait -= dt
	if roofWait <= 0 then
		roofWait = ROOF_SECONDS
		checkRoof(camera)
	end
	shelter += math.clamp((if sheltered then 1 else 0) - shelter, -dt * 3, dt * 3)

	local rates = WeatherConfig.rates(rain, storm, snow, particleScale * (1 - shelter))
	lean = WeatherConfig.lean(rain, storm, snow)
	-- long lines only while a storm brings snow, never under a roof
	local lines = if covered then 0 else EffectBudget.rate("Gale", particleScale) * storm * snow * (1 - shelter)
	setRate(gale, lines)
	setRate(drops, rates.drops)
	setRate(flakes, EffectBudget.under(rates.flakes, lines, particleScale))
	setRate(mist, if covered then 0 else rates.mist)
	local fury = storm / wet -- calm snow drifts, a blizzard drives
	flakes.Speed = NumberRange.new(8 + 34 * fury, 13 + 42 * fury)
	flakes.Lifetime = NumberRange.new(3.6 - 2.5 * fury, 4 - 2.5 * fury)

	if covered then
		splashDebt = 0
		return
	end
	local pool = math.round(EffectBudget.pick(EffectBudget.SPLASHES, particleScale))
	splashDebt = math.min(splashDebt + rates.splashes * dt, pool) -- a long frame never pays back in raycasts
	while splashDebt >= 1 do
		splashDebt -= 1
		splash(camera, pool)
	end
end

-- What the weather sounds like at this camera: the four weather beds 0..1, the wind bed's multiplier and PlaybackSpeed.
function Weather.sound()
	return heard
end

return Weather
