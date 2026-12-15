--!strict
-- Third pass on the hill behind the Sanctuary Archway (after unwritten_south_reshape): pass one cut the stair into the
-- hill, which left a trench with 10-stud rock walls on both sides of the stair (seen from the plaza as a dark cliff
-- behind the arch). This lays those walls back: from just below the stair line at the cheek walls (|x| 6) up to the
-- bank at |x| 24, over 18 studs. Props in the strip are moved by the change in ground under them. Run once through
-- Studio MCP execute_luau in Edit.

local SH = (workspace :: any).Map.SpawnHub.LandscapingAndProps.SouthHill
assert(SH:GetAttribute("Reshaped"), "run unwritten_south_reshape first")
assert(not SH:GetAttribute("CorridorLaidBack"), "already done")
local terrain = workspace.Terrain
local RES = 4

-- the stair as unwritten_south_hill built it: first riser at z 129.6, treads 1.6 deep, one stud per step
local DECK_Y, STAIR_Z0, TREAD = 37, 129.6, 1.6
local steps = 0
for _, c in SH.SanctuaryStair:GetChildren() do
	if c.Name == "Step" then
		steps += 1
	end
end
assert(steps == DECK_Y - 2, "stair is not the one this pass expects")
local stepRise = (DECK_Y - 2) / steps
local function stairLine(z: number): number
	return if z < STAIR_Z0 then 2 else 2 + (z - STAIR_Z0) / TREAD * stepRise
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { terrain }
local function groundAt(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), params)
	return if hit then hit.Position.Y else 0
end
local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local Z0, Z1 = 128, 184
local props: { { inst: PVInstance, x: number, z: number, g: number } } = {}
local function track(c: Instance)
	local p = (c :: PVInstance):GetPivot().Position
	if math.abs(p.X) < 26 and p.Z > Z0 - 2 and p.Z < Z1 + 2 then
		table.insert(props, { inst = c :: PVInstance, x = p.X, z = p.Z, g = groundAt(p.X, p.Z) })
	end
end
for _, c in SH.Pines:GetChildren() do
	track(c)
end
for _, c in SH:GetChildren() do
	if c.Name == "Boulder" then
		track(c)
	end
end

-- same voxel rules as the reshape pass: grass, bare ground on slopes, rock on steep ground and below
local function writeField(x0: number, x1: number, height: (number, number) -> number)
	local y0, y1 = -12, 128
	local nx, nz, ny = (x1 - x0) // RES, (Z1 - Z0) // RES, (y1 - y0) // RES
	local H: { { number } } = {}
	for i = 1, nx do
		H[i] = {}
		for k = 1, nz do
			H[i][k] = height(x0 + (i - 0.5) * RES, Z0 + (k - 0.5) * RES)
		end
	end
	local mats: { { { Enum.Material } } } = {}
	local occs: { { { number } } } = {}
	for i = 1, nx do
		mats[i], occs[i] = {}, {}
		for j = 1, ny do
			mats[i][j], occs[i][j] = {}, {}
		end
		for k = 1, nz do
			local x, z = x0 + (i - 0.5) * RES, Z0 + (k - 0.5) * RES
			local gx = (H[math.min(i + 1, nx)][k] - H[math.max(i - 1, 1)][k]) / (2 * RES)
			local gz = (H[i][math.min(k + 1, nz)] - H[i][math.max(k - 1, 1)]) / (2 * RES)
			local slope = math.sqrt(gx * gx + gz * gz)
			local top = if slope > 1.1
				then Enum.Material.Rock
				elseif slope > 0.7 + 0.25 * math.noise(x / 30, z / 30, 2.7) then Enum.Material.Ground
				else Enum.Material.Grass
			local h = H[i][k]
			for j = 1, ny do
				local cellBottom = y0 + (j - 1) * RES
				local occ = math.clamp((h - cellBottom) / RES, 0, 1)
				occs[i][j][k] = occ
				mats[i][j][k] = if occ <= 0
					then Enum.Material.Air
					elseif h - cellBottom < 2 * RES then top
					else Enum.Material.Rock
			end
		end
	end
	terrain:WriteVoxels(Region3.new(Vector3.new(x0, y0, Z0), Vector3.new(x1, y1, Z1)), RES, mats, occs)
end

-- columns 8..24 each side (the voxel column under the cheek wall, 4..8, keeps the stair cut)
local function laidBack(x: number, z: number): number
	local cur = groundAt(x, z)
	local s = math.max(2, stairLine(z) - 0.5) -- the cheek walls show about 2.5 studs above this
	local edge = groundAt(if x < 0 then -24 else 24, z)
	local target = s + (edge - s) * smoothstep((math.abs(x) - 6) / 18)
	return cur + smoothstep((Z1 - z) / 10) * (target - cur) -- fade into the overlook apron at the top
end
writeField(-24, -8, laidBack)
writeField(8, 24, laidBack)
task.wait()

for _, p in props do
	local dy = groundAt(p.x, p.z) - p.g
	if math.abs(dy) > 0.05 then
		p.inst:PivotTo(p.inst:GetPivot() + Vector3.new(0, dy, 0))
	end
end

-- Paint (run as a second call the first time, after captures): the lake shelf's plaza-facing cliffs, bared when the
-- old town walls were archived, as warm Sandstone like the concept's cliffs (no other terrain uses Sandstone, so
-- swapping it back to Rock undoes this exactly); no grass blades through the deck or the stair; the bank west of the
-- stair as Grass instead of the Ground band its slope gave it.
local M = Enum.Material
local function paint(a: Vector3, b: Vector3, from: Enum.Material, to: Enum.Material)
	terrain:ReplaceMaterial(Region3.new(a, b), RES, from, to)
end
paint(Vector3.new(24, -12, 120), Vector3.new(124, 48, 152), M.Rock, M.Sandstone)
paint(Vector3.new(24, -12, 152), Vector3.new(48, 48, 208), M.Rock, M.Sandstone)
paint(Vector3.new(-48, -12, 120), Vector3.new(24, 48, 184), M.Rock, M.Sandstone)
paint(Vector3.new(-16, 24, 184), Vector3.new(16, 44, 208), M.Grass, M.Ground)
paint(Vector3.new(-4, -4, 124), Vector3.new(4, 44, 188), M.Grass, M.Ground)
paint(Vector3.new(-236, -12, 128), Vector3.new(-16, 64, 200), M.Ground, M.Grass)
paint(Vector3.new(-16, -12, 128), Vector3.new(-8, 64, 184), M.Ground, M.Grass)
paint(Vector3.new(8, -12, 128), Vector3.new(24, 64, 184), M.Ground, M.Grass)

-- The overlook deck (slab y 35.8..37.0) was buried: a voxel above a full one renders its surface at its own centre
-- plus occupancy * RES, so every height these passes wrote shows about 2 studs high. Columns under the deck: y 28-32
-- full, 32-36 at 0.6 (renders near 36.4, inside the slab), above empty.
do
	local region = Region3.new(Vector3.new(-12, 28, 188), Vector3.new(12, 44, 208))
	local mats, occs = terrain:ReadVoxels(region, RES)
	for i = 1, #mats do
		for k = 1, #mats[i][1] do
			mats[i][1][k], occs[i][1][k] = M.Ground, 1
			mats[i][2][k], occs[i][2][k] = M.Ground, 0.6
			for j = 3, #mats[i] do
				mats[i][j][k], occs[i][j][k] = M.Air, 0
			end
		end
	end
	terrain:WriteVoxels(region, RES, mats, occs)
end

SH:SetAttribute("CorridorLaidBack", true)
return string.format("%d steps checked, %d props re-seated", steps, #props)
