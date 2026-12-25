--!strict
-- The uploaded pieces of Heaven's Harp (art/heavensharp): the bow in the left hand, the plectrum on the right one, and the
-- shapes of its sound, which belong to no hand.
type Piece = {
	name: string,
	mesh: number,
	middle: Vector3,
	veil: number,
	scale: number?,
	hand: string?,
	color: Color3?,
	material: Enum.Material?,
}

local BOW = 1.18 -- the drawing is 5.3 studs tall
local GLOW = Color3.fromRGB(63, 224, 240)
local PALE = Color3.fromRGB(176, 246, 250)
local FRAME = Color3.fromRGB(255, 240, 226) -- ivory and rose gold, as on the bow
local ROSE = Color3.fromRGB(226, 160, 132)
local NEON = Enum.Material.Neon

local pieces: { Piece } = {
	{
		name = "Body",
		mesh = 89013884947856,
		middle = Vector3.new(-0.101, -0.032, 0),
		veil = 0,
		scale = BOW,
		hand = "left",
	},
	{
		name = "WingR",
		mesh = 104553179838592,
		middle = Vector3.new(0.412, 1.471, -0.447),
		veil = 0,
		scale = BOW,
		hand = "left",
	},
	{
		name = "WingL",
		mesh = 106891942775704,
		middle = Vector3.new(0.412, 1.471, 0.447),
		veil = 0,
		scale = BOW,
		hand = "left",
	},
	{
		name = "GlassTop",
		mesh = 108505745012826,
		middle = Vector3.new(-0.183, 2.095, 0),
		veil = 0,
		scale = BOW,
		hand = "left",
	},
	{
		name = "GlassLow",
		mesh = 91368543323897,
		middle = Vector3.new(0.464, -2.08, 0),
		veil = 0,
		scale = BOW,
		hand = "left",
	},
	{
		name = "Eye",
		mesh = 100227580640074,
		middle = Vector3.new(-0.33, 1.076, 0),
		veil = 0,
		scale = BOW,
		hand = "left",
		color = GLOW,
		material = NEON,
	},
	{
		name = "Plectrum",
		mesh = 107006354015083,
		middle = Vector3.new(0, 0.19, -0.58),
		veil = 0,
		hand = "right",
		color = GLOW,
		material = NEON,
	},
	{ name = "Post", mesh = 89668230402130, middle = Vector3.new(0.143, 0.34, 0), veil = 0, hand = "none" },
	{ name = "Wall", mesh = 125787290958559, middle = Vector3.new(0, 0.5, -0.021), veil = 0, hand = "none" },
	{ name = "Surf", mesh = 140719832439871, middle = Vector3.new(0, 0.497, -0.24), veil = 0, hand = "none" },
	{
		name = "Chords",
		mesh = 111679473814529,
		middle = Vector3.new(-0.013, 0.559, -0.039),
		veil = 0,
		hand = "none",
		color = PALE,
		material = NEON,
	},
	{
		name = "Fork",
		mesh = 127814423662842,
		middle = Vector3.new(0, 0, -0.06),
		veil = 0,
		hand = "none",
		color = PALE,
		material = NEON,
	},
	{
		name = "Belly",
		mesh = 117913690192901,
		middle = Vector3.new(0.023, 0.042, 0),
		veil = 0,
		hand = "none",
		color = GLOW,
		material = NEON,
	},
}
for _, new in
	{
		{ name = "Arc", mesh = 121930247572090, middle = Vector3.new(0, 0.191, 0) },
		{ name = "Yoke", mesh = 95383149416032, middle = Vector3.new(0, 0.04, 0), color = FRAME },
		{ name = "Hoop", mesh = 74696881978812, middle = Vector3.new(0, 0.163, 0), color = FRAME },
		{ name = "HoopTrim", mesh = 93192126641061, middle = Vector3.new(0, 0.111, 0), color = ROSE },
		{ name = "SurfStrings", mesh = 137287518324491, middle = Vector3.new(-0.008, 0.508, -0.263) },
		{ name = "Strand1", mesh = 103552180914639, middle = Vector3.new(0, 0.536, 0) },
		{ name = "Strand2", mesh = 138033112358722, middle = Vector3.new(0, 0.519, 0) },
		{ name = "Strand3", mesh = 77274179037906, middle = Vector3.new(0, 0.536, 0) },
		{ name = "Strand4", mesh = 86868930511933, middle = Vector3.new(0, 0.522, 0) },
	}
do
	table.insert(pieces, {
		name = new.name,
		mesh = new.mesh,
		middle = new.middle,
		veil = 0,
		hand = "none",
		color = new.color or GLOW,
		material = if new.color then nil else NEON,
	})
end

return pieces
