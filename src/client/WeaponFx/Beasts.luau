--!strict
-- The winged creatures that fly off a weapon's blade and the jaws that close on its foe, painted in code. Sheets turns
-- them into light in the weapon's colours; Strokes moves them. The long skins a slash wears are in Skins.
local Brush = require(script.Parent.Brush)

local Beasts = {}

export type Beast = "bird" | "bat" | "moth" | "jaw" | "weasel"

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

function Beasts.paint(beast: Beast): Brush.Painting
	return Brush.paint(SIZE, SIZE, true, DRAW[beast])
end

return Beasts
