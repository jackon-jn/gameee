--!strict
-- Places the far-ridge impostors: low graphics quality stops drawing far terrain, which left the ring mountains
-- missing from the spawn view (Gate 1, item 2), and far parts are not drawn either, so only the client Skyline
-- impostors can stand in. For every ANGLE_STEP degrees around the spawn eye it finds the terrain point beyond
-- FAR_MIN that rises highest above the eye line, and stands a thin hidden slab there from sea level to just below
-- the ground, facing the spawn, with a snow cap where the ground is snow. Slabs sit inside the mountain, so wherever
-- the engine draws the terrain it hides them. One Persistent Skyline model per SECTOR degrees and BAND studs, its slabs in an
-- Impostor folder. Each slab has a Peak attribute (1 rock, 2 snow cap), so Skyline draws it as a mountain peak, not a
-- rectangle. Puts them in Map.Week1_MythWorld.Ridges. Run once through Studio MCP execute_luau in Edit; to place them
-- again, delete Ridges first.

local CS = game:GetService("CollectionService")
local map = workspace:WaitForChild("Map")
local OWNER = "jackon-jn"

local EYE = Vector3.new(0, 47.7, 178) -- the spawn character's eye
local ANGLE_STEP = 2 -- degrees between slabs
local SECTOR = 15 -- degrees of slabs per model
local BAND = 800 -- studs of distance per model: one wide model would hide its impostor too near (Skyline HIDE_RADII)
local FAR_MIN = 600 -- studs; nearer ground still draws at low quality
local FAR_MAX = 4000
local MARCH = 32 -- studs between ground samples along a ray
local MIN_RISE = 40 -- studs above the eye; lower ridges barely show, so they get no slab
local SINK = 0.01 -- the slab top sits this share of the distance (at least 10 studs) under the ground, below terrain LOD
local DEPTH = 8
local SNOW_SHARE = 0.2 -- top share of a snowy slab drawn as snow
local ROCK = Color3.fromRGB(110, 114, 122)
local SNOW = Color3.fromRGB(235, 238, 242)

local owner = map:FindFirstChild("Week1_MythWorld")
assert(owner and owner:GetAttribute("Owner") == OWNER, "Week1_MythWorld is not owned by " .. OWNER)
assert(not owner:FindFirstChild("Ridges"), "Week1_MythWorld.Ridges already placed")

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }

local function ground(x: number, z: number): (number, Enum.Material?)
	local hit = workspace:Raycast(Vector3.new(x, 3000, z), Vector3.new(0, -3200, 0), rayParams)
	if hit then
		return hit.Position.Y, hit.Material
	end
	return 0, nil
end

local function slab(folder: Folder, size: Vector3, cf: CFrame, colour: Color3, layer: number)
	local p = Instance.new("Part")
	p:SetAttribute("Peak", layer)
	p.Size = size
	p.CFrame = cf
	p.Color = colour
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = folder
end

local ridges = Instance.new("Folder")
ridges.Name = "Ridges"
local sectors: { [string]: Folder } = {}
local models = {}
local placed, skipped = 0, 0

for step = 0, 360 / ANGLE_STEP - 1 do
	local angle = math.rad(step * ANGLE_STEP)
	local dir = Vector3.new(math.sin(angle), 0, -math.cos(angle)) -- 0 = north (-Z), 90 = east (+X)
	local best, bestD, bestY = -math.huge, 0, 0
	for d = FAR_MIN, FAR_MAX, MARCH do
		local p = EYE + dir * d
		local y = ground(p.X, p.Z)
		local rise = (y - EYE.Y) / d
		if rise > best then
			best, bestD, bestY = rise, d, y
		end
	end
	local at = EYE + dir * bestD
	local width = 2 * bestD * math.tan(math.rad(ANGLE_STEP) / 2) + 2 -- touches the next slab
	local side = Vector3.new(dir.Z, 0, -dir.X) * width / 2
	local left = ground(at.X + side.X, at.Z + side.Z)
	local right = ground(at.X - side.X, at.Z - side.Z)
	local _, material = ground(at.X, at.Z)
	local top = math.min(bestY, left, right) - math.max(10, bestD * SINK)
	if top - EYE.Y < MIN_RISE then
		skipped += 1
		continue
	end
	local index = math.floor(step * ANGLE_STEP / SECTOR)
	local band = math.floor(bestD / BAND)
	local key = `{index}_{band}`
	local folder = sectors[key]
	if not folder then
		local m = Instance.new("Model")
		m.Name = string.format("Ridge_%03d_%d", index * SECTOR, band)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local impostor = Instance.new("Folder")
		impostor.Name = "Impostor"
		impostor.Parent = m
		sectors[key] = impostor
		table.insert(models, m)
		folder = impostor
	end
	assert(folder, "no impostor folder")
	local facing = CFrame.lookAt(Vector3.new(at.X, 0, at.Z), Vector3.new(EYE.X, 0, EYE.Z))
	slab(folder, Vector3.new(width, top, DEPTH), facing * CFrame.new(0, top / 2, 0), ROCK, 1)
	if material == Enum.Material.Snow or material == Enum.Material.Glacier then
		local cap = math.max(30, top * SNOW_SHARE)
		slab(folder, Vector3.new(width, cap, DEPTH), facing * CFrame.new(0, top - cap / 2, 0), SNOW, 2)
	end
	placed += 1
end

assert(placed > 0, "no ridge rose above the eye")
local report = {}
for _, m in models do
	m.Parent = ridges
	local cf, size = m:GetBoundingBox()
	m.WorldPivot = CFrame.new(cf.Position.X, 0, cf.Position.Z)
	CS:AddTag(m, "Skyline")
	table.insert(
		report,
		string.format(
			"%s %d slabs r %.0f",
			m.Name,
			#(m:FindFirstChild("Impostor") :: Folder):GetChildren(),
			size.Magnitude / 2
		)
	)
end
ridges.Parent = owner
return string.format("slabs %d, skipped %d, models %d\n%s", placed, skipped, #models, table.concat(report, "\n"))
