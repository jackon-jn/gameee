--!strict
-- Kit dressing for the overworld (Edit mode only): places the village kit's biome pieces in
-- Workspace.Map.OpenWorld.KitDress. ("trees") hero trees by kingdom (golden maples and ancient oaks in Dawn and
-- Sylvana, ghost birches in Noctis, ember trees in Ashfall), boulders and Noctis crystal outcrops, only in clearings
-- the foliage pass left open; ("roads") stone lanterns along every road, signposts at road ends and junctions, a
-- campfire rest stop halfway along each long road; ("ruins") broken arches around the ruin and seal-circle pads and
-- a well and up to six cottages in each village. Each mode clears and rebuilds its own folder; "trees a b" rebuilds rows a..b only.
-- Kit meshes do not collide: trees get an invisible Collision=true trunk box; rocks, crystals, arches and well rims
-- switch on their own mesh collision.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldKitDress", "trees", 1, 20)
local SS = game:GetService("ServerStorage")
local HK = require(script.Parent.HubHeroKit)
local P = require(script.Parent.HubParts)

local V2, V3 = Vector2.new, Vector3.new

local CELL = 300 -- one tree, rock and crystal chance per cell
local TREES: { [string]: { string } } = {
	Dawn = { "BiomeOakAncient", "BiomeMapleGolden", "BiomeOakAncientSm", "BiomeMapleGoldenSm" },
	Sylvana = { "BiomeMapleGolden", "BiomeMapleGoldenSm", "BiomeOakAncient", "BiomeBirchGhostSm" },
	Noctis = { "BiomeBirchGhost", "BiomeBirchGhostSm", "BiomeBirchGhostSm" },
	Ashfall = { "BiomeEmberTree", "BiomeEmberTreeSm", "BiomeEmberTreeSm" },
}
local TRUNK: { [string]: number } = { OakAncient = 9, MapleGolden = 7, BirchGhost = 4, EmberTree = 4 } -- at scale 1
local ROCKS: { [string]: { string } } = {
	Dawn = { "BiomeBoulderA", "BiomeBoulderB", "BiomeBoulderC" },
	Sylvana = { "BiomeBoulderA", "BiomeBoulderC" },
	Noctis = { "BiomeBoulderB", "BiomeCrystalM" },
	Ashfall = { "BiomeBoulderB" },
}
local SOLID = { "Rock", "Crystal", "DarkStone", "Stone" } -- mesh parts of rocks, crystals, arches and wells that collide
local RUIN_PADS = {
	"TrapRuinsWest",
	"TrapRuinsEast",
	"TempleRuins",
	"SealCircleWest",
	"SealCircleSouth",
	"Catacombs",
	"CrystalMineGate",
}
local VILLAGE_PADS = { "Millbrook", "Riverbend", "Pinehollow", "Ashford" }
local HOUSES = { "HouseA", "HouseB", "HouseC", "HouseD" }
local FIRE = Color3.fromRGB(255, 150, 70)
local LANTERN_STEP = 140

local function pick(list: { string }, rng: Random): string
	return list[rng:NextInteger(1, #list)]
end

-- yaw whose LookVector (the kit front, -Z) points from (x, z) toward `to`
local function yawToward(x: number, z: number, to: Vector2): number
	return math.atan2(-(to.X - x), -(to.Y - z))
end

return function(Kit: any, mode: string?, a: number?, b: number?): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local HL = Kit.shared("HubLayout")
	local root = Kit.folder(Kit.area("OpenWorld", "jackon-jn"), "KitDress")
	local kit = SS:WaitForChild("HubHeroKit")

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

	-- lowest ground and its spread over a box of half size (hx, hz) turned by yaw; nil when any sample is wet
	local function footing(x: number, z: number, hx: number, hz: number, yaw: number): (number?, number)
		local c, s = math.cos(yaw), math.sin(yaw)
		local lo, hi = math.huge, -math.huge
		for _, o in { V2(0, 0), V2(hx, hz), V2(-hx, hz), V2(hx, -hz), V2(-hx, -hz) } do
			local y = ground(x + o.X * c + o.Y * s, z - o.X * s + o.Y * c)
			if not y then
				return nil, 0
			end
			lo, hi = math.min(lo, y), math.max(hi, y)
		end
		return lo, hi - lo
	end

	-- no visible or solid part in the box (invisible triggers and zone volumes do not count)
	local function clear(cf: CFrame, size: Vector3): boolean
		for _, p in workspace:GetPartBoundsInBox(cf, size, overlap) do
			if p.Transparency < 1 or p.CanCollide then
				return false
			end
		end
		return true
	end

	local extents: { [string]: Vector3 } = {}
	local function extent(name: string): Vector3
		local e = extents[name]
		if not e then
			local src = kit:FindFirstChild(name)
			assert(src and src:IsA("Model"), `WorldKitDress: no kit asset {name}`)
			e = src:GetExtentsSize()
			extents[name] = e
		end
		return e
	end

	local function inHub(x: number, z: number): boolean
		return math.max(math.abs(x), math.abs(z)) < HL.HALF + 40
	end
	local function inLandmark(x: number, z: number): boolean
		for _, f in W.LANDMARKS do
			if (x - f.c.X) ^ 2 + (z - f.c.Y) ^ 2 < (f.r + 10) ^ 2 then
				return true
			end
		end
		return false
	end

	-- Places `name` at (x, z) turned by yaw when the ground under the middle `foot` share of its footprint is dry and
	-- varies at most `spread`, and nothing stands in 70% of its box. Sunk half a stud so no edge floats.
	local function try(
		parent: Instance,
		name: string,
		x: number,
		z: number,
		s: number,
		yaw: number,
		spread: number,
		foot: number
	): Model?
		local e = extent(name) * s
		local lo, d = footing(x, z, e.X * foot, e.Z * foot, yaw)
		if not lo or d > spread then
			return nil
		end
		local turn = CFrame.Angles(0, yaw, 0)
		if not clear(CFrame.new(x, lo + 1 + e.Y / 2, z) * turn, V3(e.X * 0.7, e.Y, e.Z * 0.7)) then
			return nil
		end
		local m = HK.place(name, parent, CFrame.new(x, lo - 0.5, z) * turn, V3(s, s, s))
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		if e.Y >= 24 then -- lower pieces cost a draw call each in the far view and nobody sees them there (#148)
			m.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		end
		for _, part in SOLID do
			local p = m:FindFirstChild(part)
			if p and p:IsA("BasePart") then
				p.CanCollide = true
			end
		end
		Kit.flush(30)
		return m
	end

	local function glow(m: Model, color: Color3, range: number, brightness: number, night: boolean)
		local g = m:FindFirstChild("Glow")
		if g and g:IsA("BasePart") then
			if night then
				P.night(g, color)
			end
			Kit.light(g, color, range, brightness)
		end
	end

	local function treesMode(): string
		local trees = Kit.folder(root, "Trees")
		local cells = math.floor(2 * W.PLAY_HALF / CELL)
		local n = { tree = 0, rock = 0, crystal = 0 }
		for row = math.max(a or 1, 1), math.min(b or cells, cells) do
			local old = trees:FindFirstChild(`Row{row}`)
			if old then
				old:Destroy()
			end
			local holder = Instance.new("Folder")
			holder.Name = `Row{row}`
			holder.Parent = trees
			for col = 1, cells do
				local rng = Random.new(row * 7919 + col * 104729 + 71)
				local x0, z0 = -W.PLAY_HALF + (col - 1) * CELL, -W.PLAY_HALF + (row - 1) * CELL
				local function spot(margin: number): (number?, number?)
					for _ = 1, 4 do
						local x, z = x0 + rng:NextNumber(20, CELL - 20), z0 + rng:NextNumber(20, CELL - 20)
						if H.open(x, z, margin) then
							return x, z
						end
					end
					return nil, nil
				end
				if rng:NextNumber() < 0.65 then
					local x, z = spot(30)
					if x and z then
						local name = pick(TREES[H.biome(x, z)], rng)
						local s = rng:NextNumber(0.85, 1.2)
						local m = try(holder, name, x, z, s, rng:NextNumber(0, math.pi * 2), 5, 0.3)
						if m then
							local base = name:gsub("^Biome", ""):gsub("Sm$", "")
							local small = name:sub(-2) == "Sm"
							local w = TRUNK[base] * s * (if small then 0.6 else 1)
							local h = extent(name).Y * s * 0.5
							local trunk = Instance.new("Part")
							trunk.Name = "Collider"
							trunk.Anchored, trunk.CanCollide, trunk.CanTouch, trunk.CastShadow =
								true, true, false, false
							trunk.Transparency = 1
							trunk.Size = V3(w, h, w)
							trunk.CFrame = CFrame.new(x, m:GetPivot().Y + h / 2, z)
							trunk:SetAttribute("Collision", true)
							trunk.Parent = m
							n.tree += 1
						end
					end
				end
				if rng:NextNumber() < 0.5 then
					local x, z = spot(15)
					if x and z then
						local s = rng:NextNumber(0.8, 1.4)
						if
							try(
								holder,
								pick(ROCKS[H.biome(x, z)], rng),
								x,
								z,
								s,
								rng:NextNumber(0, math.pi * 2),
								3,
								0.3
							)
						then
							n.rock += 1
						end
					end
				end
				if rng:NextNumber() < 0.5 then
					local x, z = spot(15)
					if x and z and H.biome(x, z) == "Noctis" then
						local big = try(
							holder,
							"BiomeCrystalL",
							x,
							z,
							rng:NextNumber(0.9, 1.5),
							rng:NextNumber(0, 6.28),
							3,
							0.3
						)
						if big then
							n.crystal += 1
							for _ = 1, rng:NextInteger(2, 3) do
								local ang, d = rng:NextNumber(0, math.pi * 2), rng:NextNumber(9, 14)
								local cx, cz = x + math.cos(ang) * d, z + math.sin(ang) * d
								if try(holder, "BiomeCrystalS", cx, cz, rng:NextNumber(0.9, 1.8), ang, 2, 0.4) then
									n.crystal += 1
								end
							end
						end
					end
				end
			end
			task.wait()
		end
		return `trees rows {a or 1}-{b or cells}: {n.tree} trees, {n.rock} rocks, {n.crystal} crystals`
	end

	local function roadsMode(): string
		local roads = Kit.folder(root, "Roads")
		Kit.clear(roads)
		local n = { lantern = 0, sign = 0, fire = 0 }
		local signs: { Vector2 } = {}
		local function sign(at: Vector2, dir: Vector2, width: number)
			local nrm = V2(-dir.Y, dir.X)
			for _, side in { 1, -1 } do
				local pos = at + dir * 26 + nrm * (width / 2 + 6) * side
				if inHub(pos.X, pos.Y) or inLandmark(pos.X, pos.Y) then
					return
				end
				for _, s in signs do
					if (s - pos).Magnitude < 60 then
						return
					end
				end
				if try(roads, "BiomeSignpost", pos.X, pos.Y, 1.3, yawToward(pos.X, pos.Y, at), 2.5, 0.5) then
					table.insert(signs, pos)
					n.sign += 1
					return
				end
			end
		end
		for _, road in W.ROADS do
			local pts = road.points
			local total = 0
			for i = 1, #pts - 1 do
				total += (pts[i + 1] - pts[i]).Magnitude
			end
			sign(pts[1], (pts[2] - pts[1]).Unit, road.width)
			sign(pts[#pts], (pts[#pts - 1] - pts[#pts]).Unit, road.width)
			local walked, side, nextAt = 0, 1, LANTERN_STEP / 2
			local fireAt = if total >= 1500 then total / 2 else math.huge
			for i = 1, #pts - 1 do
				local p0, p1 = pts[i], pts[i + 1]
				local len = (p1 - p0).Magnitude
				local dir = (p1 - p0).Unit
				local nrm = V2(-dir.Y, dir.X)
				while nextAt <= walked + len do
					local c = p0 + dir * (nextAt - walked)
					local pos = c + nrm * (road.width / 2 + 5) * side
					if not inHub(pos.X, pos.Y) and not inLandmark(pos.X, pos.Y) then
						local m =
							try(roads, "BiomeStoneLantern", pos.X, pos.Y, 1.3, yawToward(pos.X, pos.Y, c), 2.5, 0.5)
						if m then
							glow(m, P.WARM, 20, 0.9, true)
							n.lantern += 1
						end
					end
					side = -side
					nextAt += LANTERN_STEP
				end
				if fireAt <= walked + len then
					local c = p0 + dir * (fireAt - walked)
					fireAt = math.huge
					for _, off in { 30, -30, 45, -45, 60, -60 } do
						local pos = c + nrm * (road.width / 2 + math.abs(off)) * math.sign(off)
						if H.open(pos.X, pos.Y, 6) then
							local m = try(roads, "BiomeCampfire", pos.X, pos.Y, 1.2, yawToward(pos.X, pos.Y, c), 2, 0.5)
							if m then
								glow(m, FIRE, 24, 1.4, false)
								n.fire += 1
								break
							end
						end
					end
				end
				walked += len
			end
		end
		-- junctions: a point of one road that is also on another
		for ri, road in W.ROADS do
			for i, pt in road.points do
				for rj, other in W.ROADS do
					if rj ~= ri and table.find(other.points, pt) and i > 1 and i < #road.points then
						sign(pt, (road.points[i + 1] - pt).Unit, road.width)
					end
				end
			end
		end
		return `roads: {n.lantern} lanterns, {n.sign} signposts, {n.fire} campfires`
	end

	local function ruinsMode(): string
		local ruins = Kit.folder(root, "Ruins")
		Kit.clear(ruins)
		local pads = {}
		for _, pad in W.PADS do
			pads[pad.id] = pad
		end
		local arches, wells = 0, 0
		for i, id in RUIN_PADS do
			local pad = pads[id]
			local rng = Random.new(1300 + i)
			local a0 = rng:NextNumber(0, math.pi * 2)
			for k = 0, 2 do
				for t = 0, 7 do
					local ang = a0 + k * math.pi * 2 / 3 + (if t % 2 == 0 then 1 else -1) * t * 0.1
					local r = pad.r + 25 + (t // 2) * 12
					local x, z = pad.c.X + math.cos(ang) * r, pad.c.Y + math.sin(ang) * r
					if H.open(x, z, 10) then
						local s = rng:NextNumber(0.95, 1.25)
						if try(ruins, "BiomeRuinArch", x, z, s, yawToward(x, z, pad.c), 4, 0.45) then
							arches += 1
							break
						end
					end
				end
			end
		end
		-- off every graded road within r of (x, z)
		local function offRoad(x: number, z: number, r: number): boolean
			for k = 0, 8 do
				local ang = k * math.pi / 4
				local d = if k == 8 then 0 else r
				local _, _, _, surf = H.sample(x + math.cos(ang) * d, z + math.sin(ang) * d)
				if surf == H.S_ROAD then
					return false
				end
			end
			return true
		end
		for _, id in VILLAGE_PADS do
			local pad = pads[id]
			local placed = false
			for r = 30, pad.r - 30, 15 do
				for k = 0, 11 do
					local ang = k * math.pi / 6 + r * 0.01
					local x, z = pad.c.X + math.cos(ang) * r, pad.c.Y + math.sin(ang) * r
					if offRoad(x, z, 18) then
						local m = try(ruins, "BiomeWellHouse", x, z, 1.15, yawToward(x, z, pad.c), 2.5, 0.55)
						if m then
							glow(m, P.WARM, 16, 0.8, true)
							wells += 1
							placed = true
							break
						end
					end
				end
				if placed then
					break
				end
			end
		end
		-- up to six cottages on two rings round each village centre, doors toward it; one invisible box each so
		-- players cannot walk into the walls
		local houses = 0
		for vi, id in VILLAGE_PADS do
			local pad = pads[id]
			local rng = Random.new(5101 + vi)
			local made = 0
			for k = 0, 23 do
				if made >= 6 then
					break
				end
				local ang = k * math.pi / 12 + vi
				local r = pad.r * (if k % 2 == 0 then 0.55 else 0.75)
				local x, z = pad.c.X + math.cos(ang) * r, pad.c.Y + math.sin(ang) * r
				if offRoad(x, z, 30) then
					local name = HOUSES[rng:NextInteger(1, #HOUSES)]
					local s = rng:NextNumber(1, 1.2)
					local yaw = yawToward(x, z, pad.c)
					local m = try(ruins, name, x, z, s, yaw, 4, 0.5)
					if m then
						glow(m, P.WARM, 14, 0.7, true)
						local e = extent(name) * s
						local cf = m:GetBoundingBox()
						local box = Instance.new("Part")
						box.Name = "Collider"
						box.Anchored, box.CanCollide, box.CanTouch, box.CastShadow = true, true, false, false
						box.Transparency = 1
						box.Size = V3(e.X * 0.85, e.Y * 0.55, e.Z * 0.85)
						box.CFrame = CFrame.new(cf.X, m:GetPivot().Y + box.Size.Y / 2, cf.Z) * CFrame.Angles(0, yaw, 0)
						box:SetAttribute("Collision", true)
						box.Parent = m
						made += 1
						houses += 1
					end
				end
			end
		end
		return `ruins: {arches} arches, {wells} village wells, {houses} cottages`
	end

	local out = {}
	if mode == nil or mode == "trees" then
		table.insert(out, treesMode())
	end
	if mode == nil or mode == "roads" then
		table.insert(out, roadsMode())
	end
	if mode == nil or mode == "ruins" then
		table.insert(out, ruinsMode())
	end
	assert(#out > 0, "WorldKitDress: mode trees [a b] | roads | ruins")
	return table.concat(out, "; ")
end
