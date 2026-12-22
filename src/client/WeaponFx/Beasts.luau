--!strict
-- The winged creatures that fly off a weapon's blade and the jaws that close on its foe, painted in code. Sheets turns
-- them into light in the weapon's colours; Strokes moves them. The long skins a slash wears are in Skins.
local Brush = require(script.Parent.Brush)

local Beasts = {}

export type Beast =
	"bird"
	| "bat"
	| "moth"
	| "jaw"
	| "weasel"
	| "pincer"
	| "skull"
	| "fluke"
	| "oni"
	| "cloak"
	| "talon"
	| "naga"
	| "viper"
	| "wolf"
	| "plumed"
	| "cat"
	| "maned"
	| "centipede"
	| "bear"
	| "croc"
	| "lung"

-- Which weapon has which creature, and how many can be in the air at once.
Beasts.OF = {
	firebird = { beast = "bird", count = 3 }, -- the Firebird itself
	simurgh = { beast = "bird", count = 3 }, -- the great bird of Persian legend
	butterfly = { beast = "moth", count = 7 }, -- the Obsidian Butterfly's night moths
	pike = { beast = "jaw", count = 4 }, -- the great pike of the river of the dead
	xibalba = { beast = "bat", count = 9 }, -- the House of Bats
	keris = { beast = "jaw", count = 4 }, -- the naga that lives in the blade
	impundulu = { beast = "bird", count = 3 }, -- the lightning bird
	tengu = { beast = "bird", count = 3 }, -- the crow of the mountain
	houyi = { beast = "bird", count = 9 }, -- every sun Hou Yi shot down carried a crow
	bakunawa = { beast = "jaw", count = 4 }, -- the dragon that swallows the moon
	hfist = { beast = "jaw", count = 4 }, -- the twin fire-eating guardians
	samjogo = { beast = "bird", count = 4 }, -- the three-legged crow of the sun
	kama = { beast = "weasel", count = 3 }, -- three weasels on one wind
	scylla = { beast = "jaw", count = 6 }, -- six heads
	gram = { beast = "jaw", count = 4 }, -- Fafnir
	stymph = { beast = "bird", count = 6 }, -- the bronze birds of the lake
	serket = { beast = "pincer", count = 4 }, -- the scorpion's claws
	vasilisa = { beast = "skull", count = 5 }, -- the lanterns off the witch's fence
	sedna = { beast = "fluke", count = 4 }, -- a whale's tail coming down
	doji = { beast = "oni", count = 4 }, -- Shuten-doji's head, still biting
	carn = { beast = "cloak", count = 4 }, -- the shadow closes over it
	grendel = { beast = "talon", count = 4 }, -- the torn-off hand still grips
	naga = { beast = "naga", count = 4 }, -- the one that breathes the globes out
	calibur = { beast = "viper", count = 4 }, -- the two golden serpents of the hilt
	gungnir = { beast = "wolf", count = 4 }, -- Odin's wolves
	quetz = { beast = "plumed", count = 4 }, -- the Feathered Serpent's own jaws
	catsith = { beast = "cat", count = 4 }, -- the king of the cats
	nemea = { beast = "maned", count = 4 }, -- the lion of Nemea
	omukade = { beast = "centipede", count = 4 }, -- the centipede that ate dragons
	skofnung = { beast = "bear", count = 4 }, -- the bear of the hall
	ammit = { beast = "croc", count = 4 }, -- the Devourer
	kunpeng = { beast = "bird", count = 3 }, -- Peng, once it has left the water
	moye = { beast = "lung", count = 4 }, -- the two dragons of the ford
} :: { [string]: { beast: Beast, count: number } }

local SIZE = 384

local sin, rad = math.sin, math.rad
local polar = Brush.polar
type Point = Brush.Point

local DRAW: { [string]: (Brush.Stroke) -> () } = {}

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

-- The upper jaw seen from the front, its fangs pointing down to the middle of the sheet; the lower jaw is the same sheet
-- turned over (Strokes.bite). Only the right half: the canvas mirrors it.
function DRAW.jaw(brush)
	for i = 0, 3 do -- gums, one over the other
		local lift = i * 0.07
		brush({ 0.98, 0.05 + lift }, { 0.8, 0.75 + lift }, { -0.1, 0.72 + lift }, 0.12, 0.75, 0.35 + i * 0.12, 0.3, 0.5)
	end
	for i = 0, 5 do -- fangs: the second one is the long one
		local t = i / 5
		local x = 0.09 + t * 0.78
		local long = ({ 0.3, 0.66, 0.44, 0.38, 0.32, 0.24 })[i + 1]
		local top = 0.68 - t ^ 2.2 * 0.42
		brush({ x, top + 0.08 }, { x + 0.05, top - long * 0.5 }, { x - 0.03, top - long }, 0.085, 0.3, 0, 0.6, 0.15)
	end
	for i = 0, 4 do -- breath thrown back from the lip
		local x = 0.1 + i * 0.2
		brush({ x, 0.85 - i * 0.07 }, { x + 0.1, 1 }, { x + 0.24, 0.92 - i * 0.05 }, 0.04, 0.2, 0.8)
	end
end

-- A weasel of the wind from above, stretched in its leap, a sickle for each forepaw.
function DRAW.weasel(brush)
	for i = 0, 3 do -- the gust off its claws
		local t = i / 3
		brush(
			{ 0.05, 0.3 - t * 0.25 },
			{ 0.6, 0.55 - t * 0.4 },
			{ 0.96 - t * 0.2, -0.05 - t * 0.5 },
			0.07,
			0.3,
			1,
			0.4,
			0.3
		)
	end
	brush({ 0.04, 0.34 }, { 0.62, 0.7 }, { 0.97, 0.02 }, 0.06, 0, 0, 0.5, 0.3) -- sickle
	brush({ 0.02, 0.62 }, { 0.12, 0.1 }, { 0.03, -0.45 }, 0.11, 0.2, 0.4, 0.6, 0.5) -- body
	brush({ 0.02, -0.35 }, { 0.09, -0.7 }, { 0.01, -0.98 }, 0.07, 0.4, 0.9, 0.7, 0.4) -- tail
	brush({ 0.01, 0.98 }, { 0.13, 0.82 }, { 0.03, 0.6 }, 0.09, 0, 0.15, 0.5, 0.6) -- head
	brush({ 0.08, 0.72 }, { 0.17, 0.74 }, { 0.2, 0.66 }, 0.05, 0.1, 0.4) -- ear
end

-- The scorpion's two claws, about to close.
function DRAW.pincer(brush)
	brush({ 0.3, -0.98 }, { 0.78, -0.85 }, { 0.72, -0.25 }, 0.13, 0.9, 0.6, 0.5, 0.8) -- arm
	brush({ 0.72, -0.3 }, { 1.12, 0.35 }, { 0.12, 0.95 }, 0.2, 0.6, 0.15, 0.7, 0.15) -- the great finger
	brush({ 0.8, -0.2 }, { 1.08, 0.38 }, { 0.2, 0.92 }, 0.05, 0, 0, 0.5, 0.3)
	brush({ 0.62, -0.25 }, { 0.42, 0.2 }, { 0.08, 0.5 }, 0.13, 0.5, 0.1, 0.8, 0.15) -- the small one
	for i = 0, 4 do -- its teeth
		local t = i / 4
		local x, y = 0.86 - t * 0.5, 0.2 + t * 0.55
		brush({ x, y }, { x - 0.07, y - 0.03 }, { x - 0.14, y - 0.09 }, 0.045, 0.1, 0, 0.7, 0.15)
	end
	for i = 0, 2 do -- joints
		brush(
			{ 0.38 + i * 0.13, -0.8 + i * 0.12 },
			{ 0.5 + i * 0.12, -0.86 + i * 0.13 },
			{ 0.58 + i * 0.12, -0.96 + i * 0.16 },
			0.03,
			0,
			0.2
		)
	end
end

-- A lantern skull from the front: fire for hair, fire in the eyes.
function DRAW.skull(brush)
	for i = 0, 6 do -- fire
		local x = 0.04 + i * 0.09
		brush(
			{ x, 0.35 - i * 0.05 },
			{ x + 0.22, 0.75 - i * 0.07 },
			{ x * 1.35 + 0.02, 1 - i * 0.12 },
			0.16,
			0.35,
			0.95,
			0.9,
			0.2
		)
	end
	brush({ -0.2, 0.44 }, { 0.34, 0.46 }, { 0.46, 0.06 }, 0.36, 0.05, 0.15, 0.95, 0.95) -- dome
	brush({ -0.2, 0.2 }, { 0.2, 0.22 }, { 0.42, 0.1 }, 0.44, 0.03, 0.08, 0.95, 0.95)
	brush({ -0.2, -0.12 }, { 0.2, -0.14 }, { 0.38, -0.1 }, 0.36, 0.06, 0.12, 0.95, 0.95) -- cheek
	brush({ -0.2, -0.34 }, { 0.12, -0.35 }, { 0.24, -0.32 }, 0.22, 0.08, 0.15, 0.95, 0.9) -- upper teeth
	brush({ -0.2, -0.62 }, { 0.2, -0.62 }, { 0.32, -0.34 }, 0.17, 0.12, 0.22, 0.95, 0.8) -- jaw
	brush({ -0.2, 0.04 }, { 0.1, 0.06 }, { 0.46, 0.02 }, 0.4, 0.05, 0.15, 0.95, 0.95)
	brush({ 0.1, 0.02 }, { 0.22, 0.08 }, { 0.36, 0.04 }, 0.26, 1, 1, 0.95, 0.95) -- the eye, a hole
	brush({ 0.2, -0.02 }, { 0.3, 0.08 }, { 0.22, 0.24 }, 0.1, 0, 0.25, 0.9, 0.2) -- and the fire in it
	brush({ 0.02, -0.12 }, { 0.05, -0.18 }, { 0.06, -0.24 }, 0.07, 1, 1)
	brush({ -0.2, -0.46 }, { 0.12, -0.47 }, { 0.25, -0.42 }, 0.04, 1, 1, 0.9, 0.6)
	for i = 0, 2 do -- teeth
		brush({ 0.05 + i * 0.085, -0.33 }, { 0.05 + i * 0.085, -0.45 }, { 0.05 + i * 0.08, -0.56 }, 0.018, 1, 1)
	end
end

-- A whale's tail raised out of the sea.
function DRAW.fluke(brush)
	brush({ 0, -0.95 }, { 0.1, -0.35 }, { 0, 0.3 }, 0.17, 0.95, 0.6, 0.9, 0.6) -- stalk
	brush({ 0, 0.18 }, { 0.5, 0.72 }, { 0.98, 0.5 }, 0.24, 0.65, 0.3, 0.7, 0.12) -- fluke
	brush({ 0.02, 0.05 }, { 0.45, 0.4 }, { 0.92, 0.46 }, 0.1, 0.75, 0.45, 0.7, 0.2)
	brush({ 0.02, 0.4 }, { 0.5, 0.95 }, { 0.98, 0.54 }, 0.045, 0, 0, 0.5, 0.3) -- wet light on its edge
	for i = 0, 6 do -- water running off
		local x = 0.12 + i * 0.13 + (i * 0.618 % 1) * 0.06
		brush({ x, 0.2 + i * 0.03 }, { x + 0.02, -0.1 }, { x - 0.02, -0.15 - (i * 5 % 7) * 0.08 }, 0.03, 0.05, 0.7)
	end
	for i = 0, 2 do -- the sea it breaks
		brush({ 0.05, -0.75 - i * 0.07 }, { 0.4, -0.6 - i * 0.08 }, { 0.7 + i * 0.12, -0.85 }, 0.05, 0.1, 0.6)
	end
end

-- The head of the demon king: horns, hair, brows and tusks.
function DRAW.oni(brush)
	for i = 0, 8 do -- wild hair
		local t = i / 8
		brush(
			{ 0.1 + t * 0.42, 0.42 - t * 0.35 },
			{ 0.5 + t * 0.35, 0.75 - t * 0.7 },
			{ 0.62 + t * 0.34, 0.62 - t * 1.4 },
			0.1,
			0.55,
			1,
			0.8,
			0.12
		)
	end
	brush({ 0, 0.3 }, { 0.5, 0.32 }, { 0.42, -0.35 }, 0.24, 0.6, 0.5, 0.9, 0.8) -- skull
	brush({ 0, 0.05 }, { 0.2, 0.08 }, { 0.36, -0.1 }, 0.26, 0.55, 0.5, 0.9, 0.9)
	brush({ 0.2, 0.42 }, { 0.62, 0.6 }, { 0.44, 1 }, 0.11, 0.25, 0, 0.9, 0.12) -- horn
	for i = 0, 3 do
		brush(
			{ 0.3 + i * 0.06, 0.56 + i * 0.07 },
			{ 0.38 + i * 0.05, 0.52 + i * 0.07 },
			{ 0.46 + i * 0.035, 0.55 + i * 0.08 },
			0.018,
			0.8,
			0.7
		)
	end
	brush({ 0.05, 0.12 }, { 0.22, 0.2 }, { 0.46, 0.36 }, 0.085, 0.05, 0.3, 0.8, 0.2) -- brow
	brush({ 0.12, 0.06 }, { 0.24, 0.02 }, { 0.36, 0.16 }, 0.06, 0, 0, 0.7, 0.3) -- eye
	brush({ 0.22, 0.06 }, { 0.24, 0.07 }, { 0.26, 0.09 }, 0.03, 1, 1)
	brush({ 0, -0.02 }, { 0.1, -0.1 }, { 0.1, -0.18 }, 0.07, 0.25, 0.4) -- nose
	brush({ 0, -0.28 }, { 0.22, -0.24 }, { 0.42, -0.34 }, 0.07, 0.15, 0.4) -- lip
	brush({ 0, -0.55 }, { 0.2, -0.5 }, { 0.34, -0.45 }, 0.16, 1, 1, 0.9, 0.8) -- open mouth
	brush({ 0, -0.86 }, { 0.3, -0.85 }, { 0.44, -0.42 }, 0.11, 0.55, 0.5, 0.9, 0.7) -- jaw
	for i = 0, 3 do
		local long = if i == 2 then 0.34 else 0.14
		local x = 0.05 + i * 0.1
		brush({ x, -0.32 }, { x + 0.01, -0.32 - long * 0.5 }, { x - 0.01, -0.32 - long }, 0.06, 0, 0, 0.8, 0.12)
		brush(
			{ x, -0.76 },
			{ x + 0.02, -0.7 },
			{ x + 0.02, -0.62 - (if i == 3 then 0.2 else 0) },
			0.055,
			0,
			0,
			0.8,
			0.12
		)
	end
	for i = 0, 2 do -- beard
		brush(
			{ 0.02 + i * 0.13, -0.86 + i * 0.03 },
			{ 0.05 + i * 0.13, -0.94 },
			{ 0.02 + i * 0.1, -1 + i * 0.05 },
			0.06,
			0.6,
			1
		)
	end
end

-- The next six shut like jaws: only the upper half is drawn, Strokes.bite turns a second one over for the lower.

-- Two folds of shadow, each with a white edge, closing.
function DRAW.cloak(brush)
	for i = 0, 5 do
		local t = i / 5
		brush({ 0.98, 0.7 - t * 0.5 }, { 0.6, 0.98 - t * 0.35 }, { -0.1, 0.3 - t * 0.02 }, 0.26, 0.95, 0.75, 0.3, 0.6)
	end
	for i = 0, 4 do -- its ragged hem
		local x = 0.12 + i * 0.18
		brush({ x, 0.42 - i * 0.03 }, { x + 0.05, 0.2 }, { x - 0.05, 0.02 - (i % 2) * 0.14 }, 0.13, 0.85, 1, 0.8, 0.12)
	end
	brush({ 0.98, 0.06 }, { 0.6, 0.38 }, { -0.1, 0.16 }, 0.045, 0.2, 0, 0.2, 0.5)
end

-- Grendel's hand from the front, nails down.
function DRAW.talon(brush)
	brush({ -0.2, 0.92 }, { 0.3, 0.98 }, { 0.72, 0.66 }, 0.42, 0.9, 0.7, 0.9, 0.7) -- back of the hand
	for i = 0, 2 do
		local x = 0.12 + i * 0.29
		local low = -0.42 + i * 0.16
		brush({ x, 0.85 - i * 0.07 }, { x + 0.13, 0.6 }, { x + 0.08, 0.32 }, 0.2, 0.75, 0.5, 0.9, 0.85) -- finger
		brush({ x + 0.09, 0.36 }, { x + 0.12, 0 }, { x - 0.1, low }, 0.13, 0.35, 0, 0.9, 0.1) -- nail
		brush({ x + 0.12, 0.3 }, { x + 0.12, 0.05 }, { x - 0.05, low + 0.12 }, 0.025, 0, 0)
		brush({ x - 0.02, 0.56 }, { x + 0.1, 0.62 }, { x + 0.22, 0.54 }, 0.03, 0.1, 0.2) -- knuckle
	end
	for i = 0, 4 do -- wet weed
		local x = 0.25 + i * 0.16
		brush({ x, 0.98 - i * 0.08 }, { x + 0.12, 0.98 }, { x + 0.22, 0.86 - i * 0.12 }, 0.05, 0.4, 1, 0.8, 0.12)
	end
end

-- A river naga: crested jaw, and the globe between its teeth.
function DRAW.naga(brush)
	for i = 0, 6 do -- crest of flames
		local t = i / 6
		brush(
			{ t * 0.8, 0.78 - t * 0.32 },
			{ 0.12 + t * 0.95, 0.98 - t * 0.2 },
			{ 0.02 + t * 0.94, 1 - t * 0.55 + 0.06 },
			0.12,
			0.45,
			0.9,
			0.8,
			0.12
		)
	end
	brush({ 0.92, 0.1 }, { 0.8, 0.72 }, { -0.2, 0.68 }, 0.24, 0.8, 0.45, 0.4, 0.7) -- lip
	brush({ 0.88, 0.1 }, { 0.76, 0.6 }, { -0.2, 0.58 }, 0.035, 0, 0)
	for i = 0, 4 do -- fangs
		local x = 0.12 + i * 0.16
		local long = ({ 0.2, 0.52, 0.3, 0.24, 0.18 })[i + 1]
		brush(
			{ x, 0.58 - i * 0.05 },
			{ x + 0.03, 0.45 - long * 0.5 },
			{ x - 0.03, 0.56 - long - i * 0.05 },
			0.08,
			0.1,
			0,
			0.8,
			0.12
		)
	end
	for r = 0, 3 do -- half of the globe; the other jaw brings the rest
		brush(
			{ 0.3 - r * 0.07, 0.02 },
			{ 0.26 - r * 0.06, 0.28 - r * 0.07 },
			{ -0.1, 0.27 - r * 0.07 },
			0.1,
			0.5 - r * 0.16,
			0.5 - r * 0.16,
			0.9,
			0.9
		)
	end
end

-- Two serpents striking down side by side.
function DRAW.viper(brush)
	for i = 0, 1 do -- neck: a dark side and a lit one
		brush(
			{ 0.98 - i * 0.05, 0.98 },
			{ 0.98 - i * 0.06, 0.55 },
			{ 0.7, 0.58 },
			0.24 - i * 0.12,
			0.8 - i * 0.4,
			0.5 - i * 0.25,
			0.2,
			0.2
		)
	end
	for i = 0, 4 do -- belly scales
		local t = i / 4
		brush(
			{ 0.98 - t * 0.2, 0.88 - t * 0.28 },
			{ 0.93 - t * 0.16, 0.86 - t * 0.28 },
			{ 0.86 - t * 0.12, 0.87 - t * 0.22 },
			0.025,
			0,
			0.2
		)
	end
	brush({ 0.8, 0.6 }, { 0.6, 0.82 }, { 0.38, 0.58 }, 0.32, 0.5, 0.3, 0.35, 0.3) -- skull
	brush({ 0.52, 0.62 }, { 0.3, 0.56 }, { 0.06, 0.3 }, 0.22, 0.3, 0.1, 0.2, 0.2) -- snout
	brush({ 0.7, 0.44 }, { 0.52, 0.22 }, { 0.3, 0.02 }, 0.13, 0.6, 0.35, 0.25, 0.25) -- jaw
	brush({ 0.62, 0.48 }, { 0.4, 0.36 }, { 0.2, 0.18 }, 0.12, 1, 0.8, 0.5, 0.3) -- the dark of its mouth
	brush({ 0.62, 0.8 }, { 0.44, 0.8 }, { 0.26, 0.6 }, 0.045, 0, 0.1, 0.5, 0.3) -- brow
	brush({ 0.5, 0.67 }, { 0.44, 0.66 }, { 0.38, 0.61 }, 0.07, 1, 1, 0.3, 0.3) -- eye
	brush({ 0.45, 0.655 }, { 0.44, 0.65 }, { 0.43, 0.64 }, 0.03, 0, 0, 0.3, 0.3)
	for i = 0, 1 do -- fangs
		local x, y = 0.12 + i * 0.13, 0.27 + i * 0.12
		brush({ x, y }, { x + 0.05, y - 0.14 }, { x + 0.02, y - 0.3 + i * 0.06 }, 0.07, 0, 0, 0.8, 0.15)
		brush(
			{ x + 0.22, 0.02 + i * 0.12 },
			{ x + 0.2, 0.08 + i * 0.12 },
			{ x + 0.17, 0.15 + i * 0.12 },
			0.045,
			0,
			0,
			0.8,
			0.15
		)
	end
end

-- A wolf's muzzle from the front.
function DRAW.wolf(brush)
	for i = 0, 7 do -- fur, blown back
		local t = i / 7
		brush(
			{ 0.1 + t * 0.62, 0.72 - t * 0.35 },
			{ 0.3 + t * 0.62, 0.95 - t * 0.5 },
			{ 0.36 + t * 0.6, 1 - t * 0.95 },
			0.14,
			0.6,
			1,
			0.8,
			0.12
		)
	end
	brush({ 0.3, 0.74 }, { 0.5, 0.86 }, { 0.6, 1 }, 0.16, 0.5, 0.2, 0.9, 0.12) -- ear
	brush({ -0.2, 0.62 }, { 0.3, 0.66 }, { 0.72, 0.2 }, 0.3, 0.7, 0.55, 0.9, 0.6) -- muzzle
	brush({ -0.2, 0.66 }, { 0.04, 0.68 }, { 0.14, 0.58 }, 0.1, 1, 1, 0.9, 0.5) -- nose
	brush({ 0.24, 0.72 }, { 0.36, 0.72 }, { 0.46, 0.82 }, 0.055, 0, 0, 0.6, 0.3) -- eye
	brush({ -0.2, 0.44 }, { 0.3, 0.48 }, { 0.72, 0.08 }, 0.035, 0, 0.1, 0.9, 0.4) -- lip
	for i = 0, 5 do
		local x = 0.05 + i * 0.115
		local top = 0.46 - (i / 5) ^ 2 * 0.3
		local long = ({ 0.14, 0.14, 0.56, 0.18, 0.24, 0.18 })[i + 1]
		brush(
			{ x, top },
			{ x + 0.02, top - long * 0.5 },
			{ x - 0.02, top - long },
			if i == 2 then 0.1 else 0.075,
			0,
			0,
			0.8,
			0.12
		)
	end
end

-- The Feathered Serpent: a fan of plumes over its jaw. Both halves together make a sun.
function DRAW.plumed(brush)
	for i = 0, 6 do
		local a = rad(86 - i * 14)
		local long = 0.98 - i * 0.015
		local function at(r: number, bend: number): { number }
			return { math.cos(a + bend) * r, sin(a + bend) * r }
		end
		brush(
			at(0.4, 0),
			at(0.72, 0.04),
			at(long, 0),
			0.2,
			if i % 2 == 0 then 0.4 else 0.85,
			if i % 2 == 0 then 0.65 else 1,
			0.6,
			0.5
		)
		brush(at(0.4, 0), at(0.72, 0.04), at(long - 0.04, 0), 0.025, 0, 0.1)
		brush(at(long - 0.17, 0), at(long - 0.12, 0), at(long - 0.07, 0), 0.085, 0, 0, 0.2, 0.2)
	end
	brush({ 0.66, 0.02 }, { 0.62, 0.52 }, { -0.2, 0.5 }, 0.24, 0.6, 0.35, 0.5, 0.8) -- lip
	brush({ 0.6, 0.02 }, { 0.56, 0.42 }, { -0.2, 0.41 }, 0.035, 0, 0)
	brush({ 0.2, 0.55 }, { 0.32, 0.62 }, { 0.44, 0.5 }, 0.08, 0, 0, 0.7, 0.5) -- eye
	brush({ 0.3, 0.56 }, { 0.32, 0.56 }, { 0.34, 0.55 }, 0.045, 1, 1, 0.2, 0.2)
	for i = 0, 3 do
		local x = 0.08 + i * 0.14
		local top = 0.4 - i * i * 0.03
		local long = ({ 0.18, 0.44, 0.24, 0.16 })[i + 1]
		brush({ x, top }, { x + 0.04, top - long * 0.5 }, { x - 0.05, top - long }, 0.09, 0, 0, 0.8, 0.12)
	end
end

-- The king of the cats: a black lip, a slit eye and whiskers.
function DRAW.cat(brush)
	brush({ 0.42, 0.72 }, { 0.62, 0.95 }, { 0.9, 0.96 }, 0.24, 0.95, 0.6, 0.7, 0.2) -- ear
	brush({ 0.46, 0.76 }, { 0.62, 0.9 }, { 0.8, 0.93 }, 0.05, 0.1, 0.1, 0.6, 0.3)
	brush({ -0.2, 0.68 }, { 0.45, 0.78 }, { 0.76, 0.14 }, 0.38, 0.95, 0.85, 0.5, 0.6) -- cheek
	brush({ -0.2, 0.52 }, { 0.08, 0.5 }, { 0.2, 0.42 }, 0.15, 0.85, 0.8, 0.5, 0.4)
	brush({ -0.2, 0.62 }, { 0, 0.66 }, { 0.08, 0.58 }, 0.09, 0, 0, 0.5, 0.4) -- nose
	brush({ 0.18, 0.7 }, { 0.36, 0.84 }, { 0.52, 0.66 }, 0.14, 0, 0, 0.6, 0.4) -- eye
	brush({ 0.35, 0.68 }, { 0.36, 0.74 }, { 0.35, 0.8 }, 0.045, 1, 1, 0.5, 0.5)
	brush({ -0.2, 0.42 }, { 0.35, 0.46 }, { 0.7, 0.08 }, 0.035, 0, 0.1, 0.5, 0.4) -- lip
	for i = 0, 2 do -- whiskers
		brush({ 0.28, 0.52 - i * 0.05 }, { 0.66, 0.56 - i * 0.12 }, { 0.98, 0.5 - i * 0.17 }, 0.02, 0, 0, 0.4, 0.3)
	end
	for i, long in { 0.12, 0.42, 0.14, 0.2, 0.15 } do -- fangs
		local x = 0.02 + i * 0.105
		local top = 0.44 - (i / 5) ^ 2 * 0.24
		brush(
			{ x, top },
			{ x + 0.03, top - long * 0.5 },
			{ x - 0.03, top - long },
			if i == 2 then 0.095 else 0.06,
			0,
			0,
			0.8,
			0.12
		)
	end
end

-- The lion of Nemea: a crown of mane round a broad muzzle.
function DRAW.maned(brush)
	for row = 0, 1 do
		for i = 0, 7 do -- locks
			local a = rad(100 - i * 13.5 - row * 6)
			local r = 0.98 - row * 0.2
			brush(
				{ math.cos(a) * 0.45, sin(a) * 0.45 },
				{ math.cos(a + 0.16) * r * 0.85, sin(a + 0.16) * r * 0.85 },
				{ math.cos(a - 0.08) * r, sin(a - 0.08) * r },
				0.2,
				0.45 + row * 0.2,
				0.85,
				0.6,
				0.15
			)
			brush(
				{ math.cos(a) * 0.5, sin(a) * 0.5 },
				{ math.cos(a + 0.18) * r * 0.84, sin(a + 0.18) * r * 0.84 },
				{ math.cos(a - 0.06) * r * 0.95, sin(a - 0.06) * r * 0.95 },
				0.025,
				0,
				0.1
			)
		end
	end
	brush({ -0.2, 0.56 }, { 0.42, 0.66 }, { 0.68, 0.12 }, 0.3, 0.4, 0.3, 0.5, 0.6) -- muzzle
	brush({ -0.2, 0.63 }, { 0.04, 0.68 }, { 0.13, 0.57 }, 0.12, 1, 1, 0.5, 0.4) -- nose
	brush({ 0.2, 0.68 }, { 0.36, 0.76 }, { 0.5, 0.62 }, 0.08, 0, 0, 0.6, 0.4) -- eye
	brush({ 0.33, 0.68 }, { 0.36, 0.69 }, { 0.38, 0.67 }, 0.05, 1, 1, 0.2, 0.2)
	brush({ 0.14, 0.78 }, { 0.36, 0.86 }, { 0.56, 0.7 }, 0.07, 0.9, 0.9, 0.6, 0.4) -- brow
	brush({ -0.2, 0.42 }, { 0.35, 0.48 }, { 0.68, 0.06 }, 0.05, 0.95, 0.95, 0.5, 0.4) -- lip
	for i, long in { 0.13, 0.5, 0.16, 0.26, 0.18 } do -- fangs
		local x = 0.02 + i * 0.11
		local top = 0.44 - (i / 5) ^ 2 * 0.26
		brush(
			{ x, top },
			{ x + 0.04, top - long * 0.5 },
			{ x - 0.03, top - long },
			if i == 2 then 0.13 else 0.08,
			0,
			0,
			0.8,
			0.12
		)
	end
end

-- The centipede of Mount Mikami: a plated brow, and one great hooked fang on each side.
function DRAW.centipede(brush)
	for i = 0, 4 do -- legs reach round the prey
		local a = rad(80 - i * 17)
		brush(
			{ math.cos(a) * 0.55, sin(a) * 0.6 },
			{ math.cos(a + 0.1) * 0.95, sin(a + 0.1) * 0.98 },
			{ math.cos(a - 0.2) * 0.98, sin(a - 0.2) * 0.98 },
			0.07,
			0.2,
			0,
			0.4,
			0.15
		)
	end
	for i = 0, 2 do -- plates
		local y = 0.86 - i * 0.13
		brush({ -0.2, y }, { 0.5 + i * 0.06, y + 0.06 }, { 0.68 + i * 0.05, y - 0.38 }, 0.22, 0.95, 0.75, 0.4, 0.4)
		brush(
			{ -0.2, y - 0.09 },
			{ 0.46 + i * 0.06, y - 0.04 },
			{ 0.62 + i * 0.05, y - 0.42 },
			0.03,
			0.05,
			0.1,
			0.4,
			0.3
		)
	end
	for i = 0, 1 do -- eyes
		local x, y = 0.2 + i * 0.17, 0.62 - i * 0.05
		brush({ x - 0.05, y }, { x, y + 0.01 }, { x + 0.05, y }, 0.1 - i * 0.02, 0, 0, 0.2, 0.2)
	end
	brush({ 0.62, 0.42 }, { 0.72, -0.02 }, { 0.06, 0.02 }, 0.22, 0.45, 0, 0.5, 0.12) -- the fang
	brush({ 0.66, 0.36 }, { 0.68, 0.06 }, { 0.16, 0.05 }, 0.035, 0, 0, 0.5, 0.2)
	brush({ 0.3, 0.44 }, { 0.36, 0.22 }, { 0.1, 0.16 }, 0.1, 0.2, 0, 0.6, 0.15) -- the small one
	brush({ -0.2, 0.46 }, { 0.2, 0.48 }, { 0.5, 0.36 }, 0.07, 0.6, 0.6, 0.4, 0.4)
end

-- The bear of King Hrolf's hall: round ears, small eyes, a long muzzle.
function DRAW.bear(brush)
	brush({ 0.5, 0.76 }, { 0.68, 0.98 }, { 0.88, 0.78 }, 0.3, 0.8, 0.8, 0.3, 0.3) -- ear
	brush({ 0.62, 0.78 }, { 0.7, 0.86 }, { 0.78, 0.78 }, 0.14, 0.2, 0.2, 0.3, 0.3)
	brush({ -0.2, 0.76 }, { 0.5, 0.84 }, { 0.78, 0.14 }, 0.46, 0.85, 0.75, 0.4, 0.5) -- brow and cheek
	for i = 0, 5 do -- fur
		local a = rad(66 - i * 13)
		brush(
			{ math.cos(a) * 0.78, sin(a) * 0.8 },
			{ math.cos(a + 0.04) * 0.92, sin(a + 0.04) * 0.92 },
			{ math.cos(a - 0.1) * 1.02, sin(a - 0.1) * 1 },
			0.13,
			0.7,
			0.9,
			0.6,
			0.15
		)
	end
	brush({ -0.2, 0.6 }, { 0.26, 0.64 }, { 0.38, 0.36 }, 0.28, 0.35, 0.3, 0.4, 0.5) -- muzzle
	brush({ -0.2, 0.66 }, { 0.06, 0.72 }, { 0.16, 0.6 }, 0.15, 1, 1, 0.4, 0.4) -- nose
	brush({ 0.32, 0.72 }, { 0.42, 0.79 }, { 0.52, 0.7 }, 0.08, 0, 0, 0.5, 0.4) -- eye
	brush({ 0.41, 0.72 }, { 0.42, 0.74 }, { 0.43, 0.76 }, 0.04, 1, 1, 0.2, 0.2)
	brush({ -0.2, 0.42 }, { 0.36, 0.48 }, { 0.7, 0.06 }, 0.06, 0.95, 0.95, 0.5, 0.4) -- lip
	for i, long in { 0.1, 0.44, 0.14, 0.2, 0.18, 0.14 } do
		local x = i * 0.105
		local top = 0.44 - (i / 6) ^ 2 * 0.32
		brush(
			{ x, top },
			{ x + 0.05, top - long * 0.5 },
			{ x - 0.02, top - long },
			if i == 2 then 0.14 else 0.085,
			0,
			0,
			0.7,
			0.14
		)
	end
end

-- Ammit's jaws: a long scaled snout seen from the front, with too many teeth.
function DRAW.croc(brush)
	for i = 0, 5 do -- mane
		local a = rad(84 - i * 15)
		brush(
			{ math.cos(a) * 0.5, sin(a) * 0.55 },
			{ math.cos(a + 0.15) * 0.84, sin(a + 0.15) * 0.86 },
			{ math.cos(a - 0.05) * 1, sin(a - 0.05) * 0.99 },
			0.17,
			0.4,
			0.9,
			0.6,
			0.15
		)
	end
	brush({ 0.2, 0.74 }, { 0.42, 0.98 }, { 0.62, 0.7 }, 0.22, 0.85, 0.8, 0.4, 0.4) -- eye ridge
	brush({ -0.2, 0.7 }, { 0.4, 0.72 }, { 0.66, 0.1 }, 0.36, 0.8, 0.7, 0.4, 0.5) -- snout
	brush({ 0.3, 0.76 }, { 0.42, 0.86 }, { 0.54, 0.74 }, 0.11, 0, 0, 0.5, 0.5) -- eye
	brush({ 0.42, 0.72 }, { 0.425, 0.79 }, { 0.42, 0.85 }, 0.045, 1, 1, 0.5, 0.5)
	for row = 0, 1 do -- plates
		for i = 0, 3 do
			local x, y = 0.02 + i * 0.15, 0.76 - row * 0.14 - i * 0.045
			brush({ x - 0.05, y }, { x + 0.03, y + 0.06 }, { x + 0.1, y - 0.01 }, 0.03, 0.1, 0.1, 0.4, 0.4)
		end
	end
	brush({ 0.05, 0.58 }, { 0.1, 0.63 }, { 0.17, 0.57 }, 0.07, 1, 1, 0.4, 0.4) -- nostril
	brush({ -0.2, 0.46 }, { 0.42, 0.5 }, { 0.74, 0.04 }, 0.05, 0, 0.1, 0.5, 0.4) -- lip
	for i, long in { 0.24, 0.34, 0.2, 0.32, 0.18, 0.26, 0.15 } do
		local x = -0.04 + i * 0.1
		local top = 0.46 - (i / 7) ^ 2 * 0.36
		brush({ x, top }, { x + 0.03, top - long * 0.5 }, { x + 0.01, top - long }, 0.085, 0, 0, 0.6, 0.14)
	end
end

-- A dragon of the river: antlers, a brow like a cloud, whiskers and a pearl under its chin.
function DRAW.lung(brush)
	brush({ 0.26, 0.76 }, { 0.36, 0.98 }, { 0.7, 0.98 }, 0.08, 0.05, 0.1, 0.4, 0.15) -- antler
	brush({ 0.4, 0.9 }, { 0.44, 0.96 }, { 0.4, 1 }, 0.05, 0.05, 0.1, 0.4, 0.2)
	for i = 0, 5 do -- mane
		local y = 0.8 - i * 0.12
		brush({ 0.52, y - 0.08 }, { 0.8, y + 0.12 }, { 1, y - 0.06 + (i % 2) * 0.1 }, 0.14, 0.35, 0.9, 0.5, 0.12)
		brush({ 0.55, y - 0.06 }, { 0.8, y + 0.12 }, { 0.96, y - 0.02 + (i % 2) * 0.1 }, 0.022, 0, 0, 0.5, 0.3)
	end
	brush({ -0.2, 0.7 }, { 0.44, 0.78 }, { 0.68, 0.16 }, 0.34, 0.85, 0.75, 0.4, 0.5) -- face
	brush({ -0.2, 0.58 }, { 0.16, 0.66 }, { 0.26, 0.46 }, 0.2, 0.3, 0.3, 0.4, 0.5) -- nose
	brush({ 0.1, 0.56 }, { 0.15, 0.61 }, { 0.21, 0.55 }, 0.05, 1, 1, 0.4, 0.4)
	brush({ 0.18, 0.78 }, { 0.38, 0.92 }, { 0.62, 0.76 }, 0.11, 0.05, 0.2, 0.6, 0.3) -- brow
	brush({ 0.24, 0.68 }, { 0.38, 0.78 }, { 0.52, 0.65 }, 0.1, 0, 0, 0.5, 0.4) -- eye
	brush({ 0.37, 0.68 }, { 0.38, 0.71 }, { 0.39, 0.74 }, 0.05, 1, 1, 0.2, 0.2)
	brush({ -0.2, 0.42 }, { 0.38, 0.48 }, { 0.7, 0.08 }, 0.05, 0, 0.1, 0.5, 0.4) -- lip
	brush({ 0.2, 0.5 }, { 0.62, 0.6 }, { 0.94, 0.1 }, 0.035, 0, 0, 0.4, 0.15) -- whisker
	for i, long in { 0.12, 0.46, 0.15, 0.24, 0.17, 0.13 } do
		local x = 0.01 + i * 0.1
		local top = 0.44 - (i / 6) ^ 2 * 0.3
		brush(
			{ x, top },
			{ x + 0.05, top - long * 0.5 },
			{ x - 0.03, top - long },
			if i == 2 then 0.11 else 0.07,
			0,
			0,
			0.7,
			0.12
		)
	end
end

function Beasts.paint(beast: Beast): Brush.Painting
	return Brush.paint(SIZE, SIZE, true, DRAW[beast])
end

return Beasts
