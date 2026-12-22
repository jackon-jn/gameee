--!strict
-- What a weapon's slash is made of: the myth itself, painted on a long strip that is bent along the cut. The head of the
-- slash is on the right (x = 4), its rim on top (y = 1) and its inside below. A wing streams back from the blade, a
-- serpent follows its tip, seven gates open one after another. Sheets turns a strip into light, Strokes bends it.
local Brush = require(script.Parent.Brush)

local Skins = {}

export type Skin = {
	skin: string, -- a key of DRAW
	follow: boolean?, -- a body of fixed length that runs after the blade; else it opens along the whole cut
	wide: number, -- its width, as a part of the slash's radius
	bright: boolean?, -- white-hot inside; else its drawing shows in the weapon's colour
	last: string?, -- how the last blow of the combo ends: "dive", "bite", "ring", "swarm" or "quake"
}

Skins.OF = {
	talos = { skin = "plates", wide = 0.42, last = "quake" }, -- molten bronze, the giant's own blood
	firebird = { skin = "wing", wide = 0.6, bright = true, last = "dive" },
	anansi = { skin = "web", wide = 0.7, bright = true, last = "ring" }, -- the spider's threads
	simurgh = { skin = "wing", wide = 0.62, bright = true, last = "dive" },
	butterfly = { skin = "moth", wide = 0.62, last = "swarm" },
	maui = { skin = "rope", wide = 0.45, last = "ring" }, -- the rope that caught the sun
	sickle = { skin = "veils", wide = 0.6, last = "ring" }, -- the seven veils given up at the seven gates below
	pike = { skin = "pike", follow = true, wide = 0.42, last = "bite" },
	xibalba = { skin = "bats", wide = 0.6, last = "swarm" },
	leigong = { skin = "storm", wide = 0.6, last = "ring" }, -- thunderheads and the bolt in them
	barque = { skin = "boat", wide = 0.55, last = "ring" }, -- the boat of the sun
	ygg = { skin = "branch", wide = 0.6, last = "ring" },
	keris = { skin = "serpent", follow = true, wide = 0.42, last = "bite" },
	impundulu = { skin = "wing", wide = 0.62, bright = true, last = "dive" },
	tengu = { skin = "wing", wide = 0.62, bright = true, last = "dive" },
	houyi = { skin = "rays", wide = 0.6, bright = true, last = "dive" },
	caladbolg = { skin = "rainbow", wide = 0.55, last = "ring" },
	volva = { skin = "runes", wide = 0.42, bright = true, last = "ring" },
	bakunawa = { skin = "serpent", follow = true, wide = 0.5, last = "bite" },
	cave = { skin = "rays", wide = 0.66, bright = true, last = "ring" }, -- daylight out of the cave
	hfist = { skin = "lion", follow = true, wide = 0.6, last = "bite" },
	surtr = { skin = "inferno", wide = 0.66, last = "quake" }, -- the fire giant's own sword
	samjogo = { skin = "wing", wide = 0.66, bright = true, last = "dive" },
	labrys = { skin = "maze", wide = 0.5, last = "quake" }, -- the walls of the labyrinth
	arash = { skin = "border", wide = 0.5, bright = true, last = "ring" }, -- mountains the arrow flew over
	kama = { skin = "weasels", follow = true, wide = 0.55, last = "swarm" },
	xingtian = { skin = "giant", follow = true, wide = 0.62, last = "quake" }, -- eyes on the breast, mouth at the navel
	baize = { skin = "eyes", wide = 0.55, bright = true, last = "ring" },
	scylla = { skin = "hounds", follow = true, wide = 0.58, last = "bite" },
	dagda = { skin = "cauldron", wide = 0.62, last = "quake" }, -- one half dead, one half alive
	gae = { skin = "barbs", follow = true, wide = 0.55, last = "ring" },
	gram = { skin = "dragon", follow = true, wide = 0.66, last = "bite" }, -- Fafnir
	pangu = { skin = "heaven", wide = 0.7, bright = true, last = "quake" }, -- stars above, mountains below, one seam
} :: { [string]: Skin }

local WIDTH, HEIGHT = 768, 192

local sin, cos, rad = math.sin, math.cos, math.rad
local polar = Brush.polar
type Stroke = Brush.Stroke

-- A part of a circle, drawn as one line of even width.
local function arc(brush: Stroke, x: number, y: number, r: number, from: number, to: number, wide: number, heat: number)
	local pieces = math.max(math.ceil(math.abs(to - from) / 0.9), 1)
	for i = 0, pieces - 1 do
		local a = from + (to - from) * i / pieces
		local b = from + (to - from) * (i + 1) / pieces
		local reach = r / cos((b - a) / 2)
		local over = (b - a) * 0.12 -- pieces overlap, their ends are thin
		brush(
			polar({ x, y }, a - over, r, r),
			polar({ x, y }, (a + b) / 2, reach, reach),
			polar({ x, y }, b + over, r, r),
			wide,
			heat,
			heat,
			0.2,
			0.1
		)
	end
end

local DRAW: { [string]: (Stroke) -> () } = {}

-- The shoulder rides on the blade and the long feathers stream back from it.
function DRAW.wing(brush)
	for i = 0, 8 do -- flight feathers from the wrist
		local t = i / 8
		local root = { -0.5 + t * 0.5 - 0.2, 0.62 - t * 0.12 }
		local angle, long = rad(184 + t * 34), 3.2 - t * 1.35
		brush(
			root,
			polar(root, angle - 0.1, long * 0.55, long * 0.5),
			polar(root, angle, long, long * 0.75),
			0.13,
			0.12,
			1
		)
	end
	for i = 0, 10 do -- feathers along the arm
		local t = i / 10
		local root = { 0 + t * 3, 0.62 + sin(t * 3) * 0.12 }
		local angle, long = rad(222 + t * 22), 1.75 - t * 0.7
		brush(
			root,
			polar(root, angle - 0.25, long * 0.55, long * 0.5),
			polar(root, angle, long, long * 0.9),
			0.13,
			0.15,
			0.95
		)
	end
	for i = 0, 13 do -- short ones over their roots
		local t = i / 13
		local root = { -0.7 + t * 4, 0.72 + sin(t * 3) * 0.1 }
		local angle = rad(205 + t * 30)
		brush(root, polar(root, angle - 0.3, 0.35, 0.28), polar(root, angle, 0.75, 0.6), 0.1, 0, 0.55)
	end
	brush({ 3.95, 0.35 }, { 2, 1.02 }, { -0.9, 0.68 }, 0.13, 0, 0.1, 0.45, 0.3) -- the arm, white-hot
	brush({ -0.4, 0.72 }, { -2, 0.86 }, { -3.95, 0.5 }, 0.07, 0, 0.5)
end

-- A long horned dragon of the sea, its jaw open ahead of the blade.
function DRAW.serpent(brush)
	brush({ -3.95, -0.05 }, { -0.8, 0.12 }, { 2.75, 0 }, 0.4, 0.62, 0.55, 0.25, 0.9) -- body
	brush({ -3.8, -0.12 }, { -0.8, -0.2 }, { 2.6, -0.22 }, 0.13, 0.12, 0.05, 0.3, 0.85) -- pale belly
	for i = 0, 25 do -- scales
		local t = i / 25
		local x = -2.9 + t * 5.2
		local tall = 0.12 + t * 0.2
		brush({ x, tall + 0.05 }, { x + 0.17, tall * 0.4 }, { x + 0.02, -tall * 0.55 }, 0.03, 0.05, 0.35)
	end
	for i = 0, 20 do -- the fin along its back
		local t = i / 20
		local x = -3.3 + t * 5.6
		local tall = 0.14 + t * 0.36
		brush({ x, 0.08 + t * 0.2 }, { x - 0.05, tall + 0.2 }, { x - 0.34, tall + 0.24 + t * 0.1 }, 0.06, 0.15, 0.75)
	end
	for i = 0, 8 do -- mane streaming off the neck
		local t = i / 8
		local y = 0.42 - t * 0.75
		brush({ 2.65, y }, { 2, y + 0.28 }, { 1.15 - sin(t * 3) * 0.5, y + 0.2 - t * 0.25 }, 0.085, 0.05, 0.9)
	end
	brush({ 2.3, 0.05 }, { 3, 0.52 }, { 3.98, 0.2 }, 0.26, 0.45, 0.3, 0.35, 0.4) -- skull and snout
	brush({ 2.4, -0.12 }, { 2.9, -0.5 }, { 3.68, -0.62 }, 0.13, 0.5, 0.3, 0.4, 0.4) -- lower jaw
	brush({ 2.55, -0.05 }, { 3.1, 0 }, { 3.6, -0.2 }, 0.09, 0, 0.1) -- fire in its throat
	for i = 0, 4 do -- fangs
		local x = 2.98 + i * 0.22
		brush({ x, 0.12 - i * 0.01 }, { x + 0.03, 0 }, { x - 0.02, -0.16 - (i % 2) * 0.08 }, 0.045, 0, 0, 0.6, 0.2)
		brush({ x - 0.1, -0.5 }, { x - 0.1, -0.42 }, { x - 0.12, -0.3 }, 0.035, 0, 0, 0.6, 0.2)
	end
	for i = 0, 1 do -- horns and whiskers
		brush({ 2.72 - i * 0.2, 0.4 }, { 2.2 - i * 0.2, 0.62 }, { 1.7 - i * 0.3, 0.97 - i * 0.12 }, 0.075, 0, 0.25)
		brush({ 3.75, 0.2 - i * 0.7 }, { 3.2, 0.85 - i * 1.65 }, { 2.1, 0.75 - i * 1.6 }, 0.028, 0, 0.5)
	end
	brush({ 2.98, 0.36 }, { 3.08, 0.43 }, { 3.22, 0.37 }, 0.055, 0, 0) -- eye
end

-- A great pike: long flat bill full of teeth, spots, fins set far back.
function DRAW.pike(brush)
	brush({ -3.4, 0 }, { -0.5, 0.18 }, { 2.9, 0 }, 0.44, 0.6, 0.5, 0.25, 0.65)
	brush({ -3.2, -0.12 }, { -0.4, -0.35 }, { 2.7, -0.18 }, 0.13, 0.1, 0.05, 0.3, 0.6)
	for i = 0, 17 do -- pale spots in two rows
		local x = -2.5 + i * 0.27
		local y = if i % 2 == 0 then 0.2 else 0.02
		brush({ x, y }, { x + 0.09, y + 0.03 }, { x + 0.2, y }, 0.05, 0, 0.15)
	end
	for i = 0, 5 do -- tail and back fins
		local t = i / 5
		brush({ -3.2, 0 }, { -3.6, (t - 0.5) * 0.9 }, { -3.97, (t - 0.5) * 1.8 }, 0.07, 0.2, 0.8)
		brush({ -1.7 + t * 0.7, 0.25 }, { -1.9 + t * 0.6, 0.6 }, { -2.25 + t * 0.6, 0.92 }, 0.06, 0.2, 0.8)
		brush({ -1.7 + t * 0.6, -0.25 }, { -1.9 + t * 0.6, -0.55 }, { -2.2 + t * 0.6, -0.85 }, 0.055, 0.2, 0.8)
	end
	brush({ 1.6, 0.12 }, { 2.9, 0.52 }, { 3.98, 0.2 }, 0.2, 0.4, 0.25, 0.4, 0.4) -- bill
	brush({ 1.7, -0.15 }, { 2.9, -0.55 }, { 3.9, -0.42 }, 0.13, 0.45, 0.25, 0.4, 0.4)
	for i = 0, 8 do
		local x = 2.4 + i * 0.17
		brush({ x, 0.18 - i * 0.004 }, { x, 0.05 }, { x + 0.02, -0.08 }, 0.035, 0, 0, 0.6, 0.2)
		brush({ x, -0.42 }, { x, -0.32 }, { x + 0.02, -0.2 }, 0.03, 0, 0, 0.6, 0.2)
	end
	brush({ 2.2, 0.33 }, { 2.32, 0.4 }, { 2.46, 0.33 }, 0.06, 0, 0)
	for i = 0, 3 do -- gill
		brush({ 1.35 + i * 0.13, 0.3 }, { 1.15 + i * 0.13, 0 }, { 1.35 + i * 0.13, -0.3 }, 0.035, 0.05, 0.3)
	end
	for i = 0, 5 do -- water torn off its back
		local x = 1.8 - i * 0.9
		brush({ x, 0.55 }, { x - 0.6, 0.85 }, { x - 1.4, 0.72 }, 0.04, 0.1, 0.8)
	end
end

-- A lion's head with its mane blown back: the guardian that eats fire.
function DRAW.lion(brush)
	for ring = 0, 2 do -- mane, the outer locks first
		for i = 0, 12 do
			local t = i / 12
			local y = 0.75 - t * 1.5
			local long = (3.9 - ring * 1.15) * (1 - math.abs(t - 0.5) * 0.5)
			local from = 2.35 + ring * 0.15 - math.abs(t - 0.5) * 0.5
			local curl = if i % 2 == 0 then 0.22 else -0.22
			brush(
				{ from, y * 0.8 },
				{ from - long * 0.5, y + curl },
				{ from - long, y * 0.85 - curl },
				0.12,
				0.12 + ring * 0.05,
				1
			)
		end
	end
	brush({ 1.8, 0.2 }, { 2.9, 0.75 }, { 3.7, 0.18 }, 0.36, 0.5, 0.4, 0.3, 0.45) -- brow and nose
	brush({ 2.1, -0.25 }, { 2.7, -0.75 }, { 3.5, -0.68 }, 0.2, 0.5, 0.4, 0.3, 0.45) -- jaw
	brush({ 2.3, -0.15 }, { 2.9, -0.1 }, { 3.5, -0.3 }, 0.14, 0, 0.1) -- fire in its mouth
	brush({ 2.75, 0.42 }, { 2.9, 0.52 }, { 3.12, 0.36 }, 0.07, 0, 0) -- eye
	brush({ 2.5, 0.62 }, { 2.9, 0.78 }, { 3.25, 0.5 }, 0.06, 0.1, 0.4)
	brush({ 3.45, 0.22 }, { 3.7, 0.25 }, { 3.75, 0 }, 0.09, 0.2, 0.4)
	for i = 0, 3 do
		local x = 2.85 + i * 0.22
		brush({ x, 0.08 }, { x, -0.08 }, { x - 0.02, -0.26 - (if i == 2 then 0.12 else 0) }, 0.05, 0, 0, 0.6, 0.2)
		brush({ x - 0.12, -0.6 }, { x - 0.1, -0.5 }, { x - 0.12, -0.36 }, 0.045, 0, 0, 0.6, 0.2)
	end
end

-- Bats break away from the rim, small far back and large at the blade.
function DRAW.bats(brush)
	for i = 0, 6 do
		local t = i / 6
		local x, y = -3.5 + t * 6.7, 0.1 + sin(i * 2.4) * 0.3
		local size = 0.42 + t * 0.5
		local lift = sin(i * 1.7) * 0.25
		for side = -1, 1, 2 do
			local tip = { x + side * size * 0.95 - 0.1, y + size * (0.42 + lift * side) }
			for f = 0, 3 do -- skin between the fingers
				local s = f / 3
				local low = { x + side * size * (0.9 - s * 0.6), y - size * (0.15 + s * 0.28) }
				brush(
					{ x + side * size * 0.3, y + size * 0.42 },
					{ (tip[1] + low[1]) / 2, y + size * 0.25 },
					low,
					0.1 * size,
					0.15,
					0.7,
					0.4
				)
			end
			brush({ x, y + 0.05 }, { x + side * size * 0.45, y + size * 0.75 }, tip, 0.07 * size, 0, 0.15)
			brush(
				{ x + side * 0.05, y + 0.12 },
				{ x + side * 0.08, y + size * 0.3 },
				{ x + side * size * 0.13, y + size * 0.42 },
				0.05 * size,
				0,
				0.1
			)
		end
		brush({ x, y + size * 0.28 }, { x, y }, { x - 0.03, y - size * 0.35 }, 0.13 * size, 0.1, 0.5)
	end
	brush({ -3.8, 0.5 }, { 0.5, 1.05 }, { 3.9, 0.45 }, 0.05, 0, 0.4)
end

-- Butterfly wings side by side: dark panes in bright veins, an eye on each.
function DRAW.moth(brush)
	for i = 0, 3 do
		local t = i / 3
		local x, size = -2.5 + t * 5.2, 0.75 + t * 0.25
		for f = 0, 8 do -- panes
			local s = f / 8
			local angle, long = rad(172 + s * 100), size * (1.7 - s * 0.5)
			local root = { x + 0.75, 0.72 }
			brush(
				root,
				polar(root, angle + 0.12, long * 0.6, long * 0.55),
				polar(root, angle, long, long * 0.95),
				0.15,
				0.3,
				0.85,
				0.35,
				0.65
			)
		end
		for f = 0, 6 do -- veins
			local angle, long = rad(176 + f * 15), size * (1.62 - f * 0.07)
			local root = { x + 0.75, 0.72 }
			brush(
				root,
				polar(root, angle + 0.12, long * 0.6, long * 0.55),
				polar(root, angle, long, long * 0.95),
				0.028,
				0,
				0.1
			)
		end
		arc(brush, x - 0.3, 0.12, 0.2 * size, 0, math.pi * 2, 0.045, 0)
		brush({ x - 0.38, 0.12 }, { x - 0.3, 0.16 }, { x - 0.2, 0.12 }, 0.08, 0, 0.1)
		brush({ x + 0.95, 0.6 }, { x + 0.1, 1.05 }, { x - 0.95, 0.78 }, 0.075, 0, 0.3)
	end
end

-- Threads strung from one end of the cut to the other, tied across by sagging ones.
function DRAW.web(brush)
	for i = 0, 6 do
		local y = 0.9 - i * 0.3
		brush({ -3.95, y * 0.3 }, { 0, y * 1.35 }, { 3.95, y * 0.15 }, 0.035, 0.1, 0.1, 0.25, 0.2)
	end
	for i = 0, 14 do
		local x = -3.5 + i * 0.5
		local tall = (1 - (x / 4.1) ^ 2) * 0.9 + 0.08
		for k = 0, 3 do -- each tie hangs in four small arcs
			local a, b = tall - k * tall * 0.5, tall - (k + 1) * tall * 0.5
			brush({ x, a }, { x - 0.17, (a + b) / 2 }, { x, b }, 0.026, 0, 0.15, 0.2, 0.2)
			if (i + k) % 3 == 0 then -- dew
				brush({ x - 0.05, a }, { x, a }, { x + 0.06, a }, 0.075, 0, 0)
			end
		end
	end
end

-- Overlapping plates of bronze, still molten at their seams, with drops thrown off the rim.
function DRAW.plates(brush)
	for i = 0, 15 do
		local t = i / 15
		local x, tall = -3.3 + t * 6.6, 0.3 + sin(t * 2.6) * 0.42
		brush({ x - 0.25, tall }, { x + 0.35, tall * 0.2 }, { x - 0.3, -tall }, 0.24, 0.55, 0.9, 0.3, 0.45)
		brush({ x - 0.02, tall }, { x + 0.55, tall * 0.2 }, { x - 0.05, -tall }, 0.055, 0, 0.35)
	end
	brush({ -3.9, 0.25 }, { 0.5, 1.15 }, { 3.95, 0.1 }, 0.1, 0, 0.1, 0.4, 0.7)
	for i = 0, 8 do
		local x = -2.8 + i * 0.72
		brush(
			{ x, -0.35 - (i % 3) * 0.1 },
			{ x - 0.1, -0.6 },
			{ x - 0.3, -0.75 - (i % 2) * 0.18 },
			0.06,
			0,
			0.5,
			0.3,
			0.7
		)
	end
end

-- A plaited rope with the sun caught in its noose at the head.
function DRAW.rope(brush)
	for i = 0, 24 do
		local x = -3.8 + i * 0.235
		local y = 0.12 * sin(i * 0.35)
		brush({ x - 0.22, y - 0.2 }, { x, y + 0.02 }, { x + 0.22, y + 0.2 }, 0.1, 0.5, 0.35, 0.3, 0.5)
		brush({ x - 0.22, y + 0.2 }, { x, y + 0.02 }, { x + 0.2, y - 0.2 }, 0.075, 0.05, 0.3, 0.3, 0.5)
	end
	for i = 0, 6 do -- loose strands
		local x = -3.2 + i * 0.8
		brush({ x + 0.5, 0.15 }, { x, 0.55 }, { x - 0.6, 0.5 + (i % 2) * 0.2 }, 0.03, 0.1, 0.8)
	end
	for i = 0, 15 do -- the sun
		local a = i / 16 * math.pi * 2
		local long = if i % 2 == 0 then 0.95 else 0.75
		brush(
			polar({ 3, 0 }, a, 0.4, 0.4),
			polar({ 3, 0 }, a + 0.14, 0.62, 0.62),
			polar({ 3, 0 }, a, long, long),
			0.075,
			0,
			0.5
		)
	end
	for i = 0, 3 do
		brush({ 2.58, 0.24 - i * 0.16 }, { 3, 0.3 - i * 0.2 }, { 3.42, 0.24 - i * 0.16 }, 0.17, 0, 0, 0.2, 0.3)
	end
	arc(brush, 3, 0, 0.5, 0, math.pi * 2, 0.06, 0.45)
end

-- Seven gates in a row, each larger than the last, light standing in their doors.
function DRAW.veils(brush)
	for i = 0, 6 do -- seven veils, each let go a little later than the last
		local start, y = 3.9 - i * 0.28, 0.72 - i * 0.2
		local wave = 0.2 + i * 0.03
		local last = { start, y * 0.35 }
		for k = 1, 4 do -- one long S of cloth, thinner toward its end
			local t = k / 4
			local x = start - t * (5.4 + (i % 3) * 0.7)
			local at = { x, y * (0.45 + t * 0.55) + sin(t * 6.2 + i * 1.1) * wave * t }
			local swell = { (last[1] + at[1]) / 2, (last[2] + at[2]) / 2 + cos(t * 5 + i) * wave * 0.5 }
			local wide = 0.17 * (1.15 - t)
			brush(last, swell, at, wide, 0.12 + t * 0.45, 0.2 + t * 0.5, 0.35, 0.4)
			brush(
				{ last[1], last[2] + wide * 0.8 },
				{ swell[1], swell[2] + wide * 0.8 },
				{ at[1], at[2] + wide * 0.6 },
				0.025,
				0,
				0.15
			) -- light on its hem
			last = at
		end
	end
	for i = 0, 9 do -- stars caught in the cloth
		local x, y = -2.8 + i * 0.62, sin(i * 2.4) * 0.6
		brush({ x - 0.09, y }, { x, y }, { x + 0.09, y }, 0.035, 0, 0)
		brush({ x, y - 0.13 }, { x, y }, { x, y + 0.13 }, 0.03, 0, 0)
	end
end

-- The thunder drums, linked by lightning.
function DRAW.storm(brush)
	for i = 0, 6 do -- thunderheads rolling back from the hammer
		local t = i / 6
		local x, r = -3.1 + t * 5.9, 0.26 + t * 0.2
		local y = 0.36 + sin(i * 2.1) * 0.1
		brush({ x + r * 1.6, y - 0.42 }, { x, y - 0.3 }, { x - r * 2.6, y - 0.14 }, r * 0.7, 0.55, 0.95, 0.4, 0.3)
		for k = 0, 1 do -- the curl: a wave folding over itself
			local a = 2.6 - k * 1.5
			local from, to = r * (1 - k * 0.22), r * (0.78 - k * 0.28)
			brush(
				polar({ x, y }, a, from, from),
				polar({ x, y }, a - 0.8, from * 1.2, from * 1.2),
				polar({ x, y }, a - 1.6, to, to),
				0.1 - k * 0.02,
				0.3,
				0.12
			)
		end
	end
	local function bolt(x0: number, y0: number, x1: number, y1: number, joints: number, wide: number, seed: number)
		local last = { x0, y0 }
		for k = 1, joints do
			local t = k / joints
			local off = if k == joints then 0 else (if k % 2 == 0 then 1 else -1) * (0.14 + 0.1 * sin(seed + k * 2.6))
			local at = { x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + off }
			brush(
				last,
				{ (last[1] + at[1]) / 2, (last[2] + at[2]) / 2 },
				at,
				wide * (1.1 - t * 0.8),
				0,
				0.08,
				0.06,
				0.5
			)
			last = at
		end
	end
	bolt(3.9, 0.02, -3.8, -0.2, 11, 0.085, 1) -- the stroke itself, and what forks from it
	for i = 0, 5 do
		local x = 3 - i * 1.05
		bolt(x, -0.06, x - 1.2, if i % 2 == 0 then -0.85 else 0.75, 5, 0.045, i * 3)
	end
end

-- The night boat: a hull that curls up into lotus flowers, oars out, the sun standing amidships.
function DRAW.boat(brush)
	for i = 0, 3 do -- planks
		local d = i * 0.13
		brush(
			{ -3.5 + i * 0.25, 0.18 - d },
			{ 0, -0.75 - d },
			{ 3.45 - i * 0.25, 0.22 - d },
			0.12,
			0.1 + i * 0.17,
			0.15 + i * 0.17,
			0.25,
			0.4
		)
	end
	for side = -1, 1, 2 do -- stems and flowers
		local x = side * 3.4
		brush({ side * 3, 0 }, { side * 3.75, 0.2 }, { x, 0.62 }, 0.09, 0.05, 0.2)
		for k = -2, 2 do
			brush({ x, 0.55 }, { x + k * 0.16, 0.72 }, { x + k * 0.2, 0.98 - math.abs(k) * 0.1 }, 0.07, 0, 0.4)
		end
	end
	for i = 0, 10 do -- oars and the water they throw
		local x = -2.4 + i * 0.48
		brush({ x, -0.3 }, { x - 0.12, -0.65 }, { x - 0.3, -0.98 }, 0.035, 0.05, 0.5)
	end
	for i = 0, 3 do
		brush({ -0.42, 0.33 - i * 0.15 }, { 0, 0.42 - i * 0.2 }, { 0.42, 0.33 - i * 0.15 }, 0.16, 0, 0, 0.2, 0.3)
	end
	arc(brush, 0, 0.12, 0.62, -0.1, math.pi + 0.1, 0.045, 0.2)
	for i = 0, 8 do
		local a = i / 8 * math.pi
		brush(
			polar({ 0, 0.12 }, a, 0.68, 0.6),
			polar({ 0, 0.12 }, a, 1, 0.75),
			polar({ 0, 0.12 }, a, 1.5, 0.88),
			0.045,
			0,
			0.8
		)
	end
end

-- A growing bough: bark, twigs and leaves, thickest where it began.
function DRAW.branch(brush)
	for i = 0, 2 do
		brush(
			{ -3.95, -0.1 + i * 0.12 },
			{ -0.5, 0.35 - i * 0.12 },
			{ 3.9, 0.05 + i * 0.03 },
			0.15 - i * 0.03,
			0.75 - i * 0.25,
			0.4,
			0.8,
			0.15
		)
	end
	local function leaf(x: number, y: number, angle: number, long: number)
		local root = { x, y }
		brush(
			root,
			polar(root, angle + 0.35, long * 0.55, long * 0.55),
			polar(root, angle, long, long),
			long * 0.27,
			0.3,
			0.6,
			0.55,
			0.5
		)
		brush(
			root,
			polar(root, angle + 0.35, long * 0.5, long * 0.5),
			polar(root, angle, long * 0.92, long * 0.92),
			0.022,
			0,
			0.05
		)
	end
	for i = 0, 15 do
		local t = i / 15
		local side = if i % 2 == 0 then 1 else -1
		local x, y = -3.3 + t * 6.7, 0.02 + sin(t * 3) * 0.13
		local angle = rad(if side > 0 then 58 else -55)
		local tip = polar({ x, y }, angle, 0.5, 0.5)
		brush({ x, y }, { x + 0.2, y + side * 0.15 }, tip, 0.045, 0.4, 0.4)
		leaf(tip[1], tip[2], angle - 0.5, 0.42)
		leaf(tip[1], tip[2], angle + 0.5, 0.36)
		leaf(x + 0.22, y + side * 0.18, angle * 0.4, 0.4)
	end
	leaf(3.4, 0.1, 0.1, 0.55)
end

-- Seven clean bands and the drops that carry them.
function DRAW.rainbow(brush)
	for i = 0, 6 do
		local y = 0.85 - i * 0.24
		brush({ -3.95, y * 0.5 }, { 0, y + 0.12 }, { 3.95, y * 0.7 }, 0.15, i / 7 + 0.02, i / 7 + 0.02, 0.35, 0.3)
	end
end

-- A band of runes between two lines.
function DRAW.runes(brush)
	local SIGNS = { -- strokes in a box 0..1 wide, -1..1 high
		{ { 0.2, -1, 0.2, 1 }, { 0.2, 1, 0.9, 0.4 }, { 0.2, 0.3, 0.9, -0.3 } },
		{ { 0.5, -1, 0.5, 1 }, { 0.5, 0, 0, 1 }, { 0.5, 0, 1, 1 } },
		{ { 0.1, -1, 0.1, 1 }, { 0.9, -1, 0.9, 1 }, { 0.1, 0.5, 0.9, -0.3 } },
		{ { 0.5, -1, 0.5, 1 }, { 0.5, 1, 0, 0.4 }, { 0.5, 1, 1, 0.4 } },
		{ { 0.2, -1, 0.2, 1 }, { 0.2, 0.6, 0.9, 0 }, { 0.9, 0, 0.2, -0.6 } },
		{ { 0.5, 1, 0, 0.1 }, { 0, 0.1, 1, -0.9 }, { 0.5, 1, 1, 0.1 }, { 1, 0.1, 0, -0.9 } },
		{ { 0.9, 1, 0.2, 0.3 }, { 0.2, 0.3, 0.9, -0.3 }, { 0.9, -0.3, 0.2, -1 } },
	}
	for i = 0, 10 do
		local t = i / 10
		local tall = 0.36 + t * 0.2
		local x = -3.6 + i * 0.66
		for _, s in SIGNS[i % #SIGNS + 1] do
			local a, b = { x + s[1] * 0.42, s[2] * tall }, { x + s[3] * 0.42, s[4] * tall }
			brush(a, { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }, b, 0.062, 0, 0.12, 0.2, 0.15)
		end
	end
	for side = -1, 1, 2 do
		brush({ -3.95, side * 0.5 }, { 0, side * 0.95 }, { 3.95, side * 0.7 }, 0.045, 0.1, 0.05, 0.3, 0.6)
		brush({ -3.6, side * 0.62 }, { 0, side * 1.08 }, { 3.8, side * 0.85 }, 0.02, 0.4, 0.3)
	end
end

-- Daylight streaming inward off the rim, long and short beams.
function DRAW.rays(brush)
	for i = 0, 52 do -- soft shafts that bend back like light through leaves, no two as long
		local t = i / 52
		local x = -3.5 + t * 7.2
		local long = (0.55 + 1.1 * (i * 0.618 % 1)) * (0.45 + 0.55 * sin(0.3 + t * 2.5))
		local wide = 0.06 + 0.09 * (i * 0.382 % 1)
		brush({ x, 0.8 }, { x - 0.1, 0.8 - long * 0.5 }, { x - 0.75, 0.8 - long }, wide, 0.15, 0.95, 0.45, 0.05)
	end
	brush({ -3.95, 0.45 }, { 0.3, 1.1 }, { 3.95, 0.6 }, 0.13, 0, 0, 0.35, 0.6)
end

-- The burning sword of the fire giant: a dark blade in the cut, the fire standing off its back.
function DRAW.inferno(brush)
	for i = 0, 26 do -- tongues of fire, the long ones first
		local t = i / 26
		local x = 3.3 - t * 6.4
		local long = (if i % 3 == 0 then 1.5 else 1) * (0.6 + 0.5 * sin(t * 2.8))
		local curl = if i % 2 == 0 then 0.2 else -0.05
		brush({ x, 0.45 }, { x - 0.1 + curl, 0.45 - long * 0.55 }, { x - 0.75, 0.5 - long }, 0.15, 0.05, 1, 0.9, 0.25)
	end
	brush({ -3.9, 0.35 }, { 0.5, 0.72 }, { 3.98, 0.42 }, 0.24, 0.95, 0.85, 0.3, 0.6) -- blade
	brush({ -3.8, 0.55 }, { 0.5, 1.02 }, { 3.98, 0.5 }, 0.07, 0, 0, 0.35, 0.6) -- its edge
	for i = 0, 7 do -- cracks of heat in it
		local x = -2.6 + i * 0.75
		brush({ x, 0.75 }, { x + 0.12, 0.6 }, { x + 0.02, 0.45 }, 0.03, 0, 0.2)
	end
end

-- The walls of the labyrinth: one long key pattern, closing in toward the head, with the bull's horns before it.
function DRAW.maze(brush)
	local function wall(a: { number }, b: { number }, wide: number, heat: number)
		brush(a, { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }, b, wide, heat, heat + 0.2, 0.9, 0.5)
	end
	brush({ -3.9, 0.55 }, { 0, 0.98 }, { 3.9, 0.55 }, 0.12, 0, 0, 0.35, 0.6)
	brush({ -3.6, -0.75 }, { 0, -0.62 }, { 3, -0.72 }, 0.08, 0.3, 0.6, 0.4, 0.6)
	for i = 0, 6 do
		local x, big = -3.3 + i * 0.86, 0.5 + 0.5 * i / 6
		local top, low = 0.62 * big, -0.62 * big
		local wide, heat = 0.05 + 0.04 * big, 0.65 - 0.4 * i / 6
		wall({ x, low }, { x, top }, wide, heat)
		wall({ x, top }, { x + 0.62, top }, wide, heat)
		wall({ x + 0.62, top }, { x + 0.62, low * 0.45 }, wide, heat)
		wall({ x + 0.62, low * 0.45 }, { x + 0.24, low * 0.45 }, wide, heat)
		wall({ x + 0.24, low * 0.45 }, { x + 0.24, top * 0.35 }, wide, heat)
		wall({ x, low }, { x + 0.86, low }, wide, heat + 0.1)
	end
	brush({ 2.75, 0.1 }, { 3.35, 0.95 }, { 3.98, 0.85 }, 0.17, 0.05, 0, 0.5, 0.25) -- horns
	brush({ 2.75, -0.1 }, { 3.35, -0.95 }, { 3.98, -0.8 }, 0.17, 0.15, 0.05, 0.5, 0.25)
end

-- The border that one arrow drew: ridge behind ridge in ink, and the arrow's light running over all of them.
function DRAW.border(brush)
	for layer = 0, 2 do
		local base, x = 0.25 - layer * 0.38, -3.7 + layer * 0.35
		for i = 0, 6 do
			local long = 0.8 + 0.35 * ((i + layer * 2) * 0.618 % 1)
			local high = base + 0.12 + 0.5 * ((i * 0.382 + layer * 0.3) % 1)
			local heat = 0.35 + layer * 0.25
			brush(
				{ x, base - 0.15 },
				{ x + long * 0.42, high + 0.12 },
				{ x + long, base - 0.1 },
				0.09,
				heat,
				heat,
				0.3,
				0.5
			)
			for j = 1, 3 do -- the hill under its ridge, contour in contour
				local k = 1 - j * 0.24
				local mid, low = x + long * 0.45, base - 0.13
				local top = low + (high + 0.2 - low) * k
				brush(
					{ mid - long * 0.45 * k, low },
					{ mid, top },
					{ mid + long * 0.5 * k, low },
					0.09,
					heat + 0.1 * j,
					1,
					0.5,
					0.5
				)
			end
			brush(
				{ x - 0.2, base - 0.2 },
				{ x + 0.4, base - 0.13 },
				{ x + 1.1, base - 0.22 },
				0.07,
				heat + 0.2,
				1,
				0.3,
				0.5
			) -- mist
			x += long * 0.88
		end
	end
	brush({ -3.95, 0.5 }, { 0.4, 1.05 }, { 3.98, 0.42 }, 0.15, 0, 0, 0.3, 0.75)
	brush({ -2.6, 0.42 }, { 0.8, 0.82 }, { 3.7, 0.3 }, 0.04, 0.1, 0.4)
	for i = 0, 4 do -- feathers of the arrow
		local x = -3.7 + i * 0.22
		brush({ x, 0.56 }, { x - 0.1, 0.75 }, { x - 0.22, 0.86 }, 0.05, 0.1, 0.5)
	end
end

-- The three weasels that ride one gust: the first knocks you down, the second cuts, the third heals the wound.
function DRAW.weasels(brush)
	for i = 0, 2 do
		local x, y = 1.05 - i * 1.15, 0.52 - i * 0.5
		brush({ x - 3.1, y - 0.12 }, { x - 2, y + 0.42 }, { x - 0.8, y - 0.02 }, 0.13, 0.7, 0.35, 0.2, 0.7) -- tail
		brush({ x - 1.3, y + 0.08 }, { x + 0.5, y + 0.42 }, { x + 2, y }, 0.24, 0.35, 0.2, 0.5, 0.55) -- back
		brush({ x - 1, y - 0.03 }, { x + 0.5, y + 0.2 }, { x + 1.9, y - 0.08 }, 0.1, 0, 0, 0.4, 0.6) -- pale belly
		brush({ x + 1.6, y + 0.07 }, { x + 2.2, y + 0.18 }, { x + 2.85, y - 0.1 }, 0.2, 0.25, 0.1, 0.5, 0.35) -- head
		brush({ x + 1.85, y + 0.14 }, { x + 1.72, y + 0.3 }, { x + 1.58, y + 0.32 }, 0.08, 0.2, 0.4, 0.8, 0.3) -- ear
		brush({ x + 2.22, y + 0.07 }, { x + 2.3, y + 0.1 }, { x + 2.4, y + 0.05 }, 0.045, 1, 1) -- eye
		brush({ x + 1.35, y - 0.05 }, { x + 2, y - 0.3 }, { x + 2.75, y - 0.36 }, 0.06, 0.05, 0, 0.4, 0.4) -- sickle claw
		brush({ x - 0.7, y }, { x - 0.75, y - 0.3 }, { x - 1.4, y - 0.36 }, 0.06, 0.2, 0.5, 0.4, 0.4)
	end
	for i = 0, 9 do -- the gust
		local x, y = -3.8 + (i * 0.618 % 1) * 4, -0.9 + i * 0.19
		brush({ x, y }, { x + 1, y + 0.14 }, { x + 2.2, y + 0.04 }, 0.025, 0.2, 0.7)
	end
end

-- The giant who lost his head and fought on: eyes on his breast, a mouth at his navel, war fire over his shoulders.
function DRAW.giant(brush)
	for i = 0, 24 do
		local t = i / 24
		local x = 3 - t * 6.4
		local long = 0.5 + 0.5 * (i * 0.618 % 1)
		brush({ x, 0.45 }, { x - 0.2, 0.45 + long * 0.4 }, { x - 0.65, 0.4 + long * 0.55 }, 0.14, 0.45, 1, 0.8, 0.2)
	end
	brush({ -3.8, 0 }, { 0, 0.4 }, { 3.6, 0 }, 0.62, 0.95, 0.85, 0.4, 0.5) -- the breast in the dark
	brush({ -3.95, 0.4 }, { 0, 0.92 }, { 3.95, 0.4 }, 0.09, 0, 0, 0.3, 0.6) -- shoulders
	for s = -1, 1, 2 do
		brush({ 0.35 + s * 0.35, 0.3 }, { 0.35 + s * 1.1, 0.72 }, { 0.35 + s * 2, 0.6 }, 0.11, 0.15, 0.5, 0.6, 0.3) -- brow
		brush({ 0.35 + s * 0.5, 0.16 }, { 0.35 + s * 1, 0.46 }, { 0.35 + s * 1.6, 0.28 }, 0.1, 0, 0, 0.3, 0.5) -- eye
		brush({ 0.35 + s * 0.5, 0.15 }, { 0.35 + s * 1.05, 0.05 }, { 0.35 + s * 1.6, 0.27 }, 0.06, 0, 0.2, 0.3, 0.5)
		arc(brush, 0.35 + s * 1.05, 0.22, 0.045, 0, 6.2, 0.05, 0)
		brush({ 0.35 + s * 0.2, 0.12 }, { 0.35 + s * 0.35, -0.12 }, { 0.35 + s * 0.12, -0.2 }, 0.05, 0.4, 0.6)
	end
	brush({ -0.75, -0.72 }, { 0.35, 0.02 }, { 1.45, -0.72 }, 0.1, 0, 0, 0.4, 0.5) -- mouth, roaring
	brush({ -0.75, -0.76 }, { 0.35, -0.98 }, { 1.45, -0.76 }, 0.09, 0.1, 0.1, 0.4, 0.5)
	for i = 0, 6 do
		local t = (i - 3) / 3
		local x, top = 0.35 + t * 0.72, -0.38 - t * t * 0.17
		local long = if i == 1 or i == 5 then 0.3 else 0.14
		brush({ x, top }, { x, top - long * 0.5 }, { x + 0.02, top - long }, 0.08, 0, 0.1, 0.7, 0.2)
	end
end

-- The nine eyes of the beast that knows every spirit by name, opening one after the other.
function DRAW.eyes(brush)
	local AT = {
		{ 2.75, 0.02, 0.92 },
		{ 1.2, 0.36, 0.62 },
		{ 1.05, -0.42, 0.56 },
		{ -0.15, 0.02, 0.6 },
		{ -1.1, 0.46, 0.44 },
		{ -1.2, -0.38, 0.46 },
		{ -2.1, 0.06, 0.4 },
		{ -2.85, 0.34, 0.28 },
		{ -3.05, -0.2, 0.26 },
	}
	for i, e in AT do
		local x, y, s = e[1], e[2], e[3]
		local dim = 0.05 * (i - 1)
		brush({ x - s, y }, { x, y + s * 1.05 }, { x + s, y + s * 0.1 }, 0.17 * s, dim, 0, 0.3, 0.5)
		brush({ x - s, y }, { x, y - s * 0.95 }, { x + s, y + s * 0.1 }, 0.1 * s, 0.1 + dim, 0.2, 0.3, 0.5)
		arc(brush, x, y, 0.3 * s, 0, 6.25, 0.17 * s, 0.55)
		arc(brush, x, y, 0.09 * s, 0, 6.25, 0.13 * s, 0)
		for j = 0, 4 do -- lashes of light
			local a = rad(40 + j * 25)
			brush(
				polar({ x, y }, a, s * 0.75, s * 0.62),
				polar({ x, y }, a + 0.1, s * 0.9, s * 0.8),
				polar({ x, y }, a + 0.3, s * 1.08, s * 0.95),
				0.05 * s,
				0.2,
				0.9
			)
		end
	end
	brush({ -3.95, 0.62 }, { 0, 1.1 }, { 3.9, 0.72 }, 0.06, 0, 0.1, 0.3, 0.6)
	brush({ -3.8, -0.55 }, { 0, -0.98 }, { 3.6, -0.75 }, 0.04, 0.3, 0.6, 0.3, 0.6)
end

-- Scylla's dogs: three long necks out of the surf, jaws open, the biggest in front.
function DRAW.hounds(brush)
	for i = 0, 11 do -- surf they rise from
		local x, y = -3.8 + i * 0.3, -0.8 + (i * 0.618 % 1) * 1.5
		brush({ x, y }, { x + 0.7, y + 0.25 }, { x + 1.7, y + 0.1 }, 0.06, 0.6, 0.9, 0.3, 0.4)
	end
	for i, d in { { 0.2, 0.52, 0.72 }, { 0.9, -0.55, 0.72 }, { 1.95, 0.05, 1 } } do
		local x, y, s = d[1], d[2], d[3]
		local function at(a: number, b: number): { number }
			return { x + a * s, y + b * s }
		end
		brush({ -3.4 + i * 0.3, y * 0.4 }, { x - 1.3 * s, y + 0.35 * s }, at(0.35, 0.05), 0.34 * s, 0.75, 0.4, 0.3, 0.7) -- neck
		brush({ -2.8 + i * 0.3, y * 0.4 + 0.15 }, { x - 1.1 * s, y + 0.52 * s }, at(0.2, 0.26), 0.06 * s, 0.1, 0.05)
		brush(at(0, 0.12), at(0.9, 0.42), at(1.95, 0.24), 0.23 * s, 0.35, 0.15, 0.6, 0.35) -- upper jaw
		brush(at(0.1, -0.1), at(0.8, -0.32), at(1.6, -0.5), 0.13 * s, 0.4, 0.2, 0.5, 0.35) -- lower jaw
		brush(at(0.2, 0.28), at(-0.05, 0.6), at(-0.5, 0.62), 0.15 * s, 0.25, 0.6, 0.8, 0.3) -- ear
		brush(at(0.72, 0.33), at(0.84, 0.4), at(1, 0.33), 0.07 * s, 0, 0) -- eye
		for j = 0, 4 do
			local a = 0.9 + j * 0.23
			local long = if j == 3 then 0.32 else 0.18
			brush(at(a, 0.16), at(a + 0.03, 0.05), at(a, 0.16 - long), 0.07 * s, 0, 0, 0.7, 0.15)
			brush(
				at(a - 0.15, -0.27 - j * 0.05),
				at(a - 0.13, -0.15),
				at(a - 0.14, -0.08 - j * 0.03),
				0.06 * s,
				0,
				0,
				0.7,
				0.15
			)
		end
	end
	brush({ -3.9, 0.45 }, { -0.5, 1.08 }, { 2.8, 0.75 }, 0.06, 0, 0.2, 0.3, 0.6)
end

-- One end of the club kills and the other gives life back: bare thorns behind, leaves before, three spirals between.
function DRAW.cauldron(brush)
	brush({ -3.95, 0.1 }, { -1.8, 0.45 }, { 0.2, 0 }, 0.13, 0.9, 0.7, 0.3, 0.6) -- the dead branch
	for i = 0, 9 do
		local x, side = -3.5 + i * 0.32, if i % 2 == 0 then 1 else -1
		local long = 0.4 + 0.06 * i
		brush(
			{ x, 0.2 },
			{ x - 0.05, 0.2 + side * long * 0.8 },
			{ x - 0.45, 0.15 + side * long * 1.2 },
			0.075,
			0.8,
			0.3,
			0.7,
			0.15
		)
	end
	brush({ -0.2, 0 }, { 1.9, 0.4 }, { 3.95, -0.05 }, 0.09, 0.2, 0.1, 0.3, 0.5) -- the living one
	for i = 0, 13 do
		local x, side = 0.5 + i * 0.25, if i % 2 == 0 then 1 else -1
		local long = 0.72 - 0.03 * i
		local tip = { x + 0.42, 0.18 + side * long }
		brush({ x, 0.18 }, { x + 0.02, 0.18 + side * long * 0.7 }, tip, 0.17, 0.3, 0.6, 0.4, 0.5)
		brush({ x, 0.18 }, { x + 0.07, 0.18 + side * long * 0.6 }, tip, 0.025, 0, 0)
	end
	for i = 0, 2 do -- triskele: three arms that each curl up into a spiral
		local a = rad(90 + i * 120)
		local last = { 0.05, 0.05 }
		for j = 1, 9 do
			local r = 0.36 - j * 0.036
			local spot = polar({ 0.05 + math.cos(a) * 0.36, 0.05 + sin(a) * 0.36 }, a + math.pi + j * 0.85, r, r)
			brush(last, { (last[1] + spot[1]) / 2, (last[2] + spot[2]) / 2 }, spot, 0.075, 0, 0, 0.9, 0.5)
			last = spot
		end
	end
	brush({ -3.9, 0.6 }, { 0, 1.1 }, { 3.95, 0.6 }, 0.08, 0, 0, 0.3, 0.6)
end

-- The spear that enters as one point and opens into thirty barbs.
function DRAW.barbs(brush)
	for i = 0, 14 do
		local t = i / 14
		local x = 3 - t * 5.6
		local long = 0.3 + 0.72 * sin(0.25 + t * 2.3)
		for side = -1, 1, 2 do
			brush(
				{ x, 0.04 * side },
				{ x - 0.35, side * long * 0.35 },
				{ x - 1.15, side * long },
				0.105,
				0.15,
				0.75,
				0.5,
				0.2
			)
			brush(
				{ x - 0.75, side * long * 0.6 },
				{ x - 0.75, side * long * 0.85 },
				{ x - 0.5, side * long },
				0.045,
				0.3,
				0.7,
				0.5,
				0.2
			)
		end
	end
	brush({ -3.95, 0 }, { 0.5, 0.05 }, { 3.98, 0 }, 0.17, 0.1, 0, 0.3, 0.75)
	brush({ -3.3, 0 }, { 0, 0.03 }, { 3.2, 0 }, 0.04, 0.9, 0.7)
	for i = 0, 7 do -- blood thrown off it
		local x, side = -3.4 + i * 0.7, if i % 2 == 0 then 1 else -1
		brush({ x, side * 0.75 }, { x + 0.2, side * 0.9 }, { x + 0.48, side * 0.86 }, 0.05, 0.4, 0.8, 0.6, 0.7)
	end
end

-- Fafnir: horned head and open jaws, scales down the neck, a wing thrown back and the fire he breathes.
function DRAW.dragon(brush)
	for i = 0, 5 do -- wing, finger by finger
		local t = i / 5
		brush(
			{ -0.3, 0.2 },
			{ -0.9 - t * 0.9, 0.98 - t * 0.12 },
			{ -1.7 - t * 2, 0.96 - t * 0.85 },
			0.16,
			0.5,
			0.95,
			0.5,
			0.5
		)
		brush({ -0.3, 0.22 }, { -0.9 - t * 0.9, 1.02 - t * 0.12 }, { -1.7 - t * 2, 0.98 - t * 0.85 }, 0.035, 0, 0.3)
	end
	brush({ -3.95, -0.5 }, { -1, -0.75 }, { 1.7, 0.1 }, 0.36, 0.85, 0.6, 0.15, 0.75) -- body
	brush({ -3.6, -0.62 }, { -0.8, -0.95 }, { 1.7, -0.12 }, 0.08, 0.05, 0.05, 0.3, 0.6)
	for i = 0, 13 do -- scales
		local t = i / 13
		local x = -2.3 + t * 3.5
		local y = -0.55 + t * t * 0.62
		brush({ x, y + 0.12 }, { x + 0.13, y }, { x + 0.02, y - 0.12 }, 0.035, 0.1, 0.3)
		brush({ x, y + 0.2 }, { x - 0.1, y + 0.36 }, { x - 0.28, y + 0.42 }, 0.07, 0.3, 0.7, 0.7, 0.2) -- crest
	end
	brush({ 1.1, 0.12 }, { 2.3, 0.6 }, { 3.5, 0.24 }, 0.26, 0.5, 0.25, 0.6, 0.35) -- upper jaw
	brush({ 1.4, -0.14 }, { 2.2, -0.42 }, { 3.05, -0.55 }, 0.14, 0.5, 0.25, 0.5, 0.35) -- lower jaw
	brush({ 1.5, 0.35 }, { 0.9, 0.78 }, { 0.1, 0.72 }, 0.1, 0.05, 0.3, 0.6, 0.2) -- horns
	brush({ 1.7, 0.42 }, { 1.3, 0.95 }, { 0.6, 1 }, 0.09, 0, 0.3, 0.6, 0.2)
	brush({ 2.12, 0.4 }, { 2.28, 0.46 }, { 2.48, 0.36 }, 0.065, 0, 0) -- eye
	for i = 0, 6 do
		local x = 2 + i * 0.2
		local long = if i == 5 then 0.32 else 0.19
		brush({ x, 0.17 }, { x + 0.02, 0.05 }, { x - 0.02, 0.17 - long }, 0.06, 0, 0, 0.7, 0.15)
		if i < 5 then
			brush(
				{ x - 0.1, -0.36 - i * 0.03 },
				{ x - 0.1, -0.24 },
				{ x - 0.06, -0.17 - i * 0.03 },
				0.05,
				0,
				0,
				0.7,
				0.15
			)
		end
	end
	for i = 0, 6 do -- fire
		local y = -0.3 + i * 0.07
		brush({ 1.9, -0.1 }, { 2.9, y }, { 3.98, -0.75 + i * 0.22 }, 0.12, 0, 0.6, 0.4, 0.7)
	end
end

-- The egg broken open: stars and drifting light above, mountains below, and between them the seam the axe cut.
function DRAW.heaven(brush)
	for i = 0, 6 do -- the clear part, going up
		local y = 0.3 + i * 0.1
		brush(
			{ -3.7 + i * 0.12, y - 0.2 },
			{ 0.2, y + 0.2 },
			{ 3.8 - i * 0.2, y - 0.15 },
			0.13,
			0.7 + i * 0.04,
			1,
			0.3,
			0.5
		)
	end
	for i = 0, 25 do -- stars
		local x, y = -3.2 + (i * 0.618 % 1) * 6.4, 0.32 + (i * i * 0.7071 % 1) * 0.55
		local s = 0.05 + 0.09 * (i * 0.755 % 1)
		brush({ x - s, y }, { x, y }, { x + s, y }, 0.035, 0, 0)
		brush({ x, y - s * 1.6 }, { x, y }, { x, y + s * 1.6 }, 0.035, 0, 0)
	end
	for layer = 0, 4 do -- the heavy part, sinking: bed under bed of rock
		local y, half = -0.16 - layer * 0.17, 3.5 - layer * 0.5
		local x = -half
		local i = layer
		while x < half do
			local long = 0.5 + 0.6 * (i * 0.618 % 1)
			local drop = 0.05 * (i * 0.382 % 1)
			brush(
				{ x, y - drop },
				{ x + long / 2, y - drop - 0.03 },
				{ x + long, y - drop },
				0.17,
				0.6 + layer * 0.08,
				1,
				1,
				0.5
			)
			brush(
				{ x + 0.04, y - drop + 0.07 },
				{ x + long / 2, y - drop + 0.06 },
				{ x + long, y - drop + 0.02 },
				0.03,
				0.05,
				0.4
			)
			x += long * 0.95
			i += 1
		end
	end
	brush({ -3.98, 0.04 }, { 0, 0.2 }, { 3.98, 0.04 }, 0.16, 0, 0, 0.25, 0.6) -- first light
	brush({ -3.8, 0.7 }, { 0.2, 1.12 }, { 3.9, 0.66 }, 0.05, 0, 0.2, 0.3, 0.6)
end

function Skins.paint(skin: string): Brush.Painting
	return Brush.paint(WIDTH, HEIGHT, false, DRAW[skin])
end

return Skins
