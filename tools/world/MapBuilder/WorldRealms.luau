--!strict
-- The sky isles, the underworld's gate in the Draconic hillside and the underworld itself (docs/MVP-SPEC.md, Realms
-- above and below), as a walkable greybox. Places and sizes come from shared/Realms; the updrafts are the client's.
-- Run: require(...MapBuilder:Clone())("WorldRealms") or with one of "isles", "gate", "under". Safe to re-run: it
-- rebuilds only its own areas Map.HalcyonIsles, Map.EmbermawGate and Map.Embermaw. Changes no terrain.
local V2, V3 = Vector2.new, Vector3.new
local FIRE = Color3.fromRGB(255, 140, 70)
local SUN = Color3.fromRGB(255, 226, 170)
local GATE = Vector2.new(-2100, -3168) -- the mountain rises north of here; the way in faces south (+Z)

local function fresh(Kit: any, name: string): Folder
	local area = Kit.area(name, "jackon-jn")
	assert(area:GetAttribute("Owner") == "jackon-jn", `{name} belongs to someone else`)
	Kit.clear(area)
	return area
end

-- A cel flame (MapBuilder/Hearth) on a hidden ball: a bare Neon ball reads as a light bulb.
local function burn(flame: BasePart, size: number)
	(require :: any)(script.Parent.Hearth).flame(flame, size)
	flame.Transparency = 1
end

local function brazier(Kit: any, model: Instance, at: Vector3, stone: string, color: Color3, bright: number)
	Kit.column(model, "Brazier", at, 5, 3.5, stone)
	local flame = Kit.ball(model, "Flame", at + V3(0, 6, 0), 2.6, "Firelight", false)
	Kit.light(flame, color, 60, bright)
	Kit.tag(flame, "AmbientLoop", { Loop = "FireLoop", Range = 50 })
	burn(flame, 8)
end

local function paint(part: BasePart, material: Enum.Material, variant: string, color: Color3)
	part.Material, part.MaterialVariant, part.Color = material, variant, color
end

-- Takes WorldFoliage's plants out of a box (a rerun of WorldFoliage puts them back: run this builder after it).
local function clearFoliage(at: Vector3, size: Vector3)
	local open = workspace:FindFirstChild("Map") and (workspace :: any).Map:FindFirstChild("OpenWorld")
	local clusters = open and open:FindFirstChild("FoliageClusters")
	if not clusters then
		return
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { clusters }
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(at), size, params) do
		local plant: Instance? = part
		while plant and plant.Parent and plant.Parent.Parent ~= clusters do
			plant = plant.Parent
		end
		if plant and plant.Parent then
			plant:Destroy()
		end
	end
end

local function tablet(Kit: any, model: Instance, at: Vector3, facing: Vector3, stone: string, page: string)
	local mid = at + V3(0, 3.5, 0)
	local slab = Kit.part(model, "Tablet", V3(5, 7, 1.2), CFrame.lookAt(mid, mid + facing), stone)
	Kit.tag(slab, "Readable", { Page = page })
end

-- The same chest as WorldSea's: a body, and a lid that swings on its Hinge. `facing` is the side it opens to.
local function chest(Kit: any, area: Instance, spec: any)
	local model = Kit.model(area, spec.id)
	local at = CFrame.lookAt(spec.at, spec.at + spec.facing)
	local body = Kit.part(model, "Body", V3(4, 2.4, 2.6), at * CFrame.new(0, 1.2, 0), "HTimber", true)
	local lid = Kit.part(model, "Lid", V3(4, 0.9, 2.6), at * CFrame.new(0, 2.85, 0), "HTimber", true)
	for _, dx in { -1.3, 1.3 } do
		Kit.part(model, "Band", V3(0.4, 3.4, 2.7), at * CFrame.new(dx, 1.7, 0), "HGold", false)
	end
	lid:SetAttribute("Hinge", V3(0, 0.45, 1.3))
	model.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Chest"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	Kit.tag(model, "SeaChest", { ChestId = spec.id })
end

local function chestOf(R: any, id: string): any
	for _, spec in R.CHESTS do
		if spec.id == id then
			return spec
		end
	end
	error(`WorldRealms: no chest {id}`)
end

-- The place's grass, sand and rock overrides darken a part: grass gets a colour bright enough to carry it (plain
-- plastic shone in the firelight), the cliffs use marble.
local GRASS = Color3.fromRGB(205, 255, 150)
local CLIFF = Color3.fromRGB(214, 200, 176)
local GOLD_LEAF = Color3.fromRGB(236, 190, 96)

-- A round isle: a grass top over tapering rock. With a hole it is a ring of blocks.
local function isle(Kit: any, model: Instance, at: Vector2, y: number, radius: number, hole: number?)
	local layers = {
		{ share = 1, down = 0, thick = 6 },
		{ share = 0.86, down = 6, thick = 14 },
		{ share = 0.62, down = 20, thick = 20 },
		{ share = 0.36, down = 40, thick = 24 },
	}
	for i, layer in layers do
		local down, thick = layer.down, layer.thick
		local function finish(part: BasePart)
			if i == 1 then
				paint(part, Enum.Material.Grass, "", GRASS)
			else
				paint(part, Enum.Material.Marble, "Aev_WeatheredMarble", CLIFF)
			end
		end
		local r = radius * layer.share
		if not hole then
			finish(Kit.disc(model, "Isle", at, y - down, r * 2, thick, "Marble"))
			continue
		end
		if r < hole + 6 then
			break
		end
		for k = 1, 12 do
			local turn = CFrame.Angles(0, k * math.pi / 6, 0)
			-- neighbours sit a hair apart in height, so the overlapping tops never flicker
			local top = y - down - (k % 4) * 0.05
			local size = V3(2 * r * math.tan(math.pi / 12), thick, r - hole)
			local place = CFrame.new(at.X, top - thick / 2, at.Y) * turn * CFrame.new(0, 0, (r + hole) / 2)
			finish(Kit.part(model, "Isle", size, place, "Marble"))
		end
	end
end

local function isles(Kit: any, R: any): string
	local area = fresh(Kit, "HalcyonIsles")
	local by: { [string]: any } = {}
	for _, spec in R.ISLES do
		by[spec.id] = spec
		local model = Kit.model(area, spec.id)
		if spec.hole then
			model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- a fast rider must never outrun its ground
		end
		isle(Kit, model, spec.at, spec.y, spec.radius, spec.hole)
		Kit.flush(40)
	end

	-- landing: a marble kerb round the hole and an arch that frames the temple
	local landing, temple = by.Landing, by.Temple
	local from, to = V3(landing.at.X, landing.y, landing.at.Y), V3(temple.at.X, temple.y, temple.at.Y)
	local flat = V3(to.X - from.X, 0, to.Z - from.Z)
	local dir = flat.Unit
	local side = dir:Cross(Vector3.yAxis)
	local start = Kit.model(area, "LandingRuins")
	for i = 1, 12 do
		if i % 3 ~= 0 then -- gaps to walk through
			local place = CFrame.new(from) * CFrame.Angles(0, i * math.pi / 6, 0) * CFrame.new(0, 0.6, landing.hole + 5)
			Kit.part(start, "Kerb", V3(12, 1.2, 2), place, "HMarble")
		end
	end
	for s = -1, 1, 2 do
		Kit.column(start, "Pillar", from + dir * 72 + side * (s * 13), 30, 5, "HMarble")
		brazier(Kit, start, from + dir * 60 + side * (s * 24), "HMarble", SUN, 2)
	end
	local lintel = CFrame.lookAt(from + dir * 72 + V3(0, 32, 0), from + dir * 172 + V3(0, 32, 0))
	Kit.part(start, "Lintel", V3(36, 4, 6), lintel, "HMarble")
	Kit.part(start, "LintelTrim", V3(37, 0.8, 7), lintel * CFrame.new(0, -2, 0), "HGold")
	tablet(Kit, start, from + dir * 50 + side * 34, -dir, "HMarble", "LoreHalcyon")

	-- the bridge, rim to rim
	local a, b = from + dir * (landing.radius - 6), to - dir * (temple.radius - 6)
	local span = (b - a).Magnitude
	local bridge = Kit.model(area, "Bridge")
	local frame = CFrame.lookAt((a + b) / 2, b)
	Kit.part(bridge, "Deck", V3(16, 3, span), frame * CFrame.new(0, -1.3, 0), "Marble")
	for s = -1, 1, 2 do
		Kit.part(bridge, "Rail", V3(1.4, 3, span), frame * CFrame.new(s * 7.6, 1.5, 0), "HMarble")
	end
	for i = 1, 5 do
		local rib = frame * CFrame.new(0, -9, (i / 6 - 0.5) * span)
		Kit.part(bridge, "Rib", V3(12, 14, 5), rib, "HMarble")
	end

	-- temple of light: three steps, a ring of columns under a gilded ring, an altar with the only lamp
	local hall = Kit.model(area, "TempleOfLight")
	for i, r in { 64, 58, 52 } do
		Kit.disc(hall, "Step", temple.at, temple.y + i * 1.2, r * 2, 1.4, "Marble")
	end
	local floorY = temple.y + 3.6
	for i = 1, 12 do
		local turn = CFrame.Angles(0, i * math.pi / 6 + math.pi / 12, 0)
		local spot = (CFrame.new(to.X, floorY, to.Z) * turn * CFrame.new(0, 0, 44)).Position
		local broken = i == 4 or i == 9
		Kit.column(hall, "Column", spot, if broken then 17 else 40, 6, "HMarble")
		if not broken then
			local beam = CFrame.new(to.X, floorY + 42, to.Z) * CFrame.Angles(0, i * math.pi / 6, 0)
			if i ~= 5 and i ~= 10 and i ~= 1 then
				Kit.part(hall, "Beam", V3(27, 4, 6), beam * CFrame.new(0, 0, 43), "HMarble")
				Kit.part(hall, "BeamTrim", V3(27, 0.8, 7), beam * CFrame.new(0, 2.4, 43), "HGold")
			end
		end
		Kit.flush(40)
	end
	Kit.disc(hall, "AltarStep", temple.at, floorY + 1, 22, 1, "HGold")
	Kit.column(hall, "Altar", V3(to.X, floorY + 1, to.Z), 5, 7, "HMarble")
	local sun = Kit.ball(hall, "Sun", V3(to.X, floorY + 14, to.Z), 8, "Firelight", false)
	Kit.light(sun, SUN, 60, 2.5)
	Kit.tag(sun, "Hover")
	tablet(Kit, hall, V3(to.X, floorY + 1, to.Z) - dir * 7 + side * 6, -dir, "HMarble", "LoreTemple")

	-- the perch: a lone gold-leafed tree over the view
	local perch = by.Perch
	local tree = Kit.model(area, "PerchTree")
	local foot = V3(perch.at.X - 18, perch.y, perch.at.Y - 10)
	Kit.column(tree, "Trunk", foot, 26, 5, "Bark")
	for i, off in { V3(0, 32, 0), V3(10, 27, 5), V3(-9, 28, 7), V3(1, 27, -11) } do
		local leaves = Kit.ball(tree, "Leaves", foot + off, if i == 1 then 26 else 19, "LeafGold", false)
		paint(leaves, Enum.Material.SmoothPlastic, "", GOLD_LEAF)
	end
	chest(Kit, area, chestOf(R, "PerchChest"))
	local column = R.LIFTS[1]
	clearFoliage(V3(column.at.X, column.base + 60, column.at.Y), V3(column.radius * 2 + 8, 140, column.radius * 2 + 8))
	return "isles"
end

local BRIDGE_END = 72 -- studs south of the gate, past the river's far rim

local function gate(Kit: any, R: any): string
	local area = fresh(Kit, "EmbermawGate")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(V3(x, 600, z), V3(0, -900, 0), params)
		assert(hit, `WorldRealms: no ground at {x}, {z}`)
		return hit.Position.Y
	end
	local y = -math.huge
	for dx = -24, 24, 8 do
		y = math.max(y, ground(GATE.X + dx, GATE.Y + 2))
	end
	local x, z = GATE.X, GATE.Y
	local model = Kit.model(area, "Gate")
	-- the maw: stepped stone round a dark opening 40 wide and 46 high, its back buried in the mountain
	Kit.box(model, "Veil", V3(x - 20, y, z - 3), V3(x + 20, y + 46, z - 1), "HObs")
	local dark = model:FindFirstChild("Veil") :: Part
	paint(dark, Enum.Material.SmoothPlastic, "", Color3.fromRGB(8, 4, 4))
	for s = -1, 1, 2 do
		for i, tall in { 50, 40, 28 } do
			local near = x + s * (20 + (i - 1) * 11)
			local far = near + s * 12
			local min = V3(math.min(near, far), y - 30, z - 46)
			Kit.box(model, "Jamb", min, V3(math.max(near, far), y + tall, z + 8 - i * 3), "HObs")
		end
		-- fangs over the opening, and a slot of fire down each side
		for i = 0, 2 do
			local tall = 16 - i * 4
			local at = CFrame.new(x + s * (4 + i * 6.5), y + 46 - tall / 2, z + 1)
			Kit.wedge(model, "Fang", V3(3, tall, 6), at * CFrame.Angles(math.pi, 0, 0), "HObs")
		end
		Kit.part(model, "Ember", V3(0.8, 34, 0.4), CFrame.new(x + s * 24, y + 20, z + 5.1), "Lava", false)
		brazier(Kit, model, V3(x + s * 27, y, z + 14), "HObs", FIRE, 2)
	end
	Kit.box(model, "Brow", V3(x - 26, y + 46, z - 46), V3(x + 26, y + 60, z + 4), "HObs")
	Kit.box(model, "Sill", V3(x - 34, y - 24, z - 3), V3(x + 34, y + 0.6, z + 24), "HObs")
	-- the Cinderrun (WorldLayout.LAVA_RIVERS) runs past the foot of the hill: a bridge to its far bank, stairs from there
	local edge = z + BRIDGE_END
	Kit.box(model, "Bridge", V3(x - 24, y - 2.4, z + 24), V3(x + 24, y + 0.6, edge), "HObs")
	Kit.box(model, "Abutment", V3(x - 24, y - 30, edge - 3), V3(x + 24, y - 2.4, edge), "HObs")
	for s = -1, 1, 2 do
		local near, far = x + s * 22, x + s * 24
		Kit.box(
			model,
			"Parapet",
			V3(math.min(near, far), y + 0.6, z + 24),
			V3(math.max(near, far), y + 4, edge),
			"HObs"
		)
	end
	local drop = y + 0.6 - ground(x, edge + 6)
	if drop > 1 then
		local rise = y + 0.6 - ground(x, edge + 1.6 * drop)
		Kit.stairs(
			model,
			"Stairs",
			V3(x, y + 0.6 - rise, edge + 1.6 * math.round(rise)),
			V3(0, 0, -1),
			rise,
			44,
			"HObs"
		)
	end
	for s = -1, 1, 2 do -- the foot of the stairs, black at night without them
		brazier(Kit, model, V3(x + s * 28, ground(x + s * 28, edge + 30) - 0.5, edge + 30), "HObs", FIRE, 3)
	end
	clearFoliage(V3(x, y + 10, (z + edge + 30) / 2), V3(52, 60, edge + 30 - z)) -- the bridge and the stairs
	tablet(Kit, model, V3(x + 14, y + 0.6, z + 16), V3(0, 0, 1), "HObs", "LoreEmbermaw")
	local door = Kit.part(model, "Door", V3(14, 9, 2), CFrame.new(x, y + 5.1, z), "HObs", false)
	door.Transparency = 1
	local out = V3(x, y + 4, z + 18)
	Kit.tag(door, "LandmarkPortal", {
		LandmarkId = R.UNDERWORLD.portal,
		Title = "The Embermaw",
		EntryMode = "Seamless",
		ReturnSpawnCFrame = CFrame.lookAt(out, out + V3(0, 0, 10)),
		LockedByFlag = "",
	})
	-- braziers from the Cinderhold waystone to the gate, so the way is seen from one to the next
	local from, to = Vector2.new(-1780, -1820), Vector2.new(x, edge + 30)
	for i = 1, 5 do
		local spot = from:Lerp(to, i / 6)
		brazier(Kit, model, V3(spot.X, ground(spot.X, spot.Y) - 0.5, spot.Y), "HObs", FIRE, 2)
	end
	return `gate at y {math.round(y)}`
end

local MELT, CRUST = Color3.fromRGB(150, 66, 14), Color3.fromRGB(74, 48, 42)
local function lava(Kit: any, model: Instance, min: Vector3, max: Vector3)
	-- a bare Neon sheet this size reads as a flat yellow floor: a darker melt under plates of cooled crust instead.
	-- The plates don't collide, so the lava still burns whoever steps on one.
	Kit.box(model, "Lava", min, max, "Lava").Color = MELT
	local rng = Random.new(7)
	for x = min.X + 16, max.X - 16, 30 do
		for z = min.Z + 16, max.Z - 16, 30 do
			local size = V3(rng:NextNumber(20, 31), 0.4, rng:NextNumber(20, 31))
			local at = V3(x + rng:NextNumber(-3, 3), max.Y + rng:NextNumber(0.1, 0.2), z + rng:NextNumber(-3, 3))
			local spin = CFrame.Angles(0, rng:NextNumber(-0.5, 0.5), 0)
			local plate = Kit.part(model, "LavaCrust", size, CFrame.new(at) * spin, "DarkAshlar", false)
			plate.Material, plate.MaterialVariant, plate.Color = Enum.Material.Basalt, "", CRUST
			plate.CastShadow = false
		end
	end
	local zone = Kit.box(model, "LavaZone", min, max + V3(0, 0.9, 0), "Lava", false)
	zone.Transparency, zone.CanQuery, zone.CanTouch, zone.CastShadow = 1, false, false, false
	Kit.tag(zone, "Lava")
end

local DECK_STONE, WALL_STONE = Color3.fromRGB(150, 128, 118), Color3.fromRGB(100, 84, 80)
local LIFTED: { [string]: Color3 } = {
	Terrace = DECK_STONE,
	Causeway = DECK_STONE,
	Court = DECK_STONE,
	Front = WALL_STONE,
	Stairs = WALL_STONE,
	Spire = WALL_STONE,
}

local function under(Kit: any, R: any): string
	local area = fresh(Kit, "Embermaw")
	local box = R.UNDERWORLD
	local lo, hi = box.centre - box.size / 2, box.centre + box.size / 2
	local cx, cz, y = box.centre.X, box.centre.Z, lo.Y
	local shell = Kit.model(area, "Shell")
	Kit.box(shell, "Floor", V3(lo.X, y - 8, lo.Z), V3(hi.X, y, hi.Z), "DarkStone")
	Kit.box(shell, "Ceiling", V3(lo.X, hi.Y, lo.Z), V3(hi.X, hi.Y + 6, hi.Z), "DarkStone")
	Kit.box(shell, "Wall", V3(lo.X - 12, y - 8, lo.Z - 12), V3(lo.X, hi.Y + 6, hi.Z + 12), "DarkStone")
	Kit.box(shell, "Wall", V3(hi.X, y - 8, lo.Z - 12), V3(hi.X + 12, hi.Y + 6, hi.Z + 12), "DarkStone")
	Kit.box(shell, "Wall", V3(lo.X, y - 8, lo.Z - 12), V3(hi.X, hi.Y + 6, lo.Z), "DarkStone")
	Kit.box(shell, "Wall", V3(lo.X, y - 8, hi.Z), V3(hi.X, hi.Y + 6, hi.Z + 12), "DarkStone")

	-- south to north: arrival terrace, the lava field with its causeway, the citadel
	local DECK = y + 10
	local terrace = Kit.model(area, "Terrace")
	terrace.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- the ground a traveller arrives on
	Kit.box(terrace, "Terrace", V3(cx - 90, y, cz + 250), V3(cx + 90, DECK, hi.Z), "HObs")
	local arrive = V3(cx, DECK + 0.5, cz + 400)
	local anchor = Kit.part(terrace, "Arrival", V3(4, 1, 4), CFrame.new(arrive), "HObs", false) -- faces -Z, the citadel
	anchor.Transparency = 1
	Kit.tag(anchor, "InteriorAnchor", { LandmarkId = box.portal })
	Kit.box(terrace, "Maw", V3(cx - 16, DECK, hi.Z - 6), V3(cx + 16, DECK + 34, hi.Z), "HObs")
	for s = -1, 1, 2 do
		brazier(Kit, terrace, V3(cx + s * 22, DECK, cz + 420), "HObs", FIRE, 3)
		brazier(Kit, terrace, V3(cx + s * 22, DECK, cz + 262), "HObs", FIRE, 3)
		-- ways down to the cavern floor and, from the lava's shore, back up
		Kit.stairs(terrace, "Stairs", V3(cx + s * 106, y, cz + 350), V3(-s, 0, 0), 10, 24, "HObs")
	end

	local field = Kit.model(area, "LavaField")
	lava(Kit, field, V3(lo.X, y, cz - 60), V3(cx - 14, y + 1, cz + 200))
	lava(Kit, field, V3(cx + 14, y, cz - 60), V3(hi.X, y + 1, cz + 200))
	Kit.box(field, "Causeway", V3(cx - 14, y, cz - 60), V3(cx + 14, DECK, cz + 250), "HObs")
	for s = -1, 1, 2 do
		for i = 0, 5 do
			local at = V3(cx + s * 12, DECK, cz - 40 + i * 50)
			Kit.column(field, "Post", at, 7, 2.4, "HObs")
			if i % 2 == 0 then
				burn(Kit.ball(field, "Flame", at + V3(0, 8, 0), 2, "Firelight", false), 5)
			end
		end
		-- the lava's own light, so the cavern glows from below
		for i = -1, 1, 2 do
			local glow = Kit.part(
				field,
				"LavaGlow",
				V3(1, 1, 1),
				CFrame.new(cx + s * 180, y + 14, cz + 70 + i * 70),
				"Lava",
				false
			)
			glow.Transparency = 1
			Kit.light(glow, FIRE, 60, 5)
		end
	end
	Kit.flush(40)

	-- citadel: a stepped keep with spires, open in front, its hall lit by two braziers
	local keep = Kit.model(area, "Citadel")
	local n = cz - 60
	Kit.box(keep, "Court", V3(cx - 180, y, lo.Z + 40), V3(cx + 180, DECK, n), "DarkAshlar")
	local back, front = lo.Z + 70, n - 130
	local top = DECK + 90
	Kit.box(keep, "Wall", V3(cx - 90, DECK, back), V3(cx + 90, top, back + 10), "HObs")
	for s = -1, 1, 2 do
		local x0, x1 = cx + s * 80, cx + s * 90
		Kit.box(keep, "Wall", V3(math.min(x0, x1), DECK, back), V3(math.max(x0, x1), top, front), "HObs")
		x0, x1 = cx + s * 18, cx + s * 90
		Kit.box(keep, "Front", V3(math.min(x0, x1), DECK, front - 10), V3(math.max(x0, x1), top, front), "HObs")
		for i, spire in { V3(100, 0, front), V3(100, 0, back + 10), V3(26, 0, front + 4) } do
			local at = V3(cx + s * spire.X, DECK, spire.Z)
			local tall = if i == 3 then 104 else 118
			local wide = if i == 3 then 12 else 26
			Kit.column(keep, "Spire", at, tall, wide, "HObs")
			Kit.column(keep, "SpireTip", at + V3(0, tall, 0), 16, wide * 0.5, "HObs")
			Kit.part(keep, "SpireSlit", V3(1.6, 26, 0.6), CFrame.new(at + V3(0, tall * 0.6, wide / 2)), "Lava", false)
		end
		brazier(Kit, keep, V3(cx + s * 30, DECK, front + 24), "HObs", FIRE, 3)
		brazier(Kit, keep, V3(cx + s * 40, DECK, back + 40), "HObs", FIRE, 3)
		for i = 1, 3 do
			Kit.column(keep, "HallColumn", V3(cx + s * 48, DECK, back + 20 + i * 40), 80, 9, "DarkAshlar")
		end
		Kit.stairs(keep, "Stairs", V3(cx + s * 196, y, n - 60), V3(-s, 0, 0), 10, 24, "HObs")
	end
	Kit.box(keep, "Lintel", V3(cx - 18, DECK + 54, front - 10), V3(cx + 18, top, front), "HObs")
	Kit.box(keep, "Roof", V3(cx - 92, top, back - 2), V3(cx + 92, top + 6, front + 2), "HObs")
	Kit.box(keep, "Throne", V3(cx - 12, DECK, back + 12), V3(cx + 12, DECK + 26, back + 22), "DarkAshlar")

	for s = -1, 1, 2 do
		brazier(Kit, keep, V3(cx + s * 30, DECK, front + 100), "HObs", FIRE, 3)
	end
	-- the fires' glow on the front wall, in reach of the wall and out of sight
	for _, spot in { V2(-62, 14), V2(62, 14), V2(-62, 58), V2(0, 58), V2(62, 58) } do
		local glow = Kit.part(
			keep,
			"WallGlow",
			V3(1, 1, 1),
			CFrame.new(cx + spot.X, DECK + spot.Y, front + 20),
			"Firelight",
			false
		)
		glow.Transparency = 1
		Kit.light(glow, FIRE, 60, 5)
	end
	-- the stone's own darkness is lost in the smoke: lift it, the decks most
	for _, item in area:GetDescendants() do
		local color = LIFTED[item.Name]
		if color and item:IsA("BasePart") then
			item.Color = color
		end
	end

	tablet(Kit, keep, V3(cx + 20, DECK, back + 26), V3(0, 0, 1), "HObs", "LoreThrone")
	chest(Kit, area, chestOf(R, "ThroneChest"))

	-- rock teeth from the floor and the ceiling, clear of every path; the same every build
	local teeth = Kit.model(area, "Teeth")
	local rng = Random.new(90)
	for i = 1, 70 do
		local s = if i % 2 == 0 then 1 else -1
		local at = V3(cx + s * rng:NextNumber(215, 425), 0, cz + rng:NextNumber(-430, 430))
		local tall, wide = rng:NextNumber(30, 95), rng:NextNumber(14, 34)
		local base = if i % 3 == 0 then y else hi.Y - tall
		Kit.column(teeth, "Tooth", V3(at.X, base, at.Z), tall, wide, "DarkStone")
		local tip = if i % 3 == 0 then base + tall else base - tall * 0.4
		Kit.column(teeth, "ToothTip", V3(at.X, tip, at.Z), tall * 0.4, wide * 0.5, "DarkStone")
		Kit.flush(40)
	end
	return "underworld"
end

return function(Kit: any, only: string?): string
	local R = Kit.shared("Realms")
	local out = {}
	for _, step in { { "isles", isles }, { "gate", gate }, { "under", under } } :: { { any } } do
		if only == nil or only == step[1] then
			table.insert(out, step[2](Kit, R))
		end
	end
	assert(#out > 0, `WorldRealms: no part named {only}`)
	return table.concat(out, ", ")
end
