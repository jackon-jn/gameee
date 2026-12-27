--!strict
-- The golden sandstone plateau east of Ashford (#238): one table of its terraces, dry river bed, oasis and landmarks,
-- and the height they make. Pure: WorldHeight writes the terrain from it, the Plateau builder places parts by it.
local P = {}

local V2 = Vector2.new

P.FLOOR = 72 -- the low desert at the west foot; each scarp adds STEP
P.STEP = 32
P.ROAD_FROM = V2(1800, 600) -- Ashford square

-- A scarp is a north-south line x(z) that the ground rises STEP across, going east: a cliff (CLIFF studs either side)
-- except at its one pass, where the same rise is spread over PASS studs either side.
P.CLIFF, P.PASS, P.PASS_WIDTH = 6, 90, 120
P.SCARPS = {
	{ passZ = -350, line = { V2(2380, -1300), V2(2310, -700), V2(2390, -200), V2(2300, 300), V2(2370, 1100) } },
	{ passZ = 420, line = { V2(2640, -1300), V2(2700, -600), V2(2600, -100), V2(2680, 500), V2(2610, 1100) } },
}

-- The dry river bed, the easy way up: x, z and the height of its floor.
P.WADI_HALF = 16
P.WADI = {
	Vector3.new(2100, 68, 430),
	Vector3.new(2250, 76, 390),
	Vector3.new(2420, 86, 280),
	Vector3.new(2540, 92, 180),
	Vector3.new(2680, 100, 190),
	Vector3.new(2760, 104, 90),
	Vector3.new(2830, 104, 20),
}

-- The oasis: a basin sunk one step into the top terrace, with a pool.
P.OASIS = V2(2900, 0)
P.BASIN_R, P.BASIN_Y = 150, 104
P.POOL_DEPTH = 7
P.POOL_Y = P.BASIN_Y - 1
-- The pool is longer than wide: half sizes along POOL_AXIS and across it, before the noise on its edge.
P.POOL_LONG, P.POOL_SHORT = 60, 40
P.POOL_AXIS = V2(-0.26, 0.97)
-- The palms round it: x and z from the pool's middle, and height.
P.PALMS = { { -58, 24, 34 }, { -66, 6, 26 }, { -48, 44, 21 }, { 30, 62, 30 }, { 46, 56, 18 }, { 18, -74, 27 } }

-- A flat-topped rock north of the oasis that carries the needle, seen from Ashford.
P.MESA = V2(2720, -320)
P.MESA_R, P.MESA_Y = 80, 196

-- Flat-topped rocks standing on the plateau: the needle's mesa first, then buttes of unlike size, never in a row.
-- A player can climb any of them, so each has something on `top` and one way down (WAY_*) without a drop.
-- shortcut: each is a noisy circle in the terrain; production adds boulder and arch meshes over them.
P.ROCKS = {
	{ at = P.MESA, r = P.MESA_R, y = P.MESA_Y, top = "ore" },
	{ at = V2(3170, -900), r = 130, y = 182, top = "ore" },
	{ at = V2(2980, -760), r = 38, y = 204, top = "herb" },
	{ at = V2(2560, -480), r = 62, y = 150, top = "ore" },
	{ at = V2(2190, -250), r = 46, y = 122, top = "herb" },
	{ at = V2(2480, 20), r = 28, y = 144, top = "herb" },
	{ at = V2(3140, -260), r = 54, y = 170, top = "ore" },
	{ at = V2(3060, 390), r = 95, y = 166, top = "herb" },
	{ at = V2(3230, 560), r = 34, y = 188, top = "ore" },
	{ at = V2(2430, 560), r = 70, y = 138, top = "herb" },
	{ at = V2(2950, 700), r = 26, y = 158, top = "herb" },
	{ at = V2(3300, 900), r = 110, y = 120, top = "chest" },
	-- two unlike buttes at the mouth of the river bed, beside the line of sight from Ashford to the needle
	{ at = V2(2190, 290), r = 26, y = 170, top = "herb" },
	{ at = V2(2210, 505), r = 46, y = 140, top = "ore" }, -- the plateau has faded at z 540
}
-- The way down: a ramp WAY_HALF studs to each side, cut from the middle of the rock toward WAY_TO, falling WAY_SLOPE.
P.WAY_TO = V2(2700, 0)
P.WAY_HALF, P.WAY_SLOPE = 12, 0.6

-- Landmarks in walking order, each with its use. No two neighbours are more than 60 s of walking apart.
export type Landmark = { id: string, at: Vector2, use: string }
P.LANDMARKS = {
	{ id = "GateStones", at = V2(2120, 405), use = "waymarker at the mouth of the river bed, shade, a readable" },
	{ id = "LeaningArch", at = V2(2420, 280), use = "rock arch over the river bed, a chest in its shade" },
	{
		id = "DeadTree",
		at = V2(2680, 160),
		use = "a tall bare tree on the bank, the mark between the arch and the oasis",
	},
	{ id = "Oasis", at = P.OASIS, use = "pool, palms, cloth shades, the seal stone, herbs" },
	{ id = "Needle", at = P.MESA, use = "the mark you steer by, seen from Ashford; ore at its foot" },
	{ id = "SaltPan", at = V2(2500, -640), use = "herbs on a white pan, by the north pass" },
	{ id = "IronShelf", at = V2(3080, -560), use = "iron ore" },
	{ id = "EastLookout", at = V2(3330, 160), use = "open sea and its crags, a chest" },
	{ id = "BrokenCistern", at = V2(2870, 620), use = "a small puzzle by the south pass" },
} :: { Landmark }

-- Sea stacks east of the lookout, in its view: foot, shaft width and how far the top stands above (or below) the eye
-- of someone on the paving. Unlike heights and not in one row.
P.SEA_STACKS = {
	{ at = V2(3640, 70), width = 40, over = 45 },
	{ at = V2(3765, 240), width = 30, over = 12 },
	{ at = V2(3540, 262), width = 34, over = -22 },
}

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- How much of the plateau is at (x, z): 1 inside, 0 where the old ground stays. The north and south edges follow the
-- borders of the eastern Frontier region (nearest seed), the west starts just before it, the east falls to the shore.
function P.weight(x: number, z: number): number
	-- 80 studs wider than the ramps: the noise below shifts x by up to 70
	if x <= 1870 or x >= 3580 then
		return 0
	end
	local north = (3060000 - 3000 * x) / 5400
	local south = 0.5 * x - 475
	-- the edges wander, so the plateau is not the region's polygon seen from above
	x += 70 * math.noise(z / 210, x / 900, 2.3)
	z += 90 * math.noise(x / 190, z / 900, 8.9)
	return smooth(1950, 2100, x)
		* (1 - smooth(3300, 3500, x))
		* smooth(north - 60, north + 200, z)
		* (1 - smooth(south - 200, south + 60, z))
end

local function scarpX(line: { Vector2 }, z: number): number
	for i = 2, #line do
		local a, b = line[i - 1], line[i]
		if z <= b.Y then
			return lerp(a.X, b.X, math.clamp((z - a.Y) / (b.Y - a.Y), 0, 1))
		end
	end
	return line[#line].X
end

-- Distance to the river bed and the height of its floor there.
local function wadi(x: number, z: number): (number, number)
	local best, floorY = math.huge, P.FLOOR
	for i = 2, #P.WADI do
		local a, b = P.WADI[i - 1], P.WADI[i]
		local dx, dz = b.X - a.X, b.Z - a.Z
		local u = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / (dx * dx + dz * dz), 0, 1)
		local d = math.sqrt((x - a.X - dx * u) ^ 2 + (z - a.Z - dz * u) ^ 2)
		if d < best then
			best, floorY = d, lerp(a.Y, b.Y, u)
		end
	end
	return best, floorY
end

-- The pale sand of the dry river bed.
function P.onBed(x: number, z: number): boolean
	return (wadi(x, z)) < P.WADI_HALF
end

-- The old green strip between the plateau and the sea takes sand; its heights stay.
function P.onShore(x: number, z: number): boolean
	return x >= 3450 and x < 3900 and P.weight(3250, z) > 0.5
end

-- How far out in the pool (x, z) is: under 1 is water, 0 its middle.
function P.pool(x: number, z: number): number
	local dx, dz = x - P.OASIS.X, z - P.OASIS.Y
	local u = dx * P.POOL_AXIS.X + dz * P.POOL_AXIS.Y
	local v = dx * P.POOL_AXIS.Y - dz * P.POOL_AXIS.X
	return math.sqrt((u / P.POOL_LONG) ^ 2 + (v / P.POOL_SHORT) ^ 2) * (1 + 0.3 * math.noise(x / 34, z / 34, 1.9))
end

-- The ground at (x, z) given the old ground `base`: the new height, the pool's water level (nil when dry) and whether
-- the plateau's own materials apply.
function P.apply(x: number, z: number, base: number): (number, number?, boolean)
	local w = P.weight(x, z)
	if w <= 0 then
		return base, nil, false
	end
	local h = P.FLOOR + 3 * math.noise(x / 90, z / 90, 4.7) + 11 * math.noise(x / 310, z / 240, 6.1)
	for i, scarp in P.SCARPS do
		local half = lerp(P.PASS, P.CLIFF, smooth(P.PASS_WIDTH / 2, P.PASS_WIDTH, math.abs(z - scarp.passZ)))
		local line = scarpX(scarp.line, z) + 60 * math.noise(z / 160, i * 3.7, 0.4)
		h += P.STEP * math.clamp((x - line + half) / (2 * half), 0, 1)
	end

	local low = h -- the ground without the rocks
	for _, rock in P.ROCKS do
		local far = math.sqrt((x - rock.at.X) ^ 2 + (z - rock.at.Y) ^ 2)
		if far < rock.r * 1.5 + 12 then
			local r = rock.r * (1 + 0.45 * math.noise((x - rock.at.X) / 45, (z - rock.at.Y) / 45, rock.r / 17))
			h = lerp(h, math.max(h, rock.y), 1 - smooth(r - 2, r + 12, far))
		end
	end
	-- after every rock, so no neighbour stands in a way down
	for _, rock in P.ROCKS do
		local dir = (P.WAY_TO - rock.at).Unit
		local dx, dz = x - rock.at.X, z - rock.at.Y
		local along, side = dx * dir.X + dz * dir.Y, math.abs(dx * dir.Y - dz * dir.X)
		if along > 0 and side < P.WAY_HALF + 10 then
			local ramp = math.max(low, rock.y - math.max(0, along - rock.r * 0.5) * P.WAY_SLOPE)
			-- a causeway: it also fills where the rock's ragged edge ends before the ramp does
			-- past its foot it stops, so it cannot slot a butte that stands further along the same line
			if ramp > low or along < rock.r * 1.5 + 12 then
				h = lerp(h, ramp, 1 - smooth(P.WAY_HALF, P.WAY_HALF + 10, side))
			end
		end
	end

	local water: number? = nil
	local d = math.sqrt((x - P.OASIS.X) ^ 2 + (z - P.OASIS.Y) ^ 2)
	local basin = P.BASIN_R * (1 + 0.3 * math.noise(x / 85, z / 85, 3.3))
	local pool = P.pool(x, z)
	if d < basin + 40 then
		h = lerp(h, P.BASIN_Y, 1 - smooth(basin, basin + 40, d))
		if pool < 1 then
			h = P.BASIN_Y - P.POOL_DEPTH * (1 - pool ^ 2)
			water = P.POOL_Y
		end
	end

	local far, floorY = wadi(x, z)
	local bank = math.max(8, math.abs(h - floorY) * 0.6)
	if far < P.WADI_HALF + bank and pool >= 1 then
		h = lerp(floorY, h, smooth(P.WADI_HALF, P.WADI_HALF + bank, far))
	end

	return lerp(base, h, w), water, w > 0.5
end

-- Chests of the plateau (tag SeaChest; SeaTreasure pays each once per player).
P.CHESTS = {
	{ id = "ArchShadeChest", at = V2(2428, 296), gold = 60 },
	{ id = "EastLookoutChest", at = V2(3321, 164), gold = 120 },
}

-- Herbs (HerbData) and iron (MiningConfig) of the plateau. Both add each spot only once its region is open.
-- The small ones are the spots along the road, so something is at hand every 8 to 15 s of walking.
P.HERBS = {
	{ at = V2(1950, 525), radius = 8, count = 2 }, -- road
	{ at = V2(2561, 194), radius = 8, count = 2 }, -- road
	{ at = V2(2500, 330), radius = 8, count = 2 }, -- between the arch and the oasis
	{ at = V2(2500, -640), radius = 60, count = 4 }, -- the salt pan
	{ at = V2(2945, 85), radius = 32, count = 3 }, -- the oasis bank
	{ at = V2(3170, 900), radius = 50, count = 4 }, -- the far south-east
}
P.ORE = {
	V2(2274, 389), -- road
	V2(2728, 149), -- road
	V2(3080, -560), -- the iron shelf
	V2(3114, -540),
	V2(3046, -540),
	V2(2730, -200), -- the needle's foot
}
-- what stands on the rocks
for _, rock in P.ROCKS do
	-- off the middle; on the mesa farther, so the needle there leaves room to swing a pick
	local at = rock.at + V2(rock.r * (if rock.at == P.MESA then 0.5 else 0.3), rock.r * 0.25)
	if rock.top == "ore" then
		table.insert(P.ORE, at)
	elseif rock.top == "herb" then
		table.insert(P.HERBS, { at = at, radius = rock.r * 0.25, count = 2 })
	else
		table.insert(P.CHESTS, { id = "SouthRockChest", at = at, gold = 80 })
	end
end

return P
