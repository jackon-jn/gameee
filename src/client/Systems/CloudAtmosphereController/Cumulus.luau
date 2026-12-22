--!strict
-- Two kinds of cumulus. `make`: sculpted meshes from ReplicatedStorage.SkyKit (built once by MapBuilder/SkyClouds) for
-- the cloud sea seen from above. `update`: the ring of painted ones round the horizon at ground level, one flat image
-- each (2 triangles), turned to the camera and moved together ten times a second.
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

local folder: Folder? = nil
local parts: { BasePart } = {}
local decals: { Decal } = {}
local frames: { CFrame } = {}
local rings: { { angle: number, reach: number, height: number } } = {}
local fade = 0 -- 0 to 1, so clouds never pop in or out with the hour or the weather
local lastClear, lastGlow = -1, -1

local function build(): Folder
	local made = Instance.new("Folder")
	made.Name = "HeroClouds"
	local rng = Random.new(41)
	for i = 1, HERO.count do
		local reach = rng:NextNumber(HERO.near, HERO.far)
		-- farther clouds are larger, so the ring reads as one sky and not as near and far models
		local width = rng:NextNumber(HERO.size.X, HERO.size.Y) * reach / HERO.far
		local part = Instance.new("Part")
		part.Name = "PaintedCloud"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Transparency = 1
		part.Size = Vector3.new(width, width / 2, 1) -- the images are 2 to 1
		local decal = Instance.new("Decal")
		decal.Face = Enum.NormalId.Front
		decal.Texture = Config.TEXTURES.cumulus[i % #Config.TEXTURES.cumulus + 1]
		decal.Parent = part
		part.Parent = made
		table.insert(parts, part)
		table.insert(decals, decal)
		table.insert(rings, {
			angle = (i + rng:NextNumber(-0.35, 0.35)) / HERO.count * 2 * math.pi,
			reach = reach,
			height = rng:NextNumber(HERO.low, HERO.high) * reach / HERO.far,
		})
	end
	return made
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
	if not show and not folder then
		return 0
	end
	local home = folder or build()
	folder = home
	if show ~= (home.Parent ~= nil) then
		home.Parent = if show then Workspace else nil
	end
	if not show then
		return 0
	end
	local glow = Config.heroGlow(clock)
	if math.abs(clear - lastClear) > 0.01 or math.abs(glow - lastGlow) > 0.01 then
		lastClear, lastGlow = clear, glow
		for _, decal in decals do
			decal.Transparency = 1 - clear
			decal.Color3 = Color3.new(glow, glow, glow)
		end
	end
	local turn = math.rad(HERO.drift) * Workspace:GetServerTimeNow() % (2 * math.pi)
	for i, ring in rings do
		local a = ring.angle + turn
		local at = eye + Vector3.new(math.cos(a) * ring.reach, ring.height, math.sin(a) * ring.reach)
		frames[i] = CFrame.lookAt(at, Vector3.new(eye.X, at.Y, eye.Z))
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	return clear
end

return Cumulus
