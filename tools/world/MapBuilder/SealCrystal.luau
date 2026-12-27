--!strict
-- The chained crystal over the road south of the hub: a pale blue crystal turning over the seal, four black chains from
-- a still collar to four broken pillars, and three magic circles (places in src/shared/LandmarkLayout, CRYSTAL). It
-- pays for itself with a ruin arch of WorldKitDress, which waits in ServerStorage.MapArchive.SealCrystal.
--   B("SealCrystal")            builds it again from scratch   (B = require(game.ServerStorage.WorldTools.MapBuilder:Clone()))
--   B("SealCrystal", "revert")  removes it and puts the arch back
-- Run it again after WorldKitDress. The crystal is its own Persistent model, seen from far; the rest streams in Atomic.
local V3 = Vector3.new

local ICE, ICE_DEEP = Color3.fromRGB(120, 164, 190), Color3.fromRGB(98, 142, 176) -- darker than the day's sky behind it
local BLACK = Color3.fromRGB(26, 24, 32)
local CIRCLE = Color3.fromRGB(96, 176, 255)
local MESH_HEIGHT, MESH_WIDTH = 18.34, 5.2 -- the kit crystal's height, and how much wider it gets here
local JOIN = 2 -- studs each half reaches past the middle: its foot is uneven
local COLLAR, COLLAR_RISE = 29, 14 -- radius, and how far above or below the middle; the crystal turns inside 25.3
local LINK_WIDE, LINK_THICK, SAG = 7.5, 2, 6
local MOST_LINKS = 39
local CLEAR = 24 -- studs from the road up to the lowest link

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "revert", "SealCrystal: no mode | revert")
	local Site = (require :: any)(script.Parent.SiteTools)(Kit)
	local L = Kit.shared("LandmarkLayout")
	local c = L.CRYSTAL
	local folder = Site.folder("OpenWorld", "SealCrystal")
	local archive = Site.archive("SealCrystal")
	local back = archive.restore()
	if mode == "revert" then
		folder:Destroy()
		return `removed; {back} arches back`
	end

	local road = Site.ground(c.centre.X, c.centre.Y)
	local middle = V3(c.centre.X, road + c.lift + c.height / 2, c.centre.Y)
	local along = V3(math.cos(c.road), 0, math.sin(c.road))

	-- the crystal: the kit's cluster twice, foot to foot
	local core = Site.model(folder, "Crystal", true)
	local tall = c.height / 2 + JOIN
	for i, turn in { CFrame.identity, CFrame.Angles(math.pi, 0.5, 0) } do
		local shrine = Site.place(folder, "HubShrineCrystalCyan", CFrame.identity, Vector3.one)
		local half = shrine:FindFirstChild("Crystal") :: BasePart
		half.Name = "Half"
		half.Size *= V3(MESH_WIDTH, tall / MESH_HEIGHT, MESH_WIDTH)
		half.CFrame = CFrame.new(middle) * turn * CFrame.new(0, tall / 2 - JOIN, 0) * half.CFrame.Rotation
		half.Material, half.MaterialVariant = Enum.Material.SmoothPlastic, ""
		half.Color = if i == 1 then ICE else ICE_DEEP
		half.CanCollide, half.CanTouch, half.CanQuery = false, false, false
		half.Parent = core
		shrine:Destroy()
	end
	core.WorldPivot = CFrame.new(middle)
	Kit.tag(core, "Hover", { HoverAmp = 2, HoverPeriod = 9, Spin = 7, HoverRange = 700 })

	local seal = Site.model(folder, "Seal")
	-- six-point star and two rings that turn against each other; the client draws the rings on their hidden parts
	local function circle(at: Vector3, up: Vector3, radius: number, spin: number)
		local frame = CFrame.fromMatrix(at, up:Cross(Vector3.zAxis).Unit, up)
		local star = radius * 0.72
		for i, r in { radius, star } do
			local host = Kit.part(seal, "CircleRing", Vector3.one, frame, "HRune", false)
			host.Transparency = 1
			local speed = if i == 1 then spin else -1.5 * spin
			Kit.tag(host, "RuneRing", { SpinSpeed = speed, RingRadius = r, RingColor = CIRCLE })
		end
		for i = 0, 5 do
			local side = frame * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0, star / 2)
			local bar = Kit.part(seal, "CircleStar", V3(star * math.sqrt(3), 0.4, 0.8), side, "HRune", false)
			bar.Material, bar.MaterialVariant, bar.Color = Enum.Material.Neon, "", CIRCLE
			bar.CastShadow = false
		end
	end
	circle(middle + along * 14 + V3(0, 6, 0), along, 75, 4) -- behind the crystal, facing down the road
	circle(middle, Vector3.yAxis, 48, -6)
	circle(middle - V3(0, 46, 0), V3(0.06, 1, 0).Unit, 33, 8)

	-- the collar: two rings of links that the crystal turns inside
	for _, rise in { COLLAR_RISE, -COLLAR_RISE } do
		for i = 0, 11 do
			local cf = CFrame.new(middle + V3(0, rise, 0))
				* CFrame.Angles(0, i * math.pi / 6, 0)
				* CFrame.new(COLLAR, 0, 0)
			local size = if i % 2 == 0 then V3(1.9, 5.2, 13) else V3(5.2, 1.9, 13)
			Kit.part(seal, "Collar", size, cf, "HIron", false).Color = BLACK
		end
	end

	local links, lowest = 0, math.huge
	local mesh = Site.mesh("Env_ChainLink")
	local function chain(from: Vector3, to: Vector3)
		local n = math.round((to - from).Magnitude / 9.4)
		local function at(i: number): Vector3
			local t = i / n
			return from:Lerp(to, t) - V3(0, SAG * 4 * t * (1 - t), 0)
		end
		for i = 0, n - 1 do
			local a, b = at(i), at(i + 1)
			lowest = math.min(lowest, a.Y)
			local long = (b - a).Magnitude / 0.72 -- each link reaches into the next
			local frame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, 0, i % 2 * math.pi / 2)
			if mesh then
				Site.place(seal, "Env_ChainLink", frame * CFrame.new(0, -LINK_THICK / 2, 0), V3(1, 1, long / mesh.Z))
				continue
			end
			for _, s in { -1, 1 } do
				local cf = frame * CFrame.new(s * (LINK_WIDE - LINK_THICK) / 2, 0, 0)
				local size = V3(LINK_THICK, LINK_THICK, long * 0.56)
				Kit.part(seal, "Link", size, cf, "HIron", false).Color = BLACK
				for _, e in { -1, 1 } do
					local bend = frame
						* CFrame.new(s * (LINK_WIDE - LINK_THICK) * 0.27, 0, e * long * 0.375)
						* CFrame.Angles(0, -s * e * 0.95, 0)
					local short = V3(LINK_THICK, LINK_THICK, LINK_WIDE * 0.62)
					Kit.part(seal, "Link", short, bend, "HIron", false).Color = BLACK
				end
			end
		end
		links += n
	end

	-- four broken pillars that lean in to the pull of the chains
	local wide = c.base / math.sqrt(2) -- across its corners it is `base`
	local crowded = {}
	for i, p in L.crystalPillars() :: { Vector2 } do
		local out = V3(p.X - c.centre.X, 0, p.Y - c.centre.Y).Unit
		local foot = V3(p.X, Site.footing(p.X, p.Y, wide / 2) - 1.5, p.Y)
		local near = Site.touching(foot, 12, folder)
		if near ~= "" then
			table.insert(crowded, `pillar {i}: {near}`)
		end
		local top = c.tops[i]
		local frame = CFrame.fromMatrix(foot, out, Vector3.yAxis) * CFrame.Angles(0, 0, 0.07)
		Site.post(seal, "PillarBase", wide, 6, frame * CFrame.new(0, 3, 0), "HStone", true)
		Site.post(seal, "PillarShaft", wide * 0.68, top - 8, frame * CFrame.new(0, top / 2 + 2, 0), "HRock", true)
		for _, y in { 9, top * 0.55, top - 4 } do -- carved bands
			Site.post(seal, "PillarBand", wide * 0.82, 2.4, frame * CFrame.new(0, y, 0), "HStone", false)
		end
		for k, tall2 in { 5, 9 } do -- the broken top: two uneven shards
			local at = frame
				* CFrame.Angles(0, i * 1.3, 0)
				* CFrame.new(0, top - 2 + tall2 / 2, (k - 1.5) * wide * 0.33)
			local size = V3(wide * 0.62, tall2, wide * 0.33)
			Kit.wedge(seal, "PillarShard", size, at * CFrame.Angles(0, k * math.pi, 0), "HRock", false)
		end
		local rise = if i % 2 == 1 then COLLAR_RISE else -COLLAR_RISE
		chain((frame * CFrame.new(-wide * 0.3, top - 6, 0)).Position, middle + out * COLLAR + V3(0, rise, 0))
	end
	assert(links <= MOST_LINKS, `SealCrystal: {links} links`)
	assert(lowest >= road + CLEAR, `SealCrystal: a chain hangs {lowest - road} over the road`)

	for _, s in { -1, 1 } do -- one lamp on each side of the crystal along the road
		local at = middle + along * 44 * s + V3(0, 10 * s, 0)
		local lamp = Kit.part(seal, "Glow", Vector3.one, CFrame.new(at), "HRune", false)
		lamp.Transparency = 1
		Kit.light(lamp, CIRCLE, 60, 2.2)
	end

	-- where the crystal stands before you on the way from the hub, beside the road
	local view = c.centre - Vector2.new(along.X, along.Z) * 148 + Vector2.new(-along.Z, along.X) * 18
	Site.photo(seal, view.X, view.Y, "The Chained Crystal")

	-- the arch that pays for all this, and any other that a pillar runs into
	local dress = folder.Parent:FindFirstChild("KitDress")
	local ruins = dress and dress:FindFirstChild("Ruins")
	local arches: { { model: Model, away: number, hit: boolean } } = {}
	for _, arch in if ruins then ruins:GetChildren() else {} do
		if arch:IsA("Model") and arch.Name == "BiomeRuinArch" then
			local box, size = arch:GetBoundingBox()
			local at = Vector2.new(box.Position.X, box.Position.Z)
			local hit = false
			for _, p in L.crystalPillars() :: { Vector2 } do
				hit = hit or (p - at).Magnitude < math.max(size.X, size.Z) / 2 + 8
			end
			table.insert(arches, { model = arch, away = (at - c.centre).Magnitude, hit = hit })
		end
	end
	table.sort(arches, function(a, b)
		return a.away < b.away
	end)
	local archived = 0
	for i, arch in arches do
		if arch.away < 250 and (i == 1 or arch.hit) then
			archive.put(arch.model)
			archived += 1
		end
	end
	return `{Kit.tally(folder)}; {links} links, the lowest {math.floor(lowest - road)} over the road; {archived} arches archived; `
		.. (if #crowded > 0 then `CROWDED {table.concat(crowded, "; ")}` else "every pillar stands free")
end
