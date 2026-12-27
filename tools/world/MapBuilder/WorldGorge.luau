--!strict
-- Stone viaducts where a road crosses one of WorldLayout's misty ravines, and the ravines' floor mist. Each viaduct
-- is the landmark kit's arcade mesh (ServerStorage.LandmarkKit: the abyss aqueduct, or the Ashfall viaduct in
-- Draconic ground) stretched from the ravine floor to the road, under the kit's matching deck at the road's height.
-- The abyss arcade mesh holds only two thin courses (under the deck and 30 studs lower), no piers or arches, so this
-- builder gives it a body: a spandrel wall under the deck, stepped piers and round arches, each ravine to its own STYLE.
-- All of it is the castle's ashlar (Kit.masonry), the moss flat paint; the ground under both ends of a deck goes down
-- until no grass comes through it.
-- Mist emitters every MIST_STEP studs along each ravine floor are tagged ValleyMist. Run after WorldTerrain; safe to
-- re-run (rebuilds OpenWorld.Viaducts and OpenWorld.ValleyMist; removes the old OpenWorld.NoctisGorge).
local CollectionService = game:GetService("CollectionService")

local MIST_STEP = 120
local EDGE = 24 -- the deck reaches this far past each rim onto the road
local SINK = 8 -- the arcade's feet go this far under the ravine floor
local SEAT = 32 -- the stretch of a deck that can lie on the ground, from each end
local RES, LIFT = 4, 2 -- WorldTerrain's voxels: a column's surface is LIFT above its solid part

type Style = {
	stone: Color3,
	moss: Color3?, -- grows on the ledges and the parapets
	rise: number, -- how far under the spandrel the arches spring
	batter: number?, -- how far the buttresses of the piers on the floor stand out over the plinth
	piers: { { number } },
	parapets: { { number } },
}
-- piers: {along from the middle as a share of the arcade's half length, length}. Whatever the rhythm, piers cover the
-- shares -0.56, -0.33, 0.2 and 0.43, where the mesh's courses stop, so none stops in mid air.
-- parapets: {side, from, to (shares of the deck's half length), height}, coping on the deck's own kerbs, worn through
-- in places
local STYLE: { [string]: Style } = {
	SunderGorge = { -- heavy: buttressed piers and one wide round arch between the middle two
		stone = Color3.fromRGB(148, 142, 134), -- the warm grey of SurfaceArt's broken bridge beside it
		rise = 11,
		batter = 4.5,
		piers = { { -0.6, 8 }, { -0.28, 11 }, { 0.16, 12 }, { 0.475, 8 } },
		parapets = {
			{ 1, -0.94, -0.58, 1.8 },
			{ 1, -0.47, -0.08, 1.5 },
			{ 1, 0.02, 0.44, 1.9 },
			{ 1, 0.58, 0.94, 1.6 },
			{ -1, -0.94, -0.7, 1.5 },
			{ -1, -0.6, -0.17, 1.9 },
			{ -1, -0.06, 0.28, 1.6 },
			{ -1, 0.41, 0.94, 1.8 },
		},
	},
	Mistfall = { -- slender: five thin piers, narrow tall arches, moss on every ledge
		stone = Color3.fromRGB(130, 132, 122),
		moss = Color3.fromRGB(98, 118, 66),
		rise = 10,
		piers = { { -0.6, 7 }, { -0.3, 8 }, { -0.065, 6 }, { 0.175, 8 }, { 0.47, 8 } },
		parapets = {
			{ 1, -0.9, -0.3, 1.5 },
			{ 1, -0.2, 0.06, 1.9 },
			{ 1, 0.5, 0.94, 1.6 },
			{ -1, -0.94, -0.66, 1.9 },
			{ -1, -0.36, 0.3, 1.5 },
			{ -1, 0.38, 0.8, 1.8 },
		},
	},
	Hollowmere = { -- grand: a pair of piers, then one great arch; tall posts end the parapets
		stone = Color3.fromRGB(118, 128, 144),
		rise = 14,
		batter = 3,
		piers = { { -0.55, 7 }, { -0.34, 8 }, { 0.2, 9 }, { 0.47, 7 } },
		parapets = {
			{ 1, -0.92, -0.38, 1.6 },
			{ 1, -0.4, -0.36, 3 },
			{ 1, 0.18, 0.22, 3 },
			{ 1, 0.2, 0.92, 1.8 },
			{ -1, -0.92, -0.62, 1.8 },
			{ -1, -0.36, -0.32, 3 },
			{ -1, -0.34, 0.12, 1.6 },
			{ -1, 0.3, 0.88, 1.7 },
		},
	},
}
-- half an arch as wedges {share of its reach, share of its rise}: a steep one and a shallow one leave a round opening
local HAUNCH = { { 0.36, 1 }, { 0.85, 0.45 } }

local function tone(c: Color3, k: number): Color3
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end

-- The ground under a deck's ends: a terrain column that comes within 0.3 of the walking line goes down to where the road
-- lies before the deck, half a stud under it. Returns how many columns went down; a second run finds none.
local function seat(ea: Vector3, eb: Vector3, width: number): number
	local run = Vector3.new(eb.X - ea.X, 0, eb.Z - ea.Z)
	local dir, slope = run.Unit, (eb.Y - ea.Y) / run.Magnitude
	local reach, lowered = (SEAT + width) / 2 + RES, 0
	for _, middle in { SEAT / 2, run.Magnitude - SEAT / 2 } do
		local at = ea + dir * middle + Vector3.new(0, slope * middle, 0)
		local lo = Vector3.new(at.X - reach, at.Y - 12, at.Z - reach) // RES * RES
		local hi = (Vector3.new(at.X + reach, at.Y + 12, at.Z + reach) // RES + Vector3.one) * RES
		local region = Region3.new(lo, hi)
		local channels = workspace.Terrain:ReadVoxelChannels(region, RES, { "SolidMaterialIndex", "SolidOccupancy" })
		local ids, occ = channels.SolidMaterialIndex, channels.SolidOccupancy
		local before = lowered
		for i = 1, #occ do
			for k = 1, #occ[1][1] do
				local off = Vector3.new(lo.X + (i - 0.5) * RES - ea.X, 0, lo.Z + (k - 0.5) * RES - ea.Z)
				local along = off:Dot(dir)
				if math.abs(along - middle) > SEAT / 2 or (off - dir * along).Magnitude > width / 2 + RES then
					continue
				end
				local line, top, air = ea.Y + slope * along, -math.huge, ids[i][#occ[1]][k]
				for j, layer in occ[i] do
					if layer[k] > 0 then
						top = lo.Y + (j - 1 + layer[k]) * RES + LIFT
					end
				end
				if top <= line - 0.3 then
					continue
				end
				lowered += 1
				for j, layer in occ[i] do
					local fill = math.clamp((line - 0.5 - LIFT - lo.Y) / RES - (j - 1), 0, 1)
					if layer[k] > fill then
						layer[k], ids[i][j][k] = fill, if fill > 0 then ids[i][j][k] else air
					end
				end
			end
		end
		if lowered > before then
			workspace.Terrain:WriteVoxelChannels(region, RES, { SolidMaterialIndex = ids, SolidOccupancy = occ })
		end
	end
	return lowered
end

-- The body round the mesh arcade. ea and eb are the ends of the deck's walking line, ground the terrain height.
local function dress(
	Kit: any,
	model: Model,
	arc: BasePart,
	ea: Vector3,
	eb: Vector3,
	style: Style,
	ground: any,
	floorY: number
)
	local run = Vector3.new(eb.X - ea.X, 0, eb.Z - ea.Z)
	local mid, dir = (ea + eb) / 2, run.Unit
	local slope = (eb.Y - ea.Y) / run.Magnitude
	local frame = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(mid.X + dir.X, 0, mid.Z + dir.Z))
	local line = CFrame.lookAt(mid, eb) -- y = 0 is the walking surface, -Z runs toward eb
	local half = math.max(arc.Size.X, arc.Size.Z) / 2
	-- the mesh is 77.3 tall with its upper course from 70.2 up and its lower one from 44.4 to 46.8
	local scale = arc.Size.Y / 77.3
	local course = arc.CFrame.Y + (70.2 - 38.35) * scale
	local tie, bar = arc.CFrame.Y + (46.8 - 38.35) * scale, 2.4 * scale
	local top = mid.Y - 1.5 -- just inside the deck slab, under the walking surface
	local bottom = course - 1 - math.abs(slope) * half

	local function piece(
		name: string,
		size: Vector3,
		cf: CFrame,
		k: number,
		hit: boolean,
		wedge: boolean?,
		color: Color3?
	): BasePart
		local make = if wedge then Kit.wedge else Kit.part
		local p = make(model, name, size, cf, "HStone", hit)
		if color then -- moss
			p.Material, p.MaterialVariant, p.Color = Enum.Material.SmoothPlastic, "", tone(color, k)
		else
			Kit.masonry(p, tone(style.stone, k))
		end
		p.CastShadow = math.min(size.X, size.Y, size.Z) > 2.5
		return p
	end
	local function rock(s: number, x: number): number
		local q = frame * Vector3.new(x, 0, -s)
		return (ground(q.X, q.Z)) -- parentheses: sample returns more than the height
	end

	piece(
		"Spandrel",
		Vector3.new(18, top - bottom, half * 2),
		line * CFrame.new(0, (top + bottom) / 2 - mid.Y, 0),
		1,
		true
	)
	piece("StringCourse", Vector3.new(20.4, 1.5, half * 2), line * CFrame.new(0, -2.4, 0), 1.16, false)

	for i, pier in style.piers do
		local s, long = pier[1] * half, pier[2]
		local head = bottom + slope * s -- the spandrel's underside here
		local base = 24 + 2 * (style.batter or 0) -- the plinth's width; it carries the buttresses
		local corners = {}
		for _, a in { -long / 2 - 2, long / 2 + 2 } do
			for _, x in { -base / 2, base / 2 } do
				table.insert(corners, rock(s + a, x))
			end
		end
		table.sort(corners)
		local low = corners[1]
		local foot = low - 3
		-- a ledge goes only where three corners of the pier are clear of the rock: pressed into the cliff it is a shard
		local function clear(y: number): boolean
			return corners[3] < y
		end
		local function upright(
			name: string,
			x: number,
			y0: number,
			y1: number,
			z: number,
			k: number,
			hit: boolean,
			color: Color3?
		)
			piece(name, Vector3.new(x, y1 - y0, z), frame * CFrame.new(0, (y0 + y1) / 2, -s), k, hit, false, color)
		end
		local function moss(x: number, y: number, z: number) -- hangs over the ledge's edge, so it shows from the floor
			if style.moss then
				local cf = frame * CFrame.new(0, y - 0.3, -s + (if i % 2 == 0 then 1 else -1) * z * 0.12)
				piece("Moss", Vector3.new(x + 0.8, 1.6, z * 0.8), cf, 1, false, false, style.moss)
			end
		end

		-- a wide shaft up to the mesh's lower course, a narrower one on up the spandrel's face to the string course
		local waist = if clear(tie - bar) then tie else foot
		upright("Pier", 19.6, waist - 1, mid.Y + slope * s - 2.4, long, 0.94, true)
		if waist > foot then
			upright("Shaft", 22, foot, tie, long + 2.4, 0.86, true)
			upright("TieBand", 23.6, tie - bar - 0.2, tie + 0.2, long + 4, 1.16, false)
			moss(23.6, tie + 0.2, long + 4)
		end
		if low <= floorY + 12 and clear(low + 8) then
			local ledge = low + 8
			local knee = ledge + (tie - ledge) * 0.4 -- a second step
			upright("Shaft", 23.2, foot, knee, long + 3.8, 0.8, true)
			upright("Plinth", base, foot, ledge, long + 5.4, 0.7, true)
			upright("WetBand", base + 0.8, foot, low + 2.6, long + 6.2, 0.52, false, style.moss)
			moss(base, ledge, long + 5.4)
			if style.batter then
				upright("Course", 24, knee - 0.7, knee + 0.5, long + 4.6, 1.08, false)
				local deep, high = style.batter + 1, tie - bar - ledge + 1
				for _, side in { -1, 1 } do
					local at = frame * Vector3.new(side * (10 + deep / 2), tie - bar - high / 2, -s)
					local cf = CFrame.lookAt(at, at + frame.RightVector * side)
					piece("Buttress", Vector3.new(long * 0.6, high, deep), cf, 0.92, true, true)
				end
			end
		end
		if clear(head - style.rise) then
			upright("Impost", 21, head - style.rise - 1.4, head - style.rise + 0.4, long + 1.6, 1.16, false)
		end

		-- half an arch each way: to the middle of the bay, or at the ends to where the rock meets the spandrel
		for _, way in { -1, 1 } do
			local edge = s + way * long / 2
			local beside = style.piers[i + way]
			local reach = 0
			if beside then
				reach = (math.abs(beside[1] * half - s) - (long + beside[2]) / 2) / 2
			else
				while reach < 30 do
					local at = edge + way * reach
					if math.min(rock(at, -9), rock(at, 9)) > bottom + slope * at then
						break
					end
					reach += 1
				end
			end
			if reach < 2 then
				continue
			end
			local rise = math.min(style.rise, reach * 1.8)
			local facing = CFrame.Angles(0, if way == 1 then 0 else math.pi, 0) * CFrame.Angles(0, 0, math.pi)
			for j, cut in HAUNCH do
				-- backs and tops half a stud inside the pier and the spandrel; the slope keeps its share of the rise
				local free = cut[1] * reach
				local wide = free + 0.5
				local high = cut[2] * rise * wide / free + 0.5
				local y = bottom - mid.Y + 0.5 - high / 2
				-- the pier is upright and the spandrel leans with the road: find the pier's face along the lean
				local face = line:PointToObjectSpace(frame * Vector3.new(0, mid.Y + y + slope * edge, -edge)).Z
				local at = line * CFrame.new(0, y, face - way * (free - 0.5) / 2)
				piece("Haunch", Vector3.new(18.6 - 0.2 * j, high, wide), at * facing, 1, false, true)
			end
			if beside and way == 1 and reach > 10 then
				local at = line * CFrame.new(0, bottom - mid.Y + 0.8, -edge - reach)
				piece("Keystone", Vector3.new(20.4, 3.6, 3), at, 1.16, false)
			end
		end
	end

	-- solid, like the deck they stand on; 12.25 from the middle, so clear of the road's 10
	local deckHalf = run.Magnitude / 2
	for _, way in { -1, 1 } do -- a post on each corner, so the road goes in through something and the kerbs have an end
		for _, side in { -1, 1 } do
			local foot = line * Vector3.new(side * 13.6, 0, way * (deckHalf - 1.4))
			piece(
				"EndPost",
				Vector3.new(2.7, 9, 2.7),
				CFrame.new(foot + Vector3.yAxis * 2.5) * frame.Rotation,
				1.08,
				true
			)
		end
		-- a sill across the road where the deck starts, between the posts: it hides the mesh's rounded lip
		piece("Threshold", Vector3.new(30.2, 1.6, 4.5), line * CFrame.new(0, -0.7, way * (deckHalf + 0.75)), 1.08, true)
	end
	for i, p in style.parapets do
		local side, from, to, high = p[1], p[2] * deckHalf, p[3] * deckHalf, p[4]
		local cf = line * CFrame.new(side * 13.1, 1.95 + high / 2, -(from + to) / 2) -- the kerb's top is 2.25 up
		piece("Parapet", Vector3.new(1.7, high, to - from), cf, 1.16, true)
		if style.moss and i % 2 == 1 then
			local cap = cf * CFrame.new(0, high / 2 + 0.1, (to - from) * 0.1 * side)
			piece("Moss", Vector3.new(2, 0.5, (to - from) * 0.7), cap, 1, false, false, style.moss)
		end
	end
end

local function cross(
	ax: number,
	az: number,
	bx: number,
	bz: number,
	cx: number,
	cz: number,
	dx: number,
	dz: number
): number?
	local rx, rz, sx, sz = bx - ax, bz - az, dx - cx, dz - cz
	local den = rx * sz - rz * sx
	if math.abs(den) < 1e-9 then
		return nil
	end
	local t = ((cx - ax) * sz - (cz - az) * sx) / den
	local u = ((cx - ax) * rz - (cz - az) * rx) / den
	return if t > 0 and t < 1 and u > 0 and u < 1 then t else nil
end

return function(Kit: any): string
	local H = require(script.Parent.WorldHeight)(Kit)
	local W = Kit.shared("WorldLayout")
	local area = Kit.area("OpenWorld", "jackon-jn")
	local kit = (game:GetService("ServerStorage") :: any).LandmarkKit
	for _, name in { "NoctisGorge", "Viaducts", "ValleyMist" } do
		local old = area:FindFirstChild(name)
		if old then
			old:Destroy() -- only this builder's parts
		end
	end

	-- arcade body (long along X or Z) and deck (long along Z) per realm
	local function meshes(realm: string): (BasePart, boolean, BasePart)
		if realm == "draconic" then
			return kit.cinder.AshViaduct_Basalt, false, kit.cinder.DeckAshViaduct_Basalt
		elseif realm == "noctis" then
			return kit.abyss.AbyAqueductA_DarkStone, true, kit.noctis.DeckNocBridgeS_DarkStone
		end
		return kit.abyss.AbyAqueduct_Stone, true, kit.solarian.DeckSolViaduct_Marble
	end

	local viaducts = Kit.folder(area, "Viaducts")
	local built: { string } = {}
	local lowered = 0
	for k, road in W.ROADS do
		for r, rv in H.ravines do
			local rp = W.RAVINES[r].points
			for i = 1, #road.points - 1 do
				local a, b = road.points[i], road.points[i + 1]
				for j = 1, #rp - 1 do
					local t = cross(a.X, a.Y, b.X, b.Y, rp[j].X, rp[j].Y, rp[j + 1].X, rp[j + 1].Y)
					if not t then
						continue
					end
					local p = a + (b - a) * t
					local dir = (b - a).Unit
					local span = 2 * (rv.w2 + EDGE)
					-- the deck runs from the road's graded height at one end to the other's, so neither end steps
					local qa, qb = p - dir * (span / 2), p + dir * (span / 2)
					local ea = Vector3.new(qa.X, H.roadY(k, qa.X, qa.Y) + 0.5, qa.Y)
					local eb = Vector3.new(qb.X, H.roadY(k, qb.X, qb.Y) + 0.5, qb.Y)
					local deckY = (ea.Y + eb.Y) / 2
					local floorY = math.huge
					for s = -span / 2, span / 2, 8 do
						local q = p + dir * s
						floorY = math.min(floorY, (H.sample(q.X, q.Y)))
					end
					local body, alongX, deck = meshes(H.realm(p.X, p.Y))
					local model = Kit.model(viaducts, `{rv.id}_Road{k}`)
					local frame = CFrame.lookAt(Vector3.new(p.X, 0, p.Y), Vector3.new(p.X + dir.X, 0, p.Y + dir.Y))
					local width = road.width + 8
					local d = deck:Clone()
					d.Name = "Deck"
					d.Anchored = true
					d.Size = Vector3.new(width, 4, (eb - ea).Magnitude)
					d.CFrame = CFrame.lookAt((ea + eb) / 2, eb) * CFrame.new(0, -2, 0)
					d.Parent = model
					-- the mesh's walking surface sits under its box top: lift it by the measured gap
					local only = RaycastParams.new()
					only.FilterType = Enum.RaycastFilterType.Include
					only.FilterDescendantsInstances = { d }
					local hit = workspace:Raycast(Vector3.new(p.X, deckY + 40, p.Y), Vector3.new(0, -80, 0), only)
					if hit then
						d.CFrame += Vector3.new(0, deckY - hit.Position.Y, 0)
					end
					local top, bottom = math.min(ea.Y, eb.Y) - 4, floorY - SINK
					local arc = body:Clone()
					arc.Name = "Arcade"
					arc.Anchored = true
					arc.Size = if alongX
						then Vector3.new(span - 8, top - bottom, width - 4)
						else Vector3.new(width - 4, top - bottom, span - 8)
					arc.CFrame = frame * (if alongX then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
						+ Vector3.new(0, (top + bottom) / 2, 0)
					arc.Parent = model
					lowered += seat(ea, eb, width)
					local style = STYLE[rv.id]
					if style and body == kit.abyss.AbyAqueduct_Stone then -- the other realms' meshes have their own piers
						Kit.masonry(arc, style.stone)
						Kit.masonry(d, tone(style.stone, 0.95)) -- a shade under its parapets
						dress(Kit, model, arc, ea, eb, style, H.sample, floorY)
					end
					model:SetAttribute("Road", k)
					model:SetAttribute("Ravine", rv.id)
					table.insert(
						built,
						`{rv.id}/road{k} deck {math.round(ea.Y)}..{math.round(eb.Y)} floor {math.round(floorY)}`
					)
					Kit.flush(1)
				end
			end
		end
	end

	-- floor mist: a still, invisible anchor every MIST_STEP studs along the full-depth stretch of each ravine
	local mistFolder = Kit.folder(area, "ValleyMist")
	local mists = 0
	for _, rv in H.ravines do
		local poly = rv.poly
		for s = 260, rv.length - 260, MIST_STEP do
			local seg = 1
			while seg < poly.n - 1 and s > rv.cum[seg + 1] do
				seg += 1
			end
			local u = (s - rv.cum[seg]) / (rv.cum[seg + 1] - rv.cum[seg])
			local x = poly.xs[seg] + (poly.xs[seg + 1] - poly.xs[seg]) * u
			local z = poly.zs[seg] + (poly.zs[seg + 1] - poly.zs[seg]) * u
			local floorY = rv.floor[math.floor(s / rv.ds) + 1]
			local m = Instance.new("Part")
			m.Name = `{rv.id}Mist`
			m.Anchored, m.CanCollide, m.CanQuery, m.CanTouch, m.CastShadow = true, false, false, false, false
			m.Transparency = 1
			m.Size = Vector3.new(rv.w2, 1, MIST_STEP * 0.8)
			m.CFrame = CFrame.lookAt(
				Vector3.new(x, floorY + 4, z),
				Vector3.new(poly.xs[seg + 1], floorY + 4, poly.zs[seg + 1])
			)
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(214, 220, 232))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 24), NumberSequenceKeypoint.new(1, 46) })
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.3, 0.7),
				NumberSequenceKeypoint.new(0.7, 0.8),
				NumberSequenceKeypoint.new(1, 1),
			})
			e.Lifetime = NumberRange.new(12, 16)
			e.Rate = 1.5
			e.Speed = NumberRange.new(0.5, 1.5)
			e.SpreadAngle = Vector2.new(60, 60)
			e.Acceleration = Vector3.new(0, 0.8, 0)
			e.RotSpeed = NumberRange.new(-6, 6)
			e.LightInfluence = 1
			e.Parent = m
			CollectionService:AddTag(m, "ValleyMist")
			m.Parent = mistFolder
			mists += 1
		end
	end
	return `{#built} viaducts ({table.concat(built, ", ")}), {Kit.tally(viaducts)}; {lowered} columns of ground lowered `
		.. `under their decks; {mists} ValleyMist emitters`
end
