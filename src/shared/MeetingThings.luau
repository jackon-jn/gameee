--!strict
-- The thing at each village's meeting spot, one of three, turning over with the day (docs/MVP-SPEC.md "Village
-- people"): a few plain parts and the line a player gets for looking. Pure data and the day's pick.
local WorldClock = require(script.Parent.WorldClock)

export type Piece = {
	size: Vector3,
	at: CFrame, -- from the ground under the meeting spot
	color: Color3,
	material: string, -- an Enum.Material name (headless specs have no Enum)
	shape: string?,
}
export type Thing = { name: string, line: string, pieces: { Piece } }

local MeetingThings = {}

-- Which of a village's things stands at server time `now`: the same on every server.
function MeetingThings.index(now: number, count: number): number
	return math.floor(now / WorldClock.CYCLE) % count + 1
end

local rgb, v3 = Color3.fromRGB, Vector3.new
local WOOD, DARK, BREAD = rgb(120, 90, 60), rgb(74, 58, 44), rgb(196, 146, 82)
local IRON, STONE, BRONZE = rgb(72, 74, 80), rgb(126, 122, 116), rgb(150, 112, 62)
local ROPE, HIDE, CHALK = rgb(170, 148, 108), rgb(150, 108, 76), rgb(216, 214, 204)
local LEAF, BLOOM, FISH = rgb(96, 128, 74), rgb(176, 120, 150), rgb(150, 160, 166)

local function piece(
	size: Vector3,
	x: number,
	y: number,
	z: number,
	color: Color3,
	material: string, -- an Enum.Material name (headless specs have no Enum)
	turn: CFrame?,
	shape: string?
): Piece
	local at = CFrame.new(x, y, z) * (turn or CFrame.identity)
	return { size = size, at = at, color = color, material = material, shape = shape }
end

local UP = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder on end
local wood, metal, cloth = "WoodPlanks", "Metal", "Fabric"
local rock, grass, cylinder = "Slate", "Grass", "Cylinder"
local ball = "Ball"

MeetingThings.BY_VILLAGE = {
	villageMillbrook = {
		{
			name = "Bread cart",
			line = "Still warm. Somebody was up before the birds.",
			pieces = {
				piece(v3(4, 0.4, 2.4), 0, 1.8, 0, WOOD, wood),
				piece(v3(0.4, 2.2, 2.2), -1.2, 1.1, 1.4, DARK, wood, CFrame.Angles(0, math.pi / 2, 0), cylinder),
				piece(v3(0.4, 2.2, 2.2), -1.2, 1.1, -1.4, DARK, wood, CFrame.Angles(0, math.pi / 2, 0), cylinder),
				piece(v3(1.4, 0.8, 0.9), -0.8, 2.4, 0.3, BREAD, cloth),
				piece(v3(1.1, 0.7, 0.8), 0.7, 2.35, -0.4, BREAD, cloth, CFrame.Angles(0, 0.6, 0)),
				piece(v3(2.4, 0.2, 0.2), 3, 1.5, 0, DARK, wood, CFrame.Angles(0, 0, -0.35)),
			},
		},
		{
			name = "Sick cow",
			line = "She has not touched her hay since morning.",
			pieces = {
				piece(v3(4.2, 2, 2.2), 0, 1.2, 0, CHALK, cloth),
				piece(v3(1.5, 1.2, 1.3), 2.6, 1.1, 0.3, DARK, cloth, CFrame.Angles(0, 0, -0.45)),
				piece(v3(1.8, 0.9, 0.2), -0.6, 1.5, 1.15, DARK, cloth),
				piece(v3(1.6, 0.5, 1.6), 4.4, 0.25, 0.4, rgb(190, 164, 96), grass),
			},
		},
		{
			name = "Chalk note",
			line = "Chalked on the board: GONE FOR THE DOCTOR. DON'T EAT THE PIE.",
			pieces = {
				piece(v3(4, 0.3, 2), 0, 2.2, 0, WOOD, wood),
				piece(v3(0.3, 2.1, 1.6), -1.7, 1.05, 0, DARK, wood),
				piece(v3(0.3, 2.1, 1.6), 1.7, 1.05, 0, DARK, wood),
				piece(v3(1.6, 1.1, 0.15), 0.4, 2.9, 0, DARK, rock, CFrame.Angles(-0.25, 0, 0)),
				piece(v3(1.1, 0.12, 0.05), 0.4, 3, 0.1, CHALK, rock, CFrame.Angles(-0.25, 0, 0)),
			},
		},
	},
	villagePinehollow = {
		{
			name = "Ribbon sapling",
			line = "Each ribbon is somebody's wish. The blue one is new.",
			pieces = {
				piece(v3(4, 0.35, 0.35), 0, 2, 0, DARK, "Wood", UP, cylinder),
				piece(v3(2.6, 2.6, 2.6), 0, 4.6, 0, LEAF, grass, nil, ball),
				piece(v3(0.15, 1.5, 0.3), 1, 3.1, 0.6, BLOOM, cloth, CFrame.Angles(0.2, 0, 0.15)),
				piece(v3(0.15, 1.2, 0.3), -0.9, 3.3, -0.5, rgb(90, 130, 180), cloth, CFrame.Angles(-0.15, 0, -0.1)),
			},
		},
		{
			name = "Fallen nest",
			line = "Three eggs, all whole. Someone is keeping watch for the mother.",
			pieces = {
				piece(v3(1.4, 2.4, 2.4), 0, 0.7, 0, DARK, "Wood", UP, cylinder),
				piece(v3(0.5, 1.7, 1.7), 0, 1.65, 0, ROPE, grass, UP, cylinder),
				piece(v3(0.5, 0.5, 0.5), 0.25, 2.05, 0.1, CHALK, "SmoothPlastic", nil, ball),
				piece(v3(0.5, 0.5, 0.5), -0.3, 2.05, 0.2, CHALK, "SmoothPlastic", nil, ball),
				piece(v3(0.5, 0.5, 0.5), 0, 2.05, -0.3, CHALK, "SmoothPlastic", nil, ball),
			},
		},
		{
			name = "Drying herbs",
			line = "Smells like rain and pepper. Don't sneeze on it.",
			pieces = {
				piece(v3(0.25, 3.6, 0.25), -2, 1.8, 0, WOOD, "Wood"),
				piece(v3(0.25, 3.6, 0.25), 2, 1.8, 0, WOOD, "Wood"),
				piece(v3(4.4, 0.2, 0.2), 0, 3.5, 0, WOOD, "Wood"),
				piece(v3(0.6, 1.3, 0.6), -1, 2.75, 0, LEAF, grass),
				piece(v3(0.5, 1, 0.5), 0.2, 2.9, 0, BLOOM, grass),
				piece(v3(0.7, 1.5, 0.6), 1.3, 2.65, 0, LEAF, grass),
			},
		},
	},
	villageRiverbend = {
		{
			name = "Fish rack",
			line = "Somebody counted these twice and got two answers.",
			pieces = {
				piece(v3(0.25, 3, 0.25), -2, 1.5, 0, WOOD, "Wood", CFrame.Angles(0, 0, -0.08)),
				piece(v3(0.25, 3, 0.25), 2, 1.5, 0, WOOD, "Wood", CFrame.Angles(0, 0, 0.08)),
				piece(v3(4.4, 0.2, 0.2), 0, 2.9, 0, WOOD, "Wood"),
				piece(v3(0.5, 1.4, 0.15), -1.2, 2.1, 0, FISH, "SmoothPlastic"),
				piece(v3(0.4, 1.1, 0.15), 0, 2.25, 0, FISH, "SmoothPlastic"),
				piece(v3(0.55, 1.6, 0.15), 1.3, 2, 0, FISH, "SmoothPlastic"),
			},
		},
		{
			name = "Torn net",
			line = "Something with teeth went through this. A big something.",
			pieces = {
				piece(v3(3.6, 0.3, 2.6), 0, 0.2, 0, ROPE, cloth, CFrame.Angles(0, 0.3, 0)),
				piece(v3(1.6, 0.8, 1.4), 0.9, 0.5, 0.3, ROPE, cloth, CFrame.Angles(0.2, -0.5, 0.1)),
				piece(v3(1.2, 1.2, 1.2), -2.3, 0.6, -0.4, BRONZE, "Wood", nil, ball),
			},
		},
		{
			name = "Upturned boat",
			line = "Patched again. The patch has a patch.",
			pieces = {
				piece(v3(5.2, 0.9, 2.4), 0, 0.9, 0, WOOD, wood),
				piece(v3(4.2, 0.6, 1.5), 0, 1.65, 0, WOOD, wood),
				piece(v3(1.2, 0.1, 0.9), 0.8, 2, 0.2, HIDE, "Leather", CFrame.Angles(0, 0.3, 0)),
				piece(v3(0.5, 0.5, 2.8), -1.8, 0.25, 0, DARK, "Wood"),
				piece(v3(0.5, 0.5, 2.8), 1.8, 0.25, 0, DARK, "Wood"),
			},
		},
	},
	villageAshford = {
		{
			name = "Cold blade",
			line = "Half finished and stone cold. Whoever it is left in a hurry.",
			pieces = {
				piece(v3(1.6, 1.6, 1.2), 0, 0.8, 0, STONE, rock),
				piece(v3(2.8, 0.7, 1.2), 0, 1.95, 0, IRON, metal),
				piece(v3(2.6, 0.14, 0.45), 0.2, 2.37, 0, rgb(160, 164, 172), metal, CFrame.Angles(0, 0.25, 0)),
				piece(v3(0.8, 0.25, 0.25), -1.45, 2.4, 0.43, HIDE, "Leather", CFrame.Angles(0, 0.25, 0)),
			},
		},
		{
			name = "Cracked bell",
			line = "It rang once this morning and said a word nobody liked.",
			pieces = {
				piece(v3(2.6, 2.8, 2.8), 0, 1.7, 0, BRONZE, metal, UP, cylinder),
				piece(v3(0.5, 3.3, 3.3), 0, 0.35, 0, BRONZE, metal, UP, cylinder),
				piece(v3(0.15, 2.2, 0.2), 0.4, 1.6, 1.38, rgb(30, 26, 22), rock, CFrame.Angles(0, 0, 0.35)),
			},
		},
		{
			name = "Crate for the capital",
			line = "Nailed shut and marked for the capital. It clinks.",
			pieces = {
				piece(v3(3.4, 2.4, 2.4), 0, 1.2, 0, WOOD, wood),
				piece(v3(3.6, 0.3, 2.6), 0, 0.6, 0, IRON, metal),
				piece(v3(3.6, 0.3, 2.6), 0, 1.9, 0, IRON, metal),
				piece(v3(1.6, 1.3, 1.6), 2.6, 0.65, 0.8, WOOD, wood, CFrame.Angles(0, 0.5, 0)),
			},
		},
	},
} :: { [string]: { Thing } }

return MeetingThings
