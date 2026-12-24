--!strict
-- The pictures the weapon effects are drawn with, painted by code: every function gives the opacity, colour step and glow
-- of one pixel. Pure math, so scripts/paint_preview.luau can show them without Studio. Flat steps of colour with clean
-- edges, one hue, a dark band round a bright one; a picture dies by tearing (`torn` 0..1), never by going pale.
local Paint = {}

-- step: 0 = the white edge, 1 = glow colour, 2 = its darker body, 3 = the deep band; between two numbers they blend
export type Pixel = (u: number, v: number, torn: number) -> (number, number)

local noise, clamp = math.noise, math.clamp

local function smooth(from: number, to: number, x: number): number
	local k = clamp((x - from) / (to - from), 0, 1)
	return k * k * (3 - 2 * k)
end

-- Long fibres that follow the stroke: the same everywhere in time, so a tear grows out of the same threads.
local function fibre(u: number, v: number, lines: number, seed: number): number
	local drift = noise(u * 2.3, seed, 0.7) * 1.4
	return clamp(
		0.5
			+ 0.72 * noise(u * 3.1 + seed, v * lines + drift, 1.7)
			+ 0.4 * noise(u * 8.3, v * lines * 2.2 + drift * 2, seed + 2.9),
		0,
		1
	)
end

-- The cut itself: u from tail to head, v from the outer rim inward. A dark hem, a white edge, the glow, then silk that
-- frays into threads on the inside.
function Paint.slash(u: number, v: number, torn: number): (number, number)
	local f = fibre(u, v, 13, 4.2)
	local tail = 1 - u -- the tail goes first
	local fray = 0.98 - 0.5 * (1 - f) ^ 1.1 -- how far in this thread reaches
	local alpha = smooth(0, 0.035, v) * (1 - smooth(fray - 0.05, fray, v))
	-- tearing: holes along the threads, from the inside and the tail
	local hold = f * 0.75 + (1 - v) * 0.55 - tail * 0.28 + 0.2 * noise(u * 9, v * 5, 8.8)
	local limit = torn * 1.35 - 0.12
	if torn > 0 then
		alpha *= smooth(limit - 0.03, limit + 0.03, hold)
	end
	local edge = 0.05 + 0.07 * math.sin(math.pi * clamp(u, 0, 1)) ^ 2 * (1 - torn * 0.6)
	local step
	if v < 0.055 then
		step = 3
	elseif v < 0.055 + edge then
		step = smooth(0.045 + edge, 0.06 + edge, v)
	else
		local deep = (v - edge) * 1.75 + (0.5 - f) * 1.1 + torn * 0.45
		step = 1 + smooth(0.36, 0.46, deep) + smooth(0.95, 1.06, deep)
	end
	return alpha, step
end

-- A few separate wires of light beside the cut, each swelling and ending in points.
function Paint.wires(u: number, v: number, torn: number): (number, number)
	local best, step = 0, 1
	for i = 1, 4 do
		local id = i * 2.37
		local middle = (i - 0.5) / 4 + 0.07 * noise(u * 1.7, id, 3.3)
		local from, to = 0.12 * i * 0.5, 1 - 0.09 * ((i * 3) % 4)
		local along = (u - from) / (to - from)
		if along > 0 and along < 1 then
			local half = (0.05 - 0.006 * i) * math.sin(math.pi * along) ^ 0.7
			half *= 1 - torn * 0.5
			if half < 0.012 or (torn > 0 and noise(u * 7, id * 3, 6.1) + 0.5 < torn * 1.05) then
				continue
			end
			local off = math.abs(v - middle)
			local alpha = 1 - smooth(half * 0.75, half + 0.004, off)
			if alpha > best then
				best, step = alpha, if off < half * 0.35 then 0 else 1
			end
		end
	end
	return best, step
end

-- A straight cut through something: v 0 is its middle. White core, glow, dark hem; it breaks into dashes.
function Paint.line(u: number, v: number, torn: number): (number, number)
	local f = fibre(u, v, 3, 2.6)
	local alpha = 1 - smooth(0.88, 0.97, v)
	if torn > 0 then
		alpha *= smooth(torn - 0.05, torn + 0.03, 0.2 + 0.7 * f + 0.25 * (1 - v))
	end
	return alpha, smooth(0.2, 0.28, v) + smooth(0.5, 0.58, v) + smooth(0.76, 0.82, v)
end

-- Two long and two short points and small splinters between them: the moment of contact. u runs round, v outward.
function Paint.star(u: number, v: number, torn: number): (number, number)
	local reach = 0
	for i = 0, 3 do
		local off = math.abs(((u - i / 4 + 0.5) % 1) - 0.5)
		local long = if i % 2 == 0 then 1 else 0.62
		reach = math.max(reach, long * (1 - clamp(off / 0.085, 0, 1)) ^ 2.6)
	end
	for i = 0, 10 do
		local at = (i + 0.5 + 0.35 * noise(i * 3.7, 1.2, 0.4)) / 11
		local off = math.abs(((u - at + 0.5) % 1) - 0.5)
		local long = 0.3 + 0.22 * noise(i * 5.1, 7.7, 2.2)
		reach = math.max(reach, long * (1 - clamp(off / 0.03, 0, 1)) ^ 1.6)
	end
	reach = math.max(reach, 0.13)
	local alpha = 1 - smooth(reach - 0.03, reach, v)
	alpha *= smooth(torn * 1.1 - 0.1, torn * 1.1, v + 0.001) -- opens from the middle
	local k = v / reach
	return alpha, smooth(0.5, 0.6, k) + smooth(0.86, 0.95, k) * 1.2
end

-- A wound in the air, the shape of the windows in the blade: dark inside, a bright lip, a dark hem. v 0 is its middle.
function Paint.rift(u: number, v: number, torn: number): (number, number)
	local f = fibre(u, v, 6, 9.4)
	local lip = 0.52 + 0.14 * (f - 0.5)
	local alpha = 1 - smooth(0.9, 0.98, v + 0.12 * (0.5 - f))
	if torn > 0 then
		alpha *= smooth(torn - 0.06, torn + 0.02, 0.25 + v * 0.65 + 0.35 * noise(u * 8, v * 3, 5.2))
	end
	local off = math.abs(v - lip)
	local step = if off < 0.1 then smooth(0.05, 0.08, off) else (if v < lip then 3 else 1 + smooth(0.16, 0.3, off) * 2)
	return alpha, step
end

export type Colour = { number } -- red, green, blue, 0..1

-- The colour (0..1) and glow (0..1) of a step.
function Paint.mix(step: number, glow: Colour, deep: Colour): (number, number, number, number)
	local function part(i: number): number
		local white = 0.86 + 0.14 * glow[i]
		local body = glow[i] * 0.42 + deep[i] * 0.58
		local dark = deep[i] * 0.55
		if step < 1 then
			return white + (glow[i] * 0.94 - white) * step
		elseif step < 2 then
			return glow[i] * 0.94 + (body - glow[i] * 0.94) * (step - 1)
		end
		return body + (dark - body) * math.min(step - 2, 1)
	end
	local shine = if step < 1
		then 1 - 0.35 * step
		elseif step < 2 then 0.65 - 0.4 * (step - 1)
		else 0.25 - 0.25 * math.min(step - 2, 1)
	return part(1), part(2), part(3), shine
end

return Paint
