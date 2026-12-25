--!strict
-- The uploaded pieces of Constellation (art/constellation/build.py): their middles are measured from the hand, the shaft
-- runs along +Y. The bull is not in this list: it has bones and is loaded by Bull.
type Piece = { name: string, mesh: number, middle: Vector3, veil: number, hand: string? }

local pieces: { Piece } = {
	{ name = "Spear", mesh = 130931324601994, middle = Vector3.new(-0.0168, 0.965, 0), veil = 0 },
	{ name = "HornR", mesh = 122719008088248, middle = Vector3.new(0.74, 3.8575, 0), veil = 0 },
	{ name = "HornL", mesh = 92470997085871, middle = Vector3.new(-0.7822, 3.928, 0), veil = 0 },
	{ name = "Core", mesh = 113189551398356, middle = Vector3.new(0, 3, 0), veil = 0 },
}

return pieces
