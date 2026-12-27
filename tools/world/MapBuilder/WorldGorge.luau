--!strict
-- Stone viaducts where a road crosses one of WorldLayout's misty ravines, and the ravines' floor mist. Each viaduct
-- is the landmark kit's arcade mesh (ServerStorage.LandmarkKit: the abyss aqueduct, or the Ashfall viaduct in
-- Draconic ground) stretched from the ravine floor to the road, under the kit's matching deck at the road's height.
-- The abyss arcade mesh holds only two thin courses (under the deck and 30 studs lower), no piers or arches, so this
-- builder gives it a body: a spandrel wall under the deck on four piers, in one aged stone tone per ravine.
-- Mist emitters every MIST_STEP studs along each ravine floor are tagged ValleyMist. Run after WorldTerrain; safe to
-- re-run (rebuilds OpenWorld.Viaducts and OpenWorld.ValleyMist; removes the old OpenWorld.NoctisGorge).
local CollectionService = game:GetService("CollectionService")

local MIST_STEP = 120
local EDGE = 24 -- the deck reaches this far past each rim onto the road
local SINK = 8 -- the arcade's feet go this far under the ravine floor

local STONE: { [string]: Color3 } = {
	SunderGorge = Color3.fromRGB(148, 142, 134), -- the warm grey of SurfaceArt's broken bridge beside it
	Mistfall = Color3.fromRGB(116, 128, 112),
	Hollowmere = Color3.fromRGB(118, 128, 144),
}
-- {along from the middle as a share of the arcade's half length, length}: the two inner pairs of edges cover the
-- ends of the mesh's courses, so no course stops in mid air
local PIERS = { { -0.59, 8 }, { -0.29, 10 }, { 0.17, 11 }, { 0.47, 8 } }
-- {side, from, to (shares of the deck's half length), height}: coping on the deck's own kerbs, worn through in places
local PARAPETS = {
	{ 1, -0.94, -0.58, 1.8 },
	{ 1, -0.47, -0.08, 1.5 },
	{ 1, 0.02, 0.44, 1.9 },
	{ 1, 0.58, 0.94, 1.6 },
	{ -1, -0.94, -0.7, 1.5 },
	{ -1, -0.6, -0.17, 1.9 },
	{ -1, -0.06, 0.28, 1.6 },
	{ -1, 0.41, 0.94, 1.8 },
}

local function paint(p: BasePart, color: Color3, k: number)
	p.Material, p.MaterialVariant = Enum.Material.SmoothPlastic, ""
	p.Color = Color3.new(math.min(color.R * k, 1), math.min(color.G * k, 1), math.min(color.B * k, 1))
end

-- The body round the mesh arcade. ea and eb are the ends of the deck's walking line, ground the terrain height.
local function dress(
	Kit: any,
	model: Model,
	arc: BasePart,
	ea: Vector3,
	eb: Vector3,
	stone: Color3,
	ground: any,
	floorY: number
)
	local run = Vector3.new(eb.X - ea.X, 0, eb.Z - ea.Z)
	local mid, dir = (ea + eb) / 2, run.Unit
	local slope = (eb.Y - ea.Y) / run.Magnitude
	local frame = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(mid.X + dir.X, 0, mid.Z + dir.Z))
	local line = CFrame.lookAt(mid, eb) -- y = 0 is the walking surface, -Z runs toward eb
	local half = math.max(arc.Size.X, arc.Size.Z) / 2
	-- the mesh is 77.3 tall with its upper course from 70.2 up
	local course = arc.CFrame.Y + (70.2 - 38.35) * arc.Size.Y / 77.3
	local top = mid.Y - 1.5 -- just inside the deck slab, under the walking surface
	local bottom = course - 1 - math.abs(slope) * half

	local function piece(name: string, size: Vector3, cf: CFrame, k: number, hit: boolean, wedge: boolean?): BasePart
		local make = if wedge then Kit.wedge else Kit.part
		local p = make(model, name, size, cf, "HStone", hit)
		paint(p, stone, k)
		p.CastShadow = math.min(size.X, size.Y, size.Z) > 2.5
		return p
	end

	piece(
		"Spandrel",
		Vector3.new(18, top - bottom, half * 2),
		line * CFrame.new(0, (top + bottom) / 2 - mid.Y, 0),
		1,
		true
	)
	piece("StringCourse", Vector3.new(20.4, 1.5, half * 2), line * CFrame.new(0, -2.4, 0), 1.16, false)

	for _, pier in PIERS do
		local s, long = pier[1] * half, pier[2]
		local head = bottom + slope * s + 1 -- the spandrel's underside here, overlapped by a stud
		local low = math.huge
		for _, a in { -long / 2 - 2, long / 2 + 2 } do
			for _, x in { -12, 12 } do
				local q = frame * Vector3.new(x, 0, -s - a)
				low = math.min(low, (ground(q.X, q.Z))) -- parentheses: sample returns more than the height
			end
		end
		local foot = low - 3
		local function upright(name: string, x: number, y0: number, y1: number, z: number, k: number, hit: boolean)
			piece(name, Vector3.new(x, y1 - y0, z), frame * CFrame.new(0, (y0 + y1) / 2, -s), k, hit)
		end
		upright("Pier", 20, foot, head, long, 0.95, true)
		if low <= floorY + 12 then -- a pier up on the ravine wall runs into the rock and has no foot to show
			upright("Plinth", 23.6, foot, low + 8, long + 3.6, 0.78, true)
			upright("WetBand", 24.4, foot, low + 2.6, long + 4.4, 0.52, false)
		end
		upright("Impost", 21.4, head - 2.2, head - 0.4, long + 2, 1.16, false)
		-- a stepped shoulder each way under the spandrel, so the bays read as arches
		for _, way in { -1, 1 } do
			local wide, high = math.min(long * 0.7, 6.5), 9
			local at = frame * Vector3.new(0, head - 2.2 - high / 2, -s - way * (long + wide) / 2)
			local facing = CFrame.lookAt(at, at + dir * way) * CFrame.Angles(0, 0, math.pi)
			piece("Shoulder", Vector3.new(18, high, wide), facing, 0.9, false, true)
		end
	end

	local deckHalf = run.Magnitude / 2
	for _, p in PARAPETS do
		local side, from, to, high = p[1], p[2] * deckHalf, p[3] * deckHalf, p[4]
		local cf = line * CFrame.new(side * 13.1, 1.95 + high / 2, -(from + to) / 2) -- the kerb's top is 2.25 up
		piece("Parapet", Vector3.new(1.7, high, to - from), cf, 1.16, false)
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
					local stone = STONE[rv.id]
					if stone and body == kit.abyss.AbyAqueduct_Stone then -- the other realms' meshes have their own piers
						paint(arc, stone, 1)
						paint(d, stone, 1.1)
						dress(Kit, model, arc, ea, eb, stone, H.sample, floorY)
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
	return `{#built} viaducts ({table.concat(built, ", ")}), {Kit.tally(viaducts)}; {mists} ValleyMist emitters`
end
