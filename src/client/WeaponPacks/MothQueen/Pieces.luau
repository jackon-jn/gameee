--!strict
-- The uploaded pieces of the Moth Queen (built by art/mothqueen/make.sh). What is in the hands: the dagger and its light
-- stones. The rest belongs to no hand (`hand = "none"`): Stage takes copies of it for the wings, the moths, the queen
-- and the nine panes a slash is made of.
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
	{ name = "Pane1", mesh = 136149675974991, middle = Vector3.new(0.8213, 0.0067, 0.3364), veil = 0, hand = "none" },
	{ name = "Pane2", mesh = 81506388862250, middle = Vector3.new(0.6446, 0.011, 0.5424), veil = 0, hand = "none" },
	{ name = "Pane3", mesh = 130082075359098, middle = Vector3.new(0.4583, 0.0134, 0.6636), veil = 0, hand = "none" },
	{ name = "Pane4", mesh = 89386417011737, middle = Vector3.new(0.2585, 0.014, 0.7221), veil = 0, hand = "none" },
	{ name = "Pane5", mesh = 108794946240691, middle = Vector3.new(0, 0.0139, 0.7419), veil = 0, hand = "none" },
	{ name = "Pane6", mesh = 111856976910644, middle = Vector3.new(-0.2617, 0.0128, 0.7568), veil = 0, hand = "none" },
	{ name = "Pane7", mesh = 139999454180866, middle = Vector3.new(-0.4832, 0.0103, 0.716), veil = 0, hand = "none" },
	{ name = "Pane8", mesh = 75193802320721, middle = Vector3.new(-0.6948, 0.0071, 0.5708), veil = 0, hand = "none" },
	{ name = "Pane9", mesh = 92336478169450, middle = Vector3.new(-0.8732, 0.0035, 0.3364), veil = 0, hand = "none" },
}

return pieces
