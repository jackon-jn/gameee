--!strict
-- A brush for painting creatures in code: tapered strokes with hair in them, laid on a canvas of any size. The canvas is
-- 2 units high (y 1 at the top to -1) and as wide as its shape asks: x runs from -width/height to width/height.
local Brush = {}

export type Painting = { alpha: buffer, heat: buffer, width: number, height: number } -- a byte per pixel; heat 0 = white-hot, 255 = dark end
export type Point = { number }
-- One stroke along the curve a, b, c: `wide` at its widest, `cool` and `warm` its heat at both ends, `blunt` how slowly it
-- ends in a point, `front` how far along it is at its widest.
export type Stroke = (
	a: Point,
	b: Point,
	c: Point,
	wide: number,
	cool: number,
	warm: number,
	blunt: number?,
	front: number?
) -> ()

local BUDGET = 0.003 -- seconds of painting a frame
local SHARE = 0.25 -- of a slow frame: else a drawing takes forever at a low frame rate

local noise, clamp = math.noise, math.clamp

-- A point `x`, `y` away from `from` (an ellipse) in the direction `angle`.
function Brush.polar(from: Point, angle: number, x: number, y: number): Point
	return { from[1] + math.cos(angle) * x, from[2] + math.sin(angle) * y }
end

-- Runs `draw` on a new canvas; `mirror` paints every stroke on the other side too.
function Brush.paint(width: number, height: number, mirror: boolean, draw: (Stroke) -> ()): Painting
	local alpha, heat = buffer.create(width * height), buffer.create(width * height)
	buffer.fill(heat, 0, 255)
	local reach = width / height
	local started, budget = os.clock(), BUDGET
	local function rest()
		if os.clock() - started > budget then
			budget = math.clamp(task.wait() * SHARE, BUDGET, 0.03)
			started = os.clock()
		end
	end

	local seed = 0
	local function put(px: number, py: number, a: number, h: number)
		if px < 0 or px >= width or py < 0 or py >= height then
			return
		end
		local at = py * width + px
		local under = buffer.readu8(heat, at)
		buffer.writeu8(heat, at, under + (clamp(h, 0, 1) * 255 - under) * a)
		buffer.writeu8(alpha, at, math.max(buffer.readu8(alpha, at), a * 255))
	end
	local function stroke(a: Point, b: Point, c: Point, wide: number, cool: number, warm: number, blunt, front)
		seed += 1
		local long = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) + math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2)
		local steps = math.ceil(long * height * 0.8) + 4
		local across = math.max(math.ceil(wide * height * 1.5), 5)
		for i = 0, steps do
			local t = i / steps
			local s = 1 - t
			local x = s * s * a[1] + 2 * t * s * b[1] + t * t * c[1]
			local y = s * s * a[2] + 2 * t * s * b[2] + t * t * c[2]
			local dx = s * (b[1] - a[1]) + t * (c[1] - b[1])
			local dy = s * (b[2] - a[2]) + t * (c[2] - b[2])
			local half = wide * clamp(t / (front or 0.35), 0, 1) ^ 0.6 * s ^ (blunt or 0.75) * 1.25
			local scale = half / (math.sqrt(dx * dx + dy * dy) + 1e-6)
			for j = 0, across do
				local side = j / across * 2 - 1
				local hair = clamp(
					0.5
						+ noise(t * 3 + seed * 7.13, side * 4, seed * 3.3) * 0.7
						+ noise(t * 6, side * 10, seed + 0.5) * 0.45,
					0,
					1
				)
				local shown = clamp((1 - math.abs(side)) * 3.2, 0, 1) * clamp((hair - t ^ 1.4 * 0.72) * 4 + 0.8, 0, 1)
				if shown > 0.01 then
					local h = cool + (warm - cool) * t + math.abs(side) * 0.28 + (0.5 - hair) * 0.35
					local px = math.round((x - dy * side * scale + reach) / 2 * (height - 1))
					local py = math.round((1 - y - dx * side * scale) / 2 * (height - 1))
					put(px, py, shown, h)
					if mirror then
						put(width - 1 - px, py, shown, h)
					end
				end
			end
			rest()
		end
	end
	draw(stroke :: any)
	return { alpha = alpha, heat = heat, width = width, height = height }
end

return Brush
