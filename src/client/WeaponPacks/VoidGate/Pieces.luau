--!strict
-- The uploaded pieces of the Void Gate (built by art/voidgate). The scythe is in the hand; its blade is cut in six, so that
-- what has gone through a door can be left out. The rest belongs to no hand (`hand = "none"`): Stage takes copies of it for
-- the bracelet, the eye of the block, the doors, the sky inside them and the moments of a cut.
type Piece = { name: string, mesh: number, middle: Vector3, veil: number, scale: number?, hand: string? }

local pieces: { Piece } = {
	{ name = "Blade1", mesh = 1, middle = Vector3.new(-0.5765, 5.558, 0), veil = 0 },
	{ name = "Blade2", mesh = 1, middle = Vector3.new(0.5937, 5.457, 0), veil = 0 },
	{ name = "Blade3", mesh = 1, middle = Vector3.new(1.4669, 5.0006, 0), veil = 0 },
	{ name = "Blade4", mesh = 1, middle = Vector3.new(2.0176, 4.322, 0), veil = 0 },
	{ name = "Blade5", mesh = 1, middle = Vector3.new(2.4104, 3.4805, 0), veil = 0 },
	{ name = "Blade6", mesh = 1, middle = Vector3.new(2.6367, 2.4502, 0), veil = 0 },
	{ name = "Haft", mesh = 1, middle = Vector3.new(-0.3193, -0.46, 0), veil = 0 },
	{ name = "Head", mesh = 1, middle = Vector3.new(0.671, 3.8252, 0), veil = 0 },
	{ name = "Orb", mesh = 1, middle = Vector3.new(0.1001, 4.0505, 0.0008), veil = 0 },
	{ name = "Pane", mesh = 1, middle = Vector3.new(0.917, 4.1619, 0), veil = 0.35 },
	{ name = "ShardA", mesh = 1, middle = Vector3.new(-1.062, 4.4684, 0), veil = 0 },
	{ name = "ShardB", mesh = 1, middle = Vector3.new(-0.7415, 3.1335, 0), veil = 0 },
	{ name = "Band", mesh = 1, middle = Vector3.new(0, 0, 0.065), veil = 0, hand = "none" },
	{ name = "Gate", mesh = 1, middle = Vector3.new(0.0595, 0, 0), veil = 0, hand = "none" },
	{ name = "LidLeft", mesh = 1, middle = Vector3.new(-0.3449, 0, 0), veil = 0, hand = "none" },
	{ name = "LidRight", mesh = 1, middle = Vector3.new(0.3449, 0, 0), veil = 0, hand = "none" },
	{ name = "Cut1", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Cut2", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Cut3", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Cut4", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Cut5", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Cut6", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Cut7", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Cut8", mesh = 1, middle = Vector3.new(0, -0.0886, 0.6957), veil = 0, hand = "none" },
	{ name = "Ring1", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Ring2", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Ring3", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Ring4", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Ring5", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Ring6", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Ring7", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Ring8", mesh = 1, middle = Vector3.new(0, -0.0662, 0.0621), veil = 0, hand = "none" },
	{ name = "Door1", mesh = 1, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Door2", mesh = 1, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Door3", mesh = 1, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Door4", mesh = 1, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Sky", mesh = 1, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Splinter", mesh = 1, middle = Vector3.new(0, 0.08, 0), veil = 0, hand = "none" },
}

return pieces
