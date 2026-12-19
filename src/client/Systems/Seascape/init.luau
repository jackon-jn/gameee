--!strict
-- Visual-only sea round the continent: ocean tiles with scrolling waves, far mountain silhouettes, low islands off the
-- south coast and the abyssal rift with its whirlpool and sunken ruins. All client-local, built once in start().
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local Seascape = {}

local HALF = WorldLayout.HALF
local SEA_Y = WorldLayout.SEA_Y
local TILE = 2048
local RINGS = 4
local TILE_NEAR = Color3.fromRGB(46, 96, 128) -- matched by eye to the terrain water beside it (seen from the beach)
local TILE_FAR = Color3.fromRGB(26, 56, 80)
local WAVE_RINGS = 2 -- only the near rings carry waves; farther tiles are hazed anyway
local WAVE_TILE = 80 -- studs per wave texture repeat
local WAVE_TEXTURE = "rbxasset://textures/water/normal_01.dds"
local WAVE_FALLBACK = "rbxasset://textures/noise.dds"
local UPDATE_STEP = 1 / 15

-- Far mountain masses: centre (x, z) and parts {kind, dx, y above sea, dz, w, h, d, yaw, tilt (radians)}.
-- Every centre sits 5,400-6,200 out on its main axis, inside the haze's ~2,000-stud reach from the coast.
local MASSES: { { x: number, z: number, parts: { { any } } } } = {
	{ -- north
		x = 0,
		z = -6000,
		parts = {
			{ "B", 0, 0, 0, 900, 420, 600, 0.2, 0.05 },
			{ "W", -300, 0, 120, 500, 560, 420, 1.0, 0 },
			{ "B", 260, 180, -80, 360, 300, 280, -0.4, 0.12 },
			{ "W", 80, 380, 0, 260, 300, 240, 2.4, 0.08 },
		},
	},
	{ -- north-east
		x = 5800,
		z = -3800,
		parts = {
			{ "B", 0, 0, 0, 700, 360, 800, 0.7, 0.04 },
			{ "W", 250, 0, -200, 480, 640, 400, 3.9, 0 },
			{ "B", -180, 160, 100, 320, 260, 300, 0.3, -0.1 },
			{ "W", 40, 330, 0, 260, 320, 260, 5.2, 0.06 },
		},
	},
	{ -- east, past the rift
		x = 6200,
		z = 3000,
		parts = {
			{ "B", 0, 0, 0, 800, 300, 700, 1.3, 0.03 },
			{ "W", -250, 0, 150, 500, 480, 460, 0.1, 0 },
			{ "B", 200, 140, -120, 380, 220, 300, 0.9, 0.1 },
		},
	},
	{ -- south
		x = -2600,
		z = 6000,
		parts = {
			{ "B", 0, 0, 0, 1000, 240, 500, 0.0, 0.03 },
			{ "W", 300, 0, 80, 460, 360, 420, 4.4, 0 },
			{ "B", -200, 120, 0, 420, 260, 300, 0.5, -0.08 },
			{ "W", -380, 0, 150, 340, 420, 300, 2.0, 0 },
			{ "B", 40, 220, 20, 240, 230, 200, 1.1, 0.07 },
		},
	},
	{ -- west
		x = -6000,
		z = 1700,
		parts = {
			{ "B", 0, 0, 0, 600, 520, 900, 0.1, 0.05 },
			{ "W", 100, 0, -350, 440, 700, 380, 3.0, 0 },
			{ "B", -50, 300, 100, 300, 360, 320, 0.6, 0.1 },
			{ "W", 0, 560, 100, 220, 140, 220, 1.7, 0.08 },
		},
	},
	{ -- north-west
		x = -5400,
		z = -4000,
		parts = {
			{ "B", 0, 0, 0, 800, 380, 700, 0.9, 0.04 },
			{ "W", -250, 0, 200, 520, 600, 420, 5.6, 0 },
			{ "B", 180, 170, -100, 340, 280, 300, 0.2, -0.09 },
			{ "W", 30, 360, 20, 280, 320, 240, 3.3, 0.05 },
		},
	},
}
local MASS_COLOUR = Color3.fromRGB(104, 112, 126) -- light enough that the haze, not the material, sets the tone
local MASS_STRETCH = 1.8 -- vertical stretch: the masses must clear the 300-470 coast ridge seen from inside

-- Low islands off the south coast: rocks {dx, dz, w, h, d, yaw} round a sand skirt {w, d}.
local ISLANDS = {
	{
		x = -1400,
		z = 4700,
		skirt = { 420, 340 },
		rocks = { { -60, 20, 70, 110, 60, 0.3 }, { 70, -30, 90, 70, 80, 1.1 }, { 20, 70, 50, 45, 55, 2.0 } },
	},
	{
		x = 1600,
		z = 4950,
		skirt = { 360, 400 },
		rocks = {
			{ 0, 0, 100, 120, 90, 0.7 },
			{ -80, 60, 60, 60, 60, 1.6 },
			{ 90, -50, 70, 85, 50, 0.1 },
			{ 40, 90, 45, 40, 50, 2.5 },
		},
	},
	{
		x = 3400,
		z = 4600,
		skirt = { 300, 300 },
		rocks = { { -40, -20, 80, 95, 70, 0.4 }, { 60, 40, 60, 55, 70, 1.3 }, { 0, 90, 50, 42, 40, 0.9 } },
	},
}
local ISLAND_COLOUR = Color3.fromRGB(138, 130, 116)
local ISLAND_SCALE = 3 -- the tables are in 1/3 scale; full size is what still reads through the haze

local RIFT = Vector3.new(5100, SEA_Y, 1200) -- within ~1,500 of the east coast: the haze swallows anything past ~2,000
local WHIRLPOOL: { { any } } = { -- radius, height above the ocean top (tenths of a stud apart), rad/s, colour
	{ 300, 0.1, 0.05, Color3.fromRGB(14, 34, 52) },
	{ 200, 0.2, -0.08, Color3.fromRGB(11, 25, 41) },
	{ 100, 0.3, 0.12, Color3.fromRGB(8, 16, 30) },
}
-- Jagged rim wedges: angle round the rift, height, yaw offset.
local RIM = { { 0.2, 420, 0 }, { 1.5, 320, 0.4 }, { 2.7, 500, -0.3 }, { 3.9, 380, 0.2 }, { 5.2, 460, -0.5 } }
local RIM_RADIUS = 520
local RIM_COLOUR = Color3.fromRGB(62, 56, 76)
-- Broken columns: x, z, poke height out of the water, yaw, lean from vertical (radians).
local RUINS = {
	{ 4300, 400, 40, 0.3, 0.25 },
	{ 4450, 700, 15, 1.1, -0.4 },
	{ 4600, 500, 60, 2.0, 0.15 },
	{ 4700, 820, 25, 0.8, 0.5 },
	{ 4550, 330, 10, 2.7, -0.3 },
}
local RUIN_LENGTH = 90
local RUIN_COLOUR = Color3.fromRGB(120, 116, 110)

local function newPart(kind: string, cframe: CFrame, size: Vector3, material: Enum.Material, colour: Color3): BasePart
	local part: BasePart = if kind == "W"
		then Instance.new("WedgePart")
		elseif kind == "C" then Instance.new("CornerWedgePart")
		else Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = material
	part.Color = colour
	part.Size = size
	part.CFrame = cframe
	return part
end

local function newCylinder(cframe: CFrame, size: Vector3, material: Enum.Material, colour: Color3): Part
	local part = newPart("B", cframe, size, material, colour) :: Part
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- A low-poly crag: four corner wedges (peak at their local +X/-Z corner) meet in a square pyramid, so no flat top
-- or box face shows. Granite, because Rock is overridden by the dark terrain PBR variant and renders black at range.
-- Each quadrant gets its own height and reach, so the peak is jagged rather than a clean pyramid.
local CRAG_SHAPE = { { 1, 1 }, { 0.72, 1.25 }, { 0.86, 0.85 }, { 0.6, 1.1 } } -- height, reach
local function newCrag(folder: Instance, foot: CFrame, base: number, h: number, colour: Color3)
	for side = 0, 3 do
		local qh, reach = h * CRAG_SHAPE[side + 1][1], base / 2 * CRAG_SHAPE[side + 1][2]
		local cframe = foot * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(-reach / 2, qh / 2, reach / 2)
		newPart("C", cframe, Vector3.new(reach, qh, reach), Enum.Material.Granite, colour).Parent = folder
	end
end

function Seascape.start()
	local folder = Instance.new("Folder")
	folder.Name = "Seascape"

	-- Ocean: square rings of tiles round the terrain square, darker and bluer with distance.
	local waves: { Texture } = {}
	local cells = RINGS + 2 -- cells per side of the origin
	for i = -cells, cells - 1 do
		for j = -cells, cells - 1 do
			local cx, cz = (i + 0.5) * TILE, (j + 0.5) * TILE
			local ring = math.max(math.floor(math.abs(cx) / TILE), math.floor(math.abs(cz) / TILE)) + 1 - HALF / TILE
			if ring >= 1 then
				local colour = TILE_NEAR:Lerp(TILE_FAR, (ring - 1) / (RINGS - 1))
				local tile = newPart(
					"B",
					CFrame.new(cx, SEA_Y - 0.5 - 2, cz),
					Vector3.new(TILE, 4, TILE),
					Enum.Material.SmoothPlastic,
					colour
				)
				tile.Reflectance = 0.15
				tile.Name = "Ocean"
				if ring <= WAVE_RINGS then
					local wave = Instance.new("Texture")
					wave.Face = Enum.NormalId.Top
					wave.Texture = WAVE_TEXTURE
					wave.StudsPerTileU = WAVE_TILE
					wave.StudsPerTileV = WAVE_TILE
					wave.Color3 = Color3.fromRGB(150, 200, 220)
					wave.Transparency = 0.62
					wave.Parent = tile
					table.insert(waves, wave)
				end
				tile.Parent = folder
			end
		end
	end

	-- Far mountain masses: overlapping crags, tilted so they read as a ridge line, not one cone.
	for _, mass in MASSES do
		for _, p in mass.parts do
			local foot = CFrame.new(mass.x + p[2], SEA_Y + p[3] * MASS_STRETCH, mass.z + p[4])
				* CFrame.Angles(0, p[8], 0)
				* CFrame.Angles(p[9], 0, 0)
			newCrag(folder, foot, (p[5] + p[7]) / 2, p[6] * MASS_STRETCH, MASS_COLOUR)
		end
	end

	-- Low islands: rocks on a sand skirt just above the water.
	for _, island in ISLANDS do
		local beach = (island.skirt[1] + island.skirt[2]) / 2 * ISLAND_SCALE * 0.55 -- a round beach hugging the rocks
		newCylinder(
			CFrame.new(island.x, SEA_Y + 0.4 - 2, island.z) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(4, beach, beach),
			Enum.Material.Sand,
			Color3.fromRGB(190, 176, 140)
		).Parent =
			folder
		for _, r in island.rocks do
			local k = ISLAND_SCALE
			local foot = CFrame.new(island.x + r[1] * k, SEA_Y - 4, island.z + r[2] * k)
				* CFrame.Angles(0.15 * math.sin(r[6] * 3), r[6], 0.15 * math.cos(r[6] * 2)) -- leaning a little
			newCrag(folder, foot, (r[3] + r[5]) / 2 * k, r[4] * k, ISLAND_COLOUR)
		end
	end

	-- Abyssal rift: whirlpool rings (turned each update), jagged rim and broken columns.
	local rings: { Part } = {}
	for _, w in WHIRLPOOL do
		local ring = newCylinder(
			CFrame.new(RIFT.X, SEA_Y - 0.5 + w[2], RIFT.Z) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(0.05, w[1] * 2, w[1] * 2),
			Enum.Material.SmoothPlastic,
			w[4]
		)
		ring.Parent = folder
		table.insert(rings, ring)
	end
	for _, r in RIM do
		local pos = RIFT + Vector3.new(math.cos(r[1]), 0, math.sin(r[1])) * RIM_RADIUS
		newCrag(folder, CFrame.new(pos.X, SEA_Y - 4, pos.Z) * CFrame.Angles(0.2, r[1] + r[3], 0), 320, r[2], RIM_COLOUR)
	end
	for _, c in RUINS do
		local lean = c[5]
		local cframe = CFrame.new(c[1], SEA_Y + c[3] - RUIN_LENGTH / 2 * math.cos(lean), c[2])
			* CFrame.Angles(0, c[4], 0)
			* CFrame.Angles(0, 0, math.pi / 2 + lean)
		newCylinder(cframe, Vector3.new(RUIN_LENGTH, 14, 14), Enum.Material.Slate, RUIN_COLOUR).Parent = folder
	end

	-- One slow update for waves and whirlpool: 15 Hz is plenty for such slow motion.
	local clock, sinceWrite = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		clock += dt
		sinceWrite += dt
		if sinceWrite < UPDATE_STEP then
			return
		end
		sinceWrite = 0
		local u, v = (clock * 3) % WAVE_TILE, (clock * 1.7) % WAVE_TILE
		for _, wave in waves do
			wave.OffsetStudsU = u
			wave.OffsetStudsV = v
		end
		for k, ring in rings do
			local base = CFrame.new(RIFT.X, ring.Position.Y, RIFT.Z)
			ring.CFrame = base * CFrame.Angles(0, clock * WHIRLPOOL[k][3], 0) * CFrame.Angles(0, 0, math.pi / 2)
		end
	end)

	-- Missing built-in wave texture (it differs between engine versions): fall back to plain noise.
	task.spawn(function()
		ContentProvider:PreloadAsync(waves, function(_contentId: string, status: Enum.AssetFetchStatus)
			if status ~= Enum.AssetFetchStatus.Success then
				for _, wave in waves do
					wave.Texture = WAVE_FALLBACK
				end
			end
		end)
	end)

	-- shortcut: the fallback also fires for any one failed asset, and the 4 far rings are flat colour with no waves; add waves there if the horizon looks dead.
	folder.Parent = workspace
end

return Seascape
