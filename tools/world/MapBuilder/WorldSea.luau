--!strict
-- The Southern Sea (src/shared/SeaLayout.luau): terrain from the old south reef band out to SeaLayout.SOUTH, then the
-- arch lintel, the Sunken Tome, the Driftwood wreck and the sea chests. Edit mode, through MapBuilder, in pieces:
--   WorldSea "rows" a b       -- terrain chunk rows a..b (0 = the band under the old beach, 8 = the far edge)
--   WorldSea "rows" a b c d   -- only chunk columns c..d of 32 (west to east), to try a change on a small piece
--   WorldSea "dress"      -- the lintel (terrain) and Workspace.Map.OpenWorld.Sea (Tome, wreck, chests); safe to rerun
--   WorldSea "arch"       -- only the arch's crosspiece (dress writes it too)
--   WorldSea "rows" 2 6 25 30 -- just the chunks of the Inkdeep (then "dress" for its chests, and WorldDeep)
--   WorldSea "check"      -- raycast samples against SeaLayout.groundAt
--   WorldSea "apron"      -- water EDGE_APRON studs on past the north, west and east edges of the terrain square (#53)
-- North of the old edge (HALF) a column is only rewritten where it is already sea floor and the new floor is deeper,
-- so the beach and cliffs are never touched. Terrain writes are permanent (no undo): test one row first.
local M = Enum.Material
local RES = 4
local CH = 256
-- The water runs on under the client ocean past SOUTH: where it stopped at the tiles' edge, a dark line showed across
-- the horizon from far away (only at distance, so in the coarse far terrain), whatever the tiles did (seen in Studio).
local APRON = 128
-- North, west and east the water runs as far out as the Southern Sea does (#53): where a 128-stud apron met the
-- tiles, a ruler-straight seam showed about 420 studs off the shore, from the water and from the cliff tops
-- (rippled water against the tiles' matte plane; no one tile colour matched every view).
-- Plus APRON under the second tile ring, as past SOUTH: stopping flush with the tiles left a thin line near the horizon.
local EDGE_APRON = 2048 + APRON
local DEPTH = 20 -- solid crust under the ground; empty below (as WorldTerrain)
local DEEP = 8 -- cells deeper than this under a rock surface turn to cliff stone
local LIFT = 2 -- Roblox draws a full voxel about 2 studs above its top (WorldTerrain)
local Y_MIN = -100 -- a chunk of the Inkdeep starts lower, under its own deepest floor
local PROBE = Vector3.new(0, -900, 0) -- from y 400 past the deepest floor

local MATS: { [string]: Enum.Material } = { sand = M.Sand, grass = M.Grass, rock = M.Slate, wall = M.Basalt }
local CHANNELS = { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }

-- the sea arch's crosspiece: points along its underside, one shallow curve. {along from the middle toward the second leg,
-- height above the sea, sideways, then the width and thickness of the block from here to the next point}. The outer
-- points lie inside the legs, so the ends sink into their rock; the crown is thinner and stays under the legs' tops.
local LINTEL = {
	{ -64, 53, 0, 36, 18.5 },
	{ -46, 61, 1, 34, 16.5 },
	{ -29, 66.5, -1, 31, 14.5 },
	{ -10, 69.3, 0.5, 29, 13.5 },
	{ 10, 69.7, -0.5, 30, 14 },
	{ 29, 66.8, 1, 33, 15.5 },
	{ 46, 61.4, -0.5, 36, 17.5 },
	{ 64, 53.6, 0, 0, 0 },
}

return function(Kit: any, mode: string, a: number?, b: number?, c: number?, d: number?): string
	local W = Kit.shared("WorldLayout")
	local S = Kit.shared("SeaLayout")
	local terrain = workspace.Terrain
	local sea = W.SEA_Y

	local solid = RaycastParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.FilterDescendantsInstances = { terrain }
	solid.IgnoreWater = true

	local function writeChunk(x0: number, z0: number, depthZ: number): number
		local top, lowest = sea, math.huge
		for i = 0, CH, 16 do
			for k = 0, depthZ, 16 do
				local h = S.groundAt(x0 + i, z0 + k)
				top, lowest = math.max(top, h), math.min(lowest, h)
			end
		end
		local yMax = math.ceil((top + 12) / RES) * RES
		local yMin = math.min(Y_MIN, math.floor((lowest - DEPTH - 8) / RES) * RES)
		local region = Region3.new(Vector3.new(x0, yMin, z0), Vector3.new(x0 + CH, yMax, z0 + depthZ))
		-- Shorelines terrain keeps a cell's solid and its water apart: writing Water through WriteVoxels leaves the solid
		-- in place, so read and write the channels
		local channels = terrain:ReadVoxelChannels(region, RES, CHANNELS)
		local mats, occs, liquid = channels.SolidMaterial, channels.SolidOccupancy, channels.LiquidOccupancy
		local nx, ny, nz = #mats, #mats[1], #mats[1][1]
		local north = z0 < W.HALF
		local changed = 0
		for ci = 1, nx do
			local pastShore = false -- cj runs north to south; a shore just north of the band counts too
			if north then
				local cx = x0 + (ci - 1) * RES + 2
				for back = 4, 60, 8 do
					local hit = workspace:Raycast(Vector3.new(cx, yMax + 40, z0 - back), Vector3.new(0, -400, 0), solid)
					if hit and hit.Position.Y < sea - 1 then
						pastShore = true
						break
					end
				end
			end
			for cj = 1, nz do
				local x, z = x0 + (ci - 1) * RES + 2, z0 + (cj - 1) * RES + 2
				local h, kind = S.groundAt(x, z)
				local rewrite = true
				if north and z < W.HALF then
					-- the old ground, measured where it is drawn (voxel occupancy near water reads too high)
					local hit = workspace:Raycast(Vector3.new(x, yMax + 40, z), Vector3.new(0, -400, 0), solid)
					local oldTop = if hit then hit.Position.Y else -math.huge
					-- south of where the old ground first dips a stud under the sea it is all sea floor, so an old reef
					-- crest breaking the surface there is dug out too (it drew a sand strip across the water)
					pastShore = pastShore or oldTop < sea - 1
					rewrite = pastShore and h < oldTop - 0.5
				end
				if rewrite then
					changed += 1
					local surface = MATS[kind]
					for j = 1, ny do
						local yb = yMin + (j - 1) * RES
						local below = h - (yb + RES)
						local mat, occ = surface, 1
						if below > DEPTH and kind ~= "rock" then -- stacks and arch legs are solid to the floor
							mat, occ = M.Air, 0
						else
							occ = math.clamp((h - LIFT - yb) / RES, 0, 1)
							if kind ~= "sand" and below > DEEP then
								mat = M.Slate
							end
						end
						if occ <= 0 then
							mat = M.Air
						end
						local water = if occ >= 1 or mat == M.Air and below > DEPTH
							then 0
							else math.clamp((sea - yb) / RES, 0, 1)
						mats[ci][j][cj], occs[ci][j][cj], liquid[ci][j][cj] = mat, occ, water
					end
				end
			end
		end
		terrain:WriteVoxelChannels(
			region,
			RES,
			{ SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liquid }
		)
		return changed
	end

	if mode == "rows" then
		local first, last = a or 0, b or 0
		local rows = math.ceil((S.SOUTH + APRON - S.REBUILD_FROM) / CH)
		assert(first >= 0 and last < rows and first <= last, `rows 0..{rows - 1}`)
		local columns = 0
		for row = first, last do
			local z0 = S.REBUILD_FROM + row * CH
			local depthZ = math.min(CH, S.SOUTH + APRON - z0)
			for col = c or -1, d or (S.EAST - S.WEST) // CH do -- one chunk past each side: the apron there too
				columns += writeChunk(S.WEST + col * CH, z0, depthZ)
				task.wait()
			end
		end
		return `rows {first}..{last} of {rows}: {columns} columns written`
	end

	if mode == "apron" then
		-- North, west and east of the terrain square (WorldTerrain) the water runs on under the client ocean, over sand
		-- at REEF_Y, as it does past SOUTH; from REBUILD_FROM south the rows above already reach past the sides.
		local function slab(x0: number, z0: number, x1: number, z1: number)
			for x = x0, x1 - 1, 2048 do
				local w = math.min(2048, x1 - x)
				local cx, cz, depth = x + w / 2, (z0 + z1) / 2, z1 - z0
				terrain:FillBlock(CFrame.new(cx, S.REEF_Y - 4, cz), Vector3.new(w, 8, depth), M.Sand)
				local h = S.SEA_Y - S.REEF_Y
				terrain:FillBlock(CFrame.new(cx, S.REEF_Y + h / 2, cz), Vector3.new(w, h, depth), M.Water)
			end
		end
		local edge = EDGE_APRON
		slab(S.WEST - edge, -S.HALF - edge, S.EAST + edge, -S.HALF)
		local function column(x0: number, x1: number, z0: number, z1: number)
			for z = z0, z1 - 1, 2048 do
				slab(x0, z, x1, math.min(z + 2048, z1))
				task.wait()
			end
		end
		-- beside the terrain square, then beside the Southern Sea rows (which reach one chunk past each side)
		local seaEnd = S.SOUTH + APRON
		column(S.WEST - edge, S.WEST, -S.HALF, S.REBUILD_FROM)
		column(S.WEST - edge, S.WEST - CH, S.REBUILD_FROM, seaEnd)
		column(S.EAST, S.EAST + edge, -S.HALF, S.REBUILD_FROM)
		column(S.EAST + CH, S.EAST + edge, S.REBUILD_FROM, seaEnd)
		return `apron: {edge} studs north, west and east`
	end

	if mode == "arch" or mode == "dress" then
		-- "arch" is this part alone: a step on a built map need not rebuild OpenWorld.Sea (and its far copies)
		-- the arch's crosspiece: overlapping blocks along one curve, thick where they grow out of the legs
		local legA, legB = S.ARCH.legs[1], S.ARCH.legs[2]
		local mid = (legA.c + legB.c) / 2
		local along = legB.c - legA.c
		-- clear the old box first, column by column from the ground's own top up (the legs' rock too, exactly as "rows"
		-- wrote it), so nothing of the box is left beside or on the legs and no leg rock is cut. A re-run, and a place
		-- that still has the straight block, end the same. One voxel of margin takes its half-filled cells too.
		local frame = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Y), Vector3.new(legB.c.X, 0, legB.c.Y))
		local halfWide = S.ARCH.lintelWidth / 2 + 4
		local halfLong = (along.Magnitude + legA.r + legB.r) / 2 + 4
		local low = math.floor((sea + S.ARCH.lintelBottom - 4) / RES) * RES
		local high = math.ceil((sea + S.ARCH.lintelTop + 4) / RES) * RES
		local reach = math.ceil((halfWide + halfLong) / RES) * RES
		for x = math.floor(mid.X / RES) * RES - reach + 2, mid.X + reach, RES do
			for z = math.floor(mid.Y / RES) * RES - reach + 2, mid.Y + reach, RES do
				local q = frame:PointToObjectSpace(Vector3.new(x, 0, z))
				local from = math.max(low, math.ceil(((S.groundAt(x, z)) - LIFT) / RES) * RES)
				if from < high and math.abs(q.X) <= halfWide and math.abs(q.Z) <= halfLong then
					terrain:FillBlock(CFrame.new(x, (from + high) / 2, z), Vector3.new(RES, high - from, RES), M.Air)
				end
			end
		end
		for i = 2, #LINTEL do
			local p, q = LINTEL[i - 1], LINTEL[i]
			local from = frame * Vector3.new(p[3], sea + p[2], -p[1])
			local to = frame * Vector3.new(q[3], sea + q[2], -q[1])
			-- 2 studs into both neighbours: on a curve like this the extra length lies inside them, never below them
			terrain:FillBlock(
				CFrame.lookAt((from + to) / 2, to) * CFrame.new(0, p[5] / 2, 0),
				Vector3.new(p[4], p[5], (to - from).Magnitude + 4),
				M.Slate
			)
		end
		if mode == "arch" then
			return `arch: {#LINTEL - 1} blocks`
		end

		local area = Kit.area("OpenWorld", "jackon-jn")
		local old = area:FindFirstChild("Sea")
		if old then
			old:Destroy()
		end
		local root = Kit.folder(area, "Sea")
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
		params.IgnoreWater = true
		local function groundY(p: Vector2): number
			local hit = workspace:Raycast(Vector3.new(p.X, 400, p.Y), PROBE, params)
			return if hit then hit.Position.Y else (S.groundAt(p.X, p.Y))
		end

		-- The Sunken Tome: an open book standing on its foot in the shallows, its two parchment pages in a V toward the
		-- mainland, leaning back, a crimson cover round each page, a ribbon and a gold clasp lit warm (read through haze).
		local tome = Kit.model(root, "SunkenTome")
		tome.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- seen from the beach, 1,500 studs away
		local face = Vector3.new(S.TOME.facing.X, 0, S.TOME.facing.Y).Unit
		local foot = Vector3.new(S.TOME.c.X, groundY(S.TOME.c) - 28, S.TOME.c.Y)
		local base = CFrame.lookAt(foot, foot + face) * CFrame.Angles(math.rad(16), 0, 0) -- local -Z faces the mainland
		local PAGE_W, H, OPEN = 124, 220, math.rad(38) -- taller than every stack (Fable Gate 1: overwhelm)
		for _, s in { 1, -1 } do
			local edge = Vector3.new(s * math.cos(OPEN), 0, -math.sin(OPEN)) -- spine to the page's outer edge
			local inside = Vector3.new(0, 1, 0):Cross(edge) * s -- the printed face, into the V
			local page = base * CFrame.fromMatrix(edge * (PAGE_W / 2) + Vector3.new(0, H / 2, 0), edge, Vector3.yAxis)
			Kit.part(tome, "Page", Vector3.new(PAGE_W, H, 8), page, "HPaper", true)
			local back = base
				* CFrame.fromMatrix(edge * (PAGE_W / 2) + Vector3.new(0, H / 2, 0) - inside * 7, edge, Vector3.yAxis)
			Kit.part(tome, "Cover", Vector3.new(PAGE_W + 12, H + 16, 6), back, "HCloth", true)
		end
		local spine = Kit.part(
			tome,
			"Spine",
			Vector3.new(H + 16, 24, 24),
			base * CFrame.new(0, H / 2, 8) * CFrame.Angles(0, 0, math.pi / 2),
			"HCloth",
			true
		)
		spine.Shape = Enum.PartType.Cylinder
		Kit.part(tome, "Ribbon", Vector3.new(8, 140, 0.8), base * CFrame.new(0, H - 60, -14), "BanCrimson", false)
		local clasp = Kit.part(tome, "Clasp", Vector3.new(24, 20, 24), base * CFrame.new(0, H + 16, 4), "HGold", false)
		Kit.light(clasp, Color3.fromRGB(255, 200, 120), 28, 2)

		-- The Driftwood wreck: a broken hull on its side on the key's south-east beach.
		local drift = S.ISLANDS[2]
		local wreckAt = drift.c + Vector2.new(drift.r * 0.6, drift.r * 0.55)
		local wreck = Kit.model(root, "Wreck")
		local hull = CFrame.new(wreckAt.X, groundY(wreckAt) + 3, wreckAt.Y) * CFrame.Angles(0, 0.6, math.rad(28))
		Kit.part(wreck, "Keel", Vector3.new(4, 4, 44), hull, "HTimber", true)
		for _, s in { 1, -1 } do
			Kit.part(wreck, "Side", Vector3.new(1.5, 10, 40), hull * CFrame.new(s * 6, 5, 0), "HTimber", true)
		end
		Kit.part(
			wreck,
			"Mast",
			Vector3.new(2, 30, 2),
			hull * CFrame.new(0, 14, -6) * CFrame.Angles(0.5, 0, 0),
			"HTimber",
			true
		)

		-- The broken pier: east of the Southern Shore waystone, out to surfable water; its far end has fallen in.
		local pier = Kit.model(root, "BrokenPier")
		local PIER_X, PIER_FROM, SPAN, SPANS = -220, 3826, 12, 8
		local deckY = S.SEA_Y + 5
		for i = 0, SPANS - 1 do
			local z = PIER_FROM + (i + 0.5) * SPAN
			Kit.part(pier, "Deck", Vector3.new(8, 1, SPAN - 0.4), CFrame.new(PIER_X, deckY, z), "HTimber", true)
			for _, dx in { -3.5, 3.5 } do
				local at = Vector2.new(PIER_X + dx, PIER_FROM + (i + 1) * SPAN)
				local ground = groundY(at)
				local post = CFrame.new(at.X, (ground + deckY) / 2, at.Y)
				Kit.part(pier, "Post", Vector3.new(1.2, deckY - ground, 1.2), post, "HTimber", true)
			end
		end
		local fallen = CFrame.new(PIER_X + 1, S.SEA_Y + 1, PIER_FROM + SPANS * SPAN + 16)
			* CFrame.Angles(math.rad(-18), 0.2, 0)
		Kit.part(pier, "Fallen", Vector3.new(8, 1, SPAN), fallen, "HTimber", true)

		-- Sea chests: the server pays each once (SeaTreasure); the client swings the lid open.
		for _, chest in S.CHESTS do
			local y = groundY(chest.at)
			local model = Kit.model(root, chest.id)
			local at = CFrame.new(chest.at.X, y, chest.at.Y)
			local body = Kit.part(model, "Body", Vector3.new(4, 2.4, 2.6), at * CFrame.new(0, 1.2, 0), "HTimber", true)
			local lid = Kit.part(model, "Lid", Vector3.new(4, 0.9, 2.6), at * CFrame.new(0, 2.85, 0), "HTimber", true)
			for _, dx in { -1.3, 1.3 } do
				Kit.part(model, "Band", Vector3.new(0.4, 3.4, 2.7), at * CFrame.new(dx, 1.7, 0), "HGold", false)
			end
			lid:SetAttribute("Hinge", Vector3.new(0, 0.45, 1.3)) -- lid-local, the back edge
			model.PrimaryPart = body
			local prompt = Instance.new("ProximityPrompt")
			prompt.KeyboardKeyCode = Enum.KeyCode.T
			prompt.ActionText = "Open"
			prompt.ObjectText = "Sea Chest"
			prompt.HoldDuration = 0.4
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = body
			Kit.tag(model, "SeaChest", { ChestId = chest.id })
		end
		return `lintel, Tome ({#tome:GetChildren()} parts), wreck, pier ({#pier:GetChildren()} parts), {#S.CHESTS} chests`
	end

	if mode == "check" then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
		params.IgnoreWater = true
		local worst, worstAt, n = 0, "", 0
		for x = -3600, 3600, 300 do
			for z = W.HALF + 100, S.SOUTH - 100, 300 do
				local hit = workspace:Raycast(Vector3.new(x, 400, z), PROBE, params)
				local want = (S.groundAt(x, z))
				local got = if hit then hit.Position.Y else -999
				n += 1
				if math.abs(got - want) > worst then
					worst, worstAt = math.abs(got - want), `({x}, {z}) want {math.floor(want)} got {math.floor(got)}`
				end
			end
		end
		-- "rows" rewrites the arch's lintel away and only "dress" fills it again
		local legA, legB = S.ARCH.legs[1], S.ARCH.legs[2]
		local mid = (legA.c + legB.c) / 2
		local lintel = workspace:Raycast(Vector3.new(mid.X, 400, mid.Y), Vector3.new(0, -600, 0), params)
		local lintelOk = lintel ~= nil and lintel.Position.Y > sea + S.ARCH.lintelBottom
		return `{n} samples, worst {math.floor(worst * 10) / 10} at {worstAt}; lintel {if lintelOk
			then "ok"
			else "MISSING: run dress"}`
	end
	error(`WorldSea: unknown mode {mode}`)
end
