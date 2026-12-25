--!strict
-- The uploaded pieces of the Fate Cards (art/fatecards/make.sh): the book, the five cards, the great card, and what
-- breaks. Sizes in studs; a card stands upright, 1 by 1.7, its face ahead. Skins.model.json holds their looks.
-- `hand = "none"`: not part of the held weapon, attached by name when an effect wants it.
type Piece = { name: string, mesh: number, middle: Vector3, veil: number, scale: number?, hand: string? }

local pieces: { Piece } = {
	{ name = "Front", mesh = 131849542732675, middle = Vector3.new(-0.791, -0.0639, 0), veil = 0, hand = "left" },
	{ name = "Rear", mesh = 72202143889456, middle = Vector3.new(0.791, -0.0639, 0), veil = 0, hand = "left" },
	{ name = "Spine", mesh = 132481876972637, middle = Vector3.new(0, -0.08, 0), veil = 0, hand = "left" },
	{ name = "PagesLeft", mesh = 91110306565271, middle = Vector3.new(-0.58, 0.3298, 0), veil = 0, hand = "left" },
	{ name = "PagesRight", mesh = 127393684263103, middle = Vector3.new(0.58, 0.3298, 0), veil = 0, hand = "left" },
	{ name = "Ribbon", mesh = 113168397534459, middle = Vector3.new(0.0635, -0.4986, 0.156), veil = 0, hand = "left" },
	{ name = "Block", mesh = 75609132921509, middle = Vector3.new(0, 0.6, 0), veil = 0, hand = "none" },
	{ name = "Leaf", mesh = 121097440155419, middle = Vector3.new(0.5534, 0.1855, 0), veil = 0, hand = "none" },
	{ name = "Brow", mesh = 91405480282264, middle = Vector3.new(0, 0.035, -0.0356), veil = 0, hand = "none" },
	{ name = "Sun", mesh = 81545249612495, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Moon", mesh = 77148847873443, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Star", mesh = 100520151590179, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Tower", mesh = 92844427231073, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Wheel", mesh = 105927467226490, middle = Vector3.zero, veil = 0, hand = "none" },
	{ name = "Great", mesh = 99734826398077, middle = Vector3.new(0, 0, -0.0296), veil = 0, hand = "none" },
	{ name = "Eyeball", mesh = 76947300703707, middle = Vector3.new(0, 0.1, -0.0495), veil = 0, hand = "none" },
	{ name = "LidTop", mesh = 74755641571449, middle = Vector3.new(0, 0.1759, -0.0685), veil = 0, hand = "none" },
	{ name = "LidLow", mesh = 107937431468524, middle = Vector3.new(0, 0.0241, -0.0685), veil = 0, hand = "none" },
	{ name = "Shard1", mesh = 137344202946377, middle = Vector3.new(-0.2471, 0.5995, 0), veil = 0, hand = "none" },
	{ name = "Shard2", mesh = 82229915561058, middle = Vector3.new(0.2036, 0.6296, 0), veil = 0, hand = "none" },
	{ name = "Shard3", mesh = 119628565945061, middle = Vector3.new(-0.318, 0.1444, 0), veil = 0, hand = "none" },
	{ name = "Shard4", mesh = 132569602170889, middle = Vector3.new(0.017, 0.2129, 0), veil = 0, hand = "none" },
	{ name = "Shard5", mesh = 132853333922907, middle = Vector3.new(0.3339, 0.2416, 0), veil = 0, hand = "none" },
	{ name = "Shard6", mesh = 89037750407240, middle = Vector3.new(-0.2215, -0.2261, 0), veil = 0, hand = "none" },
	{ name = "Shard7", mesh = 127241992783585, middle = Vector3.new(0.2553, -0.2273, 0), veil = 0, hand = "none" },
	{ name = "Shard8", mesh = 114713764344608, middle = Vector3.new(-0.2754, -0.6012, 0), veil = 0, hand = "none" },
	{ name = "Shard9", mesh = 83293441968436, middle = Vector3.new(0.1861, -0.6063, 0), veil = 0, hand = "none" },
	{ name = "Chip1", mesh = 103160791401345, middle = Vector3.new(-0.1392, 0.5207, 0), veil = 0, hand = "none" },
	{ name = "Chip2", mesh = 100555740414541, middle = Vector3.new(0.216, 0.3498, 0), veil = 0, hand = "none" },
	{ name = "Chip3", mesh = 96016626600931, middle = Vector3.new(-0.1493, -0.2422, 0), veil = 0, hand = "none" },
	{ name = "Chip4", mesh = 107455360462848, middle = Vector3.new(0.0417, -0.4743, 0), veil = 0, hand = "none" },
}

return pieces
