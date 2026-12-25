--!strict
-- Grey model of Riverbend, the beastfolk fishing village (docs/spec/PHASE1.md): stilt houses under overturned-boat
-- roofs, plank walks, jetties, pulled-up boats, drying nets, hide tents and one tall mast, so the outline alone reads at
-- 300 studs. Parts only, for the review gate. Run MapBuilder("Riverbend"); it rebuilds Workspace.Map.Riverbend.Grey and
-- touches nothing else. The land is dry: the boats and jetties face south, towards Mirror Tarn.
return function(Kit: any): string
	local W = Kit.shared("WorldLayout")
	local centre: Vector2 = W.POI.villageRiverbend
	local folder = Kit.folder(Kit.area("Riverbend", "jackon-jn"), "Grey")
	Kit.clear(folder)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	-- The terrain point at an offset from the village centre (x east, z south).
	local function ground(x: number, z: number): Vector3
		local wx, wz = centre.X + x, centre.Y + z
		local hit = workspace:Raycast(Vector3.new(wx, 600, wz), Vector3.new(0, -900, 0), params)
		return Vector3.new(wx, if hit then hit.Position.Y else 0, wz)
	end

	local count = 0
	local function paint(part: BasePart, color: Color3): BasePart
		part.Material = Enum.Material.SmoothPlastic
		part.MaterialVariant = ""
		part.Color = color
		count += 1
		return part
	end
	local DARK, WOOD = Color3.fromRGB(92, 88, 84), Color3.fromRGB(128, 122, 114)
	local TAR, HIDE = Color3.fromRGB(110, 110, 112), Color3.fromRGB(168, 164, 156)
	local TEAL = Color3.fromRGB(52, 140, 132) -- the one colour: doors, sails and banners

	local function box(size: Vector3, cf: CFrame, color: Color3, collide: boolean?): BasePart
		return paint(Kit.part(folder, "Piece", size, cf, "HStone", collide), color)
	end
	local function column(at: Vector3, height: number, width: number, color: Color3, collide: boolean?): BasePart
		return paint(Kit.column(folder, "Piece", at, height, width, "HStone", collide), color)
	end
	local function beam(a: Vector3, b: Vector3, thick: number, color: Color3, collide: boolean?)
		box(Vector3.new(thick, thick, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, collide)
	end
	-- A walkable plank from a to b; both points are on its top face.
	local function plank(a: Vector3, b: Vector3, width: number)
		box(Vector3.new(width, 0.6, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.3, 0), WOOD)
	end
	-- A boat hull, keel up: three shrinking layers, each pointed at both ends. `cf` is the middle of the gunwale, the
	-- keel runs along its Z. Turned over (roll pi) it is a boat on the beach.
	local function hull(cf: CFrame, length: number, width: number, height: number)
		local t = height / 3
		for i, scale in { 1, 0.8, 0.5 } do
			local w, mid, tip = width * scale, length * (0.56 - i * 0.04), length * (0.24 - i * 0.02)
			local y = (i - 0.5) * t
			box(Vector3.new(w, t, mid), cf * CFrame.new(0, y, 0), TAR)
			for _, yaw in { 0, math.pi } do
				for _, s in { -1, 1 } do
					local half = cf * CFrame.Angles(0, yaw, 0) * CFrame.new(s * w / 4, y, -(mid + tip) / 2)
					local size = Vector3.new(t, w / 2, tip)
					local at = half * CFrame.Angles(0, 0, -s * math.pi / 2)
					paint(Kit.wedge(folder, "Piece", size, at, "HStone"), TAR)
				end
			end
		end
		box(Vector3.new(0.8, 0.8, length * 0.8), cf * CFrame.new(0, height + 0.2, 0), DARK)
	end

	-- door spot x, z (Villages homes), heading out from it (deg), deck height, deck depth, width, roof turned sideways (1)
	local HOUSES = {
		{ -72, -20, 245, 5, 18, 16, 0 },
		{ -48, 30, 150, 6, 16, 14, 1 },
		{ -6, 48, 100, 4, 21, 18, 0 },
		{ 44, 38, 58, 5.5, 15, 13, 0 },
		{ 76, -6, 6, 4.5, 19, 17, 1 },
		{ 56, -54, 318, 7, 17, 15, 0 },
	}
	for i, h in HOUSES do
		local foot = ground(h[1], h[2])
		local a, up, depth, width = math.rad(h[3]), h[4], h[5], h[6]
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local run = up * 1.8 -- about 29 degrees
		-- local frame at the door spot, at deck height: -Z runs out from the ramp foot
		local frame = CFrame.lookAt(foot, foot + out) + Vector3.yAxis * up
		plank(foot, frame * Vector3.new(0, 0, -run), 5)
		box(Vector3.new(width, 1, depth), frame * CFrame.new(0, -0.5, -run - depth / 2), WOOD)
		for _, x in { -width / 2 + 1, width / 2 - 1 } do
			for _, d in { 1, depth / 2, depth - 1 } do
				local top = frame * Vector3.new(x, -1, -run - d)
				column(Vector3.new(top.X, foot.Y - 1, top.Z), top.Y - foot.Y + 1, 1.2, DARK)
			end
		end
		local wall, long, short = 7 + i % 3, depth - 6, width - 4
		local mid = -run - 5 - long / 2 -- a porch 5 deep in front of the door
		box(Vector3.new(short, wall, long), frame * CFrame.new(0, wall / 2, mid), WOOD)
		box(Vector3.new(3.6, 6, 0.4), frame * CFrame.new((i % 3 - 1) * 1.5, 3, -run - 4.8), TEAL, false)
		local sideways = h[7] == 1
		local roof = frame * CFrame.new(0, wall, mid) * CFrame.Angles(0, if sideways then math.pi / 2 else 0, 0)
		local ridge, beamWidth = if sideways then short else long, if sideways then long else short
		hull(roof, ridge + 8, beamWidth + 3.5, 4 + i % 2)
	end

	-- Stalls: the keeper stands on the spot, the counter is towards the meeting place, a boat awning hangs behind.
	for i, s in { { -20, -38 }, { 16, -40 }, { 34, -14 } } do
		local at = ground(s[1], s[2])
		local cf = CFrame.lookAt(at, ground(0, -18) * Vector3.new(1, 0, 1) + Vector3.yAxis * at.Y)
		box(Vector3.new(7 + i, 3, 2), cf * CFrame.new(0, 1.5, -4), WOOD)
		for _, x in { -4.5, 4.5 } do
			box(Vector3.new(0.8, 9 + i, 0.8), cf * CFrame.new(x, (9 + i) / 2, 3), DARK)
		end
		hull(cf * CFrame.new(0, 9 + i, 1) * CFrame.Angles(0, math.pi / 2, 0), 11 + i, 6, 2.4)
	end

	-- Plank walk along the south bank, with three jetties running out towards the water.
	local walk = { { -74, 68 }, { -36, 88 }, { 8, 92 }, { 42, 90 }, { 74, 68 } }
	for i = 1, #walk - 1 do
		plank(
			ground(walk[i][1], walk[i][2]) + Vector3.yAxis * 0.3,
			ground(walk[i + 1][1], walk[i + 1][2]) + Vector3.yAxis * 0.3,
			6
		)
	end
	for _, j in { { -36, 88, 34 }, { 8, 92, 46 }, { 42, 90, 24 } } do
		local from = ground(j[1], j[2]) + Vector3.yAxis * 0.3
		local start = from + Vector3.new(0, 2.5, 6)
		plank(from, start, 7)
		plank(start, start + Vector3.new(0, 0, j[3]), 7)
		for d = 0, j[3], 8 do
			for _, x in { -3.8, 3.8 } do
				column(Vector3.new(start.X + x, from.Y - 2, start.Z + d), 6 + d % 3, 1.1, DARK)
			end
		end
	end

	-- Boats pulled up: x, z, heading (deg), length
	for _, b in
		{ { -68, 100, 20, 17 }, { -16, 116, -35, 13 }, { 26, 112, 12, 20 }, { 66, 96, -55, 15 }, { -108, 74, 70, 12 } }
	do
		local at = ground(b[1], b[2]) + Vector3.yAxis * 2.4
		hull(
			CFrame.new(at) * CFrame.Angles(0, math.rad(b[3]), 0) * CFrame.Angles(0, 0, math.pi + 0.15),
			b[4],
			b[4] * 0.36,
			2.4
		)
	end

	-- Drying nets: x, z, heading (deg), width
	for _, n in
		{ { -94, 54, 25, 12 }, { -32, 75, -10, 9 }, { 32, 75, 15, 11 }, { 94, 52, -30, 14 }, { -44, -62, 40, 10 } }
	do
		local cf = CFrame.new(ground(n[1], n[2])) * CFrame.Angles(0, math.rad(n[3]), 0)
		local half = n[4] / 2
		for _, x in { -half, half } do
			beam(cf * Vector3.new(x, -1, 0), cf * Vector3.new(x * 0.9, 11, 0), 0.8, DARK)
		end
		beam(cf * Vector3.new(-half - 1, 10, 0), cf * Vector3.new(half + 1, 10, 0), 0.6, DARK)
		for x = -half + 1.5, half - 1.5, 2 do
			beam(cf * Vector3.new(x, 10, 0), cf * Vector3.new(x, 2 + x % 3, 1.5), 0.2, HIDE, false)
		end
		for y = 4, 8, 2 do
			beam(
				cf * Vector3.new(-half, y, (10 - y) * 0.18),
				cf * Vector3.new(half, y, (10 - y) * 0.18),
				0.2,
				HIDE,
				false
			)
		end
	end

	-- Round hide tents with their poles sticking out of the top: x, z, width
	for i, tent in { { -102, -66, 15 }, { 2, -80, 12 }, { 108, -46, 17 } } do
		local at = ground(tent[1], tent[2])
		local width = tent[3]
		for k = 0, 4 do
			column(at + Vector3.yAxis * (k * width * 0.16), width * 0.16, width * (1 - k * 0.18), HIDE)
		end
		for k = 0, 2 do
			local a = math.rad(k * 120 + i * 40)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			beam(
				at + out * 2 + Vector3.yAxis * width * 0.6,
				at - out * 2.5 + Vector3.yAxis * width * 1.15,
				0.5,
				DARK,
				false
			)
		end
	end

	-- The landmark: a ship's mast with two teal sails, rope stays and a small boat lashed to its head.
	local base = ground(-34, 16)
	local function high(x: number, y: number): Vector3
		return base + Vector3.new(x, y, 0)
	end
	column(high(0, -2), 98, 3.5, DARK)
	for _, sail in { { 76, 34, 24 }, { 46, 26, 16 } } do -- yard height, yard length, drop
		beam(high(-sail[2] / 2, sail[1]), high(sail[2] / 2, sail[1]), 1.4, DARK, false)
		box(
			Vector3.new(sail[2] - 5, sail[3], 0.6),
			CFrame.new(high(0, sail[1] - sail[3] / 2) + Vector3.zAxis * 2.2),
			TEAL,
			false
		)
	end
	for _, s in { -1, 1 } do
		beam(high(0, 92), base + Vector3.new(s * 14, 0, -16), 0.3, DARK, false)
	end
	hull(CFrame.new(high(0, 96)) * CFrame.Angles(0, math.rad(90), math.pi), 22, 6, 3)

	-- Two banner poles where the road from the southern seal circle comes in from the west; the road itself stays open.
	for _, z in { -36, -2 } do
		local at = ground(-122, z)
		column(at, 20, 1.2, DARK)
		box(Vector3.new(0.4, 9, 4), CFrame.new(at + Vector3.new(0, 14, if z < -20 then -2.6 else 2.6)), TEAL, false)
	end

	return `{count} parts, mast to y {math.round(base.Y + 99)}`
end
