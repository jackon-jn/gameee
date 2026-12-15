--!strict
-- The pure terrain model of the 12,288 stud overworld (Edit-mode builders only): H.sample(x, z) gives the ground
-- height, the liquid level and kind, and a surface kind from WorldLayout (pads, chasm, lakes, rivers, pond, roads)
-- and HubLayout (the village hillside and the mountain north of it, its stream and pond).
-- WorldTerrain writes voxels from it and WorldFoliage / WorldWaystones read it, so they agree. No instances here.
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
	local H: any = { WATER = 1, LAVA = 2 }
	-- surface kinds
	H.S_PLAIN, H.S_ROAD, H.S_FOREST, H.S_BASALT, H.S_CRACKED, H.S_SAND, H.S_MUD, H.S_SNOW = 0, 1, 2, 3, 4, 5, 6, 7
	local HALF_FLAT = HL.HALF + 10

	local circuit = prep(W.GOLEM.circuit, true)
	local roads: { { poly: Poly, w: number } } = {}
	for _, road in W.ROADS do
		table.insert(roads, { poly = prep(road.points, false), w = road.width })
	end

	-- Raw ground of the open world: 0 in the hub square, gentle Dawn Meadow, hills, ridges toward the edge, mountains
	-- outside the seal. Pads, lakes and rivers take their heights from it; H.sample adds HubLayout.groundY (the
	-- village hillside and its mountain), which is 0 wherever they are.
	local function baseRaw(x: number, z: number): number
		local sq = math.max(math.abs(x), math.abs(z))
		local amp: number
		if sq <= HALF_FLAT then
			return 0
		elseif sq < 1500 then
			amp = lerp(0, 7, smooth(HALF_FLAT, 1500, sq))
		elseif sq < 3000 then
			amp = lerp(7, 42, smooth(1500, 3000, sq))
		else
			amp = lerp(42, 90, smooth(3000, 5000, sq))
		end
		local cd = nearPoly(circuit, x, z, 320)
		local walk = 0.2 + 0.8 * smooth(80, 300, cd) -- the Golem's road stays gentle
		local hills = fbm(x / 900 + 0.31, z / 900 - 0.17, 11.3) + 0.35 * fbm(x / 260 + 0.7, z / 260 + 0.2, 4.1)
		local h = amp * walk * (hills + 0.3)
		local ridge = 1 - math.abs(fbm(x / 1500 + 0.45, z / 1500 + 0.63, 21.7))
		h += ridge * ridge * ridge * smooth(3600, 5600, sq) * 230
		h += smooth(5500, 6144, sq) * (320 + 220 * (fbm(x / 700 + 0.2, z / 700 + 0.9, 33.3) * 0.5 + 0.5))
		return h * smooth(HALF_FLAT, HALF_FLAT + 120, sq) -- a few studs of blend so the hub edge has no step
	end
	H.baseRaw = baseRaw

	local pads = {}
	for _, pad in W.PADS do
		table.insert(
			pads,
			{ x = pad.c.X, z = pad.c.Y, r = pad.r, blend = pad.blend, y = baseRaw(pad.c.X, pad.c.Y) + pad.raise }
		)
	end
	H.pads = pads

	local chasm = W.CHASM
	local chasmRef = baseRaw(chasm.c.X, chasm.c.Y) + 45 -- the island top
	H.lavaY = chasmRef - chasm.lavaDepth

	local lakes = {}
	for _, lake in W.LAKES do
		table.insert(
			lakes,
			{ x = lake.c.X, z = lake.c.Y, r = lake.r, depth = lake.depth, level = baseRaw(lake.c.X, lake.c.Y) - 3 }
		)
	end
	H.lakes = lakes

	local rivers = {}
	for _, river in W.RIVERS do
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
		table.insert(
			rivers,
			{ poly = prep(river.points, false), w2 = river.width / 2, depth = river.depth, levels = levels }
		)
	end
	-- the village stream carries its own water levels (from HubLayout.groundY)
	local stream = HL.STREAM
	table.insert(
		rivers,
		{ poly = prep(stream.points, false), w2 = stream.width / 2, depth = stream.depth, levels = stream.levels }
	)
	H.rivers = rivers

	local pond, islet = HL.POND, HL.POND_ISLET
	local pondY = HL.groundY(pond.c.X, pond.c.Y) -- the pond's heights are measured from its own ground

	-- Forest density 0..1 (materials and foliage): noise patches plus the SW forest around the well.
	function H.forest(x: number, z: number): number
		local sq = math.max(math.abs(x), math.abs(z))
		if sq < 700 then
			return 0
		end
		local patches = smooth(0.05, 0.4, fbm(x / 1100 + 0.13, z / 1100 + 0.57, 41.9))
		local wx, wz = x - W.POI.wellHouse.X, z - W.POI.wellHouse.Y
		local sw = 1 - smooth(450, 1100, math.sqrt(wx * wx + wz * wz))
		return math.clamp(math.max(patches * 0.8, sw), 0, 1) * smooth(700, 1300, sq)
	end

	-- Ground height, liquid level (-1e9 when dry), liquid kind (0 none, 1 water, 2 lava), surface kind.
	function H.sample(x: number, z: number): (number, number, number, number)
		local h = baseRaw(x, z) + HL.groundY(x, z)
		local liq, liqKind, surf = -1e9, 0, 0

		for _, pad in pads do
			local dx, dz = x - pad.x, z - pad.z
			local reach = pad.r + pad.blend
			if dx * dx + dz * dz < reach * reach then
				h = lerp(h, pad.y, 1 - smooth(pad.r, reach, math.sqrt(dx * dx + dz * dz)))
			end
		end

		local cx, cz = x - chasm.c.X, z - chasm.c.Y
		local cd2 = cx * cx + cz * cz
		if cd2 < (chasm.mid + chasm.half + 160) ^ 2 then
			local cd = math.sqrt(cd2)
			local off = math.abs(cd - chasm.mid)
			if off < chasm.half + 40 then
				local w = 1 - smooth(chasm.half - 25, chasm.half + 40, off)
				h = lerp(h, chasmRef - chasm.depth, w)
				if w > 0.02 then
					surf = if h < H.lavaY + 10 then H.S_CRACKED else H.S_BASALT
				end
				if h < H.lavaY then
					liq, liqKind = H.lavaY, 2
				end
			elseif cd > chasm.mid - chasm.half - 120 and cd < chasm.mid + chasm.half + 160 then
				surf = H.S_BASALT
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
					liq, liqKind = math.max(liq, lvl), 1
				end
				if t < 1.7 then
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

		if surf == 0 or surf == H.S_BASALT then
			for _, road in roads do
				local d = nearPoly(road.poly, x, z, road.w)
				if d < road.w / 2 then
					surf = H.S_ROAD
					break
				end
			end
		end
		if surf == 0 and H.forest(x, z) > 0.5 then
			surf = H.S_FOREST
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

	return H
end
