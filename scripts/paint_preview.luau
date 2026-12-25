-- Shows the painted weapon pictures without Studio, on grass green, as they lie on a crescent, a star and a line, one
-- column per tearing step: lune run scripts/paint_preview <out.ppm>; then ffmpeg -i out.ppm out.png
local fs, process = require("@lune/fs"), require("@lune/process")
local Paint = require("../src/client/WeaponFx/Paint")

local CELL, STEPS = 300, { 0, 0.2, 0.4, 0.58, 0.75, 0.9 }
local glow, deep = { 0.42, 0.95, 0.85 }, { 0.03, 0.26, 0.36 }
local grass = { 0.42, 0.55, 0.3 }
local rows = {}

local function taper(u)
	return u ^ 0.85 * (1 - u) ^ 0.72 * 2.25
end
local function arc(paint, width)
	return function(x, y, torn)
		local r, a = math.sqrt(x * x + y * y), math.atan2(-y, x)
		local u = a / math.rad(200) + 0.5
		if u <= 0 or u >= 1 or r > 1 then
			return 0, 0
		end
		local v = (1 - r) / (taper(u) * width)
		if v > 1 then
			return 0, 0
		end
		return paint(u, v, torn)
	end
end
local shapes = {
	arc(Paint.slash, 0.55),
	arc(Paint.wires, 0.3),
	function(x, y, torn)
		local r = math.sqrt(x * x + y * y)
		if r > 1 then
			return 0, 0
		end
		return Paint.star(math.atan2(y, x) / math.pi / 2 % 1, r, torn)
	end,
	function(x, y, torn)
		local u = (x + 1) / 2
		local half = math.max(taper(u) * 0.16, 1e-4)
		if math.abs(y) > half then
			return 0, 0
		end
		return Paint.line(u, math.abs(y) / half, torn)
	end,
}
for _, shape in shapes do
	for py = 0, CELL - 1 do
		local line = {}
		for _, torn in STEPS do
			for px = 0, CELL - 1 do
				local x, y = (px / CELL * 2 - 1) * 1.05, (py / CELL * 2 - 1) * 1.05
				local alpha, step = shape(x, y, torn)
				local r, g, b, shine = Paint.mix(step, glow, deep)
				for i, c in { r, g, b } do
					local lit = math.min(c * (0.85 + shine * 0.5), 1)
					table.insert(line, string.char(math.floor((grass[i] + (lit - grass[i]) * alpha) * 255)))
				end
			end
		end
		table.insert(rows, table.concat(line))
	end
end
fs.writeFile(process.args[1], `P6\n{CELL * #STEPS} {CELL * #shapes}\n255\n` .. table.concat(rows))
