--!strict
-- Overworld terrain: 8,192 x 8,192 studs written as 256-stud chunks from WorldHeight (surface shell only: rock
-- DEPTH studs under the ground, empty below). The hub square (HubLayout.HALF) is never rewritten: its terrain and
-- the materials HubGround paints on it are kept. Run in Edit through MapBuilder, in pieces so no call runs long:
--   WorldTerrain "clear"        -- wipes all terrain except the hub square (run first, before WorldUnderground)
--   WorldTerrain "rows" a b     -- chunk rows a..b of 32 (rows run north to south)
--   WorldTerrain "rows" a b "cols" c d   -- only chunk columns c..d of those rows (columns run west to east)
--   WorldTerrain "dress"        -- the waterfall sheets of WorldLayout.FALLS
--   WorldTerrain "check"        -- the village's ground by raycast, against WorldHeight
-- Rows written over the two caves of CaveLayout fill their mouths in: run WorldCaves again after them.
local M = Enum.Material
local RES = 4
local CH = 256 -- chunk edge, studs
local NODE = 8 -- height is sampled every NODE studs and interpolated between (two voxel columns per node cell)
local NN = CH // NODE + 1
local COLS = CH // RES
local DEPTH = 20 -- rock under the surface; empty below (deeper on a slope, so neighbouring columns overlap)
local DEEP = 8 -- cells deeper than this under the surface turn to rock (cliff faces)
local LIFT = 2 -- Roblox draws a full voxel ~2 studs above its top (measured in Studio)
local STALE = 800 -- a rewrite can lower the ground: this much above the chunk's new top is cleared to air
local HUB_Y0, HUB_Y1 = -64, 320 -- the hub's terrain lies between these (measured -32..232 on 2026-12-16)
-- Shorelines terrain keeps a cell's solid and its water apart: Water written through WriteVoxels over old ground left
-- the ground in place (a sand strip across the west sea after a rebuild, seen in Studio), so the channels are written
local CHANNELS = { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }

-- Realm palettes: flat ground, a second patch material, slopes, and cliffs.
-- Roblox's animated grass grows only on Grass (docs: parts/terrain), so the meadows and Sylvana grow Grass on their
-- flats and on slopes (the meadows up to Kit.grassSlope, Sylvana up to GRASS_SLOPE), keeping LeafyGrass only in noise
-- patches and Ground in dirt patches and on Sylvana's steeper banks. WorldGrass repaints an existing terrain with the
-- same rule.
local REALM: { [string]: { flat: Enum.Material, patch: Enum.Material, slope: Enum.Material, cliff: Enum.Material } } = {
	meadows = { flat = M.Grass, patch = M.Ground, slope = M.Rock, cliff = M.Rock },
	solarian = { flat = M.Limestone, patch = M.Sandstone, slope = M.Sandstone, cliff = M.Limestone },
	sylvana = { flat = M.Grass, patch = M.Ground, slope = M.Ground, cliff = M.Rock },
	noctis = { flat = M.Mud, patch = M.Slate, slope = M.Slate, cliff = M.Slate },
	draconic = { flat = M.Basalt, patch = M.Asphalt, slope = M.Basalt, cliff = M.Basalt },
}
-- Sand reads as floor, Sandstone and Limestone as wall: the Plateau builder repaints both gold by that split.
local PLATEAU = { flat = M.Sand, patch = M.Sand, slope = M.Sandstone, cliff = M.Limestone }
local GRASSY = { [REALM.meadows] = true, [REALM.sylvana] = true }
local GRASS_SLOPE = 1 -- rise over run (45 degrees): Sylvana grows Grass on slopes up to this
local SNOW_Y = 420 -- no grass above it
local LEAFY_PATCH = { [REALM.meadows] = -0.35, [REALM.sylvana] = -0.25 } -- patch noise below this stays LeafyGrass

return function(Kit: any, mode: string?, a: number?, b: number?, word: string?, colA: number?, colB: number?): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local HL = Kit.shared("HubLayout")
	local terrain = workspace.Terrain
	local HALF = W.HALF
	local ROWS = 2 * HALF // CH
	local HUB = HL.HALF + 2 -- voxel columns whose centre lies inside keep the hub's terrain

	if mode == "clear" then
		-- copy the hub square, clear everything, paste it back (one call, so nothing edits it in between)
		local c0 = Vector3int16.new(-HUB // RES - 2, HUB_Y0 // RES, -HUB // RES - 2)
		local c1 = Vector3int16.new(HUB // RES + 1, HUB_Y1 // RES - 1, HUB // RES + 1)
		local probe = Region3.new(Vector3.new(-200, HUB_Y0, 100), Vector3.new(-196, HUB_Y1, 104))
		local _, before = terrain:ReadVoxels(probe, RES)
		local saved = terrain:CopyRegion(Region3int16.new(c0, c1))
		terrain:Clear()
		terrain:PasteRegion(saved, c0, true)
		local _, after = terrain:ReadVoxels(probe, RES)
		local same = true
		for j = 1, before.Size.Y do
			same = same and math.abs(before[1][j][1] - after[1][j][1]) < 0.01
		end
		return `terrain cleared outside the hub square; hub kept: {same}`
	end

	if mode == "check" then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain }
		local out: { string } = {}
		for _, p in
			{
				Vector2.new(0, 60), -- the Common
				Vector2.new(-250, -220), -- north-west terrace
				Vector2.new(390, -91), -- guild hall terrace
				Vector2.new(300, 300), -- playground
				Vector2.new(-300, 500), -- south slope
				Vector2.new(0, -540), -- cliff top
				Vector2.new(800, 0), -- the meadow east of the hub
				Vector2.new(0, 800), -- the meadow south of the hub
			}
		do
			local hit = workspace:Raycast(Vector3.new(p.X, 900, p.Y), Vector3.new(0, -1200, 0), params)
			local want = (H.sample(p.X, p.Y))
			table.insert(
				out,
				string.format("(%d,%d)=%.2f want %.2f", p.X, p.Y, if hit then hit.Position.Y else -999, want)
			)
		end
		return table.concat(out, " ")
	end

	if mode == "dress" then
		local area = Kit.area("OpenWorld", "jackon-jn")
		local pois = Kit.folder(area, "POIs")
		local old = pois:FindFirstChild("GreatWaterfall")
		if old then
			old:Destroy()
		end
		local falls = pois:FindFirstChild("Falls")
		if falls then
			falls:Destroy()
		end
		falls = Kit.folder(pois, "Falls")
		local out: { string } = {}
		for _, f in W.FALLS do
			local model = Kit.model(falls, f.id)
			local function at(p: Vector2): Vector3
				return Vector3.new(p.X, H.sample(p.X, p.Y) + 1.2, p.Y)
			end
			local top, bottom = at(f.top), at(f.bottom)
			local mid = (top + bottom) / 2
			local length = (top - bottom).Magnitude
			local sheet =
				Kit.part(model, "Sheet", Vector3.new(f.width, 0.6, length), CFrame.lookAt(mid, bottom), "Water", false)
			sheet.Transparency = 0.35
			sheet.Material = Enum.Material.Glass
			sheet.Color = Color3.fromRGB(200, 235, 255)
			local mist = Instance.new("ParticleEmitter")
			mist.Rate = 40
			mist.Lifetime = NumberRange.new(2, 4)
			mist.Speed = NumberRange.new(4, 9)
			mist.SpreadAngle = Vector2.new(60, 60)
			mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 28) })
			mist.Transparency =
				NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
			mist.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
			mist.LightEmission = 0.3
			mist.Parent = sheet
			table.insert(out, `{f.id} {math.round(top.Y - bottom.Y)} high`)
		end
		return "falls: " .. table.concat(out, ", ")
	end

	assert(mode == "rows" and a and b, "WorldTerrain: mode clear | rows a b [cols c d] | dress | check")
	assert(word == nil or (word == "cols" and colA and colB), "WorldTerrain: rows a b cols c d")

	-- plazas: Pavement inside the castle's and the sanctum's pads
	local plazas = {}
	for _, pad in W.PADS do
		if pad.id == "Castle" or pad.id == "Solarian" then
			table.insert(plazas, { x = pad.c.X, z = pad.c.Y, r2 = (pad.r * 0.85) ^ 2 })
		end
	end

	-- the parts of a rectangle outside the hub square
	local function outsideHub(x0: number, z0: number, x1: number, z1: number): { { number } }
		if x1 <= -HUB or x0 >= HUB or z1 <= -HUB or z0 >= HUB then
			return { { x0, z0, x1, z1 } }
		end
		local out = {}
		if z0 < -HUB then
			table.insert(out, { x0, z0, x1, -HUB })
		end
		if z1 > HUB then
			table.insert(out, { x0, HUB, x1, z1 })
		end
		local za, zb = math.max(z0, -HUB), math.min(z1, HUB)
		if x0 < -HUB then
			table.insert(out, { x0, za, -HUB, zb })
		end
		if x1 > HUB then
			table.insert(out, { HUB, za, x1, zb })
		end
		return out
	end

	local col0, col1 = math.max(colA or 1, 1), math.min(colB or ROWS, ROWS)
	local hN, liqN, kindN, surfN, realmN = {}, {}, {}, {}, {}
	local chunks, kept = 0, 0
	for row = math.max(a, 1), math.min(b, ROWS) do
		for col = col0, col1 do
			local x0, z0 = -HALF + (col - 1) * CH, -HALF + (row - 1) * CH
			local rects = outsideHub(x0, z0, x0 + CH, z0 + CH)
			if #rects == 0 then
				kept += 1
				continue -- wholly inside the hub
			end
			local lo, hi = math.huge, -math.huge
			for i = 0, NN - 1 do
				for j = 0, NN - 1 do
					local x, z = x0 + i * NODE, z0 + j * NODE
					local h, liq, kind, surf = H.sample(x, z)
					local idx = i * NN + j + 1
					hN[idx], liqN[idx], kindN[idx], surfN[idx] = h, liq, kind, surf
					realmN[idx] = H.realm(x, z)
					lo = math.min(lo, h)
					hi = math.max(hi, h, liq)
				end
			end
			local yMin = math.floor((lo - DEPTH) / RES) * RES
			local yMax = math.ceil((hi + 8) / RES) * RES
			local touchesHub = not (x0 + CH <= -HUB or x0 >= HUB or z0 + CH <= -HUB or z0 >= HUB)
			if touchesHub then
				yMin, yMax = math.min(yMin, HUB_Y0), math.max(yMax, HUB_Y1)
			end
			local ny = (yMax - yMin) // RES
			local region = Region3.new(Vector3.new(x0, yMin, z0), Vector3.new(x0 + CH, yMax, z0 + CH))
			local old
			if touchesHub then
				old = terrain:ReadVoxelChannels(region, RES, CHANNELS)
			end
			local mats, occs, liqs = {}, {}, {}
			for i = 1, COLS do
				local mi, oi, li = {}, {}, {}
				for j = 1, ny do
					mi[j], oi[j], li[j] = {}, {}, {}
				end
				mats[i], occs[i], liqs[i] = mi, oi, li
			end
			for ci = 0, COLS - 1 do
				local na = ci // 2
				local fx = (ci % 2) * 0.5 + 0.25
				local nearA = na + (if fx >= 0.5 then 1 else 0)
				local mi, oi, li = mats[ci + 1], occs[ci + 1], liqs[ci + 1]
				for cj = 0, COLS - 1 do
					local x, z = x0 + ci * RES + 2, z0 + cj * RES + 2
					if old and math.abs(x) < HUB and math.abs(z) < HUB then
						for j = 1, ny do
							mi[j][cj + 1] = old.SolidMaterial[ci + 1][j][cj + 1]
							oi[j][cj + 1] = old.SolidOccupancy[ci + 1][j][cj + 1]
							li[j][cj + 1] = old.LiquidOccupancy[ci + 1][j][cj + 1]
						end
						continue
					end
					local nb = cj // 2
					local fz = (cj % 2) * 0.5 + 0.25
					local i00 = na * NN + nb + 1
					local h00, h10, h01, h11 = hN[i00], hN[i00 + NN], hN[i00 + 1], hN[i00 + NN + 1]
					local h = (h00 * (1 - fx) + h10 * fx) * (1 - fz) + (h01 * (1 - fx) + h11 * fx) * fz
					local nidx = nearA * NN + nb + (if fz >= 0.5 then 1 else 0) + 1
					local liq, liqKind, surf = liqN[nidx], kindN[nidx], surfN[nidx]
					local pal = if surf == H.S_PLATEAU then PLATEAU else REALM[realmN[nidx]] or REALM.meadows
					local slope = math.max(
						math.abs(h10 - h00),
						math.abs(h01 - h00),
						math.abs(h11 - h01),
						math.abs(h11 - h10)
					) / NODE
					local sq = math.max(math.abs(x), math.abs(z))
					local patch = math.noise(x / 70, z / 70, 3.3)
					local green = if pal == REALM.meadows then Kit.grassSlope(x, z) else GRASS_SLOPE
					local cliff = if pal == REALM.meadows and h <= SNOW_Y then green else 1.15
					local top: Enum.Material
					if surf == H.S_ROAD then
						-- tufts between the stones; leafy ones read as dark green blots on a meadow road
						local tuft = if pal == REALM.meadows then M.Grass else M.LeafyGrass
						top = if math.noise(x / 14, z / 14, 7.1) > 0.35 then tuft else M.Cobblestone
					elseif surf == H.S_CRACKED then
						top = M.CrackedLava
					elseif surf == H.S_BASALT then
						top = if slope > 1.4 then M.Rock else M.Basalt
					elseif surf == H.S_MUD then
						top = M.Mud
					elseif surf == H.S_SAND then
						top = M.Sand
					elseif surf == H.S_RAVINE then
						top = if slope > 0.9 then pal.cliff else M.Ground
					elseif sq > W.PLAY_HALF then
						top = if h > 330 and slope < 1.3 then M.Snow elseif slope > 1.2 then M.Slate else M.Rock
					elseif slope > cliff then
						top = pal.cliff
					elseif h > SNOW_Y and slope < 0.9 then
						top = M.Snow
					elseif slope > 0.7 then
						top = if GRASSY[pal] and slope <= green and h <= SNOW_Y then M.Grass else pal.slope
					else
						top = pal.flat
						for _, p in plazas do
							if (x - p.x) ^ 2 + (z - p.z) ^ 2 < p.r2 then
								top = M.Pavement
							end
						end
						-- the meadows are one green but for the floor of a wood (WorldGrass)
						local clean = pal == REALM.meadows and (surf == H.S_PLAIN or not Kit.woodFloor(x, z, slope))
						if top == pal.flat and not clean then
							if pal == REALM.draconic and math.noise(x / 50, z / 50, 9.1) > 0.45 then
								top = M.CrackedLava
							elseif if pal.patch == M.Ground then Kit.dirtPatch(x, z, patch) else patch > 0.3 then
								top = pal.patch
							elseif GRASSY[pal] and patch < LEAFY_PATCH[pal] then
								top = M.LeafyGrass
							end
						end
					end
					-- reach below the next column's top: a fixed depth left open slits between steep cliff columns
					local depth = math.max(DEPTH, slope * RES + 8)
					for j = 1, ny do
						local yb = yMin + (j - 1) * RES
						local mat, occ = top, 1
						local below = h - (yb + RES)
						if below > depth then
							mat, occ = M.Air, 0
						else
							occ = math.clamp((h - LIFT - yb) / RES, 0, 1)
							if below > DEEP then
								mat = pal.cliff
							end
						end
						if liq > yb and occ < 0.5 then
							mat = if liqKind == H.LAVA then M.CrackedLava else M.Water
							occ = math.clamp((liq - yb) / RES, 0, 1)
						elseif occ <= 0 then
							mat = M.Air
						end
						if mat == M.Water then
							mi[j][cj + 1], oi[j][cj + 1], li[j][cj + 1] = M.Air, 0, occ
						else
							mi[j][cj + 1], oi[j][cj + 1], li[j][cj + 1] = mat, occ, 0
						end
					end
				end
			end
			terrain:WriteVoxelChannels(
				region,
				RES,
				{ SolidMaterial = mats, SolidOccupancy = occs, LiquidOccupancy = liqs }
			)
			for _, r in outsideHub(x0, z0, x0 + CH, z0 + CH) do
				terrain:FillBlock(
					CFrame.new((r[1] + r[3]) / 2, yMax + STALE / 2, (r[2] + r[4]) / 2),
					Vector3.new(r[3] - r[1], STALE, r[4] - r[2]),
					M.Air
				)
			end
			chunks += 1
			if chunks % 2 == 0 then
				task.wait()
			end
		end
	end
	return `rows {a}-{b} cols {col0}-{col1}: {chunks} chunks written, {kept} inside the hub kept`
end
