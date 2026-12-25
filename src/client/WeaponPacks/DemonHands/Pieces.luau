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
		mesh = 0,
		middle = Vector3.new(0.0665, -0.4453, 0.1454),
		veil = 0,
		hand = "right",
	},
	{
		name = "GauntletL",
		mesh = 0,
		middle = Vector3.new(-0.0665, -0.4453, 0.1454),
		veil = 0,
		hand = "left",
	},
	{
		name = "Arm",
		mesh = 0,
		middle = Vector3.new(0, -0.9846, 0.2968),
		veil = 0,
		hand = "none",
	},
	{
		name = "ArmL",
		mesh = 0,
		middle = Vector3.new(0, -0.9846, 0.2968),
		veil = 0,
		hand = "none",
	},
	{
		name = "Fist",
		mesh = 0,
		middle = Vector3.new(-0.0004, -0.8621, 0.1027),
		veil = 0,
		hand = "none",
	},
	{
		name = "FistL",
		mesh = 0,
		middle = Vector3.new(0.0004, -0.8621, 0.1027),
		veil = 0,
		hand = "none",
	},
	{
		name = "Digit",
		mesh = 0,
		middle = Vector3.new(-0.0002, 0.2364, 0.0691),
		veil = 0,
		hand = "none",
	},
	{
		name = "Talon",
		mesh = 0,
		middle = Vector3.new(0.0004, 0.5314, 0.0582),
		veil = 0,
		hand = "none",
	},
	{
		name = "Fangs",
		mesh = 0,
		middle = Vector3.new(0.0207, 0.6299, 0.0378),
		veil = 0,
		hand = "none",
	},
	{
		name = "Gust",
		mesh = 0,
		middle = Vector3.new(0.0146, -1.1952, -0.0383),
		veil = 0,
		color = Color3.fromRGB(232, 38, 63),
		material = Enum.Material.Neon,
		hand = "none",
	},
	{
		name = "Wave",
		mesh = 0,
		middle = Vector3.new(0.2148, 0.0475, 0.0381),
		veil = 0,
		color = Color3.fromRGB(232, 38, 63),
		material = Enum.Material.Neon,
		hand = "none",
	},
	{
		name = "Shard",
		mesh = 0,
		middle = Vector3.new(0.005, 0.1, -0.015),
		veil = 0,
		color = Color3.fromRGB(20, 18, 31),
		material = Enum.Material.SmoothPlastic,
		hand = "none",
	},
}

return pieces
