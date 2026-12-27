--!strict
-- The pure terrain model of the 8,192 stud overworld (Edit-mode builders only): H.sample(x, z) gives the ground
-- height, the liquid level and kind, and a surface kind from WorldLayout (pads, lakes, rivers, lava rivers, ravines,
-- graded roads) and HubLayout (the village hillside and the mountain north of it, its stream and pond).
-- Dawn Meadow (inside about 1,000) is low rolling hills; past it the wilds rise into ridges, crags and stepped
-- terraces shaped per kingdom realm (Frontier seeds), with mountains beyond the play square. Roads, the Golem's road,
-- pads and rivers keep only the gentle low layer around them, so every road grades without big fills.
-- WorldTerrain writes voxels from it and WorldFoliage / WorldWaystones / WorldGorge read it, so they agree.
local noise = math.noise

local function smooth(a: number, b: number, x: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- About -1..1, three octaves; `seed` must not be a whole number (Perlin is 0 on the integer lattice).
local function fbm(x: number, z: number, seed: number): number
	return (
		noise(x, z, seed)
		+ noise(x * 2.03, z * 2.03, seed + 9.1) * 0.5
		+ noise(x * 4.1, z * 4.1, seed + 3.7) * 0.25
	) * 1.1
end

type Poly =
	{ xs: { number }, zs: { number }, n: number, closed: boolean, x0: number, x1: number, z0: number, z1: number }

local function prep(points: { Vector2 }, closed: boolean): Poly
	local poly: Poly = {
		xs = {},
		zs = {},
		n = #points,
		closed = closed,
		x0 = math.huge,
		x1 = -math.huge,
		z0 = math.huge,
		z1 = -math.huge,
	}
	for i, p in points do
		poly.xs[i], poly.zs[i] = p.X, p.Y
		poly.x0, poly.x1 = math.min(poly.x0, p.X), math.max(poly.x1, p.X)
		poly.z0, poly.z1 = math.min(poly.z0, p.Y), math.max(poly.z1, p.Y)
	end
	return poly
end

-- Distance to the polyline, the segment index and the position along it (0..1); math.huge when outside `reach`.
local function nearPoly(poly: Poly, x: number, z: number, reach: number): (number, number, number)
	if x < poly.x0 - reach or x > poly.x1 + reach or z < poly.z0 - reach or z > poly.z1 + reach then
		return math.huge, 1, 0
	end
	local best, bestSeg, bestU = math.huge, 1, 0
	local xs, zs = poly.xs, poly.zs
	for i = 1, if poly.closed then poly.n else poly.n - 1 do
		local j = if i == poly.n then 1 else i + 1
		local ax, az, bx, bz = xs[i], zs[i], xs[j], zs[j]
		local dx, dz = bx - ax, bz - az
		local len2 = dx * dx + dz * dz
		local u = math.clamp(((x - ax) * dx + (z - az) * dz) / len2, 0, 1)
		local ex, ez = x - (ax + dx * u), z - (az + dz * u)
		local d2 = ex * ex + ez * ez
		if d2 < best then
			best, bestSeg, bestU = d2, i, u
		end
	end
	return math.sqrt(best), bestSeg, bestU
end

return function(Kit: any): any
	local W = Kit.shared("WorldLayout")
	local HL = Kit.shared("HubLayout")
	local Caves = Kit.shared("CaveLayout")
	local Vale = Kit.shared("GoldenValeConfig")
	local map = workspace:FindFirstChild("Map")
	local valeFlat = map ~= nil and map:GetAttribute("ValeFlat") == true -- set by GoldenVale "flat"
	local Frontier = Kit.shared("Frontier")
	local Plateau = Kit.shared("PlateauLayout")
	local H: any = { WATER = 1, LAVA = 2 }
	-- surface kinds
	H.S_PLAIN, H.S_ROAD, H.S_FOREST, H.S_BASALT, H.S_CRACKED, H.S_SAND, H.S_MUD, H.S_SNOW, H.S_RAVINE =
		0, 1, 2, 3, 4, 5, 6, 7, 8
	H.S_PLATEAU = 9
	local HALF_FLAT = HL.HALF + 10

	-- Kingdom realms for materials and terrain character: the nearest Frontier seed of the five land realms, borders
	-- warped by noise. Shape factors (ridge height, crags, terraces) blend over about 150 studs at a border.
	local SHAPE: { [string]: { number } } = {
		meadows = { 1, 1, 0.5 },
		solarian = { 0.9, 0.8, 1 },
		sylvana = { 0.75, 0.7, 0.3 },
		noctis = { 0.4, 0.5, 0 },
		draconic = { 1.15, 1.6, 0.4 },
	}
	local realms: { { id: string, x: number, z: number, ridge: number, crag: number, terrace: number } } = {}
	for _, region in Frontier.REGIONS do
		local f = SHAPE[region.id]
		if f then
			table.insert(
				realms,
				{ id = region.id, x = region.seed.x, z = region.seed.z, ridge = f[1], crag = f[2], terrace = f[3] }
			)
		end
	end
	local dist: { number } = {}

	local function warp(x: number, z: number): (number, number)
		return x + 260 * noise(x / 700 + 0.11, z / 700 + 0.53, 91.7),
			z + 260 * noise(x / 700 + 0.71, z / 700 + 0.29, 17.3)
	end

	function H.realm(x: number, z: number): string
		local wx, wz = warp(x, z)
		local best, id = math.huge, "meadows"
		for _, r in realms do
			local d = (wx - r.x) ^ 2 + (wz - r.z) ^ 2
			if d < best then
				best, id = d, r.id
			end
		end
		return id
	end

	-- Blended ridge, crag and terrace factors at a point, and the Sylvana and Noctis weights (0..1).
	local function shape(x: number, z: number): (number, number, number, number, number)
		local wx, wz = warp(x, z)
		local dmin = math.huge
		for i, r in realms do
			dist[i] = math.sqrt((wx - r.x) ^ 2 + (wz - r.z) ^ 2)
			dmin = math.min(dmin, dist[i])
		end
		local sum, ridge, crag, terrace, syl, noc = 0, 0, 0, 0, 0, 0
		for i, r in realms do
			local w = math.exp((dmin - dist[i]) / 150)
			sum += w
			ridge += w * r.ridge
			crag += w * r.crag
			terrace += w * r.terrace
			if r.id == "sylvana" then
				syl = w
			elseif r.id == "noctis" then
				noc = w
			end
		end
		return ridge / sum, crag / sum, terrace / sum, syl / sum, noc / sum
	end

	local circuit = prep(W.GOLEM.circuit, true)
	local roads: { { poly: Poly, w: number, calm: number, cum: { number }, ys: { number }, ds: number } } = {}
	for _, road in W.ROADS do
		local row =
			{ poly = prep(road.points, false), w = road.width, calm = road.calm or 320, cum = {}, ys = {}, ds = 1 }
		table.insert(roads, row)
	end
	local channels: { { poly: Poly, w: number } } = {}
	for _, list in { W.RIVERS, W.LAVA_RIVERS } do
		for _, river in list do
			table.insert(channels, { poly = prep(river.points, false), w = river.width })
		end
	end

	-- 0 on a road, the Golem's road, a pad, a lake or a river (only the gentle low layer there), 1 out in the wilds.
	local function calm(x: number, z: number): number
		local k = 1
		for _, road in roads do
			local half = road.w / 2
			local d = nearPoly(road.poly, x, z, half + road.calm)
			k = math.min(k, smooth(half + 40, half + road.calm, d))
		end
		k = math.min(k, smooth(60, 320, (nearPoly(circuit, x, z, 320))))
		for _, ch in channels do
			k = math.min(k, smooth(ch.w * 1.2, ch.w * 1.2 + 260, (nearPoly(ch.poly, x, z, ch.w * 1.2 + 260))))
		end
		for _, pad in W.PADS do
			local reach = pad.r + pad.blend
			local d2 = (x - pad.c.X) ^ 2 + (z - pad.c.Y) ^ 2
			if d2 < (reach + 260) ^ 2 then
				k = math.min(k, smooth(reach, reach + 260, math.sqrt(d2)))
			end
		end
		for _, lake in W.LAKES do
			local reach = lake.r * 1.6
			local d2 = (x - lake.c.X) ^ 2 + (z - lake.c.Y) ^ 2
			if d2 < (reach + 260) ^ 2 then
				k = math.min(k, smooth(reach, reach + 260, math.sqrt(d2)))
			end
		end
		return k
	end

	-- How much of a beach the shore past the seals is (0 = a sea cliff, 1 = a beach): only the Draconic and Solarian
	-- shores (the north side and the north ends of the west and east sides, past their realm borders near z -1,400) keep
	-- the seal mountains as tall sea cliffs; everywhere else the land runs down to the sand, so the sea shows from
	-- inland (#53: from 400 studs in, the seal mountains hid it on 99% of the edge).
	-- A beach shore eases down from BEACH_IN inside PLAY_HALF, a gentle slope; within RIVER_CLEAR of a river only from
	-- BEACH_IN_RIVER, so its levels (from baseRaw at its points) keep natural ground: eased, Mossrun ran uphill.
	local BEACH_IN, BEACH_IN_RIVER, RIVER_CLEAR = 250, 100, 220
	local beachRivers: { Poly } = {}
	for _, river in W.RIVERS do
		table.insert(beachRivers, prep(river.points, false))
	end
	local function beachIn(x: number, z: number): number
		local d = math.huge
		for _, poly in beachRivers do
			d = math.min(d, (nearPoly(poly, x, z, RIVER_CLEAR)))
		end
		return lerp(BEACH_IN_RIVER, BEACH_IN, smooth(RIVER_CLEAR * 0.4, RIVER_CLEAR, d))
	end
	-- how far a beach's line lies out past its straight course (0..70): a straight line read as a ruler (seen in Studio)
	local function beachWobble(x: number, z: number): number
		return 70 * math.clamp(fbm(x / 450 + 0.7, z / 450 + 0.3, 91.7) * 0.5 + 0.5, 0, 1)
	end
	local function beachAt(_x: number, z: number): number
		return smooth(-1900, -1300, z)
	end
	-- Behind a beach the land stays under a slope that rises from the sand, gently at first and steeper inland (an
	-- amphitheatre: from anywhere on it the shore below is in view; a straight slope hid it behind its own bumps), up
	-- to COAST_BAND in; a hill above it is pressed down to at most COAST_SOFT over it (a soft ceiling, no crease). The
	-- slope rolls COAST_ROLL studs up and down, growing inland, so the band keeps a shape (a plain slope read as empty).
	local COAST_RAMP, COAST_CURVE, COAST_BAND, COAST_SOFT, COAST_ROLL = 0.08, 0.00012, 1300, 20, 18

	-- How far the land past the seals has fallen into the sea (0..1) and the sea floor there. Every side falls into the
	-- sea just past PLAY_HALF: a sea cliff whose line wanders COAST_CLIFF_VAR studs, with a beach at its foot and shoals
	-- beyond, or on a beach shore (beachAt) a strip of sand at the waterline.
	local function coast(x: number, z: number): (number, number)
		local best, floorY = 0, 0
		local b = beachAt(x, z)
		for side = 1, 4 do
			local s = if side == 1 then z elseif side == 2 then x elseif side == 3 then -z else -x
			if s > W.PLAY_HALF then
				local along = if side == 1 or side == 3 then x else z
				local n = math.clamp(fbm(along / 500 + side * 0.37, 0.53, 71.3) * 0.5 + 0.5, 0, 1)
				local beachStart = W.PLAY_HALF + 40 + (if b > 0 then beachWobble(x, z) else 0)
				local start = lerp(W.PLAY_HALF + W.COAST_CLIFF_MIN + W.COAST_CLIFF_VAR * n, beachStart, b)
				local foot = start + lerp(40 + 100 * n, 100, b)
				local d = smooth(start, foot, s)
				if d > best then
					best = d
					-- the floor sinks to a reef 24 studs down at HALF, where WorldSea "apron" carries the water on under
					-- the client ocean (Seascape): a shallower reef read as a dark line across the far horizon (seen in
					-- Studio); not on the south side, where the Southern Sea (SeaLayout, WorldSea) carries on past HALF
					-- a cliff's foot is a strip of sand just above the water; a beach runs on under it, so the waterline
					-- sits about 100 studs past PLAY_HALF (a higher floor left 230 studs of flat sand, seen in Studio)
					floorY = W.SEA_Y + lerp(3, -2, b) - 50 * smooth(foot, foot + 260, s)
					if side ~= 1 then
						floorY = lerp(floorY, W.SEA_Y - 24, smooth(W.HALF - 200, W.HALF - 40, s))
					end
				end
			end
		end
		return best, floorY
	end

	-- Raw ground of the open world, the gentle low layer under it (both 0 in the hub square and blended up over the
	-- 440 studs round it so the hub edge has no step), the Noctis weight and calm at the point (for marsh pools), and
	-- how far the coast slope pressed the ground down there.
	-- H.sample adds HubLayout.groundY (the village hillside and its mountain), which is 0 wherever they are.
	local function terrainBase(x: number, z: number): (number, number, number, number, number)
		local sq = math.max(math.abs(x), math.abs(z))
		if sq <= HALF_FLAT then
			return 0, 0, 0, 0, 0
		end
		local r = math.sqrt(x * x + z * z)
		local meadow = 30 + 22 * fbm(x / 600 + 0.13, z / 600 + 0.71, 5.3) + 6 * fbm(x / 200 + 0.41, z / 200 + 0.93, 8.7)
		local swell = 75 + 70 * fbm(x / 1500 + 0.27, z / 1500 + 0.66, 13.1)
		local wild = smooth(W.DAWN_MEADOW_R, W.DAWN_MEADOW_R + 700, r)
		local low = lerp(meadow, swell, wild)
		local h, noc, k, pressedBy = low, 0, 0, 0
		if wild > 0 then
			k = calm(x, z)
			local ridgeF, cragF, terrF, _, nocW = shape(x, z)
			noc = nocW
			if k > 0 then
				local rg = math.max(0, 1 - math.abs(fbm(x / 700 + 0.37, z / 700 + 0.61, 27.7)))
				h += k * wild * (ridgeF * 270 * rg * rg * rg + cragF * 16 * fbm(x / 130 + 0.19, z / 130 + 0.83, 35.9))
				local tm = k * wild * terrF * smooth(0, 0.3, fbm(x / 900 + 0.52, z / 900 + 0.08, 44.1))
				if tm > 0 then -- stepped terraces: flat shelves, the rise gathered into short steep risers
					local f = h / 34
					local step = math.floor(f)
					h = lerp(h, 34 * (step + smooth(0.3, 0.7, f - step)), tm)
				end
			end
		end
		local beach = if sq > W.PLAY_HALF - COAST_BAND then beachAt(x, z) else 0
		local seal = smooth(W.PLAY_HALF - 250, W.HALF - 100, sq) * (1 - beach) -- the mountains past the lore barrier
		if seal > 0 then
			h = h * (1 - 0.4 * seal) + seal * (260 + 200 * (fbm(x / 650 + 0.2, z / 650 + 0.9, 33.3) * 0.5 + 0.5))
		end
		if beach > 0 then -- a beach shore eases down to the sand, which meets the water about 100 studs past PLAY_HALF
			local wob = beachWobble(x, z)
			local inland = W.PLAY_HALF + 60 + wob - sq
			local i = math.max(inland, 0)
			local roll = COAST_ROLL * smooth(0, 500, i) * fbm(x / 340 + 0.47, z / 340 + 0.21, 77.1)
			local cap = W.SEA_Y + 4 + COAST_RAMP * i + COAST_CURVE * i * i + roll
			if h > cap then
				local under = cap + COAST_SOFT * (1 - math.exp(-(h - cap) / COAST_SOFT))
				local was = h
				h = lerp(h, under, beach * (1 - smooth(COAST_BAND - 400, COAST_BAND, inland)))
				pressedBy = was - h
			end
			h = lerp(h, W.SEA_Y + 4, beach * smooth(W.PLAY_HALF - beachIn(x, z) + wob, W.PLAY_HALF + 60 + wob, sq))
		end
		if sq > W.PLAY_HALF then -- past the seals the land falls into the sea (play heights inside change only on beaches)
			local drop, floorY = coast(x, z)
			h = lerp(h, floorY, drop)
		end
		local edge = smooth(HALF_FLAT, HALF_FLAT + 440, sq)
		return h * edge, low * edge, noc, k, pressedBy
	end
	local function baseRaw(x: number, z: number): number
		return (terrainBase(x, z))
	end
	H.baseRaw = baseRaw

	-- Pads: flat at the ground of their centre plus `raise`. A pad that is not a landmark's widens its blend (up to 220
	-- more) until the ground round it meets it at under about 12 degrees.
	local landmark: { [string]: boolean } = {}
	for _, f in W.LANDMARKS do
		landmark[f.id] = true
	end
	local pads = {}
	for _, pad in W.PADS do
		local y = baseRaw(pad.c.X, pad.c.Y) + pad.raise
		local blend = pad.blend
		if not landmark[pad.id] then
			local gap = 0
			for a = 0, 15 do
				local d = pad.r + pad.blend
				local x, z = pad.c.X + math.cos(a * math.pi / 8) * d, pad.c.Y + math.sin(a * math.pi / 8) * d
				gap = math.max(gap, math.abs(baseRaw(x, z) + HL.groundY(x, z) - y))
			end
			local toHub = math.sqrt(
				math.max(math.abs(pad.c.X) - HALF_FLAT, 0) ^ 2 + math.max(math.abs(pad.c.Y) - HALF_FLAT, 0) ^ 2
			)
			blend = math.clamp(gap * 7, pad.blend, math.max(pad.blend, math.min(pad.blend + 220, toHub - pad.r - 30)))
		end
		table.insert(pads, { x = pad.c.X, z = pad.c.Y, r = pad.r, blend = blend, y = y })
	end
	H.pads = pads

	local lakes = {}
	for _, lake in W.LAKES do
		table.insert(
			lakes,
			{ x = lake.c.X, z = lake.c.Y, r = lake.r, depth = lake.depth, level = baseRaw(lake.c.X, lake.c.Y) - 3 }
		)
	end
	H.lakes = lakes

	local rivers = {}
	for _, list in { W.RIVERS, W.LAVA_RIVERS } do
		for _, river in list do
			local levels: { number } = {}
			for i, p in river.points do
				local base = baseRaw(p.X, p.Y)
				local lvl = base - 3
				if i == 1 then
					for _, lake in lakes do
						if (lake.x - p.X) ^ 2 + (lake.z - p.Y) ^ 2 < 1 then
							lvl = lake.level -- the source is a lake: the river leaves at the lake's level
						end
					end
				else
					lvl = math.clamp(math.min(levels[i - 1] - 0.3, lvl), base - 14, base - 3)
				end
				levels[i] = lvl
			end
			-- a river that ends in a lake sets its level: the lake stood above the river's end (Mossrun 11 studs, #53)
			local mouth = river.points[#river.points]
			for _, lake in lakes do
				if (lake.x - mouth.X) ^ 2 + (lake.z - mouth.Y) ^ 2 < 1 then
					lake.level = math.min(lake.level, levels[#levels])
				end
			end
			table.insert(rivers, {
				poly = prep(river.points, false),
				w2 = river.width / 2,
				depth = river.depth,
				levels = levels,
				kind = if list == W.LAVA_RIVERS then H.LAVA else H.WATER,
			})
		end
	end
	-- the village stream carries its own water levels (from HubLayout.groundY)
	local stream = HL.STREAM
	table.insert(rivers, {
		poly = prep(stream.points, false),
		w2 = stream.width / 2,
		depth = stream.depth,
		levels = stream.levels,
		kind = H.WATER,
	})
	H.rivers = rivers

	local pond, islet = HL.POND, HL.POND_ISLET
	local pondY = HL.groundY(pond.c.X, pond.c.Y) -- the pond's heights are measured from its own ground

	-- Forest density 0..1 (materials and foliage): noise patches, the forest round the well and the Sylvana wildwood.
	function H.forest(x: number, z: number): number
		local sq = math.max(math.abs(x), math.abs(z))
		if sq < 700 then
			return 0
		end
		local patches = smooth(0.05, 0.4, fbm(x / 1100 + 0.13, z / 1100 + 0.57, 41.9))
		local wx, wz = x - W.POI.wellHouse.X, z - W.POI.wellHouse.Y
		local sw = 1 - smooth(450, 1100, math.sqrt(wx * wx + wz * wz))
		local _, _, _, syl = shape(x, z)
		local wood = syl * smooth(-0.35, 0.15, fbm(x / 700 + 0.31, z / 700 + 0.12, 52.3))
		return math.clamp(math.max(patches * 0.8, sw, wood), 0, 1) * smooth(700, 1300, sq)
	end

	-- Ground height before the roads, liquid level (-1e9 when dry), liquid kind (0 none, 1 water, 2 lava), surface kind.
	local function ground(x: number, z: number): (number, number, number, number)
		local base, low, noc, k, pressedBy = terrainBase(x, z)
		local h = base + HL.groundY(x, z)
		local liq, liqKind, surf = -1e9, 0, 0

		-- Noctis marsh: shallow pools in the flat ground away from roads and pads, never on the beach band, where the
		-- ground falls below the low layer and a pool at its level stood high over the sand (seen in Studio), nor where
		-- the coast slope pressed the ground down (a pool at the low layer's level hung over the slope, Gate 1)
		local inland = math.max(math.abs(x), math.abs(z)) < W.PLAY_HALF - 250
		if inland and noc > 0.5 and k > 0.6 and math.abs(h - low) < 6 and pressedBy < 1 then
			local p = noise(x / 120 + 0.31, z / 120 + 0.77, 61.7)
			if p > 0.2 then
				local level = low - 0.5
				h = math.min(h, level - (p - 0.2) * 22 * math.min(1, (noc - 0.5) * 4))
				if h < level then
					liq, liqKind = level, H.WATER
				end
				surf = H.S_MUD
			end
		end

		for _, pad in pads do
			local dx, dz = x - pad.x, z - pad.z
			local reach = pad.r + pad.blend
			if dx * dx + dz * dz < reach * reach then
				h = lerp(h, pad.y, 1 - smooth(pad.r, reach, math.sqrt(dx * dx + dz * dz)))
				liq, liqKind = -1e9, 0
			end
		end

		for _, lake in lakes do
			local dx, dz = x - lake.x, z - lake.z
			local rim = lake.r * 0.6
			if dx * dx + dz * dz < (lake.r + rim) ^ 2 then
				local d = math.sqrt(dx * dx + dz * dz)
				if d <= lake.r then
					local t = d / lake.r
					h = lake.level - lake.depth * (1 - t * t)
					liq, liqKind, surf = lake.level, 1, H.S_SAND
				else
					h = lerp(h, lake.level + 2.5, 1 - smooth(lake.r, lake.r + rim, d))
					if h < lake.level + 6 then
						surf = H.S_SAND
					end
				end
			end
		end

		for _, river in rivers do
			local reach = river.w2 * 2.4
			local d, seg, u = nearPoly(river.poly, x, z, reach)
			if d < reach then
				local lvl = lerp(river.levels[seg], river.levels[seg + 1], u)
				local t = d / river.w2
				local bed = lvl - river.depth
				if t < 0.6 then
					h = bed
				elseif t < 1 then
					h = lerp(bed, lvl + 2, smooth(0.6, 1, t))
				else
					h = lerp(lvl + 2, h, smooth(1, 2.4, t))
				end
				if t < 1.05 then
					liq, liqKind = math.max(liq, lvl), river.kind
				end
				if river.kind == H.LAVA then
					surf = if t < 1.7 then H.S_CRACKED else H.S_BASALT
				elseif t < 1.7 then
					surf = if t < 0.6 then H.S_MUD else H.S_SAND
				end
			end
		end

		local px, pz = x - pond.c.X, z - pond.c.Y
		if px * px + pz * pz < (pond.r + 12) ^ 2 then
			local d = math.sqrt(px * px + pz * pz)
			h = lerp(h, pondY + pond.bedY, 1 - smooth(pond.r - 16, pond.r + 2, d))
			if d < pond.r + 2 then
				liq, liqKind = pondY + pond.waterY, 1
				surf = H.S_SAND
			end
			local ix, iz = x - islet.c.X, z - islet.c.Y
			local di = math.sqrt(ix * ix + iz * iz)
			if di < islet.r + 5 then
				h = lerp(h, pondY + islet.topY, 1 - smooth(islet.r - 1, islet.r + 5, di))
				surf = 0
			end
		end

		local shaped, pool, onPlateau = Plateau.apply(x, z, h)
		h = shaped
		if onPlateau then
			surf = if Plateau.onBed(x, z) then H.S_SAND else H.S_PLATEAU
		elseif (surf == H.S_PLAIN or surf == H.S_FOREST) and Plateau.onShore(x, z) then
			surf = H.S_SAND
		end
		if pool then
			liq, liqKind, surf = pool, H.WATER, H.S_SAND
		end

		if math.max(math.abs(x), math.abs(z)) > W.PLAY_HALF and h < W.SEA_Y + 4 then -- beach and sea floor
			surf = H.S_SAND
			if h < W.SEA_Y then
				liq, liqKind = W.SEA_Y, H.WATER
			end
		end
		return h, liq, liqKind, surf
	end

	-- Graded roads. Each road carries its height along the centreline every PROFILE studs: the ground there (a branch
	-- includes the roads listed before it, so it leaves its junction at the same height), FORD under a river's surface
	-- where it wades across, then filled, never cut, until no stretch climbs more than GRADE. Within half its width the
	-- ground takes that height; the shoulders blend back over 6 studs plus five times the height they make up (about 17
	-- degrees, at most SHOULDER). The hub square keeps its own avenues. Ravines are cut after the roads: viaducts span them.
	local GRADE = 0.25 -- 14 degrees: voxel rounding adds up to 3.7 on 8-stud raycast samples, and the walk limit is 18
	local PROFILE = 4
	local FORD = 1.5
	local SHOULDER = 150

	local function roadTarget(road: any, seg: number, u: number): number
		local cum, ys = road.cum, road.ys
		local f = (cum[seg] + u * (cum[seg + 1] - cum[seg])) / road.ds
		local i = math.min(math.floor(f), #ys - 2)
		return lerp(ys[i + 1], ys[i + 2], f - i)
	end

	local function withRoads(x: number, z: number, h: number, surf: number, upto: number): (number, number)
		if math.max(math.abs(x), math.abs(z)) < HALF_FLAT then
			return h, surf
		end
		for k = 1, upto do
			local road = roads[k]
			local half = road.w / 2
			local d, seg, u = nearPoly(road.poly, x, z, half + SHOULDER)
			if d < half + SHOULDER then
				local target = roadTarget(road, seg, u)
				local reach = half + math.min(6 + 5 * math.abs(target - h), SHOULDER)
				if d < reach then
					h = lerp(h, target, 1 - smooth(half, reach, d))
				end
				if d < half and (surf == 0 or surf == H.S_BASALT or surf == H.S_MUD) then
					surf = H.S_ROAD
				end
			end
		end
		return h, surf
	end

	for k, road in roads do
		local poly = road.poly
		local cum = { 0 }
		for i = 1, poly.n - 1 do
			cum[i + 1] = cum[i] + math.sqrt((poly.xs[i + 1] - poly.xs[i]) ^ 2 + (poly.zs[i + 1] - poly.zs[i]) ^ 2)
		end
		local n = math.max(1, math.ceil(cum[poly.n] / PROFILE))
		local ds = cum[poly.n] / n
		local ys: { number } = {}
		local hub: { number? } = {}
		local seg = 1
		for i = 0, n do
			local s = i * ds
			while seg < poly.n - 1 and s > cum[seg + 1] do
				seg += 1
			end
			local u = math.clamp((s - cum[seg]) / (cum[seg + 1] - cum[seg]), 0, 1)
			local x, z = lerp(poly.xs[seg], poly.xs[seg + 1], u), lerp(poly.zs[seg], poly.zs[seg + 1], u)
			local h, liq, kind, surf = ground(x, z)
			h = withRoads(x, z, h, surf, k - 1)
			ys[i + 1] = if kind == H.WATER then math.max(h, liq - FORD) else h
			if math.max(math.abs(x), math.abs(z)) < HALF_FLAT then
				hub[i + 1] = h
			end
		end
		local rise = GRADE * ds
		for i = 2, n + 1 do
			ys[i] = math.max(ys[i], ys[i - 1] - rise)
		end
		for i = n, 1, -1 do
			ys[i] = math.max(ys[i], ys[i + 1] - rise)
		end
		-- the hub keeps its avenues, so the road leaves them at their height, cutting into the meadow where it must
		for i = 1, n + 1 do
			ys[i] = hub[i] or ys[i]
		end
		for i = 2, n + 1 do
			ys[i] = math.min(ys[i], ys[i - 1] + rise)
		end
		road.cum, road.ys, road.ds = cum, ys, ds
	end

	-- The graded height of road k at the point of its centreline nearest (x, z) (viaduct decks).
	function H.roadY(k: number, x: number, z: number): number
		local road = roads[k]
		local _, seg, u = nearPoly(road.poly, x, z, math.huge)
		return roadTarget(road, seg, u)
	end

	-- Misty ravines: a floor profile every 16 studs along the centreline (the ground less the depth, tapered to nothing
	-- over 260 studs at each end, smoothed), walls from 40% of the half width, a creek down the middle where it is level.
	local RAVINE_STEP = 16
	-- The floor follows the mountains over it, and water on a steep floor is a flat ribbon painted up a cliff. So the
	-- creek runs only where the floor is close to level for CREEK_RUN steps on end, and at the KEEP_WET points.
	local CREEK_GRADE = 0.3 -- rise over run
	local CREEK_RUN = 6
	local CREEK_REACH = 13 -- studs each way of a kept point (half a fall's sheet)
	local KEEP_WET = { Vector2.new(1650, 1155) } -- WorldVines' Mistfall crossing: who lets go of a vine lands in water
	for _, fall in W.FALLS do
		table.insert(KEEP_WET, fall.bottom)
	end
	local function creekSteps(poly: Poly, cum: { number }, ds: number, floor: { number }): { [number]: boolean }
		local kept: { [number]: boolean } = {}
		for _, p in KEEP_WET do
			local d, seg, u = nearPoly(poly, p.X, p.Y, 20)
			if d < 20 then
				local s = cum[seg] + u * (cum[seg + 1] - cum[seg])
				for i = (s - CREEK_REACH) // ds, (s + CREEK_REACH) // ds do
					kept[i + 1] = true
				end
			end
		end
		local wet: { [number]: boolean } = {}
		local first, hasKept = 1, false
		for i = 1, #floor do -- step i lies between floor[i] and floor[i + 1]; the last pass closes the last run
			if i < #floor and (kept[i] or math.abs(floor[i + 1] - floor[i]) <= CREEK_GRADE * ds) then
				hasKept = hasKept or kept[i] == true
				continue
			end
			if hasKept or i - first >= CREEK_RUN then
				for k = first, i - 1 do
					wet[k] = true
				end
			end
			first, hasKept = i + 1, false
		end
		return wet
	end
	local ravines = {}
	for _, rv in W.RAVINES do
		local poly = prep(rv.points, false)
		local cum = { 0 }
		for i = 1, poly.n - 1 do
			cum[i + 1] = cum[i] + math.sqrt((poly.xs[i + 1] - poly.xs[i]) ^ 2 + (poly.zs[i + 1] - poly.zs[i]) ^ 2)
		end
		local length = cum[poly.n]
		local n = math.ceil(length / RAVINE_STEP)
		local ds = length / n
		local floor: { number } = {}
		local seg = 1
		for i = 0, n do
			local s = i * ds
			while seg < poly.n - 1 and s > cum[seg + 1] do
				seg += 1
			end
			local u = math.clamp((s - cum[seg]) / (cum[seg + 1] - cum[seg]), 0, 1)
			local h = ground(lerp(poly.xs[seg], poly.xs[seg + 1], u), lerp(poly.zs[seg], poly.zs[seg + 1], u))
			floor[i + 1] = h - rv.depth * smooth(0, 260, s) * smooth(0, 260, length - s)
		end
		for _ = 1, 3 do
			local prev = table.clone(floor)
			for i = 2, n do
				floor[i] = (prev[i - 1] + 2 * prev[i] + prev[i + 1]) / 4
			end
		end
		table.insert(ravines, {
			id = rv.id,
			poly = poly,
			w2 = rv.width / 2,
			cum = cum,
			ds = ds,
			floor = floor,
			wet = creekSteps(poly, cum, ds, floor),
			length = length,
		})
	end
	H.ravines = ravines

	-- Ground height, liquid level (-1e9 when dry), liquid kind (0 none, 1 water, 2 lava), surface kind.
	function H.sample(x: number, z: number): (number, number, number, number)
		local h, liq, liqKind, surf = ground(x, z)
		h, surf = withRoads(x, z, h, surf, #roads)
		for _, rv in ravines do
			local d, seg, u = nearPoly(rv.poly, x, z, rv.w2 + 14)
			if d < rv.w2 + 14 then
				local t = (d + 12 * noise(x / 40 + 0.13, z / 40 + 0.57, 77.1)) / rv.w2
				if t < 1 then
					local s = rv.cum[seg] + u * (rv.cum[seg + 1] - rv.cum[seg])
					local f = s / rv.ds
					local i = math.min(math.floor(f), #rv.floor - 2)
					local floorY = lerp(rv.floor[i + 1], rv.floor[i + 2], f - i)
					local cut = lerp(floorY, h, smooth(0.4, 1, t))
					if cut < h - 0.5 then
						h = cut
						if t < 0.45 then
							surf = H.S_RAVINE
						end
						if t < 0.22 and rv.wet[i + 1] and smooth(0, 260, s) * smooth(0, 260, rv.length - s) > 0.5 then
							liq, liqKind = floorY + 2.5, H.WATER
						end
					end
				end
			end
		end
		if surf == 0 and H.forest(x, z) > 0.5 then
			surf = H.S_FOREST
		end
		if not valeFlat then
			h += Vale.lift(x, z, W)
		end
		return h, liq, liqKind, surf
	end

	-- Whether a foliage point is blocked: on a pad, a road or the hub, in liquid, or too steep (needs slope).
	function H.blocked(x: number, z: number, margin: number): boolean
		if math.max(math.abs(x), math.abs(z)) < HL.HALF + 20 then
			return true
		end
		for _, pad in pads do
			if (x - pad.x) ^ 2 + (z - pad.z) ^ 2 < (pad.r + margin) ^ 2 then
				return true
			end
		end
		for _, road in roads do
			if nearPoly(road.poly, x, z, road.w + margin) < road.w / 2 + margin then
				return true
			end
		end
		return false
	end

	-- Where a player lands when a pocket sends them back to the surface ruins (just south of the pad centre).
	function H.ruinsLanding(poi: Vector2): Vector3
		return Vector3.new(poi.X, (H.sample(poi.X, poi.Y + 30)) + 4, poi.Y + 30)
	end

	function H.circuitDistance(x: number, z: number): number
		return (nearPoly(circuit, x, z, 400))
	end

	-- For foliage and kit dressing: flat enough, dry, not hub / pad / road / the Golem's road, below the snow line.
	function H.open(x: number, z: number, margin: number): boolean
		if math.abs(x) > W.HALF - 80 or math.abs(z) > W.HALF - 80 or H.blocked(x, z, margin) then
			return false
		end
		for _, f in W.LANDMARKS do
			if (x - f.c.X) ^ 2 + (z - f.c.Y) ^ 2 < (f.r + margin) ^ 2 then
				return false
			end
		end
		for _, cave in Caves.CAVES do
			local mouth = Caves.mouth(cave)
			if (x - mouth.X) ^ 2 + (z - mouth.Z) ^ 2 < (50 + margin) ^ 2 then -- the open cut of WorldCaves
				return false
			end
		end
		local h, liq, _, surf = H.sample(x, z)
		if Plateau.weight(x, z) > 0.5 then -- the plateau grows its own few plants (Plateau builder)
			return false
		end
		if liq > h - 0.5 or h > 450 or H.circuitDistance(x, z) < 30 then
			return false
		end
		local hx = H.sample(x + 8, z)
		local hz = H.sample(x, z + 8)
		return math.abs(hx - h) <= 5 and math.abs(hz - h) <= 5
	end

	-- Foliage set of a point: the realm (Draconic grows ash, Solarian and the meadows the Dawn set).
	function H.biome(x: number, z: number): string
		local realm = H.realm(x, z)
		return if realm == "draconic"
			then "Ashfall"
			elseif realm == "sylvana" then "Sylvana"
			elseif realm == "noctis" then "Noctis"
			else "Dawn"
	end

	return H
end
