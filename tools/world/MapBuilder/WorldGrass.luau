--!strict
-- Grass repaint (Ice Guy review, 2026-12-22): Roblox's animated grass grows only on the Grass terrain material (docs:
-- parts/terrain), and a survey of the live terrain found Sylvana at 0% Grass and the meadows at 42%. In the meadows and
-- Sylvana realms, outside the hub square and inside the play square, every visible Ground or LeafyGrass voxel becomes
-- Grass under WorldTerrain's rule: Ground stays on dirt patches (Kit.dirtPatch, on flat ground) and on steep banks
-- (past Kit.grassSlope in the meadows, 45 degrees in Sylvana), LeafyGrass stays in its noise patches, and roads,
-- ravines, mud and sand are left alone.
-- Only the SolidMaterial channel is written (occupancy and water stay as they are), so shapes and shorelines never
-- change. Safe to run again (a second run changes nothing). Above the snow line (SNOW_Y) nothing is repainted.
-- The meadows are stricter: their patches stay only on the flat floor of a wood (Kit.woodFloor), steep earth turns to Rock.
-- WorldTerrain stays the source of truth: it measures slope per 8-stud node, this pass per 4-stud voxel, so a later
-- WorldTerrain rebuild can repaint a few borderline columns (bank feet, road edges) the other way.
-- Run in Edit, in row bands so no call runs long (rows of 128-stud chunks, 1 = north edge, as in WorldTerrain):
--   return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("WorldGrass", "rows", 1, 20)
--   WorldGrass "count" a b      -- the same walk, writes nothing, returns what it would change
--   WorldGrass "hills" a b      -- only the meadows' slopes past 45 degrees, bare Rock included: turns the grey hills of
--                                  an older terrain green and leaves every painted square and trail on flat ground
--                                  alone. Run ArrivalTerrain after it: a written chunk loses its lime grass slot.
local M = Enum.Material
local RES, CHUNK = 4, 128
local GRASS_SLOPE = 1 -- WorldTerrain.GRASS_SLOPE: rise over run, 45 degrees
local NEAR = 8 -- "hills": studs a surface may lie off WorldHeight; more is a cave mouth or something built there
local FLAT = 0.7 -- WorldTerrain: below this a cell is flat ground (where dirt patches lie)
local LEAFY_PATCH: { [string]: number } = { meadows = -0.35, sylvana = -0.25 } -- WorldTerrain.LEAFY_PATCH
local SNOW_Y = 420 -- WorldTerrain: Snow above this height

return function(Kit: any, mode: string?, a: number?, b: number?): string
	local H = (require :: any)(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local HL = Kit.shared("HubLayout")
	local P = Kit.shared("PlateauLayout")
	local T = workspace.Terrain
	local HUB = HL.HALF + 2 -- WorldTerrain never rewrites the hub square, nor does this
	local PLAY = W.PLAY_HALF
	assert(mode == "rows" or mode == "count" or mode == "hills", 'WorldGrass mode is "rows", "count" or "hills"')
	local write, hills = mode ~= "count", mode == "hills"
	local rows = math.ceil(2 * PLAY / CHUNK)
	local r0, r1 = math.max(a or 1, 1), math.min(b or rows, rows)

	local cells, columns, chunks = 0, 0, 0
	for row = r0, r1 do
		local z0 = -PLAY + (row - 1) * CHUNK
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
			local channels = T:ReadVoxelChannels(region, RES, { "SolidMaterial", "SolidOccupancy" })
			local mats, occ = channels.SolidMaterial, channels.SolidOccupancy
			local nx, ny, nz = #mats, #mats[1], #mats[1][1]
			-- per column: first voxel with any solid, first mostly-solid voxel and the surface height in voxels
			local surf: { { number } }, solid: { { number } }, height: { { number } } = {}, {}, {}
			for i = 1, nx do
				surf[i], solid[i], height[i] = {}, {}, {}
				for k = 1, nz do
					surf[i][k], solid[i][k], height[i][k] = 0, 0, 0
					for j = ny, 1, -1 do
						local o = occ[i][j][k]
						if o > 0 and surf[i][k] == 0 then
							surf[i][k] = j
						end
						if o > 0.4 then
							solid[i][k], height[i][k] = j, j - 1 + o
							break
						end
					end
				end
			end
			for i = 2, nx - 1 do
				for k = 2, nz - 1 do
					local top = surf[i][k]
					local x, z = min.X + (i - 0.5) * RES, min.Z + (k - 0.5) * RES
					local realm = if top > 0 and min.Y + top * RES <= SNOW_Y then H.realm(x, z) else ""
					local leafyAt = LEAFY_PATCH[realm]
					if
						leafyAt
						and (math.abs(x) >= HUB or math.abs(z) >= HUB)
						and math.max(math.abs(x), math.abs(z)) <= PLAY
						and P.weight(x, z) <= 0.5
					then
						local model, _, _, kind = H.sample(x, z)
						if kind == H.S_PLAIN or kind == H.S_FOREST then
							local slope = math.max(
								math.abs(height[i + 1][k] - height[i - 1][k]),
								math.abs(height[i][k + 1] - height[i][k - 1])
							) / 2
							local patch = math.noise(x / 70, z / 70, 3.3) -- WorldTerrain's patch field
							local keepGround = slope > GRASS_SLOPE or (slope < FLAT and Kit.dirtPatch(x, z, patch))
							local keepLeafy = patch < leafyAt
							-- the meadows are one green but for the floor of a wood, and steep earth there is rock: the
							-- patches read as stains, the banks as orange blotches (seen in Play, 2026-12-28)
							local bare = M.Grass
							if realm == "meadows" then
								if kind == H.S_PLAIN or not Kit.woodFloor(x, z, slope) then
									keepGround, keepLeafy = false, false
								end
								-- Kit.grassSlope comes with the environment lane's branch: how steep its hills stay green
								if slope > (if Kit.grassSlope then Kit.grassSlope(x, z) else GRASS_SLOPE) then
									bare = M.Rock
								end
							end
							local turned: { [Enum.Material]: boolean } = {}
							local low = math.min(
								solid[i + 1][k],
								solid[i - 1][k],
								solid[i][k + 1],
								solid[i][k - 1],
								solid[i][k] - 1
							)
							local changedHere = false
							local bank = realm == "meadows" and slope > GRASS_SLOPE
							local green = bank and slope <= Kit.grassSlope(x, z)
							local skip = hills and not (bank and math.abs(min.Y + height[i][k] * RES - model) <= NEAR)
							for j = top, math.max(low - 1, 1), -1 do
								local m = mats[i][j][k]
								if
									occ[i][j][k] > 0
									and not skip
									and (
										(m == M.Ground and (green or not keepGround))
										or (m == M.LeafyGrass and not keepLeafy)
										or (hills and green and m == M.Rock)
									)
								then
									turned[m] = true
									cells += 1
									changedHere = true
								end
							end
							if changedHere then
								columns += 1
							end
							-- by column, not by chunk: painted slots read as Grass here and a written chunk would lose them
							if write then
								local foot = min + Vector3.new(i - 1, math.max(low - 1, 1) - 1, k - 1) * RES
								local column =
									Region3.new(foot, Vector3.new(foot.X + RES, min.Y + top * RES, foot.Z + RES))
								for m in turned do
									T:ReplaceMaterial(column, RES, m, if m == M.Ground then bare else M.Grass)
								end
							end
						elseif kind == H.S_ROAD and realm == "meadows" and mats[i][top][k] == M.LeafyGrass then
							-- the tufts WorldTerrain used to sow on a road; its Cobblestone stays, and so does an earth path
							cells += 1
							columns += 1
							if write then
								local foot = min + Vector3.new(i - 1, math.max(top - 3, 0), k - 1) * RES
								local column =
									Region3.new(foot, Vector3.new(foot.X + RES, min.Y + top * RES, foot.Z + RES))
								T:ReplaceMaterial(column, RES, M.LeafyGrass, M.Grass)
							end
						end
					end
				end
			end
			chunks += 1
			task.wait()
		end
	end
	local verb = if write then "repainted" else "would repaint"
	return `{verb} {cells} voxels in {columns} columns to Grass or Rock ({chunks} chunks, rows {r0}-{r1} of {rows})`
end
