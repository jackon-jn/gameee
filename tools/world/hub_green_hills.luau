--!strict
-- Green hills (owner's "Aevrathos" concept image, 2026-12-15): the terrain mountains around the hub become green hills
-- with grey cliffs instead of grey snowy peaks. Covers the meadows Frontier region plus the hub-facing side of each
-- border ridge (up to BAND studs past the line to the next region), so other regions keep their own look. In each
-- terrain column, every Rock, Slate, Snow or Glacier voxel that shows (from the surface down to the lowest neighbouring
-- column, so cliff sides too) becomes Grass where the slope is under MAX_SLOPE and Rock where it is steeper. Shapes do
-- not change, only surface materials. Safe to run again: a second run changes nothing. The terrain before this pass is
-- in Gameeee place version 206.

local T = workspace.Terrain
local M = Enum.Material

local X_FROM, X_TO = -1280, 1408
local Z_FROM, Z_TO = -1664, 768
local Y_FROM, Y_TO = -40, 760
local RES, CHUNK = 4, 128
local MAX_SLOPE = 4 -- rise over run, about 76 degrees
local BAND = 300
local SOFTEN = { [M.Rock] = true, [M.Slate] = true, [M.Snow] = true, [M.Glacier] = true }

-- Region seeds, copied from src/shared/Frontier.luau (the live place may run other code, so no require here).
local MEADOWS = Vector2.new(72, -264)
local OTHERS = {
	Vector2.new(72, -2264),
	Vector2.new(-1342, -1678),
	Vector2.new(1486, -1678),
	Vector2.new(2072, -264),
	Vector2.new(-1928, -264),
	Vector2.new(1486, 1150),
	Vector2.new(-1342, 1150),
	Vector2.new(72, 1736),
}
local function nearHub(x: number, z: number): boolean
	local p = Vector2.new(x, z)
	local own = (p - MEADOWS).Magnitude ^ 2
	for _, seed in OTHERS do
		-- how far the point lies past the bisector between the meadows seed and this one
		if (own - (p - seed).Magnitude ^ 2) / (2 * (seed - MEADOWS).Magnitude) > BAND then
			return false
		end
	end
	return true
end
assert(nearHub(0, 0) and not nearHub(-1928, -264) and nearHub(-1000, -264), "nearHub self-check")

local changed, columns = 0, 0
local function chunk(x0: number, z0: number)
	local region =
		Region3.new(Vector3.new(x0 - RES, Y_FROM, z0 - RES), Vector3.new(x0 + CHUNK + RES, Y_TO, z0 + CHUNK + RES))
			:ExpandToGrid(RES)
	local min = region.CFrame.Position - region.Size / 2
	local mats, occ = T:ReadVoxels(region, RES)
	local sx, sy, sz = mats.Size.X, mats.Size.Y, mats.Size.Z
	-- per column: first voxel with any terrain, first mostly-solid voxel, and the surface height in voxels
	local surf: { { number } }, solid: { { number } }, height: { { number } } = {}, {}, {}
	for i = 1, sx do
		surf[i], solid[i], height[i] = {}, {}, {}
		for k = 1, sz do
			surf[i][k], solid[i][k], height[i][k] = 0, 0, 0
			for j = sy, 1, -1 do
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
	local dirty = false
	for i = 2, sx - 1 do
		for k = 2, sz - 1 do
			local top = surf[i][k]
			if top > 0 and nearHub(min.X + (i - 0.5) * RES, min.Z + (k - 0.5) * RES) then
				local low =
					math.min(solid[i + 1][k], solid[i - 1][k], solid[i][k + 1], solid[i][k - 1], solid[i][k] - 1)
				local slope = math.max(
					math.abs(height[i + 1][k] - height[i - 1][k]),
					math.abs(height[i][k + 1] - height[i][k - 1])
				) / 2
				local to = if slope < MAX_SLOPE then M.Grass else M.Rock
				local any = false
				for j = top, math.max(low - 1, 1), -1 do
					local m = mats[i][j][k]
					if SOFTEN[m] and occ[i][j][k] > 0 and m ~= to then
						mats[i][j][k] = to
						changed += 1
						any = true
					end
				end
				if any then
					columns += 1
					dirty = true
				end
			end
		end
	end
	if dirty then
		T:WriteVoxels(region, RES, mats, occ)
	end
end

for x = X_FROM, X_TO - 1, CHUNK do
	for z = Z_FROM, Z_TO - 1, CHUNK do
		chunk(x, z)
		task.wait()
	end
end
return string.format("columns changed %d, voxels changed %d", columns, changed)
