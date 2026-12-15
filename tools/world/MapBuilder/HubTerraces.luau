--!strict
-- Hub terraces: retaining walls along HubLayout.TERRACE_EDGES with a fence on the drop side and a tower over each
-- corner, the stairs of HubLayout.STAIRS against them, and a footbridge where HubLayout.FOOTBRIDGES has no paving yet.
-- Walls, fences, towers and the footbridge are village kit meshes (HubHeroKit); the wall and fence slabs stay as their
-- invisible colliders. Builds Workspace.Map.SpawnHub.Terraces. Run after WorldTerrain.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("HubTerraces")
local P = require(script.Parent.HubParts)
local HK = require(script.Parent.HubHeroKit)
local V2, V3 = Vector2.new, Vector3.new
-- WorldTerrain ramps each terrace step over the line: about 10 studs into the upper terrace and up to 4 into the
-- lower one (measured). The wall spans both, so no ramp shows: its drop face stands LOW_FACE in front of the line.
local LOW_FACE = 4.5
local HIGH_BACK = 10.5
local FOOTING = 3 -- how far a wall reaches below the lower terrace
local PARAPET_HEIGHT = 4 -- the invisible collider under the kit fence, as tall as the fence
local DECK_WIDTH = 8
local KIT_WALL = 24 -- length of WallStraight8/16 and Fence12 x2: tiles are stretched to fill each run exactly
local KIT_FENCE = 12
local FENCE_SCALE = 0.8 -- the kit fence is 5.2 tall
local TOWER_HALF = 8.4 -- TowerA/B are 21 wide; at TOWER_SCALE half of that
local TOWER_SCALE = Vector3.one * 0.8

-- A kit piece placed over one of this section's slabs: the slab is the collider, so the kit's own boxes go.
local function dress(name: string, parent: Instance, cf: CFrame, scale: Vector3)
	for _, p in HK.place(name, parent, cf, scale):GetChildren() do
		if p:GetAttribute("Collision") then
			p:Destroy()
		end
	end
end

local function collider(part: BasePart)
	part.Transparency = 1
	part.CastShadow = false
	part:SetAttribute("Collision", true)
end

return function(Kit: any): string
	local HL = Kit.shared("HubLayout")
	local parent = P.section(Kit, "Terraces")
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
	local function terrainY(p: Vector2): number
		local hit = workspace:Raycast(V3(p.X, 2000, p.Y), V3(0, -4000, 0), terrainOnly)
		return if hit then hit.Position.Y else HL.groundY(p.X, p.Y)
	end
	-- a box whose long side runs along `along`, centred on `c` (x, z), from y0 to y1
	local function slab(
		name: string,
		c: Vector2,
		along: Vector2,
		across: number,
		length: number,
		y0: number,
		y1: number,
		look: string
	)
		local centre = V3(c.X, (y0 + y1) / 2, c.Y)
		local cf = CFrame.lookAt(centre, centre + V3(along.X, 0, along.Y))
		return Kit.part(parent, name, V3(across, y1 - y0, length), cf, look)
	end

	-- STAIRS[1] is the Book Tower's own flight: HubBookTower builds it, against the tower's plinths.
	local flights = {}
	for i, s in HL.STAIRS do
		if i > 1 then
			table.insert(flights, s)
		end
	end

	local walls = 0
	local corners: { [string]: { at: Vector2, runs: number, low: number, along: Vector2 } } = {}
	for _, edge in HL.TERRACE_EDGES do
		for k = 1, #edge.points - 1 do
			local a, b = edge.points[k], edge.points[k + 1]
			local length = (b - a).Magnitude
			local along = (b - a).Unit
			local normal = V2(-along.Y, along.X)
			local mid = (a + b) / 2
			local up = if HL.groundY(mid.X + normal.X * 12, mid.Y + normal.Y * 12)
					> HL.groundY(mid.X - normal.X * 12, mid.Y - normal.Y * 12)
				then normal
				else -normal
			-- the top meets the upper terrace even where that terrace still slopes a little; the ends are skipped and
			-- the rise capped, so a neighbouring higher terrace past a corner never lifts the wall
			local top = edge.topY
			local inset = math.min(8, length / 2)
			for t = inset, length - inset, 8 do
				local p = a + along * t + up * (edge.back or HIGH_BACK)
				top = math.max(top, math.min(HL.groundY(p.X, p.Y), edge.topY + 2))
			end
			top += 0.25
			local bottom = edge.bottomY - FOOTING
			local back = edge.back or HIGH_BACK
			local centre = mid + up * ((back - LOW_FACE) / 2)
			collider(slab("RetainingWall", centre, along, LOW_FACE + back, length, bottom, top, "DarkStone")) -- corners: the 15-stud walls overlap
			walls += 1
			for _, e in { a, b } do
				local key = `{math.round(e.X)},{math.round(e.Y)}`
				local c = corners[key]
				if c then
					c.runs += 1
					c.low = math.min(c.low, edge.bottomY)
				else
					corners[key] = { at = e, runs = 1, low = edge.bottomY, along = along }
				end
			end
			-- the kit wall's face on the drop face, from just under the lower terrace to the top
			local high = top - edge.bottomY > 12
			local tiles = math.max(1, math.round(length / KIT_WALL))
			local base = edge.bottomY - 1
			local wallScale = V3(length / tiles / KIT_WALL, (top - base) / (if high then 16 else 8), 1)
			local up3 = V3(up.X, 0, up.Y)
			for j = 1, tiles do
				local c = a + along * ((j - 0.5) * length / tiles) + up * (-LOW_FACE + 1.6)
				local at = V3(c.X, base, c.Y)
				dress(
					if high then "WallStraight16" else "WallStraight8",
					parent,
					CFrame.lookAt(at, at - up3),
					wallScale
				)
			end

			-- stair openings in the parapet: distances along the segment
			local gaps = {}
			for _, s in flights do
				local rel = s.at - a
				if math.abs(rel:Dot(normal)) < 1 and rel:Dot(along) >= 0 and rel:Dot(along) <= length then
					table.insert(gaps, { rel:Dot(along) - s.width / 2 - 0.5, rel:Dot(along) + s.width / 2 + 0.5 })
				end
			end
			-- parapet runs between the gaps, on the drop edge of the wall top
			local cuts = { 0 }
			for _, g in gaps do
				table.insert(cuts, math.max(0, g[1]))
				table.insert(cuts, math.min(length, g[2]))
			end
			table.insert(cuts, length)
			table.sort(cuts)
			local rim = -LOW_FACE + 0.7
			for j = 1, #cuts - 1, 2 do
				local t0, t1 = cuts[j], cuts[j + 1]
				if t1 - t0 > 1 then
					local c = a + along * ((t0 + t1) / 2) + up * rim
					collider(slab("Parapet", c, along, 1.4, t1 - t0, top, top + PARAPET_HEIGHT, "Stone"))
					local pickets = math.max(1, math.round((t1 - t0) / KIT_FENCE))
					local fenceScale = V3((t1 - t0) / pickets / KIT_FENCE, FENCE_SCALE, 1)
					for q = 1, pickets do
						local f = a + along * (t0 + (q - 0.5) * (t1 - t0) / pickets) + up * rim
						local at = V3(f.X, top - 0.3, f.Y)
						dress("Fence12", parent, CFrame.lookAt(at, at - up3), fenceScale)
					end
				end
			end
		end
	end

	-- a tower over each corner where two wall runs meet, unless a stair opening, paving or a building is there
	local built = OverlapParams.new()
	built.FilterType = Enum.RaycastFilterType.Exclude
	built.FilterDescendantsInstances = { parent, workspace.Terrain }
	local towers = 0
	local stood: { Vector2 } = {}
	for _, c in corners do
		local clear = c.runs >= 2
		for _, o in stood do
			if (o - c.at).Magnitude < TOWER_HALF * 2 + 6 then -- two wall ends close together get one tower
				clear = false
			end
		end
		for _, s in flights do
			if (s.at - c.at).Magnitude < TOWER_HALF + s.width / 2 + 4 then
				clear = false
			end
		end
		local at = V3(c.at.X, c.low - 1, c.at.Y)
		local cf = CFrame.lookAt(at, at + V3(c.along.X, 0, c.along.Y))
		if clear then
			for _, hit in workspace:GetPartBoundsInBox(cf + V3(0, 21, 0), V3(TOWER_HALF * 2, 40, TOWER_HALF * 2), built) do
				if hit.CanCollide or hit.Transparency < 1 then
					clear = false
					break
				end
			end
		end
		if clear then
			towers += 1
			table.insert(stood, c.at)
			HK.place(if towers % 2 == 0 then "TowerB" else "TowerA", parent, cf, TOWER_SCALE)
		end
	end

	-- Stairs: 2 studs of run per stud of rise, from the wall's drop face out onto the lower terrace.
	local steps = 0
	for _, s in flights do
		local rad = math.rad(s.yaw)
		local upway = V2(math.sin(rad), -math.cos(rad))
		local count = math.round(s.toY - s.fromY)
		local rise = (s.toY - s.fromY) / count
		for i = 1, count do
			local d0 = LOW_FACE + 2 * (count - i)
			local c = s.at - upway * (d0 + 1)
			slab("Step", c, upway, s.width, 2, s.fromY - 2, s.fromY + rise * i, "Stone")
			steps += 1
		end
	end

	-- Footbridges: only where the path is not paved over the stream already (the avenues' slabs span it).
	local bridges = 0
	local others = OverlapParams.new()
	others.FilterType = Enum.RaycastFilterType.Exclude
	others.FilterDescendantsInstances = { parent, workspace.Terrain }
	for _, f in HL.FOOTBRIDGES do
		local rad = math.rad(f.yaw)
		local way = V2(math.sin(rad), -math.cos(rad))
		local e0, e1 = f.at - way * (f.span / 2), f.at + way * (f.span / 2)
		local deckTop = math.max(terrainY(e0), terrainY(e1)) + 0.6
		local probe = CFrame.lookAt(V3(f.at.X, deckTop, f.at.Y), V3(f.at.X + way.X, deckTop, f.at.Y + way.Y))
		local paved = false
		for _, hit in workspace:GetPartBoundsInBox(probe, V3(DECK_WIDTH - 2, 3, f.span - 2), others) do
			if hit.CanCollide then
				paved = true
				break
			end
		end
		if not paved then
			for _, e in { e0 - way * 1.5, e1 + way * 1.5 } do -- abutments under each end, down into the bank
				slab("BridgeAbutment", e, way, DECK_WIDTH + 1, 3, terrainY(e) - 2, deckTop - 0.8, "Stone")
			end
			-- the kit footbridge (30 long, 15.5 wide, its deck ends at its origin's height) with its own colliders
			local at = V3(f.at.X, deckTop - 0.2, f.at.Y)
			local scale = V3((f.span + 6) / 30, 1, (DECK_WIDTH + 1.5) / 15.5)
			HK.place("Footbridge", parent, CFrame.fromMatrix(at, V3(way.X, 0, way.Y), Vector3.yAxis), scale)
			bridges += 1
		end
	end

	return `{walls} wall runs, {towers} towers, {steps} steps in {#flights} flights, {bridges} footbridges, {P.countParts(
		parent
	)} parts`
end
