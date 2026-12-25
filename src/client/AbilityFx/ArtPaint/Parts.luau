--!strict
-- Drawings that several pictures share: runes, leaves, flames, wave crests, blossoms, bolts and gears. All invented here.
local Canvas = require(script.Parent.Canvas)

local Parts = {}

type Canvas = Canvas.Canvas
type Tone = number | "cut"

local PI, TAU = math.pi, math.pi * 2
local V, polar, bez, arc, tail, both = vector.create, Canvas.polar, Canvas.bez, Canvas.arc, Canvas.tail, Canvas.both

-- One invented mark: a stem, a curl or bar, and a dot. Not taken from any script.
function Parts.rune(c: Canvas, roll: (number, number) -> number, r: number, w: number, tone: Tone?)
	local lean, kind = roll(-0.25, 0.25), math.floor(roll(0, 4.999))
	local side, y = if roll(0, 1) < 0.5 then 1 else -1, roll(-0.55, 0.1)
	local k = c:at(0, 0, 0, r)
	local stem = tail(24, w * 1.5, 0.4)
	for i, v in stem do
		stem[i] = v + w * 0.3
	end
	k:stroke(bez({ lean, -1, -lean, 0, lean / 2, 1 }), stem, tone)
	if kind == 0 then
		k:at(0, 0, 0, side, 1):stroke(arc(0.38, -PI / 2, PI * 0.75, 18, 0, y + 0.38), w * 0.8, tone)
	elseif kind == 1 then
		k:stroke(bez({ 0, y, side * 0.7, y - 0.35, side * 0.62, y + 0.45 }), tail(24, w * 1.4, 0.3), tone)
	elseif kind == 2 then
		for _, q in { 0, 0.42 } do
			k:stroke(bez({ -0.45, y + q, 0, y + q + 0.16, 0.45, y + q - 0.1 }), both(24, w, 0.5), tone)
		end
	elseif kind == 3 then
		k:ring(0.27, w * 0.6, tone, side * 0.38, y + 0.2)
	else
		k:stroke(bez({ 0, y, side * 0.6, y, side * 0.5, y + 0.7 }), w * 0.8, tone)
		k:stroke(bez({ 0, y + 0.5, -side * 0.5, y + 0.4, -side * 0.5, y - 0.2 }), w * 0.7, tone)
	end
	k:dot(-side * 0.42, if y < -0.2 then 0.62 else -0.6, w * 1.25, tone)
end

function Parts.runeRing(c: Canvas, r: number, n: number, size: number, seed: number)
	local roll = Canvas.dice(seed)
	c:spin(n, 0, function(k)
		Parts.rune(k:at(0, -r), roll, size, 0.1)
	end)
end

function Parts.ticks(c: Canvas, n: number, r0: number, r1: number, w: number, tone: Tone?)
	c:spin(n, 0, function(k)
		k:stroke({ V(0, -r0, 0), V(0, -r1, 0) }, w, tone)
	end)
end

function Parts.frame(c: Canvas, r: number?, thick: number?, gap: number?)
	local at, w = r or 0.95, thick or 0.012
	c:ring(at, w)
	c:ring(at - (gap or 0.03), w * 0.35)
end

-- A leaf from the origin pointing up, with cut veins.
function Parts.leaf(c: Canvas, length: number, wide: number, tone: Tone?, plain: boolean?, bend: number?)
	local k = c:at(0, 0, 0, length)
	local s = bez({ 0, 0, bend or 0, -0.5, 0, -1 }, 30)
	local out, back = {}, {}
	for i, p in s do
		local t = (i - 1) / 29
		local w = V(wide * math.max(math.sin(PI * t ^ 0.75), 0) ^ 0.9 * (1 - 0.25 * t), 0, 0)
		out[i], back[31 - i] = p + w, p - w
	end
	table.move(back, 1, 30, 31, out)
	k:poly(out, tone)
	if not plain then
		k:stroke({ s[2], s[14], s[26] }, { 0.03, 0.018, 0.006 }, "cut")
		for _, i in { 8, 13, 18, 22 } do
			for _, side in { -1, 1 } do
				local p, w = s[i], out[i].x - s[i].x
				k:stroke(
					{ p, p + V(side * w * 0.4, -0.06, 0), p + V(side * w * 0.72, -0.14, 0) },
					{ 0.014, 0.01, 0.004 },
					"cut"
				)
			end
		end
	end
end

-- A flame lick from the origin going up: low belly, S-curve, fine point.
function Parts.tongue(c: Canvas, length: number, wide: number, sway: number, tone: Tone?)
	c:at(0, 0, 0, length)
		:stroke(bez({ 0, 0, -sway, -0.35, sway * 1.3, -0.6, sway / 2, -1 }, 36), tail(36, wide, 0.22), tone)
end

-- A wave crest that rolls into a spiral.
function Parts.curl(c: Canvas, size: number, w: number, turns: number, tone: Tone?)
	local n = 56
	local wide = table.create(n, 0)
	for i = 1, n do
		wide[i] = w * (0.25 + 1.5 * math.sin(PI * math.min((i - 1) / (n - 1) * 0.9 + 0.05, 1)) ^ 0.8)
	end
	c:at(0, 0, 0, size):stroke(
		Canvas.trace(n, function(t)
			return polar(1 - 0.86 * t ^ 0.8, -PI * 0.9 + t * turns * TAU)
		end),
		wide,
		tone
	)
end

-- A blossom petal pointing up, with a small notch in its tip.
function Parts.petal(c: Canvas, length: number, wide: number, tone: Tone?, notch: number)
	local out = bez({ 0, 0, wide * 1.5, -0.28, wide * 1.25, -1, wide * 0.32, -1 }, 20)
	table.insert(out, V(0, notch - 1, 0))
	for i = 20, 1, -1 do
		table.insert(out, V(-out[i].x, out[i].y, 0))
	end
	c:at(0, 0, 0, length):poly(out, tone)
end

function Parts.flower(c: Canvas, r: number, n: number, tone: Tone?, wide: number?)
	local f = c:at(0, 0, 0, r)
	f:spin(n, 0, function(k)
		Parts.petal(k:at(0, -0.12), 0.88, wide or 0.34, tone, 0.12)
		k:stroke({ V(0, -0.24, 0), V(0, -0.62, 0) }, { 0.028, 0.004 }, "cut")
	end)
	f:dot(0, 0, 0.19, "cut")
	f:dot(0, 0, 0.12)
	f:spin(n, PI / n, function(k)
		k:dot(0, -0.27, 0.03)
	end)
end

function Parts.gear(c: Canvas, r: number, teeth: number, depth: number, tone: Tone?)
	local out, step = {}, TAU / teeth
	for i = 0, teeth - 1 do
		local a = i * step
		table.insert(out, polar(r, a + 0.04 * step))
		table.insert(out, polar(r + depth, a + 0.14 * step))
		table.insert(out, polar(r + depth, a + 0.42 * step))
		table.insert(out, polar(r, a + 0.52 * step))
		table.insert(out, polar(r, a + 0.76 * step))
	end
	c:poly(out, tone)
end

-- A regular polygon of n corners, the first one up.
function Parts.corners(n: number, r: number): Canvas.Points
	local out = table.create(n)
	for i = 1, n do
		out[i] = polar(r, (i - 1) * TAU / n - PI / 2)
	end
	return out
end

-- A wavy closed line round the middle: radius(angle).
function Parts.loop(n: number, radius: (a: number) -> number): Canvas.Points
	local out = table.create(n)
	for i = 1, n do
		local a = (i - 1) * TAU / n
		out[i] = polar(radius(a), a)
	end
	return out
end

return Parts
