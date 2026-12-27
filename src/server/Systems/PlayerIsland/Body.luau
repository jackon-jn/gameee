--!strict
-- The body of a player's sky island and its return portal, in the stone of the Halcyon Isles. Looks only: the grass top
-- and the light sheet keep the size and the place the building grid and the prompt count on, and nothing rises above
-- the grass inside the grid (everything inside the 4 stud rim).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.IslandCatalog)

local V3, rgb, M = Vector3.new, Color3.fromRGB, Enum.Material
local GREEN = rgb(150, 186, 92)
local HANGING = rgb(126, 162, 80) -- grass over the edge, a tone deeper than the lawn
local GOLD = rgb(201, 164, 92)
local GLOW = rgb(255, 222, 150)
-- lit, mid, shadow: the paint of the Halcyon Isles
local IVORY = { rgb(234, 228, 212), rgb(212, 203, 184), rgb(170, 160, 150) }
local ROCK = { rgb(190, 178, 164), rgb(158, 148, 144), rgb(118, 112, 128) }
local CRAG = { rgb(133, 125, 123), rgb(118, 112, 128), rgb(100, 95, 109) }
local EDGE = C.PLATFORM / 2

-- Nothing here but the kerb is solid, so nothing past the kerb may look like a step: seen from above, no face flatter
-- than 45 degrees shows outside the 104 studs of grass. All tops of the rock end under it.
-- Hanging rock, each a four-sided point: x, z, width, depth, turn, first quarter (what the big one hides is not built).
local POINTS = {
	{ 5, -6, 60, 62, 0.35, 0 },
	{ 24, 23, 38, 43, -0.6, 2 },
	{ -24, -22, 36, 34, 2.5, 2 },
}
local BROKEN = { 1, 0.7, 0.86, 0.56 } -- how much of its depth each quarter of a point still has
-- Broken edge under the grass: side (quarter turns), place along it, width, height, reach inward, set back, turn, tip
-- (`fang`). The last of each side is a corner and closes the next side too.
local CLIFFS = {
	{ 0, -16, 32, 23, 20, 2.6, 0.12, 1 },
	{ 0, 10, 28, 13, 16, 1.8, -0.1, 2 },
	{ 0, 37, 29, 17, 24, 0.3, 0, 1 },
	{ 1, -17, 30, 12, 17, 3.2, -0.14, 2 },
	{ 1, 8, 32, 19, 20, 2, 0.08, 1 },
	{ 1, 38, 27, 26, 22, 0.3, 0, 2 },
	{ 2, -15, 29, 26, 22, 2.4, 0.13, 2 },
	{ 2, 10, 30, 15, 17, 3.4, -0.16, 1 },
	{ 2, 36, 31, 12, 26, 0.3, 0, 1 },
	{ 3, -14, 33, 18, 19, 1.8, -0.07, 1 },
	{ 3, 14, 27, 25, 21, 2.6, 0.15, 2 },
	{ 3, 39, 25, 22, 27, 0.4, 0, 2 },
}
-- Grass that hangs over the edge: side, place along it, width, drop, tip.
local LIPS = {
	{ 0, -30, 30, 5.2, 1 },
	{ 1, 14, 36, 5.8, 3 },
	{ 2, 30, 24, 4.4, 1 },
	{ 3, -34, 26, 5.4, 3 },
	{ 3, 18, 20, 4, 1 },
}
-- Stones that broke off and still hang in the air: x, y, z, size, turn.
local STONES = {
	{ 46, -36, -26, 9, 0.7 },
	{ -44, -48, 24, 7, 2.1 },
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
	{ 1, -25.5, -12.6, 1.6, 0, 0 },
	{ 1, -12.1, 3, 1.8, 0, 0 },
	{ 1, 3.4, 20, 2, 0, 0 },
	{ 1, 20.8, 29, 1, -0.15, -0.08 },
	{ 1, 29.8, 47.8, 1.7, 0, 0 },
	{ 2, -47.8, -28.4, 1.8, 0, 0 },
	{ 2, -27.6, -19.4, 0.9, -0.13, 0.09 },
	{ 2, -18.6, 2.6, 2, 0, 0 },
	{ 2, 3, 15.5, 1.6, 0, 0 },
	{ 2, 15.9, 37, 1.9, 0, 0 },
	{ 2, 37.4, 47.8, 1.7, 0, 0 },
	{ 3, -47.8, -35, 1.9, 0, 0 },
	{ 3, -34.2, -26.6, 0.8, 0.16, -0.1 },
	{ 3, -25.8, -5, 1.7, 0, 0 },
	{ 3, -4.6, 12, 2, 0, 0 },
	{ 3, 12.4, 33, 1.8, 0, 0 },
	{ 3, 33.4, 47.8, 1.6, 0, 0 },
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
	part.CanTouch = solid == true
	part.CastShadow = solid == true and math.max(size.X, size.Y, size.Z) >= 6
	part.Parent = parent
	return part
end

-- A corner wedge that hangs from `foot`, flat side up. `turn`, in quarters, says which corner the tip hangs under:
-- 0 inner right, 1 outer right, 2 outer left, 3 inner left, when `foot` looks out over the edge.
-- A plain wedge hangs the same way: a flat tongue with its tip at the right (1) or the left (3).
local function fang(
	parent: Instance,
	name: string,
	foot: CFrame,
	size: Vector3,
	color: Color3,
	quarter: number,
	class: string?
)
	local own = if quarter % 2 == 1 then V3(size.Z, size.Y, size.X) else size
	local hung = foot * CFrame.Angles(0, quarter * math.pi / 2, 0) * CFrame.Angles(math.pi, 0, 0)
	return make(class or "CornerWedgePart", parent, name, own, hung * CFrame.new(0, size.Y / 2, 0), color)
end

local function underside(base: Model, frame: CFrame)
	local shelf = frame * CFrame.new(0, -3.4, 0) * CFrame.Angles(0, 0.2, 0)
	make("Part", base, "Shelf", V3(82, 3.5, 82), shelf, ROCK[3])
	for i, p in POINTS do
		local tones = if i == 1 then CRAG else { ROCK[2], CRAG[1], ROCK[3] }
		local foot = frame * CFrame.new(p[1], -4.6 - i * 0.05, p[2]) * CFrame.Angles(0, p[5], 0)
		for quarter = p[6], 3 do
			local spot = foot * CFrame.Angles(0, quarter * math.pi / 2, 0) * CFrame.new(-p[3] / 4, 0, -p[3] / 4)
			local size = V3(p[3] / 2, p[4] * BROKEN[1 + quarter], p[3] / 2)
			fang(base, "Under", spot, size, tones[1 + quarter % 3], 0)
		end
	end
	for i, c in CLIFFS do
		local side = frame * CFrame.Angles(0, c[1] * math.pi / 2, 0) -- its -Z looks out over the edge
		local spot = side * CFrame.new(c[2], -1.7 - i * 0.02, c[6] + c[5] / 2 - EDGE) * CFrame.Angles(0, c[7], 0)
		fang(base, "Cliff", spot, V3(c[3], c[4], c[5]), ROCK[1 + i % 2], c[8])
	end
	for _, l in LIPS do
		local side = frame * CFrame.Angles(0, l[1] * math.pi / 2, 0)
		-- it starts inside the grass and leans out, 61 degrees steep
		local spot = side * CFrame.new(l[2], -0.4, 0.8 - EDGE) * CFrame.Angles(0.5, 0, 0)
		fang(base, "GrassLip", spot, V3(l[3], l[4], 1.2), HANGING, l[5], "WedgePart").Material = M.Grass
	end
	for i, s in STONES do
		local spot = frame * CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, s[5], 0) * CFrame.Angles(0.95, 0, 0)
		fang(base, "Stone", spot, V3(s[4], s[4] * 1.8, s[4] * 0.8), ROCK[1 + i % 3], 0)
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
