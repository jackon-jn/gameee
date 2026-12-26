--!strict
-- Two kinds of cumulus. `make`: sculpted meshes from ReplicatedStorage.SkyKit (built once by MapBuilder/SkyClouds) for
-- the cloud sea seen from above. `update`: the painted sky round the horizon at ground level, one picture on eight
-- upright panels inside a ViewportFrame, on a card that fills the view far behind everything. The card is a BillboardGui
-- because low quality levels stop drawing far parts, decals, beams and SurfaceGuis; it draws at every level.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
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
local RADIUS = 100 -- of the dome inside the ViewportFrame; only its shape matters
local FOLLOW = "PaintedSky"

type Sky = {
	card: Part,
	gui: BillboardGui,
	view: ViewportFrame,
	camera: Camera,
	panels: { Decal },
	veil: Decal,
	veilPart: Part,
}
local sky: Sky? = nil
local shown = false
local fade = 0 -- 0 to 1, so clouds never pop in or out with the hour or the weather
local set = "day" -- whose pictures the panels wear

local function block(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = size
	return part
end

-- The ids the panels wear for the current `set`.
local function dome(): { string }
	return (Config.TEXTURES.sets :: any)[set] or Config.TEXTURES.dome
end

local function dress(made: Sky)
	for i, decal in made.panels do
		decal.Texture = dome()[i]
	end
end

-- A picture inside the ViewportFrame, upright side up, facing the middle.
local function picture(view: ViewportFrame, name: string, size: Vector3, texture: string): (Part, Decal)
	local part = block(name, size)
	local decal = Instance.new("Decal")
	decal.Texture = texture
	decal.Parent = part
	part.Parent = view
	return part, decal
end

local function build(): Sky
	local card = block("PaintedSky", Vector3.one)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PaintedSky"
	gui.ResetOnSpawn = false
	gui.Active = false
	gui.LightInfluence = 0
	gui.MaxDistance = 1e9
	local view = Instance.new("ViewportFrame")
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient, view.LightColor = Color3.new(1, 1, 1), Color3.new() -- the picture's own colours, unlit
	local camera = Instance.new("Camera")
	camera.Parent = view
	view.CurrentCamera = camera

	local panels: { Decal } = {}
	local size = Vector3.new(2 * RADIUS * math.tan(math.pi / PANELS), RADIUS * HERO.rise, 0.05)
	for i, texture in dome() do
		local a = i / PANELS * 2 * math.pi
		local middle = Vector3.new(math.cos(a) * RADIUS, size.Y / 2, math.sin(a) * RADIUS)
		local part, decal = picture(view, "Panel" .. i, size, texture)
		part.CFrame = CFrame.lookAt(middle, Vector3.new(0, middle.Y, 0))
		panels[i] = decal
	end
	local wide = RADIUS * HERO.veilWidth
	local veilPart, veil = picture(view, "SunVeil", Vector3.new(wide, wide, 0.05), Config.TEXTURES.sunVeil)
	veil.Color3 = HERO.veilColor
	view.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { card = card, gui = gui, view = view, camera = camera, panels = panels, veil = veil, veilPart = veilPart }
end

-- The dome's slow turn round the horizon, the same for every player.
local function drift(): number
	return math.rad(HERO.drift) * Workspace:GetServerTimeNow() % (2 * math.pi)
end

-- Every frame, after the last camera change: keeps the card filling the view and turns the picture with it.
local function follow()
	local made, camera = sky, Workspace.CurrentCamera
	if not made or not camera then
		return
	end
	local frame, viewport = camera.CFrame, camera.ViewportSize
	local tall = 2 * HERO.reach * math.tan(math.rad(camera.FieldOfView / 2))
	made.card.CFrame = frame * CFrame.new(0, 0, -HERO.reach)
	made.gui.Size = UDim2.fromScale(tall * viewport.X / math.max(viewport.Y, 1), tall)
	made.camera.FieldOfView = camera.FieldOfView
	-- the picture stands still and the eye turns the other way, so nothing inside has to move
	made.camera.CFrame = CFrame.Angles(0, -drift(), 0) * frame.Rotation
end

local function show(on: boolean)
	if on == shown then
		return
	end
	shown = on
	local made: Sky = sky or build()
	sky = made
	made.gui.Enabled = on
	made.card.Parent = if on then Workspace else nil
	made.gui.Adornee = (if on then made.card else nil) :: any -- set only once the card is in the world, or it never draws
	if on then
		RunService:BindToRenderStep(FOLLOW, Enum.RenderPriority.Last.Value + 2, follow)
	else
		RunService:UnbindFromRenderStep(FOLLOW)
	end
end

-- Colours for the height of the sun, and the disc of light that melts the clouds round a low one.
local function paint(made: Sky, clear: number, low: number)
	made.view.ImageTransparency = 1 - clear
	made.gui.Brightness = if set == "night"
		then HERO.brightNight
		elseif set == "storm" then HERO.brightStorm
		else HERO.brightNoon + (HERO.brightLow - HERO.brightNoon) * low
	local sun = CFrame.Angles(0, -drift(), 0) * Lighting:GetSunDirection()
	-- one for all, as panels of different colours would show their edges; a set of its own carries its own colour
	local colour = if set == "day" then HERO.noon:Lerp(HERO.low, low) else HERO.noon
	for _, decal in made.panels do
		decal.Color3 = colour
	end
	local share = (if set == "night" or set == "storm" then 0 else low)
		* HERO.veil
		* math.clamp((sun.Y + 0.12) / 0.12, 0, 1)
	made.veil.Transparency = 1 - share
	made.veilPart.CFrame = CFrame.lookAt(sun * RADIUS * 0.9, Vector3.zero)
end

-- `mist` 0 to 1 hides them in the whiteout. Returns how much they show, 0 to 1.
function Cumulus.update(look: Palettes.Look, mist: number, below: boolean): number
	if not HERO.enabled then
		return 0
	end
	local clock = Lighting.ClockTime
	local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
	local goal = if tier.painted
			and below
			and Workspace:GetAttribute("Weather") ~= "Starfall"
		then Config.heroShare(clock, look.cover)
		else 0
	local wanted = Config.cloudSet(clock, look.cover)
	if wanted ~= set and goal > 0 then
		if fade > 0 then
			goal = 0 -- out first, so the pictures never change in view
		else
			set = wanted
			if sky then
				dress(sky)
			end
		end
	end
	fade += math.clamp(goal - fade, -FADE_STEP, FADE_STEP)
	local clear = if below then fade * (1 - mist) else 0
	show(clear > 0.01)
	if not shown or not sky then
		return 0
	end
	paint(sky, clear, Config.lowSun(clock))
	return clear
end

return Cumulus
