--!strict
-- The Week 1 tease of the sealed cyber east (docs/MVP-SPEC.md, Open-world pass). Brings the CyberSpire vista out of
-- ServerStorage.ParkedAreas into Workspace.Map and darkens it into a hazed silhouette (the Skyline copies take the
-- parts' colours, so they darken too). Builds a sealed rift portal in the valley where the meadows meet the
-- meadows/cyber seal wall (x 2100, faces at 2094 and 2106). Every collidable part stays west of the wall, so nothing new
-- lets anyone into Week 2 space. Run through Studio MCP execute_luau in Edit. Re-running rebuilds the portal and never
-- darkens the spire twice.
local ServerStorage = game:GetService("ServerStorage")

local OWNER = "jackon-jn"
local AREA = "Week2_CyberInfiltration"
local NEON_DIM = 0.6 -- Neon parts move this share toward black: a far glow, not a beacon
local BODY_HAZE = 0.45 -- other parts move this share toward HAZE
local HAZE = Color3.fromRGB(62, 70, 84)
local WALL_FACE = 2094 -- west face of the seal wall; every collidable part stays west of it
local PORTAL = Vector2.new(2066, -162) -- x, z, on the valley floor between the trees; keep OpenWorld.CYBER_TEASE on it
local SLATE = Color3.fromRGB(48, 50, 58)
local GLITCH = Color3.fromRGB(70, 190, 210)

local map = workspace:WaitForChild("Map")

-- 1. The spire: unpark, then darken once.
local area = map:FindFirstChild(AREA)
if area == nil then
	local parked = ServerStorage:FindFirstChild("ParkedAreas")
	area = parked and parked:FindFirstChild(AREA)
	assert(area, AREA .. " is neither in Workspace.Map nor parked")
	assert(area:GetAttribute("Owner") == OWNER, AREA .. " is not owned by " .. OWNER)
	area.Parent = map
	-- parking stripped the tags (listed in ArchivedTags); give them back so Skyline and the rest find the parts again
	for _, inst in { area :: Instance, unpack(area:GetDescendants()) } do
		local tags = inst:GetAttribute("ArchivedTags")
		if type(tags) == "string" then
			for tag in string.gmatch(tags, "[^,]+") do
				inst:AddTag(tag)
			end
			inst:SetAttribute("ArchivedTags", nil)
		end
	end
end
assert(area:GetAttribute("Owner") == OWNER, AREA .. " is not owned by " .. OWNER)
local spire = area:FindFirstChild("CyberSpire", true)
assert(spire and spire:IsA("Model"), "CyberSpire model missing")
local darkened = 0
if spire:GetAttribute("Hazed") ~= true then
	for _, part in spire:GetDescendants() do
		if part:IsA("BasePart") then
			part.Color = if part.Material == Enum.Material.Neon
				then part.Color:Lerp(Color3.new(0, 0, 0), NEON_DIM)
				else part.Color:Lerp(HAZE, BODY_HAZE)
			darkened += 1
		end
	end
	spire:SetAttribute("Hazed", true)
end

-- 2. The portal, rebuilt each run.
local old = area:FindFirstChild("Tease")
if old then
	old:Destroy()
end
local tease = Instance.new("Folder")
tease.Name = "Tease"

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
local function ground(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -1700, 0), params)
	assert(hit, `no terrain under {x}, {z}`)
	return hit.Position.Y
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, solid: boolean): Part
	assert(not solid or cf.Position.X + size.Magnitude / 2 < WALL_FACE, name .. " would collide past the wall")
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.Slate
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = solid
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.Parent = tease
	return m
end

-- Portal: a dark arch across z, its west face toward the hub, a collidable glitch membrane, one broken lintel half,
-- the other half fallen, and dim shards hung around it.
local portal = model("SealedRift")
local g = ground(PORTAL.X, PORTAL.Y)
local base = CFrame.new(PORTAL.X, g, PORTAL.Y)
part(portal, "Footing", Vector3.new(12, 8, 32), base * CFrame.new(0, -2, 0), SLATE, true) -- sunk: the valley floor slopes
part(portal, "PillarN", Vector3.new(5, 36, 5), base * CFrame.new(0, 19, -11), SLATE, true)
part(
	portal,
	"PillarS",
	Vector3.new(5, 34, 5),
	base * CFrame.new(0, 18, 11) * CFrame.Angles(math.rad(-4), 0, 0),
	SLATE,
	true
)
part(portal, "LintelN", Vector3.new(6, 5, 15), base * CFrame.new(0, 38.5, -5.5), SLATE, true)
part(
	portal,
	"LintelFallen",
	Vector3.new(6, 5, 12),
	base * CFrame.new(-9, 3, 16) * CFrame.Angles(0.3, 0.5, 0.2),
	SLATE,
	true
)
local membrane = part(portal, "Membrane", Vector3.new(0.6, 32, 17), base * CFrame.new(0, 18, 0), GLITCH, true)
membrane.Material = Enum.Material.ForceField
membrane.Transparency = 0.3
membrane.CastShadow = false
local glow = Instance.new("PointLight")
glow.Color = GLITCH
glow.Range = 18
glow.Brightness = 0.6
glow.Shadows = false
glow.Parent = membrane
local rng = Random.new(2100)
for i = 1, 6 do
	local shard = part(
		portal,
		`Shard{i}`,
		Vector3.new(rng:NextNumber(0.6, 1.4), rng:NextNumber(1.5, 3.5), rng:NextNumber(0.6, 1.4)),
		base
			* CFrame.new(rng:NextNumber(-6, 4), rng:NextNumber(8, 34), rng:NextNumber(-16, 16))
			* CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)),
		GLITCH,
		false
	)
	shard.Material = Enum.Material.Glass
	shard.Transparency = 0.25
end

tease.Parent = area
local count = #tease:GetDescendants()
return `area in Map: {area.Parent == map}; spire parts darkened {darkened}; tease {count} instances; portal ground {g}`
