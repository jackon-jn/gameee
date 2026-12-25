--!strict
-- The uploaded pieces of Zero Second (built by art/zerosecond/build.py). In the hand: Blade and Hilt. The rest belongs to
-- no hand (`hand = "none"`): Stage takes copies of it. Slash is a cut in six parts that meet, Shard the same six run out
-- to points (radius 1 round the wielder, ahead is +Z, from +X to -X); Line and Scar one long cut (length along Y); Echo a
-- frozen moment of the blade.
type Piece = { name: string, mesh: number, middle: Vector3, veil: number, scale: number?, hand: string? }

local pieces: { Piece } = {
	{ name = "Blade", mesh = 104162245919000, middle = Vector3.new(-0.1851, 3.23, -0.0001), veil = 0 },
	{ name = "Hilt", mesh = 75363002685828, middle = Vector3.new(0.1148, -0.6046, -0.0029), veil = 0 },
	{ name = "Shoulder", mesh = 118757977921410, middle = Vector3.new(0.6568, 0.57, 0.0001), veil = 0, hand = "none" },
	{ name = "Slash1", mesh = 124712610190017, middle = Vector3.new(0.8284, 0.0100, 0.4569), veil = 0, hand = "none" },
	{ name = "Slash2", mesh = 119143363721673, middle = Vector3.new(0.5496, 0.0217, 0.7481), veil = 0, hand = "none" },
	{ name = "Slash3", mesh = 80898448994010, middle = Vector3.new(0.2100, 0.0310, 0.8592), veil = 0, hand = "none" },
	{ name = "Slash4", mesh = 101297478907199, middle = Vector3.new(-0.2099, 0.0335, 0.8176), veil = 0, hand = "none" },
	{ name = "Slash5", mesh = 122111703947253, middle = Vector3.new(-0.5280, 0.0331, 0.7074), veil = 0, hand = "none" },
	{ name = "Slash6", mesh = 78327795923861, middle = Vector3.new(-0.7803, 0.0239, 0.4569), veil = 0, hand = "none" },
	{ name = "Shard1", mesh = 105060735056485, middle = Vector3.new(0.8181, 0.0074, 0.4796), veil = 0, hand = "none" },
	{ name = "Shard2", mesh = 100242181829202, middle = Vector3.new(0.5567, 0.0176, 0.7239), veil = 0, hand = "none" },
	{ name = "Shard3", mesh = 130261609013837, middle = Vector3.new(0.1956, 0.0275, 0.8618), veil = 0, hand = "none" },
	{ name = "Shard4", mesh = 111286490322925, middle = Vector3.new(-0.1863, 0.0332, 0.8314), veil = 0, hand = "none" },
	{ name = "Shard5", mesh = 82213895726504, middle = Vector3.new(-0.5384, 0.0302, 0.7074), veil = 0, hand = "none" },
	{ name = "Shard6", mesh = 82316757868249, middle = Vector3.new(-0.8021, 0.0185, 0.4655), veil = 0, hand = "none" },
	{ name = "Line", mesh = 86544849674725, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Scar", mesh = 113091494716969, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Spark", mesh = 129883412549664, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Flare", mesh = 82198163004895, middle = Vector3.new(0, 0, 0), veil = 0, hand = "none" },
	{ name = "Echo", mesh = 133195298412433, middle = Vector3.new(0.12, 2.41, 0), veil = 0, hand = "none" },
	{ name = "Stone1", mesh = 112543602165718, middle = Vector3.new(0.0166, 0.1083, -0.054), veil = 0, hand = "none" },
	{
		name = "Stone2",
		mesh = 117332964070641,
		middle = Vector3.new(0.0302, -0.0561, -0.0288),
		veil = 0,
		hand = "none",
	},
	{ name = "Stone3", mesh = 87468837950680, middle = Vector3.new(-0.0912, -0.0479, 0.0497), veil = 0, hand = "none" },
}

return pieces
