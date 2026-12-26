--!strict
-- Something worth a stop on every long empty stretch of road (docs/spec/WORLD.md, Road stops): MB("RoadStops").
-- Ten stops in Workspace.Map.RoadStops, each with its own outline, and never two of a kind next to each other on a road:
-- a landmark seen from far, an encounter (a tag of a system that exists) or a view the stop frames.
-- Rebuilds its own folder and touches nothing else. Run it after the terrain, plateau and reground steps and before
-- WorldZones, WorldGrass, WorldHearth and TriCut. It prints parts, triangles and lights per stop.
local rgb, V3 = Color3.fromRGB, Vector3.new
local OWNER = "jackon-jn"
local SHAPE_TRIANGLES: { [string]: number } = { Block = 12, Wedge = 8, Cylinder = 96 }
-- Counted in the kits' Blender sources: no script can read the triangles of a mesh.
local KIT_TRIANGLES: { [string]: number } = {
	Bench_A = 528,
	Bush_A = 990,
	Crates_A = 928,
	DeadTree_A = 1974,
	FernBush = 55,
	HayBale_A = 376,
	Pine_A = 1032,
	Reeds_A = 436,
	Stump_A = 716,
	WildflowerPatch = 207,
}
local ROCK_TRIANGLES, MOSS_TRIANGLES = 364, 192 -- the two meshes of Boulder_D
local FAR_SIZE, SMALL_SIZE = 10, 4 -- longest side: from FAR_SIZE a piece is always there, under SMALL_SIZE it is detail
local FIRELIGHT = rgb(255, 170, 90)
local NO_TAGS: { [string]: { [string]: any } } = {}

type Row = {
	name: string,
	tone: string,
	shape: string, -- Block, Wedge, Cylinder, Rock, Moss or the name of a kit model
	size: Vector3,
	cf: CFrame,
	kit: string?,
	flame: number?,
	light: number?,
	tags: { [string]: { [string]: any } }?,
	ghost: boolean?, -- an invisible post for a tag
	home: string?, -- a model of its own inside the stop (the bell, which swings)
}
type Sheet = { at: CFrame, rows: { Row }, ground: (number, number) -> number }
type Stop = {
	name: string,
	x: number,
	z: number,
	fx: number, -- the front (-Z of its sheet) looks at this point
	fz: number,
	tones: { [string]: Color3 },
	draw: (Sheet) -> (),
}

-- Sheet helpers. x runs right, z away from the front, y up from the stop's ground. A standing piece is placed by the
-- middle of its foot and turns, tilts (top away from the front) and leans (top to -x) about it, in degrees.
local function angles(turn: number?, tilt: number?, lean: number?): CFrame
	return CFrame.Angles(0, math.rad(turn or 0), 0) * CFrame.Angles(math.rad(tilt or 0), 0, math.rad(lean or 0))
end

local function sub(s: Sheet, x: number, y: number, z: number, turn: number?, tilt: number?, lean: number?): Sheet
	return { at = s.at * CFrame.new(x, y, z) * angles(turn, tilt, lean), rows = s.rows, ground = s.ground }
end

-- A sheet that stands upright on the terrain at x, z.
local function stand(s: Sheet, x: number, z: number, turn: number?): Sheet
	local p = s.at * V3(x, 0, z)
	local level = CFrame.new(p.X, s.ground(p.X, p.Z), p.Z) * s.at.Rotation
	return { at = level * angles(turn), rows = s.rows, ground = s.ground }
end

local function add(s: Sheet, name: string, tone: string, shape: string, size: Vector3, cf: CFrame): Row
	local row: Row = { name = name, tone = tone, shape = shape, size = size, cf = s.at * cf }
	table.insert(s.rows, row)
	return row
end

local function standing(shape: string)
	return function(
		s: Sheet,
		name: string,
		tone: string,
		at: Vector3,
		size: Vector3,
		turn: number?,
		tilt: number?,
		lean: number?
	): Row
		return add(s, name, tone, shape, size, CFrame.new(at) * angles(turn, tilt, lean) * CFrame.new(0, size.Y / 2, 0))
	end
end
local box, wedge = standing("Block"), standing("Wedge")
local rock, moss = standing("Rock"), standing("Moss")

-- An upright cylinder: `size` is diameter, height.
local function drum(
	s: Sheet,
	name: string,
	tone: string,
	at: Vector3,
	d: number,
	h: number,
	tilt: number?,
	lean: number?
)
	local cf = CFrame.new(at) * angles(0, tilt, lean) * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	return add(s, name, tone, "Cylinder", V3(h, d, d), cf)
end

-- A bar from a to b, w wide and h thick; round makes it a pole of diameter w.
local function bar(s: Sheet, name: string, tone: string, a: Vector3, b: Vector3, w: number, h: number?): Row
	return add(s, name, tone, "Block", V3(w, h or w, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b))
end

local function pole(s: Sheet, name: string, tone: string, a: Vector3, b: Vector3, d: number): Row
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
	return add(s, name, tone, "Cylinder", V3((b - a).Magnitude, d, d), cf)
end

-- A limb of bars through `points`, each { width, depth } in `sizes`: two browns by turns, joints overlapping.
local function limb(s: Sheet, name: string, points: { Vector3 }, sizes: { { number } })
	for i, size in sizes do
		local a, b = points[i], points[i + 1]
		bar(s, name, if i % 2 == 0 then "body" else "bark", a, b + (b - a).Unit * size[2] / 5, size[1], size[2])
	end
end

-- A flat triangle of two wedges. Its outer face goes through a, b, c; the thickness grows towards `inside`.
local function tri(
	s: Sheet,
	name: string,
	tone: string,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	thick: number,
	inside: Vector3
)
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab >= ac and ab >= bc then -- the longest side becomes b-c, so its foot lies between them
		a, c = c, a
	elseif ac >= ab and ac >= bc then
		a, b = b, a
	end
	local right = (c - a):Cross(b - a).Unit
	local shift = right * (if right:Dot(inside - a) > 0 then thick / 2 else -thick / 2)
	local up = (c - b):Cross(right).Unit
	local back = (c - b).Unit
	local height = math.abs((b - a):Dot(up))
	add(
		s,
		name,
		tone,
		"Wedge",
		V3(thick, height, math.abs((b - a):Dot(back))),
		CFrame.fromMatrix((a + b) / 2 + shift, right, up, back)
	)
	add(
		s,
		name,
		tone,
		"Wedge",
		V3(thick, height, math.abs((c - a):Dot(back))),
		CFrame.fromMatrix((a + c) / 2 + shift, -right, up, -back)
	)
end

-- A kit model on the terrain at x, z (or at height y of the sheet), `height` studs tall.
local function prop(
	s: Sheet,
	kit: string,
	model: string,
	x: number,
	z: number,
	height: number,
	turn: number,
	y: number?
)
	local home = if y then sub(s, x, y, z, turn) else stand(s, x, z, turn)
	add(home, model, "", model, V3(0, height, 0), CFrame.identity).kit = kit
end

-- Stones round embers, with the cooking tag. The fire itself is Hearth's.
local function cookingFire(s: Sheet)
	for k = 0, 5 do
		local ring = sub(s, 0, 0, 0, k * 60 + (k % 3) * 7)
		box(
			ring,
			"RingStone",
			if k % 2 == 0 then "dark" else "body",
			V3(0, -0.3, -2.4),
			V3(2.1, 1.1 + k % 3 * 0.25, 1.2)
		)
	end
	bar(s, "FireLog", "bark", V3(-1.6, 0.4, 0.5), V3(1.6, 0.6, -0.5), 0.7)
	bar(s, "FireLog", "bark", V3(-0.5, 0.6, -1.5), V3(0.6, 0.8, 1.5), 0.7)
	local ember = box(s, "Embers", "ember", V3(0, 0.05, 0), V3(1.8, 0.3, 1.8))
	ember.flame, ember.light, ember.tags = 4, 24, { CookingFire = {} }
end

-- A lantern hanging at `at`: an iron cap and one small flame colour. The only light of a stop without a fire.
local function lantern(s: Sheet, at: Vector3, range: number)
	box(s, "LanternCap", "iron", at, V3(1.5, 0.5, 1.5), 45)
	box(s, "LanternGlass", "ember", at - V3(0, 1.4, 0), V3(1, 1.4, 1)).light = range
end

local function photoSpot(s: Sheet, label: string)
	local pad = box(s, "PhotoSpot", "cap", V3(0, -0.2, 0), V3(5, 0.5, 4.4), 12)
	pad.tags = { PhotoSpot = { Label = label } }
end

-- Road 2, landmark: a stone guardian of forty studs kneels on one knee, both hands on its sword and its head bowed over
-- them. Half of the crossguard lies in the grass, and somebody still sweeps the step and lights the lamp.
local function kneelingGuardian(s: Sheet)
	box(s, "BedRock", "dark", V3(0, -5, 1), V3(35, 7, 46), 4, 0, 2)
	box(s, "BedStep", "body", V3(-1, 1.4, -4), V3(24, 2.6, 32), -3)

	-- the left knee is up and well out in front, with open air under the thigh; the right one is on the step
	box(s, "Boot", "body", V3(-9.6, 4, -15.4), V3(6.8, 2.8, 8.8), 6)
	bar(s, "Shin", "cap", V3(-9.6, 4, -13), V3(-10, 15, -15.4), 5.8)
	rock(s, "Knee", "fresh", V3(-10, 12.8, -16), V3(8.2, 6.8, 8), 20)
	bar(s, "Thigh", "cap", V3(-10, 15.8, -14.6), V3(-7.4, 12.6, 6), 6.8)
	bar(s, "KneelingThigh", "dark", V3(5.8, 6, -5), V3(4, 16, 4.6), 7.6, 7)
	rock(s, "Knee", "cap", V3(5.8, 3, -5.6), V3(8.8, 6.4, 8.6), 60)
	box(s, "Tabard", "cap", V3(0.4, 4, -6.4), V3(5.6, 14.6, 1.4), 0, 14)

	-- wide shoulders, a narrow waist, the back bent over the sword
	local chest = sub(s, 0, 16.4, 4.6, 0, -17)
	local waistL, waistR, armL, armR = V3(-5.4, 0, -4.6), V3(5.4, 0, -4.6), V3(-9.4, 14.6, -4.6), V3(9.4, 14.6, -4.6)
	tri(chest, "Chest", "body", waistL, waistR, armR, 9, V3(0, 7, 5))
	tri(chest, "Chest", "body", waistL, armR, armL, 9, V3(0, 7, 5))
	rock(chest, "Shoulder", "cap", V3(-10, 9, 0), V3(9.6, 8, 11), 15, 0, 14)
	rock(chest, "Shoulder", "cap", V3(10, 9, 0), V3(9.6, 8, 11), 160, 0, 14)
	moss(chest, "ShoulderMoss", "moss", V3(-10.4, 15.8, 1), V3(7.6, 2, 8), 20, 0, 14)
	for k = -1, 1, 2 do
		bar(s, "UpperArm", "body", V3(k * 10.8, 28.6, -1), V3(k * 11.6, 21, -8), 5.4)
		bar(s, "Forearm", "cap", V3(k * 12, 20.8, -7), V3(k * 1.4, 23.4 + k, -16.4), 4.8, 4.2)
	end
	box(s, "Hands", "body", V3(0, 21.2, -16.6), V3(5.4, 3, 4.6), 14)
	box(s, "Hands", "cap", V3(0, 24, -16.6), V3(5, 2.6, 4.8), -16)

	box(s, "Blade", "cap", V3(0, 1, -16.6), V3(4.8, 17.4, 1.3))
	box(s, "BladeRidge", "dark", V3(0, 1, -16.6), V3(1.3, 17.4, 2.2))
	box(s, "Crossguard", "dark", V3(-2.4, 18, -16.6), V3(10.6, 2.4, 2.8), 0, 0, -3)

	-- the hood hangs over the hands and leaves the face in the dark
	local head = sub(s, 0, 28.4, -3.8, 0, -36)
	rock(head, "Hood", "cap", V3(0, 0, 1), V3(11.4, 10, 12), 90)
	box(head, "HoodBrow", "body", V3(0, 6.4, -5), V3(8.4, 2, 3), 0, 16)
	box(head, "Face", "shade", V3(0, 0.8, -4.6), V3(6, 6, 1.4))
	local cowl, throat = V3(0, 34.5, 3), V3(0, 25, -9.4)
	tri(s, "Cowl", "body", cowl, V3(-13, 29.4, 0), throat, 2, V3(0, 20, 6))
	tri(s, "Cowl", "body", cowl, V3(13, 29.4, 0), throat, 2, V3(0, 20, 6))

	-- the cloak runs from both shoulders down the back and out over the grass
	local heart = V3(0, 14, -2)
	local left, right, nape = V3(-13, 28.4, 0), V3(13, 28.4, 0), V3(0, 34, 4)
	local hem =
		{ V3(-14.4, 15, 3.4), V3(-18, 1.2, 11), V3(-7, 0.4, 26), V3(9, 1, 23), V3(18, 1.4, 9), V3(14.4, 3.6, -3) }
	tri(s, "Cloak", "dark", left, hem[1], hem[2], 1.6, heart)
	tri(s, "Cloak", "body", left, hem[2], hem[3], 1.6, heart)
	tri(s, "Cloak", "cap", left, hem[3], nape, 1.6, heart)
	tri(s, "Cloak", "dark", nape, hem[3], hem[4], 1.6, heart)
	tri(s, "Cloak", "cap", nape, hem[4], right, 1.6, heart)
	tri(s, "Cloak", "body", right, hem[4], hem[5], 1.6, heart)
	tri(s, "Cloak", "dark", right, hem[5], hem[6], 1.6, heart)

	local fallen = stand(s, 13, -23, 34)
	box(fallen, "FallenCrossguard", "dark", V3(0, -0.8, 0), V3(6.4, 2.4, 2.8), 0, 12, -16)
	bar(s, "Broom", "wood", V3(8.8, 4, -14.6), V3(7.6, 11, -8.6), 0.45)
	box(s, "BroomHead", "straw", V3(8.8, 3.8, -14.8), V3(2.2, 1.7, 0.9), 0, 38)
	drum(s, "Bowl", "clay", V3(4.6, 4, -18.4), 2.4, 1)
	local lamp = box(s, "VotiveLamp", "ember", V3(-4.4, 4, -18.6), V3(1, 1.5, 1), 20)
	lamp.light = 18
	box(s, "VotiveLid", "iron", V3(-4.4, 5.5, -18.6), V3(1.5, 0.5, 1.5), 20)
	prop(s, "FoliageKit", "WildflowerPatch", 9, -25, 3, 15)
	prop(s, "FoliageKit", "WildflowerPatch", -13, -24, 2.4, 130)
end

-- Road 2, framed view: two leaning rocks hold a third between them, and the World Tree stands in the gap. Someone sat
-- here long enough to forget a cloak.
local function treeWindow(s: Sheet)
	rock(s, "LeaningFin", "body", V3(19, -5, 0), V3(18, 48, 17), 20, 0, 9)
	rock(s, "ShortFin", "dark", V3(-18, -4, 1), V3(15, 37, 16), -35, 0, -10)
	rock(s, "Capstone", "cap", V3(1, 35, 0.5), V3(45, 10, 15), 4, 0, 15)
	moss(s, "CapMoss", "moss", V3(-1, 42.6, 0.5), V3(30, 3.4, 11), 4, 0, 15)
	rock(s, "FootRock", "cap", V3(30, -3, -6), V3(16, 12, 13), 70, 0, -6)
	rock(s, "FootRock", "body", V3(-29, -3, 5), V3(12, 8, 11), 140, 0, 8)
	moss(s, "FootMoss", "moss", V3(29.6, 6.6, -6), V3(12, 2.6, 9), 70, 0, -6)
	rock(stand(s, -20, -12), "FallenChip", "cap", V3(0, -1, 0), V3(6, 4.4, 5), 25)
	prop(s, "GameeeKit", "Pine_A", 8, 1, 17, 40, 43.4)
	prop(s, "FoliageKit", "FernBush", -10, -10, 4.4, 60)
	prop(s, "FoliageKit", "FernBush", 19, -12, 3.4, 200)

	local seat = stand(s, 9, -17, 194)
	prop(seat, "GameeeKit", "Bench_A", 0, 0, 5, 0)
	box(seat, "ForgottenCloak", "cloth", V3(-1.6, 2.5, -0.4), V3(3, 0.4, 2.6), 6)
	box(seat, "ForgottenCloak", "cloth", V3(-1.7, 2.4, 1.2), V3(2.8, 3, 0.4), 6, -8)
	bar(seat, "WalkingStaff", "wood", V3(4.4, -1.4, -0.9), V3(3.4, 7.6, 1), 0.4)
	photoSpot(stand(s, 0, -28), "The World Tree")
end

-- Road 2, encounter: pilgrims on the way to the Tree have tied their wagon's cloth to a mast. The fire is free to use.
local function pilgrimCamp(s: Sheet)
	local w = stand(s, 13, 5, 12)
	box(w, "WagonBed", "wood", V3(0, 4, 0), V3(8.4, 1.6, 17))
	box(w, "WagonSide", "body", V3(-4.4, 5, 0), V3(0.9, 2.6, 17.6), 0, 0, 8)
	box(w, "WagonSide", "body", V3(4.4, 5, 0), V3(0.9, 2.6, 17.6), 0, 0, -8)
	for k, at in { V3(-5.4, 3.2, 6), V3(5.4, 3.2, 6), V3(-5.4, 2.6, -6), V3(5.4, 2.6, -6) } do
		local d = if k < 3 then 7 else 5.8
		pole(w, "WheelRim", "bark", at - V3(0.5, 0, 0), at + V3(0.5, 0, 0), d)
		pole(w, "WheelFace", "body", at - V3(0.7, 0, 0), at + V3(0.7, 0, 0), d - 1.6)
	end
	-- the bow top: five panels over the bed, with a broader madder band round the middle
	for _, bow in { { 1, 17, "cloth" }, { 1.06, 5, "madder" } } :: { { any } } do
		local grow, long, tone = bow[1], bow[2], bow[3]
		local ring =
			{ V3(-4.7, 7, 0), V3(-5.2, 11, 0), V3(-2.6, 14.6, 0), V3(2.6, 14.6, 0), V3(5.2, 11, 0), V3(4.7, 7, 0) }
		for i = 1, 5 do
			local a, b = ring[i] * grow, ring[i + 1] * grow
			local cf = CFrame.lookAt((a + b) / 2, b, Vector3.zAxis)
			add(w, "WagonTop", tone, "Block", V3(0.5, long, (b - a).Magnitude + 0.3), cf)
		end
	end
	box(w, "WagonDark", "shade", V3(0, 6, -8), V3(9, 7.4, 0.5))

	local mast = V3(-13, 24, 1)
	pole(s, "Mast", "wood", V3(-12, -2, 1), V3(-13.2, 28, 1), 1.3)
	add(s, "Pennant", "madder", "Wedge", V3(0.3, 3, 9), CFrame.new(-17.8, 26, 1) * angles(90, 0, 0))
	local eaveA, eaveB = V3(7.6, 14.4, -4), V3(8.8, 14.4, 12)
	local pegA, pegB = V3(-20.4, 6.6, -11), V3(-19.8, 6.2, 12)
	local under = V3(0, 0, 0)
	tri(s, "Canopy", "cloth", mast, eaveA, eaveB, 0.35, under)
	tri(s, "Canopy", "madder", mast, eaveA, V3(-9, 9, -17), 0.35, under)
	tri(s, "Canopy", "cloth", mast, V3(-9, 9, -17), pegA, 0.35, under)
	tri(s, "Canopy", "cloth", mast, pegB, eaveB, 0.35, under)
	pole(s, "TentPole", "wood", V3(-20.4, -2, -11), pegA + V3(0, 0.8, 0), 0.8)
	pole(s, "TentPole", "wood", V3(-9, -2, -17), V3(-9, 9.8, -17), 0.8)
	pole(s, "TentPole", "wood", V3(-19.8, -2, 12), pegB + V3(0, 0.8, 0), 0.8)

	local hearth = stand(s, -9, -3)
	cookingFire(hearth)
	bar(hearth, "PotLeg", "iron", V3(-3, -0.4, 0), V3(0, 6.4, 0), 0.35)
	bar(hearth, "PotLeg", "iron", V3(3, -0.4, 0.6), V3(0, 6.4, 0), 0.35)
	drum(hearth, "Pot", "iron", V3(0, 2.8, 0), 2.6, 1.9)
	pole(hearth, "LogSeat", "bark", V3(-8, 0.9, -3), V3(-7, 0.9, 4), 2.2)
	pole(hearth, "LogSeat", "bark", V3(-3, 0.8, 8), V3(4, 0.8, 7), 2)
	pole(stand(s, -2, 3, 24), "Bedroll", "madder", V3(0, 0.6, -2), V3(0, 0.6, 2), 1.6)
	prop(s, "GameeeKit", "Crates_A", 3, 12, 5.4, 70)
	-- wet boots, set to dry
	box(stand(s, -5.4, -6.2, -20), "Boot", "shade", V3(0, -0.4, 0), V3(0.8, 2.3, 0.9))
	box(stand(s, -4.2, -5.6, 14), "Boot", "shade", V3(0, -0.4, 0), V3(0.8, 2.3, 0.9))
end

-- Road 6, encounter: a fish peddler with a broken wheel sells by the ditch until it is mended.
local function fishCart(s: Sheet)
	local c = stand(s, 8, 2, 62)
	local bed = sub(c, 0, 0, 0, 0, 0, 11)
	box(bed, "CartBed", "wood", V3(0, 3.4, 0), V3(8.4, 1.2, 14))
	box(bed, "CartSide", "teal", V3(-4.3, 4.2, 0), V3(0.8, 2.8, 14.4), 0, 0, 10)
	box(bed, "CartSide", "teal", V3(4.3, 4.2, 0), V3(0.8, 2.8, 14.4), 0, 0, -10)
	box(bed, "CartTail", "body", V3(0, 4.2, 7), V3(8.6, 2.6, 0.8))
	pole(bed, "Axle", "bark", V3(-6, 3, 0), V3(6, 3, 0), 0.9)
	pole(bed, "WheelRim", "bark", V3(5, 3, 0), V3(6, 3, 0), 7)
	pole(bed, "WheelFace", "body", V3(4.8, 3, 0), V3(6.2, 3, 0), 5.2)
	bar(bed, "Shaft", "wood", V3(-2.8, 3.6, -7), V3(-2.2, -0.4, -16), 0.7)
	bar(bed, "Shaft", "wood", V3(2.8, 3.6, -7), V3(2.6, 0.4, -16.4), 0.7)
	local broken = stand(s, 15, -9, 25)
	drum(broken, "BrokenRim", "bark", V3(0, 0, 0), 7, 1, 9)
	drum(broken, "BrokenFace", "body", V3(0, -0.1, 0), 5.2, 1.3, 9)
	bar(stand(s, 20, -7, 40), "LooseSpoke", "body", V3(-2, 0.1, 0), V3(2, 0.1, 0), 0.6)
	prop(s, "GameeeKit", "Crates_A", 16, 8, 5.6, 200)

	-- the stall he put up beside it: a striped cloth from the cart to two poles
	local stall = stand(s, -5, -1, -6)
	box(stall, "Counter", "wood", V3(0, 0, -4), V3(11, 3, 3))
	box(stall, "CounterTop", "body", V3(0, 3, -4), V3(12, 0.7, 4.2))
	for k = 0, 4 do
		local tone = if k % 2 == 0 then "cloth" else "teal"
		box(stall, "Awning", tone, V3(-5.4 + k * 2.7, 10.6, 0), V3(2.7, 0.4, 13), 0, -9)
	end
	pole(stall, "AwningPole", "bark", V3(-6.4, -1.5, -6), V3(-6.4, 9.9, -6), 0.8)
	pole(stall, "AwningPole", "bark", V3(6.4, -1.5, -6), V3(6.4, 9.9, -6), 0.8)
	pole(stall, "AwningPole", "bark", V3(-6.4, -1.5, 5.6), V3(-6.4, 11.7, 5.6), 0.8)
	pole(stall, "AwningPole", "bark", V3(6.4, -1.5, 5.6), V3(6.4, 11.7, 5.6), 0.8)
	for k = 0, 2 do
		local fish = sub(stall, -4 + k * 2.9, 3.7, -4, 70 + k * 23)
		wedge(fish, "Catch", if k == 1 then "scale" else "teal", V3(0, 0, 0), V3(1, 0.8, 2.6))
	end
	local keeper = box(stall, "FishmongerPost", "wood", V3(0, 0, 0), V3(1, 6, 1))
	keeper.ghost, keeper.tags = true, { FishMerchant = {} }

	-- the sign: a painted fish as long as a boat, hung across the road so that both ways of it read the fish
	local sign = stand(s, -15, -9, -74)
	pole(sign, "SignPole", "bark", V3(0, -3, 0), V3(0.6, 26, 0), 1.5)
	bar(sign, "SignArm", "bark", V3(-1.4, 24.4, 0), V3(15.4, 25.2, 0), 0.9)
	bar(sign, "SignRope", "bark", V3(7.4, 24.8, 0), V3(7.4, 21.4, 0), 0.3)
	bar(sign, "SignRope", "bark", V3(13.4, 25, 0), V3(13.4, 21, 0), 0.3)
	local fish = sub(sign, 10.4, 18.6, 0, 0, 0, 5)
	box(fish, "SignFishBody", "teal", V3(0, -2.4, 0), V3(6, 4.8, 1.3))
	tri(fish, "SignFishHead", "scale", V3(3, 2.4, -0.6), V3(3, -2.4, -0.6), V3(7.4, -0.3, -0.6), 1.2, V3(3, 0, 5))
	tri(fish, "SignFishBack", "teal", V3(-3, 2.4, -0.6), V3(-3, -2.4, -0.6), V3(-6.6, 0, -0.6), 1.2, V3(0, 0, 5))
	tri(fish, "SignFishTail", "scale", V3(-5.6, 0, -0.5), V3(-9.6, 3.2, -0.5), V3(-8.6, -3, -0.5), 1, V3(0, 0, 5))
	box(fish, "SignFishBelly", "scale", V3(0, -2.6, 0), V3(6, 1.4, 1.5))
	box(fish, "SignFishEye", "shade", V3(3.9, 0.2, 0), V3(0.9, 0.9, 1.7), 0, 0, 45)
	lantern(stall, V3(0, 9.6, -5), 20)
end

-- Road 6, landmark: an oak that lightning opened from the crown to the root. Somebody has moved in.
local function hollowOak(s: Sheet)
	local heights = { 19, 23, 17, 20, 16, 24, 18 } -- clockwise from the door, which is the open eighth side
	for k, h in heights do
		local side = sub(s, 0, 0, 0, -k * 45)
		box(side, "TrunkSide", if k % 2 == 0 then "bark" else "body", V3(0, -3, -8.6), V3(7.6, h, 3.4), 0, 5, k % 3 - 1)
	end
	for k, root in { { -34, 13 }, { 36, 11 }, { 95, 14 }, { 148, 10 }, { 212, 13 }, { 262, 12 } } do
		local flare = sub(s, 0, 0, 0, root[1])
		wedge(
			flare,
			"Root",
			if k % 2 == 0 then "body" else "bark",
			V3(0, -2, -13),
			V3(4.4 - k % 2, root[2] - 2, 9),
			0,
			0,
			k * 2 - 7
		)
	end
	box(s, "DoorBeam", "wood", V3(0, 10.4, -9), V3(10.4, 1.8, 3), 0, 0, 3)
	bar(s, "DoorPost", "wood", V3(-4.4, -1, -9.6), V3(-4.2, 11, -9), 1.2)
	bar(s, "DoorPost", "wood", V3(4.4, -1, -9.6), V3(4.2, 11, -9), 1.2)
	box(s, "DoorCurtain", "madder", V3(-3, 1.6, -9), V3(2.4, 9, 0.4), 14)

	-- the tall half is dead and burnt inside, the other still carries leaves
	bar(s, "SplitTrunk", "body", V3(-4.6, 9, 1), V3(-7, 19, 1.4), 9, 8)
	bar(s, "Char", "shade", V3(-0.8, 10, 1), V3(-3, 18, 1.4), 6.6, 1.6)
	prop(s, "GameeeKit", "DeadTree_A", -6.6, 1.4, 41, 20, 12)
	bar(s, "SplitTrunk", "bark", V3(5.4, 8, -1), V3(8.4, 16.6, -2), 8.4, 7.4)
	bar(s, "Char", "shade", V3(1.8, 9, -1), V3(4.8, 16, -2), 5.8, 1.6)
	prop(s, "GameeeKit", "DeadTree_A", 8, -1.8, 27, 195, 10)
	prop(s, "GameeeKit", "Bush_A", 14, -3, 12, 30, 28)
	prop(s, "GameeeKit", "Bush_A", 6, 3, 10, 200, 31)
	prop(s, "GameeeKit", "Bush_A", 16, 4, 8, 110, 25)

	box(s, "PatchedRoof", "wood", V3(0.4, 14.6, -1), V3(10, 0.9, 13), 0, -14, 4)
	pole(s, "Stovepipe", "iron", V3(7, 8.6, 3), V3(12.4, 9.4, 4.6), 1.5)
	pole(s, "Stovepipe", "iron", V3(12, 8.8, 4.5), V3(12, 18, 4.5), 1.5)
	drum(s, "StovepipeHat", "iron", V3(12, 17.9, 4.5), 2.8, 0.6)
	lantern(s, V3(4.6, 10.2, -10.8), 22)

	local yard = stand(s, 21, -8, 0)
	pole(yard, "WashPole", "wood", V3(0, -2, 0), V3(0.4, 10, 0), 0.7)
	bar(s, "WashLine", "straw", V3(8.4, 10.4, -6), V3(21.2, 9.8, -8), 0.2)
	box(s, "Washing", "cloth", V3(11.4, 5.7, -6.5), V3(3.2, 4.6, 0.25), 8)
	box(s, "Washing", "madder", V3(15.2, 6.7, -7.1), V3(2.4, 3.4, 0.25), 11)
	box(s, "Washing", "cloth", V3(18.4, 6, -7.6), V3(2, 4, 0.25), 6)
	prop(s, "GameeeKit", "Stump_A", -17, -10, 3.4, 60)
	local axe = stand(s, -16.6, -10, 30)
	bar(axe, "AxeHelve", "wood", V3(0, 3.6, 0), V3(-2.4, 6.4, 0), 0.4)
	box(axe, "AxeHead", "iron", V3(-0.2, 2.8, 0), V3(1.6, 1.3, 0.5), 0, 0, 40)
	box(s, "Bed", "wood", V3(1.4, 0, 3.6), V3(8, 1.4, 4))
	box(s, "BedCover", "madder", V3(0.4, 1.4, 3.6), V3(6, 0.6, 4.2))
end

-- Road 7, framed view: two carved pines cross over the road, and the mother tree of Pinehollow stands under them.
local function pineGate(s: Sheet)
	local west, east = stand(s, -23, 0), stand(s, 23, 0)
	local function trunk(foot: Sheet, k: number, height: number, z: number)
		local a, b = V3(0, -3, z), V3(-31 * k, height, z)
		local function along(t: number): Vector3
			return a:Lerp(b, t)
		end
		pole(foot, "GateTrunk", "bark", a, along(0.62), 5)
		pole(foot, "GateTrunk", "body", along(0.6), b, 3.9)
		for i, t in { 0.2, 0.36, 0.9 } do
			local tone = if (i + k) % 2 == 0 then "madder" else "cloth"
			pole(foot, "PaintedBand", tone, along(t), along(t + 0.035 + i * 0.006), if i == 3 then 4.5 else 5.7)
		end
		add(foot, "TrunkTip", "cap", "Wedge", V3(3, 3.4, 5), CFrame.lookAt(b, b + (b - a)) * CFrame.new(0, 0, -2))
		for i = 1, 2 do
			local side = sub(foot, (i * 5 - 7.5) * k, -2.4, i * 4 - 4 + z, i * 70)
			rock(
				side,
				"FootStone",
				if i == 1 then "stone" else "stoneCap",
				V3(0, 0, 0),
				V3(8 - i, 6.4 - i, 7),
				0,
				0,
				i * 6 - 9
			)
		end
	end
	trunk(west, -1, 50, -1.6)
	trunk(east, 1, 46, 2.4)
	local knot = V3(0, 34.8, 0.4)
	for k = -1, 1 do
		box(s, "Lashing", "straw", knot + V3(k * 1.7, -2.8, 0), V3(1.2, 5.6, 8.4), 0, 0, k * 24)
	end
	bar(s, "TieBeam", "wood", V3(-14, 18.4, 0.4), V3(14.4, 17.6, 0.4), 1.8, 2.2)
	-- the antlers of something very large
	for _, k in { -1, 1 } do
		local base = knot + V3(k, 0.4, -3.4)
		bar(s, "Antler", "cloth", base, base + V3(k * 6, 3, -1.4), 1.3)
		bar(s, "Antler", "cloth", base + V3(k * 5.6, 2.8, -1.3), base + V3(k * 10, 10, -1), 1.1)
		bar(s, "AntlerTine", "cloth", base + V3(k * 4, 2, -1), base + V3(k * 5, 7.4, -2.4), 0.8)
		bar(s, "AntlerTine", "cloth", base + V3(k * 7.6, 6, -1.2), base + V3(k * 6.8, 11.6, -1.6), 0.7)
	end
	for i, x in { -8.6, -5, 0.6, 4.4, 8.2 } do
		local drop = 2 + (i * 7) % 4 * 0.7
		bar(s, "CharmCord", "straw", V3(x, 17.4, 0.4), V3(x, 17.4 - drop, 0.4), 0.2)
		box(s, "Charm", if i % 2 == 0 then "madder" else "cloth", V3(x, 14.4 - drop, 0.4), V3(1.3, 3.2, 0.25), i * 23)
	end
	-- a shelf somebody fills
	local shelf = stand(s, 18, -9, -12)
	pole(shelf, "ShelfPost", "bark", V3(0, -2, 0), V3(0, 4.6, 0), 1.2)
	box(shelf, "Shelf", "wood", V3(0, 4.4, 0), V3(4.6, 0.6, 3.2))
	box(shelf, "ShelfRoof", "madder", V3(-1.3, 8.3, 0), V3(3.6, 0.5, 4.4), 0, 0, 34)
	box(shelf, "ShelfRoof", "madder", V3(1.3, 8.3, 0), V3(3.6, 0.5, 4.4), 0, 0, -34)
	box(shelf, "ShelfBack", "wood", V3(0, 5, 1.3), V3(3.6, 3.8, 0.4))
	drum(shelf, "OfferingBowl", "stoneCap", V3(-1.2, 5, -0.4), 1.4, 0.7)
	box(shelf, "ShelfLamp", "ember", V3(1, 5, -0.2), V3(0.8, 1.2, 0.8), 15).light = 18
end

-- Road 7, landmark: the bell for people lost in the fog. The stool, the blanket and the marks on the post belong to
-- whoever rings it; anybody may.
local function fogBell(s: Sheet)
	local spine = { V3(-2, -3, 0), V3(-4.4, 13, 0), V3(-4.6, 26, 0), V3(-1.4, 35, 0), V3(5, 39.4, 0), V3(12.4, 39, 0) }
	limb(s, "BellPost", spine, { { 4, 4.6 }, { 3.5, 4.1 }, { 3, 3.6 }, { 2.4, 3 }, { 1.9, 2.5 } })
	bar(s, "Brace", "bark", V3(-4.4, 24, 0), V3(5.4, 38, 0), 1.6)
	bar(s, "Stay", "bark", V3(-15, -2, 5), V3(-4.4, 21, 0.4), 1.7)
	bar(s, "Stay", "bark", V3(-13, -2, -8), V3(-4.4, 17, -0.4), 1.7)
	box(s, "BellRoof", "madder", V3(9, 38.9, -2.4), V3(12, 0.9, 6.4), 0, -32)
	box(s, "BellRoof", "madder", V3(9, 38.9, 2.4), V3(12, 0.9, 6.4), 0, 32)

	-- all one model, because it swings when it is rung; the grip is its handle, so the prompt is in reach
	local bell = #s.rows + 1
	drum(s, "BellYoke", "iron", V3(9, 36, 0), 1.6, 2.4)
	drum(s, "BellCrown", "bronzeCap", V3(9, 33.8, 0), 5, 2.4)
	drum(s, "BellWaist", "bronze", V3(9, 28.6, 0), 7.4, 5.4)
	drum(s, "BellBand", "bronzeCap", V3(9, 30.4, 0), 7.9, 0.9)
	drum(s, "BellLip", "bronze", V3(9, 26.8, 0), 9.6, 2)
	bar(s, "BellRope", "straw", V3(9, 28, 0), V3(9, 5, 0), 0.4)
	local grip = box(s, "BellGrip", "cloth", V3(9, 3.4, 0), V3(0.9, 2.6, 0.9))
	grip.tags = { BigBell = {} }
	for i = bell, #s.rows do
		s.rows[i].home = "Bell"
	end

	for k, at in { V3(-6.4, 0, -4), V3(2.4, 0, 4.4), V3(-7, 0, 5), V3(2, 0, -5) } do
		local foot = stand(s, at.X, at.Z, k * 80)
		rock(
			foot,
			"FootStone",
			if k % 2 == 0 then "stoneCap" else "stone",
			V3(0, -2, 0),
			V3(7.4 - k, 6 - k * 0.6, 6),
			0,
			0,
			k * 4 - 9
		)
	end
	for _, x in { -0.9, 0.9 } do
		bar(s, "LadderRail", "wood", V3(x - 3.4, -1, -9), V3(x - 4.6, 23, -2.4), 0.5)
	end
	for i = 0, 4 do
		local p = V3(-3.4, 2, -8.2):Lerp(V3(-4.5, 21, -2.9), i / 4)
		bar(s, "LadderRung", "wood", p - V3(1.1, 0, 0), p + V3(1.1, 0, 0), 0.4)
	end
	for i = 0, 3 do
		box(
			s,
			"TallyMark",
			"cloth",
			V3(-5.2 + i * 0.6, 7 + i % 2 * 0.2, -2.1 + i * 0.01),
			V3(0.25, 1.5, 0.3),
			0,
			0,
			if i == 3 then 50 else 0
		)
	end
	local seat = stand(s, 13, -4, -30)
	box(seat, "Stool", "wood", V3(0, 1.9, 0), V3(2.6, 0.5, 2.2))
	box(seat, "StoolLeg", "bark", V3(-0.9, -0.4, 0), V3(0.5, 2.4, 1.8))
	box(seat, "StoolLeg", "bark", V3(0.9, -0.4, 0), V3(0.5, 2.4, 1.8))
	box(seat, "FoldedBlanket", "madder", V3(0, 2.4, 0), V3(2.2, 0.7, 1.8), 12)
	bar(s, "LanternArm", "iron", V3(-4.4, 12, -1.6), V3(-1, 12.6, -4.6), 0.4)
	lantern(s, V3(-1, 11.8, -4.6), 24)
end

-- Road 10, encounter: the shepherds' round house on the edge of the Noctis lands. A fire to cook on and the town's
-- news on a board, because the next house is a long way off.
local function roundhouse(s: Sheet)
	local h = stand(s, 6, 5, 8)
	for k = 1, 5 do
		local side = sub(h, 0, 0, 0, k * 60)
		box(
			side,
			"WallStone",
			if k % 2 == 0 then "dark" else "body",
			V3(0, -3, -9.4),
			V3(11.6, 7.4 + k % 3 * 0.5, 2.6),
			0,
			3
		)
		box(side, "WallPlaster", "plaster", V3(0, 4, -8.8), V3(11, 9, 1.6))
	end
	box(h, "DoorPost", "wood", V3(-4.7, -1, -9.2), V3(1.4, 12.4, 2), 0, 0, -2)
	box(h, "DoorPost", "wood", V3(4.7, -1, -9.2), V3(1.4, 12.4, 2), 0, 0, 2)
	box(h, "DoorBeam", "wood", V3(0, 10.4, -9.4), V3(12, 1.8, 2.4), 0, 0, -2)
	local apex, middle = V3(0.6, 30, 0), V3(0, 10, 0)
	for k = 0, 5 do
		local a = (h.at:Inverse() * sub(h, 0, 0, 0, k * 60 + 30).at) * V3(0, 9.6, -14)
		local b = (h.at:Inverse() * sub(h, 0, 0, 0, k * 60 + 90).at) * V3(0, 9.6, -14)
		tri(h, "Thatch", if k % 2 == 0 then "straw" else "strawDark", a, b, apex, 1.6, middle)
		bar(h, "ThatchEdge", "strawDark", a - V3(0, 0.6, 0), b - V3(0, 0.6, 0), 1.8, 1.4)
	end
	drum(h, "ThatchKnot", "bark", V3(0.6, 27.4, 0), 3.4, 1.2, 4)
	box(h, "ThatchTuft", "straw", V3(0.6, 28.4, 0), V3(2, 4.4, 2), 30, 8)

	for k, fold in { { -13, 9, 78, 13, 4.4 }, { -20, 17, 20, 14, 3.6 }, { -8, 21, -6, 11, 4 }, { -25, 9, 95, 9, 3 } } do
		local wall = stand(s, fold[1], fold[2], fold[3])
		rock(wall, "FoldWall", if k % 2 == 0 then "body" else "dark", V3(0, -2, 0), V3(fold[4], fold[5] + 2, 3.6))
		if k < 3 then
			rock(wall, "FoldCap", "cap", V3(k - 2, fold[5] - 1.6, 0), V3(fold[4] * 0.6, 2.6, 3), 6)
		end
	end
	prop(s, "GameeeKit", "HayBale_A", -17, 12, 3.6, 25)
	bar(h, "ShepherdsCrook", "wood", V3(-7.4, -1, -12.4), V3(-6.6, 9.4, -10.4), 0.45)
	bar(h, "ShepherdsCrook", "wood", V3(-6.7, 9.2, -10.4), V3(-8, 10.2, -10.6), 0.45)
	cookingFire(stand(s, -9, -9))
	local seat = stand(s, -15.4, -9, 80)
	pole(seat, "LogSeat", "bark", V3(-3.4, 0.9, 0), V3(3.4, 0.9, 0), 2.2)

	local news = stand(s, 17, -14, -20)
	box(news, "BoardPost", "wood", V3(-3.6, -2, 0), V3(1, 11.4, 1), 0, 0, 1)
	box(news, "BoardPost", "wood", V3(3.6, -2, 0), V3(1, 11, 1), 0, 0, -2)
	box(news, "BoardRoof", "strawDark", V3(0, 8.8, -0.2), V3(9.6, 0.8, 3.2), 0, -8, -2)
	local board = box(news, "NewsBoard", "body", V3(0, 3.4, 0), V3(6.6, 4.6, 0.5))
	board.tags = { Readable = { Page = "Bulletin" } }
	for i = 0, 2 do
		box(news, "Note", "plaster", V3(-2 + i * 2, 4 + i % 2 * 0.7, -0.3), V3(1.5, 2, 0.15), 0, 0, i * 7 - 6)
	end
end

-- Road 10, landmark: a river barge on dry grass, high above a lake that left it. Somebody still lights the prow.
local function strandedBarge(s: Sheet)
	local b = sub(s, 0, 0.6, 2, 14, 13, -3) -- along x, prow to +x, rolled away from the road
	box(b, "HullFloor", "dark", V3(-2, 0, 0), V3(36, 1.6, 9))
	box(b, "HullSide", "body", V3(-2, 0.6, 4.6), V3(36, 9, 1.3), 0, 18)
	box(b, "HullRail", "cap", V3(-2, 8.8, 7.5), V3(37, 1.6, 2), 0, 18)
	box(b, "HullLow", "dark", V3(-2, 0.4, -4.6), V3(36, 3.6, 1.4), 0, -18)
	box(b, "HullSide", "body", V3(-13, 3.6, -5.6), V3(14, 6, 1.3), 0, -18)
	box(b, "HullSide", "body", V3(11.6, 3.6, -5.6), V3(8.8, 6, 1.3), 0, -18)
	box(b, "HullRail", "cap", V3(-13.6, 8.8, -7.5), V3(14, 1.6, 2), 0, -18, 1)
	box(b, "HullRail", "cap", V3(11.4, 8.8, -7.5), V3(10, 1.6, 2), 0, -18, -2)
	for k = 0, 2 do
		bar(b, "Rib", "dark", V3(-3.6 + k * 4, 0.8, -4), V3(-3.4 + k * 4.1, 8.6 - k * 1.3, -7.2), 1.1)
	end
	local prow, foot, heart = V3(29, 15, 0), V3(23, 0.4, 0), V3(12, 6, 0)
	for _, k in { -1, 1 } do
		tri(b, "HullBow", "body", V3(16, 9.8, 7.9 * k), V3(16, 0.6, 5 * k), prow, 1.3, heart)
		tri(b, "HullBow", "dark", V3(16, 0.6, 5 * k), foot, prow, 1.3, heart)
	end
	bar(b, "Stem", "cap", V3(21.6, -0.6, 0), V3(29.4, 16, 0), 1.8, 2.2)
	bar(b, "Stem", "cap", V3(29, 15, 0), V3(30.4, 23, 0), 1.6, 2)
	bar(b, "StemCurl", "cap", V3(30.6, 22.4, 0), V3(26.6, 25.4, 0), 1.5, 1.8)
	box(b, "Transom", "body", V3(-19.6, 0.6, 0), V3(1.4, 9.6, 13.6), 0, 0, 8)
	bar(b, "SternPost", "cap", V3(-19.6, 0, 0), V3(-24, 17, 0), 1.6, 2)
	box(b, "Rudder", "dark", V3(-23, -1, 0.4), V3(5, 11, 0.9), -18, 0, 12)
	box(b, "SternDeck", "wood", V3(-14, 7.4, 0), V3(11, 0.9, 13))

	bar(b, "Mast", "wood", V3(-3, 0, 0.6), V3(-4.4, 27, 0.6), 2)
	add(b, "MastSplinter", "fresh", "Wedge", V3(1.6, 4.4, 1.7), CFrame.new(-4.5, 28.6, 0.6) * angles(90, 0, 3))
	bar(b, "FallenYard", "wood", V3(-9, 27.5, 2.4), V3(8, 12, -9.4), 1.3)
	local deck = V3(0, 0, 30)
	local top, mid, low = V3(-7.3, 26, 1.2), V3(0.4, 19, -4.1), V3(5.4, 14.4, -7.6)
	local loose = V3(-9, 13, -2.6)
	tri(b, "TornSail", "cloth", top, mid, loose, 0.3, deck)
	tri(b, "TornSail", "clothDark", mid, low, V3(0.6, 9.4, -7.8), 0.3, deck)
	tri(b, "TornSail", "cloth", mid, loose, V3(-2.4, 12, -5.6), 0.3, deck)
	bar(b, "Stay", "straw", V3(-4.4, 26, 0.6), V3(28, 15.4, 0), 0.25)

	for _, x in { -1, 1 } do
		bar(s, "LadderRail", "wood", V3(-14 + x * 1.1, -1, -14), V3(-14.6 + x, 11.4, -6.6), 0.5)
	end
	for i = 0, 3 do
		local p = V3(-14, 1.6, -12.4):Lerp(V3(-14.5, 9.6, -7.7), i / 3)
		bar(s, "LadderRung", "wood", p - V3(1.2, 0, 0), p + V3(1.2, 0, 0), 0.45)
	end
	local anchor = stand(s, 25, -14, 40)
	bar(anchor, "AnchorShank", "iron", V3(0, 0.4, 5), V3(0, 1.6, -4), 1)
	bar(anchor, "AnchorStock", "bark", V3(-3.4, 1, 3.8), V3(3.4, 1, 3.8), 0.9)
	bar(anchor, "AnchorFluke", "iron", V3(0, 1.4, -4), V3(-4, 1.8, -1.4), 1)
	bar(anchor, "AnchorFluke", "iron", V3(0, 1.4, -4), V3(4, 0.6, -1.4), 1)
	lantern(b, V3(26.6, 24.6, 0), 24)
	prop(s, "GameeeKit", "Reeds_A", -8, -13, 7, 20)
	prop(s, "GameeeKit", "Reeds_A", 17, -9, 5.4, 140)
	prop(s, "GameeeKit", "Reeds_A", -27, 4, 6.2, 250)
	prop(b, "FoliageKit", "FernBush", 2, 1, 5, 40, 1.4)
	prop(b, "FoliageKit", "WildflowerPatch", 7, -1, 4, 100, 1.4)
end

-- Road 10, framed view: a boulder the frost split in two, with the road between the halves and the World Tree beyond.
-- One pale vein runs on from half to half, a pine grips the taller one, and whoever passes adds a stone to the pile.
local function splitStone(s: Sheet)
	-- the split face of a half, k = -1 left or 1 right: { height, z } round its edge, leaning a little off the road
	local function face(k: number, thick: number, edge: { { number } }, vein: { { number } })
		local function on(p: { number }, out: number): Vector3
			return V3(k * (14 + (p[1] + 4) * 0.08 - out), p[1], p[2])
		end
		for i = 2, #edge - 1 do
			tri(s, "SplitFace", "fresh", on(edge[1], 0), on(edge[i], 0), on(edge[i + 1], 0), thick, V3(k * 90, 0, 0))
		end
		for i = 1, #vein - 1 do
			bar(s, "PaleVein", "vein", on(vein[i], 0), on(vein[i + 1], 0), 0.7, 1.9 - i % 2 * 0.5)
		end
	end
	face(-1, 4, {
		{ -4, -13 },
		{ 8, -17 },
		{ 20, -14 },
		{ 27, -3 },
		{ 23, 9 },
		{ 11, 16 },
		{ -4, 13 },
	}, { { 9, -16.4 }, { 13, -5 }, { 11.6, 8 }, { 14, 13.6 } })
	rock(s, "SplitStone", "body", V3(-29, -8, 0), V3(28, 40, 46), 4)
	rock(s, "SplitStone", "dark", V3(-35, -8, -15), V3(24, 27, 26), 30)
	rock(s, "SplitStone", "dark", V3(-34, -8, 16), V3(23, 33, 24), -25)
	moss(s, "StoneMoss", "moss", V3(-30, 28.6, -2), V3(24, 5, 30), 20)
	prop(s, "GameeeKit", "Pine_A", -25, 1, 24, 70, 28)
	limb(s, "GrippingRoot", { V3(-22, 31.4, 1), V3(-17, 29.6, -2), V3(-15.6, 19, -6), V3(-14.8, 8, -5) }, {
		{ 2, 2 },
		{ 1.8, 1.8 },
		{ 1.2, 1.2 },
	})
	limb(s, "GrippingRoot", { V3(-19, 30.4, 3), V3(-15.9, 21, 8), V3(-15.2, 14.6, 7) }, { { 1.6, 1.6 }, { 1, 1 } })
	face(1, 4, {
		{ -4, -11 },
		{ 7, -15 },
		{ 16, -11 },
		{ 21, -1 },
		{ 14, 11 },
		{ -4, 12 },
	}, { { 9, -13.6 }, { 13, -5 }, { 11.6, 6 }, { 12.6, 10.6 } })
	rock(s, "SplitStone", "body", V3(28.4, -8, -1), V3(26, 30, 39), -6)
	rock(s, "SplitStone", "dark", V3(36, -8, 9), V3(22, 21, 24), 40)
	moss(s, "StoneMoss", "moss", V3(31, 18.6, -3), V3(20, 4, 22), 50)
	for i, at in { { -18, -31, 5 }, { -23, -34, 3 }, { 19, 26, 4 } } do
		wedge(stand(s, at[1], at[2], i * 65), "Shard", "fresh", V3(0, -1, 0), V3(at[3], at[3], at[3] * 1.7), 0, 8, 14)
	end
	prop(s, "FoliageKit", "FernBush", -17, 28, 4.6, 10)
	prop(s, "FoliageKit", "FernBush", 21, -25, 3.8, 90)

	local pile = stand(s, 15, -30)
	for i, d in { 6, 4.6, 3.4, 2.3, 1.4 } do
		local y = ({ -1, 1.4, 3.4, 4.9, 6 })[i]
		local tone = if i % 2 == 0 then "cap" else "body"
		rock(pile, "PassersPile", tone, V3(i % 2 * 0.5, y, 0), V3(d, d * 0.62, d * 0.9), i * 67)
	end
	photoSpot(stand(s, -15, -40), "Between the Halves")
end

local MEADOW = {
	dark = rgb(150, 124, 92),
	body = rgb(192, 164, 124),
	cap = rgb(222, 202, 164),
	fresh = rgb(236, 220, 190),
	shade = rgb(62, 50, 48),
	moss = rgb(118, 134, 74),
	clay = rgb(176, 104, 76),
	straw = rgb(200, 172, 112),
	wood = rgb(132, 98, 68),
	bark = rgb(94, 70, 52),
	iron = rgb(58, 56, 62),
	cloth = rgb(232, 220, 192),
	madder = rgb(166, 74, 58),
	ember = rgb(255, 176, 96),
}
local FOREST = {
	dark = rgb(96, 92, 84),
	body = rgb(150, 122, 92),
	bark = rgb(98, 78, 62),
	wood = rgb(126, 92, 62),
	shade = rgb(42, 36, 38),
	madder = rgb(158, 72, 58),
	cloth = rgb(226, 214, 188),
	teal = rgb(74, 122, 122),
	scale = rgb(214, 208, 184),
	straw = rgb(196, 170, 116),
	iron = rgb(56, 56, 62),
	ember = rgb(255, 176, 96),
}
local PINE = {
	bark = rgb(92, 72, 60),
	body = rgb(128, 98, 74),
	cap = rgb(186, 152, 114),
	wood = rgb(142, 110, 80),
	madder = rgb(150, 66, 56),
	cloth = rgb(222, 212, 190),
	straw = rgb(178, 152, 106),
	stone = rgb(112, 118, 120),
	stoneCap = rgb(150, 156, 154),
	bronze = rgb(84, 96, 84),
	bronzeCap = rgb(128, 134, 108),
	iron = rgb(54, 56, 64),
	ember = rgb(255, 176, 96),
}
local NOCTIS = {
	dark = rgb(82, 78, 92),
	body = rgb(122, 116, 130),
	cap = rgb(166, 160, 168),
	fresh = rgb(168, 160, 162),
	vein = rgb(212, 202, 184),
	moss = rgb(112, 124, 86),
	plaster = rgb(206, 196, 180),
	wood = rgb(116, 90, 74),
	bark = rgb(84, 66, 62),
	straw = rgb(188, 160, 108),
	strawDark = rgb(146, 120, 86),
	cloth = rgb(176, 172, 176),
	clothDark = rgb(118, 112, 134),
	iron = rgb(56, 56, 66),
	ember = rgb(255, 176, 96),
}
-- the stone of the green land that road 10 crosses here, not the violet stone of Noctis
local GREENSTONE = table.clone(NOCTIS)
GREENSTONE.dark, GREENSTONE.body, GREENSTONE.cap = rgb(104, 104, 92), rgb(134, 132, 116), rgb(168, 164, 146)
GREENSTONE.fresh, GREENSTONE.vein, GREENSTONE.moss = rgb(190, 182, 162), rgb(218, 208, 184), rgb(108, 128, 68)
local BARGE = table.clone(NOCTIS)
BARGE.dark, BARGE.body, BARGE.cap = rgb(74, 62, 66), rgb(112, 92, 86), rgb(158, 136, 118)

local STOPS: { Stop } = {
	{ name = "KneelingGuardian", x = 1347, z = 428, fx = 1395, fz = 420, tones = MEADOW, draw = kneelingGuardian },
	{ name = "TreeWindow", x = 1524, z = 896, fx = 1463, fz = 806, tones = MEADOW, draw = treeWindow },
	{ name = "PilgrimCamp", x = 1620, z = 1997, fx = 1670, fz = 1993, tones = MEADOW, draw = pilgrimCamp },
	{ name = "FishCart", x = -651, z = 932, fx = -695, fz = 943, tones = FOREST, draw = fishCart },
	{ name = "HollowOak", x = -520, z = 1374, fx = -578, fz = 1388, tones = FOREST, draw = hollowOak },
	{ name = "PineGate", x = -221, z = -1031, fx = -179, fz = -940, tones = PINE, draw = pineGate },
	{ name = "FogBell", x = -472, z = -1523, fx = -426, fz = -1540, tones = PINE, draw = fogBell },
	{ name = "Roundhouse", x = -2018, z = 881, fx = -2068, fz = 861, tones = NOCTIS, draw = roundhouse },
	{ name = "StrandedBarge", x = -2074, z = 1503, fx = -2126, fz = 1521, tones = BARGE, draw = strandedBarge },
	{ name = "SplitStone", x = -1541, z = 2017, fx = -1639, fz = 1999, tones = GREENSTONE, draw = splitStone },
}

return function(Kit: any): string
	local map = workspace:FindFirstChild("Map")
	local old = map and map:FindFirstChild("RoadStops")
	local owner = if old then old:GetAttribute("Owner") else OWNER
	assert(owner == OWNER, `RoadStops: Workspace.Map.RoadStops belongs to {owner}, not to {OWNER}: nothing changed`)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(V3(x, 1500, z), V3(0, -2000, 0), params)
		assert(hit, `RoadStops: no terrain at {x}, {z}`)
		return hit.Position.Y
	end
	local storage = game:GetService("ServerStorage") :: any
	local boulder = storage.GameeeKit.Boulder_D

	-- every sheet first: a failed assert leaves the stops that stand already as they are
	local sheets = {}
	for _, stop in STOPS do
		local y = ground(stop.x, stop.z)
		local s = { at = CFrame.lookAt(V3(stop.x, y, stop.z), V3(stop.fx, y, stop.fz)), rows = {}, ground = ground }
		stop.draw(s)
		for _, row in s.rows do
			assert(row.tone == "" or stop.tones[row.tone], `RoadStops: {stop.name} has no tone {row.tone}`)
			assert(not row.kit or storage[row.kit]:FindFirstChild(row.shape), `RoadStops: no {row.kit} {row.shape}`)
		end
		table.insert(sheets, s)
	end

	local area = Kit.area("RoadStops", OWNER)
	Kit.clear(area)
	local report = {}
	for i, stop in STOPS do
		local folder = Kit.folder(area, stop.name)
		-- the outline seen from beyond the streaming radius: the only thing of a stop that is always there
		local far = Kit.model(folder, "Far")
		far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local parts, triangles, lights = 0, 0, 0
		for _, row in sheets[i].rows do
			if row.kit then
				local model = storage[row.kit][row.shape]:Clone() :: Model
				model:ScaleTo(model:GetScale() * row.size.Y / model:GetExtentsSize().Y)
				local middle = model:GetBoundingBox().Position
				local foot = CFrame.new(middle - V3(0, row.size.Y / 2, 0))
				model:PivotTo(row.cf * foot:Inverse() * model:GetPivot())
				for _, d in model:GetDescendants() do
					if d:IsA("BasePart") then
						d.Anchored, d.CanTouch = true, false
						parts += 1
					end
				end
				model.Parent = folder
				triangles += KIT_TRIANGLES[row.shape]
				continue
			end
			local size = row.size
			local longest, thinnest = math.max(size.X, size.Y, size.Z), math.min(size.X, size.Y, size.Z)
			local home = if row.home then folder:FindFirstChild(row.home) or Kit.model(folder, row.home) else folder
			if longest >= FAR_SIZE and not row.home then
				home = far
			end
			local solid = longest >= 2.5 and thinnest >= 0.8 and not row.ghost and not row.flame
			local part: BasePart
			if row.shape == "Rock" or row.shape == "Moss" then
				part = boulder[row.shape]:Clone()
				part.Name, part.Size, part.CFrame = row.name, size, row.cf
				part.Anchored, part.CanCollide, part.CastShadow = true, solid, longest >= 4
				part.Parent = home
				triangles += if row.shape == "Rock" then ROCK_TRIANGLES else MOSS_TRIANGLES
			else
				local make = if row.shape == "Wedge" then Kit.wedge else Kit.part
				part = make(home, row.name, size, row.cf, "HPaper", solid)
				if row.shape == "Cylinder" then
					(part :: Part).Shape = Enum.PartType.Cylinder
				end
				triangles += SHAPE_TRIANGLES[row.shape]
			end
			parts += 1
			part.Color = stop.tones[row.tone]
			part.CanTouch = false
			if row.ghost then
				part.Transparency, part.CastShadow = 1, false
			end
			if row.flame then
				(require :: any)(script.Parent.Hearth).flame(part, row.flame)
			end
			if row.light then
				Kit.light(part, FIRELIGHT, row.light, 1.1)
				lights += 1
			end
			if row.home and row.tags then
				-- whole or not at all: the bell of a model without its part would be heard everywhere
				local model = home :: Model
				model.PrimaryPart = part :: BasePart
				model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			end
			for tag, attributes in row.tags or NO_TAGS do
				Kit.tag(if row.home then home else part, tag, attributes)
			end
			if longest < SMALL_SIZE and not (row.home or row.tags or row.light) then
				Kit.small(folder, part)
			end
		end
		table.insert(report, `{stop.name} {parts} parts, {triangles} triangles, {lights} lights`)
	end
	return `{#STOPS} stops: {table.concat(report, "; ")}`
end
