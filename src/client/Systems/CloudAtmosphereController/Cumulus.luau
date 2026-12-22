--!strict
-- Two kinds of cumulus. `make`: sculpted meshes from ReplicatedStorage.SkyKit (built once by MapBuilder/SkyClouds) for
-- the cloud sea seen from above. `update`: the painted sky round the horizon at ground level, one picture on eight
-- upright beams that move with the camera. Beams, because nothing lights them: lit panels would differ and show seams.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local Palettes = require(script.Parent.Parent.Ambience.Palettes)

local HERO = Config.HERO_CLOUDS
local FADE_STEP = 0.05 -- per update: two seconds from nothing to full

local Cumulus = {}

-- A new cloud `width` studs wide, not parented yet; nil when the place has no SkyKit.
function Cumulus.make(rng: Random, width: number): BasePart?
	local kit = ReplicatedStorage:FindFirstChild("SkyKit")
	local shapes = if kit then kit:GetChildren() else {}
	if #shapes == 0 then
		return nil
	end
	local cloud = shapes[rng:NextInteger(1, #shapes)]:Clone() :: BasePart
	cloud.Size *= width / cloud.Size.X
	return cloud
end

local PANELS = #Config.TEXTURES.dome
local dome: Part? = nil
local panels: { Beam } = {}
local veil: Beam? = nil
local fade = 0 -- 0 to 1, so clouds never pop in or out with the hour or the weather
local lastClear, lastLow = -1, -1

local function beam(home: Part, foot: Vector3, height: number, width: number, texture: string): Beam
	local bottom, top = Instance.new("Attachment"), Instance.new("Attachment")
	bottom.Position, top.Position = foot, foot + Vector3.yAxis * height
	bottom.Parent, top.Parent = home, home
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = top, bottom -- the image's top is drawn at Attachment0
	b.Width0, b.Width1 = width, width
	b.FaceCamera = true
	b.Segments = 1
	b.LightEmission, b.LightInfluence = 0, 0
	b.Texture = texture
	b.TextureMode = Enum.TextureMode.Stretch
	b.TextureSpeed = 0 -- it scrolls by default
	b.Parent = home
	return b
end

local function build(): Part
	local home = Instance.new("Part")
	home.Name = "PaintedSky"
	home.Anchored = true
	home.CanCollide, home.CanQuery, home.CanTouch, home.CastShadow = false, false, false, false
	home.Transparency = 1
	home.Size = Vector3.one
	local reach = HERO.reach
	for i, texture in Config.TEXTURES.dome do
		local a = i / PANELS * 2 * math.pi
		local foot = Vector3.new(math.cos(a), 0, math.sin(a)) * reach
		panels[i] = beam(home, foot, reach * HERO.rise, 2 * reach * math.tan(math.pi / PANELS), texture)
	end
	return home
end

-- The disc of light round the low sun, just in front of the clouds. It stands still while the dome drifts, so it has
-- attachments of its own in the world.
local function placeVeil(home: Part, eye: Vector3, clear: number, low: number)
	local sun = Lighting:GetSunDirection()
	local share = clear * low * HERO.veil * math.clamp((sun.Y + 0.12) / 0.12, 0, 1)
	local size = HERO.reach * HERO.veilWidth
	local made: Beam = veil or beam(home, Vector3.zero, size, size, Config.TEXTURES.sunVeil)
	if not veil then
		made.LightEmission = 0.4
		made.Color = ColorSequence.new(Color3.fromRGB(255, 226, 170))
		veil = made
	end
	made.Enabled = share > 0.01
	if made.Enabled then
		made.Transparency = NumberSequence.new(1 - share)
		local middle = eye + sun * HERO.reach * 0.9
		local up = sun:Cross(Vector3.yAxis):Cross(sun).Unit * size / 2
		local top, bottom = made.Attachment0 :: Attachment, made.Attachment1 :: Attachment
		top.WorldPosition, bottom.WorldPosition = middle + up, middle - up
	end
end

local function colours(low: number): ColorSequence
	local at = { 0, 0.72, 1 } -- a beam starts at its top; the lowest quarter is the band over the horizon
	local keys: { ColorSequenceKeypoint } = {}
	for i, t in at do
		keys[i] = ColorSequenceKeypoint.new(t, HERO.noon[4 - i]:Lerp(HERO.low[4 - i], low))
	end
	return ColorSequence.new(keys)
end

-- `mist` 0 to 1 hides them in the whiteout. Returns how much they show, 0 to 1.
function Cumulus.update(eye: Vector3, look: Palettes.Look, mist: number, below: boolean): number
	if not HERO.enabled then
		return 0
	end
	local clock = Lighting.ClockTime
	local goal = if below and Workspace:GetAttribute("Weather") ~= "Starfall"
		then Config.heroShare(clock, look.cover)
		else 0
	fade += math.clamp(goal - fade, -FADE_STEP, FADE_STEP)
	local clear = if below then fade * (1 - mist) else 0
	local show = clear > 0.01
	if not show and not dome then
		return 0
	end
	local home: Part = dome or build()
	dome = home
	if show ~= (home.Parent ~= nil) then
		home.Parent = if show then Workspace else nil
	end
	if not show then
		return 0
	end
	local low = Config.lowSun(clock)
	if math.abs(clear - lastClear) > 0.01 or math.abs(low - lastLow) > 0.01 then
		lastClear, lastLow = clear, low
		local colour, clearness = colours(low), NumberSequence.new(1 - clear)
		for _, b in panels do
			b.Color, b.Transparency = colour, clearness
		end
	end
	home.CFrame = CFrame.new(eye)
		* CFrame.Angles(0, math.rad(HERO.drift) * Workspace:GetServerTimeNow() % (2 * math.pi), 0)
	placeVeil(home, eye, clear, low)
	return clear
end

return Cumulus
