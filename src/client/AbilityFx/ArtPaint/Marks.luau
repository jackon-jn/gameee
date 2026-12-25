--!strict
-- Ground marks, sweeps, hits and the small things that fly about, drawn in white and grey.
local Canvas = require(script.Parent.Canvas)
local Parts = require(script.Parent.Parts)

type Canvas = Canvas.Canvas
type Points = Canvas.Points

local PI, TAU = math.pi, math.pi * 2
local CORE, BODY, RIM, DEEP = Canvas.CORE, Canvas.BODY, Canvas.RIM, Canvas.DEEP
local V, polar, bez, arc = vector.create, Canvas.polar, Canvas.bez, Canvas.arc
local tail, both, span, trace = Canvas.tail, Canvas.both, Canvas.span, Canvas.trace
local loop, noise, sin, cos, clamp = Parts.loop, math.noise, math.sin, math.cos, math.clamp

local Marks = {} :: { [string]: (Canvas) -> () }

local function smooth(a: number, b: number, x: number): number
	local t = clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function joined(...: Points): Points
	local out: Points = {}
	for _, part in { ... } do
		table.move(part, 1, #part, #out + 1, out)
	end
	return out
end

local function moved(pts: Points, scale: number, middle: vector?): Points
	local m = middle or V(0, 0, 0)
	local out = table.create(#pts)
	for i, p in pts do
		out[i] = m + (p - m) * scale
	end
	return out
end

-- Ground marks --------------------------------------------------------------------------------------------------------

function Marks.markCrack(c)
	local roll = Canvas.dice(91)
	local arms: { Points } = {}
	for i = 1, 11 do
		local a = TAU * (i + roll(-0.28, 0.28)) / 11
		arms[i] = Canvas.zigzag(polar(0.05, a), polar(roll(0.72, 0.96), a + roll(-0.12, 0.12)), roll, 0.085, 4)
		local arm = arms[i]
		local n = #arm
		c:stroke(arm, span(0.032 * roll(0.7, 1.1), 0, n))
		for _ = 1, 4 do
			local j = math.floor(roll(4, n - 3))
			local d = arm[j + 1] - arm[j]
			local b = math.atan2(d.y, d.x) + (if roll(0, 1) < 0.5 then -1 else 1) * roll(0.45, 0.95)
			local fork = Canvas.zigzag(arm[j], arm[j] + polar(roll(0.1, 0.26), b), roll, 0.11, 3)
			c:stroke(fork, span(0.014 * (1.2 - j / n), 0, #fork))
		end
		c:stroke({ V(0, 0, 0), arm[1] }, 0.03)
	end
	for _, ring in { V(0.24, 0.013, 0), V(0.46, 0.009, 0), V(0.7, 0.006, 0) } do -- broken rings between the arms
		for i, p in arms do
			if roll(0, 1) < 0.72 then
				local q = arms[i % 11 + 1]
				local to = clamp(math.floor(ring.x * #q * roll(0.85, 1.1)) + 1, 1, #q)
				local gap = Canvas.zigzag(p[math.floor(ring.x * #p) + 1], q[to], roll, 0.07, 3)
				local wide = table.create(#gap)
				for k = 1, #gap do
					wide[k] = ring.y * (0.45 + 0.55 * math.abs(2 * (k - 1) / (#gap - 1) - 1))
				end
				c:stroke(gap, wide)
			end
		end
	end
end

function Marks.markScorch(c)
	local roll = Canvas.dice(95)
	-- Soot thins out toward the edge: rounded washes laid over each other, no spikes.
	for layer, wash in { V(0.8, 0.16, 0), V(0.7, 0.22, 0), V(0.6, 0.35, 0), V(0.5, 0.6, 0), V(0.42, 1, 0) } do
		c:poly(
			loop(120, function(a)
				local x, y = cos(a), sin(a)
				return wash.x
					+ 0.14 * noise(x * 1.6 + layer * 0.35, y * 1.6 + 9, 3)
					+ 0.05 * noise(x * 4, y * 4 + layer, 5)
			end),
			DEEP,
			wash.y
		)
	end
	for _ = 1, 26 do
		local p = polar(roll(0.66, 0.92), roll(0, TAU))
		c:dot(p.x, p.y, roll(0.005, 0.013), DEEP, 0.5)
	end
	for i = 0, 6 do -- glowing seams in the char
		local a = TAU * (i + roll(-0.3, 0.3)) / 7
		local seam = Canvas.zigzag(polar(0.03, a), polar(roll(0.28, 0.4), a + roll(-0.3, 0.3)), roll, 0.12, 4)
		c:stroke(seam, tail(#seam, roll(0.014, 0.022), 0.2))
		local fork = Canvas.zigzag(seam[8], seam[8] + polar(roll(0.08, 0.15), a + 0.9), roll, 0.12, 3)
		c:stroke(fork, span(0.008, 0, #fork))
	end
end

function Marks.markFrost(c)
	local roll = Canvas.dice(35)
	for k = 0, 2 do
		c:poly(
			loop(90, function(a)
				return 0.86 - 0.17 * k + 0.11 * noise(cos(a) * 3.4 + k * 5, sin(a) * 3.4, 3)
			end),
			BODY,
			0.12
		)
	end
	for i = 0, 15 do
		local k, even = c:at(0, 0, TAU * (i + roll(-0.2, 0.2)) / 16), i % 2 == 0
		local long = if even then 0.96 else roll(0.55, 0.72)
		local spine = bez({ 0, -0.04, roll(-0.09, 0.09), -long / 2, 0, -long }, 40)
		k:stroke(spine, span(0.012, 0.002, 40))
		for j = 5, 38, 3 do -- feathered like window frost
			local side = 0.2 * long * sin(PI * (j - 1) / 40) ^ 0.7 * roll(0.75, 1.1) * (if even then 1 else 0.7)
			for _, s in { -1, 1 } do
				local p = spine[j]
				local e = p + V(s * side * 0.62, -side * 0.62, 0)
				k:stroke({ p, p + V(s * side * 0.36, -side * 0.27, 0), e }, { 0.0068, 0.004, 0.001 })
				local b = p + (e - p) * 0.55
				k:stroke({ b, b + V(s * side * 0.02, -side * 0.28, 0) }, { 0.004, 0.001 })
			end
		end
	end
	c:stroke(Parts.corners(6, 0.2), 0.006, nil, true)
end

function Marks.markRipple(c)
	local function wobble(a: number): number
		return 1 - 0.016 * sin(3 * a + 1) - 0.01 * sin(5 * a + 3)
	end
	c:poly(
		loop(160, function(a)
			return 0.93 * wobble(a)
		end),
		RIM,
		0.28
	)
	for k, ring in { V(0.9, 0.026, 0), V(0.7, 0.03, 0), V(0.49, 0.026, 0), V(0.3, 0.02, 0), V(0.13, 0.016, 0) } do
		local wide, inner = table.create(200, 0), table.create(200, 0)
		for i = 1, 200 do
			wide[i] = ring.y * (0.71 + 0.29 * sin((i - 1) * TAU / 100 + (k - 1) * 1.9))
			inner[i] = math.max(wide[i] * 0.36 - 0.002, 0)
		end
		for layer, w in { wide, inner } do
			c:stroke(
				loop(200, function(a)
					return (ring.x + (layer - 1) * ring.y * 0.18) * wobble(a)
				end),
				w,
				if layer == 1 then BODY else CORE,
				true
			)
		end
	end
end

function Marks.markInk(c)
	local roll = Canvas.dice(14)
	c:poly(
		loop(140, function(a)
			return 0.44 + 0.1 * noise(cos(a) * 1.8 + 3, sin(a) * 1.8, 7) + 0.03 * noise(cos(a) * 7, sin(a) * 7, 2)
		end),
		BODY
	)
	for i = 0, 16 do -- a neck thins out, then the drop
		local a, far, w = TAU * (i + roll(-0.35, 0.35)) / 17, roll(0.5, 0.84), roll(0.03, 0.062)
		local k = c:at(0, 0, a)
		k:stroke(
			{ V(0.36, 0, 0), V(0.42, 0, 0), V(far * 0.8, 0, 0), V(far, 0, 0) },
			{ w * 2.2, w, w * 0.32, w * 0.5 },
			BODY
		)
		k:dot(far, 0, w, BODY)
		if roll(0, 1) < 0.6 then
			k:dot(math.min(0.93, far + roll(0.09, 0.17)), roll(-0.02, 0.02), w * 0.42, BODY)
		end
	end
	c:poly(
		loop(100, function(a)
			return 0.33 + 0.09 * noise(cos(a) * 1.8 + 3, sin(a) * 1.8, 7)
		end),
		0.7
	)
	c:stroke(arc(0.375, PI * 1.02, PI * 1.62, 40), both(40, 0.03, 0.6)) -- wet shine
	c:stroke(arc(0.36, PI * 1.68, PI * 1.78, 16), both(16, 0.02, 0.6))
end

function Marks.markShadow(c)
	local roll = Canvas.dice(7)
	c:dot(0, 0, 0.62, DEEP)
	for i = 0, 25 do -- fingers of dark curling out
		local a, long, lean = TAU * (i + roll(-0.3, 0.3)) / 26, roll(0.72, 0.97), roll(0.35, 0.6)
		c:stroke(
			trace(28, function(t)
				return polar(0.45 + (long - 0.45) * t, a - lean * t * t)
			end),
			span(roll(0.07, 0.1), 0, 28),
			DEEP
		)
	end
	c:dot(0, 0, 0.53, 0.55)
	for i = 0, 4 do
		for k = 0, 1 do
			c:stroke(
				trace(44, function(t)
					return polar(0.5 - 0.36 * t - 0.05 * k, TAU * i / 5 + 0.3 * k + 1.9 * t)
				end),
				tail(44, if k == 0 then 0.034 else 0.01, 0.35)
			)
		end
	end
	c:dot(0, 0, 0.1, DEEP)
	c:ring(0.115, 0.006)
end

function Marks.markFlowers(c)
	local roll = Canvas.dice(23)
	local spots: Points = {} -- x, y and size
	for _ = 1, 700 do
		local p = polar(0.93 * math.sqrt(roll(0, 1)), roll(0, TAU))
		local far = vector.magnitude(p)
		local s = roll(0.07, 0.15) * (1.1 - 0.45 * far)
		local free = far + s < 0.97
		for _, q in spots do
			free = free and vector.magnitude(p - V(q.x, q.y, 0)) > (s + q.z) * 0.93
		end
		if free then
			table.insert(spots, V(p.x, p.y, s))
		end
	end
	for _, p in spots do
		for _ = 1, 3 do
			Parts.leaf(c:at(p.x, p.y, roll(0, TAU)), p.z * 1.55, 0.2, RIM, true)
		end
	end
	for i, p in spots do
		local k, n = c:at(p.x, p.y, roll(0, TAU)), if i % 3 == 0 then 6 else 5
		k:dot(0, 0, p.z * 0.95, DEEP, 0.5)
		k:spin(n, 0, function(petal)
			Parts.petal(petal:at(0, -p.z * 0.12), p.z * 0.88, 0.36, if i % 2 == 0 then BODY else CORE, 0.12)
		end)
		k:dot(0, 0, p.z * 0.2, DEEP)
		k:dot(0, 0, p.z * 0.1)
	end
end

function Marks.markStars(c)
	local roll = Canvas.dice(64)
	for k = 0, 2 do -- mist
		c:poly(
			loop(80, function(a)
				return 0.8 - 0.2 * k + 0.2 * noise(cos(a) * 1.4 + k * 3, sin(a) * 1.4, 3)
			end),
			BODY,
			0.07
		)
	end
	c:ring(0.95, 0.006)
	Parts.ticks(c, 90, 0.91, 0.935, 0.003)
	for _, r in { 0.3, 0.6 } do
		c:spin(40, 0, function(k)
			k:stroke(arc(r, 0, TAU * 0.55 / 40, 5), 0.0028, BODY)
		end)
	end
	local stars: Points = {}
	for _ = 1, 400 do
		local p = polar(0.86 * math.sqrt(roll(0, 1)), roll(0, TAU))
		local free = #stars < 30
		for _, q in stars do
			free = free and vector.magnitude(p - q) > 0.15
		end
		if free then
			table.insert(stars, p)
		end
	end
	for i, p in stars do -- each star joins the nearest one after it
		local best, at = 0.42, nil
		for j = i + 1, #stars do
			local d = vector.magnitude(stars[j] - p)
			if d < best then
				best, at = d, stars[j]
			end
		end
		if at then
			local d = vector.normalize(at - p) * 0.03
			c:stroke({ p + d, at - d }, 0.0045, BODY)
		end
	end
	for _, p in stars do
		c:glint(p.x, p.y, roll(0.04, 0.09), 4, 0.12)
	end
	for i = 1, 90 do
		local p = polar(0.9 * math.sqrt(roll(0, 1)), roll(0, TAU))
		c:dot(p.x, p.y, roll(0.002, 0.005), if i % 2 == 0 then RIM else BODY)
	end
end

function Marks.markRunes(c)
	local roll = Canvas.dice(88)
	c:ring(0.95, 0.009)
	c:ring(0.92, 0.0035)
	for _, row in { V(0.2, 0.42, 7), V(0.44, 0.66, 12), V(0.68, 0.89, 18) } do -- paving, each stone with its own mark
		local n, half = row.z, PI / row.z - 0.022 / row.y
		c:spin(n, roll(0, 1), function(k)
			local up = -PI / 2
			k:stroke(
				joined(arc(row.y, up - half, up + half, 14), arc(row.x, up + half, up - half, 14)),
				0.0045,
				BODY,
				true
			)
			Parts.rune(k:at(0, -(row.x + row.y) / 2), roll, 0.082, 0.085)
		end)
	end
	c:ring(0.17, 0.007)
	c:glint(0, 0, 0.15, 7, 0.36)
end

function Marks.markPoison(c)
	local function pool(inset: number): Points
		return loop(200, function(a)
			return 0.86
				- inset
				+ 0.045 * sin(8 * a + 0.8 * sin(3 * a))
				+ 0.05 * noise(cos(a) * 2.6 + 9, sin(a) * 2.6, 3)
		end)
	end
	c:poly(pool(0), RIM, 0.9)
	c:poly(pool(0.035), DEEP)
	for layer, l in { V(8, 0.68, RIM), V(8, 0.52, BODY), V(5, 0.33, CORE) } do
		local s = l.y
		c:spin(l.x, (layer - 1) * PI / 8, function(k)
			local petal = joined(
				bez({ 0, 0, 0.42 * s, -0.35 * s, 0.3 * s, -0.85 * s, -0.08 * s, -s }),
				bez({ -0.08 * s, -s, -0.1 * s, -0.75 * s, -0.32 * s, -0.4 * s, 0, 0 })
			)
			k:poly(petal, DEEP)
			k:poly(moved(petal, 0.91, V(0, -s / 2, 0)), l.z)
			k:stroke(bez({ 0.02, -0.2 * s, 0.1 * s, -0.55 * s, -0.03 * s, -0.86 * s }), both(24, 0.007, 0.7), DEEP)
		end)
	end
	c:dot(0, 0, 0.09, DEEP)
	c:spin(9, 0, function(k)
		k:dot(0, -0.055, 0.015)
	end)
	local roll = Canvas.dice(24)
	for _ = 1, 30 do
		local p, s = polar(roll(0.62, 0.82), roll(0, TAU)), roll(0.013, 0.042)
		c:dot(p.x, p.y, s, BODY)
		c:dot(p.x, p.y, s * 0.72, RIM)
		c:dot(p.x - s * 0.3, p.y - s * 0.3, s * 0.26)
	end
end

-- Sweeps and hits -----------------------------------------------------------------------------------------------------

-- A sweep round the middle: thin tail on the left, full near its point on the right. between(t) gives the two edges of
-- a layer, 0 on the cutting edge and 1 on the inner one.
local function sweep(
	c: Canvas,
	full: boolean,
	t0: number,
	t1: number,
	tone: number | "cut",
	between: (t: number) -> (number, number)
)
	local half = PI * (if full then 0.985 else 0.62)
	local out, back = {}, {}
	for i = 0, 120 do
		local t = t0 + (t1 - t0) * i / 120
		local w = if full
			then 0.41 * smooth(0, 0.9, t) ^ 1.25 * (1 - smooth(0.74, 1, t)) ^ 0.7
			else 0.55 * t ^ 1.15 * (1 - smooth(0.6, 1, t)) ^ 0.62
		local a, b = between(t)
		local r, turn = 0.955 - 0.05 * (1 - t) ^ 2, (t * 2 - 1) * half - PI / 2
		out[i + 1] = polar(r - a * w, turn)
		back[121 - i] = polar(r - math.max(b, a) * w, turn)
	end
	c:poly(joined(out, back), tone)
end

local function cleanSweep(full: boolean): (Canvas) -> ()
	return function(c)
		sweep(c, full, 0, 1, RIM, function()
			return 0, 1
		end)
		sweep(c, full, 0, 1, BODY, function()
			return 0, 0.86
		end)
		sweep(c, full, 0.18, 0.8, "cut", function(t)
			local k = sin(PI * (t - 0.18) / 0.62) ^ 0.5 * 0.02
			return 0.717 - k, 0.717 + k
		end)
		sweep(c, full, 0.1, 0.8, CORE, function(t)
			local k = sin(PI * (t - 0.1) / 0.7) ^ 0.5 * 0.03
			return 0.59 - k, 0.59 + k
		end)
		sweep(c, full, 0, 1, CORE, function(t)
			return 0.07, 0.42 - 0.12 * t
		end)
	end
end
Marks.slashClean = cleanSweep(false)
Marks.slashFull = cleanSweep(true)

function Marks.slashFlame(c)
	local half = PI * 0.62
	for _, layer in { V(1, RIM, 0), V(0.72, BODY, 0), V(0.42, CORE, 0.03) } do
		local k, roll = layer.x, Canvas.dice(21)
		sweep(c, false, 0, 1, layer.y, function()
			return layer.z, 0.62 * k
		end)
		for i = 0, 15 do -- licks torn inward and back by the sweep
			local t = 0.16 + 0.8 * i / 15
			local w = 0.55 * t ^ 1.15 * (1 - smooth(0.6, 1, t)) ^ 0.62
			local a, r = (t * 2 - 1) * half - PI / 2, 0.955 - 0.05 * (1 - t) ^ 2 - 0.4 * k * w
			local long, deep = roll(0.32, 0.62) * (0.4 + 0.6 * k), w * roll(0.5, 1.15) * k
			c:stroke(
				trace(30, function(s)
					return polar(r - deep * s ^ 0.8 + 0.12 * deep * sin(s * TAU), a - long * s)
				end),
				tail(30, w * 0.24 * k + 0.004, 0.2),
				layer.y
			)
		end
	end
	local roll = Canvas.dice(22)
	for i = 0, 6 do -- sparks left behind
		local p = polar(roll(0.36, 0.6), -PI / 2 - 0.5 + i * 0.24)
		c:at(p.x, p.y, -0.5 + i * 0.24)
			:stroke(bez({ 0.05, 0, 0, -0.012, -0.05, 0.01 }), tail(24, 0.012, 0.3), if i % 2 == 0 then BODY else CORE)
	end
end

function Marks.slashWind(c)
	local roll, half = Canvas.dice(31), PI * 0.62
	for i = 0, 25 do -- separate hairs of a dry brush
		local q = i / 25
		local t0, t1 = roll(0, 0.25) + 0.25 * q, 1 - roll(0, 0.12) - 0.3 * q * roll(0.5, 1)
		local w = 0.55 / 26 * roll(0.35, 0.62) * (1.15 - 0.55 * q)
		c:stroke(
			trace(60, function(s)
				local t = t0 + (t1 - t0) * s
				local wide = 0.52 * t ^ 1.15 * (1 - smooth(0.6, 1, t)) ^ 0.62
				return polar(0.955 - 0.05 * (1 - t) ^ 2 - q * wide, (t * 2 - 1) * half - PI / 2)
			end),
			both(60, w, 0.7),
			if q < 0.35 then CORE elseif i % 3 == 0 then RIM else BODY
		)
	end
end

function Marks.stabStreak(c) -- a thrust pointing right
	local function thrust(x0: number, x1: number, y: number, w: number, tone: number)
		local wide = table.create(60, 0)
		for i = 1, 60 do
			local t = (i - 1) / 59
			wide[i] = w * t ^ 1.6 * (1 - t) ^ 0.85 / 0.193
		end
		c:stroke(
			{ table.unpack(trace(60, function(t)
				return V(x0 + (x1 - x0) * t, y * (1 - 0.35 * t), 0)
			end)) },
			wide,
			tone
		)
	end
	for _, side in
		{
			{ -0.65, 0.55, -0.15, 0.013 },
			{ -0.75, 0.65, 0.14, 0.015 },
			{ -0.35, 0.75, -0.1, 0.009 },
			{ -0.22, 0.72, 0.09, 0.008 },
		}
	do
		thrust(side[1], side[2], side[3], side[4], BODY)
	end
	thrust(-0.96, 0.96, 0, 0.11, RIM)
	thrust(-0.92, 0.95, 0, 0.08, BODY)
	thrust(-0.83, 0.93, 0, 0.04, CORE)
end

function Marks.impactBurst(c)
	local roll = Canvas.dice(4)
	for layer, l in { { 16, RIM, 0.72, 0.05 }, { 8, BODY, 0.96, 0.11 }, { 8, CORE, 0.7, 0.055 } } do
		for i = 0, l[1] - 1 do
			local a = TAU * i / l[1] + (if layer == 1 then 0.2 else 0) + roll(-0.05, 0.05)
			local long = l[3] * (if i % 2 == 0 then 1 else 0.76) * roll(0.9, 1)
			local wide = table.create(24, 0)
			for k = 1, 24 do
				wide[k] = l[4] * (1 - (k - 1) / 23) ^ 1.9
			end
			c:stroke(
				trace(24, function(t)
					return polar(0.03 + (long - 0.03) * t, a)
				end),
				wide,
				l[2]
			)
		end
	end
	c:dot(0, 0, 0.17, BODY)
	c:dot(0, 0, 0.125)
end

function Marks.impactInk(c)
	local roll = Canvas.dice(12)
	for i = 0, 21 do -- torn brush wedges round an empty heart
		local a, bend = TAU * (i + roll(-0.3, 0.3)) / 22, roll(-0.07, 0.07)
		local long = if i % 2 == 1 then roll(0.62, 0.97) else roll(0.42, 0.66)
		local w, wide = roll(0.07, 0.13), table.create(24, 0)
		for k = 1, 24 do
			local t = (k - 1) / 23
			wide[k] = w * (1 - t) ^ 1.8 + 0.012 * sin(PI * t)
		end
		local p, m, q = polar(0.2, a), polar(long * 0.55, a + bend), polar(long, a + bend * 0.4)
		c:stroke(bez({ p.x, p.y, m.x, m.y, q.x, q.y }), wide, if i % 3 == 0 then BODY else CORE)
		if roll(0, 1) < 0.65 then
			local d = polar(math.min(0.95, long + roll(0.04, 0.12)), a + bend * 0.4)
			c:stroke({ d, d * 1.02, d * 1.045 }, { 0.006, roll(0.01, 0.022), 0.003 })
		end
	end
	c:poly(loop(120, function(a)
		return 0.31 + 0.06 * noise(cos(a) * 3 + 9, sin(a) * 3, 3)
	end))
	c:poly(
		loop(120, function(a)
			return 0.17 + 0.07 * noise(cos(a) * 2.6 + 5, sin(a) * 2.6, 8) + 0.03 * cos(9 * a)
		end),
		"cut"
	)
end

function Marks.brush(c) -- one dry stroke, left to right
	local roll = Canvas.dice(3)
	for i = 0, 22 do
		local lane = i / 11 - 1
		local from, to = -0.93 + 0.12 * lane * lane + roll(0, 0.05), 0.95 - roll(0, 0.75) * (0.3 + 0.7 * math.abs(lane))
		c:stroke(
			trace(50, function(t)
				local x = from + (to - from) * t
				return V(x, 0.07 * sin(x * 2.6) + lane * 0.24 * (1 - 0.35 * t), 0)
			end),
			both(50, roll(0.011, 0.02), 0.3),
			if i % 4 == 1 then BODY else CORE
		)
	end
end

-- Small things --------------------------------------------------------------------------------------------------------

function Marks.petal(c)
	Parts.petal(c:at(0, 0.88), 1.76, 0.3, BODY, 0.07)
	Parts.petal(c:at(-0.06, 0.6), 1.2, 0.19, CORE, 0.05)
	c:stroke(bez({ 0, 0.75, 0.08, 0.2, 0.02, -0.4 }), span(0.025, 0.004, 24), RIM)
end

function Marks.leaf(c)
	local k = c:at(0, 0.8, 0.12, 1.62)
	Parts.leaf(k, 1, 0.29, BODY, true, 0.12)
	local mid = bez({ 0, 0, 0.12, -0.5, 0, -1 }, 40)
	local lit = table.clone(mid)
	local function half(i: number): number
		local t = (i - 1) / 39
		return 0.29 * math.max(sin(PI * t ^ 0.75), 0) ^ 0.9 * (1 - 0.25 * t)
	end
	for i = 40, 1, -1 do
		table.insert(lit, mid[i] - V(half(i), 0, 0))
	end
	k:poly(lit)
	for i = 8, 34, 6 do
		for _, s in { -1, 1 } do
			k:stroke({ mid[i], mid[i] + V(s * half(i) * 0.68, -0.07, 0) }, { 0.01, 0.002 }, RIM)
		end
	end
	k:stroke(bez({ -0.01, 0.09, 0.12, -0.5, 0, -0.95 }), span(0.022, 0.004, 24), RIM)
end

function Marks.feather(c)
	local k = c:at(0, 0, 0.5)
	local s = bez({ 0.02, 0.92, -0.16, 0.2, 0.12, -0.92 }, 60)
	for _, side in { -1, 1 } do
		local most = if side < 0 then 0.26 else 0.32
		local e = table.create(60)
		for i, p in s do
			local w = most * math.max(sin(PI * clamp(((i - 1) / 59 - 0.16) / 0.84, 0, 1) ^ 0.8), 0) ^ 0.75
			e[i] = p + V(side * w, 0.16 * w / most, 0)
		end
		local vane = table.clone(s)
		for i = 60, 1, -1 do
			table.insert(vane, e[i])
		end
		k:poly(vane, if side < 0 then BODY else CORE)
		local out = V(side * 0.03, 0, 0)
		for _, j in { 21, 32, 44 } do -- parted barbs
			k:poly({ s[j] + out, e[j] + out, e[j + 3] + out }, "cut")
		end
		for j = 15, 56, 5 do
			k:stroke({ s[j], s[j] + (e[j] - s[j]) * 0.8 }, { 0.011, 0.003 }, if side < 0 then RIM else BODY)
		end
	end
	k:stroke(s, span(0.03, 0.006, 60), RIM)
end

function Marks.shard(c)
	local p = { V(-0.12, -0.94, 0), V(0.33, -0.3, 0), V(0.2, 0.45, 0), V(-0.1, 0.94, 0), V(-0.38, 0.1, 0) }
	local m = V(0, -0.12, 0)
	for i, tone in { BODY, RIM, BODY, RIM, CORE } do
		c:poly({ p[i], p[i % 5 + 1], m }, tone)
	end
	c:stroke(p, 0.024, BODY, true) -- closes the seams between facets
	c:stroke({ m, p[4] }, { 0.02, 0.004 })
	c:stroke({ V(-0.2, -0.05, 0), V(-0.09, -0.6, 0) }, { 0.028, 0.008 })
end

function Marks.star(c)
	for _, s in { V(0.95, RIM, 0), V(0.84, BODY, 0), V(0.55, CORE, -0.03) } do
		c:at(s.z, 0.05):poly(
			loop(200, function(a)
				local m = math.abs(((a + PI / 2) * 5 / TAU + 0.5) % 1 - 0.5) * 2
				return s.x * (0.42 + 0.58 * (1 - m) ^ 1.35)
			end),
			s.y
		)
	end
end

function Marks.bubble(c)
	c:dot(0, 0, 0.84, BODY, 0.16)
	c:ring(0.84, 0.05, BODY)
	c:stroke(arc(0.66, PI * 0.98, PI * 1.5, 40), both(40, 0.075, 0.5))
	c:stroke(arc(0.68, 0.2, 0.95, 30), both(30, 0.04, 0.5), BODY)
	c:dot(-0.3, 0.42, 0.055)
end

function Marks.note(c) -- our own sign for sound: a small bell shape with one long curling wave leaving it
	c:stroke(bez({ -0.62, 0.42, -0.6, -0.3, -0.3, -0.72 }, 28), tail(28, 0.12, 0.2))
	c:poly(arc(0.24, 0, TAU, 48, -0.46, 0.5))
	c:poly(arc(0.09, 0, TAU, 24, -0.52, 0.44), RIM)
	c:stroke(bez({ -0.3, -0.72, 0.1, -0.95, 0.3, -0.2, 0.62, -0.42 }, 40), tail(40, 0.12, 0.3))
	c:stroke(bez({ 0.0, 0.1, 0.28, -0.12, 0.42, 0.42, 0.78, 0.12 }, 36), both(36, 0.06, 0.5), BODY)
end

-- Light and rings: soft falls of light made of many faint discs, and rings that thin out along their way.

function Marks.glow(c)
	for i = 1, 26 do
		c:dot(0, 0, 0.94 * (1 - (i - 1) / 26) ^ 1.15, CORE, 0.035 + 0.004 * i)
	end
end

function Marks.moon(c)
	c:dot(0, 0, 0.8, BODY)
	c:dot(-0.08, 0.08, 0.7, CORE, 0.5)
	for _, spot in { V(-0.3, -0.2, 0.17), V(0.28, 0.22, 0.12), V(0.05, -0.45, 0.09), V(0.42, -0.2, 0.07) } do
		c:dot(spot.x, spot.y, spot.z, RIM, 0.45)
	end
end

-- A closed ring whose line swells and thins, so that it never looks like a machine drew it.
local function swell(c: Canvas, radius: number, w: number, waves: number, turn: number, tone: number?)
	local line = arc(radius, 0, TAU, 181)
	local widths = table.create(#line)
	for i = 1, #line do
		widths[i] = w * (0.65 + 0.35 * sin(TAU * waves * (i - 1) / 180 + turn))
	end
	c:stroke(line, widths, tone)
end

function Marks.ringThin(c)
	swell(c, 0.86, 0.035, 2, 0.6)
end

function Marks.ringDouble(c)
	swell(c, 0.88, 0.032, 2, 0.6)
	swell(c, 0.72, 0.02, 3, 2.2, BODY)
end

function Marks.ringSoft(c)
	for i = 1, 12 do
		local half = 0.17 * (1 - (i - 1) / 12)
		c:poly(joined(arc(0.72 + half, 0, TAU, 121), arc(0.72 - half, TAU, 0, 121)), CORE, 0.09)
	end
end

function Marks.ringBroken(c)
	local roll = Canvas.dice(37)
	for i = 0, 4 do
		local a = TAU * i / 5 + roll(-0.1, 0.1)
		c:stroke(arc(0.86, a, a + roll(0.75, 1.05), 40), both(40, 0.055, 0.5))
	end
	for i = 0, 3 do
		local a = TAU * i / 4 + roll(0, 0.6)
		c:stroke(arc(0.7, a, a + roll(0.4, 0.8), 30), both(30, 0.024, 0.5), BODY)
	end
end

function Marks.glint(c)
	c:glint(0, 0, 0.94, 4, 0.08)
	c:glint(0, 0, 0.5, 4, 0.1, BODY, PI / 4)
end

function Marks.eye(c)
	local top, low =
		bez({ -0.88, 0, -0.35, -0.62, 0.35, -0.62, 0.88, 0 }, 40),
		bez({ 0.88, 0, 0.35, 0.55, -0.35, 0.55, -0.88, 0 }, 40)
	c:stroke(top, both(40, 0.1, 0.5))
	c:stroke(low, both(40, 0.05, 0.5))
	c:ring(0.27, 0.06, BODY)
	c:shape({ 0, -0.24, 0.07, 0, 0, 0.24, -0.07, 0 })
end

function Marks.speedLines(c)
	local roll = Canvas.dice(58)
	for i = 1, 26 do
		local a = TAU * i / 26 + roll(-0.09, 0.09)
		c:stroke({ polar(roll(0.42, 0.62), a), polar(0.78, a), polar(0.96, a) }, { 0, roll(0.018, 0.04), 0 })
	end
end

function Marks.page(c)
	local k = c:at(0, 0, 0.16)
	local sheet = joined(
		bez({ -0.6, -0.8, -0.2, -0.95, 0.2, -0.65, 0.62, -0.82 }),
		bez({ 0.62, -0.82, 0.52, -0.3, 0.72, 0.3, 0.6, 0.8 }),
		bez({ 0.6, 0.8, 0.2, 0.62, -0.2, 0.95, -0.62, 0.8 }),
		bez({ -0.62, 0.8, -0.5, 0.3, -0.7, -0.3, -0.6, -0.8 })
	)
	k:poly(sheet, RIM)
	k:at(-0.02, -0.02):poly(moved(sheet, 0.95), CORE)
	local roll = Canvas.dice(8)
	for i = 0, 5 do -- lines of brush writing
		local x = 0.4 - i * 0.16
		local y = -0.55
		while y < 0.5 do
			local long = roll(0.08, 0.2)
			k:stroke(
				bez({ x, y, x + roll(-0.05, 0.05), y + long / 2, x + roll(-0.03, 0.03), y + long }, 12),
				tail(12, 0.028, 0.3),
				DEEP
			)
			y += long + 0.06
		end
	end
	k:poly({ V(0.6, 0.8, 0), V(0.36, 0.72, 0), V(0.62, 0.5, 0) }, BODY)
end

function Marks.cloud(c) -- a puff in curls
	local lumps =
		{ V(-0.55, 0.18, 0.3), V(-0.2, -0.12, 0.4), V(0.25, -0.02, 0.36), V(0.58, 0.22, 0.26), V(0, 0.25, 0.36) }
	for _, l in lumps do
		c:dot(l.x, l.y, l.z, RIM)
	end
	for _, l in lumps do
		c:dot(l.x + 0.02, l.y - 0.03, l.z * 0.9, BODY)
	end
	for _, l in lumps do
		c:stroke(arc(l.z * 0.66, -PI * 0.75, PI * 0.05, 30, l.x + 0.02, l.y - 0.03), both(30, l.z * 0.16, 0.6))
	end
end

function Marks.drop(c)
	local right = joined(bez({ 0, -0.93, 0.1, -0.45, 0.56, -0.05, 0.54, 0.38 }, 40), arc(0.54, 0, PI / 2, 24, 0, 0.38))
	for i = #right, 1, -1 do
		table.insert(right, V(-right[i].x, right[i].y, 0))
	end
	c:poly(right, RIM)
	c:at(-0.04, 0.02):poly(moved(right, 0.86), BODY)
	c:stroke(arc(0.33, PI * 0.72, PI * 1.25, 30, 0, 0.36), both(30, 0.075, 0.6))
	c:dot(0.2, 0.55, 0.075)
end

function Marks.snow(c)
	c:spin(6, 0, function(k)
		k:stroke({ V(0, 0, 0), V(0, -0.93, 0) }, { 0.055, 0.04 })
		for _, y in { 0.38, 0.64 } do
			local long = 0.33 - 0.19 * y
			for _, s in { -1, 1 } do
				k:stroke({ V(0, -y, 0), V(s * long * 0.87, -y - long / 2, 0) }, { 0.042, 0.028 })
			end
		end
	end)
	c:stroke(Parts.corners(6, 0.25), 0.036, nil, true)
end

function Marks.butterfly(c)
	for _, s in { -1, 1 } do
		local k = c:at(0, 0, 0, s, 1)
		local up = joined(
			bez({ 0.05, -0.05, 0.2, -0.75, 0.75, -0.98, 0.93, -0.72 }),
			bez({ 0.93, -0.72, 1, -0.3, 0.5, 0.06, 0.05, 0.05 })
		)
		local low = joined(
			bez({ 0.05, 0.02, 0.5, 0.06, 0.82, 0.3, 0.62, 0.58 }),
			bez({ 0.62, 0.58, 0.56, 0.75, 0.5, 0.95, 0.4, 0.9 }),
			bez({ 0.4, 0.9, 0.36, 0.66, 0.1, 0.42, 0.05, 0.05 })
		)
		for i, wing in { up, low } do
			local m = if i == 1 then V(0.42, -0.42, 0) else V(0.36, 0.36, 0)
			k:poly(wing, RIM)
			k:poly(moved(wing, 0.8, m), BODY)
			k:at(-0.05, 0):poly(moved(wing, 0.48, m))
		end
		for _, q in { V(0.8, -0.72, 0), V(0.84, -0.52, 0), V(0.7, -0.34, 0) } do
			k:dot(q.x, q.y, 0.035)
		end
		k:stroke(bez({ 0.02, -0.3, 0.08, -0.6, 0.24, -0.72 }), 0.016, BODY)
	end
	c:stroke(bez({ 0, -0.36, 0, 0, 0, 0.5 }), both(24, 0.075, 0.6))
end

return Marks
