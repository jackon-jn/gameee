--!strict
-- Overworld terrain: 12,288 x 12,288 studs written as 256-stud chunks from WorldHeight (surface shell only: rock
-- DEPTH studs under the ground, empty below). Run in Edit through MapBuilder, in pieces so no call runs long:
--   WorldTerrain "clear"        -- wipes ALL terrain (run first, before the pockets of WorldUnderground)
--   WorldTerrain "rows" a b     -- chunk rows a..b of 48 (rows run north to south)
--   WorldTerrain "rows" a b "cols" c d   -- only chunk columns c..d of those rows (columns run west to east)
--   WorldTerrain "dress"        -- the Great Waterfall sheet on the castle cliff
--   WorldTerrain "check"        -- the village's ground by raycast, against WorldHeight
local M = Enum.Material
local RES = 4
local CH = 256 -- chunk edge, studs
local NODE = 8 -- height is sampled every NODE studs and interpolated between (two voxel columns per node cell)
local NN = CH // NODE + 1
local COLS = CH // RES
local DEPTH = 20 -- rock under the surface; empty below
local DEEP = 8 -- cells deeper than this under the surface turn to rock (cliff faces)
local LIFT = 2 -- Roblox draws a full voxel ~2 studs above its top (measured in aev_terrain)
local ROWS = 48
local STALE = 600 -- a rewrite can lower the ground: this much above the chunk's new top is cleared to air

return function(Kit: any, mode: string?, a: number?, b: number?, word: string?, colA: number?, colB: number?): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local terrain = workspace.Terrain
	local HALF = W.HALF

	if mode == "clear" then
		terrain:Clear()
		return "terrain cleared"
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
			}
		do
			local hit = workspace:Raycast(Vector3.new(p.X, 700, p.Y), Vector3.new(0, -1000, 0), params)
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
		local model = Kit.model(pois, "GreatWaterfall")
		local castle, fall = W.POI.castle, W.POI.greatWaterfall
		local dir = (fall - castle).Unit
		local function at(d: number): Vector3
			local p = castle + dir * d
			local h = H.sample(p.X, p.Y)
			return Vector3.new(p.X, h + 1.2, p.Y)
		end
		local top, bottom = at(188), at(290)
		local mid = (top + bottom) / 2
		local length = (top - bottom).Magnitude
		local sheet = Kit.part(model, "Sheet", Vector3.new(34, 0.6, length), CFrame.lookAt(mid, bottom), "Water", false)
		sheet.Transparency = 0.35
		sheet.Material = Enum.Material.Glass
		sheet.Color = Color3.fromRGB(200, 235, 255)
		local mist = Instance.new("ParticleEmitter")
		mist.Rate = 40
		mist.Lifetime = NumberRange.new(2, 4)
		mist.Speed = NumberRange.new(4, 9)
		mist.SpreadAngle = Vector2.new(60, 60)
		mist.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 28) })
		mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
		mist.Color = ColorSequence.new(Color3.fromRGB(235, 245, 255))
		mist.LightEmission = 0.3
		mist.Parent = sheet
		sheet.Parent = model
		return `waterfall sheet {math.round(length)} studs long`
	end

	assert(mode == "rows" and a and b, "WorldTerrain: mode clear | rows a b [cols c d] | dress | check")
	assert(word == nil or (word == "cols" and colA and colB), "WorldTerrain: rows a b cols c d")
	local col0, col1 = math.max(colA or 1, 1), math.min(colB or ROWS, ROWS)
	local hN, liqN, kindN, surfN = {}, {}, {}, {}
	local chunks = 0
	for row = math.max(a, 1), math.min(b, ROWS) do
		for col = col0, col1 do
			local x0, z0 = -HALF + (col - 1) * CH, -HALF + (row - 1) * CH
			local lo, hi = math.huge, -math.huge
			for i = 0, NN - 1 do
				for j = 0, NN - 1 do
					local h, liq, kind, surf = H.sample(x0 + i * NODE, z0 + j * NODE)
					local idx = i * NN + j + 1
					hN[idx], liqN[idx], kindN[idx], surfN[idx] = h, liq, kind, surf
					lo = math.min(lo, h)
					hi = math.max(hi, h, liq)
				end
			end
			local yMin = math.floor((lo - DEPTH) / RES) * RES
			local yMax = math.ceil((hi + 8) / RES) * RES
			local ny = (yMax - yMin) // RES
			local mats, occs = {}, {}
			for i = 1, COLS do
				local mi, oi = {}, {}
				for j = 1, ny do
					mi[j], oi[j] = {}, {}
				end
				mats[i], occs[i] = mi, oi
			end
			for ci = 0, COLS - 1 do
				local na = ci // 2
				local fx = (ci % 2) * 0.5 + 0.25
				local nearA = na + (if fx >= 0.5 then 1 else 0)
				local mi, oi = mats[ci + 1], occs[ci + 1]
				for cj = 0, COLS - 1 do
					local nb = cj // 2
					local fz = (cj % 2) * 0.5 + 0.25
					local i00 = na * NN + nb + 1
					local h00, h10, h01, h11 = hN[i00], hN[i00 + NN], hN[i00 + 1], hN[i00 + NN + 1]
					local h = (h00 * (1 - fx) + h10 * fx) * (1 - fz) + (h01 * (1 - fx) + h11 * fx) * fz
					local nidx = nearA * NN + nb + (if fz >= 0.5 then 1 else 0) + 1
					local liq, liqKind, surf = liqN[nidx], kindN[nidx], surfN[nidx]
					local slope = math.max(
						math.abs(h10 - h00),
						math.abs(h01 - h00),
						math.abs(h11 - h01),
						math.abs(h11 - h10)
					) / NODE
					local x, z = x0 + ci * RES + 2, z0 + cj * RES + 2
					local sq = math.max(math.abs(x), math.abs(z))
					local top: Enum.Material
					if surf == H.S_CRACKED then
						top = M.CrackedLava
					elseif surf == H.S_BASALT then
						top = if slope > 1.4 then M.Rock else M.Basalt
					elseif surf == H.S_MUD then
						top = M.Mud
					elseif surf == H.S_SAND then
						top = M.Sand
					elseif sq > W.PLAY_HALF then
						top = if h > 330 and slope < 1.3 then M.Snow elseif slope > 1.2 then M.Slate else M.Rock
					elseif slope > 1.15 then
						top = M.Rock
					elseif h > 300 then
						top = if slope < 0.9 then M.Snow else M.Slate
					elseif sq > 560 and (surf == H.S_ROAD or slope > 0.8 or h > 210) then
						top = M.Ground
					elseif sq > 560 and (surf == H.S_FOREST or math.noise(x / 60, z / 60, 3.3) > 0.2) then
						top = M.LeafyGrass
					else
						top = M.Grass
					end
					for j = 1, ny do
						local yb = yMin + (j - 1) * RES
						local mat, occ = top, 1
						local below = h - (yb + RES)
						if below > DEPTH then
							mat, occ = M.Air, 0
						else
							occ = math.clamp((h - LIFT - yb) / RES, 0, 1)
							if below > DEEP then
								mat = M.Rock
							end
						end
						if liq > yb and occ < 0.5 then
							mat = if liqKind == 2 then M.CrackedLava else M.Water
							occ = math.clamp((liq - yb) / RES, 0, 1)
						elseif occ <= 0 then
							mat = M.Air
						end
						mi[j][cj + 1], oi[j][cj + 1] = mat, occ
					end
				end
			end
			local lo3 = Vector3.new(x0, yMin, z0)
			terrain:WriteVoxels(Region3.new(lo3, lo3 + Vector3.new(CH, ny * RES, CH)), RES, mats, occs)
			terrain:FillBlock(CFrame.new(x0 + CH / 2, yMax + STALE / 2, z0 + CH / 2), Vector3.new(CH, STALE, CH), M.Air)
			chunks += 1
			if chunks % 2 == 0 then
				task.wait()
			end
		end
	end
	return `rows {a}-{b} cols {col0}-{col1}: {chunks} chunks`
end
