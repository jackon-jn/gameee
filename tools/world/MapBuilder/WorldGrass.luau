--!strict
-- Grass repaint (Ice Guy review, 2026-12-22): Roblox's animated grass grows only on the Grass terrain material (docs:
-- parts/terrain), and a survey of the live terrain found Sylvana at 0% Grass and the meadows at 42%. In the meadows and
-- Sylvana realms, outside the hub square and inside the play square, every visible Ground or LeafyGrass voxel becomes
-- Grass under WorldTerrain's rule: Ground stays on dirt patches (patch noise > 0.3 on flat ground) and on banks
-- steeper than 45 degrees, LeafyGrass stays in its noise patches, and roads, ravines, mud and sand are left alone.
-- Only surface materials change, never shapes. Safe to run again (a second run changes nothing).
-- Run in Edit, in row bands so no call runs long (rows of 128-stud chunks, north to south):
--   return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldGrass", "rows", 0, 14)
--   WorldGrass "count" a b      -- the same walk, writes nothing, returns what it would change
local M = Enum.Material
local RES, CHUNK = 4, 128
local GRASS_SLOPE = 1 -- WorldTerrain.GRASS_SLOPE: rise over run, 45 degrees
local FLAT = 0.7 -- WorldTerrain: below this a cell is flat ground (where dirt patches lie)
local DIRT_PATCH = 0.3 -- WorldTerrain: flat ground with patch noise above this is a Ground patch
local LEAFY_PATCH: { [string]: number } = { meadows = -0.35, sylvana = -0.25 } -- WorldTerrain.LEAFY_PATCH

return function(Kit: any, mode: string?, a: number?, b: number?): string
	local H = (require :: any)(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local HL = Kit.shared("HubLayout")
	local T = workspace.Terrain
	local HUB = HL.HALF + 2 -- WorldTerrain never rewrites the hub square, nor does this
	local PLAY = W.PLAY_HALF
	local write = mode ~= "count"
	local rows = math.ceil(2 * PLAY / CHUNK)
	local r0, r1 = a or 0, math.min(b or rows - 1, rows - 1)

	local cells, columns, chunks = 0, 0, 0
	for row = r0, r1 do
		local z0 = -PLAY + row * CHUNK
		for x0 = -PLAY, PLAY - 1, CHUNK do
			-- the chunk's realms and height band, sampled every 16 studs
			local grassy, lo, hi = false, math.huge, -math.huge
			for sx = x0, x0 + CHUNK, 16 do
				for sz = z0, z0 + CHUNK, 16 do
					local realm = H.realm(sx, sz)
					if LEAFY_PATCH[realm] and (math.abs(sx) >= HUB or math.abs(sz) >= HUB) then
						grassy = true
					end
					local h = H.sample(sx, sz)
					lo, hi = math.min(lo, h), math.max(hi, h)
				end
			end
			if not grassy then
				continue
			end
			local region = Region3.new(
				Vector3.new(x0 - RES, lo - 40, z0 - RES),
				Vector3.new(x0 + CHUNK + RES, hi + 40, z0 + CHUNK + RES)
			):ExpandToGrid(RES)
			local min = region.CFrame.Position - region.Size / 2
			local mats, occ = T:ReadVoxels(region, RES)
			local nx, ny, nz = mats.Size.X, mats.Size.Y, mats.Size.Z
			-- per column: first voxel with any terrain, first mostly-solid voxel and the surface height in voxels
			local surf: { { number } }, solid: { { number } }, height: { { number } } = {}, {}, {}
			for i = 1, nx do
				surf[i], solid[i], height[i] = {}, {}, {}
				for k = 1, nz do
					surf[i][k], solid[i][k], height[i][k] = 0, 0, 0
					for j = ny, 1, -1 do
						local o = occ[i][j][k]
						if o > 0 and surf[i][k] == 0 and mats[i][j][k] ~= M.Water then
							surf[i][k] = j
						end
						if o > 0.4 then
							solid[i][k], height[i][k] = j, j - 1 + o
							break
						end
					end
				end
			end
			local dirty = false
			for i = 2, nx - 1 do
				for k = 2, nz - 1 do
					local top = surf[i][k]
					local x, z = min.X + (i - 0.5) * RES, min.Z + (k - 0.5) * RES
					local realm = if top > 0 then H.realm(x, z) else ""
					local leafyAt = LEAFY_PATCH[realm]
					if
						leafyAt
						and (math.abs(x) >= HUB or math.abs(z) >= HUB)
						and math.max(math.abs(x), math.abs(z)) <= PLAY
					then
						local kind = select(4, H.sample(x, z))
						if kind == H.S_PLAIN or kind == H.S_FOREST then
							local slope = math.max(
								math.abs(height[i + 1][k] - height[i - 1][k]),
								math.abs(height[i][k + 1] - height[i][k - 1])
							) / 2
							local patch = math.noise(x / 70, z / 70, 3.3) -- WorldTerrain's patch field
							local keepGround = slope > GRASS_SLOPE or (slope < FLAT and patch > DIRT_PATCH)
							local keepLeafy = patch < leafyAt
							local low = math.min(
								solid[i + 1][k],
								solid[i - 1][k],
								solid[i][k + 1],
								solid[i][k - 1],
								solid[i][k] - 1
							)
							local changedHere = false
							for j = top, math.max(low - 1, 1), -1 do
								local m = mats[i][j][k]
								if
									occ[i][j][k] > 0
									and ((m == M.Ground and not keepGround) or (m == M.LeafyGrass and not keepLeafy))
								then
									mats[i][j][k] = M.Grass
									cells += 1
									changedHere = true
								end
							end
							if changedHere then
								columns += 1
								dirty = true
							end
						end
					end
				end
			end
			if dirty and write then
				T:WriteVoxels(region, RES, mats, occ)
			end
			chunks += 1
			task.wait()
		end
	end
	local verb = if write then "repainted" else "would repaint"
	return `{verb} {cells} voxels in {columns} columns to Grass ({chunks} chunks, rows {r0}-{r1} of {rows})`
end
