--!strict
--!native
--!optimize 2
-- A small brush-and-ink canvas: smooth white and grey shapes with crisp edges, drawn into a buffer an EditableImage takes.
-- Units: -1..1 over the picture, x to the right, y down. Tones: 1 white-hot, 0.82 body, 0.58 rim, 0.4 deep.
local Canvas = {}
Canvas.__index = Canvas

export type Points = { vector }
type Raster = {
	size: number,
	stride: number,
	sum: buffer, -- signed edge coverage of the shape being filled
	tone: buffer,
	alpha: buffer,
	from: { number }, -- first and last touched pixel of each row
	to: { number },
	rest: () -> (),
}
type Fields = {
	raster: Raster,
	a: number,
	b: number,
	c: number,
	d: number,
	x: number,
	y: number,
}
export type Canvas = typeof(setmetatable({} :: Fields, Canvas))

local TAU = math.pi * 2
local PI = math.pi
local cos, sin, floor, ceil, min, max, abs = math.cos, math.sin, math.floor, math.ceil, math.min, math.max, math.abs
local readf32, writef32 = buffer.readf32, buffer.writef32
local V = vector.create

Canvas.CORE, Canvas.BODY, Canvas.RIM, Canvas.DEEP = 1, 0.82, 0.58, 0.4

-- An empty picture. `rest` is called often and may yield.
function Canvas.new(size: number, rest: () -> ()): Canvas
	local bytes = (size + 2) * size * 4
	local sum = buffer.create(bytes)
	rest()
	local tone = buffer.create(bytes)
	rest()
	local alpha = buffer.create(bytes)
	rest()
	local raster: Raster = {
		size = size,
		stride = size + 2,
		sum = sum,
		tone = tone,
		alpha = alpha,
		from = table.create(size, math.huge),
		to = table.create(size, -1),
		rest = rest,
	}
	return setmetatable({ raster = raster, a = 1, b = 0, c = 0, d = 1, x = 0, y = 0 }, Canvas)
end

-- Curves and brush widths -------------------------------------------------------------------------------------------

function Canvas.polar(r: number, angle: number): vector
	return V(cos(angle) * r, sin(angle) * r, 0)
end

-- `n` numbers from a to b.
function Canvas.span(a: number, b: number, n: number): { number }
	local out = table.create(n, a)
	for i = 2, n do
		out[i] = a + (b - a) * (i - 1) / (n - 1)
	end
	return out
end

-- A curve through curve(0) .. curve(1).
function Canvas.trace(n: number, curve: (t: number) -> vector): Points
	local out = table.create(n)
	for i = 1, n do
		out[i] = curve((i - 1) / (n - 1))
	end
	return out
end

function Canvas.arc(r: number, a0: number, a1: number, n: number?, x: number?, y: number?): Points
	local cx, cy = x or 0, y or 0
	return Canvas.trace(n or 48, function(t)
		local a = a0 + (a1 - a0) * t
		return V(cx + cos(a) * r, cy + sin(a) * r, 0)
	end)
end

-- Bezier through 3 or 4 control points given as x, y, x, y, ...
function Canvas.bez(p: { number }, n: number?): Points
	local cubic = #p == 8
	return Canvas.trace(n or 24, function(t)
		local s = 1 - t
		if cubic then
			local a, b, c, d = s * s * s, 3 * t * s * s, 3 * t * t * s, t * t * t
			return V(a * p[1] + b * p[3] + c * p[5] + d * p[7], a * p[2] + b * p[4] + c * p[6] + d * p[8], 0)
		end
		local a, b, c = s * s, 2 * t * s, t * t
		return V(a * p[1] + b * p[3] + c * p[5], a * p[2] + b * p[4] + c * p[6], 0)
	end)
end

-- A smooth curve through all of x, y, x, y, ... A point given twice is a sharp corner.
function Canvas.through(p: { number }, closed: boolean?): Points
	local pts: Points = {}
	for i = 1, #p, 2 do
		table.insert(pts, V(p[i], p[i + 1], 0))
	end
	local n = #pts
	local out: Points = {}
	for i = 1, if closed then n else n - 1 do
		local b, c = pts[i], pts[i % n + 1]
		if b ~= c then
			local a = if closed or i > 1 then pts[(i - 2) % n + 1] else b
			local d = if closed or i < n - 1 then pts[(i + 1) % n + 1] else c
			-- a doubled point stops the curve from looking past the corner
			local into = if a == b then (c - b) / 2 else (c - a) / 2
			local from = if d == c then (c - b) / 2 else (d - b) / 2
			for k = 0, 7 do
				local t = k / 8
				local t2, t3 = t * t, t * t * t
				table.insert(
					out,
					b * (2 * t3 - 3 * t2 + 1) + into * (t3 - 2 * t2 + t) + c * (3 * t2 - 2 * t3) + from * (t3 - t2)
				)
			end
		end
	end
	if not closed then
		table.insert(out, pts[n])
	end
	return out
end

-- Half width along a stroke that closes to a point at both ends.
function Canvas.both(n: number, w: number, power: number?): { number }
	local out = table.create(n, 0)
	for i = 2, n - 1 do
		out[i] = w * sin(PI * (i - 1) / (n - 1)) ^ (power or 1)
	end
	return out
end

-- Teardrop half width: a full belly at `peak`, then a long clean point.
function Canvas.tail(n: number, w: number, peak: number?): { number }
	local at = peak or 0.25
	local power = at / (1 - at)
	local top = at ^ power * (1 - at)
	local out = table.create(n, 0)
	for i = 2, n - 1 do
		local t = (i - 1) / (n - 1)
		out[i] = w * t ^ power * (1 - t) / top
	end
	return out
end

-- Seeded dice: roll(a, b) is a number between a and b, the same on every client.
function Canvas.dice(seed: number): (a: number, b: number) -> number
	local state = seed * 7919 % 2147483647 + 1
	return function(a, b)
		state = state * 48271 % 2147483647
		return a + (b - a) * state / 2147483647
	end
end

-- A broken line from p to q: straight runs with hard corners.
function Canvas.zigzag(p: vector, q: vector, roll: (number, number) -> number, rough: number, depth: number): Points
	local pts = { p, q }
	local amount = rough * vector.magnitude(q - p)
	for _ = 1, depth do
		local out = { pts[1] }
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local d = vector.normalize(b - a)
			table.insert(out, (a + b) / 2 + V(-d.y, d.x, 0) * (roll(-1, 1) * amount))
			table.insert(out, b)
		end
		pts, amount = out, amount / 2
	end
	return pts
end

-- Placing -----------------------------------------------------------------------------------------------------------

-- The same picture seen from a moved, turned and scaled frame.
function Canvas.at(self: Canvas, x: number, y: number, turn: number?, sx: number?, sy: number?): Canvas
	local c, s = cos(turn or 0), sin(turn or 0)
	local kx = sx or 1
	local ky = sy or kx
	return setmetatable({
		raster = self.raster,
		a = self.a * c * kx + self.b * s * kx,
		b = -self.a * s * ky + self.b * c * ky,
		c = self.c * c * kx + self.d * s * kx,
		d = -self.c * s * ky + self.d * c * ky,
		x = self.a * x + self.b * y + self.x,
		y = self.c * x + self.d * y + self.y,
	}, Canvas)
end

-- draw(view, i) for n views turned evenly round the middle, i from 0.
function Canvas.spin(self: Canvas, n: number, start: number, draw: (view: Canvas, i: number) -> ())
	for i = 0, n - 1 do
		draw(self:at(0, 0, start + TAU * i / n), i)
	end
end

-- Filling -----------------------------------------------------------------------------------------------------------

-- One edge of a shape, as exact signed area per pixel.
local function edge(r: Raster, ax: number, ay: number, bx: number, by: number)
	if ay == by then
		return
	end
	local way = 1
	if ay > by then
		ax, ay, bx, by, way = bx, by, ax, ay, -1
	end
	local size, stride, sum = r.size, r.stride, r.sum
	local slope = (bx - ax) / (by - ay)
	local x = if ay < 0 then ax - ay * slope else ax
	local limit = size - 0.001
	for y = max(0, floor(ay)), min(size - 1, ceil(by) - 1) do
		local dy = min(y + 1, by) - max(y, ay)
		local nextX = x + slope * dy
		local d = dy * way
		local l = math.clamp(min(x, nextX), 0, limit)
		local h = math.clamp(max(x, nextX), 0, limit)
		local li, hi = floor(l), ceil(h)
		local at = (y * stride + li) * 4
		if hi <= li + 1 then
			local part = (l + h) / 2 - li
			writef32(sum, at, readf32(sum, at) + d - d * part)
			writef32(sum, at + 4, readf32(sum, at + 4) + d * part)
			hi = li + 1
		else
			local s = 1 / (h - l)
			local lf, hf = l - li, h - hi + 1
			local first, last = 0.5 * s * (1 - lf) * (1 - lf), 0.5 * s * hf * hf
			writef32(sum, at, readf32(sum, at) + d * first)
			if hi == li + 2 then
				writef32(sum, at + 4, readf32(sum, at + 4) + d * (1 - first - last))
			else
				local second = s * (1.5 - lf)
				writef32(sum, at + 4, readf32(sum, at + 4) + d * (second - first))
				for k = 2, hi - li - 2 do
					writef32(sum, at + k * 4, readf32(sum, at + k * 4) + d * s)
				end
				local before = second + (hi - li - 3) * s
				local near = at + (hi - li - 1) * 4
				writef32(sum, near, readf32(sum, near) + d * (1 - before - last))
			end
			local far = at + (hi - li) * 4
			writef32(sum, far, readf32(sum, far) + d * last)
		end
		r.from[y + 1] = min(r.from[y + 1], li)
		r.to[y + 1] = max(r.to[y + 1], hi)
		x = nextX
	end
end

-- Turns the collected edges into paint (tone) or, without a tone, into a hole.
local function settle(r: Raster, tone: number?, opacity: number?)
	local strength = opacity or 1
	local stride, sum, tones, alphas = r.stride, r.sum, r.tone, r.alpha
	for y = 0, r.size - 1 do
		local from, to = r.from[y + 1], r.to[y + 1]
		if to >= 0 then
			local total = 0
			for at = (y * stride + from) * 4, (y * stride + to) * 4, 4 do
				total += readf32(sum, at)
				writef32(sum, at, 0)
				local cover = min(abs(total), 1) * strength
				if cover > 0.004 then
					local under = readf32(alphas, at)
					if tone then
						local kept = under * (1 - cover)
						local out = kept + cover
						writef32(tones, at, (readf32(tones, at) * kept + tone * cover) / out)
						writef32(alphas, at, out)
					else
						writef32(alphas, at, under * (1 - cover))
					end
				end
			end
			r.from[y + 1], r.to[y + 1] = math.huge, -1
			if y % 16 == 0 then
				r.rest()
			end
		end
	end
end

local function outline(r: Raster, pts: Points)
	local last = pts[#pts]
	for _, p in pts do
		edge(r, last.x, last.y, p.x, p.y)
		last = p
	end
end

local function place(self: Canvas, pts: Points): Points
	local half = self.raster.size / 2
	local out = table.create(#pts)
	for i, p in pts do
		out[i] =
			V((self.a * p.x + self.b * p.y + self.x + 1) * half, (self.c * p.x + self.d * p.y + self.y + 1) * half, 0)
	end
	return out
end

-- A filled shape. Tone "cut" makes a hole.
function Canvas.poly(self: Canvas, pts: Points, tone: (number | "cut")?, opacity: number?)
	outline(self.raster, place(self, pts))
	settle(self.raster, if tone == "cut" then nil else (tone :: number?) or 1, opacity)
end

-- A smooth closed shape through x, y, x, y, ... (a point given twice is a corner).
function Canvas.shape(self: Canvas, p: { number }, tone: (number | "cut")?)
	self:poly(Canvas.through(p, true), tone)
end

-- A brush line with half width w: one number, or one for each point.
function Canvas.stroke(self: Canvas, line: Points, w: number | { number }, tone: (number | "cut")?, closed: boolean?)
	local r = self.raster
	local scale = math.sqrt(abs(self.a * self.d - self.b * self.c)) * r.size / 2
	local pts: Points, wide: { number } = {}, {}
	for i, p in place(self, line) do
		if #pts == 0 or vector.magnitude(p - pts[#pts]) > 0.05 then
			table.insert(pts, p)
			table.insert(wide, (if type(w) == "number" then w else w[i]) * scale)
		end
	end
	local n = #pts
	if n < 2 then
		return
	end
	local left, right: Points = table.create(n), {}
	for i, p in pts do
		local back = if i > 1 then pts[i - 1] elseif closed then pts[n] else p
		local ahead = if i < n then pts[i + 1] elseif closed then pts[1] else p
		local d1, d2 = vector.normalize(p - back), vector.normalize(ahead - p)
		if back == p then
			d1 = d2
		elseif ahead == p then
			d2 = d1
		end
		local d = vector.normalize(d1 + d2)
		if d ~= d then -- turned right round
			d = d1
		end
		local k = wide[i] / max(vector.dot(d, d1), 0.6) -- hard corners stay sharp
		left[i] = V(p.x - d.y * k, p.y + d.x * k, 0)
		right[n + 1 - i] = V(p.x + d.y * k, p.y - d.x * k, 0)
		if not closed and wide[i] > 0.6 and (i == 1 or i == n) then -- round end
			local out = if i == 1 then -d else d
			local side = V(-out.y, out.x, 0)
			local cap = {}
			for q = 1, 7 do
				local a = PI * q / 8
				table.insert(cap, p + side * (cos(a) * wide[i]) + out * (sin(a) * wide[i]))
			end
			table.insert(cap, 1, p + side * wide[i])
			table.insert(cap, p - side * wide[i])
			outline(r, cap)
		end
	end
	if closed then
		outline(r, left)
		outline(r, right)
	else
		table.move(right, 1, n, n + 1, left)
		outline(r, left)
	end
	settle(r, if tone == "cut" then nil else (tone :: number?) or 1)
end

function Canvas.dot(self: Canvas, x: number, y: number, radius: number, tone: (number | "cut")?, opacity: number?)
	self:poly(Canvas.arc(radius, 0, TAU, if radius > 0.1 then 72 else 20, x, y), tone, opacity)
end

function Canvas.ring(self: Canvas, radius: number, w: number, tone: (number | "cut")?, x: number?, y: number?)
	local line = Canvas.arc(radius, 0, TAU, if radius > 0.1 then 161 else 33, x, y)
	table.remove(line)
	self:stroke(line, w, tone, true)
end

-- A sparkle whose sides curve in to fine points.
function Canvas.glint(
	self: Canvas,
	x: number,
	y: number,
	radius: number,
	n: number?,
	waist: number?,
	tone: (number | "cut")?,
	turn: number?
)
	local points, hub = n or 4, radius * (waist or 0.09)
	local out: Points = {}
	for i = 0, points - 1 do
		local a = (turn or 0) - PI / 2 + TAU * i / points
		local tip, side = Canvas.polar(radius, a), Canvas.polar(hub, a + PI / points)
		local back = Canvas.polar(radius, a + TAU / points)
		local near, far =
			Canvas.polar(hub * 0.9, a + PI / points * 0.35), Canvas.polar(hub * 0.9, a + PI / points * 1.65)
		for k = 0, 9 do
			local t = k / 10
			table.insert(out, tip * (1 - t) ^ 2 + near * (2 * t * (1 - t)) + side * (t * t) + V(x, y, 0))
		end
		for k = 0, 9 do
			local t = k / 10
			table.insert(out, side * (1 - t) ^ 2 + far * (2 * t * (1 - t)) + back * (t * t) + V(x, y, 0))
		end
	end
	self:poly(out, tone)
end

-- Finishing ---------------------------------------------------------------------------------------------------------

-- Cel light from the upper right on everything painted in the body tone: a bright edge there, a shaded one opposite.
function Canvas.light(self: Canvas, bright: number, shade: number)
	local r = self.raster
	local size, stride, tones, alphas = r.size, r.stride, r.tone, r.alpha
	local before = buffer.create(buffer.len(alphas))
	buffer.copy(before, 0, alphas)
	local function seen(x: number, y: number): number
		if x < 0 or y < 0 or x >= size or y >= size then
			return 0
		end
		return readf32(before, (y * stride + x) * 4)
	end
	local b, s = max(1, floor(bright * size * 0.35 + 0.5)), max(1, floor(shade * size * 0.35 + 0.5))
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local at = (y * stride + x) * 4
			if readf32(before, at) > 0.02 and abs(readf32(tones, at) - Canvas.BODY) < 0.03 then
				local dark = 1 - seen(x - s, y + s)
				local lit = 1 - seen(x + b, y - b)
				local tone = Canvas.BODY + (Canvas.RIM - Canvas.BODY) * dark
				writef32(tones, at, tone + (1 - tone) * lit)
			end
		end
		if y % 16 == 0 then
			r.rest()
		end
	end
end

-- RGBA bytes for WritePixelsBuffer. `glow` adds a soft halo (0..1), `spread` how far it reaches.
function Canvas.pixels(self: Canvas, glow: number, spread: number): buffer
	local r = self.raster
	local size, stride, tones, alphas = r.size, r.stride, r.tone, r.alpha
	local small = size // 4
	local halo = buffer.create(small * small * 4)
	if glow > 0 then
		local thin = buffer.create(small * small * 4)
		for y = 0, small - 1 do
			for x = 0, small - 1 do
				local total = 0
				for k = 0, 3 do
					local at = ((y * 4 + k) * stride + x * 4) * 4
					total += readf32(alphas, at) + readf32(alphas, at + 4) + readf32(alphas, at + 8) + readf32(
						alphas,
						at + 12
					)
				end
				writef32(thin, (y * small + x) * 4, total / 16)
			end
			r.rest()
		end
		for _, far in { 1, 3 } do -- a tight and a wide blur: three box passes each way
			local reach = max(1, floor(small * spread * far + 0.5))
			local from, to = buffer.create(small * small * 4), buffer.create(small * small * 4)
			buffer.copy(from, 0, thin)
			for pass = 0, 5 do
				local along, across = if pass % 2 == 0 then 4 else small * 4, if pass % 2 == 0 then small * 4 else 4
				for line = 0, small - 1 do
					local start = line * across
					local total = 0
					for i = 0, reach - 1 do
						total += readf32(from, start + i * along)
					end
					for i = 0, small - 1 do
						if i + reach < small then
							total += readf32(from, start + (i + reach) * along)
						end
						if i - reach - 1 >= 0 then
							total -= readf32(from, start + (i - reach - 1) * along)
						end
						writef32(to, start + i * along, total / (reach * 2 + 1))
					end
					if line % 32 == 0 then
						r.rest()
					end
				end
				from, to = to, from
				r.rest()
			end
			for i = 0, small * small * 4 - 4, 4 do
				writef32(halo, i, readf32(halo, i) + readf32(from, i) * glow / 2)
			end
		end
	end
	local out = buffer.create(size * size * 4)
	for y = 0, size - 1 do
		local v = math.clamp((y - 1.5) / 4, 0, small - 1.001)
		local row, fy = floor(v), v % 1
		for x = 0, size - 1 do
			local at = (y * stride + x) * 4
			local alpha, tone = readf32(alphas, at), readf32(tones, at)
			if glow > 0 and alpha < 1 then
				local u = math.clamp((x - 1.5) / 4, 0, small - 1.001)
				local i, fx = (row * small + floor(u)) * 4, u % 1
				local top = readf32(halo, i) * (1 - fx) + readf32(halo, i + 4) * fx
				local under = i + small * 4
				local low = readf32(halo, under) * (1 - fx) + readf32(halo, under + 4) * fx
				local soft = (1 - alpha) * min(top * (1 - fy) + low * fy, 1)
				if alpha + soft > 0.002 then
					tone = (tone * alpha + soft) / (alpha + soft)
				end
				alpha += soft
			end
			local a = floor(min(alpha, 1) * 255 + 0.5)
			local t = if a == 0 then 255 else floor(min(tone, 1) * 255 + 0.5) -- white under nothing: no dark fringe
			buffer.writeu32(out, (y * size + x) * 4, a * 16777216 + t * 65793)
		end
		if y % 8 == 0 then
			r.rest()
		end
	end
	return out
end

return Canvas
