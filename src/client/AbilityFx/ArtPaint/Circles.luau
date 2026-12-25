--!strict
-- The magic circle of each of the 21 types, drawn as white line work.
local Canvas = require(script.Parent.Canvas)
local Parts = require(script.Parent.Parts)

type Canvas = Canvas.Canvas

local PI, TAU = math.pi, math.pi * 2
local V, polar, bez, arc = vector.create, Canvas.polar, Canvas.bez, Canvas.arc
local tail, both, span, trace = Canvas.tail, Canvas.both, Canvas.span, Canvas.trace
local rune, runeRing, ticks, frame = Parts.rune, Parts.runeRing, Parts.ticks, Parts.frame
local leaf, tongue, loop, corners = Parts.leaf, Parts.tongue, Parts.loop, Parts.corners

local Circles = {} :: { [string]: (Canvas) -> () }

local function line(x0: number, y0: number, x1: number, y1: number, n: number?): Canvas.Points
	return trace(n or 16, function(t)
		return V(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, 0)
	end)
end

local function near(from: vector, list: { vector }): vector
	local best = list[1]
	for _, p in list do
		if vector.magnitude(p - from) < vector.magnitude(best - from) then
			best = p
		end
	end
	return best
end

function Circles.fire(c)
	c:spin(18, 0, function(k, i)
		local big = i % 2 == 0
		tongue(k:at(0, -0.7), if big then 0.29 else 0.2, 0.2, 0.3)
		if big then
			k:stroke(bez({ 0, -0.735, -0.03, -0.78, 0.03, -0.85 }), tail(24, 0.016, 0.3), "cut")
		end
	end)
	c:ring(0.7, 0.012)
	c:ring(0.665, 0.004)
	runeRing(c, 0.585, 18, 0.045, 101)
	c:ring(0.505, 0.006)
	c:spin(9, 0, function(k) -- licks that lean round the hearth
		k:stroke(bez({ 0, -0.2, 0.2, -0.24, 0.22, -0.42, 0.02, -0.485 }, 36), tail(36, 0.038, 0.4))
	end)
	c:ring(0.185, 0.008)
	tongue(c:at(0, 0.12), 0.27, 0.27, 0.28)
	c:stroke(bez({ 0, 0.085, -0.05, 0.04, 0.02, -0.04 }), tail(24, 0.03, 0.3), "cut")
end

function Circles.water(c)
	c:ring(0.955, 0.006)
	c:spin(12, 0, function(k) -- crests chasing each other
		Parts.curl(k:at(0, -0.79, 0.25), 0.125, 0.13, 1.25)
		k:stroke(arc(0.69, -PI / 2 - 0.02, -PI / 2 + 0.5, 24), tail(24, 0.02, 0.35))
	end)
	for _, ring in { V(0.625, 0.009, 0), V(0.585, 0.005, 0) } do
		c:stroke(
			loop(320, function(a)
				return ring.x + 0.016 * math.sin(16 * a)
			end),
			ring.y,
			nil,
			true
		)
	end
	runeRing(c, 0.49, 14, 0.042, 102)
	c:ring(0.415, 0.005)
	c:spin(5, 0, function(k) -- currents that meet in the middle
		k:stroke(
			trace(44, function(t)
				return polar(0.39 * (1 - t) ^ 0.8 + 0.02, -PI / 2 + 2.3 * t)
			end),
			tail(44, 0.05, 0.3)
		)
		k:dot(0.16, -0.32, 0.017)
	end)
	c:dot(0, 0, 0.05)
end

function Circles.ice(c)
	frame(c)
	c:stroke(corners(6, 0.9), 0.006, nil, true)
	c:spin(6, 0, function(k)
		local r0, r1, w = 0.1, 0.76, 0.017
		k:stroke({ V(0, -r0, 0), V(0, -r1, 0) }, { w, w * 0.35 })
		for j = 0, 5 do -- a frond of frost
			local y = r0 + (r1 - r0) * (0.25 + 0.62 * j / 6)
			local long = 0.36 * (r1 - r0) * (1 - 0.96 * math.abs(j / 6 - 0.35))
			for _, s in { -1, 1 } do
				k:stroke({ V(0, -y, 0), V(s * long * 0.87, -y - long / 2, 0) }, { w * 0.8, w * 0.15 })
				local m = V(s * long / 2, -y - long * 0.29, 0)
				k:stroke({ m, m - V(0, long * 0.34, 0) }, { w / 2, w * 0.12 })
			end
		end
		k:poly({ V(0, -0.885, 0), V(0.03, -0.825, 0), V(0, -0.77, 0), V(-0.03, -0.825, 0) })
	end)
	c:spin(6, PI / 6, function(k, i)
		k:stroke({ V(0, -0.3, 0), V(0, -0.56, 0) }, { 0.004, 0.012 })
		k:stroke({ V(0, -0.735, 0), V(0.052, -0.65, 0), V(0, -0.565, 0), V(-0.052, -0.65, 0) }, 0.007, nil, true)
		k:poly({ V(0, -0.735, 0), V(0.052, -0.65, 0), V(0, -0.65, 0) })
		for _, s in { -1, 1 } do
			rune(k:at(s * 0.235, -0.71, s * 0.32), Canvas.dice(10 + i), 0.036, 0.11)
		end
	end)
	c:stroke(corners(6, 0.24), 0.008, nil, true)
	c:stroke(corners(6, 0.1), 0.014, nil, true)
end

function Circles.lightning(c)
	frame(c)
	for _, ring in { V(0.83, 0.013, 0), V(0.79, 0.005, 0) } do
		local saw = table.create(42)
		for i = 0, 41 do
			local r = ring.x + (if i % 2 == 1 then 0.03 else -0.03) * (if i % 3 == 0 then 2 else 1)
			saw[i + 1] = polar(r, i * TAU / 42)
		end
		c:stroke(saw, ring.y, nil, true)
	end
	c:spin(7, 0, function(k)
		k:stroke(
			{ V(0.02, -0.16, 0), V(-0.045, -0.36, 0), V(0.035, -0.4, 0), V(-0.02, -0.72, 0) },
			{ 0.006, 0.03, 0.028, 0 }
		)
		k:stroke({ V(-0.045, -0.36, 0), V(-0.12, -0.5, 0) }, { 0.012, 0 })
		k:stroke({ V(0.035, -0.4, 0), V(0.115, -0.56, 0) }, { 0.012, 0 })
	end)
	local roll = Canvas.dice(6)
	c:spin(7, PI / 7, function(k)
		rune(k:at(0, -0.66), roll, 0.05, 0.1)
		k:stroke(arc(0.53, -PI / 2 - 0.26, -PI / 2 + 0.26, 24), both(24, 0.011, 0.6))
		k:dot(0, -0.47, 0.012)
	end)
	c:ring(0.155, 0.009)
	c:glint(0, 0, 0.13, 7, 0.32)
end

function Circles.wind(c)
	c:spin(3, 0, function(k)
		k:stroke(arc(0.94, 0.05, 1.85, 64), tail(64, 0.022, 0.8))
		k:stroke(arc(0.885, 0.35, 1.6, 48), tail(48, 0.009, 0.8))
	end)
	c:spin(9, 0, function(k) -- gusts that wind in to the still middle
		k:stroke(
			trace(56, function(t)
				return polar(0.84 - 0.62 * t ^ 0.85, 2.5 * t)
			end),
			tail(56, 0.036, 0.35)
		)
		k:stroke(
			trace(56, function(t)
				return polar(0.8 - 0.5 * t, 0.16 + 2 * t)
			end),
			tail(56, 0.008, 0.4)
		)
	end)
	c:ring(0.19, 0.006)
	Parts.curl(c:at(0.01, 0), 0.15, 0.1, 1.6)
end

function Circles.earth(c)
	local roll = Canvas.dice(31)
	c:spin(14, 0, function(k) -- a ring of fitted stones
		local half, o = PI / 14 - 0.018, 0.955 - roll(0, 0.035)
		local up = -PI / 2
		local stone = arc(o, up - half + 0.03, up + half - 0.03, 8)
		table.insert(stone, polar(o - 0.035, up + half))
		for _, p in arc(0.77, up + half, up - half, 8) do
			table.insert(stone, p)
		end
		table.insert(stone, polar(o - 0.035, up - half))
		k:poly(stone)
		k:poly({ V(-0.13, -0.905, 0), V(0.13, -0.905, 0), V(0.125, -0.805, 0), V(-0.125, -0.805, 0) }, "cut")
		rune(k:at(0, -0.855), roll, 0.04, 0.12)
	end)
	c:ring(0.72, 0.007)
	c:stroke(corners(7, 0.69), 0.016, nil, true)
	c:spin(7, PI / 7, function(k) -- strata
		for j, r in { 0.6, 0.545, 0.49, 0.435 } do
			local h = math.tan(PI / 7) * r * 0.9 * (1.14 - 0.14 * j)
			local y = -r * math.cos(PI / 7)
			k:stroke({
				V(-h, y, 0),
				V(-h * 0.2, y, 0),
				V(-h * 0.1, y - 0.016, 0),
				V(h * 0.35, y - 0.016, 0),
				V(h * 0.45, y, 0),
				V(h, y, 0),
			}, 0.0155 - 0.0025 * j)
		end
	end)
	c:spin(5, 0, function(k) -- the heart stone, split in five
		k:poly({ V(0, -0.055, 0), V(0.145, -0.215, 0), V(0.055, -0.3, 0), V(-0.09, -0.285, 0), V(-0.12, -0.2, 0) })
		k:stroke({ V(0.01, -0.13, 0), V(0.03, -0.22, 0), V(-0.03, -0.26, 0) }, { 0.004, 0.009, 0 }, "cut")
	end)
end

function Circles.nature(c)
	for _, turn in { 0, PI } do -- two stems plaited into a wreath
		c:stroke(
			loop(300, function(a)
				return 0.79 + 0.028 * math.sin(12 * a + turn)
			end),
			0.011,
			nil,
			true
		)
	end
	c:spin(24, 0, function(k, i)
		local out = i % 2 == 0
		leaf(k:at(0, if out then -0.8 else -0.77, if out then 0.55 else PI - 0.6), if out then 0.17 else 0.14, 0.27)
		if i % 4 == 1 then
			k:dot(0, -0.9, 0.018)
			k:stroke({ V(0, -0.8, 0), V(0, -0.89, 0) }, 0.005)
		end
	end)
	c:spin(6, 0, function(k) -- roots reach in, forking
		local s = bez({ 0, -0.6, 0.08, -0.5, -0.07, -0.38, 0.02, -0.24 }, 28)
		k:stroke(s, span(0.02, 0.003, 28))
		for i, j in { 7, 13, 18 } do
			local p, side = s[j], if i == 2 then -1 else 1
			k:stroke({ p, p + V(side * 0.045, 0.025, 0), p + V(side * 0.075, 0.09, 0) }, { 0.01, 0.006, 0.0015 })
		end
		k:stroke(arc(0.62, -PI / 2 - 0.44, -PI / 2 + 0.44, 32), both(32, 0.013, 0.5))
	end)
	c:spin(6, PI / 6, function(k)
		leaf(k:at(0, -0.4), 0.17, 0.25)
	end)
	c:ring(0.225, 0.006)
	Parts.flower(c, 0.2, 5)
end

function Circles.light(c)
	c:ring(0.6, 0.012)
	c:ring(0.565, 0.004)
	local reach = { 0.965, 0.76, 0.85, 0.76 }
	c:spin(36, 0, function(k, i)
		k:stroke(line(0, -0.63, 0, -reach[i % 4 + 1]), tail(16, if i % 4 == 0 then 0.02 else 0.011, 0.12))
	end)
	c:spin(9, PI / 9, function(k)
		k:ring(0.028, 0.006, 1, 0, -0.905)
		k:stroke(line(0, -0.52, 0, -0.2), tail(16, 0.013, 0.2))
	end)
	c:spin(9, 0, function(k) -- lenses
		for _, s in { -1, 1 } do
			k:stroke(bez({ 0, -0.16, s * 0.13, -0.34, 0, -0.535 }), 0.007)
		end
		k:glint(0, -0.37, 0.09, 4, 0.14)
	end)
	c:ring(0.125, 0.007)
	c:glint(0, 0, 0.125, 9, 0.35)
end

function Circles.time(c)
	frame(c, 0.955, 0.013, 0.032)
	ticks(c, 120, 0.865, 0.895, 0.0028)
	ticks(c, 24, 0.835, 0.895, 0.0075)
	c:ring(0.815, 0.005)
	c:spin(12, 0, function(k) -- hour marks as drops of sand, no numbers
		k:stroke(line(0, -0.795, 0, -0.7), tail(16, 0.018, 0.3))
	end)
	c:ring(0.67, 0.011)
	for i, at in { V(0, -0.36, 0), V(0.312, 0.18, 0), V(-0.312, 0.18, 0) } do
		local k = c:at(at.x, at.y)
		k:ring(0.255, 0.008)
		ticks(k, ({ 30, 24, 20 })[i], 0.205, 0.235, 0.004)
		k:ring(0.168, 0.0035)
		local a = at.x * 5 + at.y * 3 + 0.6
		k:at(0, 0, a):stroke(line(0, 0.035, 0, -0.19), tail(16, 0.012, 0.5))
		k:at(0, 0, a + 2.1):stroke(line(0, 0.035, 0, -0.125), tail(16, 0.016, 0.5))
		k:dot(0, 0, 0.022)
		k:dot(0, 0, 0.009, "cut")
	end
	c:spin(3, PI, function(k)
		k:stroke(arc(0.59, -PI / 2 - 0.36, -PI / 2 + 0.36, 32), both(32, 0.014, 0.5))
		k:glint(0, -0.5, 0.05)
	end)
	c:dot(0, 0, 0.03)
end

function Circles.space(c)
	frame(c)
	ticks(c, 60, 0.87, 0.895, 0.003)
	c:spin(24, 0, function(k) -- space sagging into the well
		k:stroke(
			trace(30, function(t)
				return polar(0.84 - 0.58 * t, -PI / 2 + 0.95 * t ^ 2.2)
			end),
			0.0036
		)
	end)
	for j = 0, 5 do
		c:ring(0.27 + 0.57 * (j / 5) ^ 0.72, 0.0032)
	end
	for _, w in
		{ { 0.7, 0.5, 0.075, 0.4 }, { 0.585, 2.7, 0.052, -0.5 }, { 0.74, 4.1, 0.045, 0.2 }, { 0.47, 5.3, 0.036, 0.9 } }
	do
		local p, m = polar(w[1], w[2]), w[3]
		c:dot(p.x, p.y, m * 1.75, "cut")
		local k = c:at(p.x, p.y, w[4])
		local belt = k:at(0, 0, 0, 1, 0.26)
		belt:ring(m * 1.65, 0.011)
		k:dot(0, 0, m * 1.05, "cut")
		k:dot(0, 0, m * 0.86)
		belt:stroke(arc(m * 1.65, 0.05, PI - 0.05), 0.024, "cut")
		belt:stroke(arc(m * 1.65, 0, PI), 0.011)
	end
	c:dot(0, 0, 0.245, "cut")
	c:ring(0.24, 0.004)
	c:ring(0.215, 0.007)
	c:ring(0.18, 0.012)
	c:spin(6, 0, function(k) -- light pulled in
		k:stroke(
			trace(30, function(t)
				return polar(0.165 - 0.12 * t, 1.9 * t)
			end),
			tail(30, 0.013, 0.2)
		)
	end)
	local roll = Canvas.dice(5)
	c:spin(10, 0.31, function(k)
		k:glint(0, -roll(0.62, 0.8), roll(0.02, 0.045))
	end)
end

function Circles.shadow(c)
	local roll = Canvas.dice(12)
	c:dot(0, 0, 0.95)
	c:dot(0.045, -0.05, 0.83, "cut")
	c:spin(28, 0, function(k) -- fingers of dark reaching in
		local long, w = roll(0.1, 0.27), roll(0.019, 0.032)
		k:stroke(bez({ 0, -0.8, 0.05, -0.8 + long / 2, roll(-0.05, 0.12), -0.8 + long }), span(w, 0, 24))
	end)
	c:ring(0.5, 0.006)
	runeRing(c, 0.435, 11, 0.04, 111)
	c:ring(0.37, 0.004)
	c:dot(0, 0, 0.3) -- eclipse: a dark disc with light only at its rim
	c:dot(0.022, -0.022, 0.268, "cut")
	c:at(0.012, -0.012, 0, 0.9):spin(5, 0, function(k)
		k:stroke(
			trace(30, function(t)
				return polar(0.25 - 0.21 * t, 1.6 * t)
			end),
			tail(30, 0.022, 0.3)
		)
	end)
	c:spin(7, 0.2, function(k)
		k:dot(0, -0.54, 0.011)
	end)
end

function Circles.blood(c)
	c:ring(0.95, 0.006)
	for i, w in { 0.024, 0.011 } do -- silk ribbons woven round
		local turn = if i == 1 then 0 else PI
		local wide = table.create(300)
		for j = 1, 300 do
			wide[j] = w * (0.42 + 0.58 * math.cos(9 * (j - 1) * TAU / 300 + turn) ^ 2)
		end
		c:stroke(
			loop(300, function(a)
				return 0.77 + 0.115 * math.sin(9 * a + turn)
			end),
			wide,
			nil,
			true
		)
	end
	c:spin(9, PI / 18, function(k)
		k:stroke(line(0, -0.815, 0, -0.745), tail(16, 0.02, 0.65))
	end)
	c:ring(0.6, 0.004)
	c:spin(7, 0, function(k) -- looping bows
		local bow = both(40, 0.022, 1.2)
		for i, w in bow do
			bow[i] = w + 0.004
		end
		k:stroke(bez({ 0, -0.1, 0.33, -0.35, 0.17, -0.62, 0, -0.55 }, 40), bow)
		k:stroke(bez({ 0, -0.55, -0.11, -0.5, -0.09, -0.34 }), tail(24, 0.018, 0.25))
	end)
	c:ring(0.115, 0.006)
	local drop = arc(0.045, -0.5, PI + 0.5, 24, 0, 0.025)
	table.insert(drop, V(0, -0.085, 0))
	c:stroke(drop, 0.004, nil, true)
	c:dot(0, 0.025, 0.028)
end

function Circles.sound(c)
	c:ring(0.955, 0.005)
	for _, w in { { 0.8, 0.105, 96, 3 }, { 0.49, 0.06, 60, 2.5 } } do
		c:stroke(
			loop(w[3] * 10, function(a)
				return w[1] + w[2] * math.sin(w[3] * a) * (0.18 + 0.82 * math.cos(w[4] * a) ^ 2)
			end),
			0.0062,
			nil,
			true
		)
	end
	c:ring(0.655, 0.013)
	c:ring(0.615, 0.004)
	c:spin(72, 0, function(k, i)
		local h = 0.02 + 0.075 * math.abs(math.sin(i * PI / 12)) * (0.6 + 0.4 * math.abs(math.sin(i * 1.7)))
		k:stroke({ V(0, -0.27, 0), V(0, -0.27 - h, 0) }, 0.0062)
	end)
	c:ring(0.245, 0.006)
	c:dot(0, 0, 0.05)
	c:ring(0.11, 0.009)
	c:ring(0.165, 0.006)
end

function Circles.illusion(c)
	frame(c)
	for j = 0, 10 do -- turning frames that seem to breathe
		local frameLine = {}
		for k = 0, 4 do
			local p = polar(0.9 * 0.885 ^ j, k * TAU / 5 + j * 0.135)
			local q = polar(0.9 * 0.885 ^ j, (k + 1) * TAU / 5 + j * 0.135)
			local m = (p + q) * 0.56
			for i = 0, 9 do
				local t = i / 10
				table.insert(frameLine, p * (1 - t) ^ 2 + m * (2 * t * (1 - t)) + q * (t * t))
			end
		end
		c:stroke(frameLine, 0.012 - 0.0008 * j, nil, true)
	end
	c:dot(0, 0, 0.29, "cut")
	c:ring(0.285, 0.006)
	for _, k in { 1, 0.88 } do
		local lid = bez({ -0.24 * k, 0, 0, -0.24 * k, 0.24 * k, 0 })
		for i = 23, 2, -1 do
			table.insert(lid, V(lid[i].x, -lid[i].y, 0))
		end
		c:poly(lid, if k == 1 then 1 else "cut")
	end
	c:stroke(
		trace(96, function(t)
			return polar(0.092 * (1 - t) + 0.004, 3.2 * TAU * t)
		end),
		0.0095
	)
	c:spin(5, 0.35, function(k)
		k:glint(0, -0.79, 0.05)
	end)
end

function Circles.spirit(c)
	c:ring(0.95, 0.005)
	c:spin(36, 0, function(k, i) -- bead string
		k:dot(0, -0.9, if i % 6 == 0 then 0.021 else 0.0115)
	end)
	c:spin(9, 0, function(k) -- ghost flames, all leaning one way
		tongue(k:at(0, -0.545, 0.32), 0.33, 0.21, 0.36)
		k:at(0, -0.575, 0.32):stroke(bez({ 0, 0, -0.03, -0.06, 0.03, -0.12 }), tail(24, 0.026, 0.3), "cut")
		k:at(0, 0, PI / 9):stroke(bez({ 0, -0.56, -0.03, -0.65, 0.04, -0.76 }), tail(24, 0.012, 0.3))
	end)
	c:ring(0.5, 0.009)
	c:ring(0.465, 0.0035)
	c:spin(6, 0, function(k)
		k:stroke(bez({ 0, -0.2, 0.12, -0.26, 0.02, -0.42 }), tail(24, 0.02, 0.35))
		k:stroke(bez({ 0, -0.2, -0.12, -0.26, -0.02, -0.42 }), tail(24, 0.012, 0.35))
		k:dot(0, -0.31, 0.016)
	end)
	c:ring(0.15, 0.006)
	tongue(c:at(0, 0.085), 0.21, 0.28, 0.25)
end

function Circles.stars(c)
	frame(c)
	ticks(c, 72, 0.875, 0.9, 0.003)
	c:ring(0.86, 0.004)
	local roll = Canvas.dice(29)
	local outer, inner = {}, {}
	for i = 1, 17 do
		outer[i] = polar(roll(0.62, 0.79), TAU * (i + roll(-0.25, 0.25)) / 17)
	end
	for i = 1, 9 do
		inner[i] = polar(roll(0.38, 0.5), TAU * (i + roll(-0.3, 0.3)) / 9)
	end
	local function join(a: vector, b: vector)
		local d = vector.normalize(b - a) * 0.035
		c:stroke({ a + d, b - d }, 0.0042)
	end
	for i, p in outer do
		if i % 5 ~= 4 then
			join(p, outer[i % 17 + 1])
		end
	end
	for i, p in inner do
		join(p, near(p, outer))
		if i % 3 ~= 0 then
			join(p, inner[i % 9 + 1])
		end
	end
	for i, p in table.move(inner, 1, 9, 18, outer) do
		if i % 3 == 0 then
			c:glint(p.x, p.y, 0.062, 4, 0.12)
		else
			c:dot(p.x, p.y, 0.013 + 0.006 * (i % 2))
		end
	end
	c:ring(0.29, 0.005)
	c:glint(0, 0, 0.275, 7, 0.24)
	c:dot(0, 0, 0.05, "cut")
	c:dot(0, 0, 0.026)
end

function Circles.ink(c)
	local roll = Canvas.dice(44)
	for i = 0, 25 do -- one breath of a wet brush: its hairs run dry one by one
		local lane = i / 25 * 2 - 1
		local from, to =
			-PI * 0.62 + roll(0, 0.05) + lane * lane * 0.05,
			TAU * (0.955 - roll(0, 0.62) * (0.35 + 0.65 * math.abs(lane)))
		c:stroke(
			trace(72, function(t)
				local a = t * to
				local whole = a / TAU
				return polar(0.8 - 0.045 * whole + 0.012 * math.sin(a * 2) + lane * 0.118 * (1 - 0.6 * whole), from + a)
			end),
			both(72, roll(0.006, 0.0105), 0.3)
		)
	end
	for _ = 1, 40 do
		local d = roll(0.62, 0.95)
		local p = polar(d, -PI * 0.62 + roll(-0.6, 0.6) + roll(-0.6, 0.6))
		c:dot(p.x, p.y, roll(0.002, 0.007) + roll(0, 0.006))
	end
	c:spin(7, 0, function(k)
		k:stroke(bez({ 0, -0.6, 0.06, -0.53, 0.01, -0.42 }), tail(24, 0.024, 0.3))
		k:at(0, 0, PI / 7):dot(0, -0.52, 0.011)
	end)
	c:stroke(
		trace(96, function(t)
			return polar(0.05 + 0.27 * t ^ 0.9, 2.1 * TAU * t)
		end),
		tail(96, 0.034, 0.7)
	)
end

function Circles.threads(c)
	frame(c)
	local pins = corners(48, 0.88)
	for _, skip in { 19, 13 } do -- strung like a loom
		for i, p in pins do
			c:stroke({ p, pins[(i + skip - 1) % 48 + 1] }, 0.0028)
		end
	end
	for _, p in pins do
		c:dot(p.x, p.y, 0.0125)
	end
	c:dot(0, 0, 0.275, "cut")
	for i = 0, 2 do -- a plait
		c:stroke(
			loop(200, function(a)
				return 0.235 + 0.03 * math.sin(8 * a + i * TAU / 3)
			end),
			0.0068,
			nil,
			true
		)
	end
	local rose = {}
	for i = 0, 239 do
		local a = i / 240 * 2 * TAU
		rose[i + 1] = polar(0.15 * math.cos(2.5 * a), a)
	end
	c:stroke(rose, 0.0075, nil, true)
	c:spin(6, PI / 6, function(k) -- needles
		k:stroke(line(0, -0.585, 0, -0.83), tail(16, 0.024, 0.18), "cut")
		k:stroke(line(0, -0.6, 0, -0.82), tail(16, 0.013, 0.18))
		k:stroke({ V(0, -0.632, 0), V(0, -0.655, 0) }, 0.0045, "cut")
	end)
end

function Circles.mirrors(c)
	frame(c)
	local h = math.tan(PI / 10) * 0.93
	c:spin(10, 0, function(k) -- outer panes with a slanting shine
		k:stroke({
			V(-h * 0.885, -0.885, 0),
			V(h * 0.885, -0.885, 0),
			V(h * 0.62, -0.62, 0),
			V(-h * 0.62, -0.62, 0),
		}, 0.008, nil, true)
		k:poly({ V(-0.12, -0.855, 0), V(-0.03, -0.855, 0), V(-0.11, -0.655, 0), V(-0.16, -0.655, 0) })
		k:poly({ V(0, -0.855, 0), V(0.022, -0.855, 0), V(-0.058, -0.655, 0), V(-0.08, -0.655, 0) })
	end)
	c:spin(10, PI / 10, function(k, i)
		k:stroke({ V(0, -0.6, 0), V(0.085, -0.45, 0), V(0, -0.27, 0), V(-0.085, -0.45, 0) }, 0.0065, nil, true)
		local side = if i % 2 == 1 then 1 else -1
		k:poly({ V(0, -0.58, 0), V(side * 0.07, -0.45, 0), V(0, -0.45, 0) })
		if side == 1 then
			k:poly({ V(0, -0.3, 0), V(-0.07, -0.45, 0), V(0, -0.45, 0) })
		end
	end)
	c:stroke(corners(10, 0.25), 0.009, nil, true)
	local cut = corners(10, 0.225)
	for i = 1, 9, 2 do
		c:poly({ V(0, 0, 0), cut[i], cut[i + 1] })
		c:stroke({ V(0, 0, 0), cut[i] }, 0.005, "cut")
	end
	c:glint(0, 0, 0.13, 4, 0.1, "cut")
	c:glint(0, 0, 0.1, 4, 0.1)
end

function Circles.metal(c)
	Parts.gear(c, 0.86, 28, 0.095)
	c:dot(0, 0, 0.785, "cut")
	c:ring(0.755, 0.006)
	local roll = Canvas.dice(55)
	c:spin(7, 0, function(k) -- riveted plates with hammer marks
		local up = -PI / 2
		local plate = arc(0.71, up - 0.388, up + 0.388, 20)
		table.move(arc(0.48, up + 0.348, up - 0.348, 20), 1, 20, 21, plate)
		k:stroke(plate, 0.0095, nil, true)
		for _, s in { -1, 1 } do
			for _, r in { 0.665, 0.525 } do
				local p = polar(r, up + s * 0.3)
				k:dot(p.x, p.y, 0.014)
			end
		end
		for j = 0, 8 do
			local q, a = polar(roll(0.53, 0.66), up - 0.2 + 0.05 * j + roll(-0.02, 0.02)), roll(0, 1)
			k:stroke(arc(roll(0.018, 0.032), a, a + 1.9, 12, q.x, q.y), both(12, 0.0065, 0.6))
		end
	end)
	Parts.gear(c, 0.36, 14, 0.055)
	c:dot(0, 0, 0.3, "cut")
	c:spin(7, 0, function(k)
		k:stroke({ V(0, -0.12, 0), V(0, -0.31, 0) }, { 0.03, 0.018 })
	end)
	c:ring(0.12, 0.028)
	c:stroke(corners(6, 0.055), 0.008, nil, true)
end

function Circles.poison(c)
	c:ring(0.95, 0.005)
	local wide = table.create(280)
	for i = 1, 280 do
		wide[i] = 0.02 + 0.008 * math.sin(14 * (i - 1) * TAU / 280)
	end
	c:stroke(
		loop(280, function(a)
			return 0.86 + 0.012 * math.sin(7 * a)
		end),
		wide,
		nil,
		true
	)
	local roll = Canvas.dice(19)
	c:spin(21, 0, function(k) -- the ring drips inward
		local long = roll(0.05, 0.17)
		k:stroke({ V(0, -0.86, 0), V(0, -0.86 + long, 0) }, { 0.024, 0.007 })
		k:dot(0, -0.86 + long, 0.0155)
	end)
	c:spin(9, 0.17, function(k)
		k:ring(roll(0.02, 0.042), 0.0055, 1, roll(-0.06, 0.06), -roll(0.59, 0.66))
	end)
	c:ring(0.53, 0.006)
	c:spin(7, 0, function(k) -- a hooked bloom
		local petal = bez({ 0, -0.12, 0.18, -0.24, 0.15, -0.44, -0.05, -0.5 })
		table.move(bez({ -0.05, -0.5, 0.03, -0.4, -0.05, -0.27, 0, -0.12 }), 1, 24, 25, petal)
		k:poly(petal)
		k:stroke(bez({ 0.02, -0.19, 0.08, -0.32, 0.02, -0.44 }), both(24, 0.0065, 0.7), "cut")
		k:stroke(bez({ -0.03, -0.21, -0.09, -0.31, -0.075, -0.4 }), tail(24, 0.008, 0.4))
		k:dot(-0.078, -0.415, 0.0135)
	end)
	c:ring(0.115, 0.011)
	c:dot(-0.03, 0.015, 0.032)
	c:dot(0.037, -0.022, 0.024)
	c:dot(0.028, 0.045, 0.014)
end

return Circles
