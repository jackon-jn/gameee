--!strict
-- The uploaded pieces of the Moth Queen (built by art/mothqueen/make.sh). What is in the hands: the dagger and its light
-- stones. The rest belongs to no hand (`hand = "none"`): Stage takes copies of it for the wings, the moths, the queen (her
-- own gold and violet skin on the same pieces), the eight moments of a slash and of a dart, and the shells of moths that
-- close round a body.
type Piece = { name: string, mesh: number, middle: Vector3, veil: number, scale: number?, hand: string? }

local pieces: { Piece } = {
	{ name = "Dagger", mesh = 121440499882809, middle = Vector3.new(-0.24, 1.0, 0.0006), veil = 0, scale = 0.8 },
	{ name = "Stone", mesh = 135423356340667, middle = Vector3.new(-0.265, 0.84, 0), veil = 0, scale = 0.8 },
	{
		name = "ForeRight",
		mesh = 103428784030419,
		middle = Vector3.new(1.8037, 1.3821, 0.0552),
		veil = 0,
		hand = "none",
	},
	{
		name = "ForeLeft",
		mesh = 79352253068480,
		middle = Vector3.new(-1.8027, 1.3824, 0.0552),
		veil = 0,
		hand = "none",
	},
	{
		name = "HindRight",
		mesh = 134120288743926,
		middle = Vector3.new(1.1831, -1.83, 0.0365),
		veil = 0,
		hand = "none",
	},
	{
		name = "HindLeft",
		mesh = 111149600392760,
		middle = Vector3.new(-1.1816, -1.83, 0.0361),
		veil = 0,
		hand = "none",
	},
	{ name = "Moth", mesh = 89773361235745, middle = Vector3.new(0, 0.1023, 0), veil = 0, hand = "none" },
	{ name = "MothWing", mesh = 119993645084926, middle = Vector3.new(0.3377, -0.0131, 0), veil = 0, hand = "none" },
	{ name = "Queen", mesh = 122944151667338, middle = Vector3.new(0, 0.0474, 0.5249), veil = 0, hand = "none" },
	{
		name = "RoyalForeRight",
		mesh = 103428784030419,
		middle = Vector3.new(1.8037, 1.3821, 0.0552),
		veil = 0,
		hand = "none",
	},
	{
		name = "RoyalForeLeft",
		mesh = 79352253068480,
		middle = Vector3.new(-1.8027, 1.3824, 0.0552),
		veil = 0,
		hand = "none",
	},
	{
		name = "RoyalHindRight",
		mesh = 134120288743926,
		middle = Vector3.new(1.1831, -1.83, 0.0365),
		veil = 0,
		hand = "none",
	},
	{
		name = "RoyalHindLeft",
		mesh = 111149600392760,
		middle = Vector3.new(-1.1816, -1.83, 0.0361),
		veil = 0,
		hand = "none",
	},
	{ name = "RoyalQueen", mesh = 122944151667338, middle = Vector3.new(0, 0.0474, 0.5249), veil = 0, hand = "none" },
	{ name = "Slash1", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Slash2", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Slash3", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Slash4", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Slash5", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Slash6", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Slash7", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Slash8", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart1", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart2", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart3", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart4", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart5", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart6", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart7", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Dart8", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Shroud1", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Shroud2", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Shroud3", mesh = 0, middle = Vector3.zero, veil = 0, hand = "none" },
}

return pieces
