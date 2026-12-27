--!strict
-- The body of a player's sky island and its return portal, in the stone of the Halcyon Isles. Looks only: the grass top
-- and the light sheet keep the size and the place the building grid and the prompt count on, and nothing rises above
-- the grass inside the grid (everything inside the 4 stud rim).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.IslandCatalog)

local V3, rgb, M = Vector3.new, Color3.fromRGB, Enum.Material
local GREEN = rgb(150, 186, 92)
local GOLD = rgb(201, 164, 92)
local GLOW = rgb(255, 222, 150)
-- lit, mid, shadow: the paint of the Halcyon Isles
local IVORY = { rgb(234, 228, 212), rgb(212, 203, 184), rgb(170, 160, 150) }
local ROCK = { rgb(190, 178, 164), rgb(158, 148, 144), rgb(118, 112, 128) }
local CRAG = { rgb(133, 125, 123), rgb(118, 112, 128), rgb(100, 95, 109) }
local EDGE = C.PLATFORM / 2

-- Hanging rock, each a four-sided point: x, z, width, depth, turn. The deep ones are violet-grey.
local POINTS = {
	{ 9, -8, 66, 64, 0.24 },
	{ -17, 13, 58, 50, 0.95 },
	{ 29, 28, 46, 38, 0.5 },
	{ -31, -30, 48, 31, 1.15 },
}
-- Broken edge under the grass: side (quarter turns), place along it, width, depth, reach inward.
local CLIFFS = {
	{ 0, -26, 36, 14, 16 },
	{ 0, 31, 42, 27, 40 },
	{ 1, -30, 26, 12, 16 },
	{ 1, 20, 36, 20, 18 },
	{ 2, -36, 28, 11, 15 },
	{ 2, 4, 32, 23, 18 },
	{ 3, -22, 34, 13, 16 },
	{ 3, 22, 30, 25, 20 },
}
-- Grass that hangs over the edge: side, place along it, width, drop.
local LIPS = {
	{ 0, -24, 20, 4.5 },
	{ 1, -8, 15, 3.4 },
	{ 1, 36, 22, 5 },
	{ 2, 20, 24, 4 },
	{ 3, -37, 18, 5.2 },
	{ 3, 12, 14, 3.2 },
}
-- Stones that broke off and still hang in the air: x, y, z, size, turn.
local STONES = {
	{ 38, -44, -20, 7, 0.7 },
	{ -46, -34, 18, 9, 2.1 },
	{ 20, -60, 26, 5, 3.9 },
}
-- The kerb, stone by stone: side, from, to, height, turn, tilt. A turned stone is a worn one: lower and half sunken.
-- No stone is higher than 2 studs, the height the rim has always had, and no joint is wide enough to catch a foot.
local KERB = {
	{ 0, -47.8, -30, 1.7, 0, 0 },
	{ 0, -29.6, -9.3, 2, 0, 0 },
	{ 0, 9.3, 27, 1.8, 0, 0 },
	{ 0, 27.8, 35.6, 0.9, 0.14, 0.09 },
	{ 0, 36.4, 47.8, 1.9, 0, 0 },
	{ 1, -47.8, -26, 2, 0, 0 },
	{ 1, -25.5, 3, 1.6, 0, 0 },
	{ 1, 3.4, 20, 1.9, 0, 0 },
	{ 1, 20.8, 29, 1, -0.15, -0.08 },
	{ 1, 29.8, 47.8, 1.7, 0, 0 },
	{ 2, -47.8, -20, 1.8, 0, 0 },
	{ 2, -19.6, 13, 2, 0, 0 },
	{ 2, 13.5, 47.8, 1.6, 0, 0 },
	{ 3, -47.8, -35, 1.9, 0, 0 },
	{ 3, -34.2, -26.6, 0.8, 0.16, -0.1 },
	{ 3, -25.8, 9, 1.7, 0, 0 },
	{ 3, 9.4, 47.8, 2, 0, 0 },
}

local Body = {}

local function make(
	class: string,
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	solid: boolean?
): BasePart
	local part = Instance.new(class :: any) :: BasePart
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = M.SmoothPlastic
	part.CanCollide = solid == true
	part.CanQuery = solid == true
	part.CastShadow = solid == true and math.max(size.X, size.Y, size.Z) >= 6
	part.Parent = parent
	return part
end

-- A corner wedge that hangs from `foot`, flat side up. `turn`, in quarters, says which corner the tip hangs under:
-- 0 inner right, 1 outer right, 2 outer left, 3 inner left, when `foot` looks out over the edge.
local function fang(parent: Instance, name: string, foot: CFrame, size: Vector3, color: Color3, turn: number?)
	local quarter = turn or 0
	local own = if quarter % 2 == 1 then V3(size.Z, size.Y, size.X) else size
	local hung = foot * CFrame.Angles(0, quarter * math.pi / 2, 0) * CFrame.Angles(math.pi, 0, 0)
	return make("CornerWedgePart", parent, name, own, hung * CFrame.new(0, size.Y / 2, 0), color)
end

local function underside(base: Model, frame: CFrame)
	make("Part", base, "Shelf", V3(EDGE * 2 - 3, 3.5, EDGE * 2 - 3), frame * CFrame.new(0, -3.4, 0), ROCK[2])
	for i, p in POINTS do
		local tones = if p[4] > 45 then CRAG else { ROCK[2], CRAG[1], ROCK[3] }
		local foot = frame * CFrame.new(p[1], -4.6 - i * 0.05, p[2]) * CFrame.Angles(0, p[5], 0)
		for quarter = 0, 3 do
			local spot = foot * CFrame.Angles(0, quarter * math.pi / 2, 0) * CFrame.new(-p[3] / 4, 0, -p[3] / 4)
			fang(base, "Under", spot, V3(p[3] / 2, p[4], p[3] / 2), tones[1 + quarter % 3])
		end
	end
	for i, c in CLIFFS do
		local side = frame * CFrame.Angles(0, c[1] * math.pi / 2, 0) -- its -Z looks out over the edge
		local spot = side * CFrame.new(c[2], -1.7, -EDGE - 0.4 - i % 3 * 0.5 + c[5] / 2)
		fang(base, "Cliff", spot, V3(c[3], c[4], c[5]), ROCK[1 + i % 2], i)
	end
	for i, l in LIPS do
		local side = frame * CFrame.Angles(0, l[1] * math.pi / 2, 0)
		local spot = side * CFrame.new(l[2], -0.05, -EDGE - 0.7)
		fang(base, "GrassLip", spot, V3(l[3], l[4], 2.6), GREEN, 1 + i % 2).Material = M.Grass
	end
	for i, s in STONES do
		local spot = frame * CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0.12 * i, s[5], 0.2)
		fang(base, "Stone", spot, V3(s[4], s[4] * 1.8, s[4] * 0.8), ROCK[1 + i % 3])
	end
end

local function kerb(base: Model, frame: CFrame)
	for side = 0, 3 do
		local corner = frame * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(EDGE - 1.7, 1, 1.7 - EDGE)
		make("Part", base, "KerbCorner", V3(4.2, 2, 4.2), corner, IVORY[1], true)
	end
	for i, k in KERB do
		local worn = k[5] ~= 0
		local wide = if worn then 2.6 else 3.3 + i % 3 * 0.25
		local size = V3(k[3] - k[2], if worn then k[4] + 0.6 else k[4], wide)
		local spot = frame
			* CFrame.Angles(0, k[1] * math.pi / 2, 0)
			* CFrame.new((k[2] + k[3]) / 2, k[4] - size.Y / 2, (if worn then 2 else wide / 2 - 0.1) - EDGE)
			* CFrame.Angles(0, k[5], k[6])
		make("Part", base, "Kerb", size, spot, if worn then IVORY[3] else IVORY[1 + i % 2], true)
	end
end

-- Two pillars and a stone arch round the light sheet, its left shoulder still whole. `at` is the middle of its foot.
local function portal(base: Model, at: CFrame): BasePart
	make("Part", base, "Sill", V3(9.4, 2, 3.4), at * CFrame.new(0, 1, 0), IVORY[2], true)
	for _, s in { -1, 1 } do
		local foot = at * CFrame.new(s * 6.9, 0, 0)
		make("Part", base, "PillarBase", V3(4.4, 2.4, 3.8), foot * CFrame.new(0, 1.2, 0), IVORY[2], true)
		local turned = foot * CFrame.new(0, 5.7, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local shaft = make("Part", base, "Pillar", V3(6.8, 3, 3), turned, IVORY[1], true) :: Part
		shaft.Shape = Enum.PartType.Cylinder
		make("Part", base, "Capital", V3(4.8, 1.4, 3.8), foot * CFrame.new(0, 9.5, 0), IVORY[2], true)
	end
	-- five stones of unequal depth, so that no two faces lie in one plane; the fourth has slipped
	for i, stone in { { 3, 3.2 }, { 2.8, 3.5 }, { 3.8, 3.7 }, { 3.2, 3.3 }, { 3, 3.6 } } do
		local out = 5.3 + stone[1] / 2 + (if i == 4 then 0.4 else 0)
		local spot = at * CFrame.new(0, 9.7, 0) * CFrame.Angles(0, 0, math.rad(i * 36 - 108)) * CFrame.new(0, out, 0)
		make("Part", base, "Arch", V3(4.7, stone[1], stone[2]), spot, IVORY[1 + i % 2], true)
	end
	make("Part", base, "Keystone", V3(1, 3.4, 3.9), at * CFrame.new(0, 17, 0), GOLD)

	local sheet = make("Part", base, "ReturnPortal", V3(11, 15, 0.5), at * CFrame.new(0, 7.5, 0), GLOW)
	sheet.Material = M.Neon
	sheet.Transparency = 0.35
	sheet.CanQuery = true
	local held = Instance.new("Attachment")
	held.CFrame = CFrame.new(0, -3, 3) -- before the sheet: a light inside it would light nothing you see
	held.Parent = sheet
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = GLOW, 14, 1, false
	light.Parent = held
	return sheet
end

-- The whole body round `origin`, the middle of the grass, and the light sheet that carries the way home. A slot turns
-- the rock under the grass by quarters, so two neighbours never show the same side.
function Body.build(origin: Vector3, slot: number): (Model, BasePart)
	local base = Instance.new("Model")
	base.Name = "Base"
	local frame = CFrame.new(origin)
	local grass = make("Part", base, "Grass", V3(C.PLATFORM, 2, C.PLATFORM), frame * CFrame.new(0, -1, 0), GREEN, true)
	grass.Material = M.Grass
	underside(base, frame * CFrame.Angles(0, slot % 4 * math.pi / 2, 0))
	kerb(base, frame)
	return base, portal(base, frame * CFrame.new(C.PORTAL[1], 0, C.PORTAL[3]))
end

return Body
