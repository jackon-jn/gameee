--!strict
-- Second pass on the south hill (2026-12-15), run once through Studio MCP execute_luau in Edit after
-- unwritten_south_hill.luau. The first pass left a steep rock bank right behind the Sanctuary Archway and did not reach
-- the old town's flat terraces east of x 44 (y 30 and 58 mesas south of the lake). This pass: (1) lays the bank back
-- over 64 studs instead of 40, outside the stair corridor (|x| < 12 is not touched); (2) re-makes x 0..244, z 244..452
-- from a blurred copy of its heights, keeping any water; (3) sets the SouthHill pines and boulders back on the new
-- ground; (4) plants the east slopes with pines and puts rock outcrops on the bank. The lake shelf (S14, RidgeSteps,
-- the leap spot, z < 244 east of x 44) is not touched.

local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local SH = (workspace :: any).Map.SpawnHub.LandscapingAndProps.SouthHill
assert(not SH:GetAttribute("Reshaped"), "already reshaped")
local terrain = workspace.Terrain
local rng = Random.new(1216)
local RES = 4
local LIMESTONE = Color3.fromRGB(200, 190, 170)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { terrain }
local function groundHit(x: number, z: number): RaycastResult?
	return workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -400, 0), params)
end
local function groundAt(x: number, z: number): number
	local hit = groundHit(x, z)
	return if hit then hit.Position.Y else 0
end
local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- the ground under every prop now, to move each by the change under it
local props: { { inst: PVInstance, x: number, z: number, g: number } } = {}
for _, c in SH.Pines:GetChildren() do
	local p = (c :: PVInstance):GetPivot().Position
	table.insert(props, { inst = c, x = p.X, z = p.Z, g = groundAt(p.X, p.Z) })
end
for _, c in SH:GetChildren() do
	if c.Name == "Boulder" then
		local p = (c :: PVInstance):GetPivot().Position
		table.insert(props, { inst = c, x = p.X, z = p.Z, g = groundAt(p.X, p.Z) })
	end
end

-- heights per column -> voxels: grass, bare ground on slopes, rock on steep ground and below; water cells kept
local function writeField(x0: number, x1: number, z0: number, z1: number, height: (number, number) -> number)
	local y0, y1 = -12, 128
	local nx, nz, ny = (x1 - x0) // RES, (z1 - z0) // RES, (y1 - y0) // RES
	local H: { { number } } = {}
	for i = 1, nx do
		H[i] = {}
		for k = 1, nz do
			H[i][k] = height(x0 + (i - 0.5) * RES, z0 + (k - 0.5) * RES)
		end
	end
	local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1))
	local oldMats, oldOccs = terrain:ReadVoxels(region, RES)
	local mats: { { { Enum.Material } } } = {}
	local occs: { { { number } } } = {}
	for i = 1, nx do
		mats[i], occs[i] = {}, {}
		for j = 1, ny do
			mats[i][j], occs[i][j] = {}, {}
		end
		for k = 1, nz do
			local x, z = x0 + (i - 0.5) * RES, z0 + (k - 0.5) * RES
			local gx = (H[math.min(i + 1, nx)][k] - H[math.max(i - 1, 1)][k]) / (2 * RES)
			local gz = (H[i][math.min(k + 1, nz)] - H[i][math.max(k - 1, 1)]) / (2 * RES)
			local slope = math.sqrt(gx * gx + gz * gz)
			local top = if slope > 1.1
				then Enum.Material.Rock
				elseif slope > 0.7 + 0.25 * math.noise(x / 30, z / 30, 2.7) then Enum.Material.Ground
				else Enum.Material.Grass
			local h = H[i][k]
			for j = 1, ny do
				if oldMats[i][j][k] == Enum.Material.Water then
					mats[i][j][k], occs[i][j][k] = Enum.Material.Water, oldOccs[i][j][k]
					continue
				end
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
	terrain:WriteVoxels(region, RES, mats, occs)
end

-- 1. The bank: 2 at the town edge up to the hill at z 194, over 64 studs, outside the stair corridor ---------------

local bankTop: { [number]: number } = {}
local function bank(x: number, z: number): number
	local cur = groundAt(x, z)
	bankTop[x] = bankTop[x] or groundAt(x, 194)
	local profile = 2 + (bankTop[x] - 2) * smoothstep((z - 128) / 64)
	local w = smoothstep((math.abs(x) - 12) / 12) * smoothstep((44 - x) / 24) * smoothstep((x + 236) / 24)
	return cur + w * (profile - cur)
end
writeField(-236, -12, 128, 196, bank)
writeField(12, 44, 128, 196, bank)
task.wait()

-- 2. East of the hill: blur the old mesas into slopes ----------------------------------------------------------------

local EX0, EX1, EZ0, EZ1 = 0, 244, 244, 452
local MI, EDGE = 8, 28
local sx, sz = (EX1 - EX0) // RES + 2 * MI, (EZ1 - EZ0) // RES + 2 * MI
local cur: { { number } } = {}
for i = 1, sx do
	cur[i] = {}
	for k = 1, sz do
		cur[i][k] = groundAt(EX0 + (i - MI - 0.5) * RES, EZ0 + (k - MI - 0.5) * RES)
	end
end
local function blur(src: { { number } }, r: number): { { number } }
	local tmp: { { number } }, dst: { { number } } = {}, {}
	for i = 1, sx do
		tmp[i] = {}
		for k = 1, sz do
			local s = 0
			for d = -r, r do
				s += src[math.clamp(i + d, 1, sx)][k]
			end
			tmp[i][k] = s / (2 * r + 1)
		end
	end
	for i = 1, sx do
		dst[i] = {}
		for k = 1, sz do
			local s = 0
			for d = -r, r do
				s += tmp[i][math.clamp(k + d, 1, sz)]
			end
			dst[i][k] = s / (2 * r + 1)
		end
	end
	return dst
end
local smooth = blur(blur(blur(cur, 4), 4), 4)
writeField(EX0, EX1, EZ0, EZ1, function(x: number, z: number): number
	local i, k = (x - EX0) // RES + 1 + MI, (z - EZ0) // RES + 1 + MI
	local hill = smooth[i][k] + 3 * math.noise(x / 70, z / 70, 0.91)
	local w = math.min(
		smoothstep((x - EX0) / EDGE),
		smoothstep((EX1 - x) / EDGE),
		smoothstep((z - EZ0) / EDGE),
		smoothstep((EZ1 - z) / EDGE)
	)
	return cur[i][k] + w * (hill - cur[i][k])
end)
task.wait()

-- 3. Props back on the ground ------------------------------------------------------------------------------------------

for _, p in props do
	local dy = groundAt(p.x, p.z) - p.g
	if math.abs(dy) > 0.05 then
		p.inst:PivotTo(p.inst:GetPivot() + Vector3.new(0, dy, 0))
	end
end
-- (the pine trunk colliders are children of Pines too, so they moved with the pines)

-- 4. New pines east, outcrops on the bank ------------------------------------------------------------------------------

local function place(name: string, scale: number, label: string, base: Vector3, yaw: number, parent: Instance)
	local src = KIT:FindFirstChild(name) :: Model?
	assert(src, "no kit piece " .. name)
	local m = src:Clone()
	m:SetAttribute("KitAsset", name)
	m:ScaleTo(scale)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m:PivotTo(CFrame.new(base) * CFrame.Angles(0, yaw, 0))
	local cf, size = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(base.X - cf.X, base.Y - (cf.Y - size.Y / 2), base.Z - cf.Z))
	m.Name = label
	m.Parent = parent
end

local batch = Instance.new("Folder")
local added = 0
for gx = 56, EX1 - 12, 24 do
	for gz = 262, EZ1 - 12, 24 do
		local x, z = gx + rng:NextNumber(-8, 8), gz + rng:NextNumber(-8, 8)
		local hit = if math.noise(x / 80, z / 80, 4.2) < -0.2 then nil else groundHit(x, z)
		if not hit or hit.Normal.Y < 0.8 or hit.Material == Enum.Material.Water then
			continue
		end
		local kind = if rng:NextNumber() < 0.6 then "Pine_A" else "Pine_B"
		local scale = rng:NextNumber(24, 36) / (KIT:FindFirstChild(kind) :: Model):GetExtentsSize().Y
		place(kind, scale, "Pine", hit.Position - Vector3.new(0, 0.6, 0), rng:NextNumber(0, 2 * math.pi), batch)
		local trunk = Instance.new("Part")
		trunk.Name = "PineTrunk"
		trunk.Anchored = true
		trunk.Transparency = 1
		trunk.CastShadow = false
		trunk.Color = LIMESTONE
		trunk.Size = Vector3.new(2.4, 12, 2.4)
		trunk.CFrame = CFrame.new(hit.Position + Vector3.new(0, 5.4, 0))
		trunk.Parent = batch
		added += 1
	end
end
for _, c in batch:GetChildren() do
	c.Parent = SH.Pines
end
local outcrops = 0
for gx = -224, 32, 22 do
	local x, z = gx + rng:NextNumber(-6, 6), rng:NextNumber(146, 176)
	local hit = if math.abs(x) < 22 then nil else groundHit(x, z)
	if hit and hit.Normal.Y < 0.9 then
		local name = if rng:NextNumber() < 0.5 then "Boulder_D" else "RockCluster_B"
		place(
			name,
			rng:NextNumber(0.7, 1.2),
			"Boulder",
			hit.Position - Vector3.new(0, 2, 0),
			rng:NextNumber(0, 2 * math.pi),
			SH
		)
		outcrops += 1
	end
end

SH:SetAttribute("Reshaped", true)
return string.format("%d props re-seated, %d pines added east, %d outcrops on the bank", #props, added, outcrops)
