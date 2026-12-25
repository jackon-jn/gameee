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
	{ name = "Slash1", mesh = 134984223261575, middle = Vector3.new(0.821, 0.0106, 0.412), veil = 0, hand = "none" },
	{ name = "Slash2", mesh = 126478050213526, middle = Vector3.new(0.5515, 0.0223, 0.7386), veil = 0, hand = "none" },
	{ name = "Slash3", mesh = 129411588621841, middle = Vector3.new(0.2208, 0.0313, 0.8551), veil = 0, hand = "none" },
	{ name = "Slash4", mesh = 83457589058874, middle = Vector3.new(-0.1461, 0.0334, 0.8134), veil = 0, hand = "none" },
	{ name = "Slash5", mesh = 90781453657951, middle = Vector3.new(-0.5218, 0.0326, 0.7107), veil = 0, hand = "none" },
	{ name = "Slash6", mesh = 139684939299230, middle = Vector3.new(-0.8077, 0.0219, 0.4594), veil = 0, hand = "none" },
	{ name = "Shard1", mesh = 96721356805662, middle = Vector3.new(0.821, 0.0106, 0.412), veil = 0, hand = "none" },
	{ name = "Shard2", mesh = 126637539954640, middle = Vector3.new(0.5515, 0.0223, 0.7386), veil = 0, hand = "none" },
	{ name = "Shard3", mesh = 115631951124893, middle = Vector3.new(0.2208, 0.0313, 0.8551), veil = 0, hand = "none" },
	{ name = "Shard4", mesh = 114710391791891, middle = Vector3.new(-0.1461, 0.0334, 0.8134), veil = 0, hand = "none" },
	{ name = "Shard5", mesh = 77577524467889, middle = Vector3.new(-0.5218, 0.0326, 0.7107), veil = 0, hand = "none" },
	{ name = "Shard6", mesh = 137105757229543, middle = Vector3.new(-0.8077, 0.0219, 0.4594), veil = 0, hand = "none" },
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
