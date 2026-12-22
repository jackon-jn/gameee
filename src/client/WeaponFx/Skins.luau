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
	dyrnwyn = { skin = "hearth", wide = 0.56, last = "ring" }, -- fire from the hilt to the point
	stymph = { skin = "quills", wide = 0.6, last = "dive" }, -- the bronze birds of the lake
	serket = { skin = "scorpion", follow = true, wide = 0.72, last = "bite" },
	yuki = { skin = "frost", wide = 0.6, last = "ring" }, -- the snow woman's breath
	vasilisa = { skin = "skulls", follow = true, wide = 0.55, last = "swarm" },
	noon = { skin = "wheat", wide = 0.62, last = "ring" }, -- the field at noon
	sedna = { skin = "deep", follow = true, wide = 0.62, last = "dive" }, -- whales, and their tails
	destinies = { skin = "signs", wide = 0.55, last = "ring" }, -- what is written on the tablet
	hundred = { skin = "fists", follow = true, wide = 0.66, last = "quake" },
	doji = { skin = "maple", wide = 0.6, bright = true, last = "bite" }, -- the leaves of Mount Oe, and the demon's head
	-- the fourth tree: Quetzalcoatl
	dokkae = { skin = "goblin", wide = 0.6, bright = true, last = "quake" }, -- goblin fire, and the gold it knocks out
	carn = { skin = "shade", follow = true, wide = 0.6, last = "bite" }, -- a shadow with one white edge
	grendel = { skin = "rakes", follow = true, wide = 0.7, last = "bite" }, -- the hand that was torn off
	stag = { skin = "antlers", wide = 0.62, bright = true, last = "ring" }, -- stars caught in the antlers
	oakfell = { skin = "timber", wide = 0.62, last = "quake" }, -- the rings of the great oak
	ankou = { skin = "cart", wide = 0.62, last = "ring" }, -- the cart of the dead and those who walk behind it
	naga = { skin = "globes", follow = true, wide = 0.62, last = "bite" }, -- red globes rising over the river
	calibur = { skin = "vipers", follow = true, wide = 0.66, last = "bite" }, -- the two serpents of its hilt
	gungnir = { skin = "hunt", follow = true, wide = 0.7, last = "bite" }, -- the Wild Hunt
	quetz = { skin = "plumed", follow = true, wide = 0.72, last = "bite" }, -- the Feathered Serpent
	-- the fifth tree: Ruyi Jingu Bang
	kalevi = { skin = "planks", wide = 0.56, last = "quake" }, -- planks swung on edge, splintering
	kappa = { skin = "river", wide = 0.62, last = "ring" }, -- the river the kappa lives in
	catsith = { skin = "prowl", follow = true, wide = 0.7, last = "bite" }, -- the black cat itself, leaping
	nemea = { skin = "mane", wide = 0.7, last = "bite" }, -- the mane no blade could cut
	thoth = { skin = "ibis", follow = true, wide = 0.66, last = "ring" }, -- an ibis that trails the scroll it wrote
	rabbit = { skin = "mochi", wide = 0.66, last = "quake" }, -- the moon, and the rice pounded on it
	kronos = { skin = "sands", wide = 0.66, last = "ring" }, -- the wheels of time and their sand
	durandal = { skin = "olifant", wide = 0.62, last = "quake" }, -- the call of Roland's horn
	omukade = { skin = "manyleg", follow = true, wide = 0.66, last = "bite" }, -- the centipede of Mount Mikami
	wukong = { skin = "pillar", wide = 0.7, last = "quake" }, -- the pillar of the sea, on the Monkey King's cloud
	-- the sixth tree: Gan Jiang and Mo Ye
	circe = { skin = "swine", follow = true, wide = 0.62, last = "ring" }, -- the sailors she turned, charging
	skofnung = { skin = "paw", follow = true, wide = 0.64, last = "bite" }, -- the bear that fought for King Hrolf
	sibyl = { skin = "pages", wide = 0.62, last = "ring" }, -- prophecy that burns as it unrolls
	nue = { skin = "nue", wide = 0.66, last = "ring" }, -- the black cloud, its stripes and its snake
	sampo = { skin = "mill", wide = 0.66, last = "quake" }, -- the starry lid turning, flour, salt and gold
	nuada = { skin = "knots", wide = 0.62, last = "ring" }, -- silver strands that weave themselves
	nuhoko = { skin = "brine", wide = 0.66, last = "ring" }, -- the stirred sea, and islands made of drops
	ammit = { skin = "croc", follow = true, wide = 0.68, last = "bite" }, -- the Devourer, jaws first
	kunpeng = { skin = "kunpeng", follow = true, bright = true, wide = 0.7, last = "dive" }, -- a fish at one end, a bird at the other
	moye = { skin = "twins", follow = true, wide = 0.7 }, -- two dragons, one dark and one light
} :: { [string]: Skin }

local WIDTH, HEIGHT = 768, 192

local sin, cos, rad = math.sin, math.cos, math.rad
local polar = Brush.polar
local TWICE = 13 -- radians: a circle drawn round twice, so the joints of the first round are covered
type Stroke = Brush.Stroke

-- A part of a circle, drawn as one line of even width; `from` and `to` in radians.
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

-- Dyrnwyn takes fire: thin tongues that all run from the hilt up to the point, two of them wound around each other.
function DRAW.hearth(brush)
	for i = 0, 17 do
		local t = i / 17
		local x = 3.1 - t * 6
		local long = (0.55 + 0.5 * (i * 0.618 % 1)) * (0.7 + 0.5 * sin(t * 3))
		local bend = if i % 2 == 0 then 0.28 else -0.12
		brush(
			{ x + 0.4, 0.5 },
			{ x - 0.2, 0.55 - long * 0.5 + bend },
			{ x - 1.15, 0.35 - long },
			0.13,
			0.05,
			0.9,
			0.7,
			0.2
		)
	end
	for side = -1, 1, 2 do -- the two flames that climb the blade
		for i = 0, 7 do
			local x = -3.4 + i * 0.85
			local y = 0.42 + 0.05 * i * 0.3
			brush(
				{ x, y },
				{ x + 0.43, y + side * (if i % 2 == 0 then 0.42 else -0.42) },
				{ x + 0.85, y },
				0.05,
				0,
				0,
				0.3,
				0.4
			)
		end
	end
	brush({ -3.95, 0.5 }, { 0.3, 1.1 }, { 3.98, 0.5 }, 0.12, 0, 0, 0.35, 0.6)
end

-- The bronze birds shoot their feathers: every feather is an arrow of its own.
function DRAW.quills(brush)
	for i = 0, 11 do
		local row = i % 3
		local x = 3.7 - (i // 3) * 1.95 - row * 0.62
		local y = 0.55 - row * 0.52 + (i * 0.618 % 1) * 0.1
		local long = 2.1 - row * 0.15
		local function at(t: number, up: number): { number }
			return { x - long * t, y + up }
		end
		brush(at(1, -0.06), at(0.5, 0.05), at(0.08, 0), 0.34, 0.95, 0.55, 0.6, 0.35) -- the vane
		for j = 0, 6 do -- its barbs, swept back
			local t = 0.2 + j * 0.115
			local open = 0.24 * math.sin(math.pi * (0.25 + j * 0.1))
			brush(at(t, 0), at(t + 0.06, open * 0.7), at(t + 0.17, open), 0.075, 0.25, 0.7, 0.6, 0.2)
			brush(at(t, 0), at(t + 0.06, -open * 0.7), at(t + 0.17, -open), 0.075, 0.5, 0.9, 0.6, 0.2)
		end
		brush(at(1.1, -0.06), at(0.5, 0.05), at(-0.04, 0), 0.045, 0, 0, 0.4, 0.4) -- the shaft
		brush(at(0.16, 0), at(0.06, 0.04), at(-0.08, 0), 0.12, 0.05, 0, 0.8, 0.1) -- its bronze point
	end
	brush({ -3.9, 0.72 }, { 0.3, 1.12 }, { 3.9, 0.78 }, 0.06, 0, 0.1, 0.3, 0.6)
end

-- Serket's scorpion runs after the blade: two open pincers in front, the jointed tail arched over its back.
function DRAW.scorpion(brush)
	for i = 0, 4 do -- legs
		for side = -1, 1, 2 do
			local x = 1.55 - i * 0.42
			brush(
				{ x, -0.1 },
				{ x - 0.05, -0.1 + side * 0.55 },
				{ x - 0.55, -0.12 + side * 0.72 },
				0.05,
				0.4,
				0.8,
				0.4,
				0.3
			)
		end
	end
	brush({ -0.6, -0.12 }, { 0.8, 0 }, { 2.15, -0.1 }, 0.32, 0.8, 0.55, 0.5, 0.8) -- body
	for i = 0, 6 do
		local x = -0.3 + i * 0.36
		brush({ x, 0.18 }, { x + 0.12, -0.1 }, { x, -0.38 }, 0.035, 0.05, 0.25)
	end
	for side = -1, 1, 2 do -- pincers
		local y = -0.1
		brush({ 1.9, y + side * 0.12 }, { 2.4, y + side * 0.62 }, { 2.85, y + side * 0.42 }, 0.12, 0.5, 0.35, 0.5, 0.6)
		brush(
			{ 2.75, y + side * 0.46 },
			{ 3.35, y + side * 0.78 },
			{ 3.95, y + side * 0.16 },
			0.17,
			0.3,
			0.02,
			0.8,
			0.2
		)
		brush({ 2.8, y + side * 0.32 }, { 3.25, y + side * 0.2 }, { 3.72, y + side * 0.06 }, 0.1, 0.4, 0.05, 0.8, 0.2)
	end
	local last = { -0.6, -0.1 }
	for i = 1, 8 do -- the tail: back, up and forward again
		local a = rad(200 - i * 21)
		local at = { -1.5 + cos(a) * 1.9 + 1.2, 0.02 + sin(a) * 0.72 }
		brush(last, { (last[1] + at[1]) / 2, (last[2] + at[2]) / 2 + 0.05 }, at, 0.17 - i * 0.008, 0.65, 0.4, 0.9, 0.7)
		brush({ at[1] - 0.06, at[2] + 0.12 }, { at[1], at[2] }, { at[1] - 0.02, at[2] - 0.12 }, 0.03, 0, 0.15)
		last = at
	end
	brush(last, { last[1] + 0.6, last[2] + 0.24 }, { last[1] + 0.95, last[2] - 0.32 }, 0.14, 0.1, 0, 0.9, 0.15) -- sting
	for i = 0, 6 do -- venom left behind
		local x = -1.4 - i * 0.36
		brush(
			{ x, -0.25 + (i % 3) * 0.22 },
			{ x - 0.4, -0.2 + (i % 3) * 0.2 },
			{ x - 1, -0.3 + (i % 3) * 0.24 },
			0.06,
			0.3,
			0.9
		)
	end
end

-- The snow woman breathes: frost grows in ferns behind the blade, with flakes caught in it.
function DRAW.frost(brush)
	for i = 0, 11 do -- ferns of ice
		local t = i / 11
		local root = { 3.4 - t * 6.2, 0.7 }
		local long = 0.95 + 0.5 * (i * 0.618 % 1)
		local tip = { root[1] - 0.95, root[2] - long }
		brush(root, { root[1] - 0.25, root[2] - long * 0.55 }, tip, 0.045, 0, 0.5, 0.4, 0.2)
		for j = 1, 5 do
			local q = j / 6
			local x, y = root[1] - 0.95 * q * q - 0.1 * q, root[2] - long * q
			local arm = 0.34 * (1 - q * 0.7)
			brush({ x, y }, { x - arm * 0.6, y }, { x - arm, y + arm * 0.12 }, 0.028, 0.15, 0.7)
			brush({ x, y }, { x + arm * 0.15, y - arm * 0.5 }, { x - arm * 0.05, y - arm }, 0.028, 0.15, 0.7)
		end
	end
	for i, f in { { 2.4, -0.35, 0.34 }, { 0.7, -0.5, 0.26 }, { -1, -0.3, 0.3 }, { -2.7, -0.2, 0.2 } } do
		for j = 0, 5 do -- a flake
			local a = rad(j * 60 + i * 13)
			local centre = { f[1], f[2] }
			brush(centre, polar(centre, a, f[3] * 0.5, f[3] * 0.5), polar(centre, a, f[3], f[3]), 0.032, 0, 0, 0.7, 0.4)
			for side = -1, 1, 2 do
				local from = polar(centre, a, f[3] * 0.55, f[3] * 0.55)
				local to = polar(centre, a + side * 0.42, f[3] * 0.9, f[3] * 0.9)
				brush(from, { (from[1] + to[1]) / 2, (from[2] + to[2]) / 2 }, to, 0.022, 0, 0.1)
			end
		end
	end
	brush({ -3.95, 0.5 }, { 0.3, 1.1 }, { 3.98, 0.6 }, 0.1, 0, 0, 0.35, 0.6)
end

-- The skulls off the witch's fence, their eyes burning, each dragging its own fire.
function DRAW.skulls(brush)
	for _, d in { { 2.55, 0.02, 1.05 }, { 0.3, 0.36, 0.72 }, { -0.2, -0.5, 0.62 }, { -2.1, 0.1, 0.52 } } do
		local x, y, s = d[1], d[2], d[3]
		local function at(a: number, b: number): { number }
			return { x + a * s, y + b * s }
		end
		for j = 0, 6 do -- fire behind it
			local lift = 0.6 - j * 0.18
			brush(
				at(0.1, lift),
				at(-0.9, lift * 1.5 + 0.12),
				at(-1.9 - (j % 3) * 0.4, lift * 0.7 + 0.1),
				0.17 * s,
				0.4,
				0.95,
				0.8,
				0.2
			)
		end
		brush(at(-0.42, 0.22), at(0.2, 0.3), at(0.8, 0.2), 0.72 * s, 0.12, 0.05, 0.95, 0.95) -- the dome
		brush(at(-0.05, -0.12), at(0.35, -0.16), at(0.78, -0.12), 0.42 * s, 0.1, 0.05, 0.95, 0.95) -- the face
		brush(at(0.02, -0.45), at(0.35, -0.54), at(0.7, -0.45), 0.17 * s, 0.2, 0.12, 0.95, 0.9) -- the jaw
		for j = 0, 1 do -- eyes: dark holes with a fire in each
			local e = 0.16 + j * 0.42
			brush(at(e - 0.12, 0.02), at(e, 0.12), at(e + 0.13, 0.02), 0.26 * s, 1, 1, 0.9, 0.9)
			brush(at(e - 0.04, 0.02), at(e, 0.08), at(e - 0.06, 0.2), 0.09 * s, 0, 0.2, 0.9, 0.2)
		end
		brush(at(0.37, -0.1), at(0.39, -0.16), at(0.42, -0.22), 0.09 * s, 1, 1) -- nose
		brush(at(0.05, -0.36), at(0.36, -0.4), at(0.7, -0.35), 0.045 * s, 1, 1, 0.8, 0.8)
		for j = 0, 4 do -- teeth
			brush(at(0.13 + j * 0.12, -0.26), at(0.13 + j * 0.12, -0.35), at(0.13 + j * 0.12, -0.46), 0.022 * s, 1, 1)
		end
	end
end

-- Lady Midday walks the field: ripe wheat bows away from the blade under a flat white sky.
function DRAW.wheat(brush)
	for i = 0, 17 do
		local t = i / 17
		local x = 3.3 - t * 6.4
		local long = 1.1 + 0.35 * (i * 0.618 % 1)
		local root, tip = { x + 0.35, 0.72 }, { x - 0.95, 0.75 - long }
		brush(root, { x + 0.15, 0.7 - long * 0.7 }, tip, 0.03, 0.3, 0.45)
		for j = 0, 4 do -- the ear, grain by grain
			local q = 0.45 + j * 0.12
			local gx = root[1] * (1 - q) ^ 2 + 2 * (x + 0.15) * q * (1 - q) + tip[1] * q * q
			local gy = root[2] * (1 - q) ^ 2 + 2 * (0.7 - long * 0.7) * q * (1 - q) + tip[2] * q * q
			brush({ gx, gy }, { gx - 0.16, gy + 0.08 }, { gx - 0.32, gy + 0.02 }, 0.062, 0.15, 0.6, 0.6, 0.4)
			brush({ gx, gy }, { gx - 0.04, gy - 0.12 }, { gx - 0.18, gy - 0.2 }, 0.062, 0.05, 0.5, 0.6, 0.4)
		end
		brush(tip, { tip[1] - 0.15, tip[2] - 0.02 }, { tip[1] - 0.42, tip[2] + 0.02 }, 0.018, 0.1, 0.7)
	end
	brush({ -3.95, 0.5 }, { 0.3, 1.08 }, { 3.98, 0.6 }, 0.16, 0, 0, 0.35, 0.6)
end

-- Sedna's sea: one great whale under the blade, two seals beside it, bubbles off their backs.
function DRAW.deep(brush)
	brush({ -2.7, 0.05 }, { 0.6, 0.75 }, { 3.85, 0 }, 0.44, 0.9, 0.55, 0.4, 0.55) -- the back of the whale
	brush({ -2, -0.05 }, { 1.2, -0.3 }, { 3.7, -0.16 }, 0.2, 0.15, 0.05, 0.3, 0.6) -- its pale throat
	for i = 0, 5 do -- grooves in the throat
		local y = -0.02 - i * 0.055
		brush({ 0.6 + i * 0.12, y - 0.05 }, { 2.2, y - 0.12 }, { 3.55 - i * 0.08, y - 0.02 }, 0.016, 0.7, 0.5)
	end
	brush({ 2.75, 0.14 }, { 2.85, 0.19 }, { 2.98, 0.13 }, 0.05, 0, 0) -- eye
	brush({ 1.5, -0.1 }, { 0.95, -0.6 }, { 0.1, -0.88 }, 0.17, 0.45, 0.25, 0.4, 0.3) -- flipper
	for side = -1, 1, 2 do -- the tail
		brush({ -2.5, 0.05 }, { -3.1, 0.12 + side * 0.18 }, { -3.75, 0.1 + side * 0.72 }, 0.2, 0.7, 0.2, 0.4, 0.2)
	end
	for _, d in { { 0.2, 0.78, 0.5 }, { -1.1, -0.62, 0.42 } } do -- seals
		local x, y, s = d[1], d[2], d[3]
		brush({ x - 1.9 * s, y - 0.1 }, { x, y + 0.24 * s }, { x + 1.6 * s, y + 0.05 }, 0.32 * s, 0.6, 0.2, 0.3, 0.7)
		brush({ x + 0.4 * s, y }, { x + 0.1 * s, y - 0.4 * s }, { x - 0.4 * s, y - 0.55 * s }, 0.12 * s, 0.4, 0.2)
		brush({ x + 1.25 * s, y + 0.08 }, { x + 1.3 * s, y + 0.1 }, { x + 1.4 * s, y + 0.08 }, 0.06 * s, 1, 1)
	end
	for i = 0, 10 do
		arc(brush, -3.2 + i * 0.62, 0.62 * sin(i * 2.4), 0.05 + 0.03 * (i % 3), 0, 6.25, 0.022, 0)
	end
	brush({ -3.95, 0.6 }, { 0.3, 1.14 }, { 3.98, 0.42 }, 0.06, 0, 0, 0.35, 0.6)
end

-- The tablet writes what will happen: rows of reed-pressed signs, still wet with light, between two ruled lines.
function DRAW.signs(brush)
	for row = 0, 2 do
		local y = 0.5 - row * 0.5
		for i = 0, 11 do
			local x = 3.55 - i * 0.62 - row * 0.12
			local s = 0.2 + 0.05 * (i * 0.618 % 1)
			local kind = (i * 5 + row * 3) % 4
			-- one press of the reed: heavy at its head, gone at its end
			local function press(fromX: number, fromY: number, toX: number, toY: number)
				brush(
					{ fromX, fromY },
					{ fromX * 0.6 + toX * 0.4, fromY * 0.6 + toY * 0.4 },
					{ toX, toY },
					0.062,
					0,
					0.55,
					0.95,
					0.08
				)
			end
			if kind == 0 then
				press(x, y + s, x, y - s)
				press(x - 0.2, y + s, x - 0.2, y - s)
				press(x + 0.1, y, x - 0.42, y)
			elseif kind == 1 then
				press(x + 0.08, y + s * 0.6, x - 0.4, y + s * 0.6)
				press(x + 0.08, y - s * 0.1, x - 0.4, y - s * 0.1)
				press(x - 0.12, y + s, x - 0.12, y - s * 1.1)
			elseif kind == 2 then
				press(x + 0.05, y + s, x - 0.3, y)
				press(x + 0.05, y - s, x - 0.3, y - s * 0.1)
				press(x - 0.1, y + s, x - 0.42, y + s * 0.2)
			else
				for a = 0, 3 do -- the star that means god
					local dx, dy = cos(a * 0.785) * 0.2, sin(a * 0.785) * 0.2
					press(x - 0.15 - dx, y - dy, x - 0.15 + dx, y + dy)
				end
			end
		end
	end
	for i = 0, 3 do -- ruled lines
		local y = 0.76 - i * 0.5
		brush({ -3.8 + i * 0.1, y }, { 0, y + 0.06 }, { 3.85 - i * 0.12, y }, 0.018, 0.45, 0.3, 0.3, 0.6)
	end
	brush({ -3.95, 0.7 }, { 0.3, 1.14 }, { 3.98, 0.74 }, 0.09, 0, 0, 0.35, 0.6)
end

-- A hundred hands: for every blow you strike the brothers strike with you.
function DRAW.fists(brush)
	local AT = {
		{ -2.4, 0.5, 0.5 },
		{ -1.9, -0.45, 0.52 },
		{ -0.8, 0.08, 0.56 },
		{ 0.2, 0.6, 0.58 },
		{ 0.5, -0.56, 0.6 },
		{ 1.75, 0.62, 0.6 },
		{ 1.95, -0.6, 0.6 },
		{ 3, 0, 0.98 },
	}
	for i, d in AT do
		local x, y, s = d[1], d[2], d[3]
		local dim = 0.42 - i * 0.035
		local function at(a: number, b: number): { number }
			return { x + a * s, y + b * s }
		end
		brush(at(-3, 0.05), at(-1.4, 0.08), at(-0.2, 0), 0.42 * s, 1, dim + 0.4, 0.2, 0.95) -- the arm
		for j = 0, 2 do -- wind along it
			brush(
				at(-2.7 + j * 0.3, 0.2 - j * 0.2),
				at(-1.4, 0.24 - j * 0.2),
				at(-0.5, 0.16 - j * 0.16),
				0.035 * s,
				0.4,
				0.05
			)
		end
		brush(at(-0.6, 0), at(0.15, 0.02), at(0.84, 0), 0.98 * s, dim + 0.35, dim + 0.2, 0.95, 0.95) -- the hand
		for j = 0, 3 do -- four fingers folded over
			local fy = 0.32 - j * 0.21
			brush(
				at(0.05, fy),
				at(0.45, fy + 0.02),
				at(0.84 - math.abs(j - 1.2) * 0.05, fy),
				0.24 * s,
				dim,
				0.02,
				0.95,
				0.95
			)
			if j > 0 then
				brush(at(0.05, fy + 0.105), at(0.45, fy + 0.115), at(0.8, fy + 0.105), 0.022 * s, 1, 1, 0.5, 0.5)
			end
		end
		brush(at(-0.12, -0.36), at(0.2, -0.16), at(0.5, -0.1), 0.2 * s, dim + 0.15, dim * 0.3, 0.9, 0.95) -- the thumb
		brush(at(-0.12, -0.26), at(0.18, -0.05), at(0.52, -0.01), 0.022 * s, 1, 1)
	end
end

-- Dojigiri: one clean cut, and the red leaves of Mount Oe that it carried off.
function DRAW.maple(brush)
	for i = 0, 8 do -- the long quiet wake
		local y = 0.72 - i * 0.14
		brush(
			{ -3.8 + i * 0.5, y - 0.35 },
			{ 0, y + 0.18 },
			{ 3.7 - i * 0.22, y - 0.06 },
			0.05 - i * 0.003,
			0.2 + i * 0.07,
			0.35 + i * 0.05,
			0.3,
			0.5
		)
	end
	local LEAVES = {
		{ 2.5, -0.12, 0.5, 20 },
		{ 1.15, 0.22, 0.4, 75 },
		{ 0.35, -0.5, 0.46, -15 },
		{ -0.95, 0.02, 0.4, 130 },
		{ -1.9, -0.5, 0.33, 50 },
		{ -2.7, 0.12, 0.3, 200 },
		{ 1.75, -0.7, 0.28, 160 },
		{ -3.4, -0.35, 0.22, 95 },
	}
	for _, l in LEAVES do
		local centre, s, turn = { l[1], l[2] }, l[3], rad(l[4])
		for j = -2, 2 do -- five fingers, the middle one longest
			local a = turn + j * 0.86
			local long = s * (1 - math.abs(j) * 0.17)
			local middle = polar(centre, a, long * 0.45, long * 0.45)
			brush(centre, middle, polar(centre, a, long, long), 0.3 * s, 0.35, 0.6, 0.55, 0.12)
			for side = -1, 1, 2 do -- its teeth
				local tooth = polar(centre, a + side * 0.3, long * 0.68, long * 0.68)
				brush(
					middle,
					{ (middle[1] + tooth[1]) / 2, (middle[2] + tooth[2]) / 2 },
					tooth,
					0.13 * s,
					0.45,
					0.6,
					0.7,
					0.1
				)
			end
			brush(centre, middle, polar(centre, a, long * 0.85, long * 0.85), 0.03 * s, 0, 0.1)
		end
		brush(
			centre,
			polar(centre, turn + 3, s * 0.4, s * 0.4),
			polar(centre, turn + 3.4, s * 0.75, s * 0.75),
			0.035 * s,
			0.1,
			0.4
		)
	end
	brush({ -3.98, 0.48 }, { 0.2, 1.16 }, { 3.98, 0.55 }, 0.11, 0, 0, 0.4, 0.6)
end

-- Dokkaebi: tongues of goblin fire, and the coins the club knocks out of the air.
function DRAW.goblin(brush)
	for i = 0, 12 do -- low fire that licks backwards
		local x = 3.7 - i * 0.58
		local tall = 0.95 - i * 0.045
		local low = -0.75 + (i % 3) * 0.16
		brush(
			{ x, low },
			{ x + 0.15, low + tall * 0.8 },
			{ x - 0.75, low + tall * 1.25 },
			0.24 - i * 0.008,
			0.25,
			0.85,
			0.9,
			0.12
		)
		brush(
			{ x - 0.06, low + 0.02 },
			{ x + 0.02, low + tall * 0.5 },
			{ x - 0.4, low + tall * 0.8 },
			0.1,
			0,
			0.3,
			0.8,
			0.12
		)
	end
	brush({ -3.9, -0.6 }, { 0, -0.95 }, { 3.95, -0.45 }, 0.17, 0.5, 0.15, 0.2, 0.7)
	for i, c in
		{ { 2.7, 0.5, 0.25 }, { 1.1, 0.66, 0.2 }, { -0.3, 0.38, 0.23 }, { -1.8, 0.55, 0.17 }, { -2.9, 0.3, 0.13 } }
	do
		local x, y, r = c[1], c[2], c[3]
		arc(brush, x, y, r * 0.55, 0, TWICE, r * 0.55, 0.12 + i * 0.03) -- a coin
		arc(brush, x, y, r, 0, TWICE, 0.035, 0)
		local h = r * 0.3
		brush({ x - h, y }, { x, y }, { x + h, y }, h, 1, 1, 0.2, 0.2) -- its square hole
	end
end

-- Carnwennan: a cloak of shadow pulled behind one white cut.
function DRAW.shade(brush)
	for i = 0, 8 do -- the cloak, in rags
		local t = i / 8
		local y = 0.75 - t * 1.35
		brush(
			{ 3.1 - t * 0.5, y * 0.55 },
			{ 0.6, y + 0.3 - t * 0.2 },
			{ -3.7 + (i * 0.618 % 1) * 1.7, y - 0.1 },
			0.3 - t * 0.08,
			0.8,
			1,
			0.7,
			0.14
		)
	end
	for i = 0, 5 do -- folds
		local y = 0.6 - i * 0.22
		brush({ 2.9, y * 0.6 }, { 0.7, y + 0.22 }, { -2.4 + i * 0.25, y }, 0.03, 0.15, 0.7)
	end
	brush({ -3.9, 0.3 }, { 0.6, 0.98 }, { 3.98, 0.12 }, 0.085, 0.1, 0, 0.25, 0.3) -- the white edge
	brush({ -2.6, -0.78 }, { 0.9, -0.95 }, { 3.7, -0.08 }, 0.045, 0.3, 0, 0.25, 0.3)
end

-- Grendel: four long nails drawn through wet dark, and the weed of the mere hanging off them.
function DRAW.rakes(brush)
	for i = 0, 3 do
		local y = 0.72 - i * 0.44
		local tip = 3.95 - math.abs(i - 1.2) * 0.35
		brush({ -3.6 + i * 0.4, y - 0.25 }, { 0.4, y + 0.24 }, { tip, y * 0.72 }, 0.24, 1, 0.55, 0.15, 0.3)
		brush({ -2.8 + i * 0.3, y - 0.12 }, { 0.8, y + 0.26 }, { tip, y * 0.72 }, 0.09, 0.45, 0, 0.2, 0.2)
		for j = 0, 5 do -- strands running off it
			local x = 1.9 - j * 0.85 - i * 0.12
			brush(
				{ x, y + 0.04 },
				{ x - 0.2, y - 0.16 },
				{ x - 0.1 - (j % 2) * 0.2, y - 0.34 },
				0.04,
				0.35,
				0.95,
				0.7,
				0.2
			)
		end
	end
end

-- The Wonder Stag: antlers branching back along the cut, a star on every point.
function DRAW.antlers(brush)
	local function star(x: number, y: number, r: number)
		for i = 0, 3 do
			local a = rad(i * 90)
			brush(
				{ x, y },
				{ x + cos(a) * r * 0.5, y + sin(a) * r * 0.5 },
				{ x + cos(a) * r, y + sin(a) * r },
				r * 0.28,
				0,
				0.25,
				1,
				0.1
			)
		end
		arc(brush, x, y, r * 0.2, 0, TWICE, r * 0.35, 0)
	end
	for side = -1, 1, 2 do
		local lift = if side > 0 then 1 else 0.8
		brush({ 3.95, 0 }, { 1.4, 0.16 * side }, { -3.6, 0.42 * side * lift }, 0.17, 0.1, 0.65, 0.9, 0.12) -- the beam
		for i = 0, 5 do -- tines
			local t = i / 5
			local x = 2.5 - i * 1.02
			local y = (0.07 + t * 0.26) * side
			local long = (0.62 - t * 0.1) * lift
			local tipX, tipY = x - 0.72, y + long * side
			brush({ x + 0.12, y }, { x - 0.05, y + long * 0.75 * side }, { tipX, tipY }, 0.1, 0.12, 0.35, 0.8, 0.14)
			if (i + side) % 2 == 0 or i < 3 then
				star(tipX - 0.05, math.clamp(tipY, -0.84, 0.84), 0.2 - t * 0.05)
			end
		end
	end
	brush({ -3.9, 0.62 }, { 0, 1.02 }, { 3.95, 0.1 }, 0.035, 0.2, 0, 0.3, 0.4)
end

-- The Oak-Feller: the ring-marked wood of the great oak, chips flying, and daylight through the cut.
function DRAW.timber(brush)
	for i = 0, 6 do -- years of the oak
		local y = 0.86 - i * 0.2
		local wide = 0.13 - i * 0.008
		brush(
			{ -3.85 + i * 0.35, y - 0.42 },
			{ 0.2, y + 0.24 },
			{ 3.9 - i * 0.24, y - 0.32 },
			wide,
			0.15 + i * 0.13,
			0.1 + i * 0.1,
			0.3,
			0.6
		)
	end
	for i = 0, 1 do -- a knot
		local x = 1.6 - i * 2.7
		for j = 0, 2 do
			arc(brush, x, 0.2 - i * 0.1, 0.09 + j * 0.1, 0, TWICE, 0.04, 0.1 + j * 0.25)
		end
	end
	for i = 0, 7 do -- chips off the lower edge
		local x = 2.7 - i * 0.78
		local y = -0.5 - (i * 0.618 % 1) * 0.36
		local turn = rad(i * 67)
		local dx, dy = cos(turn) * 0.17, sin(turn) * 0.13
		brush({ x - dx, y - dy }, { x, y + 0.02 }, { x + dx, y + dy }, 0.13, 0.1, 0.55, 0.6, 0.6)
	end
	for i = 0, 4 do -- the sun comes back
		local x = 3.5 - i * 0.5
		brush({ x, -0.1 - i * 0.08 }, { x - 1, 0.35 }, { x - 2.3, 0.95 }, 0.045, 0, 0.35, 0.4, 0.2)
	end
end

-- The Ankou: the wheels of his cart, and the souls that walk behind it.
function DRAW.cart(brush)
	for i, w in { { 2.75, -0.05, 0.82 }, { 0.75, -0.2, 0.62 }, { -0.8, -0.32, 0.45 } } do
		local x, y, r = w[1], w[2], w[3]
		local dim = i * 0.12
		arc(brush, x, y, r, 0, TWICE, 0.13 * r + 0.03, dim)
		arc(brush, x, y, r * 0.8, 0, TWICE, 0.03, 0.5)
		arc(brush, x, y, r * 0.1, 0, TWICE, r * 0.18, dim)
		for j = 0, 7 do
			local a = rad(j * 45 + i * 17)
			brush(
				polar({ x, y }, a, r * 0.16, r * 0.16),
				polar({ x, y }, a, r * 0.5, r * 0.5),
				polar({ x, y }, a, r * 0.92, r * 0.92),
				0.06 * r + 0.02,
				dim,
				0.35,
				0.7,
				0.7
			)
		end
	end
	for i = 0, 5 do -- souls: a bowed head and a long torn shroud
		local x = -1.35 - i * 0.44
		local y = 0.42 - i * 0.13 + (i % 2) * 0.16
		brush(
			{ x + 0.16, y },
			{ x - 0.1, y - 0.12 },
			{ x - 0.85, y - 0.42 },
			0.24 - i * 0.018,
			0.25 + i * 0.06,
			1,
			0.95,
			0.12
		)
		brush({ x + 0.13, y + 0.03 }, { x + 0.07, y + 0.03 }, { x + 0.02, y + 0.01 }, 0.045, 1, 1, 0.2, 0.2)
	end
	brush({ -3.95, 0.45 }, { 0.3, 1.08 }, { 3.98, 0.45 }, 0.1, 0.15, 0, 0.3, 0.6)
end

-- Naga Fire: the river naga's back, and the globes it breathes up through the water.
function DRAW.globes(brush)
	local STEPS = 34
	local function back(t: number, up: number): { number }
		return { -3.7 + t * 6.6, -0.5 + sin(t * 19 - 1.2) * (0.12 + t * 0.14) + (0.1 + t * 0.2) * up }
	end
	for i = 0, STEPS - 1 do
		local a, b = i / STEPS, math.min((i + 1.6) / STEPS, 1)
		local middle = (a + b) / 2
		brush(back(a, 0), back(middle, 0), back(b, 0), 0.1 + a * 0.2, 0.85, 0.75, 0.1, 0.1)
		brush(back(a, 0.42), back(middle, 0.42), back(b, 0.42), 0.035, 0.15, 0.15, 0.1, 0.1)
		local fin = back(a - 0.03, 1.05 + a * 0.3)
		brush(back(a, 0.4), back(a, 0.85), fin, 0.09, 0.35, 0.8, 0.8, 0.15) -- crest
	end
	for i = 0, 2 do
		brush(
			{ -3.8 + i * 0.4, -0.72 - i * 0.09 },
			{ 0, -0.62 - i * 0.12 },
			{ 3.6 - i * 0.4, -0.5 - i * 0.12 },
			0.05,
			0.4,
			0.15,
			0.3,
			0.4
		)
	end
	for i, g in
		{
			{ 3.35, 0.05, 0.34 },
			{ 2.25, 0.5, 0.25 },
			{ 1.1, 0.3, 0.2 },
			{ 0.1, 0.66, 0.23 },
			{ -1.1, 0.42, 0.15 },
			{ -2.1, 0.7, 0.13 },
			{ -3, 0.35, 0.09 },
		}
	do
		local x, y, r = g[1], g[2], g[3]
		brush({ x, y }, { x - r * 2, y - r * 0.4 }, { x - r * 4.5, y - r * 2.2 }, r * 1.3, 0.55, 1, 0.9, 0.12) -- its tail
		arc(brush, x, y, r * 0.65, 0, TWICE, r * 0.7, 0.3)
		arc(brush, x, y, r * 0.25, 0, TWICE, r * 0.5, 0)
		arc(brush, x, y, r * 1.12, rad(20 + i * 30), rad(230 + i * 30), 0.025, 0.1)
	end
end

-- Excalibur: the two golden serpents of its hilt run out along the blade, wound round each other, fire in their mouths.
function DRAW.vipers(brush)
	local STEPS = 40
	for side = -1, 1, 2 do
		local function at(t: number, up: number): { number }
			return { -3.8 + t * 6.35, sin(t * 11) * side * (0.2 + t * 0.2) + (0.07 + t * 0.17) * up }
		end
		local heat = if side > 0 then 0.25 else 0.5
		for i = 0, STEPS - 1 do
			local a, b = i / STEPS, math.min((i + 1.6) / STEPS, 1)
			local middle = (a + b) / 2
			brush(at(a, 0), at(middle, 0), at(b, 0), 0.07 + a * 0.17, heat, heat, 0.1, 0.1)
			brush(at(a, 0.28), at(middle, 0.28), at(b, 0.28), 0.02 + a * 0.03, 0, 0, 0.1, 0.1)
			if i % 2 == 0 then -- scales
				brush(at(middle, 0.45), at(middle + 0.012, 0), at(middle, -0.45), 0.02, 0.9, 0.9)
			end
		end
		local function head(x: number, y: number): { number }
			return { 2.35 + x, (0.4 + y) * side }
		end
		brush(head(0, 0.02), head(0.35, 0.3), head(0.8, 0.16), 0.34, 0.35, 0.25, 0.35, 0.3) -- skull
		brush(head(0.45, 0.18), head(0.9, 0.2), head(1.4, 0.06), 0.2, 0.25, 0.1, 0.2, 0.2) -- snout
		brush(head(0.1, -0.08), head(0.55, -0.26), head(1.12, -0.3), 0.12, 0.6, 0.4, 0.25, 0.3) -- jaw
		brush(head(0.4, 0.33), head(0.65, 0.4), head(0.95, 0.27), 0.05, 0, 0.1, 0.5, 0.4) -- brow
		brush(head(0.6, 0.22), head(0.7, 0.25), head(0.8, 0.2), 0.07, 1, 1, 0.3, 0.3) -- eye
		for i = 0, 1 do
			local x = 1.26 - i * 0.24
			brush(head(x, 0.02), head(x + 0.02, -0.08), head(x - 0.06, -0.22), 0.06, 0, 0, 0.8, 0.15)
		end
		brush(head(0.7, -0.1), head(1.15, -0.08), head(1.62, -0.2), 0.03, 0, 0) -- tongue
	end
	brush({ -3.95, 0.66 }, { 0.3, 1.1 }, { 3.98, 0.42 }, 0.05, 0.1, 0, 0.3, 0.5)
end

-- Gungnir: the Wild Hunt. The eight-legged horse in front, riderless horses behind it, ravens above.
function DRAW.hunt(brush)
	local function horse(x: number, y: number, s: number, pairs: number, dim: number)
		local function limb(
			a: { number },
			b: { number },
			c: { number },
			wide: number,
			cool: number,
			warm: number,
			blunt: number,
			front: number
		)
			local function at(p: { number }): { number }
				return { x + p[1] * s, y + p[2] * s }
			end
			brush(at(a), at(b), at(c), wide * s, dim + cool, dim + warm, blunt, front)
		end
		for i = 0, 5 do -- tail on the wind
			limb(
				{ -0.92, 0.22 },
				{ -1.4, 0.5 - i * 0.05 },
				{ -2.2 - (i % 2) * 0.35, 0.36 - i * 0.13 },
				0.1,
				0.25,
				0.7,
				0.8,
				0.15
			)
		end
		for i = pairs - 1, 0, -1 do -- legs at full stretch, the far ones darker
			local far = i * 0.12
			local knee, hoof = { 1.12 - i * 0.24, -0.3 - i * 0.12 }, { 1.62 - i * 0.42, -0.36 - i * 0.2 }
			limb({ 0.62, -0.05 }, { 0.8, -0.24 }, knee, 0.17, 0.35 + far, 0.3 + far, 0.3, 0.1)
			limb(knee, { (knee[1] + hoof[1]) / 2, knee[2] }, hoof, 0.09, 0.25 + far, 0.1 + far, 0.15, 0.1)
			local hock, heel = { -1.12 + i * 0.2, -0.3 - i * 0.14 }, { -1.66 + i * 0.36, -0.42 - i * 0.18 }
			limb({ -0.66, 0 }, { -0.74, -0.3 }, hock, 0.22, 0.35 + far, 0.3 + far, 0.4, 0.1)
			limb(hock, { (hock[1] + heel[1]) / 2, hock[2] - 0.04 }, heel, 0.09, 0.25 + far, 0.1 + far, 0.15, 0.1)
		end
		limb({ -0.98, 0.08 }, { 0, -0.04 }, { 0.86, 0.06 }, 0.42, 0.45, 0.35, 0.3, 0.2) -- barrel
		limb({ -0.95, 0.12 }, { -0.7, 0.2 }, { -0.4, 0.06 }, 0.4, 0.4, 0.4, 0.4, 0.4) -- haunch
		limb({ 0.5, 0.06 }, { 0.98, 0.26 }, { 1.24, 0.66 }, 0.3, 0.35, 0.25, 0.25, 0.15) -- neck
		limb({ 1.14, 0.7 }, { 1.4, 0.62 }, { 1.76, 0.36 }, 0.2, 0.2, 0.1, 0.15, 0.2) -- the long head
		limb({ 1.2, 0.58 }, { 1.3, 0.5 }, { 1.4, 0.48 }, 0.16, 0.25, 0.2, 0.3, 0.3) -- cheek
		limb({ 1.2, 0.76 }, { 1.2, 0.86 }, { 1.12, 0.97 }, 0.08, 0.05, 0.2, 0.8, 0.2) -- ear
		limb({ 1.36, 0.65 }, { 1.4, 0.64 }, { 1.44, 0.6 }, 0.05, 0, 0, 0.3, 0.3) -- eye
		limb({ -0.85, 0.28 }, { 0, 0.14 }, { 0.6, 0.26 }, 0.04, 0, 0, 0.5, 0.4) -- light along its back
		for i = 0, 7 do -- mane
			local t = i / 7
			limb(
				{ 1.2 - t * 0.6, 0.78 - t * 0.5 },
				{ 0.85 - t * 0.6, 0.98 - t * 0.5 },
				{ 0.3 - t * 0.6, 0.86 - t * 0.46 },
				0.1,
				0,
				0.6,
				0.8,
				0.15
			)
		end
	end
	horse(-2.3, -0.1, 0.5, 2, 0.25)
	horse(-0.4, -0.02, 0.68, 2, 0.12)
	horse(2.2, 0, 0.95, 4, 0) -- the one with eight legs
	brush({ -3.95, -0.8 }, { 0, -1 }, { 3.95, -0.72 }, 0.05, 0.4, 0, 0.3, 0.4)
end

-- Quetzalcoatl: a serpent feathered from tail to crown.
function DRAW.plumed(brush)
	brush({ -3.95, -0.16 }, { -0.8, 0 }, { 2.75, -0.05 }, 0.42, 0.75, 0.55, 0.2, 0.9) -- body
	brush({ -3.7, -0.26 }, { -0.8, -0.3 }, { 2.6, -0.29 }, 0.12, 0.05, 0.02, 0.3, 0.85) -- belly
	for row = 0, 1 do -- feathers laid over each other
		for i = 0, 19 do
			local t = i / 19
			local x = -3.2 + t * 5.5 + row * 0.13
			local tall = 0.13 + t * 0.13
			brush(
				{ x + 0.3, tall - row * 0.19 },
				{ x + 0.08, tall - 0.02 - row * 0.19 },
				{ x - 0.14, tall - 0.14 - row * 0.19 },
				0.11,
				0.2 + row * 0.2,
				0.9,
				0.85,
				0.3
			)
			brush(
				{ x + 0.27, tall - row * 0.19 },
				{ x + 0.08, tall - row * 0.19 },
				{ x - 0.1, tall - 0.12 - row * 0.19 },
				0.018,
				0,
				0.3
			)
		end
	end
	for i = 0, 11 do -- plumes along its back
		local t = i / 11
		local x = -2.9 + t * 4.7
		local tall = 0.24 + t * 0.32
		brush(
			{ x, 0.12 + t * 0.06 },
			{ x - 0.1, 0.12 + tall },
			{ x - 0.72, 0.26 + tall * 1.12 },
			0.14,
			0.4,
			0.85,
			0.7,
			0.14
		)
		brush({ x, 0.12 + t * 0.06 }, { x - 0.1, 0.12 + tall }, { x - 0.66, 0.25 + tall * 1.1 }, 0.025, 0, 0.1)
	end
	for i = 0, 10 do -- the crown
		local a = rad(66 + i * 17.5)
		local long = 1.35 - math.abs(i - 4.5) * 0.045
		local up = math.min(long, 0.95)
		local root = { 2.6, 0 }
		local middle, tip = polar(root, a - 0.1, long * 0.6, up * 0.62), polar(root, a, long, up)
		brush(root, middle, tip, 0.23, if i % 2 == 0 then 0.35 else 0.75, if i % 2 == 0 then 0.7 else 1, 0.35, 0.5)
		brush(root, middle, tip, 0.03, 0, 0, 0.4, 0.5)
		arc(brush, tip[1] * 0.93 + root[1] * 0.07, tip[2] * 0.9, 0.05, 0, TWICE, 0.05, 0.05) -- the eye of the plume
	end
	brush({ 2.25, 0.02 }, { 3, 0.54 }, { 3.96, 0.16 }, 0.3, 0.4, 0.2, 0.5, 0.45) -- skull and snout
	brush({ 3.78, 0.24 }, { 3.98, 0.42 }, { 3.78, 0.56 }, 0.07, 0, 0.1, 0.7, 0.2) -- the curl of its nose
	brush({ 2.35, -0.18 }, { 2.95, -0.52 }, { 3.7, -0.56 }, 0.16, 0.5, 0.25, 0.5, 0.4) -- jaw
	brush({ 2.8, -0.1 }, { 3.4, -0.02 }, { 3.95, -0.34 }, 0.07, 0, 0.2, 0.5, 0.2) -- tongue
	for i = 0, 4 do -- fangs
		local x = 2.95 + i * 0.2
		local long = if i == 3 then 0.32 else 0.17
		brush({ x, 0.1 }, { x + 0.02, 0 }, { x - 0.03, 0.1 - long }, 0.055, 0, 0, 0.7, 0.15)
		brush({ x - 0.05, -0.46 }, { x - 0.05, -0.38 }, { x - 0.07, -0.28 }, 0.045, 0, 0, 0.7, 0.15)
	end
	arc(brush, 2.98, 0.3, 0.075, 0, TWICE, 0.05, 0) -- eye, ringed like a carved one
	brush({ 2.95, 0.3 }, { 2.98, 0.31 }, { 3.01, 0.3 }, 0.05, 1, 1, 0.2, 0.2)
	brush({ 2.7, 0.36 }, { 2.98, 0.52 }, { 3.25, 0.36 }, 0.05, 0, 0.1)
end

-- Kalevipoeg: three planks swung on edge, their grain, and the splinters they lose.
function DRAW.planks(brush)
	for i = 0, 2 do
		local y = 0.56 - i * 0.44
		local from, to = -3.5 + i * 0.5, 3.9 - i * 0.35
		brush({ from, y - 0.3 }, { 0.2, y + 0.16 }, { to, y - 0.2 }, 0.36, 0.45 + i * 0.12, 0.3 + i * 0.12, 0.15, 0.12)
		brush({ from + 0.1, y - 0.15 }, { 0.2, y + 0.33 }, { to - 0.06, y - 0.05 }, 0.05, 0, 0, 0.3, 0.3)
		for j = 0, 1 do -- grain
			brush(
				{ from + 0.7 + j, y - 0.27 - j * 0.09 },
				{ 0.5, y + 0.14 - j * 0.12 },
				{ to - 0.5 - j * 0.6, y - 0.2 - j * 0.08 },
				0.028,
				0.95,
				0.95,
				0.5,
				0.5
			)
		end
		arc(brush, 1.9 - i * 1.5, y - 0.02, 0.09, 0, TWICE, 0.035, 0.95) -- a knot
	end
	for i = 0, 9 do -- splinters torn off behind
		local x = -0.4 - i * 0.36
		local y = -0.62 + (i * 0.618 % 1) * 1.4
		brush({ x, y }, { x - 0.22, y + 0.05 }, { x - 0.5, y + 0.02 }, 0.075, 0, 0.5, 0.8, 0.15)
	end
end

-- The kappa: running water with a curling crest, lily pads and the rings of something under it.
function DRAW.river(brush)
	for i = 0, 6 do -- the current
		local y = 0.62 - i * 0.22
		local back = -3.8 + (i * 0.618 % 1) * 1.3
		brush({ back, y - 0.35 }, { -1.6, y + 0.4 }, { 0.5, y - 0.02 }, 0.17, 0.95 - i * 0.05, 0.6, 0.8, 0.25)
		brush({ 0.3, y }, { 1.9, y - 0.42 }, { 3.4 - i * 0.12, y - 0.02 }, 0.19, 0.6, 0.35, 0.25, 0.5)
		brush({ back + 0.5, y - 0.18 }, { -1.5, y + 0.44 }, { 0.4, y + 0.06 }, 0.03, 0.1, 0, 0.5, 0.5)
		brush({ 0.4, y + 0.05 }, { 1.9, y - 0.35 }, { 3.2 - i * 0.12, y + 0.03 }, 0.03, 0, 0, 0.5, 0.5)
	end
	brush({ 1.5, 0.55 }, { 3.1, 1.15 }, { 3.85, 0.2 }, 0.24, 0.4, 0.05, 0.8, 0.4) -- the crest curls over
	brush({ 3.85, 0.3 }, { 3.9, -0.3 }, { 3.35, -0.1 }, 0.17, 0.05, 0, 0.4, 0.6)
	for i, r in { 0.44, 0.3, 0.16 } do -- rings on the water
		for j = 0, 7 do
			local a = j * math.pi / 4
			brush(
				polar({ 1.35, -0.12 }, a - 0.04, r * 1.7, r),
				polar({ 1.35, -0.12 }, a + math.pi / 8, r * 1.84, r * 1.08),
				polar({ 1.35, -0.12 }, a + math.pi / 4 + 0.04, r * 1.7, r),
				0.055,
				i * 0.08 - 0.08,
				0,
				0.2,
				0.2
			)
		end
	end
	for i = 0, 2 do -- lily pads
		local x, y = -0.5 - i * 1.05, 0.12 - (i % 2) * 0.42
		brush({ x - 0.34, y }, { x, y + 0.03 }, { x + 0.34, y }, 0.24 - i * 0.03, 0.85, 0.75, 0.2, 0.2)
		brush({ x - 0.3, y + 0.09 }, { x, y + 0.15 }, { x + 0.3, y + 0.09 }, 0.035, 0, 0, 0.5, 0.5)
		brush({ x, y }, { x + 0.15, y - 0.03 }, { x + 0.34, y - 0.08 }, 0.03, 0, 0, 0.8, 0.5)
	end
	for i = 0, 6 do -- drops
		local x, y = 3.3 - i * 0.55, 0.88 - (i * 0.618 % 1) * 0.12
		arc(brush, x, y, 0.035, 0, TWICE, 0.055 - i * 0.004, 0)
	end
end

-- The Cat Sith: a black cat stretched out in its leap, one white spot on the breast.
function DRAW.prowl(brush)
	brush({ -1.7, 0.16 }, { -2.7, 0.7 }, { -3.2, 0.1 }, 0.17, 0.95, 0.8, 0.3, 0.6) -- tail
	brush({ -3.15, 0.24 }, { -3.4, -0.36 }, { -3.92, 0.1 }, 0.16, 0.8, 0.5, 0.4, 0.3)
	for i = 0, 1 do -- hind legs, kicked back
		local y = -0.1 - i * 0.12
		brush({ -1.25, y + 0.05 }, { -1.9, y - 0.5 }, { -2.55 + i * 0.4, y - 0.3 }, 0.24, 0.95, 0.8, 0.3, 0.5)
		brush(
			{ -2.45 + i * 0.4, y - 0.3 },
			{ -2.8 + i * 0.4, y - 0.28 },
			{ -3.1 + i * 0.4, y - 0.42 },
			0.14,
			0.8,
			0.6,
			0.5,
			0.3
		)
	end
	for i = 0, 15 do -- body: haunch, waist, chest
		local t = i / 15
		local x, y = -1.6 + t * 3.5, 0.13 + sin(t * 6.3) * 0.1
		local tall = 0.44 + cos(t * 9.4) * 0.07 + t * 0.06
		brush({ x - 0.24, y }, { x, y + 0.01 }, { x + 0.24, y }, tall, 0.95, 0.9, 0.15, 0.15)
	end
	brush({ -1.7, 0.33 }, { -0.8, 0.52 }, { 0.2, 0.25 }, 0.045, 0.15, 0, 0.6, 0.4) -- light along the back
	brush({ 0.1, 0.27 }, { 0.9, 0.16 }, { 2, 0.44 }, 0.045, 0, 0, 0.4, 0.5)
	for i = 0, 1 do -- forelegs, reaching
		local y = -0.08 - i * 0.2
		brush({ 1.3, y }, { 2.3, y - 0.42 }, { 3.35 - i * 0.55, y - 0.36 }, 0.23, 0.9, 0.75, 0.3, 0.2)
		for j = 0, 2 do -- claws
			local cx, cy = 3.3 - i * 0.55, y - 0.27 - j * 0.09
			brush({ cx, cy }, { cx + 0.25, cy + 0.06 }, { cx + 0.5, cy - 0.08 }, 0.05, 0, 0, 0.7, 0.15)
		end
	end
	brush({ 1.95, 0.24 }, { 2.4, 0.5 }, { 3, 0.24 }, 0.46, 0.9, 0.85, 0.15, 0.2) -- head
	brush({ 2.25, 0.5 }, { 2.05, 0.8 }, { 1.72, 0.92 }, 0.2, 0.85, 0.6, 0.8, 0.2) -- ears, laid back
	brush({ 2.55, 0.52 }, { 2.4, 0.84 }, { 2.12, 0.97 }, 0.18, 0.85, 0.5, 0.8, 0.2)
	brush({ 2.46, 0.38 }, { 2.62, 0.46 }, { 2.82, 0.36 }, 0.12, 0, 0, 0.5, 0.5) -- eye
	brush({ 2.66, 0.33 }, { 2.665, 0.39 }, { 2.67, 0.45 }, 0.035, 1, 1, 0.5, 0.5)
	for i = 0, 2 do -- whiskers
		brush({ 2.85, 0.2 - i * 0.05 }, { 2.5, 0.12 - i * 0.12 }, { 2.05, 0.14 - i * 0.14 }, 0.022, 0, 0.1, 0.5, 0.3)
	end
	brush({ 1.6, -0.04 }, { 1.78, -0.12 }, { 1.95, -0.02 }, 0.15, 0, 0, 0.5, 0.5) -- the white spot
	for i = 0, 5 do -- what its paws leave in the air
		local x = 0.9 - i * 0.62
		brush({ x, -0.72 - (i % 2) * 0.1 }, { x - 0.5, -0.66 }, { x - 1.1, -0.78 }, 0.04, 0, 0.5, 0.5, 0.2)
	end
end

-- The Nemean lion: its mane, lock over lock, blown back off the cut.
function DRAW.mane(brush)
	for row = 0, 2 do
		for i = 0, 8 do
			local x = 3.75 - i * 0.72 - row * 0.24
			local y = -0.55 + row * 0.42
			local tall = 0.62 - i * 0.025
			brush(
				{ x, y - 0.18 },
				{ x - 0.12, y + tall },
				{ x - 1.25, y + tall * 0.55 },
				0.3,
				0.3 + row * 0.22,
				0.65 + row * 0.15,
				0.7,
				0.14
			)
			brush(
				{ x - 0.05, y - 0.08 },
				{ x - 0.17, y + tall * 0.96 },
				{ x - 1.1, y + tall * 0.58 },
				0.035,
				0,
				0.1,
				0.6,
				0.2
			)
			brush(
				{ x - 0.14, y - 0.2 },
				{ x - 0.3, y + tall * 0.6 },
				{ x - 1, y + tall * 0.36 },
				0.03,
				0.95,
				1,
				0.6,
				0.2
			)
		end
	end
	for i = 0, 3 do -- four claws lead
		local y = 0.42 - i * 0.3
		brush({ 1.7 - i * 0.12, y - 0.14 }, { 3, y + 0.16 }, { 3.96 - i * 0.1, y - 0.16 }, 0.1, 0.1, 0, 0.2, 0.7)
	end
end

-- Thoth: an ibis on the wing that draws the written scroll behind it, the moon on its head.
function DRAW.ibis(brush)
	for i = 0, 17 do -- the scroll
		local x = -3.7 + i * 0.29
		local y = if x < -1 then 0 - (x + 2.4) ^ 2 * 0.12 else -0.24 + (x - 0.2) ^ 2 * 0.09
		brush({ x - 0.24, y - 0.01 }, { x, y }, { x + 0.24, y }, 0.54, 0.75, 0.7, 0.1, 0.1)
	end
	for i = -1, 1, 2 do -- its edges
		brush({ -3.9, -0.3 + i * 0.27 }, { -2.4, 0.24 + i * 0.27 }, { -0.95, -0.11 + i * 0.27 }, 0.035, 0, 0, 0.4, 0.2)
		brush({ -1.05, -0.09 + i * 0.27 }, { 0.3, -0.42 + i * 0.27 }, { 1.3, -0.1 + i * 0.24 }, 0.035, 0, 0, 0.2, 0.4)
	end
	for i = 0, 7 do -- signs
		local x = -3.45 + i * 0.58
		local y = if x < -1 then 0 - (x + 2.4) ^ 2 * 0.09 else -0.23 + (x - 0.2) ^ 2 * 0.09
		if i % 4 == 0 then -- an eye
			brush({ x - 0.18, y }, { x, y + 0.13 }, { x + 0.18, y }, 0.035, 0, 0, 0.5, 0.5)
			brush({ x - 0.18, y }, { x, y - 0.09 }, { x + 0.18, y }, 0.03, 0, 0, 0.5, 0.5)
			brush({ x - 0.04, y }, { x, y }, { x + 0.04, y }, 0.08, 0, 0, 0.2, 0.2)
		elseif i % 4 == 1 then -- water
			for j = 0, 1 do
				brush(
					{ x - 0.18, y - 0.06 + j * 0.13 },
					{ x - 0.06, y + 0.08 + j * 0.13 },
					{ x, y - 0.03 + j * 0.13 },
					0.035,
					0,
					0,
					0.4,
					0.3
				)
				brush(
					{ x, y - 0.03 + j * 0.13 },
					{ x + 0.08, y - 0.12 + j * 0.13 },
					{ x + 0.18, y + j * 0.13 },
					0.035,
					0,
					0,
					0.3,
					0.4
				)
			end
		elseif i % 4 == 2 then -- the ankh
			arc(brush, x, y + 0.1, 0.06, 0, TWICE, 0.035, 0)
			brush({ x, y + 0.03 }, { x, y - 0.08 }, { x, y - 0.18 }, 0.045, 0, 0, 0.2, 0.2)
			brush({ x - 0.11, y - 0.02 }, { x, y - 0.02 }, { x + 0.11, y - 0.02 }, 0.045, 0, 0, 0.2, 0.2)
		else -- a feather
			brush({ x - 0.05, y - 0.18 }, { x - 0.1, y + 0.1 }, { x + 0.08, y + 0.18 }, 0.12, 0, 0.1, 0.8, 0.4)
		end
	end
	for i = 0, 6 do -- wing, thrown up and back
		local t = i / 6
		brush(
			{ 1.9 - t * 0.6, 0 },
			{ 1.5 - t * 0.9, 0.7 - t * 0.12 },
			{ 0.55 - t * 1.6, 0.93 - t * 0.5 },
			0.2,
			0.1 + t * 0.2,
			0.75 + t * 0.2,
			0.5,
			0.3
		)
		brush(
			{ 1.85 - t * 0.6, 0.05 },
			{ 1.48 - t * 0.9, 0.7 - t * 0.12 },
			{ 0.65 - t * 1.6, 0.9 - t * 0.5 },
			0.024,
			0,
			0,
			0.5,
			0.4
		)
	end
	brush({ 1, -0.06 }, { 1.7, -0.2 }, { 2.3, 0.06 }, 0.38, 0.2, 0.1, 0.5, 0.3) -- body
	brush({ 2.1, 0 }, { 2.6, -0.02 }, { 2.75, 0.34 }, 0.18, 0.5, 0.8, 0.4, 0.2) -- neck
	brush({ 2.62, 0.3 }, { 2.8, 0.48 }, { 3.02, 0.34 }, 0.2, 0.9, 0.85, 0.3, 0.4) -- head
	brush({ 2.95, 0.38 }, { 3.6, 0.4 }, { 3.95, -0.18 }, 0.1, 0.85, 0.3, 0.3, 0.3) -- the bent beak
	brush({ 2.95, 0.42 }, { 3.6, 0.45 }, { 3.93, -0.1 }, 0.025, 0, 0, 0.3, 0.3)
	arc(brush, 2.83, 0.4, 0.02, 0, TWICE, 0.045, 0) -- eye
	brush({ 2.55, 0.78 }, { 2.76, 0.42 }, { 3.02, 0.76 }, 0.1, 0, 0, 0.8, 0.15) -- the moon it wears
	arc(brush, 2.78, 0.79, 0.07, 0, TWICE, 0.13, 0.05)
end

-- The Moon Rabbit: moons that wax along the cut, and the rice that stretches between them.
function DRAW.mochi(brush)
	for i = 0, 3 do
		local x, y = 2.95 - i * 1.55, 0.05 - (i % 2) * 0.12
		local r = 0.8 - i * 0.12
		arc(brush, x, y, r * 0.38, 0, TWICE, r * 0.84, 0.62 + i * 0.08) -- the moon
		arc(brush, x, y, r * 0.86, 0, TWICE, 0.13, 0.4 + i * 0.05)
		arc(brush, x, y, r, 0, TWICE, 0.055, 0)
		if i < 2 then -- the rabbit in it
			local k = r / 0.8
			brush(
				{ x - 0.4 * k, y - 0.32 * k },
				{ x - 0.1 * k, y - 0.02 * k },
				{ x + 0.12 * k, y - 0.34 * k },
				0.36 * k,
				0,
				0.05,
				0.2,
				0.2
			)
			brush(
				{ x + 0.02 * k, y - 0.02 * k },
				{ x + 0.18 * k, y + 0.05 * k },
				{ x + 0.32 * k, y - 0.03 * k },
				0.27 * k,
				0,
				0,
				0.2,
				0.2
			)
			for j = 0, 1 do
				brush(
					{ x + (0.1 + j * 0.1) * k, y + 0.08 * k },
					{ x + (-0.04 + j * 0.16) * k, y + 0.32 * k },
					{ x + (-0.24 + j * 0.22) * k, y + 0.5 * k },
					0.11 * k,
					0,
					0,
					0.3,
					0.4
				)
			end
		end
	end
	for i = 0, 2 do -- rice, pulled long
		local x = 2.35 - i * 1.55
		brush({ x, -0.5 }, { x - 0.55, -0.98 + i * 0.06 }, { x - 1.15, -0.5 }, 0.15 - i * 0.02, 0, 0.1, 0.2, 0.2)
		brush({ x - 0.1, -0.36 }, { x - 0.6, -0.72 }, { x - 1.1, -0.34 }, 0.06, 0, 0.1, 0.3, 0.3)
	end
	for i = 0, 7 do -- flour
		local x, y = 3.7 - i * 0.98, 0.9 - (i * 0.618 % 1) * 0.3
		arc(brush, x, y, 0.025, 0, TWICE, 0.05, 0)
	end
end

-- Cronus: wheels of hours inside each other, and the sand running out of them.
function DRAW.sands(brush)
	for i, w in { { 2.9, 0.04, 0.88 }, { 1.15, -0.1, 0.62 }, { -0.2, 0.16, 0.46 } } do
		local x, y, r = w[1], w[2], w[3]
		local dim = i * 0.08
		arc(brush, x, y, r * 0.5, 0, TWICE, r * 0.8, 0.9)
		arc(brush, x, y, r, 0, TWICE, 0.1, 0.15 + dim)
		arc(brush, x, y, r * 0.8, 0, TWICE, 0.028, 0.35)
		for j = 0, 11 do -- hours
			local a = j * math.pi / 6
			local long = if j % 3 == 0 then 0.6 else 0.7
			brush(
				polar({ x, y }, a, r * long, r * long),
				polar({ x, y }, a, r * 0.8, r * 0.8),
				polar({ x, y }, a, r * 0.93, r * 0.93),
				if j % 3 == 0 then 0.07 else 0.035,
				0,
				0,
				0.3,
				0.3
			)
		end
		for j, a in { 1.1 + i, 3.6 + i * 1.7 } do -- hands
			local long = r * (if j == 1 then 0.72 else 0.5)
			brush(
				{ x, y },
				polar({ x, y }, a, long * 0.5, long * 0.5),
				polar({ x, y }, a, long, long),
				0.085,
				0,
				0,
				0.4,
				0.2
			)
		end
		arc(brush, x, y, 0.03, 0, TWICE, 0.07, 0)
	end
	for i = 0, 5 do -- sand
		local y = 0.5 - i * 0.2
		brush(
			{ -0.3 - i * 0.05, y * 0.7 },
			{ -1.8, y * 0.5 + 0.3 },
			{ -3.9 + (i * 0.618 % 1) * 1.1, y - 0.25 },
			0.1,
			0.1 + i * 0.1,
			0.8,
			0.5,
			0.15
		)
	end
	for i = 0, 17 do
		local x = -0.7 - i * 0.18
		local y = -0.55 + (i * 0.618 % 1) * 1.2
		arc(brush, x, y, 0.012, 0, TWICE, 0.04 + (i % 3) * 0.012, 0)
	end
end

-- Durandal: Roland's horn, the call that leaves it, and the lilies of France.
function DRAW.olifant(brush)
	brush({ -3.85, 0.42 }, { -2.7, -0.52 }, { -1.1, -0.42 }, 0.24, 0.5, 0.35, 0.8, 0.1) -- the horn
	for i = 0, 9 do -- widening to its bell
		local t = i / 9
		local x, y = -1.35 + t * 1.6, -0.43 + t * t * 0.42
		brush({ x - 0.2, y - 0.05 }, { x, y }, { x + 0.2, y + 0.06 }, 0.24 + t * 0.26, 0.4, 0.3, 0.15, 0.15)
	end
	brush({ 0.46, -0.24 }, { 0.3, 0.02 }, { 0.2, 0.32 }, 0.12, 0, 0, 0.3, 0.3)
	brush({ -3.6, 0.3 }, { -2.6, -0.42 }, { -1.1, -0.31 }, 0.04, 0, 0, 0.5, 0.2)
	brush({ -1.2, -0.29 }, { -0.4, -0.26 }, { 0.26, 0.12 }, 0.05, 0, 0, 0.2, 0.4)
	for i, b in { { -2.75, -0.13 }, { -1.55, -0.42 }, { -0.35, -0.3 } } do -- its bands
		local tall = 0.12 + i * 0.045
		brush({ b[1] - 0.05, b[2] - tall }, { b[1] + 0.03, b[2] }, { b[1] + 0.02, b[2] + tall }, 0.09, 0, 0, 0.3, 0.3)
	end
	for i = 0, 6 do -- the call, ring after ring
		local x, tall = 0.95 + i * 0.44, 0.26 + i * 0.1
		brush(
			{ x - tall * 0.4, 0.04 - tall },
			{ x + tall * 0.55, 0.04 },
			{ x - tall * 0.4, 0.04 + tall },
			0.17,
			0.75 - i * 0.12,
			0.75 - i * 0.12,
			0.8,
			0.2
		)
		brush(
			{ x - tall * 0.3, 0.04 - tall * 0.85 },
			{ x + tall * 0.6 + 0.04, 0.04 },
			{ x - tall * 0.3, 0.04 + tall * 0.85 },
			0.035,
			0,
			0,
			0.6,
			0.3
		)
	end
	for i, w in { { -0.5, 0.55, 0.34 }, { -1.75, 0.42, 0.27 }, { -2.8, 0.6, 0.2 } } do -- lilies
		local x, y, k = w[1], w[2], w[3]
		local heat = i * 0.08
		brush({ x, y - k * 0.4 }, { x + k * 0.45, y + k * 0.3 }, { x, y + k * 1.1 }, k * 0.42, heat, heat, 0.6, 0.2)
		brush({ x, y - k * 0.4 }, { x - k * 0.45, y + k * 0.3 }, { x, y + k * 1.1 }, k * 0.42, heat, heat, 0.6, 0.2)
		for side = -1, 1, 2 do
			brush(
				{ x + side * k * 0.1, y - k * 0.35 },
				{ x + side * k * 0.75, y + k * 1.2 },
				{ x + side * k * 1.05, y + k * 0.05 },
				k * 0.27,
				heat,
				heat,
				0.5,
				0.3
			)
			brush(
				{ x + side * k * 0.08, y - k * 0.4 },
				{ x + side * k * 0.2, y - k * 0.8 },
				{ x + side * k * 0.55, y - k * 0.85 },
				k * 0.18,
				heat,
				heat,
				0.5,
				0.3
			)
		end
		brush({ x - k * 0.5, y - k * 0.4 }, { x, y - k * 0.38 }, { x + k * 0.5, y - k * 0.4 }, k * 0.18, 0, 0, 0.2, 0.2)
	end
end

-- The giant centipede: plate after plate, a leg on each side of every one.
function DRAW.manyleg(brush)
	local function spine(t: number): (number, number)
		return -3.7 + t * 6.5, sin(t * 7.5) * 0.17 * (1 - t * 0.6)
	end
	for i = 0, 17 do -- legs
		local x, y = spine(i / 17)
		local long = 0.5 + i * 0.018
		for side = -1, 1, 2 do
			local step = sin(i * 1.3) * 0.12
			local knee = { x - 0.02 + step, y + side * long * 0.85 }
			local foot = { x - 0.42 + step * 2, y + side * long * 1.25 }
			brush({ x, y + side * 0.12 }, { x + 0.16, y + side * long * 0.6 }, knee, 0.085, 0.25, 0.1, 0.3, 0.3)
			brush(
				{ knee[1] + 0.03, knee[2] - side * 0.04 },
				{ x - 0.1 + step, y + side * long * 1.15 },
				foot,
				0.06,
				0.1,
				0,
				0.3,
				0.15
			)
		end
	end
	for i = 0, 17 do -- plates, each over the one behind
		local x, y = spine(i / 17)
		local tall = 0.17 + i * 0.0075
		brush({ x - 0.27, y }, { x, y + 0.01 }, { x + 0.27, y }, tall * 2, 1, 0.8, 0.2, 0.2)
		brush({ x + 0.2, y - tall * 0.8 }, { x + 0.32, y }, { x + 0.2, y + tall * 0.8 }, 0.05, 0.15, 0.15, 0.4, 0.4)
		brush({ x - 0.12, y + tall * 0.5 }, { x, y + tall * 0.62 }, { x + 0.12, y + tall * 0.5 }, 0.045, 0, 0, 0.5, 0.5)
	end
	for side = -1, 1, 2 do
		brush({ 3.05, side * 0.12 }, { 2.9, side * 0.85 }, { 1.9, side * 0.92 }, 0.045, 0, 0.2, 0.5, 0.15) -- feelers
		brush({ 3.1, side * 0.2 }, { 3.65, side * 0.62 }, { 3.96, side * 0.05 }, 0.15, 0.2, 0, 0.4, 0.15) -- fangs
	end
	brush({ 2.7, 0 }, { 3, 0.02 }, { 3.4, 0 }, 0.56, 0.6, 0.35, 0.2, 0.3) -- head
	brush({ 2.8, 0.18 }, { 3.02, 0.24 }, { 3.24, 0.17 }, 0.05, 0, 0, 0.5, 0.5)
	arc(brush, 3.18, 0.12, 0.03, 0, TWICE, 0.055, 0)
	arc(brush, 3.18, -0.12, 0.03, 0, TWICE, 0.055, 0)
end

-- Ruyi Jingu Bang: the pillar that steadied the sea, gold at both ends, over the cloud the Monkey King rides.
function DRAW.pillar(brush)
	for i = 0, 6 do -- the cloud, rolled at every end
		local x = 3.3 - i * 1.02
		local y = -0.42 - (i % 2) * 0.12
		local r = 0.3 - i * 0.016
		brush({ x - 1.4, y - 0.3 }, { x - 0.5, y - 0.4 }, { x + 0.1, y - r * 0.7 }, 0.26, 0.3, 0.05, 0.7, 0.2)
		for j = 0, 2 do -- round and pale
			local w = 0.42 - j * 0.12
			brush(
				{ x - w, y - 0.1 + j * 0.1 },
				{ x, y - 0.06 + j * 0.1 },
				{ x + w, y - 0.1 + j * 0.1 },
				r * 0.95,
				0.12,
				0.05,
				0.15,
				0.15
			)
		end
		arc(brush, x + 0.02, y, r * 0.62, -0.4, 3.9, 0.04, 0.6) -- one curl
		arc(brush, x - 0.05, y - 0.02, r * 0.26, 1.2, 4.6, 0.035, 0.6)
	end
	brush({ -3.7, 0.12 }, { 0, 0.5 }, { 3.75, 0.2 }, 0.42, 0.85, 0.75, 0.12, 0.12) -- the pillar
	brush({ -3.5, 0.24 }, { 0, 0.63 }, { 3.6, 0.32 }, 0.06, 0.1, 0, 0.4, 0.4) -- light along it
	brush({ -3.5, 0 }, { 0, 0.35 }, { 3.6, 0.07 }, 0.03, 0.4, 0.3, 0.4, 0.4)
	brush({ 2.75, 0.27 }, { 3.3, 0.25 }, { 3.85, 0.19 }, 0.52, 0.3, 0.12, 0.12, 0.14) -- its golden ends
	brush({ -3.88, 0.1 }, { -3.4, 0.17 }, { -2.85, 0.23 }, 0.5, 0.5, 0.35, 0.14, 0.12)
	for i, x in { 2.72, 3.02, 3.55, -2.85, -3.15, -3.62 } do -- rings
		local y = 0.33 - (x * x) * 0.0105 + x * 0.008
		brush(
			{ x - 0.03, y - 0.25 },
			{ x + 0.05, y },
			{ x - 0.03, y + 0.25 },
			if i % 3 == 1 then 0.09 else 0.05,
			0,
			0,
			0.3,
			0.3
		)
	end
	for i = 0, 6 do -- the writing on it
		local x = -1.8 + i * 0.6
		local y = 0.345 - x * x * 0.0105 + x * 0.008
		brush({ x - 0.12, y + 0.09 }, { x, y + 0.1 }, { x + 0.12, y + 0.09 }, 0.035, 0, 0, 0.3, 0.3)
		brush({ x, y + 0.13 }, { x + 0.01, y }, { x - 0.02 - (i % 2) * 0.06, y - 0.14 }, 0.035, 0, 0, 0.3, 0.3)
		brush({ x - 0.13, y - 0.1 + (i % 3) * 0.05 }, { x, y - 0.06 }, { x + 0.13, y - 0.11 }, 0.03, 0, 0, 0.3, 0.3)
	end
	for i = 0, 1 do -- silk
		brush({ 2.5, 0.42 - i * 0.05 }, { 1.5, 1.08 - i * 0.2 }, { 0.3, 0.78 - i * 0.05 }, 0.12, 0.2, 0.6, 0.4, 0.2)
		brush({ 0.45, 0.79 - i * 0.05 }, { -0.7, 0.55 + i * 0.12 }, { -1.7, 0.88 - i * 0.08 }, 0.1, 0.6, 0.9, 0.3, 0.15)
	end
end

-- Circe: three boars at full charge, bristles up.
function DRAW.swine(brush)
	for n = 2, 0, -1 do
		local x, y, k = 2.55 - n * 2.3, 0.02 + (n % 2) * 0.16, 1 - n * 0.13
		local function at(a: number, b: number): { number }
			return { x + a * k, y + b * k }
		end
		for i = 0, 1 do -- legs, thrown forward and back
			brush(
				at(0.1 - i * 0.2, -0.2),
				at(0.6 - i * 0.2, -0.45),
				at(0.75 - i * 0.3, -0.82),
				0.16 * k,
				0.9,
				0.7,
				0.3,
				0.3
			)
			brush(
				at(-1.2 + i * 0.2, -0.15),
				at(-1.75 + i * 0.2, -0.4),
				at(-1.95 + i * 0.35, -0.78),
				0.17 * k,
				0.9,
				0.7,
				0.3,
				0.3
			)
		end
		for i = 0, 7 do -- body, heavy at the shoulder
			local t = i / 7
			brush(
				at(-1.4 + t * 1.55, 0.06),
				at(-1.2 + t * 1.55, 0.09),
				at(-1 + t * 1.55, 0.06),
				(0.52 + sin(t * 2.6) * 0.3) * k,
				0.85,
				0.7,
				0.2,
				0.2
			)
		end
		brush(at(0.05, 0.05), at(0.7, 0.06), at(1.3, -0.22), 0.52 * k, 0.65, 0.45, 0.2, 0.3) -- head
		brush(at(1.2, -0.08), at(1.3, -0.2), at(1.28, -0.34), 0.13 * k, 0.05, 0.05, 0.3, 0.3) -- snout
		brush(at(0.35, 0.28), at(0.3, 0.6), at(-0.05, 0.72), 0.2 * k, 0.6, 0.3, 0.7, 0.2) -- ear
		brush(at(0.85, -0.32), at(1.35, -0.42), at(1.2, 0.14), 0.11 * k, 0, 0, 0.6, 0.15) -- tusk
		brush(at(0.55, 0.14), at(0.65, 0.2), at(0.76, 0.12), 0.075 * k, 0, 0, 0.4, 0.4) -- eye
		for i = 0, 6 do -- bristles
			local a = 0.15 - i * 0.24
			brush(
				at(a, 0.34 - i * 0.02),
				at(a - 0.1, 0.62),
				at(a - 0.42, 0.72 - i * 0.05),
				0.07 * k,
				0.1,
				0.4,
				0.7,
				0.15
			)
		end
		brush(at(-1.35, 0.2), at(-1.75, 0.5), at(-1.85, 0.16), 0.05 * k, 0.1, 0.1, 0.4, 0.4) -- tail
		brush(at(-1.85, 0.16), at(-1.72, 0), at(-2.05, 0.1), 0.045 * k, 0.1, 0.1, 0.4, 0.3)
	end
	for i = 0, 9 do -- bubbles of the potion
		local x, y = 3.6 - i * 0.78, 0.86 - (i * 0.618 % 1) * 0.3
		arc(brush, x, y, 0.045 + (i % 3) * 0.02, 0, TWICE, 0.028, 0)
	end
end

-- Skofnung: the forearm of a bear, fur blown back, and its five claws.
function DRAW.paw(brush)
	for row = 0, 2 do -- shaggy fur along the arm
		for i = 0, 10 do
			local x = 2 - i * 0.5 - row * 0.12
			local y = 0.42 - row * 0.42
			local fall = i * 0.022
			brush(
				{ x + 0.3, y - fall * 0.4 },
				{ x - 0.3, y + 0.16 - fall },
				{ x - 1.05, y - 0.12 + row * 0.05 },
				0.42 - i * 0.02,
				0.62 + row * 0.12,
				0.95,
				0.4,
				0.12
			)
			brush(
				{ x + 0.2, y + 0.1 - fall * 0.4 },
				{ x - 0.3, y + 0.24 - fall },
				{ x - 0.95, y - 0.05 + row * 0.05 },
				0.032,
				0.05,
				0.3,
				0.5,
				0.2
			)
		end
	end
	brush({ 1.4, 0 }, { 2.1, 0.04 }, { 2.75, 0 }, 0.95, 0.8, 0.65, 0.2, 0.2) -- the palm
	brush({ 1.75, -0.02 }, { 2.05, 0.1 }, { 2.35, -0.02 }, 0.62, 0.25, 0.2, 0.2, 0.2) -- its pad
	for i = 0, 4 do
		local y = 0.62 - i * 0.31
		local x = 2.75 - math.abs(i - 2) * 0.12
		brush({ x - 0.2, y }, { x + 0.05, y + 0.01 }, { x + 0.24, y }, 0.34, 0.7, 0.6, 0.2, 0.2) -- toes
		brush({ x - 0.08, y }, { x + 0.04, y + 0.01 }, { x + 0.15, y }, 0.17, 0.2, 0.15, 0.2, 0.2)
		brush({ x + 0.24, y }, { x + 0.75, y + 0.14 }, { x + 1.15, y - 0.14 }, 0.13, 0, 0, 0.25, 0.12) -- claws
	end
end

-- The Sibyl: a scroll that burns from its far end while it unrolls.
function DRAW.pages(brush)
	local function lie(x: number): number
		return sin(x * 1.15) * 0.16
	end
	for i = 0, 17 do -- the sheet
		local x = -1.9 + i * 0.3
		brush({ x - 0.24, lie(x - 0.24) }, { x, lie(x) }, { x + 0.24, lie(x + 0.24) }, 0.7, 0.45, 0.4, 0.1, 0.1)
	end
	for side = -1, 1, 2 do -- its edges
		for i = 0, 4 do
			local x = -1.8 + i
			brush(
				{ x, lie(x) + side * 0.46 },
				{ x + 0.5, lie(x + 0.5) + side * 0.46 },
				{ x + 1.02, lie(x + 1.02) + side * 0.46 },
				0.045,
				0,
				0,
				0.3,
				0.3
			)
		end
	end
	for row = 0, 4 do -- lines of verse
		local x = -1.7 + (row % 2) * 0.1
		while x < 2.95 do
			local long = 0.12 + (x * 7.3 + row * 0.37) % 0.24
			local y = 0.3 - row * 0.15
			brush(
				{ x, lie(x) + y },
				{ x + long / 2, lie(x + long / 2) + y + 0.012 },
				{ x + long, lie(x + long) + y },
				0.055,
				1,
				1,
				0.3,
				0.3
			)
			x += long + 0.1
		end
	end
	brush({ 3.42, -0.62 }, { 3.5, 0 }, { 3.42, 0.62 }, 0.42, 0.6, 0.6, 0.2, 0.2) -- the roll it comes off
	brush({ 3.36, -0.56 }, { 3.44, 0 }, { 3.36, 0.56 }, 0.07, 0, 0, 0.3, 0.3)
	arc(brush, 3.44, 0.62, 0.1, 0, TWICE, 0.045, 0)
	arc(brush, 3.44, -0.62, 0.1, 0, TWICE, 0.045, 0)
	for i = 0, 8 do -- fire eats the other end
		local y = -0.5 + i * 0.125
		local long = 1 + (i * 0.618 % 1) * 0.9
		brush({ -1.35, y }, { -1.9 - long * 0.3, y + 0.24 }, { -2 - long, y + 0.1 }, 0.27, 0.1, 0.7, 0.4, 0.12)
		brush({ -1.45, y }, { -1.9 - long * 0.2, y + 0.16 }, { -2 - long * 0.6, y + 0.08 }, 0.1, 0, 0, 0.5, 0.15)
	end
	for i = 0, 9 do -- ash
		local x, y = -2.6 - (i * 0.37 % 1) * 1.3, -0.75 + (i * 0.618 % 1) * 1.6
		brush({ x, y }, { x - 0.06, y + 0.06 }, { x - 0.16, y + 0.02 }, 0.07, 0, 0.3, 0.6, 0.4)
	end
end

-- The Nue: a rolling black cloud with a tiger's stripes in it, and the snake it has for a tail.
function DRAW.nue(brush)
	for i = 0, 8 do -- the cloud
		local x = 3.2 - i * 0.62
		local y = if i % 2 == 0 then 0.24 else -0.24
		local r = 0.5 - i * 0.018
		brush({ x - 0.55, y }, { x, y + 0.02 }, { x + 0.5, y }, r * 1.15, 1, 0.9, 0.35, 0.35)
		arc(brush, x, y, r * 0.86, if i % 2 == 0 then -0.3 else 2.8, if i % 2 == 0 then 3.2 else 6.2, 0.055, 0.1)
		arc(brush, x + 0.04, y, r * 0.42, 0.6, 4.4, 0.04, 0.3)
	end
	for i = 0, 7 do -- stripes
		local x = 3 - i * 0.62
		brush({ x + 0.1, 0.7 - i * 0.02 }, { x - 0.22, 0.25 }, { x - 0.02, -0.12 }, 0.13, 0, 0.1, 0.5, 0.12)
		brush({ x - 0.25, -0.7 + i * 0.02 }, { x - 0.02, -0.36 }, { x - 0.3, -0.08 }, 0.11, 0, 0.1, 0.5, 0.12)
	end
	for i = 0, 3 do -- a tiger's paw leads
		local y = 0.36 - i * 0.24
		brush({ 3.25, y }, { 3.7, y + 0.12 }, { 3.97, y - 0.12 }, 0.1, 0, 0, 0.3, 0.12)
	end
	brush({ -1.7, 0.1 }, { -2.2, 0.62 }, { -2.65, 0.06 }, 0.24, 0.7, 0.55, 0.3, 0.2) -- the snake
	brush({ -2.6, 0.12 }, { -2.98, -0.5 }, { -3.35, 0 }, 0.2, 0.55, 0.4, 0.2, 0.2)
	brush({ -1.8, 0.24 }, { -2.2, 0.68 }, { -2.58, 0.2 }, 0.035, 0, 0, 0.5, 0.4)
	brush({ -2.7, -0.02 }, { -2.98, -0.38 }, { -3.3, 0.06 }, 0.035, 0, 0, 0.5, 0.4)
	brush({ -3.25, -0.08 }, { -3.5, 0.22 }, { -3.8, 0.12 }, 0.28, 0.4, 0.25, 0.3, 0.3)
	arc(brush, -3.55, 0.17, 0.02, 0, TWICE, 0.05, 0)
	brush({ -3.78, 0.1 }, { -3.88, 0.08 }, { -3.97, 0.17 }, 0.025, 0, 0, 0.5, 0.2)
	brush({ -3.78, 0.1 }, { -3.88, 0.04 }, { -3.97, -0.02 }, 0.025, 0, 0, 0.5, 0.2)
end

-- The Sampo: the rim of the great mill, its lid of stars, and the flour, salt and gold it grinds.
function DRAW.mill(brush)
	local function rim(t: number, up: number): { number } -- a slice of a wheel far too big to see whole
		local x = -3.6 + t * 7.3
		return { x, up + 0.3 - (x * x) * 0.026 }
	end
	for i = 0, 12 do -- teeth
		local t = (i + 0.5) / 13
		brush(rim(t - 0.022, 0.28), rim(t, 0.52), rim(t + 0.022, 0.28), 0.2, 0.25, 0.25, 0.4, 0.4)
		brush(rim(t - 0.012, 0.2), rim(t, 0.42), rim(t + 0.012, 0.2), 0.17, 0.5, 0.5, 0.4, 0.4)
	end
	for i = 0, 17 do -- the lid
		local t = i / 17
		brush(rim(t - 0.04, 0), rim(t, 0), rim(t + 0.04, 0), 0.62, 0.95, 0.9, 0.1, 0.1)
	end
	for _, up in { 0.3, -0.28 } do
		for i = 0, 5 do
			local t = i / 6
			brush(rim(t, up), rim(t + 1 / 12, up), rim(t + 1 / 6 + 0.01, up), 0.06, 0, 0, 0.3, 0.3)
		end
	end
	for i = 0, 15 do -- stars on it
		local at = rim(0.03 + i / 16, -0.18 + (i * 0.618 % 1) * 0.38)
		local r = if i % 4 == 0 then 0.15 else 0.07
		for j = 0, 1 do
			local a = j * math.pi / 2
			brush(polar(at, a, r, r), at, polar(at, a + math.pi, r, r), r * 0.42, 0, 0, 0.9, 0.9)
		end
	end
	for i = 0, 12 do -- what it grinds
		local from = rim(0.9 - i * 0.065, -0.34)
		local fall = 0.35 + (i * 0.618 % 1) * 0.3
		brush(
			from,
			{ from[1] - 0.3, from[2] - fall * 0.35 },
			{ from[1] - 0.85, math.max(from[2] - fall, -0.96) },
			0.12,
			0.05,
			0.55,
			0.5,
			0.12
		)
	end
	for i = 0, 15 do
		local x, y = 2.8 - i * 0.42, -0.62 - (i * 0.618 % 1) * 0.3
		arc(brush, x, y, 0.012, 0, TWICE, 0.045 + (i % 3) * 0.015, 0)
	end
end

-- Nuada: three silver strands woven over and under each other, tied off in a knot at the front.
function DRAW.knots(brush)
	local function strand(n: number, x: number): number
		return sin(x * 2.1 + n * math.pi * 2 / 3) * (0.5 - math.max(0, -x - 1) * 0.1)
	end
	for i = 0, 23 do -- each step draws the lower strands first
		local x = -3.8 + i * 0.25
		local order = { 0, 1, 2 }
		table.sort(order, function(a, b)
			return math.cos(x * 4.2 + a * 2.09) < math.cos(x * 4.2 + b * 2.09)
		end)
		for _, n in order do
			local a, b, c = { x, strand(n, x) }, { x + 0.14, strand(n, x + 0.14) }, { x + 0.29, strand(n, x + 0.29) }
			brush(a, b, c, 0.24, 1, 1, 0.1, 0.1)
			brush(a, b, c, 0.16, 0.35 + n * 0.1, 0.35 + n * 0.1, 0.1, 0.1)
			brush({ x, a[2] + 0.035 }, { x + 0.14, b[2] + 0.035 }, { x + 0.29, c[2] + 0.035 }, 0.04, 0, 0, 0.1, 0.1)
		end
	end
	for _, w in { { 0.19, 1 }, { 0.12, 0.2 }, { 0.035, 0 } } do -- the knot of three
		for j = 0, 2 do
			local a = j * math.pi * 2 / 3
			local mid = polar({ 2.95, 0 }, a, 0.36, 0.36)
			arc(brush, mid[1], mid[2], 0.38, 0, TWICE, w[1], w[2])
		end
		arc(brush, 2.95, 0, 0.42, 0, TWICE, w[1] * 0.7, w[2])
	end
	for i = 0, 3 do -- silver fingers
		local y = 0.33 - i * 0.22
		brush({ 3.55, y }, { 3.8, y + 0.05 }, { 3.98, y - 0.02 }, 0.12, 0, 0, 0.3, 0.2)
	end
end

-- Ame-no-nuhoko: the whirl it stirs in the sea, and the drops that harden into islands behind it.
function DRAW.brine(brush)
	for arm = 0, 4 do -- the whirl
		local a = arm * math.pi * 2 / 5
		for i = 0, 6 do
			local t, u = i / 7, (i + 1) / 7
			local function on(v: number, more: number): { number }
				return polar({ 2.4, 0.02 }, a + v * 3.6, (1.5 - v * 1.35) + more, (0.88 - v * 0.8) + more * 0.6)
			end
			brush(
				on(t, 0),
				on((t + u) / 2, 0),
				on(u + 0.03, 0),
				0.24 * (1 - t * 0.6),
				0.85 - t * 0.5,
				0.75 - t * 0.5,
				0.2,
				0.2
			)
			brush(on(t, 0.05), on((t + u) / 2, 0.05), on(u + 0.03, 0.05), 0.05 * (1 - t * 0.4), 0, 0, 0.2, 0.2)
		end
	end
	arc(brush, 2.4, 0.02, 0.05, 0, TWICE, 0.12, 0)
	for i = 0, 4 do -- the wake
		local y = 0.62 - i * 0.3
		brush({ 1.6, y }, { -0.6, y * 0.3 - 0.35 }, { -3.7 + i * 0.35, y * 0.4 - 0.3 }, 0.19, 0.75, 0.95, 0.4, 0.12)
		brush({ 1.4, y + 0.04 }, { -0.6, y * 0.3 - 0.29 }, { -3.2 + i * 0.35, y * 0.4 - 0.25 }, 0.04, 0, 0.2, 0.4, 0.2)
	end
	for i = 0, 2 do -- islands
		local x, y, k = 0.1 - i * 1.45, 0.05 - i * 0.05, 1 - i * 0.2
		brush({ x - 0.62 * k, y }, { x - 0.1, y + 0.75 * k }, { x + 0.6 * k, y }, 0.36 * k, 0.9, 0.8, 0.5, 0.5)
		brush(
			{ x - 0.3 * k, y + 0.04 },
			{ x + 0.05, y + 0.42 * k },
			{ x + 0.34 * k, y + 0.02 },
			0.26 * k,
			0.8,
			0.8,
			0.4,
			0.4
		)
		brush(
			{ x - 0.55 * k, y + 0.12 * k },
			{ x - 0.1, y + 0.92 * k },
			{ x + 0.5 * k, y + 0.12 * k },
			0.04,
			0,
			0,
			0.5,
			0.5
		)
		brush(
			{ x + 0.05 * k, y + 0.44 * k },
			{ x + 0.12 * k, y + 0.6 * k },
			{ x + 0.04 * k, y + 0.78 * k },
			0.035,
			0.1,
			0.1,
			0.3,
			0.3
		) -- a pine on top
		for j = 0, 1 do
			brush(
				{ x - (0.24 - j * 0.09) * k, y + (0.68 + j * 0.13) * k },
				{ x + 0.04 * k, y + (0.76 + j * 0.13) * k },
				{ x + (0.3 - j * 0.09) * k, y + (0.68 + j * 0.13) * k },
				0.075 * k,
				0.15,
				0.15,
				0.5,
				0.5
			)
		end
		brush({ x - 0.8 * k, y - 0.08 }, { x, y - 0.2 }, { x + 0.8 * k, y - 0.08 }, 0.06, 0, 0, 0.5, 0.5) -- surf round it
	end
	for i = 0, 8 do -- drops
		local x, y = 1.5 - i * 0.58, 0.9 - (i * 0.618 % 1) * 0.16
		brush({ x, y - 0.05 }, { x + 0.03, y }, { x, y + 0.08 }, 0.08 - i * 0.004, 0, 0, 0.3, 0.7)
	end
end

-- Ammit: a crocodile that lunges, jaws open, a lion's mane behind its head.
function DRAW.croc(brush)
	brush({ -1.6, 0 }, { -2.7, 0.4 }, { -3.95, -0.32 }, 0.42, 0.9, 0.7, 0.2, 0.7) -- tail
	for i = 0, 11 do -- body
		local t = i / 11
		local x = -1.9 + t * 3
		brush({ x - 0.24, -0.02 }, { x, 0 }, { x + 0.24, -0.02 }, 0.55 + sin(t * 3) * 0.24, 0.92, 0.85, 0.15, 0.15)
	end
	for i = 0, 1 do -- legs
		brush({ 0.7 - i * 2.1, -0.25 }, { 0.85 - i * 2.1, -0.62 }, { 0.35 - i * 2.1, -0.82 }, 0.24, 0.85, 0.7, 0.3, 0.3)
		for j = 0, 2 do
			brush(
				{ 0.4 - i * 2.1, -0.76 },
				{ 0.6 - i * 2.1 + j * 0.05, -0.8 },
				{ 0.62 - i * 2.1 + j * 0.13, -0.93 + j * 0.07 },
				0.05,
				0,
				0,
				0.4,
				0.2
			)
		end
	end
	for row = 0, 2 do -- scales
		for i = 0, 11 do
			local x, y = 0.95 - i * 0.27 - (row % 2) * 0.13, 0.12 - row * 0.15
			brush({ x + 0.08, y + 0.07 }, { x - 0.09, y }, { x + 0.08, y - 0.07 }, 0.03, 0.15, 0.15, 0.4, 0.4)
		end
	end
	for i = 0, 15 do -- ridges
		local x = 0.9 - i * 0.29
		local y = 0.32 - math.max(0, i - 8) * 0.035
		brush({ x + 0.12, y - 0.06 }, { x, y + 0.2 }, { x - 0.16, y + 0.24 }, 0.12, 0.35, 0.1, 0.5, 0.15)
	end
	for i = 0, 7 do -- mane
		local y = 0.46 - i * 0.13
		brush({ 1.35, y * 0.8 }, { 0.9, y * 1.5 + 0.12 }, { 0.12 + (i % 2) * 0.2, y * 1.55 }, 0.2, 0.2, 0.6, 0.5, 0.12)
		brush({ 1.3, y * 0.8 }, { 0.9, y * 1.45 + 0.13 }, { 0.3 + (i % 2) * 0.2, y * 1.55 }, 0.03, 0, 0, 0.5, 0.2)
	end
	brush({ 1.1, 0.12 }, { 1.8, 0.42 }, { 2.3, 0.4 }, 0.6, 0.8, 0.75, 0.2, 0.2) -- skull
	brush({ 1.9, 0.38 }, { 3, 0.42 }, { 3.92, 0.68 }, 0.32, 0.75, 0.6, 0.2, 0.35) -- upper jaw
	brush({ 1.3, -0.12 }, { 2.5, -0.32 }, { 3.7, -0.5 }, 0.27, 0.8, 0.6, 0.3, 0.4) -- lower jaw
	brush({ 3.62, 0.74 }, { 3.8, 0.88 }, { 3.93, 0.72 }, 0.12, 0.5, 0.5, 0.5, 0.5) -- nostril
	brush({ 1.8, 0.62 }, { 2.05, 0.84 }, { 2.32, 0.58 }, 0.2, 0.7, 0.65, 0.4, 0.4) -- brow
	brush({ 1.94, 0.6 }, { 2.08, 0.7 }, { 2.24, 0.58 }, 0.12, 0, 0, 0.5, 0.5) -- eye
	brush({ 2.09, 0.55 }, { 2.1, 0.62 }, { 2.09, 0.69 }, 0.04, 1, 1, 0.5, 0.5)
	for i = 0, 8 do -- teeth
		local t = i / 8
		local x = 2.15 + t * 1.65
		local long = 0.2 + (i % 3) * 0.05
		brush(
			{ x, 0.28 + t * t * 0.24 },
			{ x + 0.04, 0.2 + t * t * 0.24 },
			{ x + 0.02, 0.28 + t * t * 0.24 - long },
			0.1,
			0,
			0,
			0.3,
			0.15
		)
		if i < 8 then
			brush(
				{ x - 0.05, -0.2 - t * 0.2 },
				{ x, -0.12 - t * 0.2 },
				{ x - 0.02, -0.2 - t * 0.2 + long },
				0.09,
				0,
				0,
				0.3,
				0.15
			)
		end
	end
end

-- Kun and Peng: the great fish, tail first, that turns into the great bird along its own length.
function DRAW.kunpeng(brush)
	for side = -1, 1, 2 do -- flukes
		brush({ -3, 0 }, { -3.35, side * 0.3 }, { -3.95, side * 0.72 }, 0.26, 0.85, 0.5, 0.3, 0.15)
		brush({ -3.05, side * 0.02 }, { -3.35, side * 0.36 }, { -3.9, side * 0.75 }, 0.035, 0, 0, 0.4, 0.2)
	end
	for i = 0, 15 do -- one body for both
		local t = i / 15
		local x = -3.1 + t * 5.6
		brush(
			{ x - 0.26, sin(t * 3.4) * 0.08 },
			{ x, sin(t * 3.4) * 0.08 + 0.01 },
			{ x + 0.26, sin(t * 3.4) * 0.08 },
			0.2 + sin(math.min(1, t * 1.05) * 2.6) * 0.5,
			0.95 - t * 0.55,
			0.9 - t * 0.55,
			0.15,
			0.15
		)
	end
	for row = 0, 2 do -- scales, on the fish's half
		for i = 0, 8 do
			local x, y = -0.2 - i * 0.29 - (row % 2) * 0.14, 0.2 - row * 0.16
			if math.abs(y - 0.05) < 0.24 - i * 0.012 then
				brush({ x + 0.06, y + 0.1 }, { x - 0.14, y }, { x + 0.06, y - 0.1 }, 0.035, 0.1, 0.1, 0.4, 0.4)
			end
		end
	end
	brush({ -0.9, -0.2 }, { -1.5, -0.45 }, { -2, -0.8 }, 0.24, 0.75, 0.5, 0.3, 0.15) -- a fin
	brush({ -0.95, -0.24 }, { -1.5, -0.5 }, { -1.95, -0.82 }, 0.03, 0, 0, 0.4, 0.2)
	for i = 0, 9 do -- the wing, on the bird's
		local t = i / 9
		brush(
			{ 2.05 - t * 0.9, 0.12 },
			{ 1.75 - t * 1.35, 0.86 - t * 0.06 },
			{ 0.75 - t * 2.5, 0.96 - t * 0.38 },
			0.24,
			0.05 + t * 0.2,
			0.55 + t * 0.35,
			0.4,
			0.2
		)
		brush(
			{ 2 - t * 0.9, 0.18 },
			{ 1.72 - t * 1.35, 0.87 - t * 0.06 },
			{ 0.85 - t * 2.5, 0.95 - t * 0.38 },
			0.026,
			0,
			0,
			0.5,
			0.3
		)
	end
	for i = 0, 4 do -- and the far one below
		local t = i / 4
		brush(
			{ 1.7 - t * 0.6, -0.14 },
			{ 1.4 - t * 0.7, -0.7 },
			{ 0.6 - t * 1, -0.92 + t * 0.16 },
			0.17,
			0.3 + t * 0.2,
			0.8,
			0.4,
			0.2
		)
	end
	brush({ 2.05, 0 }, { 2.6, 0.2 }, { 3.1, 0.2 }, 0.42, 0.35, 0.2, 0.2, 0.3) -- head
	brush({ 3, 0.27 }, { 3.6, 0.36 }, { 3.96, -0.1 }, 0.2, 0.1, 0, 0.3, 0.2) -- beak
	brush({ 2.95, 0.06 }, { 3.3, 0.06 }, { 3.6, -0.06 }, 0.09, 0.2, 0.1, 0.4, 0.2)
	brush({ 2.72, 0.24 }, { 2.86, 0.3 }, { 3, 0.23 }, 0.08, 1, 1, 0.4, 0.4) -- eye
	for i = 0, 2 do -- crest
		brush(
			{ 2.75 - i * 0.12, 0.34 },
			{ 2.4 - i * 0.12, 0.62 - i * 0.04 },
			{ 1.9 - i * 0.1, 0.62 - i * 0.12 },
			0.09,
			0,
			0.3,
			0.5,
			0.15
		)
	end
end

-- Gan Jiang and Mo Ye: two dragons round one line, the light one over the dark one and under it again.
function DRAW.twins(brush)
	local function spine(n: number, t: number): (number, number)
		return -3.85 + t * 6.7, sin(t * 11 + n * math.pi) * 0.44 * (1 - t * 0.15)
	end
	local function body(n: number, i: number)
		local t, u = i / 34, (i + 1) / 34
		local x, y = spine(n, t)
		local mx, my = spine(n, (t + u) / 2)
		local ex, ey = spine(n, u + 0.006)
		local w = 0.08 + 0.26 * math.min(1, t * 2.4)
		local deep = if n == 0 then 0.08 else 0.95
		local line = if n == 0 then 0.6 else 0
		if i % 2 == 0 then -- the fin along its back
			brush(
				{ x, y + w * 0.4 },
				{ x - 0.02, y + w * 0.95 },
				{ x - 0.22, y + w * 1.05 },
				w * 0.4,
				line,
				line,
				0.5,
				0.15
			)
		end
		brush(
			{ x, y },
			{ mx, my },
			{ ex, ey },
			w * 1.12,
			if n == 0 then 0.75 else 0.2,
			if n == 0 then 0.75 else 0.2,
			0.1,
			0.1
		)
		brush({ x, y }, { mx, my }, { ex, ey }, w * 0.94, deep, deep, 0.1, 0.1)
		brush({ x + 0.03, y + w * 0.3 }, { x - 0.05, y }, { x + 0.03, y - w * 0.3 }, 0.026, line, line, 0.4, 0.4)
	end
	for i = 0, 33 do -- whichever is nearer goes on top
		local front = if math.cos(i / 34 * 11) > 0 then 0 else 1
		body(1 - front, i)
		body(front, i)
	end
	for n = 1, 0, -1 do
		local x, y = spine(n, 1)
		local deep = if n == 0 then 0.06 else 0.9
		local line = if n == 0 then 0.75 else 0
		for i = 0, 3 do -- mane
			brush(
				{ x + 0.1, y + 0.12 - i * 0.08 },
				{ x - 0.3, y + 0.3 - i * 0.15 },
				{ x - 0.8 + i * 0.08, y + 0.2 - i * 0.14 },
				0.1,
				line,
				line,
				0.5,
				0.12
			)
		end
		brush({ x - 0.15, y }, { x + 0.3, y + 0.14 }, { x + 0.72, y + 0.06 }, 0.36, deep, deep, 0.2, 0.3) -- head
		brush({ x + 0.55, y + 0.08 }, { x + 0.85, y + 0.14 }, { x + 1.08, y + 0.04 }, 0.17, deep, deep, 0.2, 0.3)
		brush({ x + 0.25, y - 0.12 }, { x + 0.6, y - 0.2 }, { x + 0.92, y - 0.2 }, 0.11, deep, deep, 0.3, 0.2) -- jaw
		brush({ x + 0.3, y + 0.2 }, { x + 0.1, y + 0.42 }, { x - 0.3, y + 0.44 }, 0.07, line, line, 0.5, 0.15) -- horn
		brush({ x + 0.36, y + 0.1 }, { x + 0.46, y + 0.17 }, { x + 0.56, y + 0.09 }, 0.06, line, line, 0.4, 0.4) -- eye
		brush(
			{ x + 0.95, y + 0.06 },
			{ x + 0.75, y + (0.5 - n) * 0.66 },
			{ x + 0.15, y + (0.5 - n) * 0.9 },
			0.028,
			0,
			0.1,
			0.4,
			0.2
		) -- whisker
		for i = 0, 2 do -- teeth
			brush(
				{ x + 0.62 + i * 0.13, y - 0.01 },
				{ x + 0.64 + i * 0.13, y - 0.06 },
				{ x + 0.62 + i * 0.13, y - 0.13 },
				0.045,
				line,
				line,
				0.3,
				0.2
			)
		end
	end
end

function Skins.paint(skin: string): Brush.Painting
	return Brush.paint(WIDTH, HEIGHT, false, DRAW[skin])
end

return Skins
