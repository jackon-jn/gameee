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
	{ name = "Slash1", mesh = 124272323311931, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Slash2", mesh = 88093797582633, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Slash3", mesh = 100261271784321, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Slash4", mesh = 95568095038049, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Slash5", mesh = 108938226117795, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Slash6", mesh = 70976025421535, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Slash7", mesh = 126467525470301, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Slash8", mesh = 120752863943792, middle = Vector3.new(0, 0.0154, 0.6083), veil = 0, hand = "none" },
	{ name = "Dart1", mesh = 91560628031440, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Dart2", mesh = 116345501068620, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Dart3", mesh = 75761084029008, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Dart4", mesh = 88553769996158, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Dart5", mesh = 108823208716470, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Dart6", mesh = 118478384781054, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Dart7", mesh = 83768346257317, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Dart8", mesh = 94811291408701, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Shroud1", mesh = 134627533435888, middle = Vector3.new(0.0377, 0.1414, 0.0389), veil = 0, hand = "none" },
	{
		name = "Shroud2",
		mesh = 106863014758403,
		middle = Vector3.new(-0.0513, 0.1427, 0.0176),
		veil = 0,
		hand = "none",
	},
	{ name = "Shroud3", mesh = 125654717214790, middle = Vector3.new(0.0587, 0.026, -0.0234), veil = 0, hand = "none" },
}

return pieces
