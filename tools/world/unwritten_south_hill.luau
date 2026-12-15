--!strict
-- Turns the old town's carved terraces south of the Unwritten hub into one natural pine hill (user, 2026-12-15), and
-- gives the Sanctuary Archway what the concept sheet draws behind it (archway and stairs, gold runner): a stair up the
-- hill to a small overlook above the town. Run once through Studio MCP execute_luau in Edit, after
-- unwritten_clear_south.luau. Terrain x -236..44, z 128..452 is re-made from a blurred copy of its own heights; the
-- lake gorge east of x 44 and the town floor north of z 128 are not touched. Builds LandscapingAndProps.SouthHill
-- (stair, overlook, pines, boulders), moves StarLanding1 onto the overlook and sets HiddenRune 2 back on the ground.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local hub = (workspace :: any).Map.SpawnHub
local L = hub.LandscapingAndProps
assert(L:FindFirstChild("SouthHill") == nil, "already built: LandscapingAndProps.SouthHill exists")
local terrain = workspace.Terrain
local rng = Random.new(1215)

local INLAY = Color3.fromRGB(214, 170, 70)
local LIMESTONE = Color3.fromRGB(200, 190, 170)
local CHEEK = Color3.fromRGB(180, 170, 150)
local MARBLE = Color3.fromRGB(235, 230, 220)

local RES = 4
local X0, X1, Z0, Z1, Y0, Y1 = -236, 44, 128, 452, -12, 128 -- the written region, on the voxel grid
local NX, NZ, NY = (X1 - X0) // RES, (Z1 - Z0) // RES, (Y1 - Y0) // RES
local MI = 8 -- margin columns read around the region, so the blur near its edges sees real ground
local SX, SZ = NX + 2 * MI, NZ + 2 * MI
local BANK = 40 -- studs from the town edge to the top of the new bank
local EDGE = 28 -- studs over which the new ground blends back into the untouched ground (west, east, south)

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

-- 1. Heights: the old ground, blurred, with a bank up from the town floor ------------------------------------------

local old: { { number } } = {}
for i = 1, SX do
	old[i] = {}
	for k = 1, SZ do
		old[i][k] = groundAt(X0 + (i - MI - 0.5) * RES, Z0 + (k - MI - 0.5) * RES)
	end
end

local function blur(src: { { number } }, r: number): { { number } }
	local tmp: { { number } }, dst: { { number } } = {}, {}
	for i = 1, SX do
		tmp[i] = {}
		for k = 1, SZ do
			local s = 0
			for d = -r, r do
				s += src[math.clamp(i + d, 1, SX)][k]
			end
			tmp[i][k] = s / (2 * r + 1)
		end
	end
	for i = 1, SX do
		dst[i] = {}
		for k = 1, SZ do
			local s = 0
			for d = -r, r do
				s += tmp[i][math.clamp(k + d, 1, SZ)]
			end
			dst[i][k] = s / (2 * r + 1)
		end
	end
	return dst
end
local smooth = blur(blur(blur(old, 4), 4), 4)

local function colX(i: number): number
	return X0 + (i - 0.5) * RES
end
local function colZ(k: number): number
	return Z0 + (k - 0.5) * RES
end

local H: { { number } } = {}
for i = 1, NX do
	H[i] = {}
	for k = 1, NZ do
		local x, z = colX(i), colZ(k)
		local hill = smooth[i + MI][k + MI] + 3 * math.noise(x / 70, z / 70, 0.37)
		local h = 2 + (hill - 2) * smoothstep((z - Z0) / BANK)
		local w = math.min(smoothstep((x - X0) / EDGE), smoothstep((X1 - x) / EDGE), smoothstep((Z1 - z) / EDGE))
		H[i][k] = old[i + MI][k + MI] * (1 - w) + h * w
	end
end

-- 2. The stair and the overlook: cut into the new hill ---------------------------------------------------------------

local deckY = math.floor((H[59][16] + H[60][16] + H[59][17] + H[60][17]) / 4 + 0.5) -- the hill at (0, 192)
local STAIR_W, TREAD = 10, 1.6
local stairZ0 = 129.6 -- first riser, just behind the arch piers
local steps = math.max(1, math.floor(deckY - 2 + 0.5))
local stepRise = (deckY - 2) / steps
local stairZ1 = stairZ0 + steps * TREAD
local deck = Vector3.new(0, deckY, stairZ1 + 10) -- deck 26 wide, 20 deep, its north edge on the top step

for i = 1, NX do
	for k = 1, NZ do
		local x, z = colX(i), colZ(k)
		local h = H[i][k]
		local d = math.max(math.abs(x) - 15, math.abs(z - deck.Z) - 12)
		h = (deckY - 0.6) + (h - (deckY - 0.6)) * smoothstep(d / 8)
		-- after the deck, so the deck's apron never buries the top steps; ground stays inside the 3-stud step blocks
		if z < stairZ1 + 2 then
			local cut = if z < stairZ0 then 2 else 2 + (z - stairZ0) / TREAD * stepRise - 1.5
			h = cut + (h - cut) * smoothstep((math.abs(x) - 6) / 8)
		end
		H[i][k] = h
	end
end

-- 3. Write the terrain: grass, bare ground on slopes, rock on the steep bank --------------------------------------

-- HiddenRune 2 stands on this hill; keep its height above the ground through the rewrite
local riders: { { inst: BasePart, above: number } } = {}
for _, rune in CS:GetTagged("HiddenRune") do
	local p = rune :: BasePart
	if p.Position.X > X0 and p.Position.X < X1 and p.Position.Z > Z0 and p.Position.Z < Z1 then
		for _, inst in (p.Parent :: Instance):GetChildren() do
			if inst:IsA("BasePart") and (inst.Position - p.Position).Magnitude < 12 then
				table.insert(
					riders,
					{ inst = inst, above = inst.Position.Y - groundAt(inst.Position.X, inst.Position.Z) }
				)
			end
		end
	end
end

local function slopeAt(i: number, k: number): number
	local gx = (H[math.min(i + 1, NX)][k] - H[math.max(i - 1, 1)][k]) / (2 * RES)
	local gz = (H[i][math.min(k + 1, NZ)] - H[i][math.max(k - 1, 1)]) / (2 * RES)
	return math.sqrt(gx * gx + gz * gz)
end

local mats: { { { Enum.Material } } } = {}
local occs: { { { number } } } = {}
for i = 1, NX do
	mats[i], occs[i] = {}, {}
	for j = 1, NY do
		mats[i][j], occs[i][j] = {}, {}
	end
	for k = 1, NZ do
		local x, z = colX(i), colZ(k)
		local slope = slopeAt(i, k)
		local top = if slope > 0.95
			then Enum.Material.Rock
			elseif slope > 0.6 or math.noise(x / 40, z / 40, 9.1) > 0.45 then Enum.Material.Ground
			else Enum.Material.Grass
		local h = H[i][k]
		for j = 1, NY do
			local cellBottom = Y0 + (j - 1) * RES
			local occ = math.clamp((h - cellBottom) / RES, 0, 1)
			occs[i][j][k] = occ
			mats[i][j][k] = if occ <= 0
				then Enum.Material.Air
				elseif h - cellBottom < 2 * RES then top
				else Enum.Material.Rock
		end
	end
end
terrain:WriteVoxels(Region3.new(Vector3.new(X0, Y0, Z0), Vector3.new(X1, Y1, Z1)), RES, mats, occs)
-- old-town paint just east of the region (the old spawn dais and court)
for _, m in { Enum.Material.Slate, Enum.Material.Pavement, Enum.Material.Cobblestone } do
	terrain:ReplaceMaterial(
		Region3.new(Vector3.new(44, 0, 128), Vector3.new(64, 100, 300)),
		RES,
		m,
		Enum.Material.Grass
	)
end
for _, r in riders do
	local p = r.inst.Position
	r.inst.Position = Vector3.new(p.X, groundAt(p.X, p.Z) + r.above, p.Z)
end
task.wait()

-- 4. Parts ------------------------------------------------------------------------------------------------------------

local root = Instance.new("Folder")
root.Name = "SouthHill"
local stair = Instance.new("Folder")
stair.Name = "SanctuaryStair"
stair.Parent = root
local overlook = Instance.new("Folder")
overlook.Name = "Overlook"
overlook.Parent = root
local pines = Instance.new("Folder")
pines.Name = "Pines"
pines.Parent = root

local function block(name: string, size: Vector3, cf: CFrame, mat: Enum.Material, col: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Material = mat
	p.Color = col
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function trim(p: Part)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
end

-- kit piece at a uniform scale, its bounding-box bottom centred on base, turned yaw about Y; decorative only
local function place(name: string, scale: number, label: string, base: Vector3, yaw: number, parent: Instance): Model
	local src = KIT:FindFirstChild(name) :: Model?
	assert(src, "no kit piece " .. name)
	local m = src:Clone()
	m:SetAttribute("KitAsset", name)
	if math.abs(scale - 1) > 0.001 then
		m:ScaleTo(scale)
	end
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
	return m
end

-- the stair: limestone treads, the gold runner up the middle, a cheek wall each side
for n = 1, steps do
	local top = 2 + n * stepRise
	local zc = stairZ0 + (n - 0.5) * TREAD
	block(
		"Step",
		Vector3.new(STAIR_W, 3, TREAD + 0.05),
		CFrame.new(0, top - 1.5, zc),
		Enum.Material.Limestone,
		LIMESTONE,
		stair
	)
	trim(
		block(
			"Runner",
			Vector3.new(3.2, 0.1, TREAD + 0.05),
			CFrame.new(0, top + 0.05, zc),
			Enum.Material.Fabric,
			INLAY,
			stair
		)
	)
end
for _, side in { -1, 1 } do
	local a = Vector3.new(side * (STAIR_W / 2 + 0.6), 2, stairZ0)
	local b = Vector3.new(side * (STAIR_W / 2 + 0.6), deckY, stairZ1)
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, 0.8, 0)
	block("StairCheek", Vector3.new(1.2, 4, (b - a).Magnitude + 1), cf, Enum.Material.Limestone, CHEEK, stair)
end

-- the overlook: a marble deck with a gold edge, balustrades east and west, lamps at the stair head, benches facing
-- the town, a telescope; open to the hill on the south
block(
	"Deck",
	Vector3.new(26, 1.2, 20),
	CFrame.new(deck - Vector3.new(0, 0.6, 0)),
	Enum.Material.Marble,
	MARBLE,
	overlook
)
for _, e in
	{
		{ Vector3.new(26, 0.12, 0.5), Vector3.new(0, 0.06, -9.6) },
		{ Vector3.new(26, 0.12, 0.5), Vector3.new(0, 0.06, 9.6) },
		{ Vector3.new(0.5, 0.12, 20), Vector3.new(-12.6, 0.06, 0) },
		{ Vector3.new(0.5, 0.12, 20), Vector3.new(12.6, 0.06, 0) },
	}
do
	trim(block("DeckTrim", e[1], CFrame.new(deck + e[2]), Enum.Material.Metal, INLAY, overlook))
end
for _, side in { -1, 1 } do
	place("Balustrade_A", 0.8, "Balustrade", deck + Vector3.new(side * 12.2, 0, 0), math.pi / 2, overlook)
	local wall = block(
		"BalustradeCollider",
		Vector3.new(1.6, 3, 19.4),
		CFrame.new(deck + Vector3.new(side * 12.2, 1.5, 0)),
		Enum.Material.SmoothPlastic,
		MARBLE,
		overlook
	)
	wall.Transparency = 1
	wall.CastShadow = false
end
local lampSource: Model? = nil
for _, m in L.Dress:GetChildren() do
	if m:IsA("Model") and m.Name:match("^RoadLamp%d+$") and m:FindFirstChild("PoleCollider", true) then
		lampSource = m
		break
	end
end
assert(lampSource, "no dressed RoadLamp to copy")
for _, side in { -1, 1 } do
	-- the kit lamp's arm points +X at yaw 0: aim each arm in, over the stair head
	local m = lampSource:Clone()
	local base = deck + Vector3.new(side * 10.5, 0, -8.5)
	m:PivotTo(CFrame.new(base) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0))
	local cf, size = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(0, base.Y - (cf.Y - size.Y / 2), 0))
	m.Name = "OverlookLamp"
	m.Parent = overlook
end
for _, side in { -1, 1 } do
	place("Bench_A", 0.9, "Bench", deck + Vector3.new(side * 6, 0, 7), 0, overlook)
	local seat = block(
		"BenchCollider",
		Vector3.new(6.5, 2, 2.2),
		CFrame.new(deck + Vector3.new(side * 6, 1, 7)),
		Enum.Material.SmoothPlastic,
		MARBLE,
		overlook
	)
	seat.Transparency = 1
	seat.CastShadow = false
end
place("Telescope_A", 0.8, "Telescope", deck + Vector3.new(7, 0, -5), 0, overlook)

for _, spot in CS:GetTagged("StarLanding") do
	if spot.Name == "StarLanding1" and spot:IsA("BasePart") then
		spot.Position = deck + Vector3.new(-5, spot.Size.Y / 2, -1)
		spot:SetAttribute("Label", "the overlook")
	end
end

-- pines in groves with clearings, kept off the bank, the stair, the overlook and the rune
local runeSpots: { Vector3 } = {}
for _, r in riders do
	table.insert(runeSpots, r.inst.Position)
end
local pineCount = 0
for gx = X0 + 10, X1 - 10, 24 do
	for gz = 146, Z1 - 10, 24 do
		local x, z = gx + rng:NextNumber(-8, 8), gz + rng:NextNumber(-8, 8)
		local blocked = (math.abs(x) < 20 and z < deck.Z + 18) or math.noise(x / 80, z / 80, 4.2) < -0.2
		for _, p in runeSpots do
			blocked = blocked or (Vector2.new(p.X, p.Z) - Vector2.new(x, z)).Magnitude < 10
		end
		local hit = if blocked then nil else groundHit(x, z)
		if not hit or hit.Normal.Y < 0.8 then
			continue
		end
		local kind = if rng:NextNumber() < 0.6 then "Pine_A" else "Pine_B"
		local scale = rng:NextNumber(24, 36) / (KIT:FindFirstChild(kind) :: Model):GetExtentsSize().Y
		place(kind, scale, "Pine", hit.Position - Vector3.new(0, 0.6, 0), rng:NextNumber(0, 2 * math.pi), pines)
		local trunk = block(
			"PineTrunk",
			Vector3.new(2.4, 12, 2.4),
			CFrame.new(hit.Position + Vector3.new(0, 5.4, 0)),
			Enum.Material.SmoothPlastic,
			LIMESTONE,
			pines
		)
		trunk.Transparency = 1
		trunk.CastShadow = false
		pineCount += 1
	end
end
-- boulders half sunk along the bank foot
local boulders = { "Boulder_C", "RockCluster_A", "Boulder_D", "RockCluster_B" }
local boulderCount = 0
for gx = X0 + 14, X1 - 14, 26 do
	local x, z = gx + rng:NextNumber(-6, 6), 138 + rng:NextNumber(0, 16)
	if math.abs(x) < 20 then
		continue
	end
	local hit = groundHit(x, z)
	if hit then
		local name = boulders[rng:NextInteger(1, #boulders)]
		place(
			name,
			rng:NextNumber(0.8, 1.4),
			"Boulder",
			hit.Position - Vector3.new(0, 1.5, 0),
			rng:NextNumber(0, 2 * math.pi),
			root
		)
		boulderCount += 1
	end
end
root.Parent = L

return string.format(
	"deckY %d, %d steps to z %.1f, %d pines, %d boulders, %d rune parts re-seated",
	deckY,
	steps,
	stairZ1,
	pineCount,
	boulderCount,
	#riders
)
