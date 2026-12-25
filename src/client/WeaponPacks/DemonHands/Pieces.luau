--!strict
-- The uploaded pieces of the Demon Hands: a gauntlet for each fist, and what floats free (demon arms with fingers that
-- bend, closed fists, stone, wind). `middle` and the sizes were read from the uploaded models.
type Piece = {
	name: string,
	mesh: number,
	middle: Vector3,
	veil: number,
	scale: number?,
	color: Color3?,
	material: Enum.Material?,
	hand: string?,
}

local pieces: { Piece } = {
	{
		name = "Gauntlet",
		mesh = 130335384020626,
		middle = Vector3.new(0.0665, -0.4453, 0.1454),
		veil = 0,
		hand = "right",
	},
	{
		name = "GauntletL",
		mesh = 95678689204916,
		middle = Vector3.new(-0.0665, -0.4453, 0.1454),
		veil = 0,
		hand = "left",
	},
	{
		name = "Arm",
		mesh = 115790307967080,
		middle = Vector3.new(0, -0.9846, 0.2968),
		veil = 0,
		hand = "none",
	},
	{
		name = "ArmL",
		mesh = 108948962657033,
		middle = Vector3.new(0, -0.9846, 0.2968),
		veil = 0,
		hand = "none",
	},
	{
		name = "Fist",
		mesh = 71950365215088,
		middle = Vector3.new(-0.0004, -0.8621, 0.1027),
		veil = 0,
		hand = "none",
	},
	{
		name = "FistL",
		mesh = 74800732069270,
		middle = Vector3.new(0.0004, -0.8621, 0.1027),
		veil = 0,
		hand = "none",
	},
	{
		name = "Digit",
		mesh = 117177038281137,
		middle = Vector3.new(-0.0002, 0.2364, 0.0691),
		veil = 0,
		hand = "none",
	},
	{
		name = "Talon",
		mesh = 75238389842064,
		middle = Vector3.new(0.0004, 0.5314, 0.0582),
		veil = 0,
		hand = "none",
	},
	{
		name = "Fangs",
		mesh = 117414796670587,
		middle = Vector3.new(0.0207, 0.6299, 0.0378),
		veil = 0,
		hand = "none",
	},
	{
		name = "Gust",
		mesh = 136928805227546,
		middle = Vector3.new(0.0146, -1.1952, -0.0383),
		veil = 0,
		color = Color3.fromRGB(232, 38, 63),
		material = Enum.Material.Neon,
		hand = "none",
	},
	{
		name = "Wave",
		mesh = 84678662868538,
		middle = Vector3.new(0.2148, 0.0475, 0.0381),
		veil = 0,
		color = Color3.fromRGB(232, 38, 63),
		material = Enum.Material.Neon,
		hand = "none",
	},
	{
		name = "Shard",
		mesh = 74877505873411,
		middle = Vector3.new(0.005, 0.1, -0.015),
		veil = 0,
		color = Color3.fromRGB(20, 18, 31),
		material = Enum.Material.SmoothPlastic,
		hand = "none",
	},
	{
		name = "Tail",
		mesh = 102499832449279,
		middle = Vector3.new(-0.0132, -1.9531, 0.0282),
		veil = 0,
		color = Color3.fromRGB(20, 18, 31),
		material = Enum.Material.SmoothPlastic,
		hand = "none",
	},
}

return pieces
