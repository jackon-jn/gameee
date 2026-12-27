--!strict
-- Fog of war on the world map (2026-12-18). The overworld is a grid of N x N cells, CELL studs wide; a cell is
-- uncovered once a player has stood within RADIUS studs of its centre. Saved and sent as a string of "0"/"1", one per
-- cell, row by row along Z, then column along X, starting at (-HALF, -HALF).
local WorldLayout = require(script.Parent.WorldLayout)

local HALF = WorldLayout.HALF

local MapFog = {}

MapFog.CELL = 256
MapFog.N = math.ceil(HALF * 2 / MapFog.CELL)
MapFog.RADIUS = 600

local N, CELL = MapFog.N, MapFog.CELL

function MapFog.blank(): string
	return string.rep("0", N * N)
end

-- Whether s is a fog string of the right length.
function MapFog.valid(s: any): boolean
	return type(s) == "string" and #s == N * N and not string.find(s, "[^01]")
end

-- A saved map of another world size fitted into this one (size: cells per side, default N), nil when s is no map at all.
-- Both grids lie round the world's middle, so each cell keeps its place; new ground starts covered. When the two sizes
-- differ by an odd number, an old cell lies across two new ones and uncovers both: no found place is ever lost.
-- Only for a change of HALF: with another CELL the same string would cover other ground, so that needs a step of its own.
function MapFog.fit(s: any, size: number?): string?
	if type(s) ~= "string" or s == "" or string.find(s, "[^01]") then
		return nil
	end
	local old, new = math.sqrt(#s), size or N
	if old % 1 ~= 0 then
		return nil
	elseif old == new then
		return s
	end
	local shift = (new - old) / 2
	local chars = table.create(new * new, "0")
	for i = 1, #s do
		if string.byte(s, i) == 49 then
			local row, column = (i - 1) // old + shift, (i - 1) % old + shift
			for z = math.max(0, math.floor(row)), math.min(new - 1, math.ceil(row)) do
				for x = math.max(0, math.floor(column)), math.min(new - 1, math.ceil(column)) do
					chars[z * new + x + 1] = "1"
				end
			end
		end
	end
	return table.concat(chars)
end

-- s with every cell whose centre is within radius (default RADIUS) of world point (x, z) uncovered, and whether that
-- changed anything.
function MapFog.reveal(s: string, x: number, z: number, radius: number?): (string, boolean)
	local r = radius or MapFog.RADIUS
	local chars: { string }? = nil
	local low = function(v: number)
		return math.max(0, math.floor((v - r + HALF) / CELL))
	end
	local high = function(v: number)
		return math.min(N - 1, math.floor((v + r + HALF) / CELL))
	end
	for cz = low(z), high(z) do
		for cx = low(x), high(x) do
			local wx, wz = -HALF + (cx + 0.5) * CELL, -HALF + (cz + 0.5) * CELL
			local i = cz * N + cx + 1
			if (wx - x) ^ 2 + (wz - z) ^ 2 <= r * r and string.byte(s, i) ~= 49 then
				chars = chars or string.split(s, "")
				local list = chars :: { string }
				list[i] = "1"
			end
		end
	end
	if not chars then
		return s, false
	end
	return table.concat(chars), true
end

-- Whether the cell of world point (x, z), or one that touches it, is uncovered.
function MapFog.near(s: string, x: number, z: number): boolean
	local cx, cz = math.floor((x + HALF) / CELL), math.floor((z + HALF) / CELL)
	for row = math.max(0, cz - 1), math.min(N - 1, cz + 1) do
		for column = math.max(0, cx - 1), math.min(N - 1, cx + 1) do
			if string.byte(s, row * N + column + 1) == 49 then
				return true
			end
		end
	end
	return false
end

return MapFog
