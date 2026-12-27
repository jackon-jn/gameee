--!strict
-- The sandstone plateau's parts (#238), placed by src/shared/PlateauLayout into Workspace.Map.SandstonePlateau,
-- cleared each run. Built from parts: banded sandstone, palms, old bones and stall lamps. Read off the built terrain, so run after WorldTerrain.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("Plateau")
--   ("Plateau", "rocks") draws only its standing and fallen rocks again and leaves everything else as it is
-- what keeps each walk from being bare sand: kind, x, z, size. Uneven on purpose; "road" is the old road's stones
local MARKS: { { any } } = {
	{ "shrub", 2168, 390, 1.1 },
	{ "boulder", 2222, 424, 0.8 },
	{ "rib", 2262, 358, 1 },
	{ "shrub", 2318, 374, 0.9 },
	{ "boulder", 2370, 282, 1.3 },
	{ "shrub", 2402, 320, 0.8 },
	{ "rib", 2462, 214, 0.8 },
	{ "shrub", 2506, 236, 1.2 },
	{ "boulder", 2518, 164, 1 },
	{ "shrub", 2556, 156, 0.7 },
	{ "boulder", 2638, 214, 0.7 },
	{ "shrub", 2634, 162, 1.2 },
	{ "shrub", 2718, 180, 0.9 },
	{ "rib", 2722, 94, 1.1 },
	{ "shrub", 2794, 90, 1 },
	{ "boulder", 2800, 18, 0.9 },
	{ "shrub", 2840, -16, 1.3 },
	-- the south pass
	{ "road", 2449, 291, 1 },
	{ "road", 2467, 304, 0.8 },
	{ "shrub", 2450, 334, 1 },
	{ "road", 2496, 320, 1.1 },
	{ "road", 2511, 335, 0.7 },
	{ "shrub", 2528, 376, 1.2 },
	{ "road", 2547, 357, 1 },
	{ "road", 2581, 381, 0.9 },
	{ "road", 2597, 388, 1.2 },
	{ "boulder", 2592, 424, 1.1 },
	{ "road", 2660, 410, 0.8 },
	{ "shrub", 2688, 448, 0.9 },
	{ "road", 2712, 408, 1 },
	{ "shrub", 2746, 398, 1.1 },
	{ "boulder", 2750, 338, 1.4 },
	{ "rib", 2796, 300, 1 },
	{ "shrub", 2778, 222, 0.8 },
	{ "boulder", 2842, 188, 1 },
	{ "shrub", 2834, 122, 1.2 },
	{ "boulder", 2884, 102, 0.7 },
	-- the south pass: something else to walk up to every 60 to 80 studs, beside the line, never on it
	{ "skeleton", 2522, 362, 1 },
	{ "pillars", 2642, 382, 1 },
	{ "hoodoo", 2712, 432, 1 },
	{ "cairn", 2766, 282, 0.6 },
	{ "hoodoo", 2866, 168, 0.8 },
	-- on to the cistern
	{ "shrub", 2746, 496, 1 },
	{ "boulder", 2820, 504, 1.2 },
	{ "shrub", 2822, 574, 0.8 },
	-- the last stretch in from the south: a find every 50 to 70 studs up to the cistern
	{ "cairn", 2812, 708, 0.5 },
	{ "shrub", 2826, 700, 1 },
	{ "rib", 2830, 662, 1.1 },
	{ "boulder", 2846, 604, 1.3 },
	{ "shrub", 2834, 596, 0.7 },
}

-- sandstone courses, golden sand to rust red; the thin lines cut between them
local BANDS = {
	Color3.fromRGB(224, 184, 112),
	Color3.fromRGB(212, 154, 88),
	Color3.fromRGB(188, 116, 70),
	Color3.fromRGB(166, 86, 56),
	Color3.fromRGB(218, 168, 100),
}
local CARVED = Color3.fromRGB(122, 70, 46)
-- a standing rock is one stone, pale at the top and ochre at the foot; softer beds of rust stand out between its courses
local PALE, OCHRE, RUST = Color3.fromRGB(214, 172, 112), Color3.fromRGB(190, 134, 84), Color3.fromRGB(158, 98, 62)
-- every part that layered() and beam() draw, and the drum: what mode "rocks" takes away and draws again
local ROCK = {}
for _, name in
	{ "GateStone", "ArchLeg", "ArchSpan", "Needle", "NeedleDrum", "Fin", "FallenSpan", "FallenPillar", "BuriedPillar" }
do
	ROCK[name] = true
end
ROCK.WindRock, ROCK.RoadMarker, ROCK.CarvedLine = true, true, true
local WORN = { 1, 0.9, 1.05, 0.86, 0.96 } -- how far each course has weathered back

return function(Kit: any, mode: string?): string
	local P = Kit.shared("PlateauLayout")
	local area = Kit.area("SandstonePlateau", "jackon-jn")
	-- the meshes used below, checked before anything is cleared, moved or painted
	local kit =
		assert(game:GetService("ServerStorage"):FindFirstChild("GameeeKit"), "Plateau: no ServerStorage.GameeeKit")
	assert(kit:FindFirstChild("DeadTree_A"), "Plateau: no kit model DeadTree_A")
	local rockModel = assert(kit:FindFirstChild("Boulder_C"), "Plateau: no kit model Boulder_C")
	local boulder = assert(rockModel:FindFirstChildWhichIsA("MeshPart", true), "Plateau: Boulder_C has no mesh")
	-- the small stone at a signpost's foot: 80 triangles where the boulder has 200
	local pebble = kit.WarningPost_A:FindFirstChild("Rock", true)
	local plants = game:GetService("ServerStorage").FoliageKit
	local fern = plants.FernBush:FindFirstChild("Fern", true)
	assert(
		pebble and fern and plants:FindFirstChild("GoldenTallGrass"),
		"Plateau: no WarningPost_A rock, FernBush or GoldenTallGrass in the kits"
	)
	local inPlace = mode == "rocks"
	assert(inPlace or mode == nil, `Plateau: no mode {mode}`)
	local taken = 0
	if inPlace then
		for _, d in area:GetDescendants() do
			if d:IsA("BasePart") and ROCK[d.Name] and not d:FindFirstAncestor("SpecialArt") then
				d:Destroy()
				taken += 1
			end
		end
	else
		area:ClearAllChildren()
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -800, 0), params)
		assert(hit, `Plateau: no terrain at {x}, {z}; run WorldTerrain first`)
		return hit.Position.Y
	end

	-- a place that waits for a mesh (docs/spec/MESH_PLACEHOLDERS.md): a `<name>Slot` model with the MeshSlot attribute
	local holder: Instance = area
	local function slot(name: string, x: number, z: number, look: number, parent: Instance?)
		for _, d in if inPlace then area:GetChildren() else {} do
			if
				d.Name == name .. "Slot"
				and (d.WorldPivot.Position * Vector3.new(1, 0, 1) - Vector3.new(x, 0, z)).Magnitude < 1
			then
				holder = d
				return
			end
		end
		local model = Instance.new("Model")
		model.Name = name .. "Slot"
		model:SetAttribute("MeshSlot", name)
		model.WorldPivot = CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, look, 0)
		model.Parent = parent or area
		holder = model
	end
	local count = 0
	local function box(name: string, size: Vector3, cf: CFrame, color: Color3?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Anchored = name, size, cf, true
		-- flat painted colour, no photo grain: the bands are the detail
		p.Color, p.Material = color or BANDS[2], Enum.Material.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = holder
		count += 1
		return p
	end
	-- a block standing on the ground at (x, z), sunk 2 studs
	local function stand(name: string, x: number, z: number, size: Vector3, yaw: number, lean: number?): Part
		local y = ground(x, z) + size.Y / 2 - 2
		return box(name, size, CFrame.new(x, y, z) * CFrame.Angles(0, yaw, lean or 0))
	end

	local function wedge(name: string, size: Vector3, cf: CFrame, color: Color3): WedgePart
		local p = Instance.new("WedgePart")
		p.Name, p.Size, p.CFrame, p.Anchored = name, size, cf, true
		p.Color, p.Material = color, Enum.Material.SmoothPlastic
		p.Parent = holder
		count += 1
		return p
	end
	-- a rock of any size: a kit stone's mesh stretched to it, so a stack of them has no square face
	local function crag(name: string, size: Vector3, cf: CFrame, color: Color3, mesh: BasePart?)
		local p = (mesh or pebble):Clone()
		p.Name, p.Size, p.CFrame, p.Anchored = name, size, cf, true
		p.Color, p.Material, p.MaterialVariant, p.Parent = color, Enum.Material.SmoothPlastic, "", holder
		count += 1
	end
	local function bouldered(x: number, z: number, size: Vector3, yaw: number, lean: number, color: Color3)
		local cf = CFrame.new(x, ground(x, z) + size.Y / 2 - 2, z) * CFrame.Angles(0, yaw, lean)
		crag("Boulder", size * 1.15, cf, color)
	end
	-- a rock of thick, almost plumb courses: each a block with a slanted prow at both ends, so no end is square. The
	-- courses step back at one end, where a slope carries the step, and thin beds of rust stand proud between them.
	-- Its place seeds the shape, so no two look alike and a second run builds the same one.
	local function layered(name: string, size: Vector3, cf: CFrame, seed: number)
		local rng = Random.new(math.floor(cf.X * 31 + cf.Z) + seed)
		local n = math.clamp(math.round(size.Y / 22), 1, 3)
		local heights, sum = {}, 0
		for i = 1, n do
			heights[i] = rng:NextNumber(0.75, 1.25)
			sum += heights[i]
		end
		local cap = math.min(size.Y * 0.2, size.Z * 0.35)
		local back = if rng:NextNumber() < 0.5 then -1 else 1 -- the end that steps back
		local base, long, wide = -size.Y / 2, size.Z, size.X
		local bed = math.clamp(size.Y * 0.03, 0.5, 2)
		for i = 1, n do
			local tall = heights[i] / sum * (size.Y - cap)
			local color = OCHRE:Lerp(PALE, if n == 1 then seed % 2 else (i - 1) / (n - 1))
			local step = if i == 1 then 0 else size.Z * rng:NextNumber(0.1, 0.2)
			if step > 0 then
				-- the slope on the step: its low side at the outer end of the course below
				local run = CFrame.new(0, base + tall * 0.3, back * (size.Z / 2 - (size.Z - long) - step / 2))
				local face = run * CFrame.Angles(0, if back == 1 then math.pi else 0, 0)
				wedge(name, Vector3.new(wide * 0.8, tall * 0.6, step + 1), cf * face, color)
			end
			long -= step
			wide *= if i == 1 then 1 else rng:NextNumber(0.84, 0.94)
			local prow = math.min(wide * 0.5, long * 0.28)
			local middle = cf
				* CFrame.new(rng:NextNumber(-0.03, 0.03) * size.X, base + tall / 2, -back * (size.Z - long) / 2)
				* CFrame.Angles(0, rng:NextNumber(-0.04, 0.04), 0)
			local ends = if size.Y < 20 then { back } else { -1, 1 } -- a small rock has one prow
			local body = middle * CFrame.new(0, 0, -back * (2 - #ends) * prow / 2)
			box(name, Vector3.new(wide, tall, long - #ends * prow), body, color)
			for _, side in ends do
				-- a wedge on its side: it thins toward the end, and the two ends lean to opposite faces
				local out = middle
					* CFrame.new(0, 0, side * (long - prow) / 2)
					* CFrame.Angles(0, if side == 1 then math.pi else 0, math.pi / 2)
				wedge(name, Vector3.new(tall, wide, prow), out, color)
			end
			if i < n then
				local line = Vector3.new(wide + 0.9, bed, long - 1.6 * prow)
				box("CarvedLine", line, middle * CFrame.new(0, tall / 2, 0), RUST).CastShadow = false
			end
			base += tall
			if i == n then
				-- the crown: one long slope that falls toward the stepped end
				local top = middle * CFrame.new(0, (tall + cap) / 2, 0)
				local turn = CFrame.Angles(0, if back == 1 then math.pi else 0, 0)
				wedge(name, Vector3.new(wide * 0.94, cap, long - 1.6 * prow), top * turn, color)
			end
		end
	end
	-- layered, standing on the ground as stand() does
	local function pillar(name: string, x: number, z: number, size: Vector3, yaw: number, lean: number?): CFrame
		local y = ground(x, z) + size.Y / 2 - 2
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, lean or 0)
		layered(name, size, cf, math.floor(x + z) % #BANDS)
		return cf
	end
	-- a fallen or bridging stone: blocks of unlike colour and girth along its length
	local function beam(name: string, size: Vector3, cf: CFrame)
		local n = math.max(2, math.round(size.Z / 13))
		local long = size.Z / n
		local rng = Random.new(math.floor(cf.X * 31 + cf.Z))
		for i = 0, n - 1 do
			local worn = WORN[i % #WORN + 1]
			local part = Vector3.new(size.X * worn, size.Y * WORN[(i + 2) % #WORN + 1], long + 1.5)
			local at = cf * CFrame.new(0, rng:NextNumber(-0.7, 0.7), long * (i + 0.5) - size.Z / 2)
			local roll = CFrame.Angles(0, rng:NextNumber(-0.08, 0.08), rng:NextNumber(-0.2, 0.2))
			box(name, part, at * roll, OCHRE:Lerp(PALE, (i * 2 % 3) / 2))
		end
		box("CarvedLine", Vector3.new(size.X + 0.2, 0.6, size.Z * 0.7), cf, RUST).CastShadow = false
	end
	local function cairnAt(x: number, z: number, s: number)
		local top = ground(x, z) - 0.5
		for i, size in
			{ Vector3.new(14, 8, 12), Vector3.new(11, 7, 9), Vector3.new(7.5, 6.5, 8), Vector3.new(4.5, 7.5, 4) }
		do
			local cf = CFrame.new(x, top + size.Y * s / 2, z) * CFrame.Angles(0, i * 0.8, 0.05 * (i % 2))
			crag("CairnStone", size * s * 1.15, cf, BANDS[i % #BANDS + 1])
			top += size.Y * s
		end
	end

	local at: { [string]: Vector2 } = {}
	for _, landmark in P.LANDMARKS do
		at[landmark.id] = landmark.at
	end
	local function toOasis(x: number, z: number): number
		return math.atan2(P.OASIS.X - x, P.OASIS.Y - z)
	end
	-- every rock of the plateau that layered() and beam() draw
	local function rocks()
		local g = at.GateStones
		pillar("GateStone", g.X, g.Y - 24, Vector3.new(10, 34, 9), 0.4, 0.06)
		pillar("GateStone", g.X + 8, g.Y + 26, Vector3.new(14, 22, 11), -0.7, -0.09)
		pillar("GateStone", g.X + 22, g.Y + 33, Vector3.new(7, 11, 8), 0.2)

		-- the arch spans the river bed: two legs on the banks and a slab across, lower at one end
		local a = at.LeaningArch
		local across = Vector3.new(0.55, 0, 0.83) -- square to that leg of the river bed
		slot("SandstoneArch", a.X, a.Y, math.atan2(-across.X, -across.Z))
		local mid = Vector3.new(a.X, ground(a.X, a.Y), a.Y)
		local one, two = mid + across * 34, mid - across * 34
		pillar("ArchLeg", one.X, one.Z, Vector3.new(16, 58, 16), 0.3, 0.1)
		pillar("ArchLeg", two.X, two.Z, Vector3.new(20, 46, 18), -0.2, -0.14)
		beam("ArchSpan", Vector3.new(13, 12, 84), CFrame.lookAt(mid, mid + across) + Vector3.new(0, 50, 0))

		local n = at.Needle
		slot("SandstoneNeedle", n.X, n.Y, 0)
		-- the mark seen from Ashford, far past the streaming radius
		local needle = holder :: Model
		needle.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		needle:AddTag("Skyline")
		local y = ground(n.X, n.Y)
		-- a needle with an eye that looks at the road from Ashford: two narrowing tiers, the eye's two sides, its point
		local toRoad = CFrame.new(n.X, y, n.Y)
			* CFrame.Angles(0, math.atan2(P.ROAD_FROM.X - n.X, P.ROAD_FROM.Y - n.Y), 0)
		layered("Needle", Vector3.new(34, 50, 32), toRoad * CFrame.new(0, 22, 0), 1)
		layered("Needle", Vector3.new(24, 44, 22), toRoad * CFrame.new(1, 65.7, 0) * CFrame.Angles(0, 0.5, 0.03), 2)
		layered("Needle", Vector3.new(27, 9, 17), toRoad * CFrame.new(1, 88, 0) * CFrame.Angles(0, 0, 0.04), 3)
		for _, side in { -1, 1 } do
			local leg = toRoad * CFrame.new(1 + side * 9, 107, 0) * CFrame.Angles(0, 0, side * 0.08)
			layered("Needle", Vector3.new(8, 36, 13), leg, 2 + side)
		end
		layered("Needle", Vector3.new(25, 15, 15), toRoad * CFrame.new(0, 129, 0) * CFrame.Angles(0, 0, -0.05), 1)
		layered("Needle", Vector3.new(14, 42, 11), toRoad * CFrame.new(-1, 152, 0) * CFrame.Angles(0, 0.3, 0.07), 4)

		-- a drum under the mesa top, so the far copy of the needle does not float. The top is level for 40 studs from its
		-- middle and falls away past that: a wider drum stands out of the slope as a slab
		local drum = box(
			"NeedleDrum",
			Vector3.new(60, 76, 76),
			CFrame.new(n.X, y - 31, n.Y) * CFrame.Angles(0, 0, math.pi / 2),
			Color3.fromRGB(180, 132, 78) -- the cliff's own
		)
		drum.Shape = Enum.PartType.Cylinder

		-- walls of rock that break the open ground at the mouth and the south pass and frame the way to the oasis: each
		-- stands beside the line of sight, its long side along it
		local function fin(x: number, z: number, height_: number)
			slot("SandstoneFin", x, z, toOasis(x, z))
			local yaw = toOasis(x, z)
			pillar("Fin", x, z, Vector3.new(12, height_, 46), yaw, 0.07)
			pillar("Fin", x + 8, z + 6, Vector3.new(9, height_ * 0.55, 26), yaw + 0.25, -0.1)
		end
		fin(2256, 214, 76)
		fin(2783, 343, 84)
		fin(2668, 280, 52)
		fin(2748, 466, 46) -- stands up out of the bare sand above the south pass
		-- one leg still stands, the span lies from its top to the ground
		local foot = Vector2.new(2338, 300)
		slot("SandstoneFallenArch", foot.X, foot.Y, toOasis(foot.X, foot.Y))
		local leg = pillar("ArchLeg", foot.X, foot.Y, Vector3.new(15, 48, 17), 0.5, -0.08)
		local upper = leg.Position + Vector3.new(0, 22, 0)
		local lower = Vector3.new(foot.X + 46, ground(foot.X + 46, foot.Y + 30) + 2, foot.Y + 30)
		beam("FallenSpan", Vector3.new(11, 10, (upper - lower).Magnitude), CFrame.lookAt((upper + lower) / 2, upper))
		holder = area
		for i, mark in MARKS do
			local kind, x, z, s = mark[1] :: string, mark[2] :: number, mark[3] :: number, mark[4] :: number
			if kind == "pillars" then
				pillar("BuriedPillar", x, z, Vector3.new(5, 17, 5) * s, 0.5, 0.14)
				pillar("BuriedPillar", x + 10, z + 7, Vector3.new(5, 9, 5) * s, -0.3, -0.22)
				local lie = CFrame.new(x - 4, ground(x - 4, z + 10) + 0.8, z + 10) * CFrame.Angles(0, 1.1, 0)
				beam("FallenPillar", Vector3.new(4, 4, 18) * s, lie)
			elseif kind == "hoodoo" then
				-- wind-cut: a narrow neck under a broad head
				local base = ground(x, z)
				layered("WindRock", Vector3.new(5, 14, 5) * s, CFrame.new(x, base + 7 * s - 1, z), i % #BANDS)
				local head = CFrame.new(x + 0.6, base + 17 * s - 1, z) * CFrame.Angles(0.06, i, 0.05)
				layered("WindRock", Vector3.new(11, 6, 9) * s, head, (i + 2) % #BANDS)
			end
		end
		-- a standing stone of the old road: the mark between the south pass and the oasis, which the ground hides there
		pillar("RoadMarker", 2806, 248, Vector3.new(6, 24, 5), 0.4, 0.05)
	end
	if inPlace then
		rocks()
		return `{count} parts of rock drawn, {taken} taken away`
	end

	-- the only things phones drop far away (Quality/FarCull): the dry shrubs, which mark the way from close up
	local shrubs = Instance.new("Folder")
	shrubs.Name, shrubs.Parent = "Shrubs", area
	shrubs:AddTag("FarCull")

	-- what stood here before goes to ServerStorage, never destroyed; only what jackon-jn owns (safe to run twice)
	local ServerStorage = game:GetService("ServerStorage")
	local archive = ServerStorage:FindFirstChild("PlateauArchive") or Instance.new("Folder")
	archive.Name, archive.Parent = "PlateauArchive", ServerStorage
	local tally: { [string]: number } = {}
	local function retire(what: string, instance: Instance)
		local owner: any, up: Instance? = nil, instance
		while up and owner == nil do
			owner, up = up:GetAttribute("Owner"), up.Parent
		end
		local key = `{what} ({owner or "no owner"})`
		tally[key] = (tally[key] or 0) + 1
		if owner == "jackon-jn" then
			instance.Parent = archive
		end
	end
	local map = workspace:FindFirstChild("Map")
	local world = map and map:FindFirstChild("OpenWorld")
	for _, name in { "FoliageClusters", "RoadsideProps" } do
		local root = world and world:FindFirstChild(name)
		for _, d in if root then root:GetDescendants() else {} do
			if d:IsA("Model") and d.Parent and d.Parent.Parent == root then
				local p = d:GetPivot().Position
				if P.weight(p.X, p.Z) > 0.5 then
					retire(name, d)
				end
			end
		end
	end
	-- the cliffs drop far out into the low-weight fringe too: retire whatever the ground left in the air there
	for _, name in { "FoliageClusters", "RoadsideProps", "KitDress" } do
		local root = world and world:FindFirstChild(name)
		for _, d in if root then root:GetDescendants() else {} do
			if d:IsA("Model") and d:IsDescendantOf(root :: Instance) and not d:FindFirstChildWhichIsA("Model") then
				local cf, size = d:GetBoundingBox()
				if P.weight(cf.X, cf.Z) > 0 and cf.Y - size.Y / 2 - ground(cf.X, cf.Z) > 8 then
					retire(name, d)
				end
			end
		end
	end
	-- the small places WorldPoi set on the old ground stand on the new one: each piece onto the lowest ground under it
	local pois = world and world:FindFirstChild("MicroPois")
	for _, poi in if pois and world:GetAttribute("Owner") == "jackon-jn" then pois:GetChildren() else {} do
		local where = poi:GetPivot().Position
		if P.weight(where.X, where.Z) > 0 then
			for _, m in poi:GetChildren() do
				if m:IsA("Model") then
					local cf, size = m:GetBoundingBox()
					local low = math.huge
					for _, o in
						{ Vector2.zero, Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) }
					do
						local corner = cf * Vector3.new(o.X * size.X * 0.45, 0, o.Y * size.Z * 0.45)
						low = math.min(low, ground(corner.X, corner.Z))
					end
					local off = low - (cf.Y - size.Y / 2)
					if math.abs(off) > 2 then
						m:PivotTo(m:GetPivot() + Vector3.new(0, off, 0))
					end
				end
			end
		end
	end
	for _, d in if world then world:GetDescendants() else {} do
		if d.Name:match("^Seal_cyber_") then
			retire("seal wall", d)
		elseif d.Name:match("^RiftSilhouette") then
			retire("rift", d)
		end
	end
	local tease = map and map:FindFirstChild("Week2_CyberInfiltration")
	if tease then
		retire("cyber tease and spire", tease)
	end
	-- the road from Ashford to the river bed, painted over the grass
	local from, to = P.ROAD_FROM, Vector2.new(P.WADI[1].X, P.WADI[1].Z)
	for s = 0, (to - from).Magnitude, 6 do
		local p = from:Lerp(to, s / (to - from).Magnitude)
		local y = ground(p.X, p.Y)
		local box3 = Region3.new(Vector3.new(p.X - 6, y - 8, p.Y - 6), Vector3.new(p.X + 6, y + 4, p.Y + 6))
		for _, material in { Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground } do
			workspace.Terrain:ReplaceMaterial(box3:ExpandToGrid(4), 4, material, Enum.Material.Sand)
		end
	end

	-- Gold sandstone in two custom terrain slots, so no beach or realm that uses Sand or Sandstone changes. Floor
	-- (Sand) and wall (Sandstone, Limestone) are repainted, and sand drifts against the foot of the walls. A painted
	-- voxel reads back as Grass, so a second run finds nothing left to paint.
	local terrain = workspace.Terrain
	local FLOOR_SLOT, CLIFF_SLOT = 23, 24
	terrain:SetMaterialSlot(FLOOR_SLOT, Enum.Material.Sand, "", Color3.fromRGB(216, 182, 112))
	terrain:SetMaterialSlot(CLIFF_SLOT, Enum.Material.Sandstone, "", Color3.fromRGB(180, 132, 78))
	-- the oasis: a green bank round the pool, dry grass where it ends, and a pale bed under its shallow edge
	-- 23, 24, 26, 27, 28 are the plateau's; 25 is the arrival hill's (VisualDirection.ARRIVAL_GRASS_SLOT).
	local BANK_SLOT: number, SHALLOW_SLOT = Kit.shared("VisualDirection").BANK_GRASS_SLOT, 26
	terrain:SetMaterialSlot(BANK_SLOT, Enum.Material.Grass, "", Kit.shared("VisualDirection").BANK_GRASS)
	terrain:SetMaterialSlot(SHALLOW_SLOT, Enum.Material.Sand, "", Color3.fromRGB(236, 224, 184))
	local DRY_SLOT = 28
	terrain:SetMaterialSlot(DRY_SLOT, Enum.Material.Sand, "", Color3.fromRGB(178, 160, 88))
	local H = (require :: any)(script.Parent.WorldHeight)(Kit)
	local cache: { [number]: number } = {}
	local function height(x: number, z: number): number
		local i, k = x // 8, z // 8
		local key = i * 100000 + k
		if not cache[key] then
			cache[key] = H.sample(i * 8, k * 8)
		end
		return cache[key]
	end
	-- studs of drift: 4 right under a wall, 2 a step further out, none on the river bed or by the pool
	local function drift(x: number, z: number, h: number): number
		if P.onBed(x, z) or P.pool(x, z) < 1.4 then
			return 0
		end
		for _, band in { { 8, 4 }, { 16, 2 } } do
			local d = band[1]
			if math.max(height(x + d, z), height(x - d, z), height(x, z + d), height(x, z - d)) - h >= 14 then
				return band[2]
			end
		end
		return 0
	end
	-- how far out (in P.pool) the green bank ends: uneven, so grass runs into the sand in tongues and islands
	local function bankEdge(x: number, z: number): number
		return 1.45 + 0.55 * math.noise(x / 13, z / 13, 6.1)
	end
	local painted, CHUNK = 0, 128
	for x0 = 1920, 3520 - CHUNK, CHUNK do
		for z0 = -1536, 1408 - CHUNK, CHUNK do
			local lo, hi, inside = math.huge, -math.huge, false
			for x = x0, x0 + CHUNK, 16 do
				for z = z0, z0 + CHUNK, 16 do
					local h = height(x, z)
					lo, hi = math.min(lo, h), math.max(hi, h)
					inside = inside or P.weight(x, z) > 0.5
				end
			end
			if not inside then
				continue
			end
			local region = Region3.new(Vector3.new(x0, lo - 40, z0), Vector3.new(x0 + CHUNK, hi + 16, z0 + CHUNK))
				:ExpandToGrid(4)
			local min = region.CFrame.Position - region.Size / 2
			local channels =
				terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidMaterialIndex", "SolidOccupancy" })
			local mats, ids, occ = channels.SolidMaterial, channels.SolidMaterialIndex, channels.SolidOccupancy
			local dirty = false
			for i = 1, #mats do
				for k = 1, #mats[1][1] do
					local x, z = min.X + (i - 0.5) * 4, min.Z + (k - 0.5) * 4
					if P.weight(x, z) <= 0.5 then
						continue
					end
					local top = 0
					for j = 1, #mats[1] do
						if occ[i][j][k] > 0 then
							top = j
							local m = mats[i][j][k]
							local paint = if m == Enum.Material.Sand or ids[i][j][k] == BANK_SLOT
								then FLOOR_SLOT
								elseif m == Enum.Material.Sandstone or m == Enum.Material.Limestone then CLIFF_SLOT
								else nil
							if paint == FLOOR_SLOT then
								local pool = P.pool(x, z)
								paint = if pool >= 1 and pool < bankEdge(x, z)
									then BANK_SLOT
									elseif pool >= 1 and pool < bankEdge(x, z) + 0.36 + 0.2 * math.noise(
										x / 9,
										z / 9,
										2.3
									) then DRY_SLOT
									elseif pool >= 0.7 and pool < 1 then SHALLOW_SLOT
									else paint
							end
							if paint then
								ids[i][j][k], dirty = paint, true
								painted += 1
							end
						end
					end
					local h = height(x, z)
					local add = if top > 0 then drift(x, z, h) else 0
					if add > 0 then
						for j = top, #mats[1] do
							-- 2: WorldTerrain's LIFT, so the drift starts where the floor's top is
							local fill = math.clamp((h + add - 2 - (min.Y + (j - 1) * 4)) / 4, 0, 1)
							if fill > occ[i][j][k] then
								occ[i][j][k], ids[i][j][k], dirty = fill, FLOOR_SLOT, true
							end
						end
					end
				end
			end
			if dirty then
				terrain:WriteVoxelChannels(region, 4, { SolidMaterialIndex = ids, SolidOccupancy = occ })
			end
			task.wait()
		end
	end

	rocks()

	-- between the arch and the oasis: a cairn on the way to the south pass and boulders beside the river bed
	local cairn = Instance.new("Model")
	cairn.Name, cairn.Parent = "Cairn", area
	holder = cairn
	cairnAt(2630, 420, 1)
	holder = area
	bouldered(2590, 224, Vector3.new(15, 13, 12), 0.5, 0.2, BANDS[2])
	bouldered(2603, 232, Vector3.new(9, 8, 10), -0.4, -0.15, BANDS[3])
	bouldered(2578, 236, Vector3.new(6, 5, 6), 1.1, 0, BANDS[5])

	-- a bare tree on the bank, seen from the arch and from the oasis
	local t = at.DeadTree
	slot("DeadTree", t.X, t.Y, 0)
	local bare = (kit:FindFirstChild("DeadTree_A") :: Model):Clone()
	bare:ScaleTo(bare:GetScale() * 1.1)
	bare:PivotTo(CFrame.new(t.X, ground(t.X, t.Y) - 1, t.Y) * CFrame.Angles(0, 0.3, 0.05))
	for _, p in bare:GetDescendants() do
		if p:IsA("BasePart") then
			p.Color, p.Material, p.MaterialVariant = Color3.fromRGB(142, 112, 88), Enum.Material.SmoothPlastic, ""
			count += 1
		end
	end
	bare.Parent = holder
	holder = area
	local o = P.OASIS
	local seal = CFrame.new(o.X + 66, ground(o.X + 66, o.Y - 12) + 5, o.Y - 12)
	box("SealStone", Vector3.new(6, 13, 4), seal, CARVED)
	-- its head broke off in one long slant, and a low spur leans on its foot
	wedge("SealCap", Vector3.new(4, 4.6, 6), seal * CFrame.new(0, 8.8, 0) * CFrame.Angles(0, -math.pi / 2, 0), CARVED)
	wedge(
		"SealCap",
		Vector3.new(3.2, 7, 2.6),
		seal * CFrame.new(4.3, -2.4, 0) * CFrame.Angles(0, -math.pi / 2, 0),
		BANDS[4]
	)
	for i = 0, 2 do
		local line = CFrame.new(o.X + 66, ground(o.X + 66, o.Y - 12) + 4 + i * 2.5, o.Y - 12)
		box("SealLine", Vector3.new(4.5 - i, 0.5, 4.3), line, BANDS[1])
	end
	-- date palms in two clumps and a single one, unlike heights: a trunk of square rings, each turned a little, that bends, seven drooping leaves
	local bark, leaf = Color3.fromRGB(128, 88, 52), Color3.fromRGB(104, 148, 84)
	for i, spot in P.PALMS do
		local x, z = o.X + spot[1], o.Y + spot[2]
		slot("DatePalm", x, z, i)
		local long = (math.min(spot[3], 30) + 2) / 5
		local joint = CFrame.new(x, ground(x, z) - 2, z) * CFrame.Angles(0, i * 1.7, 0)
		for k = 0, 4 do
			-- it leans out low down and straightens up under the crown
			joint *= CFrame.Angles(0, 0, if k < 3 then 0.13 else -0.1)
			local wide = 2.6 - k * 0.27
			local ring = joint * CFrame.new(0, long / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
			local color = if k % 2 == 0 then bark else Color3.fromRGB(150, 108, 68)
			box("PalmTrunk", Vector3.new(long + 0.5, wide, wide), ring * CFrame.Angles(k * 0.8, 0, 0), color)
			joint *= CFrame.new(0, long, 0)
		end
		for j = 1, 7 do
			local root = CFrame.new(joint.Position)
				* CFrame.Angles(0, j * 2 * math.pi / 7 + i, 0)
				* CFrame.Angles(0.35, 0, 0)
			local green = if j % 3 == 0 then Color3.fromRGB(134, 170, 92) else leaf
			box("PalmCrown", Vector3.new(2.4, 0.3, 5.2), root * CFrame.new(0, 0, -2.5), green)
			-- the hanging tip: two wedges laid flat, mirrored into a point
			local out = root * CFrame.new(0, 0, -5) * CFrame.Angles(-0.95, 0, 0)
			for _, side in { -1, 1 } do
				local cf = out * CFrame.new(side * 0.6, 0, -3) * CFrame.Angles(0, 0, -side * math.pi / 2)
				wedge("PalmCrown", Vector3.new(0.3, 1.2, 6), cf, green)
			end
		end
	end
	local glow = Kit.shared("GlowConfig").NIGHT_LAMP
	for i, spot in { { 74, 14 }, { 62, 38 }, { -14, 78 } } do
		local x, z = o.X + spot[1], o.Y + spot[2]
		slot("ClothShade", x, z, i * 1.3)
		local roof = ground(x, z) + 9 + i
		-- four lengths of cloth that sag in the middle, every second one pale
		local w, cloth = 18 - i * 2, CFrame.new(x, roof, z) * CFrame.Angles(0.12, i * 1.3, 0.05)
		for k = 0, 3 do
			local outer = k == 0 or k == 3
			local lie = CFrame.new((k - 1.5) * w / 4, if outer then 0 else -0.6, 0)
				* CFrame.Angles(0, 0, if k == 0 then -0.18 elseif k == 3 then 0.18 else 0)
			local color = if k % 2 == 0 then Color3.fromRGB(196, 170, 130) else Color3.fromRGB(226, 206, 168)
			box("Shade", Vector3.new(w / 4, 0.3, 13), cloth * lie, color)
		end
		stand("ShadePost", x - 6, z, Vector3.new(0.8, 12, 0.8), 0)
		local post = stand("ShadePost", x + 6, z + 3, Vector3.new(0.8, 12, 0.8), 0)
		-- a lamp on the stall's post: dim cloth by day, glows at night (client Ambience, tag NightGlow)
		local lamp = box("StallLamp", Vector3.new(1.4, 1.8, 1.4), post.CFrame * CFrame.new(0, 6.9, 0), BANDS[1])
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = glow, 1.4, 22, false
		light.Parent = lamp
		Kit.tag(lamp, "NightGlow", { GlowColor = glow })
	end

	-- reed clumps on the green bank: how far round, how tall
	for _, clump in
		{ { 0.2, 5 }, { 0.5, 3.5 }, { 1.4, 6 }, { 2.2, 4 }, { 2.4, 5.5 }, { 3.5, 4.5 }, { 4.3, 6.5 }, { 5.4, 4 } }
	do
		local dir = Vector2.new(math.cos(clump[1]), math.sin(clump[1]))
		local d = 20
		while P.pool(o.X + dir.X * d, o.Y + dir.Y * d) < 1.12 do
			d += 2
		end
		for i = -2, 2 do
			local x, z = o.X + dir.X * (d + i * 0.7), o.Y + dir.Y * (d + i * 0.7) + i * 1.1
			local tall = clump[2] + 3 - math.abs(i) * 0.9
			local reed = stand("Reed", x, z, Vector3.new(0.4, tall, 0.7), i * 1.3, i * 0.16)
			reed.Color = if i % 2 == 0 then Color3.fromRGB(118, 150, 60) else Color3.fromRGB(164, 172, 84)
			reed.CanCollide, reed.CastShadow = false, false
		end
	end

	-- the bank's edge: dry tufts in threes and small stones, thrown wide over the line where green meets sand
	local rng = Random.new(29)
	local function edge(angle: number): CFrame
		local dir = Vector2.new(math.cos(angle), math.sin(angle))
		local d = 20
		while P.pool(o.X + dir.X * d, o.Y + dir.Y * d) < bankEdge(o.X + dir.X * d, o.Y + dir.Y * d) do
			d += 2
		end
		d += rng:NextNumber(-8, 10)
		while P.pool(o.X + dir.X * d, o.Y + dir.Y * d) < 1.08 do -- not in the water
			d += 1
		end
		local x, z = o.X + dir.X * d, o.Y + dir.Y * d
		return CFrame.new(x, ground(x, z) - 0.2, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	end
	holder = shrubs -- phones drop them far away with the dry shrubs
	for _, angle in { 0.05, 0.95, 1.9, 2.75, 3.3, 3.9, 4.85, 5.7 } do
		for _ = 1, 3 do
			local tuft = plants.GoldenTallGrass:Clone()
			tuft:ScaleTo(tuft:GetScale() * rng:NextNumber(2.6, 4.8) / tuft:GetExtentsSize().Y)
			tuft:PivotTo(edge(angle + rng:NextNumber(-0.09, 0.09)))
			for _, p in tuft:GetDescendants() do
				if p:IsA("BasePart") then
					p.Color, p.CanCollide, p.CastShadow = Color3.fromRGB(146, 150, 76), false, false
					count += 1
				end
			end
			tuft.Parent = shrubs
		end
		local tall = rng:NextNumber(0.9, 2.2)
		local size = Vector3.new(1.7, 1, 1.3) * tall
		crag("Boulder", size, edge(angle + 0.15) * CFrame.new(0, tall * 0.4, 0), Color3.fromRGB(184, 150, 108))
	end
	holder = area

	local olive, dry, rock = Color3.fromRGB(122, 112, 66), Color3.fromRGB(152, 138, 82), BANDS[3]
	for i, mark in MARKS do
		local kind, x, z, s = mark[1] :: string, mark[2] :: number, mark[3] :: number, mark[4] :: number
		if kind == "shrub" then
			holder = shrubs
			for j = 0, 1 do
				local size = Vector3.new((5.5 - j) * s, (4 - j) * s, 4.6 * s)
				local cf = CFrame.new(x + j * 2.5, ground(x + j, z - j) + size.Y * 0.3, z - j * 2)
				crag("Shrub", size, cf * CFrame.Angles(0, i + j * 1.7, 0), if j == 0 then olive else dry, fern)
			end
			holder = area
		elseif kind == "boulder" then
			bouldered(x, z, Vector3.new(8, 7, 6.5) * s, i, 0.18, BANDS[i % #BANDS + 1])
			bouldered(x + 5 * s, z + 3 * s, Vector3.new(4, 4.5, 4.5) * s, i * 2, -0.2, rock)
		elseif kind == "rib" then
			local yaw = toOasis(x, z)
			for j = 0, 2 do
				local back = (j - 1) * 7 * s
				local size = Vector3.new(2.5, 13 - j * 3, 5) * s
				stand("Rib", x + back * math.sin(yaw), z + back * math.cos(yaw), size, yaw, 0.12).Color = rock
			end
		elseif kind == "skeleton" then
			-- a great beast's ribs arching over a half-buried spine, along the road
			local bone = Color3.fromRGB(230, 214, 176)
			local spine = CFrame.new(x, ground(x, z), z) * CFrame.Angles(0, math.atan2(-0.83, -0.55), 0)
			box("Spine", Vector3.new(2, 1.6, 34), spine * CFrame.new(0, 0.4, 0), bone)
			for j = -2, 2 do
				local tall = 8 - math.abs(j) * 1.2
				for _, side in { -1, 1 } do
					local low = spine * CFrame.new(side * 6, tall / 2 - 1, j * 6.5) * CFrame.Angles(0, 0, side * -0.2)
					box("GiantRib", Vector3.new(1.4, tall, 1.6), low, bone)
					local tip = low * CFrame.new(0, tall / 2, 0) * CFrame.Angles(0, 0, side * 0.9)
					box("GiantRib", Vector3.new(1.1, tall * 0.7, 1.3), tip * CFrame.new(0, tall * 0.35, 0), bone)
				end
			end
			box("Skull", Vector3.new(6, 5, 6), spine * CFrame.new(0, 1.5, -21), bone)
			wedge("Skull", Vector3.new(4, 3, 6), spine * CFrame.new(0, 1, -27), bone)
		elseif kind == "cairn" then
			cairnAt(x, z, s)
		elseif kind == "road" then
			stand("RoadStone", x, z, Vector3.new(5 * s, 4.5, 3.5 * s), i * 0.6, 0.06).Color =
				Color3.fromRGB(196, 164, 120)
		end
	end

	local ruin = Instance.new("Model")
	ruin.Name, ruin.Parent = "Cistern", area
	holder = ruin
	local c = at.BrokenCistern
	for i, tall in { 9, 7, 10, 3, 2, 8 } do
		local angle = i * math.pi / 4
		stand("Cistern", c.X + 16 * math.cos(angle), c.Y + 16 * math.sin(angle), Vector3.new(4, tall, 13), -angle)
	end
	holder = area
	local salt = at.SaltPan
	stand("SaltPan", salt.X, salt.Y, Vector3.new(64, 3, 46), 0.5).Color = Color3.fromRGB(235, 232, 225)
	local east = at.EastLookout
	-- aside, so the view east over the sea stays open
	local beside = Vector2.new(east.X + 6, east.Y + 22)
	local side = CFrame.new(beside.X, ground(beside.X, beside.Y), beside.Y)
	crag(
		"LookoutStone",
		Vector3.new(9, 15, 8),
		side * CFrame.new(0, 5, 0) * CFrame.Angles(0, 0.7, 0.08),
		BANDS[3],
		boulder
	)
	crag(
		"LookoutStone",
		Vector3.new(6, 9, 7),
		side * CFrame.new(3, 2, -3) * CFrame.Angles(0.1, 2.4, -0.1),
		BANDS[4],
		boulder
	)
	-- "stand here": a low stone drum out of the sloping sand, level with the ground just behind it, kerb to the sea
	local top = ground(east.X - 5, east.Y)
	local disc = CFrame.new(east.X, top - 3, east.Y) * CFrame.Angles(0, 0, math.pi / 2)
	-- three rings of paving in unlike tones, each a finger higher than the one round it
	for i, ring in
		{ { wide = 18, color = BANDS[3] }, { wide = 14.5, color = CARVED }, { wide = 13.5, color = BANDS[1] } }
	do
		local size = Vector3.new(6, ring.wide, ring.wide)
		box("LookoutPaving", size, disc * CFrame.new(0.1 * (i - 1), 0, 0), ring.color).Shape = Enum.PartType.Cylinder
	end
	for i = -2, 2 do
		local turn = CFrame.new(east.X, top, east.Y) * CFrame.Angles(0, i * 0.34, 0)
		box("LookoutLip", Vector3.new(2, 1.3 + 0.35 * (i % 2), 3.1), turn * CFrame.new(8, 0.7, 0), BANDS[2 + i % 2])
	end
	-- what the lookout looks at: sea stacks. Each is rocks standing in one another, wide at the foot, with a broken
	-- double top. A rock: {bottom, height as shares of the stack; width, dx, dz as shares of its width; band}
	local ROCKS = {
		{ 0, 0.3, 1.5, 0, 0, 4 },
		{ 0.05, 0.45, 1, 0.1, -0.05, 3 },
		{ 0.3, 0.4, 0.72, -0.05, 0.05, 2 },
		{ 0.55, 0.35, 0.6, 0.08, 0, 3 },
		{ 0.7, 0.3, 0.34, -0.14, 0.08, 5 },
		{ 0.72, 0.2, 0.3, 0.2, -0.1, 2 },
	}
	for i, spot in P.SEA_STACKS do
		slot("SeaStack", spot.at.X, spot.at.Y, i * 1.9)
		local stack = holder :: Model
		-- the lookout looks at these: a low-memory phone must not drop them
		stack.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local base = ground(spot.at.X, spot.at.Y) - 6
		local high, width = top + 5 + spot.over - base, spot.width
		local turns = Random.new(40 + i)
		for _, r in ROCKS do
			local size = Vector3.new(r[3], 0, r[3] * turns:NextNumber(0.75, 0.95)) * width
				+ Vector3.yAxis * high * r[2] * 1.15
			local rockAt =
				Vector3.new(spot.at.X + width * r[4], base + high * (r[1] + r[2] / 2), spot.at.Y + width * r[5])
			local lean =
				CFrame.Angles(turns:NextNumber(-0.08, 0.08), turns:NextNumber(0, 6.28), turns:NextNumber(-0.08, 0.08))
			crag("SeaStack", size, CFrame.new(rockAt) * lean, BANDS[r[6]], boulder)
		end
		holder = area
	end
	-- the crowns east of it stood above the eye: take out the tall ones in the view so the sea and crags show
	local foliage = workspace.Map:FindFirstChild("OpenWorld")
	foliage = foliage and foliage:FindFirstChild("FoliageClusters")
	for _, cluster in if foliage then foliage:GetChildren() else {} do
		for _, plant in cluster:GetChildren() do
			if plant:IsA("Model") then
				local cf, size = plant:GetBoundingBox()
				local ahead, aside = cf.X - east.X, math.abs(cf.Z - east.Y)
				if ahead > 0 and ahead < 160 and aside < 20 + ahead * 0.5 and cf.Y + size.Y / 2 > top - 24 then
					retire("crown in the lookout view", plant)
				end
			end
		end
	end
	-- the plateau's shore is sand all the way down into the shallows: whatever else was painted read as a brown gap
	local sea = Kit.shared("WorldLayout").SEA_Y
	for z0 = -1536, 1344, 64 do
		if P.weight(3250, z0 + 32) > 0.5 then
			local shore = Region3.new(Vector3.new(3440, sea - 24, z0), Vector3.new(3920, sea + 12, z0 + 64))
			for _, material in
				{
					Enum.Material.Mud,
					Enum.Material.Ground,
					Enum.Material.Grass,
					Enum.Material.LeafyGrass,
					Enum.Material.Rock,
				}
			do
				terrain:ReplaceMaterial(shore:ExpandToGrid(4), 4, material, Enum.Material.Sand)
			end
			task.wait()
		end
	end
	-- working chests (SeaTreasure) and the page on the cistern (Readables)
	for _, chest in P.CHESTS do
		local model = Instance.new("Model")
		model.Name = chest.id
		model.Parent = area
		holder = model
		local base = CFrame.new(chest.at.X, ground(chest.at.X, chest.at.Y), chest.at.Y)
		local wood, iron = Color3.fromRGB(130, 95, 60), Color3.fromRGB(74, 62, 58)
		local body = box("Body", Vector3.new(4, 2.4, 2.6), base * CFrame.new(0, 1.2, 0), wood)
		-- a barrel lid: a round lying half in the body, hinged on its back edge
		local lid = box("Lid", Vector3.new(4.2, 2.6, 2.6), base * CFrame.new(0, 2.4, 0), Color3.fromRGB(150, 110, 70))
		lid.Shape = Enum.PartType.Cylinder
		lid:SetAttribute("Hinge", Vector3.new(0, 0, 1.3))
		for _, trim in
			{
				{ Vector3.new(4.4, 0.5, 3), Vector3.new(0, 0.25, 0) },
				{ Vector3.new(0.5, 2.3, 2.8), Vector3.new(-1.5, 1.2, 0) },
				{ Vector3.new(0.5, 2.3, 2.8), Vector3.new(1.5, 1.2, 0) },
				{ Vector3.new(0.9, 1.1, 0.3), Vector3.new(0, 1.8, -1.4) },
			}
		do
			local band = box("Trim", trim[1], base * CFrame.new(trim[2]), iron)
			band.CanCollide, band.CastShadow = false, false
		end
		model.PrimaryPart = body
		local prompt = Instance.new("ProximityPrompt")
		prompt.KeyboardKeyCode = Enum.KeyCode.T
		prompt.ActionText = "Open"
		prompt.ObjectText = "Chest"
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
		Kit.tag(model, "SeaChest", { ChestId = chest.id })
	end
	holder = area
	local rim = stand("CisternRim", c.X - 19, c.Y, Vector3.new(3, 5, 6), 0)
	Kit.tag(rim, "Readable", { Page = "PlateauCistern" })
	local mark = stand("GateMark", at.GateStones.X + 6, at.GateStones.Y + 7, Vector3.new(3, 6, 2), 0.9)
	Kit.tag(mark, "Readable", { Page = "PlateauGate" })

	local gone = {}
	for key, times in tally do
		table.insert(gone, `{key} x{times}`)
	end
	table.sort(gone)

	return `{count} parts; retired (only jackon-jn's went to ServerStorage.PlateauArchive): {table.concat(gone, ", ")}`
end
