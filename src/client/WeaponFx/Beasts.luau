--!strict
-- What the myths of the weapons are about, painted in code with tapered brush strokes: creatures (a bird with three long
-- plumes, a bat, a moth, a horned serpent, a pike) and signs that open in the air (a web, a sun, a gate, a tree and so on).
-- Swimmers are seen from the side, head to the right. Sheets turns them into light in a weapon's colours; Strokes moves
-- them.
local Beasts = {}

export type Beast = "bird" | "bat" | "moth" | "serpent" | "web" | Sign | "pike"
export type Sign = "sun" | "gate" | "tree" | "drum" | "boat" | "runes" | "lion" | "giant" | "helm" | "rainbow"
export type Painting = { alpha: buffer, heat: buffer } -- a byte per pixel; heat 0 = white-hot, 255 = dark end

-- Which weapon calls which creature, and how many can be in the air at once.
Beasts.OF = {
	firebird = { beast = "bird", count = 2 }, -- the Firebird itself
	anansi = { beast = "web", count = 2 }, -- Anansi the spider
	simurgh = { beast = "bird", count = 2 }, -- the great bird of Persian legend
	butterfly = { beast = "moth", count = 7 }, -- the Obsidian Butterfly's night moths
	xibalba = { beast = "bat", count = 9 }, -- the House of Bats
	keris = { beast = "serpent", count = 2 }, -- the naga that lives in the blade
	impundulu = { beast = "bird", count = 2 }, -- the lightning bird
	tengu = { beast = "bird", count = 2 }, -- the crow of the mountain
	houyi = { beast = "bird", count = 7 }, -- every sun Hou Yi shot down carried a crow
	bakunawa = { beast = "serpent", count = 2 }, -- the dragon that swallows the moon
	samjogo = { beast = "bird", count = 4 }, -- the three-legged crow of the sun
	talos = { beast = "helm", count = 1 }, -- the bronze giant of Crete
	maui = { beast = "sun", count = 1 }, -- the sun that Maui caught
	sickle = { beast = "gate", count = 1 }, -- the seven gates of the world below
	pike = { beast = "pike", count = 1 }, -- the great pike of the river of the dead
	leigong = { beast = "drum", count = 2 }, -- the drums of the thunder duke
	barque = { beast = "boat", count = 1 }, -- the boat that carries the sun through the night
	ygg = { beast = "tree", count = 1 }, -- the world tree
	caladbolg = { beast = "rainbow", count = 1 }, -- its swing drew a rainbow
	volva = { beast = "runes", count = 2 }, -- the seer's runes
	cave = { beast = "sun", count = 1 }, -- the sun goddess leaves her cave
	hfist = { beast = "lion", count = 2 }, -- the twin fire-eating guardians
	surtr = { beast = "giant", count = 1 }, -- the fire giant
} :: { [string]: { beast: Beast, count: number } }

local SIZE = 384
Beasts.SIZE = SIZE
local BUDGET = 0.003 -- seconds of painting a frame

local noise, clamp, sin, cos, rad = math.noise, math.clamp, math.sin, math.cos, math.rad

type Point = { number }
-- One brush stroke along the curve a, b, c: `wide` at its widest, `cool` and `warm` its heat at both ends, `blunt` how
-- slowly it ends in a point, `front` how far along it is at its widest.
type Brush = (
	a: Point,
	b: Point,
	c: Point,
	wide: number,
	cool: number,
	warm: number,
	blunt: number?,
	front: number?
) -> ()

local function polar(from: Point, angle: number, x: number, y: number): Point
	return { from[1] + cos(angle) * x, from[2] + sin(angle) * y }
end

local DRAW: { [string]: (Brush) -> () } = {}

function DRAW.bird(brush)
	local function arm(t: number): Point -- shoulder to wrist
		return { 0.05 + 0.5 * t - 0.1 * t * t, 0.16 + 0.78 * t - 0.36 * t * t }
	end
	for i = 0, 8 do -- long feathers from the arm
		local t = i / 8
		local root, angle, long = arm(t * 0.8), rad(-100 + t * 52), 0.42 + 0.22 * t
		brush(root, polar(root, angle + 0.35, long * 0.55, long * 0.55), polar(root, angle, long, long), 0.06, 0.25, 1)
	end
	for i = 0, 7 do -- a fan of flight feathers from the wrist
		local t = i / 7
		local root, angle, long = arm(0.72 + 0.28 * t), rad(-50 + t * 96), 0.62 - 0.12 * t * t
		brush(
			root,
			polar(root, angle + 0.5, long * 0.5, long * 0.5),
			polar(root, angle, long * 0.88, long * 0.84),
			0.058,
			0.15,
			1
		)
	end
	for i = 0, 8 do -- short ones on top
		local t = i / 8
		local root, angle, long = arm(t), rad(-95 + t * 95), 0.2 + 0.05 * t
		brush(root, polar(root, angle + 0.3, long * 0.5, long * 0.5), polar(root, angle, long, long), 0.045, 0, 0.5)
	end
	brush({ 0, 0.12 }, { 0.25, 0.55 }, arm(1), 0.045, -0.1, 0.15, 0.5, 0.2)
	-- three plumes
	brush({ 0.03, -0.1 }, { 0.16, -0.5 }, { 0.42, -0.92 }, 0.06, 0.05, 1)
	brush({ 0.02, -0.1 }, { 0.1, -0.45 }, { 0.2, -0.7 }, 0.05, 0.05, 0.9)
	brush({ 0, -0.05 }, { 0, -0.5 }, { 0, -0.99 }, 0.07, 0, 1)
	-- body, neck, a crest swept back
	brush({ 0, 0.34 }, { 0, 0.05 }, { 0, -0.32 }, 0.105, -0.2, 0.35, 0.7, 0.4)
	brush({ 0, 0.2 }, { 0, 0.36 }, { 0, 0.56 }, 0.055, -0.1, 0.2, 0.45, 0.5)
	brush({ 0, 0.47 }, { 0.05, 0.41 }, { 0.13, 0.28 }, 0.018, 0, 0.7)
	brush({ 0, 0.47 }, { 0.03, 0.47 }, { 0.09, 0.4 }, 0.018, 0, 0.7)
end

function DRAW.bat(brush)
	local wrist = { 0.46, 0.52 }
	local tips = { { 0.98, 0.3 }, { 0.88, -0.2 }, { 0.58, -0.46 }, { 0.28, -0.42 }, { 0.05, -0.22 } }
	for i = 1, 4 do -- skin between the fingers, its hem hanging in arcs
		for m = 0, 8 do
			local q = m / 8
			local up = 0.3 * math.max(sin(q * math.pi), 0) ^ 0.8
			local x = tips[i][1] + (tips[i + 1][1] - tips[i][1]) * q
			local y = tips[i][2] + (tips[i + 1][2] - tips[i][2]) * q
			local tip = { x + (wrist[1] - x) * up, y + (wrist[2] - y) * up }
			local inward = math.max((i - 1 + q) / 4 - 0.4, 0) / 0.6
			local root = { wrist[1] * (1 - 0.8 * inward), wrist[2] - 0.34 * inward }
			local middle = { (root[1] + tip[1]) / 2 + 0.03, (root[2] + tip[2]) / 2 + 0.05 }
			brush(root, middle, tip, 0.062, 0.42, 0.8, 0.22, 0.12)
		end
	end
	for i = 1, 4 do -- fingers
		local middle = { (wrist[1] + tips[i][1]) / 2 + 0.07, (wrist[2] + tips[i][2]) / 2 + 0.14 }
		brush(wrist, middle, tips[i], 0.022, 0, 0.5, 0.6, 0.15)
	end
	brush({ 0, 0.05 }, { 0.22, 0.5 }, wrist, 0.035, 0, 0.2, 0.4, 0.2)
	brush(wrist, { 0.47, 0.62 }, { 0.43, 0.72 }, 0.02, 0, 0.3)
	brush({ 0, 0.42 }, { 0, 0.1 }, { 0, -0.5 }, 0.1, 0.1, 0.8, 0.6, 0.35)
	brush({ 0, 0.22 }, { 0, 0.36 }, { 0, 0.5 }, 0.075, 0, 0.3, 0.4, 0.5)
	brush({ 0.035, 0.38 }, { 0.08, 0.5 }, { 0.1, 0.66 }, 0.035, 0.05, 0.5, 0.6, 0.3) -- ears
end

function DRAW.moth(brush)
	for i = 0, 8 do -- upper wing
		local t = i / 8
		local root, angle, long = { 0.03, 0.1 }, rad(68 - t * 78), 0.98 - 0.18 * t + 0.06 * sin(t * 9)
		brush(
			{ 0.02, 0.1 },
			polar(root, angle + 0.2, long * 0.5, long * 0.5),
			polar(root, angle, long * 0.95, long * 0.85),
			0.085,
			0.1,
			0.95,
			0.6,
			0.7
		)
	end
	for i = 0, 7 do -- lower wing
		local t = i / 7
		local root, angle, long = { 0.03, 0.02 }, rad(-14 - t * 62), 0.66 + 0.22 * t * t + 0.04 * sin(t * 8)
		brush(
			{ 0.02, 0.02 },
			polar(root, angle + 0.2, long * 0.5, long * 0.5),
			polar(root, angle, long * 0.9, long),
			0.075,
			0.15,
			1,
			0.6,
			0.7
		)
	end
	brush({ 0.02, 0.1 }, { 0.2, 0.62 }, { 0.52, 0.92 }, 0.03, -0.1, 0.4, 0.5, 0.2)
	brush({ 0, 0.3 }, { 0, 0.1 }, { 0, -0.4 }, 0.055, -0.1, 0.5, 0.5, 0.4)
	brush({ 0.01, 0.26 }, { 0.05, 0.5 }, { 0.17, 0.62 }, 0.012, 0, 0.4)
end

function DRAW.serpent(brush)
	local function thick(x: number): number
		return 0.3 * math.min(1, ((x + 1) * 1.1) ^ 0.7)
	end
	for i = 0, 29 do -- a mane that runs down the back
		local q = i / 29
		local x, big = -0.86 + 1.34 * q, 0.22 + 0.4 * q ^ 2.2
		local h = thick(x)
		brush(
			{ x + 0.06, h * 0.7 },
			{ x - 0.01, h + big * 0.55 },
			{ x - 0.1 - 0.1 * q, h * 0.9 + big },
			0.024 + 0.014 * q,
			0.3,
			1
		)
	end
	for i = 0, 11 do
		local x = -0.7 + 1.1 * i / 11
		local h = thick(x)
		brush({ x + 0.03, -h * 0.8 }, { x - 0.05, -h * 1.1 }, { x - 0.15, -h * 1.25 }, 0.02, 0.5, 1)
	end
	for i = 0, 4 do -- tail
		local a = -1 + 0.5 * i
		brush({ -0.8, 0 }, { -0.9, a * 0.18 }, { -0.995, a * 0.55 }, 0.03, 0.2, 1)
	end
	for i = 0, 39 do -- scales
		local x = -0.92 + 1.5 * i / 39
		local h = thick(x)
		for side = -1, 1, 2 do
			brush(
				{ x + 0.07, 0.02 },
				{ x + 0.045, side * h },
				{ x - 0.035, side * h * 0.95 },
				0.03,
				0.05,
				0.75,
				0.5,
				0.3
			)
		end
	end
	brush({ 0.62, 0 }, { 0, 0.05 }, { -0.98, 0 }, 0.09, -0.2, 0.35, 0.5, 0.1)
	for m = 0, 4 do -- skull
		local d = 0.1 * m
		brush({ 0.52, 0.2 - d * 0.9 }, { 0.66, 0.36 - d }, { 0.8, 0.24 - d / 2 }, 0.09, 0, 0.25, 0.35, 0.3)
	end
	brush({ 0.58, 0.2 }, { 0.8, 0.44 }, { 0.995, 0.06 }, 0.085, -0.05, 0.3, 0.45, 0.3) -- snout
	brush({ 0.6, 0.1 }, { 0.8, 0.18 }, { 0.985, 0.04 }, 0.07, 0.1, 0.3, 0.45, 0.3)
	brush({ 0.56, -0.12 }, { 0.74, -0.4 }, { 0.95, -0.46 }, 0.075, 0.05, 0.45, 0.5, 0.3) -- open jaw
	brush({ 0.64, 0.3 }, { 0.56, 0.66 }, { 0.4, 0.93 }, 0.036, -0.1, 0.7, 0.7, 0.2) -- horns
	brush({ 0.6, 0.24 }, { 0.48, 0.52 }, { 0.3, 0.66 }, 0.03, 0, 0.8, 0.7, 0.2)
	brush({ 0.95, 0.12 }, { 0.9, 0.55 }, { 0.72, 0.72 }, 0.012, 0.1, 0.8) -- whiskers
	brush({ 0.72, -0.34 }, { 0.64, -0.62 }, { 0.52, -0.84 }, 0.026, 0.2, 0.95)
	for _, fang in { { 0.945, 0.07, -1 }, { 0.88, 0.07, -1 }, { 0.9, -0.42, 1 }, { 0.83, -0.38, 1 } } do
		local x, y, way = fang[1], fang[2], fang[3]
		brush({ x, y }, { x + 0.004, y + way * 0.09 }, { x - 0.012, y + way * 0.2 }, 0.014, -0.3, 0, 0.7, 0.1)
	end
	brush({ 0.7, 0.215 }, { 0.735, 0.235 }, { 0.775, 0.2 }, 0.022, 1.2, 1.2, 0.4, 0.4) -- eye
end

-- A pike: long and flat-jawed, with all its fins at the back.
function DRAW.pike(brush)
	local function thick(x: number): number
		return 0.27 * math.min(1, ((x + 1.02) * 1.5) ^ 0.8)
	end
	for i = 0, 9 do -- tail, both lobes
		local q = i / 9 * 2 - 1
		brush({ -0.68, q * 0.05 }, { -0.82, q * 0.2 }, { -0.99, q * 0.62 }, 0.05, 0.2, 1)
	end
	for i = 0, 8 do -- the back fins, over and under
		local q = i / 8
		for side = -1, 1, 2 do
			local x = -0.6 + 0.3 * q
			brush(
				{ x + 0.06, side * 0.16 },
				{ x, side * 0.38 },
				{ x - 0.16, side * (0.44 + 0.24 * sin(q * 3)) },
				0.034,
				0.25,
				1
			)
		end
	end
	for i = 0, 43 do -- scales
		local x = -0.82 + 1.26 * i / 43
		local h = thick(x)
		for side = -1, 1, 2 do
			brush({ x + 0.06, 0.02 }, { x + 0.04, side * h }, { x - 0.05, side * h * 0.95 }, 0.032, 0.05, 0.8, 0.5, 0.3)
		end
	end
	for i = 0, 5 do -- fin by the gills
		brush({ 0.3, -0.12 }, { 0.2, -0.3 }, { 0.02 + 0.05 * i, -0.36 - 0.05 * i }, 0.026, 0.2, 1)
	end
	brush({ 0.44, 0 }, { 0, 0.04 }, { -0.8, 0 }, 0.07, -0.2, 0.3, 0.5, 0.1)
	for m = 0, 5 do -- the long flat snout
		local d = 0.05 * m
		brush({ 0.38, 0.24 - d * 1.6 }, { 0.66, 0.25 - d }, { 0.99, 0.1 - d * 0.3 }, 0.06, 0, 0.3, 0.45, 0.3)
	end
	brush({ 0.44, -0.16 }, { 0.66, -0.34 }, { 0.97, -0.3 }, 0.07, 0.1, 0.5, 0.45, 0.3) -- open jaw
	brush({ 0.46, -0.1 }, { 0.64, -0.24 }, { 0.92, -0.26 }, 0.04, 0.3, 0.8, 0.45, 0.3)
	for i = 0, 6 do -- needle teeth
		local x = 0.66 + 0.045 * i
		brush({ x, 0.02 }, { x, -0.04 }, { x - 0.012, -0.11 }, 0.011, -0.3, 0, 0.7, 0.1)
		brush({ x, -0.24 }, { x, -0.18 }, { x - 0.012, -0.12 }, 0.011, -0.3, 0, 0.7, 0.1)
	end
	brush({ 0.53, 0.14 }, { 0.565, 0.17 }, { 0.6, 0.14 }, 0.028, 1.2, 1.2, 0.4, 0.4) -- eye
end

-- The signs -----------------------------------------------------------------------------------------------------------

-- An arc of a circle round (x, y) in overlapping strokes.
local function arc(brush: Brush, x: number, y: number, r: number, from: number, to: number, wide: number, heat: number)
	local count = math.max(math.ceil(math.abs(to - from) * r / 0.22), math.ceil(math.abs(to - from) / 0.6))
	local step = (to - from) / count
	for i = 0, count - 1 do
		local a, c = from + step * (i - 0.35), from + step * (i + 1.35)
		local out = r / cos((c - a) / 2)
		brush(
			{ x + cos(a) * r, y + sin(a) * r },
			{ x + cos((a + c) / 2) * (2 * out - r), y + sin((a + c) / 2) * (2 * out - r) },
			{ x + cos(c) * r, y + sin(c) * r },
			wide,
			heat,
			heat,
			0.3,
			0.15
		)
	end
end

function DRAW.sun(brush)
	for i = 0, 39 do -- tongues of fire, long and short, all leaning one way
		local a = i / 40 * math.pi * 2
		local long = if i % 4 == 0 then 0.98 elseif i % 2 == 0 then 0.82 else 0.68
		brush(
			{ cos(a) * 0.4, sin(a) * 0.4 },
			{ cos(a + 0.05) * 0.66, sin(a + 0.05) * 0.66 },
			{ cos(a + 0.34) * long, sin(a + 0.34) * long },
			if i % 4 == 0 then 0.062 else 0.045,
			0.1,
			1
		)
	end
	for i = 0, 23 do -- the disc turns inside
		local a = i / 24 * math.pi * 2
		brush(
			{ cos(a) * 0.42, sin(a) * 0.42 },
			{ cos(a + 0.7) * 0.36, sin(a + 0.7) * 0.36 },
			{ cos(a + 1.6) * 0.08, sin(a + 1.6) * 0.08 },
			0.06,
			0.25,
			-0.2,
			0.5
		)
	end
	arc(brush, 0, 0, 0.45, 0, math.pi * 2, 0.026, -0.3)
end

-- A temple gate seen from the front: seven arches one inside the other, a star over it, light in the middle.
function DRAW.gate(brush)
	for i = 0, 6 do
		local w, top = 0.72 - i * 0.085, 0.24 - i * 0.02
		local heat = 0.75 - i * 0.13
		brush({ w, top + 0.05 }, { w, -0.4 }, { w + 0.03, -0.98 }, 0.03, heat, heat + 0.1, 0.2, 0.05)
		arc(brush, 0, top, w, 0, math.pi / 2 + 0.1, 0.028, heat)
	end
	for i = 0, 6 do -- light that falls out between the posts
		local x = i * 0.026
		brush({ x, 0.2 }, { x * 1.2, -0.3 }, { x * 2.4, -0.97 }, 0.03, -0.2, 0.4, 0.5, 0.3)
	end
	for i = 0, 4 do -- the star of the queen of heaven, five of its rays on each side
		local a = rad(-90 + i * 45)
		local long = if i % 2 == 0 then 0.2 else 0.13
		brush(
			{ 0, 0.62 },
			{ cos(a) * long * 0.5, 0.62 + sin(a) * long * 0.5 },
			{ cos(a) * long, 0.62 + sin(a) * long },
			0.03,
			-0.3,
			0.4,
			0.8,
			0.2
		)
	end
	for i = 0, 4 do -- wings on the lintel
		local t = i / 4
		brush({ 0.24, 0.72 }, { 0.5, 0.86 - t * 0.08 }, { 0.96 - t * 0.2, 0.92 - t * 0.2 }, 0.036, 0.1, 1)
	end
end

function DRAW.tree(brush)
	for i = 0, 6 do -- trunk of many strands
		local x = i * 0.018
		brush({ x * 2.6, -0.52 }, { x, -0.2 }, { x * 2.2, 0.2 }, 0.03, 0.4 - i * 0.03, 0.1, 0.35, 0.2)
	end
	for i = 0, 5 do -- roots
		local t = i / 5
		brush(
			{ 0.03, -0.42 },
			{ 0.16 + 0.25 * t, -0.5 - 0.1 * (1 - t) },
			{ 0.14 + 0.72 * t, -0.97 + 0.22 * t },
			0.05,
			0.3,
			1,
			0.8,
			0.15
		)
	end
	for i = -1, 7 do -- boughs, each with twigs and leaves
		local t = i / 7
		local a = rad(88 - t * 82)
		local long = 0.76 - 0.14 * math.abs(t)
		local from = { 0.03, 0.12 - 0.08 * t }
		local tip = { from[1] + cos(a) * long, from[2] + sin(a) * long * 0.95 }
		local bend = { from[1] + cos(a - 0.3) * long * 0.55, from[2] + sin(a + 0.3) * long * 0.5 }
		brush(from, bend, tip, 0.034, 0.1, 0.3, 0.6, 0.15)
		for m = 0, 9 do
			local q = 0.35 + 0.65 * m / 9
			local s = 1 - q
			local x = s * s * from[1] + 2 * q * s * bend[1] + q * q * tip[1]
			local y = s * s * from[2] + 2 * q * s * bend[2] + q * q * tip[2]
			for side = -1, 1, 2 do
				local b = a + side * (0.9 + 0.3 * sin(m * 2.3 + i))
				local leaf = 0.14 + 0.05 * sin(m * 4.1 + i * 2)
				brush(
					{ x, y },
					{ x + cos(b) * leaf * 0.6, y + sin(b) * leaf * 0.6 + 0.02 },
					{ x + cos(b) * leaf, y + sin(b) * leaf },
					0.03,
					0.15,
					0.95,
					0.6,
					0.5
				)
			end
		end
	end
end

-- A thunder drum: three commas chase each other over the skin, studs on the rim, sparks round it.
function DRAW.drum(brush)
	arc(brush, 0, 0, 0.7, 0, math.pi * 2, 0.05, 0.5)
	arc(brush, 0, 0, 0.6, 0, math.pi * 2, 0.018, -0.2)
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		brush(
			{ cos(a - 0.03) * 0.7, sin(a - 0.03) * 0.7 },
			{ cos(a) * 0.72, sin(a) * 0.72 },
			{ cos(a + 0.03) * 0.7, sin(a + 0.03) * 0.7 },
			0.022,
			-0.3,
			-0.3,
			0.3,
			0.3
		)
	end
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		for m = 0, 5 do
			local r = 0.3 + m * 0.04
			brush(
				{ cos(a) * 0.26, sin(a) * 0.26 },
				{ cos(a + 0.8) * r * 1.35, sin(a + 0.8) * r * 1.35 },
				{ cos(a + 1.9) * 0.5, sin(a + 1.9) * 0.5 },
				0.075,
				0,
				0.6,
				0.9,
				0.12
			)
		end
	end
	for i = 0, 15 do -- forked sparks
		local a = i / 16 * math.pi * 2
		local r = if i % 2 == 0 then 0.98 else 0.88
		local bent = a + (if i % 2 == 0 then 0.14 else -0.12)
		local x, y = cos(bent) * 0.86, sin(bent) * 0.86
		brush({ cos(a) * 0.76, sin(a) * 0.76 }, { cos(a) * 0.8, sin(a) * 0.8 }, { x, y }, 0.018, 0, 0.3, 0.3)
		brush({ x, y }, { x, y }, { cos(a) * r, sin(a) * r }, 0.018, 0.1, 0.9, 0.6, 0.1)
	end
end

-- The boat of the sun: a papyrus hull with both ends curled up, the disc under a canopy, oars and water.
function DRAW.boat(brush)
	for i = 0, 7 do
		local d = i * 0.024
		brush(
			{ -0.9 + d, 0.2 - d },
			{ 0, -0.6 - d * 2 },
			{ 0.9 - d, 0.2 - d },
			0.055,
			i * 0.06 - 0.05,
			i * 0.06 + 0.05,
			0.3,
			0.1
		)
	end
	for side = -1, 1, 2 do
		for i = 0, 4 do -- the lotus at each end
			local t = i / 4
			brush(
				{ side * 0.86, 0.14 },
				{ side * (0.98 - 0.05 * t), 0.42 },
				{ side * (0.94 - 0.34 * t), 0.66 - 0.1 * t },
				0.034,
				0.1,
				0.9
			)
		end
	end
	for i = 0, 19 do -- the sun disc and its rays
		local a = i / 20 * math.pi * 2
		brush(
			{ cos(a) * 0.05, 0.3 + sin(a) * 0.05 },
			{ cos(a + 0.4) * 0.16, 0.3 + sin(a + 0.4) * 0.16 },
			{ cos(a + 0.6) * 0.25, 0.3 + sin(a + 0.6) * 0.25 },
			0.05,
			-0.3,
			0,
			0.3
		)
		local long = if i % 2 == 0 then 0.6 else 0.45
		brush(
			{ cos(a) * 0.3, 0.3 + sin(a) * 0.3 },
			{ cos(a) * 0.4, 0.3 + sin(a) * 0.4 },
			{ cos(a) * long, 0.3 + sin(a) * long },
			0.022,
			0.1,
			1
		)
	end
	for i = 0, 5 do -- oars
		local x = -0.5 + i * 0.2
		brush({ x + 0.08, -0.1 }, { x, -0.4 }, { x - 0.14, -0.72 }, 0.02, 0.2, 0.7, 0.3)
	end
	for i = 0, 15 do -- water it cuts
		local x = 0.9 - i * 0.12
		local y = -0.62 - 0.07 * (i % 4)
		brush({ x, y }, { x - 0.12, y + 0.12 }, { x - 0.36, y - 0.02 }, 0.03, 0.2, 1)
	end
end

function DRAW.runes(brush)
	arc(brush, 0, 0, 0.94, 0, math.pi * 2, 0.02, 0.1)
	arc(brush, 0, 0, 0.62, 0, math.pi * 2, 0.016, 0.1)
	arc(brush, 0, 0, 0.3, 0, math.pi * 2, 0.014, 0)
	-- staves of the old alphabet: strokes from (x, y) to (x, y), x across and y up, both -1 to 1
	local staves = {
		{ { -0.4, -1, -0.4, 1 }, { -0.4, 0.9, 0.5, 0.45 }, { -0.4, 0.3, 0.5, -0.15 } }, -- a
		{ { 0, -1, 0, 1 }, { 0, 0.2, 0.6, 0.9 }, { 0, 0.2, -0.6, 0.9 } }, -- z
		{ { 0, -1, 0, 1 }, { 0, 1, 0.6, 0.4 }, { 0, 1, -0.6, 0.4 } }, -- t
		{ { -0.5, -1, -0.5, 1 }, { 0.5, -1, 0.5, 1 }, { -0.5, 0.4, 0.5, -0.4 } }, -- h
		{ { 0, 1, 0.55, 0.3 }, { 0.55, 0.3, -0.55, -0.9 }, { 0, 1, -0.55, 0.3 }, { -0.55, 0.3, 0.55, -0.9 } }, -- o
		{ { -0.4, -1, -0.4, 1 }, { -0.4, 1, 0.45, 0.55 }, { 0.45, 0.55, -0.4, 0.1 }, { -0.4, 0.1, 0.5, -1 } }, -- r
		{ { -0.7, -0.9, 0.7, 0.9 }, { -0.7, 0.9, 0.7, -0.9 } }, -- g
		{ { -0.4, -1, -0.4, 1 }, { -0.4, 0.2, 0.4, 0.8 }, { -0.4, -0.2, 0.4, 0.4 } }, -- f
	}
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local out, along = { cos(a), sin(a) }, { sin(a), -cos(a) }
		local function at(x: number, y: number): Point
			local r = 0.78 + y * 0.115
			return { out[1] * r + along[1] * x * 0.1, out[2] * r + along[2] * x * 0.1 }
		end
		for _, line in staves[i % #staves + 1] do
			local from, to = at(line[1], line[2]), at(line[3], line[4])
			brush(from, { (from[1] + to[1]) / 2, (from[2] + to[2]) / 2 }, to, 0.022, -0.2, 0.1, 0.25, 0.1)
		end
	end
	for i = 0, 7 do -- the wheel that points every way
		local a = i / 8 * math.pi * 2
		local x, y = cos(a), sin(a)
		brush({ x * 0.04, y * 0.04 }, { x * 0.3, y * 0.3 }, { x * 0.58, y * 0.58 }, 0.02, -0.2, 0.5, 0.3, 0.1)
		for side = -1, 1, 2 do
			brush(
				{ x * 0.44, y * 0.44 },
				{ x * 0.5 - y * side * 0.03, y * 0.5 + x * side * 0.03 },
				{ x * 0.55 - y * side * 0.1, y * 0.55 + x * side * 0.1 },
				0.014,
				0,
				0.6,
				0.5
			)
		end
	end
end

-- The face of a stone lion that eats fire: curls for a mane, round eyes, a wide roaring mouth.
function DRAW.lion(brush)
	for ring = 1, 0, -1 do
		for i = 0, 11 do -- flames of the mane
			local a = rad(96 - i * 17 - ring * 8)
			local r = 0.5 + ring * 0.14
			local x, y = cos(a), sin(a)
			brush(
				{ x * r, y * r },
				{ x * (r + 0.2) + y * 0.12, y * (r + 0.2) - x * 0.12 },
				{ x * (r + 0.34) - y * 0.06, y * (r + 0.34) + x * 0.06 },
				0.085,
				0.25 + ring * 0.2,
				1,
				0.7,
				0.3
			)
		end
	end
	for i = 0, 5 do -- brow, swept up like flame
		local t = i / 5
		brush({ 0.08, 0.2 + t * 0.06 }, { 0.3, 0.3 + t * 0.12 }, { 0.62, 0.4 + t * 0.26 }, 0.045, 0, 0.7)
	end
	brush({ 0, 0.62 }, { 0, 0.42 }, { 0, 0.2 }, 0.06, -0.1, 0.3, 0.6, 0.4)
	brush({ 0.02, 0.6 }, { 0.02, 0.8 }, { 0.05, 0.98 }, 0.05, 0, 0.6) -- horn
	arc(brush, 0.27, 0.12, 0.1, 0, math.pi * 2, 0.026, -0.1) -- eye
	brush({ 0.23, 0.12 }, { 0.27, 0.13 }, { 0.31, 0.12 }, 0.035, -0.3, -0.3, 0.3, 0.3)
	for i = 0, 3 do -- nose and cheek
		local t = i / 3
		brush({ 0, 0.02 - t * 0.05 }, { 0.1, 0.05 - t * 0.05 }, { 0.17, -0.09 }, 0.04, 0.1, 0.4, 0.4, 0.4)
		brush({ 0.12, -0.08 - t * 0.02 }, { 0.36, -0.02 - t * 0.09 }, { 0.5, -0.24 - t * 0.12 }, 0.045, 0.1, 0.6)
	end
	brush({ 0, -0.17 }, { 0.26, -0.13 }, { 0.42, -0.36 }, 0.036, -0.1, 0.3, 0.4, 0.2) -- mouth
	brush({ 0.42, -0.34 }, { 0.38, -0.72 }, { 0, -0.76 }, 0.045, 0.1, 0.2, 0.3, 0.2)
	brush({ 0.2, -0.17 }, { 0.22, -0.3 }, { 0.19, -0.44 }, 0.04, -0.3, 0, 0.7, 0.1) -- fangs
	brush({ 0.26, -0.68 }, { 0.27, -0.56 }, { 0.24, -0.47 }, 0.034, -0.3, 0, 0.7, 0.1)
	for i = 0, 2 do
		local x = 0.035 + i * 0.055
		brush({ x, -0.17 }, { x, -0.21 }, { x, -0.27 }, 0.026, -0.3, 0, 0.4, 0.1)
	end
	brush({ 0, -0.42 }, { 0.02, -0.56 }, { 0, -0.7 }, 0.09, 0.4, 0.8, 0.5, 0.5) -- tongue
	for i = 0, 5 do -- beard
		local x = i * 0.075
		brush({ x, -0.72 + x * 0.2 }, { x + 0.05, -0.86 }, { x + 0.02, -0.99 + x * 0.3 }, 0.04, 0.2, 1)
	end
end

-- The fire giant, head and shoulders: great horns, burning eyes, a beard and a crown of flame.
function DRAW.giant(brush)
	for i = 0, 13 do -- fire behind the head
		local t = i / 13
		local a = rad(92 - t * 80)
		local long = 0.86 + 0.1 * sin(i * 2.4)
		brush(
			{ cos(a) * 0.24, 0.12 + sin(a) * 0.24 },
			{ cos(a - 0.25) * 0.55, 0.12 + sin(a - 0.25) * 0.55 },
			{ cos(a) * long, 0.12 + sin(a) * long },
			0.06,
			0.45,
			1.1
		)
	end
	for i = 0, 5 do -- horns
		local d = i * 0.022
		brush({ 0.2, 0.4 - d }, { 0.66 - d, 0.36 - d }, { 0.66, 0.95 }, 0.05, 0.3 - i * 0.05, 0, 0.8, 0.15)
	end
	for i = 0, 7 do -- shoulders
		local t = i / 7
		brush({ 0.1, -0.5 - t * 0.3 }, { 0.5, -0.34 - t * 0.3 }, { 0.98, -0.72 - t * 0.24 }, 0.06, 0.4, 1)
	end
	for i = 0, 4 do -- skull and cheeks
		local d = i * 0.05
		brush({ 0, 0.44 - d }, { 0.32 - d * 0.4, 0.46 - d }, { 0.25 - d * 0.5, -0.06 }, 0.05, 0.35, 0.7, 0.4)
	end
	for i = 0, 2 do -- brow
		brush({ 0.02, 0.13 + i * 0.03 }, { 0.14, 0.2 + i * 0.04 }, { 0.3, 0.28 + i * 0.05 }, 0.034, 0.3, 0.6)
	end
	brush({ 0.05, 0.1 }, { 0.12, 0.11 }, { 0.22, 0.2 }, 0.036, -0.4, -0.2, 0.5, 0.35) -- eye
	brush({ 0, 0.16 }, { 0.02, 0.02 }, { 0, -0.1 }, 0.04, 0.3, 0.5, 0.4, 0.6)
	for i = 0, 9 do -- beard of fire
		local t = i / 9
		brush(
			{ 0.02 + t * 0.22, -0.13 + t * 0.12 },
			{ 0.06 + t * 0.3, -0.45 },
			{ 0.02 + t * 0.3 + 0.05 * sin(i * 3), -0.92 + t * 0.42 },
			0.05,
			0.05,
			0.9
		)
	end
	brush({ 0, -0.15 }, { 0.1, -0.13 }, { 0.17, -0.22 }, 0.024, -0.4, -0.1, 0.4) -- mouth, fire inside
end

-- The helmet of the bronze giant, from the front.
function DRAW.helm(brush)
	for i = 0, 14 do -- crest
		local a = rad(90 - i * 7.5)
		local long = 0.52 - i * 0.012
		brush(
			{ cos(a) * 0.34, 0.12 + sin(a) * 0.34 },
			{ cos(a) * 0.6, 0.12 + sin(a) * 0.6 },
			{ cos(a - 0.12) * (0.34 + long), 0.12 + sin(a - 0.12) * (0.34 + long) },
			0.042,
			0.35,
			1.05,
			0.5
		)
	end
	for i = 0, 7 do -- dome, down to the brow
		local d = i * 0.045
		brush({ 0, 0.5 - d }, { 0.44 - d * 0.5, 0.52 - d }, { 0.46 - d * 0.4, 0.06 }, 0.05, 0.05 + i * 0.05, 0.4, 0.3)
	end
	for i = 0, 8 do -- cheek plates
		local t = i / 8
		brush(
			{ 0.46 - t * 0.33, 0.02 - t * 0.12 },
			{ 0.47 - t * 0.34, -0.4 },
			{ 0.3 - t * 0.2, -0.94 + t * 0.1 },
			0.045,
			0.15 + t * 0.2,
			0.75,
			0.35,
			0.1
		)
	end
	brush({ 0.03, 0.14 }, { 0.22, 0.24 }, { 0.46, 0.14 }, 0.032, -0.2, 0, 0.3) -- brow
	brush({ 0, 0.2 }, { 0, 0 }, { 0, -0.3 }, 0.05, -0.2, 0.2, 0.6, 0.2) -- nose guard
	brush({ 0.12, 0.05 }, { 0.22, 0.1 }, { 0.34, 0.07 }, 0.034, -0.4, -0.4, 0.4, 0.4) -- eyes that glow
	brush({ 0.47, 0 }, { 0.5, -0.45 }, { 0.32, -0.96 }, 0.02, -0.2, 0.1, 0.3, 0.1)
end

-- Seven bands of one bow; the heat is the hue (Sheets).
function DRAW.rainbow(brush)
	for i = 0, 27 do
		arc(brush, 0, -0.45, 0.97 - i * 0.015, rad(-4), rad(94), 0.024, i / 27)
	end
end

-- Seen from the side or with writing on it: not the same on both halves.
local ONE_SIDED = { serpent = true, pike = true, runes = true, drum = true, sun = true, boat = true }

-- Paints `beast`; yields so a frame never hitches.
function Beasts.paint(beast: Beast): Painting
	local alpha, heat = buffer.create(SIZE * SIZE), buffer.create(SIZE * SIZE)
	buffer.fill(heat, 0, 255)
	local started = os.clock()
	local function rest()
		if os.clock() - started > BUDGET then
			task.wait()
			started = os.clock()
		end
	end

	if beast == "web" then
		for py = 0, SIZE - 1 do
			for px = 0, SIZE - 1 do
				local x, y = px / (SIZE - 1) * 2 - 1, 1 - py / (SIZE - 1) * 2
				local r = math.sqrt(x * x + y * y)
				local turn = math.atan2(y, x) / (math.pi * 2) * 12 + 0.5
				local off = math.abs(turn - math.round(turn)) -- 0 on a spoke
				local spoke = clamp(1 - off * r * 65 / 1.4, 0, 1)
				local sag = r * (1.1 - 0.1 * (2 * off) ^ 2) -- threads hang inward between two spokes
				local ring = math.round(sag * 8.5)
				local thread = if ring > 0 then clamp(1 - math.abs(sag - ring / 8.5) / 0.011, 0, 1) else 0
				local a = math.max(spoke, thread * 0.9) * clamp((0.97 - sag) * 30, 0, 1)
				buffer.writeu8(alpha, py * SIZE + px, a * 255)
				buffer.writeu8(heat, py * SIZE + px, clamp(0.1 + r * 0.3, 0, 1) * 255)
			end
			rest()
		end
		return { alpha = alpha, heat = heat }
	end

	local mirror = not ONE_SIDED[beast]
	local seed = 0
	local function put(px: number, py: number, a: number, h: number)
		if px < 0 or px >= SIZE or py < 0 or py >= SIZE then
			return
		end
		local at = py * SIZE + px
		local under = buffer.readu8(heat, at)
		buffer.writeu8(heat, at, under + (clamp(h, 0, 1) * 255 - under) * a)
		buffer.writeu8(alpha, at, math.max(buffer.readu8(alpha, at), a * 255))
	end
	local function brush(a: Point, b: Point, c: Point, wide: number, cool: number, warm: number, blunt, front)
		seed += 1
		local long = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) + math.sqrt((c[1] - b[1]) ^ 2 + (c[2] - b[2]) ^ 2)
		local steps = math.ceil(long * SIZE * 0.8) + 4
		local across = math.max(math.ceil(wide * SIZE * 1.5), 5)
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
					local px = math.round((x - dy * side * scale + 1) / 2 * (SIZE - 1))
					local py = math.round((1 - y - dx * side * scale) / 2 * (SIZE - 1))
					put(px, py, shown, h)
					if mirror then
						put(SIZE - 1 - px, py, shown, h)
					end
				end
			end
			rest()
		end
	end
	DRAW[beast](brush :: any)
	return { alpha = alpha, heat = heat }
end

return Beasts
