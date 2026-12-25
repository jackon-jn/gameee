--!strict
-- Bodies of summons and great apparitions, seen from the side with the head to the right, or from the front.
local Canvas = require(script.Parent.Canvas)
local Parts = require(script.Parent.Parts)

type Canvas = Canvas.Canvas
type Points = Canvas.Points
type Tone = number | "cut"

local PI, TAU = math.pi, math.pi * 2
local CORE, BODY, RIM, DEEP = Canvas.CORE, Canvas.BODY, Canvas.RIM, Canvas.DEEP
local V, polar, bez, arc = vector.create, Canvas.polar, Canvas.bez, Canvas.arc
local tail, both, span, through = Canvas.tail, Canvas.both, Canvas.span, Canvas.through

local Figures = {} :: { [string]: (Canvas) -> () }

-- A smooth limb through x, y, half width, x, y, half width, ...
local function limb(c: Canvas, p: { number }, tone: Tone?)
	local line, wide: { number } = {}, {}
	for i = 1, #p, 3 do
		table.insert(line, p[i])
		table.insert(line, p[i + 1])
	end
	local pts = through(line)
	for i = 1, #pts do
		local at = (i - 1) / 8
		local k = math.min(math.floor(at), #p // 3 - 2)
		local t = at - k
		t = t * t * (3 - 2 * t)
		wide[i] = p[k * 3 + 3] + (p[k * 3 + 6] - p[k * 3 + 3]) * t
	end
	c:stroke(pts, wide, tone or BODY)
end

-- A lock of hair, a claw or a flame: thick at x0, y0 and pointed at the end of the curve.
local function lock(c: Canvas, p: { number }, w: number, tone: Tone?)
	c:stroke(bez(p), tail(24, w, 0.22), tone or BODY)
end

local function eye(c: Canvas, x: number, y: number, size: number, turn: number?)
	local k = c:at(x, y, turn or -0.2, size)
	k:stroke(bez({ -1, 0.1, 0, -0.75, 1, 0 }), both(24, 0.55, 0.7), DEEP)
	k:stroke(bez({ -0.6, 0.15, 0.1, -0.35, 0.75, 0.1 }), both(24, 0.36, 0.7), CORE)
end

-- Four-legged walkers. `leg` is their thickness, `deep` the depth of the chest, `hoof` a split foot.
local function legs(c: Canvas, tone: number, shift: number, leg: number, hoof: boolean)
	local s = shift
	local foot = if hoof then 0.035 else 0.055
	limb(
		c,
		{ 0.3 + s, 0.08, 0.13, 0.36 + s, 0.32, leg * 1.25, 0.32 + s, 0.55, leg * 0.8, 0.34 + s, 0.82, leg * 0.75 },
		tone
	)
	limb(c, { 0.33 + s, 0.83, foot, 0.42 + s, 0.86, foot * 0.8 }, tone)
	limb(
		c,
		{ -0.45 + s, 0.08, 0.17, -0.38 + s, 0.32, leg * 1.7, -0.55 + s, 0.56, leg * 0.85, -0.47 + s, 0.82, leg * 0.75 },
		tone
	)
	limb(c, { -0.48 + s, 0.83, foot, -0.38 + s, 0.86, foot * 0.8 }, tone)
end

local function walker(c: Canvas, leg: number, deep: number, hoof: boolean)
	legs(c, RIM, 0.1, leg * 0.92, hoof)
	limb(c, { -0.5, 0, 0.16, -0.22, 0.02, deep * 0.78, 0.1, 0.02, deep, 0.34, -0.02, deep * 0.92 })
	legs(c, BODY, -0.06, leg, hoof)
end

-- Shoulder and haunch, drawn over the lit body.
local function joints(c: Canvas)
	c:stroke(bez({ 0.12, -0.12, 0.1, 0.14, 0.26, 0.3 }), both(24, 0.012), RIM)
	c:stroke(bez({ -0.3, -0.06, -0.22, 0.12, -0.34, 0.3 }), both(24, 0.012), RIM)
end

-- A long-muzzled head, nose to the right: wolf, hound and fox.
local function muzzle(c: Canvas, x: number, y: number, size: number, ear: number, turn: number?)
	local k = c:at(x, y, turn or 0, size)
	lock(k, { -0.02, -0.16, 0.02, -0.4, -0.16 * ear, -0.4 - 0.22 * ear }, 0.12, RIM)
	lock(k, { -0.2, -0.1, -0.2, -0.36, -0.34 * ear, -0.36 - 0.24 * ear }, 0.15)
	k:shape({
		-0.42,
		0.1,
		-0.32,
		-0.22,
		0,
		-0.25,
		0.2,
		-0.1,
		0.56,
		-0.02,
		0.6,
		0.08,
		0.3,
		0.12,
		0.3,
		0.12,
		0.44,
		0.2,
		0.36,
		0.26,
		0.06,
		0.26,
		-0.2,
		0.38,
	}, BODY)
	return k
end

local function muzzleFace(k: Canvas)
	k:stroke(bez({ 0.12, 0.13, 0.3, 0.17, 0.52, 0.1 }), both(24, 0.02), DEEP)
	k:dot(0.56, 0, 0.045, DEEP)
	eye(k, 0.1, -0.06, 0.1, 0.25)
end

function Figures.figureHound(c)
	lock(c, { -0.55, -0.02, -0.86, -0.1, -0.82, -0.42, -0.66, -0.56 }, 0.05)
	walker(c, 0.055, 0.2, false)
	limb(c, { 0.32, -0.04, 0.18, 0.44, -0.24, 0.12, 0.54, -0.4, 0.11 })
	local k = c:at(0.62, -0.46, 0.08, 0.6)
	k:shape(
		{ -0.42, 0.1, -0.32, -0.24, 0, -0.27, 0.18, -0.12, 0.5, -0.08, 0.58, 0.06, 0.5, 0.18, 0.1, 0.24, -0.2, 0.36 },
		BODY
	)
	c:light(0.02, 0.05)
	joints(c)
	lock(k, { -0.14, -0.2, -0.42, -0.1, -0.34, 0.3, -0.2, 0.46 }, 0.14, RIM) -- a hanging ear
	k:stroke(bez({ 0.12, 0.1, 0.3, 0.17, 0.5, 0.12 }), both(24, 0.02), DEEP)
	k:dot(0.54, -0.03, 0.05, DEEP)
	eye(k, 0.12, -0.08, 0.1, 0.2)
	c:stroke(bez({ 0.33, -0.2, 0.44, -0.08, 0.6, -0.16 }), 0.025, DEEP)
	c:dot(0.49, -0.09, 0.045)
end

function Figures.figureWolf(c)
	for i = 0, 4 do -- a brush of a tail
		lock(c, { -0.5, -0.02, -0.72, -0.06 + i * 0.02, -0.8, 0.16 + i * 0.05, -0.94 + i * 0.07, 0.2 + i * 0.08 }, 0.09)
	end
	walker(c, 0.062, 0.21, false)
	limb(c, { 0.3, -0.04, 0.2, 0.44, -0.24, 0.17, 0.54, -0.4, 0.13 })
	for i = 0, 6 do -- hackles
		local t = i / 6
		lock(
			c,
			{ 0.46 - 0.5 * t, -0.46 + 0.36 * t, 0.36 - 0.5 * t, -0.56 + 0.36 * t, 0.22 - 0.52 * t, -0.56 + 0.4 * t },
			0.06
		)
		lock(
			c,
			{ 0.54 - 0.16 * t, -0.24 + 0.3 * t, 0.56 - 0.18 * t, -0.08 + 0.26 * t, 0.46 - 0.18 * t, 0.02 + 0.28 * t },
			0.05
		)
	end
	local k = muzzle(c, 0.62, -0.46, 0.62, 1)
	c:light(0.02, 0.05)
	joints(c)
	muzzleFace(k)
end

function Figures.figureFox(c)
	limb(c, { -0.48, 0.02, 0.05, -0.7, -0.12, 0.13, -0.82, -0.38, 0.15, -0.68, -0.62, 0.08, -0.56, -0.7, 0 })
	walker(c, 0.042, 0.16, false)
	limb(c, { 0.32, -0.04, 0.15, 0.44, -0.22, 0.12, 0.52, -0.34, 0.1 })
	local k = muzzle(c, 0.6, -0.4, 0.56, 1.35)
	c:light(0.02, 0.05)
	joints(c)
	lock(c, { -0.56, -0.7, -0.68, -0.64, -0.8, -0.5, -0.78, -0.36 }, 0.07, CORE)
	muzzleFace(k)
end

-- Cats: round head with a short muzzle.
local function cat(c: Canvas, x: number, y: number, size: number, ears: number): Canvas
	local k = c:at(x, y, 0, size)
	for _, s in { 1, -1 } do
		k:shape({
			0.06 + s * 0.2,
			-0.22,
			0.02 + s * 0.24,
			-0.34 - ears,
			0.02 + s * 0.24,
			-0.34 - ears,
			-0.12 + s * 0.2,
			-0.24,
			0,
			0,
		}, if s > 0 then RIM else BODY)
	end
	k:shape({ -0.36, 0, -0.26, -0.3, 0.06, -0.36, 0.3, -0.18, 0.46, 0, 0.44, 0.14, 0.24, 0.26, -0.12, 0.32 }, BODY)
	return k
end

local function catFace(k: Canvas)
	eye(k, 0.14, -0.08, 0.12, 0.25)
	k:dot(0.43, 0.01, 0.045, DEEP)
	k:stroke(bez({ 0.42, 0.05, 0.38, 0.16, 0.2, 0.14 }), both(24, 0.018), DEEP)
	for i = -1, 1 do
		k:stroke(
			bez({ 0.28, 0.07 + i * 0.03, 0.4, 0.06 + i * 0.07, 0.54, 0.12 + i * 0.12 }),
			tail(24, 0.012, 0.2),
			CORE
		)
	end
end

function Figures.figureCat(c)
	limb(c, { -0.5, 0, 0.05, -0.74, -0.06, 0.045, -0.84, -0.36, 0.045, -0.72, -0.62, 0.05, -0.56, -0.62, 0.03 })
	walker(c, 0.05, 0.16, false)
	limb(c, { 0.32, -0.04, 0.15, 0.46, -0.2, 0.12, 0.54, -0.3, 0.12 })
	local k = cat(c, 0.6, -0.4, 0.62, 0.22)
	c:light(0.02, 0.05)
	joints(c)
	catFace(k)
end

function Figures.figureTiger(c)
	limb(c, { -0.5, -0.02, 0.06, -0.76, 0.02, 0.055, -0.88, -0.2, 0.05, -0.8, -0.44, 0.055, -0.66, -0.46, 0.03 })
	walker(c, 0.085, 0.23, false)
	limb(c, { 0.32, -0.06, 0.21, 0.46, -0.18, 0.18, 0.54, -0.26, 0.17 })
	local k = cat(c, 0.56, -0.32, 0.74, 0.06)
	for i = 0, 3 do -- ruff
		lock(
			k,
			{ -0.1 - i * 0.07, 0.12 - i * 0.06, -0.12 - i * 0.1, 0.36 - i * 0.05, -0.26 - i * 0.09, 0.5 - i * 0.1 },
			0.09
		)
	end
	c:light(0.02, 0.05)
	for i = 0, 5 do -- stripes that hug the back
		local x = -0.5 + i * 0.16
		lock(c, { x, -0.18 - 0.012 * i, x + 0.07, -0.05, x - 0.02, 0.14 }, 0.032, DEEP)
	end
	for _, p in { V(-0.42, 0.34, 0), V(-0.5, 0.48, 0), V(0.3, 0.3, 0), V(0.28, 0.44, 0) } do
		c:stroke(bez({ p.x - 0.08, p.y - 0.03, p.x, p.y + 0.02, p.x + 0.09, p.y - 0.01 }), both(24, 0.018), DEEP)
	end
	for i = 0, 2 do
		k:stroke(
			bez({ -0.2 + i * 0.1, -0.3 - i * 0.02, -0.12 + i * 0.09, -0.22, -0.14 + i * 0.1, -0.14 }),
			both(24, 0.022),
			DEEP
		)
	end
	catFace(k)
end

function Figures.figureLion(c)
	limb(c, { -0.5, -0.02, 0.05, -0.76, 0.06, 0.04, -0.9, -0.16, 0.035, -0.84, -0.4, 0.03 })
	for i = -1, 1 do
		lock(c, { -0.84, -0.36, -0.88 + i * 0.05, -0.5, -0.8 + i * 0.12, -0.64 }, 0.05)
	end
	walker(c, 0.08, 0.22, false)
	for ring = 0, 1 do -- the mane, two rows of flames
		for i = 0, 12 do
			local a = 0.55 + i * 0.36
			local p, q = polar(0.17 - ring * 0.05, a), polar(0.46 - ring * 0.1, a + 0.35)
			local m = polar(0.36, a - 0.02)
			lock(c:at(0.5, -0.28), { p.x, p.y, m.x, m.y, q.x, q.y }, 0.1, if ring == 0 then RIM else BODY)
		end
	end
	c:dot(0.5, -0.28, 0.24, BODY)
	c:light(0.018, 0.04)
	joints(c)
	local k = cat(c, 0.62, -0.32, 0.6, 0.02)
	k:stroke(bez({ -0.34, 0.1, -0.36, -0.3, 0, -0.38 }), both(24, 0.02), DEEP)
	catFace(k)
end

function Figures.figureDeer(c)
	for _, s in { 1, -1 } do -- antlers
		local k = c:at(0.5 + s * 0.02, -0.62, if s > 0 then 0.25 else -0.12)
		local tone = if s > 0 then RIM else CORE
		k:stroke(bez({ 0, 0.05, -0.22, -0.1, -0.1, -0.34 }), span(0.026, 0.006, 24), tone)
		k:stroke(bez({ -0.09, -0.06, 0.02, -0.12, 0.06, -0.26 }), span(0.018, 0.004, 24), tone)
		k:stroke(bez({ -0.13, -0.14, -0.26, -0.18, -0.3, -0.32 }), span(0.018, 0.004, 24), tone)
	end
	lock(c, { -0.56, -0.06, -0.72, -0.12, -0.74, 0.04 }, 0.06)
	walker(c, 0.034, 0.17, true)
	limb(c, { 0.3, -0.04, 0.16, 0.42, -0.26, 0.1, 0.48, -0.5, 0.075 })
	for i = 0, 3 do
		lock(
			c,
			{ 0.46 - i * 0.02, -0.3 + i * 0.08, 0.54 - i * 0.02, -0.16 + i * 0.08, 0.46 - i * 0.03, -0.06 + i * 0.09 },
			0.05
		)
	end
	lock(c, { 0.44, -0.55, 0.32, -0.6, 0.24, -0.52 }, 0.045)
	c:shape({ 0.4, -0.5, 0.46, -0.62, 0.58, -0.62, 0.72, -0.5, 0.8, -0.44, 0.78, -0.38, 0.62, -0.4, 0.48, -0.38 }, BODY)
	c:light(0.018, 0.04)
	joints(c)
	eye(c, 0.58, -0.54, 0.045, 0.4)
	c:dot(0.78, -0.43, 0.02, DEEP)
	for i, p in { V(-0.3, -0.06, 0), V(-0.18, -0.1, 0), V(-0.08, -0.03, 0), V(-0.22, 0.02, 0), V(0.02, -0.1, 0) } do
		c:dot(p.x, p.y, 0.018 + 0.003 * (i % 2), CORE)
	end
end

function Figures.figureHorse(c)
	for i = 0, 5 do
		lock(c, {
			-0.54,
			-0.08,
			-0.8 - i * 0.02,
			-0.2 + i * 0.05,
			-0.74 - i * 0.03,
			0.1 + i * 0.07,
			-0.96 + i * 0.06,
			0.2 + i * 0.08,
		}, 0.055)
	end
	walker(c, 0.046, 0.2, true)
	limb(c, { 0.28, -0.04, 0.2, 0.42, -0.3, 0.13, 0.5, -0.55, 0.09 })
	lock(c, { 0.48, -0.62, 0.46, -0.74, 0.52, -0.82 }, 0.04)
	c:shape({
		0.4,
		-0.52,
		0.46,
		-0.7,
		0.58,
		-0.68,
		0.7,
		-0.5,
		0.84,
		-0.36,
		0.84,
		-0.26,
		0.74,
		-0.26,
		0.6,
		-0.36,
		0.48,
		-0.36,
	}, BODY)
	for i = 0, 8 do -- mane like a breaking wave
		local t = i / 8
		local x, y = 0.52 - 0.34 * t, -0.72 + 0.56 * t
		lock(c, { x, y, x - 0.16, y - 0.12, x - 0.26, y + 0.02, x - 0.34, y + 0.02 + 0.05 * (i % 2) }, 0.062)
	end
	c:light(0.018, 0.04)
	joints(c)
	eye(c, 0.6, -0.55, 0.045, 0.6)
	c:dot(0.79, -0.31, 0.018, DEEP)
	for i = 0, 5 do
		local t = i / 5
		lock(
			c,
			{ 0.46 - 0.24 * t, -0.62 + 0.42 * t, 0.36 - 0.24 * t, -0.68 + 0.42 * t, 0.24 - 0.22 * t, -0.58 + 0.42 * t },
			0.016,
			CORE
		)
	end
end

function Figures.figureOx(c)
	limb(c, { -0.56, -0.06, 0.035, -0.7, 0.1, 0.025, -0.68, 0.34, 0.022 })
	lock(c, { -0.68, 0.3, -0.76, 0.42, -0.66, 0.56 }, 0.05)
	walker(c, 0.075, 0.27, true)
	c:shape({ -0.56, -0.12, -0.2, -0.24, 0.16, -0.42, 0.42, -0.36, 0.56, -0.12, 0.4, 0.2, -0.3, 0.2 }, BODY)
	c:shape({ 0.44, -0.24, 0.6, -0.34, 0.74, -0.22, 0.82, 0, 0.86, 0.12, 0.74, 0.18, 0.6, 0.1, 0.46, 0.06 }, BODY)
	lock(c, { 0.54, -0.24, 0.4, -0.3, 0.34, -0.2 }, 0.05)
	c:light(0.02, 0.05)
	joints(c)
	limb(c, { 0.56, -0.28, 0.05, 0.52, -0.5, 0.045, 0.68, -0.64, 0.022, 0.82, -0.62, 0 }, CORE)
	limb(c, { 0.68, -0.28, 0.035, 0.76, -0.42, 0.03, 0.9, -0.46, 0 }, RIM)
	eye(c, 0.68, -0.1, 0.05, 0.4)
	c:ring(0.045, 0.012, CORE, 0.84, 0.16)
	c:dot(0.8, 0.08, 0.02, DEEP)
	for _, x in { 0.02, 0.14, 0.26 } do -- plates of iron on the shoulder
		c:stroke(bez({ x - 0.12, -0.32, x, -0.12, x - 0.06, 0.12 }), both(24, 0.014), RIM)
		c:dot(x - 0.02, -0.26, 0.016, CORE)
	end
end

function Figures.figureHare(c) -- in the middle of a leap
	for i, tone in { RIM, BODY } do
		local s = (i - 1) * 0.08
		limb(c, { 0.34 - s, 0, 0.09, 0.56 - s, 0.14, 0.04, 0.82 - s, 0.12, 0.032, 0.9 - s, 0.16, 0.025 }, tone)
		limb(
			c,
			{ -0.36 - s, 0.02, 0.17, -0.56 - s, 0.22, 0.08, -0.74 - s, 0.24, 0.04, -0.9 - s * 0.5, 0.44, 0.035 },
			tone
		)
	end
	c:dot(-0.58, -0.08, 0.085, CORE)
	limb(c, { -0.4, 0, 0.18, -0.1, -0.1, 0.19, 0.2, -0.06, 0.17, 0.4, -0.16, 0.11 })
	lock(c, { 0.46, -0.3, 0.3, -0.5, 0.16, -0.66, -0.02, -0.66 }, 0.055, RIM)
	lock(c, { 0.5, -0.3, 0.42, -0.56, 0.26, -0.76, 0.1, -0.8 }, 0.062)
	c:shape({ 0.34, -0.2, 0.42, -0.34, 0.58, -0.34, 0.7, -0.22, 0.7, -0.14, 0.56, -0.06, 0.4, -0.06 }, BODY)
	c:light(0.02, 0.05)
	c:stroke(bez({ -0.26, -0.1, -0.16, 0.06, -0.32, 0.16 }), both(24, 0.013), RIM)
	eye(c, 0.56, -0.23, 0.045, 0.2)
	c:dot(0.7, -0.18, 0.018, DEEP)
end

function Figures.figureWeasel(c) -- a long body thrown like a sickle
	limb(c, { -0.62, 0.32, 0.09, -0.86, 0.1, 0.08, -0.84, -0.24, 0.07, -0.66, -0.46, 0 })
	limb(c, { -0.36, 0.36, 0.06, -0.26, 0.56, 0.035, -0.12, 0.62, 0.03 }, RIM)
	limb(c, { 0.36, -0.12, 0.05, 0.52, 0.06, 0.03, 0.68, 0.06, 0.025 }, RIM)
	limb(c, { -0.6, 0.34, 0.1, -0.34, 0.3, 0.12, 0, 0.02, 0.11, 0.26, -0.26, 0.11, 0.52, -0.4, 0.09 })
	limb(c, { -0.5, 0.34, 0.08, -0.46, 0.58, 0.035, -0.32, 0.66, 0.03 })
	limb(c, { 0.24, -0.16, 0.06, 0.34, 0.06, 0.032, 0.48, 0.14, 0.025 })
	c:dot(0.5, -0.52, 0.05, BODY)
	c:shape({ 0.42, -0.42, 0.52, -0.54, 0.66, -0.5, 0.82, -0.4, 0.8, -0.34, 0.62, -0.3, 0.48, -0.3 }, BODY)
	c:light(0.018, 0.045)
	for _, p in { V(0.48, 0.14, 0), V(0.68, 0.06, 0), V(-0.32, 0.66, 0) } do -- sickle claws
		c:stroke(
			bez({ p.x - 0.03, p.y - 0.02, p.x + 0.26, p.y - 0.1, p.x + 0.26, p.y + 0.2 }),
			tail(24, 0.036, 0.4),
			CORE
		)
	end
	eye(c, 0.63, -0.43, 0.045, 0.3)
	c:dot(0.8, -0.38, 0.02, DEEP)
end

-- A spread wing from the shoulder: feathers in two rows. `lift` turns it.
local function wing(c: Canvas, x: number, y: number, size: number, lift: number, tone: number)
	local k = c:at(x, y, lift, size)
	for i = 8, 0, -1 do
		local t = i / 8
		local a = -2.75 + t * 1.75
		local root, tip = polar(0.42 * (1 - t * 0.6), -1.75), polar(1.05 - 0.45 * t, a - 0.25)
		k:stroke(
			bez({ root.x * t, root.y * t, root.x + tip.x * 0.4, root.y * 0.4 + tip.y * 0.5, tip.x, tip.y }),
			tail(24, 0.1, 0.6),
			tone
		)
	end
	limb(k, { 0, 0, 0.12, -0.1, -0.3, 0.1, -0.34, -0.52, 0.06, -0.62, -0.62, 0.02 }, tone)
end

local function wingLines(c: Canvas, x: number, y: number, size: number, lift: number)
	local k = c:at(x, y, lift, size)
	for i = 1, 7 do
		local a = -2.75 + i / 8 * 1.75
		local p, q = polar(0.42, a - 0.1), polar(0.8 - 0.04 * i, a - 0.2)
		k:stroke({ p, (p + q) / 2, q }, { 0.004, 0.014, 0 }, RIM)
	end
end

function Figures.figureCrow(c) -- the crow of the sun has three legs
	for i = -1, 1 do
		limb(c, { -0.06 + i * 0.1, 0.24, 0.035, -0.1 + i * 0.14, 0.46, 0.02, -0.02 + i * 0.18, 0.62, 0.016 }, RIM)
		for t = -1, 1 do
			local x = -0.02 + i * 0.18
			c:stroke(bez({ x, 0.6, x + 0.05 + t * 0.03, 0.66, x + 0.06 + t * 0.07, 0.74 }), tail(24, 0.016, 0.3), RIM)
		end
	end
	for i = 0, 4 do
		lock(c, { -0.3, 0.12, -0.56, 0.2 + i * 0.03, -0.86 + i * 0.05, 0.24 + i * 0.1 }, 0.06)
	end
	wing(c, 0.12, -0.02, 0.78, 0.55, RIM)
	limb(c, { -0.38, 0.12, 0.08, -0.12, 0.1, 0.18, 0.16, 0, 0.17, 0.36, -0.16, 0.12, 0.46, -0.24, 0.12 })
	lock(c, { 0.5, -0.32, 0.68, -0.34, 0.8, -0.16 }, 0.065)
	wing(c, 0, 0.02, 0.86, 0.05, BODY)
	c:light(0.018, 0.045)
	wingLines(c, 0, 0.02, 0.86, 0.05)
	eye(c, 0.5, -0.27, 0.045, 0.1)
	c:stroke(bez({ 0.56, -0.23, 0.66, -0.25, 0.78, -0.18 }), both(24, 0.01), DEEP)
end

function Figures.figureCrane(c) -- folded paper: flat planes, one soft edge each
	local function fold(p: { number }, tone: number)
		local pts = {}
		for i = 1, #p, 2 do
			table.insert(pts, V(p[i], p[i + 1], 0))
		end
		c:poly(pts, tone)
		c:stroke(pts, 0.008, CORE, true)
	end
	fold({ 0, 0.22, 0.34, -0.72, 0.42, -0.06, 0.2, 0.24 }, RIM)
	fold({ -0.18, 0.16, -0.86, -0.26, -0.3, 0.36 }, RIM)
	fold({ 0.16, 0.18, 0.62, -0.36, 0.3, 0.36 }, BODY)
	fold({ 0.62, -0.36, 0.9, -0.2, 0.56, -0.26 }, CORE)
	fold({ -0.3, 0.34, 0, 0.02, 0.32, 0.34, 0, 0.52 }, BODY)
	fold({ -0.2, 0.22, -0.4, -0.84, 0.02, -0.3, 0.22, 0.24 }, BODY)
	fold({ -0.4, -0.84, 0.02, -0.3, 0.02, 0.24 }, CORE)
	c:stroke({ V(0, 0.52, 0), V(0.02, 0.24, 0) }, { 0.004, 0.012 }, RIM)
end

function Figures.figureGoose(c)
	for i = 0, 3 do
		lock(c, { -0.4, 0.14, -0.66, 0.06 + i * 0.05, -0.84 + i * 0.04, 0 + i * 0.1 }, 0.07)
	end
	wing(c, 0.1, 0.02, 0.74, 0.62, RIM)
	limb(c, {
		-0.44,
		0.14,
		0.09,
		-0.14,
		0.18,
		0.2,
		0.14,
		0.12,
		0.17,
		0.34,
		-0.06,
		0.08,
		0.56,
		-0.26,
		0.055,
		0.68,
		-0.32,
		0.07,
	})
	c:shape({ 0.72, -0.38, 0.86, -0.32, 0.94, -0.25, 0.84, -0.24, 0.72, -0.26 }, RIM)
	wing(c, -0.04, 0.06, 0.84, 0.12, BODY)
	c:light(0.018, 0.045)
	wingLines(c, -0.04, 0.06, 0.84, 0.12)
	c:dot(0.68, -0.35, 0.026, DEEP)
	for _, x in { -0.3, -0.42 } do
		limb(c, { x, 0.3, 0.02, x - 0.16, 0.36, 0.018, x - 0.28, 0.34, 0.035 }, RIM)
	end
end

function Figures.figureOwl(c) -- from the front, on open wings
	for _, s in { -1, 1 } do
		local k = c:at(0, 0, 0, s, 1)
		wing(k, -0.14, 0.02, 0.86, -0.12, BODY)
	end
	for i = -2, 2 do
		lock(c, { i * 0.05, 0.4, i * 0.08, 0.6, i * 0.13, 0.78 - 0.03 * math.abs(i) }, 0.06, RIM)
	end
	c:shape({ 0, -0.4, 0.24, -0.34, 0.27, -0.08, 0.24, 0.3, 0, 0.56, -0.24, 0.3, -0.27, -0.08, -0.24, -0.34 }, BODY)
	for _, s in { -1, 1 } do
		lock(c, { s * 0.12, -0.32, s * 0.24, -0.42, s * 0.28, -0.58 }, 0.06)
	end
	c:light(0.018, 0.045)
	for _, s in { -1, 1 } do
		wingLines(c:at(0, 0, 0, s, 1), -0.14, 0.02, 0.86, -0.12)
		c:dot(s * 0.11, -0.2, 0.115, RIM)
		c:dot(s * 0.11, -0.2, 0.088, CORE)
		c:dot(s * 0.105, -0.2, 0.045, DEEP)
	end
	lock(c, { 0, -0.18, 0.03, -0.1, 0, -0.02 }, 0.035, DEEP)
	for row = 0, 2 do
		for i = -1 - row % 2, 1 do
			local x = (i + 0.5 * (row % 2)) * 0.13
			c:stroke(arc(0.05, 0.2, PI - 0.2, 12, x, 0.1 + row * 0.12), both(12, 0.012, 0.6), RIM)
		end
	end
end

function Figures.figureDragon(c) -- head and neck, antlers of drifting smoke, no known beast
	for i = 0, 9 do -- mane
		local t = i / 9
		local x, y = 0.2 - 0.62 * t, -0.42 + 0.5 * t * t
		lock(c, { x, y, x - 0.22, y - 0.18, x - 0.34, y - 0.02, x - 0.5 + 0.12 * t, y - 0.16 + 0.1 * t }, 0.08, RIM)
	end
	limb(c, { -0.62, 0.92, 0.26, -0.5, 0.5, 0.24, -0.32, 0.12, 0.2, -0.04, -0.14, 0.17, 0.16, -0.22, 0.15 })
	for i = 0, 1 do -- horns
		limb(c, {
			0.12 + i * 0.1,
			-0.34,
			0.045,
			-0.06 + i * 0.12,
			-0.6,
			0.034,
			-0.02 + i * 0.12,
			-0.82,
			0.016,
			0.08 + i * 0.12,
			-0.92,
			0,
		}, if i == 0 then RIM else CORE)
		lock(
			c,
			{ -0.02 + i * 0.12, -0.58, -0.2 + i * 0.12, -0.66, -0.24 + i * 0.12, -0.8 },
			0.026,
			if i == 0 then RIM else CORE
		)
	end
	c:shape({ 0, 0.02, 0.24, 0.1, 0.5, 0.16, 0.74, 0.2, 0.66, 0.3, 0.4, 0.3, 0.1, 0.2 }, BODY) -- lower jaw
	c:shape({
		0,
		-0.3,
		0.24,
		-0.4,
		0.46,
		-0.28,
		0.66,
		-0.22,
		0.84,
		-0.26,
		0.92,
		-0.12,
		0.86,
		0.02,
		0.6,
		0.02,
		0.36,
		0.08,
		0.06,
		0.08,
	}, BODY)
	c:light(0.018, 0.045)
	for i = 0, 3 do -- fangs, curved
		lock(c, { 0.82 - i * 0.13, 0, 0.83 - i * 0.13, 0.07, 0.78 - i * 0.13, 0.13 - 0.015 * i }, 0.028, CORE)
	end
	for i = 0, 6 do -- belly plates
		local t = i / 6
		local x, y = 0.02 - 0.42 * t, 0.02 + 0.84 * t
		c:stroke(bez({ x - 0.02, y - 0.02, x - 0.08, y + 0.08, x - 0.24, y + 0.05 }), both(24, 0.013), RIM)
	end
	limb(c, { 0.24, -0.28, 0.02, 0.38, -0.26, 0.045, 0.52, -0.18, 0.012 }, CORE) -- brow
	eye(c, 0.4, -0.16, 0.075, 0.25)
	c:stroke(arc(0.05, PI * 0.8, PI * 2.1, 20, 0.82, -0.14), tail(20, 0.022, 0.5), DEEP)
	for i = 0, 1 do -- whiskers
		c:stroke(
			bez({ 0.8, -0.04, 1.02, 0.1 + i * 0.1, 0.72, 0.4 + i * 0.12, 0.9, 0.62 + i * 0.16 }, 40),
			tail(40, 0.02, 0.15),
			CORE
		)
	end
	for i = 0, 2 do
		lock(c, { 0.3 + i * 0.1, 0.28, 0.24 + i * 0.1, 0.42, 0.36 + i * 0.1, 0.52 }, 0.04)
	end
end

function Figures.figureTurtle(c) -- it carries a carved stone
	c:shape({ -0.26, -0.9, -0.2, -0.95, 0.16, -0.95, 0.22, -0.9, 0.24, -0.2, -0.28, -0.2 }, RIM)
	limb(c, { 0.2, 0.42, 0.13, 0.36, 0.62, 0.1, 0.42, 0.76, 0.1 }, RIM)
	limb(c, { -0.3, 0.42, 0.13, -0.36, 0.62, 0.1, -0.3, 0.76, 0.1 }, RIM)
	lock(c, { -0.7, 0.36, -0.86, 0.36, -0.94, 0.5 }, 0.06)
	limb(c, { 0.4, 0.4, 0.13, 0.62, 0.24, 0.11, 0.74, 0.06, 0.11 })
	c:shape({ 0.62, 0.06, 0.68, -0.1, 0.84, -0.08, 0.96, 0.04, 0.9, 0.14, 0.72, 0.18 }, BODY)
	limb(c, { 0.4, 0.44, 0.15, 0.54, 0.64, 0.115, 0.6, 0.8, 0.115 })
	limb(c, { -0.48, 0.44, 0.15, -0.58, 0.64, 0.115, -0.5, 0.8, 0.115 })
	c:shape({ -0.76, 0.36, -0.62, -0.06, -0.24, -0.28, 0.16, -0.28, 0.5, -0.04, 0.6, 0.36, 0.2, 0.5, -0.4, 0.5 }, BODY)
	c:light(0.02, 0.05)
	c:stroke(bez({ -0.74, 0.34, -0.1, 0.54, 0.58, 0.34 }), both(24, 0.03, 0.4), RIM)
	for i = 0, 2 do -- shell plates
		local x = -0.4 + i * 0.33
		c:stroke(
			through(
				{ x - 0.1, -0.14, x + 0.1, -0.16, x + 0.18, 0.08, x + 0.08, 0.3, x - 0.12, 0.3, x - 0.18, 0.08 },
				true
			),
			0.014,
			RIM,
			true
		)
	end
	local roll = Canvas.dice(3)
	for i = 0, 2 do
		Parts.rune(c:at(-0.02, -0.78 + i * 0.21), roll, 0.08, 0.13, CORE)
	end
	eye(c, 0.8, -0.01, 0.045, 0.2)
	c:stroke(bez({ 0.94, 0.08, 0.84, 0.13, 0.76, 0.09 }), both(24, 0.01), DEEP)
end

function Figures.figureWhale(c) -- leaping
	local k = c:at(0, 0.02, -0.5)
	limb(k, { -0.64, 0.12, 0.05, -0.8, 0.06, 0.05, -0.92, -0.12, 0 })
	limb(k, { -0.68, 0.14, 0.05, -0.86, 0.2, 0.05, -0.98, 0.36, 0 })
	k:shape({
		0.94,
		-0.06,
		0.8,
		-0.24,
		0.4,
		-0.32,
		0,
		-0.26,
		-0.4,
		-0.06,
		-0.72,
		0.1,
		-0.66,
		0.18,
		-0.3,
		0.22,
		0.1,
		0.3,
		0.6,
		0.24,
		0.88,
		0.08,
	}, BODY)
	lock(k, { -0.28, -0.1, -0.36, -0.22, -0.46, -0.22 }, 0.05)
	c:light(0.02, 0.05)
	k:shape({ 0.94, -0.02, 0.7, 0.02, 0.4, 0.08, 0.1, 0.14, -0.2, 0.2, 0.1, 0.29, 0.6, 0.23, 0.86, 0.1 }, CORE)
	for i = 0, 5 do -- throat grooves
		k:stroke(
			bez({ 0.86 - i * 0.02, 0.03 + i * 0.03, 0.46, 0.09 + i * 0.035, 0.08, 0.16 + i * 0.022 }),
			both(24, 0.008),
			RIM
		)
	end
	k:stroke(bez({ 0.94, -0.03, 0.68, -0.02, 0.48, 0.05 }), both(24, 0.016), DEEP)
	limb(k, { 0.24, 0.14, 0.07, 0.1, 0.38, 0.07, -0.12, 0.52, 0 }, RIM)
	eye(k, 0.48, 0, 0.045, 0)
	for i = 0, 4 do -- spray
		lock(c, { -0.62 + i * 0.1, 0.72, -0.78 + i * 0.16, 0.6, -0.8 + i * 0.2, 0.44 + 0.05 * (i % 2) }, 0.035, CORE)
	end
	c:stroke(bez({ -0.86, 0.76, -0.4, 0.62, 0.12, 0.8 }), both(24, 0.03), CORE)
end

function Figures.figureFish(c) -- a whiskered bottom fish
	for i = -2, 2 do
		lock(c, { -0.5, 0.04 + i * 0.01, -0.74, i * 0.1, -0.94, -0.02 + i * 0.17 }, 0.07)
	end
	limb(c, { -0.1, -0.2, 0.1, -0.24, -0.4, 0.08, -0.4, -0.5, 0 }, RIM)
	c:shape({
		0.86,
		0.02,
		0.74,
		-0.2,
		0.4,
		-0.3,
		0,
		-0.26,
		-0.34,
		-0.1,
		-0.58,
		0,
		-0.56,
		0.1,
		-0.3,
		0.18,
		0.1,
		0.28,
		0.54,
		0.28,
		0.8,
		0.16,
	}, BODY)
	c:light(0.02, 0.05)
	limb(c, { 0.32, 0.18, 0.08, 0.16, 0.4, 0.07, -0.06, 0.5, 0 }, CORE)
	for row = 0, 2 do
		for i = 0, 3 - row do
			c:stroke(
				arc(0.07, -1.2, 1.2, 14, 0.12 - i * 0.14 - row * 0.05, -0.12 + row * 0.12),
				both(14, 0.012, 0.6),
				RIM
			)
		end
	end
	c:stroke(bez({ 0.42, -0.24, 0.28, 0, 0.42, 0.24 }), both(24, 0.018), RIM)
	c:stroke(bez({ 0.86, 0.05, 0.74, 0.12, 0.6, 0.08 }), both(24, 0.018), DEEP)
	eye(c, 0.6, -0.08, 0.06, 0)
	for i, y in { -0.5, 0.42, 0.62 } do
		c:stroke(
			bez({ 0.8, 0.02 + i * 0.03, 1, y * 0.4, 0.7, y * 0.9, 0.88 - 0.1 * i, y }, 36),
			tail(36, 0.018, 0.15),
			CORE
		)
	end
end

function Figures.figureFrog(c)
	limb(c, { -0.36, 0.2, 0.16, -0.62, 0, 0.1, -0.4, 0.4, 0.065, -0.7, 0.62, 0.045, -0.42, 0.72, 0.03 }, RIM)
	limb(c, { 0.3, 0.26, 0.09, 0.44, 0.5, 0.05, 0.38, 0.7, 0.035, 0.56, 0.74, 0.025 }, RIM)
	c:dot(0.36, -0.36, 0.13, BODY)
	c:shape({
		0.76,
		-0.1,
		0.62,
		-0.3,
		0.34,
		-0.38,
		0,
		-0.24,
		-0.4,
		0,
		-0.56,
		0.26,
		-0.36,
		0.42,
		0.1,
		0.44,
		0.5,
		0.3,
		0.72,
		0.08,
	}, BODY)
	limb(c, { -0.32, 0.24, 0.18, -0.02, 0.16, 0.11, -0.24, 0.5, 0.07, -0.44, 0.7, 0.05, -0.12, 0.78, 0.03 })
	limb(c, { 0.2, 0.3, 0.1, 0.26, 0.56, 0.055, 0.18, 0.74, 0.04, 0.38, 0.8, 0.025 })
	c:light(0.02, 0.05)
	c:stroke(bez({ -0.3, 0.08, 0, 0, 0.02, 0.2, -0.12, 0.36 }), both(24, 0.014), RIM)
	c:stroke(bez({ 0.76, -0.06, 0.5, 0.08, 0.26, -0.06 }), both(24, 0.018), DEEP)
	c:dot(0.4, -0.37, 0.085, CORE)
	c:stroke(bez({ 0.33, -0.37, 0.4, -0.34, 0.47, -0.38 }), both(24, 0.024), DEEP)
	for i, p in { V(-0.2, -0.04, 0), V(-0.36, 0.1, 0), V(-0.02, -0.1, 0) } do
		c:dot(p.x, p.y, 0.035 + 0.008 * (i % 2), RIM)
	end
end

function Figures.figureLeech(c)
	limb(c, {
		-0.86,
		0.36,
		0.06,
		-0.62,
		0.5,
		0.14,
		-0.3,
		0.3,
		0.17,
		-0.1,
		-0.06,
		0.17,
		0.2,
		-0.3,
		0.15,
		0.5,
		-0.2,
		0.11,
		0.66,
		0.06,
		0.1,
	})
	c:light(0.02, 0.05)
	for i = 0, 13 do -- rings
		local t = i / 13
		local pts = through({ -0.62, 0.5, -0.3, 0.3, -0.1, -0.06, 0.2, -0.3, 0.5, -0.2 })
		local p = pts[math.floor(t * (#pts - 2)) + 1]
		local d = vector.normalize(pts[math.floor(t * (#pts - 2)) + 2] - p)
		local n = V(-d.y, d.x, 0) * 0.12
		c:stroke({ p - n, p + d * 0.03, p + n }, { 0.002, 0.012, 0.002 }, RIM)
	end
	c:dot(0.67, 0.12, 0.13, RIM)
	c:dot(0.67, 0.13, 0.09, DEEP)
	c:at(0.67, 0.13):spin(9, 0, function(k)
		lock(k, { 0, -0.09, 0.015, -0.05, 0, -0.025 }, 0.016, CORE)
	end)
end

function Figures.figureManyBeast(c) -- many poisons in one: shell, legs, stinger
	for i = 0, 5 do
		local x = -0.4 + i * 0.16
		limb(c, { x, 0.2, 0.035, x - 0.06, 0.46, 0.026, x + 0.06, 0.74, 0 }, RIM)
	end
	limb(c, { -0.5, 0.12, 0.12, -0.78, -0.06, 0.09, -0.74, -0.42, 0.075, -0.46, -0.6, 0.06 })
	limb(c, { 0.46, 0.06, 0.06, 0.66, 0.26, 0.05, 0.84, 0.16, 0.05 })
	lock(c, { 0.82, 0.18, 0.98, 0.1, 0.92, -0.1 }, 0.05)
	lock(c, { 0.8, 0.14, 0.86, 0, 0.78, -0.08 }, 0.04)
	limb(c, { -0.54, 0.12, 0.14, -0.2, 0.06, 0.2, 0.18, 0.06, 0.2, 0.44, -0.04, 0.15 })
	c:shape({ 0.34, -0.02, 0.4, -0.22, 0.6, -0.26, 0.76, -0.12, 0.72, 0.04, 0.5, 0.1 }, BODY)
	c:light(0.02, 0.05)
	c:stroke(bez({ -0.5, -0.6, -0.24, -0.66, -0.26, -0.38 }), tail(24, 0.06, 0.25), CORE) -- stinger
	for i = 0, 5 do
		local x = -0.5 + i * 0.16
		c:stroke(bez({ x, -0.1, x + 0.1, 0.06, x + 0.02, 0.24 }), both(24, 0.016), RIM)
	end
	for i, p in { V(0.54, -0.14, 0), V(0.64, -0.1, 0), V(0.6, -0.2, 0), V(0.7, -0.03, 0) } do
		c:dot(p.x, p.y, if i < 3 then 0.032 else 0.02, DEEP)
		c:dot(p.x + 0.006, p.y - 0.006, if i < 3 then 0.018 else 0.01, CORE)
	end
	for _, y in { -0.5, -0.36 } do
		c:stroke(bez({ 0.62, -0.24, 0.68, y - 0.12, 0.9, y }), tail(24, 0.018, 0.2), CORE)
	end
end

function Figures.figureSpider(c) -- from above, head up
	for _, s in { -1, 1 } do
		for i, a in { -0.95, -0.35, 0.35, 0.95 } do
			local knee, foot = polar(0.52, a), polar(0.94, a + (if i <= 2 then -0.22 else 0.22))
			limb(
				c,
				{ s * 0.08, -0.12 + i * 0.03, 0.04, s * knee.x, knee.y - 0.1, 0.032, s * foot.x, foot.y, 0 },
				if i % 2 == 0 then BODY else RIM
			)
		end
	end
	c:shape({ 0, 0.02, 0.24, 0.14, 0.28, 0.4, 0, 0.66, -0.28, 0.4, -0.24, 0.14 }, BODY)
	c:dot(0, -0.12, 0.17, BODY)
	c:light(0.02, 0.05)
	c:spin(1, 0, function(k)
		k:stroke(bez({ 0, 0.2, 0.16, 0.34, 0, 0.5 }), both(24, 0.03), CORE)
		k:stroke(bez({ 0, 0.2, -0.16, 0.34, 0, 0.5 }), both(24, 0.03), CORE)
	end)
	for _, s in { -1, 1 } do
		c:dot(s * 0.055, -0.2, 0.034, CORE)
		c:dot(s * 0.12, -0.17, 0.02, CORE)
		lock(c, { s * 0.05, -0.26, s * 0.1, -0.34, s * 0.03, -0.4 }, 0.03, RIM)
	end
end

function Figures.figureHand(c) -- an open palm
	local function finger(x: number, y: number, a: number, long: number, w: number)
		local k = c:at(x, y, a)
		limb(k, { 0, 0.1, w * 1.05, 0, -long * 0.45, w, 0, -long, w * 0.82 })
	end
	limb(c, { 0.02, 0.98, 0.2, 0, 0.66, 0.19 })
	c:shape({ -0.36, 0, -0.1, -0.08, 0.2, -0.06, 0.36, 0.08, 0.36, 0.4, 0.2, 0.72, -0.16, 0.74, -0.34, 0.44 }, BODY)
	finger(-0.28, 0.04, -0.2, 0.52, 0.082)
	finger(-0.09, -0.04, -0.05, 0.68, 0.088)
	finger(0.11, -0.04, 0.08, 0.64, 0.086)
	finger(0.29, 0.08, 0.24, 0.48, 0.074)
	limb(c, { -0.22, 0.52, 0.15, -0.46, 0.3, 0.1, -0.66, 0.06, 0.075 })
	c:light(0.018, 0.045)
	c:stroke(bez({ -0.3, 0.16, 0, 0.3, 0.32, 0.14 }), both(24, 0.013), RIM)
	c:stroke(bez({ -0.26, 0.28, 0.02, 0.36, 0.18, 0.56 }), both(24, 0.013), RIM)
	c:stroke(bez({ -0.18, 0.2, 0.06, 0.4, -0.04, 0.68 }), both(24, 0.013), RIM)
	for _, f in { V(-0.36, -0.24, -0.2), V(-0.12, -0.36, -0.05), V(0.15, -0.34, 0.08), V(0.37, -0.16, 0.24) } do
		c:at(f.x, f.y, f.z):stroke(bez({ -0.05, 0, 0, 0.03, 0.05, 0 }), both(24, 0.01), RIM)
	end
	c:stroke(
		Canvas.trace(60, function(t)
			return V(0.01, 0.38, 0) + polar(0.1 * t, 2.2 * TAU * t)
		end),
		tail(60, 0.013, 0.6),
		CORE
	)
end

function Figures.figureFist(c) -- knuckles to the right
	limb(c, { -0.96, 0.18, 0.24, -0.6, 0.14, 0.22, -0.26, 0.08, 0.25 })
	c:shape({ -0.3, -0.24, 0, -0.44, 0.34, -0.46, 0.5, -0.3, 0.5, 0.34, 0.3, 0.5, -0.1, 0.44, -0.32, 0.3 }, BODY)
	for i = 0, 3 do
		local y = -0.34 + i * 0.22
		limb(c, { 0.24, y, 0.1, 0.52, y - 0.01, 0.112, 0.66 - 0.03 * i, y + 0.02, 0.1 })
	end
	limb(c, { -0.12, 0.38, 0.12, 0.16, 0.46, 0.11, 0.42, 0.34, 0.09 })
	c:light(0.02, 0.05)
	for i = 0, 2 do
		local y = -0.23 + i * 0.22
		c:stroke(bez({ 0.22, y, 0.5, y + 0.02, 0.74 - 0.03 * i, y }), both(24, 0.018), DEEP)
	end
	c:stroke(bez({ 0.02, 0.32, 0.26, 0.4, 0.5, 0.26 }), both(24, 0.018), DEEP)
	for i = 0, 3 do
		c:stroke(arc(0.07, -1.3, 0.9, 16, 0.64 - 0.03 * i, -0.33 + i * 0.22), both(16, 0.022, 0.6), CORE)
	end
	for i = 0, 1 do -- a wrapped wrist
		c:stroke(bez({ -0.52 - i * 0.14, -0.08, -0.44 - i * 0.14, 0.14, -0.54 - i * 0.14, 0.36 }), both(24, 0.018), RIM)
	end
end

function Figures.figureReach(c) -- an arm that rises and grabs
	limb(c, { -0.3, 0.98, 0.13, -0.36, 0.6, 0.12, -0.16, 0.2, 0.09, 0, -0.08, 0.07 })
	c:shape({ -0.14, -0.04, -0.12, -0.26, 0.06, -0.36, 0.24, -0.26, 0.2, -0.06, 0.04, 0.04 }, BODY)
	local function claw(p: { number })
		limb(c, p)
	end
	claw({ -0.08, -0.22, 0.055, -0.26, -0.46, 0.045, -0.18, -0.74, 0.035, -0.02, -0.82, 0 })
	claw({ 0.02, -0.3, 0.055, -0.04, -0.6, 0.045, 0.12, -0.84, 0.035, 0.28, -0.86, 0 })
	claw({ 0.12, -0.3, 0.055, 0.2, -0.56, 0.045, 0.42, -0.7, 0.035, 0.56, -0.62, 0 })
	claw({ 0.18, -0.2, 0.05, 0.4, -0.36, 0.04, 0.6, -0.36, 0.03, 0.68, -0.24, 0 })
	claw({ 0.08, -0.04, 0.055, 0.34, -0.02, 0.045, 0.46, -0.12, 0 })
	for i = 0, 3 do -- ragged sleeve of water or smoke
		lock(c, { -0.36 + i * 0.1, 0.62 + i * 0.05, -0.62 + i * 0.2, 0.62, -0.7 + i * 0.36, 0.3 + 0.06 * i }, 0.05, RIM)
	end
	c:light(0.018, 0.045)
	c:stroke(bez({ -0.28, 0.76, -0.24, 0.4, -0.06, 0.14 }), both(24, 0.016), RIM)
	c:stroke(bez({ -0.02, -0.02, 0.06, -0.16, 0.14, -0.2 }), both(24, 0.012), RIM)
end

function Figures.figureMask(c) -- half smiling, half stern
	c:shape({
		0,
		-0.86,
		0.46,
		-0.76,
		0.66,
		-0.36,
		0.6,
		0.2,
		0.32,
		0.7,
		0,
		0.88,
		-0.32,
		0.7,
		-0.6,
		0.2,
		-0.66,
		-0.36,
		-0.46,
		-0.76,
	}, BODY)
	c:light(0.025, 0.06)
	for _, s in { -1, 1 } do
		c:stroke(bez({ s * 0.16, -0.14, s * 0.34, -0.34, s * 0.54, -0.14 }), both(24, 0.07, 0.7), "cut")
		limb(c, { s * 0.1, -0.34, 0.012, s * 0.32, -0.5 - 0.06 * s, 0.036, s * 0.56, -0.34 - 0.08 * s, 0 }, DEEP)
		c:stroke(bez({ s * 0.66, -0.2, s * 0.84, 0, s * 0.72, 0.36, s * 0.86, 0.66 }), tail(24, 0.026, 0.2), RIM) -- cords
	end
	c:stroke(bez({ 0.02, -0.2, 0.1, 0.06, -0.04, 0.14 }), both(24, 0.018), RIM)
	c:shape({ -0.34, 0.42, -0.34, 0.42, 0, 0.36, 0.38, 0.22, 0.38, 0.22, 0.24, 0.5, -0.04, 0.54 }, "cut")
	c:dot(0, -0.62, 0.05, CORE)
	c:stroke(bez({ -0.5, 0.02, -0.4, 0.2, -0.44, 0.4 }), both(24, 0.03), CORE)
	c:stroke(bez({ -0.38, 0.06, -0.3, 0.2, -0.34, 0.34 }), both(24, 0.02), CORE)
	c:stroke(
		Canvas.trace(40, function(t)
			return V(0.42, 0.06, 0) + polar(0.11 * t, 1.8 * TAU * t)
		end),
		tail(40, 0.02, 0.6),
		CORE
	)
end

function Figures.figureDoor(c) -- double door, one leaf ajar on white light
	c:shape({ -0.6, 0.92, -0.6, 0.92, -0.6, -0.4, 0, -0.94, 0.6, -0.4, 0.6, 0.92, 0.6, 0.92 }, BODY)
	c:light(0.02, 0.05)
	c:shape({ -0.48, 0.92, -0.48, 0.92, -0.48, -0.36, 0, -0.8, 0.48, -0.36, 0.48, 0.92, 0.48, 0.92 }, CORE)
	for _, s in { -1, 1 } do
		local inner = if s < 0 then -0.02 else 0.2
		local top = if s < 0 then -0.78 else -0.62
		local leaf = {
			V(s * 0.46, 0.92, 0),
			V(s * 0.46, -0.34, 0),
			V((s * 0.46 + inner) / 2, (top - 0.42) / 2, 0),
			V(inner, top, 0),
			V(inner, 0.92 + 0.03 * (s + 1), 0),
		}
		c:poly(leaf, RIM)
		c:stroke(leaf, 0.012, BODY, true)
		for _, y in { -0.12, 0.34 } do
			local x0, x1 = s * 0.4, inner + s * 0.05
			c:stroke(
				{ V(x0, y - 0.16, 0), V(x1, y - 0.18, 0), V(x1, y + 0.2, 0), V(x0, y + 0.18, 0) },
				0.012,
				DEEP,
				true
			)
			c:glint((x0 + x1) / 2, y + 0.01, 0.1, 4, 0.2, DEEP)
		end
	end
	c:ring(0.045, 0.014, CORE, -0.1, 0.12)
	c:ring(0.04, 0.012, CORE, 0.27, 0.12)
	c:stroke({ V(-0.72, 0.94, 0), V(0.72, 0.94, 0) }, 0.03, BODY)
end

function Figures.figureClock(c)
	c:dot(0, 0, 0.9, BODY)
	c:light(0.025, 0.06)
	c:dot(0, 0, 0.74, DEEP)
	c:ring(0.74, 0.012, CORE)
	c:spin(12, 0, function(k, i)
		k:stroke(bez({ 0, -0.68, 0, -0.62, 0, -0.54 }), tail(24, if i % 3 == 0 then 0.035 else 0.018, 0.3), CORE)
	end)
	c:spin(24, 0, function(k)
		k:dot(0, -0.82, 0.016, RIM)
	end)
	Parts.gear(c, 0.24, 12, 0.05, RIM)
	c:dot(0, 0, 0.16, DEEP)
	c:at(0, 0, 0.9):stroke(bez({ 0, 0.12, 0, -0.2, 0, -0.56 }), tail(24, 0.036, 0.4), CORE)
	c:at(0, 0, -0.95):stroke(bez({ 0, 0.1, 0, -0.14, 0, -0.4 }), tail(24, 0.05, 0.4), CORE)
	c:dot(0, 0, 0.06, CORE)
end

function Figures.figureBell(c) -- a hanging bronze bell with a beam to strike it
	c:stroke(arc(0.13, PI * 0.85, PI * 2.15, 30, 0, -0.74), 0.045, BODY)
	c:shape({
		0,
		-0.68,
		0.26,
		-0.6,
		0.38,
		-0.36,
		0.42,
		0.1,
		0.52,
		0.6,
		0.52,
		0.6,
		0.5,
		0.72,
		0,
		0.8,
		-0.5,
		0.72,
		-0.52,
		0.6,
		-0.52,
		0.6,
		-0.42,
		0.1,
		-0.38,
		-0.36,
		-0.26,
		-0.6,
	}, BODY)
	c:light(0.025, 0.07)
	c:stroke(bez({ -0.5, 0.7, 0, 0.84, 0.5, 0.7 }), both(24, 0.05, 0.3), DEEP)
	for _, y in { -0.36, 0.06, 0.46 } do
		local w = 0.38 + (y + 0.36) * 0.12
		c:stroke(bez({ -w, y, 0, y + 0.1, w, y }), both(24, 0.018, 0.3), RIM)
	end
	for row = 0, 1 do
		for i = -2, 2 do
			c:dot(i * 0.13, -0.18 + row * 0.12 - 0.012 * i * i, 0.028, CORE)
		end
	end
	Parts.flower(c:at(0, 0.3), 0.12, 6, CORE)
	for _, s in { -1, 1 } do -- it rings
		for i = 0, 1 do
			c:stroke(
				arc(0.72 + i * 0.16, -0.4 + 0.06 * i, 0.4 - 0.06 * i, 24, s * -0.02, 0.2),
				both(24, if s > 0 then 0.02 else 0),
				CORE
			)
			c:at(0, 0, 0, -1, 1):stroke(
				arc(0.72 + i * 0.16, -0.4 + 0.06 * i, 0.4 - 0.06 * i, 24, 0, 0.2),
				both(24, if s > 0 then 0.02 else 0),
				CORE
			)
		end
	end
end

function Figures.figureHeart(c) -- a beating heart with its vessels, drawn like a knot of silk
	limb(c, { 0.06, -0.3, 0.13, 0.02, -0.66, 0.11, 0.26, -0.84, 0.1, 0.46, -0.66, 0.08 }, RIM)
	limb(c, { -0.22, -0.3, 0.1, -0.3, -0.62, 0.075, -0.22, -0.88, 0.07 }, RIM)
	limb(c, { 0.3, -0.24, 0.09, 0.56, -0.44, 0.07, 0.76, -0.46, 0.06 }, RIM)
	c:shape({
		-0.1,
		-0.36,
		0.2,
		-0.42,
		0.52,
		-0.3,
		0.64,
		0,
		0.5,
		0.42,
		0.12,
		0.88,
		-0.24,
		0.62,
		-0.54,
		0.2,
		-0.56,
		-0.14,
		-0.38,
		-0.36,
	}, BODY)
	c:light(0.025, 0.07)
	c:stroke(bez({ -0.06, -0.36, 0.2, 0, -0.02, 0.3, 0.12, 0.76 }), tail(24, 0.03, 0.2), RIM)
	c:stroke(bez({ 0.07, -0.08, 0.3, 0, 0.36, 0.24 }), tail(24, 0.02, 0.2), RIM)
	c:stroke(bez({ 0.05, 0.16, -0.16, 0.2, -0.26, 0.4 }), tail(24, 0.02, 0.2), RIM)
	c:stroke(bez({ -0.42, -0.2, -0.5, 0.02, -0.38, 0.22 }), both(24, 0.036), CORE)
end

-- A standing person from the front, feet at the bottom. Arms are drawn by the caller.
local function person(c: Canvas, tone: number)
	c:dot(0, -0.7, 0.13, tone)
	limb(c, { 0, -0.6, 0.05, 0, -0.5, 0.07 }, tone)
	c:shape({
		0,
		-0.52,
		0.2,
		-0.46,
		0.24,
		-0.34,
		0.16,
		-0.08,
		0.19,
		0.14,
		0,
		0.2,
		-0.19,
		0.14,
		-0.16,
		-0.08,
		-0.24,
		-0.34,
		-0.2,
		-0.46,
	}, tone)
	for _, s in { -1, 1 } do
		limb(c, { s * 0.09, 0.08, 0.1, s * 0.12, 0.44, 0.07, s * 0.14, 0.82, 0.045 }, tone)
		limb(c, { s * 0.14, 0.86, 0.045, s * 0.2, 0.9, 0.035 }, tone)
	end
end

local function arms(c: Canvas, tone: number)
	for _, s in { -1, 1 } do
		limb(c, { s * 0.2, -0.4, 0.075, s * 0.31, -0.1, 0.05, s * 0.3, 0.16, 0.04, s * 0.3, 0.22, 0.045 }, tone)
	end
end

function Figures.figureMan(c)
	person(c, BODY)
	arms(c, BODY)
	for i = 0, 4 do
		lock(c, { -0.08 + i * 0.03, -0.8, -0.2 + i * 0.05, -0.86, -0.24 + i * 0.03, -0.72 + 0.02 * i }, 0.035)
	end
	c:light(0.02, 0.05)
	c:stroke(bez({ -0.2, -0.4, 0, -0.24, 0.2, -0.4 }), both(24, 0.012), RIM)
	c:stroke(bez({ -0.18, 0.06, 0, 0.12, 0.18, 0.06 }), both(24, 0.02, 0.4), RIM)
	c:stroke(bez({ 0.1, 0.1, 0.18, 0.26, 0.12, 0.4 }), tail(24, 0.02, 0.2), CORE)
end

function Figures.figurePuppet(c) -- jointed limbs on strings
	c:stroke({ V(-0.44, -0.94, 0), V(0.44, -0.94, 0) }, 0.03, RIM)
	c:stroke({ V(0, -0.99, 0), V(0, -0.88, 0) }, 0.03, RIM)
	for _, p in { V(-0.42, -0.36, 0), V(0.42, -0.5, 0), V(0, -0.72, 0) } do
		c:stroke({ V(p.x, -0.94, 0), p }, 0.007, CORE)
	end
	local parts = {
		{ 0, -0.24, 0.13, 0, -0.02, 0.1 },
		{ 0, 0.1, 0.12, 0, 0.18, 0.13 },
		{ -0.18, -0.26, 0.055, -0.38, -0.08, 0.05 },
		{ -0.42, -0.14, 0.042, -0.42, -0.36, 0.04 },
		{ 0.18, -0.26, 0.055, 0.38, -0.22, 0.05 },
		{ 0.42, -0.28, 0.042, 0.42, -0.48, 0.04 },
		{ -0.1, 0.32, 0.065, -0.2, 0.5, 0.055 },
		{ -0.2, 0.62, 0.048, -0.14, 0.84, 0.04 },
		{ 0.1, 0.32, 0.065, 0.14, 0.52, 0.055 },
		{ 0.15, 0.64, 0.048, 0.24, 0.84, 0.04 },
	}
	for _, p in parts do
		limb(c, p)
	end
	c:shape({ 0, -0.74, 0.14, -0.68, 0.14, -0.5, 0, -0.38, -0.14, -0.5, -0.14, -0.68 }, BODY)
	c:light(0.02, 0.05)
	for _, p in
		{
			V(-0.18, -0.27, 0),
			V(0.18, -0.27, 0),
			V(-0.4, -0.1, 0),
			V(0.41, -0.24, 0),
			V(-0.09, 0.27, 0),
			V(0.09, 0.27, 0),
			V(-0.2, 0.56, 0),
			V(0.14, 0.58, 0),
			V(0, 0.04, 0),
		}
	do
		c:dot(p.x, p.y, 0.045, RIM)
		c:dot(p.x, p.y, 0.02, CORE)
	end
	for _, s in { -1, 1 } do
		c:stroke(bez({ s * 0.03, -0.57, s * 0.06, -0.61, s * 0.1, -0.57 }), both(24, 0.02), DEEP)
		c:stroke({ V(s * 0.05, -0.49, 0), V(s * 0.045, -0.42, 0) }, 0.006, DEEP)
	end
end

function Figures.figureKnight(c) -- an empty suit of plates
	limb(c, { 0.5, 0.9, 0.02, 0.5, 0, 0.02, 0.5, -0.3, 0.02 }, RIM)
	c:stroke(bez({ 0.5, -0.94, 0.52, -0.6, 0.5, -0.24 }), tail(24, 0.07, 0.6), CORE)
	person(c, RIM)
	for _, s in { -1, 1 } do
		limb(c, { s * 0.24, -0.34, 0.08, s * 0.38, -0.12, 0.07, s * 0.46, 0.08, 0.06 })
		c:shape({ s * 0.12, -0.5, s * 0.32, -0.54, s * 0.44, -0.36, s * 0.36, -0.24, s * 0.2, -0.3 }, BODY)
		limb(c, { s * 0.12, 0.2, 0.1, s * 0.14, 0.42, 0.075 })
		limb(c, { s * 0.15, 0.56, 0.075, s * 0.16, 0.8, 0.055 })
		limb(c, { s * 0.16, 0.88, 0.05, s * 0.26, 0.9, 0.04 })
		c:dot(s * 0.145, 0.49, 0.06, BODY)
	end
	c:shape({ 0, -0.48, 0.24, -0.42, 0.24, -0.16, 0.12, 0.04, -0.12, 0.04, -0.24, -0.16, -0.24, -0.42 }, BODY)
	c:shape({ -0.18, 0.06, 0.18, 0.06, 0.26, 0.26, 0, 0.32, -0.26, 0.26 }, BODY)
	c:shape({ 0, -0.94, 0.16, -0.84, 0.17, -0.62, 0, -0.5, -0.17, -0.62, -0.16, -0.84 }, BODY)
	lock(c, { 0, -0.92, -0.2, -1, -0.4, -0.86, -0.42, -0.62 }, 0.08)
	c:light(0.02, 0.05)
	c:stroke(bez({ -0.13, -0.73, 0, -0.68, 0.13, -0.73 }), both(24, 0.03, 0.4), DEEP)
	c:stroke({ V(0, -0.66, 0), V(0, -0.54, 0) }, 0.008, DEEP)
	c:stroke(bez({ 0, -0.42, 0.02, -0.2, 0, 0.02 }), both(24, 0.012), RIM)
	c:stroke(bez({ -0.18, 0.05, 0, 0.09, 0.18, 0.05 }), both(24, 0.02, 0.4), DEEP)
end

function Figures.figureGhost(c) -- a drifting robe with a pale face
	for i = 0, 5 do
		lock(c, {
			-0.3 + i * 0.12,
			0.3,
			-0.4 + i * 0.1,
			0.62,
			-0.3 + i * 0.06,
			0.76,
			-0.62 + i * 0.16,
			0.92 - 0.05 * (i % 2),
		}, 0.11, if i % 2 == 0 then RIM else BODY)
	end
	c:shape({
		0.06,
		-0.86,
		0.3,
		-0.72,
		0.36,
		-0.4,
		0.42,
		0.1,
		0.34,
		0.5,
		0,
		0.56,
		-0.38,
		0.44,
		-0.36,
		0,
		-0.26,
		-0.5,
		-0.16,
		-0.76,
	}, BODY)
	for _, s in { -1, 1 } do
		limb(c, { s * 0.26, -0.16, 0.1, s * 0.46, 0.02, 0.1, s * 0.6, -0.08, 0.07 })
		limb(c, { s * 0.6, -0.08, 0.03, s * 0.7, 0, 0.03, s * 0.72, 0.12, 0.012 }, RIM)
		lock(c, { s * 0.54, 0, s * 0.56, 0.2, s * 0.46, 0.36 }, 0.09)
	end
	c:light(0.02, 0.055)
	c:shape({ 0.07, -0.72, 0.21, -0.62, 0.2, -0.42, 0.07, -0.3, -0.06, -0.42, -0.07, -0.62 }, CORE)
	for _, s in { -1, 1 } do
		c:stroke(bez({ 0.07 + s * 0.03, -0.53, 0.07 + s * 0.07, -0.49, 0.07 + s * 0.11, -0.54 }), both(24, 0.018), DEEP)
	end
	c:dot(0.07, -0.41, 0.022, DEEP)
	c:stroke(bez({ 0.07, -0.24, -0.06, 0.1, 0.06, 0.46 }), tail(24, 0.02, 0.3), RIM)
end

function Figures.figureKite(c) -- paper kite with a long tail
	local k = c:at(0.16, -0.24, 0.5)
	local sail = through({
		0,
		-0.62,
		0,
		-0.62,
		0.26,
		-0.3,
		0.44,
		-0.06,
		0.44,
		-0.06,
		0.2,
		0.3,
		0,
		0.62,
		0,
		0.62,
		-0.2,
		0.3,
		-0.44,
		-0.06,
		-0.44,
		-0.06,
		-0.26,
		-0.3,
	}, true)
	k:poly(sail, BODY)
	c:light(0.02, 0.05)
	k:stroke({ V(0, -0.62, 0), V(0, 0.62, 0) }, 0.014, RIM)
	k:stroke(bez({ -0.44, -0.06, 0, -0.18, 0.44, -0.06 }), 0.014, RIM)
	for _, s in { -1, 1 } do
		k:dot(s * 0.15, -0.22, 0.07, CORE)
		k:dot(s * 0.15, -0.22, 0.035, DEEP)
	end
	k:stroke(bez({ -0.14, 0.1, 0, 0.24, 0.14, 0.1 }), both(24, 0.02), DEEP)
	c:stroke(bez({ -0.13, 0.3, -0.5, 0.36, -0.2, 0.74, -0.8, 0.9 }, 50), 0.01, CORE)
	for _, t in { 0.3, 0.55, 0.8, 1 } do
		local p = bez({ -0.13, 0.3, -0.5, 0.36, -0.2, 0.74, -0.8, 0.9 }, 101)[math.floor(t * 100) + 1]
		for _, s in { -1, 1 } do
			lock(c, { p.x, p.y, p.x + s * 0.08, p.y - 0.09, p.x + s * 0.17, p.y + 0.02 }, 0.045)
		end
	end
end

function Figures.figureLantern(c) -- a split paper lantern with a tongue
	c:stroke(arc(0.16, PI, TAU, 24, 0, -0.74), 0.02, RIM)
	c:shape({
		-0.24,
		-0.72,
		0.24,
		-0.72,
		0.56,
		-0.44,
		0.62,
		0,
		0.5,
		0.48,
		0.24,
		0.72,
		-0.24,
		0.72,
		-0.5,
		0.48,
		-0.62,
		0,
		-0.56,
		-0.44,
	}, BODY)
	c:light(0.025, 0.06)
	for i = -3, 3 do
		if math.abs(i) > 0 then
			local y = i * 0.19
			local w = 0.62 * math.sqrt(1 - (y / 0.98) ^ 2)
			c:stroke(bez({ -w, y - 0.02, 0, y + 0.08, w, y - 0.02 }), both(24, 0.012, 0.3), RIM)
		end
	end
	for _, y in { -0.74, 0.74 } do
		c:stroke({ V(-0.27, y, 0), V(0.27, y, 0) }, 0.05, DEEP)
	end
	c:shape({ -0.5, 0.12, -0.5, 0.12, -0.2, 0.2, 0.2, 0.2, 0.5, 0.12, 0.5, 0.12, 0.3, 0.44, 0, 0.5, -0.3, 0.44 }, DEEP)
	limb(c, { 0, 0.38, 0.1, 0.04, 0.6, 0.11, 0.16, 0.8, 0.09, 0.26, 0.9, 0.04 }, CORE)
	c:stroke(bez({ 0.01, 0.4, 0.04, 0.62, 0.17, 0.82 }), tail(24, 0.014, 0.3), RIM)
	c:dot(0, -0.24, 0.2, CORE)
	c:dot(0.03, -0.22, 0.09, DEEP)
	c:dot(0.06, -0.26, 0.03, CORE)
end

function Figures.figureUmbrella(c)
	limb(c, { 0, -0.7, 0.022, 0, 0.6, 0.022, 0, 0.88, 0.022 }, RIM)
	c:stroke(arc(0.12, 0, PI, 24, -0.12, 0.84), span(0.026, 0.02, 24), RIM)
	local hood = through({ 0, -0.84, 0, -0.84, 0.36, -0.64, 0.7, -0.3, 0.92, 0.1, 0.92, 0.1 })
	local rim: Points = {}
	for i = 0, 5 do
		for q = 0, 7 do
			local x = 0.92 - (i + q / 8) * 1.84 / 6
			table.insert(rim, V(x, 0.1 - 0.09 * math.sin(PI * q / 8), 0))
		end
	end
	table.move(rim, 1, #rim, #hood + 1, hood)
	for _, p in through({ -0.92, 0.1, -0.92, 0.1, -0.7, -0.3, -0.36, -0.64, 0, -0.84, 0, -0.84 }) do
		table.insert(hood, p)
	end
	c:poly(hood, BODY)
	c:light(0.025, 0.06)
	for i = -2, 2 do
		c:stroke(bez({ i * 0.02, -0.8, i * 0.26, -0.4, i * 0.307, 0.06 }), span(0.006, 0.014, 24), RIM)
	end
	c:stroke(bez({ -0.7, -0.24, 0, -0.38, 0.7, -0.24 }), both(24, 0.03, 0.4), CORE)
	limb(c, { 0, -0.94, 0.012, 0, -0.82, 0.034 }, CORE)
end

function Figures.figureSprite(c) -- a small round helper with a leaf-like curl
	limb(c, { 0.04, -0.56, 0.05, 0, -0.8, 0.045, 0.16, -0.92, 0.035, 0.26, -0.8, 0 })
	for _, s in { -1, 1 } do
		limb(c, { s * 0.44, 0.14, 0.09, s * 0.66, 0.06, 0.08, s * 0.74, -0.1, 0.06 })
		limb(c, { s * 0.2, 0.6, 0.12, s * 0.24, 0.8, 0.1, s * 0.34, 0.84, 0.07 })
	end
	c:shape({ 0, -0.64, 0.34, -0.48, 0.54, -0.04, 0.46, 0.44, 0, 0.7, -0.46, 0.44, -0.54, -0.04, -0.34, -0.48 }, BODY)
	c:light(0.03, 0.07)
	for _, s in { -1, 1 } do
		c:dot(s * 0.17, -0.06, 0.085, DEEP)
		c:dot(s * 0.17 + 0.025, -0.095, 0.034, CORE)
		c:dot(s * 0.32, 0.1, 0.05, RIM)
	end
	c:stroke(bez({ -0.08, 0.08, 0, 0.17, 0.08, 0.08 }), both(24, 0.018), DEEP)
	c:stroke(bez({ -0.2, 0.42, 0, 0.52, 0.2, 0.42 }), both(24, 0.02), CORE)
end

function Figures.figureJar(c)
	c:shape({
		-0.26,
		-0.6,
		0.26,
		-0.6,
		0.3,
		-0.44,
		0.6,
		-0.16,
		0.6,
		0.3,
		0.34,
		0.78,
		0.3,
		0.84,
		-0.3,
		0.84,
		-0.34,
		0.78,
		-0.6,
		0.3,
		-0.6,
		-0.16,
		-0.3,
		-0.44,
	}, BODY)
	c:shape({ -0.36, -0.66, 0, -0.72, 0.36, -0.66, 0.36, -0.54, 0, -0.48, -0.36, -0.54 }, BODY)
	c:light(0.025, 0.07)
	c:stroke(bez({ -0.34, -0.62, 0, -0.52, 0.34, -0.62 }), both(24, 0.035, 0.4), DEEP)
	c:stroke(bez({ -0.32, -0.42, 0, -0.34, 0.32, -0.42 }), both(24, 0.03, 0.3), RIM) -- cord
	c:shape({ -0.16, -0.3, -0.16, -0.3, 0.16, -0.3, 0.16, -0.3, 0.14, 0.4, 0.14, 0.4, -0.18, 0.38, -0.18, 0.38 }, CORE) -- seal
	local roll = Canvas.dice(17)
	Parts.rune(c:at(-0.01, -0.12), roll, 0.12, 0.13, DEEP)
	Parts.rune(c:at(-0.02, 0.2), roll, 0.12, 0.13, DEEP)
	for i = 0, 2 do
		lock(
			c,
			{ -0.12 + i * 0.12, -0.66, -0.3 + i * 0.22, -0.8, -0.1 + i * 0.06, -0.9, -0.26 + i * 0.28, -0.98 },
			0.045,
			if i == 1 then CORE else RIM
		)
	end
end

function Figures.figureSword(c) -- point up
	local blade = through({
		0,
		-0.96,
		0,
		-0.96,
		0.07,
		-0.78,
		0.075,
		-0.3,
		0.09,
		0.4,
		0.09,
		0.4,
		-0.09,
		0.4,
		-0.09,
		0.4,
		-0.075,
		-0.3,
		-0.07,
		-0.78,
	}, true)
	c:poly(blade, BODY)
	c:poly(
		through({ 0, -0.94, 0, -0.94, 0.06, -0.78, 0.066, -0.3, 0.08, 0.39, 0.08, 0.39, 0, 0.39, 0, 0.39 }, true),
		CORE
	)
	c:stroke({ V(0, -0.72, 0), V(0, 0.38, 0) }, { 0.004, 0.012 }, RIM)
	limb(c, { 0, 0.46, 0.04, 0, 0.8, 0.036 }, RIM)
	for i = 0, 4 do
		c:stroke({ V(-0.036, 0.52 + i * 0.065, 0), V(0.036, 0.49 + i * 0.065, 0) }, 0.01, CORE)
	end
	for _, s in { -1, 1 } do
		limb(c, { 0, 0.42, 0.045, s * 0.2, 0.42, 0.036, s * 0.32, 0.32, 0 }, BODY)
	end
	c:dot(0, 0.43, 0.055, CORE)
	c:dot(0, 0.86, 0.06, BODY)
	c:stroke(bez({ 0.02, 0.9, 0.2, 0.92, 0.16, 0.72, 0.34, 0.78 }), tail(24, 0.02, 0.2), CORE)
end

function Figures.figureLute(c)
	local k = c:at(-0.02, 0.06, 0.5)
	limb(k, { 0, -0.2, 0.05, 0, -0.78, 0.042 }, RIM)
	limb(k, { 0, -0.78, 0.05, -0.04, -0.94, 0.04 }, BODY)
	for i = 0, 3 do
		local s = if i % 2 == 0 then 1 else -1
		k:stroke({ V(0, -0.78 - 0.04 * i, 0), V(s * 0.14, -0.8 - 0.04 * i, 0) }, { 0.012, 0.022 }, RIM)
	end
	k:shape({ 0, -0.3, 0.12, -0.2, 0.34, 0.12, 0.36, 0.46, 0, 0.74, -0.36, 0.46, -0.34, 0.12, -0.12, -0.2 }, BODY)
	c:light(0.025, 0.06)
	k:dot(0, 0.16, 0.115, DEEP)
	k:ring(0.14, 0.014, CORE, 0, 0.16)
	k:stroke({ V(-0.14, 0.5, 0), V(0.14, 0.5, 0) }, 0.03, RIM)
	for i = -1.5, 1.5 do
		k:stroke({ V(i * 0.022, -0.8, 0), V(i * 0.055, 0.5, 0) }, 0.006, CORE)
	end
end

return Figures
