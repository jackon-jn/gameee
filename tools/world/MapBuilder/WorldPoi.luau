--!strict
-- Micro points of interest and kingdom hero props for the overworld (Edit mode only), built from kit meshes only
-- (GameeeKit, ServerStorage.WorldKit). Every item is snapped to the terrain by raycasts at its footprint corners and
-- sunk to the lowest one; a site is dropped when anything solid but foliage stands in it (foliage under a site is
-- removed, so a POI is a small clearing). Ground cover per realm tints the stone pieces.
--   WorldPoi "clear"     -- empties MicroPois and WkProps
--   WorldPoi "wk"        -- Wk hero props: angels along the Solarian causeway, astrolabes, dragon ribs, lava viaduct
--                           break, Noctis graveyards, Dawn arches over road crossings
--   WorldPoi "pois"      -- MicroPoi models along every road and on a lattice over the wilds
--   WorldPoi "sight" [1] -- road sightline report (3 landmarks, POIs, Wk props or village buildings within 200 studs, unblocked by
--                           terrain, every 150 studs of every road); with 1 it adds POIs next to the failing samples
--   WorldPoi "tree"      -- golden falling leaves in the World Tree crown
local SS = game:GetService("ServerStorage")
local V2, V3 = Vector2.new, Vector3.new

local STONE: { [string]: boolean } = {
	Wall_Ruin_A = true,
	Statue_A = true,
	Column_Fallen_A = true,
	Pillar_Broken_A = true,
	Rubble_A = true,
	Plinth_A = true,
	GazeboColumn_A = true,
	Balustrade_A = true,
	Arch_Ruin_A = true,
	RuneStone_A = true,
	GlyphStone_A = true,
	Fountain_A = true,
}
local TINT: { [string]: Color3 } = {
	solarian = Color3.fromRGB(238, 234, 224),
	draconic = Color3.fromRGB(78, 68, 66),
	noctis = Color3.fromRGB(132, 128, 152),
}
-- Kit roofs are blue slate; the dark realms get their own (QA gate 2026-12-16: blue roofs read wrong in Draconic).
local ROOF: { [string]: Color3 } = {
	draconic = Color3.fromRGB(112, 48, 34),
	noctis = Color3.fromRGB(72, 62, 94),
}
local KINGDOM: { [string]: string } =
	{ meadows = "Dawn", solarian = "Solarian", sylvana = "Sylvana", noctis = "Noctis", draconic = "Draconic" }
local COLD = { "Fire", "Smoke", "ParticleEmitter", "PointLight", "SpotLight", "SurfaceLight", "Sparkles" }

type Item = { n: string, x: number, z: number, yaw: number, s: number }
local function it(n: string, x: number, z: number, yaw: number?, s: number?): Item
	return { n = n, x = x, z = z, yaw = yaw or 0, s = s or 1 }
end
local function ring(items: { Item }, n: string, count: number, r: number, rng: Random, s0: number, s1: number)
	local a0 = rng:NextNumber(0, 6.28)
	for i = 1, count do
		local a = a0 + i * math.pi * 2 / count
		table.insert(items, it(n, math.cos(a) * r, math.sin(a) * r, -a, rng:NextNumber(s0, s1)))
	end
end

-- Site recipes in the site's frame (x right, z back, yaw about Y).
local KINDS: { [string]: (rng: Random) -> { Item } } = {
	watchtowerStump = function(rng)
		return {
			it("ArcherPerch_A", 0, 0, rng:NextNumber(0, 6.28), 1.1),
			it("Rubble_A", 9, 5, rng:NextNumber(0, 6.28)),
			it("Rubble_A", -8, 7, rng:NextNumber(0, 6.28), 0.8),
			it("Boulder_C", 12, -13, rng:NextNumber(0, 6.28), 1.2), -- clear of the perch base at any yaw
		}
	end,
	waysideShrine = function(rng)
		return {
			it("TreeShrine_A", 0, 0, 0, 1.6),
			it("Brazier_A", 10, 5, 0, 1.2), -- outside the 12-stud shrine base
			it("Plinth_A", -10, 4, 0, 1.2),
			it("Flowers_A", -4, 8, rng:NextNumber(0, 6.28), 1.6),
			it("Flowers_A", 4, 9, rng:NextNumber(0, 6.28), 1.4),
		}
	end,
	abandonedCamp = function(rng)
		return {
			it("Tent_A", 0, 0, 0.3, 1.1),
			it("Campfire_A", 15, 3, 0, 1.2),
			it("LogSeat_A", 12, -4, 0.2),
			it("LogSeat_A", 18, 5, 1.7),
			it("Crates_A", -9, 10, rng:NextNumber(0, 6.28)),
			it("Bones_A", 9, 12, rng:NextNumber(0, 6.28), 1.5),
		}
	end,
	brokenCart = function(rng)
		return {
			it("Cart_A", 0, 0, rng:NextNumber(-0.4, 0.4), 1.2),
			it("Barrels_A", 13, 3, rng:NextNumber(0, 6.28)), -- clear of the cart at any of its yaws
			it("Crates_A", -11, -9, rng:NextNumber(0, 6.28)),
			it("HayBale_A", 4, 15, rng:NextNumber(0, 6.28), 1.2),
			it("Bones_A", -6, 8, rng:NextNumber(0, 6.28), 1.4),
		}
	end,
	standingStones = function(rng)
		local items = { it("GlyphStone_A", 0, 0, 0, 1.4) }
		ring(items, "RuneStone_A", 6, 16, rng, 1.2, 1.6) -- 17-stud spacing: stones up to 12.3 wide never touch
		return items
	end,
	collapsedWall = function(rng)
		return {
			it("Wall_Ruin_A", 0, 0, 0, 1.2),
			it("Wall_Ruin_A", 14, -9, math.pi / 2, 1.1),
			it("Rubble_A", 9, 4, rng:NextNumber(0, 6.28), 1.2),
			it("Rubble_A", -9, 5, rng:NextNumber(0, 6.28)),
			it("Pillar_Broken_A", 5, -14, 0, 1.2),
		}
	end,
	overgrownStatue = function(rng)
		return {
			it("Statue_A", 0, 0, rng:NextNumber(0, 6.28), 1.5),
			it("Bush_B", 5, 4, 0, 1.3),
			it("Bush_C", -5, 5, 0, 1.2),
			it("Flowers_A", 2, -6, 0, 1.5),
			it("Rubble_A", -6, -4, 1, 0.8),
		}
	end,
	graveyard = function(rng)
		local items = { it("DeadTree_A", 0, 15, 0, 1.2) }
		for i = 0, 4 do -- 8 apart and staggered: 7.8-wide stones never touch
			table.insert(items, it("GlyphStone_A", -16 + i * 8, -2 + (i % 2) * 6, rng:NextNumber(-0.3, 0.3), 1.1))
		end
		table.insert(items, it("Fence_A", -9, -9, 0, 1.3))
		table.insert(items, it("Fence_A", 5, -9, 0, 1.3))
		table.insert(items, it("Bones_A", 6, 8, 0.4, 1.5))
		table.insert(items, it("Pillar_Broken_A", -24, 4, 0, 1))
		return items
	end,
	obsidianSpikeRing = function(rng)
		local items = { it("EmberVent_A", 0, 0, 0, 1.6) }
		ring(items, "RockSpire_A", 5, 20, rng, 1, 1.2) -- spires reach 19.7 wide; 25 apart
		return items
	end,
	colonnade = function(rng)
		local items = {}
		for i = 0, 3 do
			table.insert(items, it("GazeboColumn_A", -12 + i * 8, 0, 0, 1.2))
		end
		table.insert(items, it("Balustrade_A", -8, 7, 0, 1.3))
		table.insert(items, it("Balustrade_A", 8, 7, 0, 1.3))
		table.insert(items, it("Column_Fallen_A", 4, -9, rng:NextNumber(-0.3, 0.3), 1.2))
		table.insert(items, it("Plinth_A", -14, -8, 0, 1.4))
		return items
	end,
	fairyRing = function(rng)
		local items = { it("Stump_A", 0, 0, 0, 1) }
		ring(items, "Mushrooms_A", 9, 8, rng, 1.2, 1.6)
		ring(items, "Flowers_Glow", 4, 4.5, rng, 1.5, 2)
		return items
	end,
	ruinedArch = function(rng)
		return {
			it("Arch_Ruin_A", 0, 0, 0, 1.3),
			it("Rubble_A", 8, 8, rng:NextNumber(0, 6.28), 1.2),
			it("Bush_C", -9, 7, 0, 1.3),
			it("Column_Fallen_A", -4, 14, 0.3, 1),
		}
	end,
	wellAndSign = function(rng)
		return {
			it("Well_A", 0, 0, rng:NextNumber(0, 6.28), 1.3),
			it("Signpost_A", 9, 3, 0.3, 1.2),
			it("Bench_A", -12, 5, 0.2, 1.2),
			it("Trough_A", 4, -8, 1.5, 1.3),
		}
	end,
	hayBales = function(rng)
		return {
			it("HayBale_A", 0, 0, rng:NextNumber(0, 6.28), 1.3),
			it("HayBale_A", 6, 3, rng:NextNumber(0, 6.28), 1.3),
			it("HayBale_A", 3, -6, rng:NextNumber(0, 6.28), 1.3),
			it("Fence_A", -8, 6, 0, 1.3),
			it("Fence_A", -8, -3, math.pi / 2, 1.3),
			it("Barrels_A", 11, -5, 0, 1.1),
		}
	end,
	fallenGiantLog = function(rng)
		return {
			it("FallenLog_A", 0, 0, rng:NextNumber(0, 6.28), 2),
			it("Stump_A", 12, 4, 0, 1.3),
			it("Mushrooms_A", -6, 5, 0, 1.6),
			it("Mushrooms_A", 7, -6, 0, 1.4),
			it("Bush_B", -9, -3, 0, 1.2),
		}
	end,
	boneField = function(rng)
		local items = { it("DeadTree_A", 0, 0, 0, 1.3), it("Rubble_A", 9, 5, 0, 1) }
		for _ = 1, 5 do
			table.insert(
				items,
				it("Bones_A", rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(0, 6.28), 1.8)
			)
		end
		return items
	end,
	ritualCircle = function(rng)
		local items = { it("RuneRing_A", 0, 0, 0, 0.8) }
		ring(items, "GlyphStone_A", 4, 17, rng, 1.2, 1.5)
		table.insert(items, it("Brazier_A", 0, 0, 0, 1.3))
		return items
	end,
	emberVentField = function(rng)
		local items = {}
		for q = 0, 3 do -- one vent per quadrant: 13-wide vents at least 14 apart
			local x, z = if q % 2 == 0 then -9 else 9, if q < 2 then -9 else 9
			table.insert(
				items,
				it("EmberVent_A", x + rng:NextNumber(-2, 2), z + rng:NextNumber(-2, 2), rng:NextNumber(0, 6.28), 1.6)
			)
		end
		table.insert(items, it("RockSpire_A", 0, 30, 0, 1.2))
		table.insert(items, it("Boulder_D", -30, -4, 0, 1.3))
		return items
	end,
	pilgrimRest = function(rng)
		return {
			it("Bench_A", 0, 0, 0, 1.3),
			it("Bench_A", 9, 5, 1.2, 1.3),
			it("LampPost_A", -8, -4, 0, 1.2),
			it("Fountain_A", -4, 12, 0, 1.1),
			it("Banner_A", 8, -7, rng:NextNumber(-0.3, 0.3), 1.2),
		}
	end,
}

-- Weighted kinds per realm (repeat a name to weigh it).
local BY_REALM: { [string]: { string } } = {
	meadows = {
		"ruinedArch",
		"wellAndSign",
		"brokenCart",
		"abandonedCamp",
		"standingStones",
		"overgrownStatue",
		"waysideShrine",
		"watchtowerStump",
		"hayBales",
		"collapsedWall",
		"watchtowerStump",
	},
	solarian = {
		"colonnade",
		"colonnade",
		"colonnade",
		"pilgrimRest",
		"waysideShrine",
		"overgrownStatue",
		"standingStones",
		"collapsedWall",
		"watchtowerStump",
		"brokenCart",
	},
	sylvana = {
		"fairyRing",
		"fairyRing",
		"fairyRing",
		"fallenGiantLog",
		"overgrownStatue",
		"waysideShrine",
		"abandonedCamp",
		"standingStones",
		"brokenCart",
		"collapsedWall",
		"watchtowerStump",
	},
	noctis = {
		"graveyard",
		"graveyard",
		"graveyard",
		"ritualCircle",
		"boneField",
		"watchtowerStump",
		"watchtowerStump",
		"brokenCart",
		"abandonedCamp",
		"collapsedWall",
		"standingStones",
	},
	draconic = {
		"obsidianSpikeRing",
		"obsidianSpikeRing",
		"emberVentField",
		"watchtowerStump",
		"watchtowerStump",
		"brokenCart",
		"abandonedCamp",
		"collapsedWall",
		"standingStones",
	},
}
local TALL: { [string]: { string } } = {
	meadows = { "watchtowerStump", "standingStones", "overgrownStatue" },
	solarian = { "colonnade", "watchtowerStump", "overgrownStatue" },
	sylvana = { "watchtowerStump", "overgrownStatue", "fairyRing" },
	noctis = { "graveyard", "watchtowerStump", "boneField" },
	draconic = { "obsidianSpikeRing", "watchtowerStump" },
}

local GRAVE: { { n: string, x: number, z: number } } = {
	{ n = "WkGravestones", x = -18, z = 0 },
	{ n = "WkGravestones", x = 18, z = 0 },
	{ n = "WkGothicFence", x = -18, z = -16 },
	{ n = "WkGothicFence", x = 18, z = -16 },
	{ n = "WkGothicFence", x = -18, z = 16 },
	{ n = "WkGothicFence", x = 18, z = 16 },
}
local DAWN_ARCH: { { road: number, at: number } } =
	{ { road = 4, at = 0.32 }, { road = 5, at = 0.45 }, { road = 2, at = 0.18 } }
local SPREAD = 2.5
local function pick(list: { string }, rng: Random): string
	return list[rng:NextInteger(1, #list)]
end

-- yaw whose front (-Z) points from (x, z) toward `to`
local function yawToward(x: number, z: number, to: Vector2): number
	return math.atan2(-(to.X - x), -(to.Y - z))
end

return function(Kit: any, mode: string, flag: number?): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local HL = Kit.shared("HubLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local poiRoot = Kit.folder(area, "MicroPois")
	local wkRoot = Kit.folder(area, "WkProps")
	if mode == "clear" then
		Kit.clear(poiRoot)
		Kit.clear(wkRoot)
		return "cleared"
	end

	local gameeeKit, wkKit = SS:WaitForChild("GameeeKit"), SS:WaitForChild("WorldKit")
	local foliage = area:WaitForChild("FoliageClusters")
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Include
	rayParams.FilterDescendantsInstances = { workspace.Terrain }
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { workspace.Terrain }

	-- terrain height under (x, z); nil over water or where the ray misses
	local function ground(x: number, z: number): number?
		local est = (H.sample(x, z))
		local hit = workspace:Raycast(V3(x, est + 120, z), V3(0, -300, 0), rayParams)
		if not hit or hit.Material == Enum.Material.Water then
			return nil
		end
		return hit.Position.Y
	end

	local function inHub(x: number, z: number): boolean
		return math.max(math.abs(x), math.abs(z)) < HL.HALF + 20
	end

	local function clone(name: string, scale: number, tint: Color3?, cold: boolean, roof: Color3?): Model
		local src = gameeeKit:FindFirstChild(name) or wkKit:FindFirstChild(name)
		assert(src and src:IsA("Model"), `WorldPoi: no kit model {name}`)
		local m = src:Clone()
		m:ScaleTo(scale)
		for _, d in m:GetDescendants() do
			if cold and table.find(COLD, d.ClassName) then
				d:Destroy()
			elseif tint and d:IsA("BasePart") then
				d.Color = tint
			elseif roof and d.Name == "Roof" and d:IsA("BasePart") then
				d.Color = roof
			end
		end
		return m
	end

	local BODY = { V2(0, 0), V2(0.45, 0.45), V2(-0.45, 0.45), V2(0.45, -0.45), V2(-0.45, -0.45) }
	local ENDS = { V2(-0.45, -0.4), V2(-0.45, 0.4), V2(0.45, -0.4), V2(0.45, 0.4) }

	-- Turns `m` to yaw, puts its pivot over (x, z) and drops its bottom onto the lowest of the sampled footprint
	-- points. False when a sample is wet, on a road (unless onRoad) or the ground varies more than maxSpread.
	local function snap(
		m: Model,
		x: number,
		z: number,
		yaw: number,
		maxSpread: number,
		samples: { Vector2 },
		onRoad: boolean?
	): boolean
		m:PivotTo(CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0))
		local cf, size = m:GetBoundingBox()
		local lo, hi = math.huge, -math.huge
		for _, o in samples do
			local p = cf * V3(o.X * size.X, 0, o.Y * size.Z)
			local y = ground(p.X, p.Z)
			if not y then
				return false
			end
			if not onRoad then
				local _, _, _, surf = H.sample(p.X, p.Z)
				if surf == H.S_ROAD then
					return false
				end
			end
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
		if hi - lo > maxSpread then
			return false
		end
		m:PivotTo(m:GetPivot() + V3(0, lo - (cf.Y - size.Y / 2), 0))
		return true
	end

	-- The foliage item (cell child or kit tree) a part belongs to, nil for anything else.
	local function foliageItem(p: Instance): Instance?
		local a: Instance? = p
		while a and a.Parent and a.Parent ~= workspace do
			local par = a.Parent :: Instance
			if
				(par.Name:match("^Cluster_") and par.Parent == foliage)
				or (par.Name:match("^Row%d+$") and par.Parent and par.Parent.Name == "Trees")
			then
				return a
			end
			a = par
		end
		return nil
	end

	-- Solid things in the model's box: hard = anything but foliage (and `ignore`), soft = foliage items to remove.
	local function conflicts(m: Model, ignore: Instance?): (boolean, { Instance })
		local cf, size = m:GetBoundingBox()
		local soft: { [Instance]: boolean } = {}
		local hard = false
		for _, p in workspace:GetPartBoundsInBox(cf + V3(0, 14, 0), size + V3(6, 28, 6), overlap) do
			if
				(p.Transparency >= 1 and not p.CanCollide)
				or p:IsDescendantOf(m)
				or (ignore and p:IsDescendantOf(ignore))
			then
				continue
			end
			local item = foliageItem(p)
			if item then
				soft[item] = true
			else
				hard = true
			end
		end
		local out = {}
		for k in soft do
			table.insert(out, k)
		end
		return hard, out
	end

	local function finish(m: Model, parent: Instance, soft: { Instance })
		for _, s in soft do
			s:Destroy()
		end
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		if m:GetExtentsSize().Y >= 24 then -- lower pieces cost a draw call each in the far view (#148)
			m.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		end
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
			end
		end
		m.Parent = parent
		Kit.flush(2)
	end

	local function realmOf(x: number, z: number): string
		return H.realm(x, z)
	end

	-- A MicroPoi `kind` at (px, pz); nil when the ground, a solid or a wet item refuses it.
	local function poiAt(kind: string, px: number, pz: number, theta: number, rng: Random, siteIndex: number): Model?
		if inHub(px, pz) or H.blocked(px, pz, 16) then
			return nil
		end
		local realm = realmOf(px, pz)
		local tint = TINT[realm]
		local items = KINDS[kind](rng)
		local model = Instance.new("Model")
		model.Name = `{kind}_{siteIndex}`
		local c, s = math.cos(theta), math.sin(theta)
		for i, item in items do
			local wx, wz = px + item.x * c + item.z * s, pz - item.x * s + item.z * c
			local cold = item.n == "Campfire_A" or item.n == "Brazier_A"
			local m = clone(item.n, item.s, if STONE[item.n] then tint else nil, cold, ROOF[realm])
			if snap(m, wx, wz, theta + item.yaw, SPREAD, BODY) then
				m.Parent = model
			else
				m:Destroy()
				if i == 1 then
					model:Destroy()
					return nil
				end
			end
		end
		if #model:GetChildren() < math.ceil(#items * 0.7) then
			model:Destroy()
			return nil
		end
		local _, size = model:GetBoundingBox()
		if H.blocked(px, pz, math.max(size.X, size.Z) / 2 + 4) then
			model:Destroy()
			return nil
		end
		local hard, soft = conflicts(model, nil)
		if hard then
			model:Destroy()
			return nil
		end
		model:SetAttribute("MicroPoi", kind)
		model:SetAttribute("Kingdom", KINGDOM[realm] or realm)
		finish(model, poiRoot, soft)
		return model
	end

	-- A Wk prop at (x, z); `ends` samples only its two ends (an arch or a bridge).
	local function wkAt(
		name: string,
		x: number,
		z: number,
		yaw: number,
		ends: boolean?,
		spread: number?,
		onRoad: boolean?,
		ignore: Instance?
	): Model?
		local m = clone(name, 1, nil, false)
		m.Name = name
		if not snap(m, x, z, yaw, spread or 1.5, if ends then ENDS else BODY, onRoad) then
			m:Destroy()
			return nil
		end
		local hard, soft = conflicts(m, ignore)
		if hard then
			m:Destroy()
			return nil
		end
		m:SetAttribute("WkProp", name)
		finish(m, wkRoot, soft)
		return m
	end

	-- First free spot of `name` over candidate points (x, z, yaw).
	local function firstFree(
		name: string,
		cands: { { number } },
		ends: boolean?,
		spread: number?,
		onRoad: boolean?,
		ignore: Instance?
	): Model?
		for _, c in cands do
			local m = wkAt(name, c[1], c[2], c[3], ends, spread, onRoad, ignore)
			if m then
				return m
			end
		end
		return nil
	end

	-- Position and unit direction at path distance s along a road.
	local function roadAt(road: { width: number, points: { Vector2 } }, s: number): (Vector2, Vector2)
		local walked = 0
		for i = 1, #road.points - 1 do
			local p0, p1 = road.points[i], road.points[i + 1]
			local len = (p1 - p0).Magnitude
			if s <= walked + len or i == #road.points - 1 then
				local dir = (p1 - p0).Unit
				return p0 + dir * (s - walked), dir
			end
			walked += len
		end
		return road.points[1], V2(1, 0)
	end
	local function roadLen(road: { width: number, points: { Vector2 } }): number
		local t = 0
		for i = 1, #road.points - 1 do
			t += (road.points[i + 1] - road.points[i]).Magnitude
		end
		return t
	end
	local function roadS(road: { width: number, points: { Vector2 } }, p: Vector2): number
		local best, bestS, walked = math.huge, 0, 0
		for i = 1, #road.points - 1 do
			local p0, p1 = road.points[i], road.points[i + 1]
			local d = p1 - p0
			local u = math.clamp((p - p0):Dot(d) / d:Dot(d), 0, 1)
			local dist = (p - (p0 + d * u)).Magnitude
			if dist < best then
				best, bestS = dist, walked + d.Magnitude * u
			end
			walked += d.Magnitude
		end
		return bestS
	end

	local function wkMode(): string
		Kit.clear(wkRoot)
		local out: { [string]: number } = {}
		local function count(m: Model?)
			if m then
				local k = m:GetAttribute("WkProp") :: string
				out[k] = (out[k] or 0) + 1
			end
		end
		-- Solarian: angel pairs flanking the royal causeway either side of the Sunder Gorge viaduct
		local causeway = W.ROADS[1]
		local s0 = roadS(causeway, V2(1254, -1254))
		for _, off in { -450, -300, -150, 150, 300, 450 } do
			for _, side in { 1, -1 } do
				local found: Model? = nil
				for _, shift in { 0, 10, -10, 20, -20, 30, -30, 40, -40, 55, -55, 70, -70, 90, -90 } do
					local pos, dir = roadAt(causeway, s0 + off + shift)
					local nrm = V2(-dir.Y, dir.X) * side
					for _, lat in { 8, 14, 22, 32, 44 } do
						local p = pos + nrm * (lat + causeway.width / 2)
						local yaw = yawToward(p.X, p.Y, pos)
						found = wkAt("WkAngel", p.X, p.Y, yaw)
						if found then
							break
						end
					end
					if found then
						break
					end
				end
				count(found)
			end
		end
		-- Solarian astrolabes: the sanctum terrace, the causeway turn below the castle, the Hilltop of the approach
		local sanctum = V2(2025, -1615)
		for _, t in { sanctum + V2(-90, 150), sanctum + V2(110, -120), V2(1700, -1500) } do
			local cands = {}
			for r = 0, 220, 20 do
				for k = 0, 11 do
					local a = k * math.pi / 6 + r * 0.05
					table.insert(cands, { t.X + math.cos(a) * r, t.Y + math.sin(a) * r, a })
				end
			end
			count(firstFree("WkAstrolabe", cands, nil, 1.5))
		end
		-- Draconic: dragon rib fossils on the caldera slopes, a collapsed viaduct across the Emberflow
		local cinder = W.POI.cinderhold
		local ribs = 0
		for k = 0, 400 do
			if ribs >= 4 then
				break
			end
			local a = k * 2.399
			local r = 380 + (k % 9) * 55
			local x, z = cinder.X + math.cos(a) * r, cinder.Y + math.sin(a) * r
			local m = wkAt("WkDragonRibs", x, z, a + 1.2, nil, 1.5)
			if m then
				ribs += 1
				count(m)
			end
		end
		local river = W.LAVA_RIVERS[1]
		local lavaFolder = area:FindFirstChild("LavaRivers")
		local rl = roadLen(river)
		for stage = 1, 40 do
			local pos, dir = roadAt(river, rl * (0.15 + 0.7 * ((stage * 0.37) % 1)))
			local yaw = math.atan2(-dir.X, -dir.Y) + math.pi / 2 -- long axis across the river
			local m = wkAt("WkViaductBreak", pos.X, pos.Y, yaw, true, 3, true, lavaFolder)
			if m then
				count(m)
				break
			end
		end
		-- Noctis: three graveyards on the precinct's outskirts
		local noctis = V2(-2900, 300)
		local yards = 0
		for k = 0, 700 do
			if yards >= 3 then
				break
			end
			local a = k * 0.83 + 1
			local r = 260 + (k % 11) * 45
			local cx, cz = noctis.X + math.cos(a) * r, noctis.Y + math.sin(a) * r
			local yaw = a + math.pi / 2
			local c, s = math.cos(yaw), math.sin(yaw)
			local function at(lx: number, lz: number): (number, number)
				return cx + lx * c + lz * s, cz - lx * s + lz * c
			end
			local placed: { Model } = {}
			local good = true
			for _, spec in GRAVE do
				local x, z = at(spec.x, spec.z)
				local m = wkAt(spec.n, x, z, yaw, nil, 2)
				if not m then
					good = false
					break
				end
				table.insert(placed, m)
			end
			if good then
				yards += 1
				for _, m in placed do
					count(m)
					m:SetAttribute("Graveyard", yards)
				end
			else
				for _, m in placed do
					m:Destroy()
				end
			end
		end
		-- Dawn: three arches over road crossings
		for _, spec in DAWN_ARCH do
			local road = W.ROADS[spec.road]
			local base = roadLen(road) * spec.at
			local placedArch: Model? = nil
			for _, shift in { 0, 15, -15, 30, -30, 45, -45, 60, -60, 80, -80, 100, -100 } do
				local pos, dir = roadAt(road, base + shift)
				local yaw = math.atan2(-dir.X, -dir.Y) + math.pi / 2
				placedArch = wkAt("WkDawnArch", pos.X, pos.Y, yaw, true, 2.5, true)
				if placedArch then
					break
				end
			end
			count(placedArch)
		end
		local parts = {}
		for k, v in out do
			table.insert(parts, `{k} {v}`)
		end
		table.sort(parts)
		return `wk: {table.concat(parts, ", ")}`
	end

	local function poisMode(): string
		Kit.clear(poiRoot)
		local rng = Random.new(8801)
		local made: { [string]: number } = {}
		local n = 0
		local function try(x: number, z: number, attempts: number, tall: boolean): boolean
			for _ = 1, attempts do
				local px, pz = x + rng:NextNumber(-30, 30), z + rng:NextNumber(-30, 30)
				local realm = realmOf(px, pz)
				local list = (if tall then TALL else BY_REALM)[realm]
				local m = poiAt(pick(list, rng), px, pz, rng:NextNumber(0, 6.28), rng, n + 1)
				if m then
					n += 1
					local k = m:GetAttribute("Kingdom") :: string
					made[k] = (made[k] or 0) + 1
					return true
				end
			end
			return false
		end
		for _, road in W.ROADS do
			local len = roadLen(road)
			local s, side = rng:NextNumber(40, 90), 1
			while s < len do
				local pos, dir = roadAt(road, s)
				local nrm = V2(-dir.Y, dir.X)
				local p = pos + nrm * (road.width / 2 + rng:NextNumber(30, 70)) * side
				if not inHub(p.X, p.Y) then
					try(p.X, p.Y, 8, false)
				end
				side = -side
				s += rng:NextNumber(85, 125)
			end
		end
		local step = 400
		for x = -W.PLAY_HALF + 200, W.PLAY_HALF - 200, step do
			for z = -W.PLAY_HALF + 200, W.PLAY_HALF - 200, step do
				try(x + rng:NextNumber(-120, 120), z + rng:NextNumber(-120, 120), 8, false)
			end
		end
		local parts = {}
		for k, v in made do
			table.insert(parts, `{k} {v}`)
		end
		table.sort(parts)
		return `pois: {n} ({table.concat(parts, ", ")})`
	end

	-- Road samples every 150 studs and the objects that can see them.
	local function sightMode(fix: boolean): string
		local landmarks = area:FindFirstChild("Landmarks")
		local dress = area:FindFirstChild("KitDress")
		local villages = dress and dress:FindFirstChild("Ruins") -- ruin arches
		local viaducts = area:FindFirstChild("Viaducts")
		local deckParams = RaycastParams.new()
		deckParams.FilterType = Enum.RaycastFilterType.Include
		deckParams.FilterDescendantsInstances = { viaducts }
		local function objects(): { { pos: Vector3, top: Vector3, name: string, r: number } }
			local list = {}
			local folders = { landmarks, poiRoot, wkRoot, villages }
			for _, name in { "Millbrook", "Ashford", "Pinehollow", "Riverbend" } do
				local village = (workspace :: any).Map:FindFirstChild(name)
				table.insert(folders, village and village:FindFirstChild("Grey"))
			end
			for _, folder in folders do
				if folder then
					for _, m in folder:GetChildren() do
						if m:IsA("Model") then
							local cf, size = m:GetBoundingBox()
							table.insert(list, {
								pos = cf.Position,
								top = V3(cf.X, cf.Y + size.Y / 2, cf.Z),
								r = math.min(math.max(size.X, size.Z) / 2, 300),
								name = m.Name,
							})
						end
					end
				end
			end
			return list
		end
		local function visible(
			list: { { pos: Vector3, top: Vector3, name: string, r: number } },
			x: number,
			z: number
		): number
			local gy = math.max(ground(x, z) or -1e9, (H.sample(x, z)))
			local deck = viaducts and workspace:Raycast(V3(x, gy + 400, z), V3(0, -400, 0), deckParams)
			if deck then -- on a viaduct the player stands on its deck, not on the gorge floor
				gy = math.max(gy, deck.Position.Y)
			end
			local eye = V3(x, gy + 6, z)
			local n = 0
			for _, o in list do
				if math.sqrt((o.pos.X - x) ^ 2 + (o.pos.Z - z) ^ 2) - o.r <= 200 then
					local d = o.top - eye
					if not workspace:Raycast(eye, d, rayParams) then
						n += 1
					end
				end
			end
			return n
		end
		local samples: { { x: number, z: number, road: number } } = {}
		for ri, road in W.ROADS do
			local len = roadLen(road)
			local s = 0
			while s <= len do
				local pos = roadAt(road, s)
				if not inHub(pos.X, pos.Y) then
					table.insert(samples, { x = pos.X, z = pos.Y, road = ri })
				end
				s += 150
			end
		end
		local rng = Random.new(4242)
		local added = 0
		for _ = 1, if fix then 5 else 1 do
			local list = objects()
			local failing = 0
			for _, sm in samples do
				local v = visible(list, sm.x, sm.z)
				if v < 3 then
					failing += 1
					if fix then
						SPREAD = 4.5
						for try = 1, 60 do
							local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(22, if try > 30 then 190 else 100)
							local px, pz = sm.x + math.cos(a) * d, sm.z + math.sin(a) * d
							local realm = realmOf(px, pz)
							local m = poiAt(pick(TALL[realm], rng), px, pz, rng:NextNumber(0, 6.28), rng, 1000 + added)
							if m then
								added += 1
								table.insert(
									list,
									(function()
										local cf, size = m:GetBoundingBox()
										return {
											pos = cf.Position,
											top = V3(cf.X, cf.Y + size.Y / 2, cf.Z),
											r = math.min(math.max(size.X, size.Z) / 2, 300),
											name = m.Name,
										}
									end)()
								)
								if visible(list, sm.x, sm.z) >= 3 then
									break
								end
							end
						end
					end
				end
			end
			if failing == 0 or not fix then
				break
			end
			task.wait()
		end
		local list = objects()
		local worst, worstAt, fails = math.huge, "", 0
		local FAILS = {}
		for _, sm in samples do
			local v = visible(list, sm.x, sm.z)
			if v < 3 then
				fails += 1
				FAILS[#FAILS + 1] = `r{sm.road}({math.round(sm.x)},{math.round(sm.z)})={v}`
			end
			if v < worst then
				worst, worstAt = v, `road {sm.road} ({math.round(sm.x)}, {math.round(sm.z)})`
			end
		end
		return `sight: {#samples} samples, {fails} below 3, worst {worst} at {worstAt}, added {added} fails [{table.concat(
			FAILS,
			" "
		)}]`
	end

	local function treeMode(): string
		local tree = area:WaitForChild("Landmarks"):WaitForChild("WorldTree")
		local n = 0
		for _, p in tree:GetDescendants() do
			if p:IsA("BasePart") and p.Name:match("^WtCrown.*_LeafGold$") then
				n += 1
			end
		end
		return `tree: {n} gold crown parts`
	end

	-- Drops every foliage item that floats more than 0.5 studs over the terrain under its lowest part.
	local function settleMode(): string
		local moved, worst, n = 0, 0, 0
		for _, cell in foliage:GetChildren() do
			for _, m in cell:GetChildren() do
				local lo, lp = math.huge, nil
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") then
						local c = p.CFrame
						local b = p.Position.Y
							- (
									math.abs(c.UpVector.Y) * p.Size.Y
									+ math.abs(c.RightVector.Y) * p.Size.X
									+ math.abs(c.LookVector.Y) * p.Size.Z
								)
								/ 2
						if b < lo then
							lo, lp = b, p
						end
					end
				end
				if lp then
					local hit = workspace:Raycast(V3(lp.Position.X, lo + 400, lp.Position.Z), V3(0, -900, 0), rayParams)
					if hit and lo - hit.Position.Y > 0.5 then
						local g = lo - hit.Position.Y
						m:PivotTo(m:GetPivot() - V3(0, g, 0))
						moved += 1
						worst = math.max(worst, g)
					end
				end
			end
			n += 1
			if n % 40 == 0 then
				task.wait()
			end
		end
		return `settle: moved {moved} items down, largest {math.round(worst * 100) / 100}`
	end

	if mode == "settle" then
		return settleMode()
	elseif mode == "wk" then
		return wkMode()
	elseif mode == "pois" then
		return poisMode()
	elseif mode == "sight" then
		return sightMode(flag == 1)
	elseif mode == "tree" then
		return treeMode()
	end
	error("WorldPoi: mode clear | wk | pois | sight [1] | tree")
end
