--!strict
-- Aevrathos terrain (docs/design/REBUILD_PLAN.md §3): the Week-1 play box voxel by voxel from aev_layout.height
-- (materials by zone and slope, water in the river and the south valley), then coarse slabs and hills around it.
-- Run in Edit through execute_luau, in pieces so no call runs long:
--   local T = require(game.ServerStorage.WorldTools.aev_terrain:Clone())
--   T.clear(); T.box(1, 3); T.box(4, 6); T.box(7, 9); T.outer()
-- Each piece rewrites only its own cells, so any piece can run again.
local ServerStorage = game:GetService("ServerStorage")
-- a clone: Studio caches a required module, so the original would keep serving the layout from before an edit
local L = require(ServerStorage:WaitForChild("WorldTools"):WaitForChild("aev_layout"):Clone() :: ModuleScript) :: any

local T = {}
local RES = 4
local STRIP = 32 -- cells per x strip
local SLICE = 64 -- cells per z slice inside a strip (one WriteVoxels call)
local DEEP = 8 -- studs under the surface where cells turn to rock (shows on cliff faces)
local LIFT = 2 -- Roblox draws a full voxel's surface ~2 studs above its top (measured: height 20 read back as 21.8)
local M = Enum.Material
local terrain = workspace.Terrain

local NX = (L.BOX_MAX.X - L.BOX_MIN.X) // RES
local NZ = (L.BOX_MAX.Y - L.BOX_MIN.Y) // RES
local NY = (L.Y_MAX - L.Y_MIN) // RES
T.STRIPS = math.ceil(NX / STRIP)

local function surface(x: number, z: number, h: number, slope: number, river: number): Enum.Material
	local p = Vector2.new(x, z)
	if river < 14 then
		return M.Mud
	end
	if river < 26 and h < 8 then
		return M.Sand
	end
	if slope > 1.2 then
		return M.Rock
	end
	if p.Magnitude < L.HUB_FLAT - 2 and z < L.HUB_FLAT then
		if p.Magnitude < 42 or L.avenueDistance(p) < 5 then
			return M.Cobblestone
		end
		return if slope > 0.8 then M.Rock else M.Grass
	end
	if L.roadDistance(p) < 4.5 then
		return M.Ground
	end
	if (p - L.POI.arena).Magnitude < 62 then
		return M.Ground
	end
	if slope > 0.8 then
		return M.Ground
	end
	if x < -380 or math.noise(x / 45, z / 45, 3.3) > 0.22 then
		return M.LeafyGrass
	end
	return M.Grass
end

function T.clear(): string
	terrain:Clear()
	return "terrain cleared"
end

-- Writes x strips first..last (1-based, of T.STRIPS).
function T.box(first: number, last: number): string
	local cells, waterCells = 0, 0
	for strip = first, math.min(last, T.STRIPS) do
		local i0 = (strip - 1) * STRIP -- first cell index (0-based) of the strip
		local w = math.min(STRIP, NX - i0)
		-- heights with a one-cell margin for slopes
		local hs: { { number } } = {}
		for i = 0, w + 1 do
			local col = {}
			local x = L.BOX_MIN.X + (i0 + i - 0.5) * RES
			for k = 0, NZ + 1 do
				col[k] = L.height(x, L.BOX_MIN.Y + (k - 0.5) * RES)
			end
			hs[i] = col
		end
		for k0 = 0, NZ - 1, SLICE do
			local d = math.min(SLICE, NZ - k0)
			local mats, occs = {}, {}
			for i = 1, w do
				local x = L.BOX_MIN.X + (i0 + i - 0.5) * RES
				local mi, oi = {}, {}
				for j = 1, NY do
					mi[j], oi[j] = {}, {}
				end
				for kk = 1, d do
					local k = k0 + kk
					local z = L.BOX_MIN.Y + (k - 0.5) * RES
					local h = hs[i][k]
					local slope = math.max(math.abs(hs[i + 1][k] - hs[i - 1][k]), math.abs(hs[i][k + 1] - hs[i][k - 1]))
						/ (2 * RES)
					local river = L.riverDistance(Vector2.new(x, z))
					local top = surface(x, z, h, slope, river)
					local wet = h < L.WATER_Y and L.isWater(x, z)
					for j = 1, NY do
						local yb = L.Y_MIN + (j - 1) * RES
						local occ = math.clamp((h - LIFT - yb) / RES, 0, 1)
						local mat = if h - (yb + RES) > DEEP then M.Rock else top
						if wet and occ < 0.5 and yb < L.WATER_Y then
							mat, occ = M.Water, 1
							waterCells += 1
						elseif occ <= 0 then
							mat = M.Air
						end
						mi[j][kk], oi[j][kk] = mat, occ
					end
				end
				mats[i], occs[i] = mi, oi
			end
			local lo = Vector3.new(L.BOX_MIN.X + i0 * RES, L.Y_MIN, L.BOX_MIN.Y + k0 * RES)
			local region = Region3.new(lo, lo + Vector3.new(w * RES, NY * RES, d * RES))
			terrain:WriteVoxels(region, RES, mats, occs)
			cells += w * d * NY
			task.wait()
		end
	end
	return string.format("strips %d-%d of %d: %d cells, %d water", first, last, T.STRIPS, cells, waterCells)
end

-- Coarse land outside the box: slabs at the height the box edge climbs to, the castle shelf, and hills to break the
-- slab edges. Seals keep players inside the box, so this is only ever seen from afar.
local SLABS = {
	{ min = Vector2.new(-2100, -2400), max = Vector2.new(L.BOX_MIN.X, 1500), top = 52 }, -- west forest hills
	{ min = Vector2.new(L.BOX_MAX.X, -2400), max = Vector2.new(2200, 1500), top = 104 }, -- east cliffs
	{ min = Vector2.new(L.BOX_MIN.X, -2400), max = Vector2.new(L.BOX_MAX.X, L.BOX_MIN.Y), top = 72 }, -- north
	{ min = Vector2.new(230, -1800), max = Vector2.new(700, L.BOX_MIN.Y), top = 132 }, -- castle shelf
	{ min = Vector2.new(L.BOX_MIN.X, L.BOX_MAX.Y), max = Vector2.new(L.BOX_MAX.X, 1500), top = 50 }, -- south hills
}
local SLAB_DEPTH = 20

local function slabTop(x: number, z: number): number?
	local best: number? = nil
	for _, s in SLABS do
		if x >= s.min.X and x <= s.max.X and z >= s.min.Y and z <= s.max.Y then
			best = math.max(best or -math.huge, s.top)
		end
	end
	return best
end

function T.outer(): string
	for _, s in SLABS do
		local size = Vector3.new(s.max.X - s.min.X, SLAB_DEPTH, s.max.Y - s.min.Y)
		local centre = Vector3.new((s.min.X + s.max.X) / 2, s.top - SLAB_DEPTH / 2, (s.min.Y + s.max.Y) / 2)
		terrain:FillBlock(CFrame.new(centre), size, M.Grass)
		task.wait()
	end
	local rng = Random.new(20261215)
	local hills = 0
	for _ = 1, 400 do
		if hills >= 36 then
			break
		end
		local x, z = rng:NextNumber(-2000, 2100), rng:NextNumber(-2300, 1400)
		local inBox = x > L.BOX_MIN.X - 60 and x < L.BOX_MAX.X + 60 and z > L.BOX_MIN.Y - 60 and z < L.BOX_MAX.Y + 60
		local top = slabTop(x, z)
		if not inBox and top then
			local r = rng:NextNumber(60, 150)
			terrain:FillBall(
				Vector3.new(x, top - 0.45 * r, z),
				r,
				if rng:NextNumber() < 0.5 then M.Grass else M.LeafyGrass
			)
			hills += 1
			task.wait()
		end
	end
	return string.format("%d slabs, %d hills", #SLABS, hills)
end

return T
