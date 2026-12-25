--!strict
-- The uploaded pieces of the Glass Rose (built by art/glassrose/make.sh). In the hands: the dagger and its glowing heart; the
-- left dagger is the same mesh a fifth shorter. The rest belongs to no hand (`hand = "none"`): Stage takes copies of it for
-- the thorn lances, the stems, the roses, the petals, the splinters and the Rose Window.
type Piece = { name: string, mesh: number, middle: Vector3, veil: number, scale: number?, hand: string? }

local pieces: { Piece } = {
	{
		name = "Dagger",
		mesh = 108913527080191,
		middle = Vector3.new(-0.163, 1.053, 0.102),
		veil = 0,
		scale = 0.8,
		hand = "right",
	},
	{
		name = "Heart",
		mesh = 137660795817683,
		middle = Vector3.new(-0.176, 0.584, 0.332),
		veil = 0,
		scale = 0.8,
		hand = "right",
	},
	{
		name = "DaggerLeft",
		mesh = 108913527080191,
		middle = Vector3.new(-0.163, 1.053, 0.102),
		veil = 0,
		scale = 0.64,
		hand = "left",
	},
	{
		name = "HeartLeft",
		mesh = 137660795817683,
		middle = Vector3.new(-0.176, 0.584, 0.332),
		veil = 0,
		scale = 0.64,
		hand = "left",
	},
	{ name = "Lance1", mesh = 71077756969610, middle = Vector3.new(-0.016, 0.442, 0.028), veil = 0, hand = "none" },
	{ name = "Lance2", mesh = 76356319357153, middle = Vector3.new(-0.043, 1.265, -0.134), veil = 0, hand = "none" },
	{ name = "Lance3", mesh = 127147270155282, middle = Vector3.new(0.01, 2.066, 0.098), veil = 0, hand = "none" },
	{ name = "Lance4", mesh = 75344807560777, middle = Vector3.new(0.131, 2.818, 0.026), veil = 0, hand = "none" },
	{ name = "Lance5", mesh = 96951347373180, middle = Vector3.new(-0.054, 3.732, -0.004), veil = 0, hand = "none" },
	{ name = "Lance6", mesh = 118764161540491, middle = Vector3.new(0.004, 4.575, -0.001), veil = 0, hand = "none" },
	{ name = "Stem", mesh = 86778812475741, middle = Vector3.new(0.01, 0.501, -0.058), veil = 0, hand = "none" },
	{ name = "StemTip", mesh = 124283725952112, middle = Vector3.new(-0.088, 0.5, 0.004), veil = 0, hand = "none" },
	{ name = "Bud", mesh = 105169790565758, middle = Vector3.new(0, 0.499, 0), veil = 0, hand = "none" },
	{ name = "Bloom", mesh = 109049638286908, middle = Vector3.new(0.019, 0.25, -0.032), veil = 0, hand = "none" },
	{ name = "PetalA", mesh = 134489621753359, middle = Vector3.new(0.078, 0.249, -0.048), veil = 0, hand = "none" },
	{ name = "PetalB", mesh = 130264555173734, middle = Vector3.new(-0.225, 0.619, -0.014), veil = 0, hand = "none" },
	{ name = "PetalC", mesh = 94058183235290, middle = Vector3.new(0.112, 0.703, 0.031), veil = 0, hand = "none" },
	{ name = "ShardA", mesh = 74930074951813, middle = Vector3.new(0.11, 0.016, 0.005), veil = 0, hand = "none" },
	{ name = "ShardB", mesh = 88755312953027, middle = Vector3.new(-0.006, 0.067, 0.005), veil = 0, hand = "none" },
	{ name = "ShardC", mesh = 91001710703458, middle = Vector3.new(0.037, -0.005, 0.005), veil = 0, hand = "none" },
	{ name = "Frame", mesh = 135269769943737, middle = Vector3.new(0.007, -0.002, 0), veil = 0, hand = "none" },
	{ name = "PaneRose", mesh = 74959998022668, middle = Vector3.new(1.347, 0, 0), veil = 0, hand = "none" },
	{ name = "PaneWine", mesh = 102514421983513, middle = Vector3.new(1.347, 0, 0), veil = 0, hand = "none" },
	{ name = "PaneClear", mesh = 84927831736714, middle = Vector3.new(0.524, 0, 0), veil = 0, hand = "none" },
}

return pieces
