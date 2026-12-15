--!strict
-- Hub terraces: stone retaining walls along HubLayout.TERRACE_EDGES with a parapet and piers on the drop side,
-- the stairs of HubLayout.STAIRS against them, and a footbridge where HubLayout.FOOTBRIDGES has no paving yet.
-- Builds Workspace.Map.SpawnHub.Terraces. Run after WorldTerrain.
--   require(game.ServerStorage.WorldTools.MapBuilder:Clone())("HubTerraces")
local P = require(script.Parent.HubParts)
local V2, V3 = Vector2.new, Vector3.new
-- WorldTerrain ramps each terrace step over the line: about 10 studs into the upper terrace and up to 4 into the
-- lower one (measured). The wall spans both, so no ramp shows: its drop face stands LOW_FACE in front of the line.
local LOW_FACE = 4.5
local HIGH_BACK = 10.5
local FOOTING = 3 -- how far a wall reaches below the lower terrace
local PIER_EVERY = 24
local PARAPET_HEIGHT = 2.5
local DECK_WIDTH = 8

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
		Kit.part(parent, name, V3(across, y1 - y0, length), cf, look)
	end

	-- STAIRS[1] is the Book Tower's own flight: HubBookTower builds it, against the tower's plinths.
	local flights = {}
	for i, s in HL.STAIRS do
		if i > 1 then
			table.insert(flights, s)
		end
	end

	-- what a pier must not stand in: anything built except this section and the paving (a footing passes through that)
	local built = OverlapParams.new()
	built.FilterType = Enum.RaycastFilterType.Exclude
	built.FilterDescendantsInstances =
		{ parent, workspace.Terrain, Kit.folder(Kit.area("SpawnHub", "jackon-jn"), "Streets") }

	local walls = 0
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
			slab("RetainingWall", centre, along, LOW_FACE + back, length, bottom, top, "DarkStone") -- corners: the 15-stud walls overlap
			walls += 1

			-- stair openings in the parapet: distances along the segment
			local gaps = {}
			for _, s in flights do
				local rel = s.at - a
				if math.abs(rel:Dot(normal)) < 1 and rel:Dot(along) >= 0 and rel:Dot(along) <= length then
					table.insert(gaps, { rel:Dot(along) - s.width / 2 - 0.5, rel:Dot(along) + s.width / 2 + 0.5 })
				end
			end
			local function open(t: number): boolean
				for _, g in gaps do
					if t > g[1] and t < g[2] then
						return true
					end
				end
				return false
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
					slab("Parapet", c, along, 1.4, t1 - t0, top, top + PARAPET_HEIGHT, "Stone")
				end
			end
			-- piers on the drop face, at each end and every PIER_EVERY studs, never in a stair opening or a building
			for t = 0, length, length / math.max(1, math.round(length / PIER_EVERY)) do
				local c = a + along * t + up * (-LOW_FACE - 0.6)
				local probe = CFrame.lookAt(V3(c.X, top, c.Y), V3(c.X + along.X, top, c.Y + along.Y))
				if not open(t) and #workspace:GetPartBoundsInBox(probe, V3(2.6, 2 * (top - bottom), 3), built) == 0 then
					slab("Pier", c, along, 1.2 + 1.4, 3, bottom, top + PARAPET_HEIGHT + 0.6, "Stone")
				end
			end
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
			slab("BridgeDeck", f.at, way, DECK_WIDTH, f.span + 4, deckTop - 0.8, deckTop, "Timber")
			for _, e in { e0 - way * 1.5, e1 + way * 1.5 } do -- abutments under each end, down into the bank
				slab("BridgeAbutment", e, way, DECK_WIDTH + 1, 3, terrainY(e) - 2, deckTop - 0.8, "Stone")
			end
			local side = V2(-way.Y, way.X) * (DECK_WIDTH / 2 - 0.3)
			for _, sgn in { -1, 1 } do
				for _, t in { -0.5, 0, 0.5 } do
					local c = f.at + way * (t * (f.span + 2)) + side * sgn
					slab("BridgePost", c, way, 0.6, 0.6, deckTop, deckTop + 3.2, "Timber")
				end
				slab("BridgeRail", f.at + side * sgn, way, 0.4, f.span + 2.6, deckTop + 2.8, deckTop + 3.2, "Timber")
			end
			bridges += 1
		end
	end

	return `{walls} wall runs, {steps} steps in {#flights} flights, {bridges} footbridges, {P.countParts(parent)} parts`
end
