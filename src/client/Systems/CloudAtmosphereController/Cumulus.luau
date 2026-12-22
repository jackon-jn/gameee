--!strict
-- Sculpted cumulus: the meshes from ReplicatedStorage.SkyKit (built once by MapBuilder/SkyClouds) and the ring of them
-- that slides slowly round the horizon at ground level. One part per cloud, moved together ten times a second.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local Palettes = require(script.Parent.Parent.Ambience.Palettes)

local HERO = Config.HERO_CLOUDS
local LOW_SHARE = 0.5 -- of the ring, on the lowest tier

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
local frames: { CFrame } = {}
local rings: { { angle: number, reach: number, height: number, spin: CFrame } } = {}
local shown = 0

local function build(): Folder
	local made = Instance.new("Folder")
	made.Name = "HeroClouds"
	local rng = Random.new(41)
	for i = 1, HERO.count do
		local reach = rng:NextNumber(HERO.near, HERO.far)
		-- farther clouds are larger, so the ring reads as one sky and not as near and far models
		local width = rng:NextNumber(HERO.size.X, HERO.size.Y) * reach / HERO.far
		local cloud = Cumulus.make(rng, width)
		if not cloud then
			break
		end
		table.insert(parts, cloud)
		table.insert(rings, {
			angle = (i + rng:NextNumber(-0.35, 0.35)) / HERO.count * 2 * math.pi,
			reach = reach,
			height = rng:NextNumber(HERO.low, HERO.high) * reach / HERO.far,
			spin = CFrame.Angles(0, rng:NextNumber(-0.5, 0.5) + rng:NextInteger(0, 1) * math.pi, 0),
		})
	end
	return made
end

function Cumulus.update(eye: Vector3, look: Palettes.Look, below: boolean, low: boolean)
	if not HERO.enabled then
		return
	end
	local home = folder
	if not home then
		if not ReplicatedStorage:FindFirstChild("SkyKit") then
			return
		end
		home = build()
		if #parts == 0 then
			return -- the kit is still arriving
		end
		folder = home
	end
	local clock = Lighting.ClockTime
	local want = 0
	if
		below
		and look.cover < HERO.hideCover
		and clock > HERO.dayFrom
		and clock < HERO.dayTo
		and Workspace:GetAttribute("Weather") ~= "Starfall"
	then
		want = if low then math.ceil(#parts * LOW_SHARE) else #parts
	end
	if want ~= shown then
		for i, part in parts do
			part.Parent = if i <= want then home else nil
		end
		(home :: Folder).Parent = if want > 0 then Workspace else nil
		shown = want
	end
	if want == 0 then
		return
	end
	local turn = math.rad(HERO.drift) * Workspace:GetServerTimeNow() % (2 * math.pi)
	for i, ring in rings do
		local a = ring.angle + turn
		local at = eye + Vector3.new(math.cos(a) * ring.reach, ring.height, math.sin(a) * ring.reach)
		frames[i] = CFrame.lookAt(at, Vector3.new(eye.X, at.Y, eye.Z)) * ring.spin
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Cumulus
