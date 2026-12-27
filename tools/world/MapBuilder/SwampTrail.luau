--!strict
-- The swamp trail (places in src/shared/LandmarkLayout, SWAMP and CLOVERS): a dirt path from the Riverbend road past
-- Mirror Tarn to the World Tree road, thin tall trees, lit mushrooms, giant clovers, lily pads with a crowned slime,
-- two jellyfish and a ribcage over the path. Plants on the path and the nine nearest oaks wait in
-- ServerStorage.MapArchive.SwampTrail and pay for it.
--   B("SwampTrail")            builds it again from scratch   (B = require(game.ServerStorage.WorldTools.MapBuilder:Clone()))
--   B("SwampTrail", "revert")  removes it, puts the plants back and paints the grass again
-- Run it again after WorldTerrain, WorldGrass, WorldFoliage, WorldKitDress and WorldPoi. Heights are never changed.
local CollectionService = game:GetService("CollectionService")
local V2, V3 = Vector2.new, Vector3.new
local M = Enum.Material

local PAINT = "SwampTrailPaint" -- a StringValue in MapArchive: every column painted and what it was
local SOFT: { [string]: Enum.Material } = { G = M.Grass, L = M.LeafyGrass }
local PAYERS = 9 -- oaks of 7,840 triangles
local STEEPEST = 28 -- degrees
-- stretches of the path in studs from its start: how many trees with a crown, and how many bare ones
local TREES = { { 15, 120, 5, 6 }, { 120, 260, 5, 7 }, { 260, 800, 7, 12 }, { 945, 1410, 6, 13 } }
-- a mushroom group's cap by day, its glow at night and its stalk; the groups take these in turn
local CAPS: { { Color3 } } = {
	{ Color3.fromRGB(48, 98, 126), Color3.fromRGB(40, 118, 156), Color3.fromRGB(152, 160, 158) }, -- petrol
	{ Color3.fromRGB(78, 94, 128), Color3.fromRGB(70, 96, 158), Color3.fromRGB(166, 160, 156) }, -- slate
	{ Color3.fromRGB(42, 118, 116), Color3.fromRGB(38, 146, 142), Color3.fromRGB(158, 168, 150) }, -- teal: the clovers' light
}
local PUFFS = { Color3.fromRGB(74, 116, 172), Color3.fromRGB(70, 146, 158) } -- the glowing flowers among the clovers
local TRUNK = Color3.fromRGB(132, 116, 102) -- darker than the kit's bark: these stand in the wet
local MUSHROOMS: { { at: Vector2, scale: number, light: number?, power: number? } } = { -- light: how far
	{ at = V2(752, 1112), scale = 1.5, light = 26 },
	{ at = V2(711, 1204), scale = 1.3 },
	{ at = V2(914, 1444), scale = 1, light = 60, power = 2.5 }, -- before the clovers, so their leaves show at night
	{ at = V2(1003, 1786), scale = 1.4, light = 26 },
	{ at = V2(1304, 1652), scale = 1.6, light = 26 }, -- a ring round the bend
	{ at = V2(1290, 1665), scale = 1.2 },
	{ at = V2(1276, 1649), scale = 1.4 },
	{ at = V2(1291, 1634), scale = 1.1 },
}
-- tags that do not keep a prop in the way: they dress it, or (`ChopTree`) stand on every grown tree of the map
local COSMETIC = { WindSway = true, Slim = true, FarCull = true, FarCullPlants = true, ChopTree = true }

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "revert", "SwampTrail: no mode | revert")
	local Site = (require :: any)(script.Parent.SiteTools)(Kit)
	local L = Kit.shared("LandmarkLayout")
	local tarn = nil
	for _, lake in Kit.shared("WorldLayout").LAKES do
		tarn = if lake.id == "MirrorTarn" then lake else tarn
	end
	assert(tarn, "SwampTrail: no lake MirrorTarn")
	local swamp = L.SWAMP
	local trail: { Vector2 } = swamp.points
	local folder = Site.folder("OpenWorld", "SwampTrail")
	local archive = Site.archive("SwampTrail")
	local back = archive.restore()
	local terrain = workspace.Terrain

	local function off(x: number, z: number): number
		return L.distance(trail, x, z)
	end
	local function repaint(x: number, z: number, from: Enum.Material, to: Enum.Material)
		local y = Site.ground(x + 2, z + 2)
		local column = Region3.new(V3(x, y - 6, z), V3(x + 4, y + 4, z + 4)):ExpandToGrid(4)
		terrain:ReplaceMaterial(column, 4, from, to)
	end

	-- the grass that was painted last time comes back first
	local store = Kit.folder(game:GetService("ServerStorage"), "MapArchive")
	local paint = store:FindFirstChild(PAINT) :: StringValue?
	if paint then
		for x, z, was in paint.Value:gmatch("(-?%d+),(-?%d+),(%a)") do
			repaint(tonumber(x) :: number, tonumber(z) :: number, M.Ground, SOFT[was])
		end
		paint:Destroy()
		task.wait() -- a ray in the same frame still sees the old path
	end
	if mode == "revert" then
		folder:Destroy()
		return `removed; {back} plants back, the path is grass again`
	end

	-- What stands on the path, between the ribs, or on a clover's or a mushroom's place, and the oaks that pay.
	local function units(root: Instance, into: { Model }): { Model } -- the outermost models that hold parts themselves
		for _, child in root:GetChildren() do
			if
				child:IsA("Model")
				and not child.Name:match("^Cluster_")
				and child:FindFirstChildWhichIsA("BasePart")
			then
				table.insert(into, child)
			else
				units(child, into)
			end
		end
		return into
	end
	local function inUse(model: Model): boolean
		if model.Name:match("Creature") or model.Name:match("Stag") or model.Name:match("Ledger") then
			return true
		end
		local all = model:GetDescendants()
		table.insert(all, model)
		for _, d in all do
			for _, tag in CollectionService:GetTags(d) do
				if not COSMETIC[tag] then
					return true
				end
			end
			if d:IsA("ProximityPrompt") or d:IsA("Humanoid") or d:IsA("Light") or d:IsA("ParticleEmitter") then
				return true
			end
		end
		return false
	end
	local cleared, blocked, oaks = 0, {}, {}
	for _, name in { "FoliageClusters", "RoadsideProps", "MicroPois", "WkProps", "KitDress" } do
		local root = folder.Parent:FindFirstChild(name)
		for _, model in if root then units(root, {}) else {} do
			local pivot = model:GetPivot().Position
			local away = off(pivot.X, pivot.Z)
			if away > 400 then
				continue
			end
			local box, size = model:GetBoundingBox()
			local x, z = box.Position.X, box.Position.Z
			local reach = if size.Y > 20 then 3 else math.max(size.X, size.Z) / 2 -- a tree is in the way by its trunk
			local hit = off(x, z) < swamp.clear + reach
				or (math.abs(x - swamp.ribs.X) < 78 and math.abs(z - swamp.ribs.Y) < 26 + reach)
			for _, clover in L.CLOVERS do
				hit = hit or (clover.at - V2(x, z)).Magnitude < 5 + reach
			end
			for _, group in MUSHROOMS do
				hit = hit or (group.at - V2(x, z)).Magnitude < 5 + reach
			end
			if hit and inUse(model) then
				table.insert(blocked, `{model.Name} ({math.floor(x)}, {math.floor(z)})`)
			elseif hit then
				archive.put(model)
				cleared += 1
			elseif model.Name == "Oak_B" and not inUse(model) then
				table.insert(oaks, { model = model, away = away })
			end
		end
		Kit.flush()
	end
	table.sort(oaks, function(a, b)
		return a.away < b.away
	end)
	for i = 1, math.min(PAYERS, #oaks) do
		archive.put(oaks[i].model)
	end

	-- the path: dirt instead of grass, with an uneven edge
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain }
	local painted, seen, steepest, long = {}, {}, 0, 0
	for i = 1, #trail - 1 do
		local a, b = trail[i], trail[i + 1]
		local steps = math.ceil((b - a).Magnitude / 10)
		for k = 1, steps do
			local p, q = a:Lerp(b, (k - 1) / steps), a:Lerp(b, k / steps)
			local wet = workspace:Raycast(V3(q.X, 900, q.Y), V3(0, -1800, 0), params)
			assert(not wet or wet.Material ~= M.Water, `SwampTrail: the path is under water at {q}`)
			local rise = math.abs(Site.ground(q.X, q.Y) - Site.ground(p.X, p.Y))
			steepest = math.max(steepest, math.deg(math.atan2(rise, (q - p).Magnitude)))
		end
		long += (b - a).Magnitude
		local lo, hi = a:Min(b), a:Max(b)
		for x = math.floor((lo.X - 12) / 4) * 4, hi.X + 12, 4 do
			for z = math.floor((lo.Y - 12) / 4) * 4, hi.Y + 12, 4 do
				local key = `{x},{z}`
				if seen[key] or off(x + 2, z + 2) > swamp.width / 2 + 3 * math.noise(x / 9, z / 9, 0.5) then
					continue
				end
				seen[key] = true
				local hit = workspace:Raycast(V3(x + 2, 900, z + 2), V3(0, -1800, 0), params)
				for letter, soft in SOFT do
					if hit and hit.Material == soft then
						repaint(x, z, soft, M.Ground)
						table.insert(painted, `{key},{letter}`)
					end
				end
			end
		end
		Kit.flush()
	end
	local record = Instance.new("StringValue")
	record.Name, record.Value, record.Parent = PAINT, table.concat(painted, ";"), store

	local Art = (require :: any)(script.Parent.SwampArt)(Kit, Site)
	local function path(z: number): number -- the path's x at z, on the way down to the ribs
		for i = 1, #trail - 1 do
			local a, b = trail[i], trail[i + 1]
			if z >= a.Y and z <= b.Y then
				return a:Lerp(b, (z - a.Y) / (b.Y - a.Y)).X
			end
		end
		return trail[1].X
	end

	-- clovers, and what blooms at their feet
	local clovers = Kit.folder(folder, "Clovers")
	Art.clovers(clovers, L.CLOVERS, path, off)
	for i, color in PUFFS do
		local x, z = 881 + i * 7, 1479 - i * 5
		local size = 2.4 - i * 0.4
		local cf = CFrame.new(x, Site.ground(x, z) - 0.2, z) * CFrame.Angles(0, i * 2, 0)
		Site.place(clovers, "Flowers_Glow", cf, Vector3.one * size, function(p)
			p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
			if p.Name == "PetalGlow" then
				p.Color = color
			end
		end)
	end
	Art.ribcage(folder, swamp.ribs, off)

	local mushrooms = Kit.folder(folder, "Mushrooms")
	local function soft(p: BasePart, color: Color3)
		p.Material, p.MaterialVariant, p.Color = M.SmoothPlastic, "", color
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	end
	for i, group in MUSHROOMS do
		local at, scale = group.at, group.scale
		local day, night, stalk = table.unpack(CAPS[(i - 1) % #CAPS + 1])
		local foot = CFrame.new(at.X, Site.footing(at.X, at.Y, 2) - 0.2, at.Y) * CFrame.Angles(0, i * 1.9, 0)
		Site.place(mushrooms, "Mushrooms_A", foot, V3(scale, scale * 1.15, scale), function(p)
			local cap = p.Name == "RoofRed"
			soft(p, if cap then day else stalk)
			if cap then
				if group.light then
					Kit.light(p, night, group.light, group.power or 1.6)
				end
				Kit.tag(p, "NightGlow", { GlowColor = night })
			end
		end)
	end

	-- the tarn's west shore: reeds, lily pads, the slime on its own pad
	local shore = Kit.folder(folder, "Shore")
	local level = 0
	local function edge(degrees: number): Vector2 -- where the water ends in this direction from the tarn's middle
		local way = V2(math.cos(math.rad(degrees)), math.sin(math.rad(degrees)))
		for r = 40, tarn.r + 40 do
			local p = tarn.c + way * r
			local ground, water = Site.H.sample(p.X, p.Y)
			if water < ground then
				return p
			end
			level = water
		end
		error(`SwampTrail: no shore at {degrees} degrees`)
	end
	for i, degrees in { 136, 144, 150, 157, 171, 178, 186, 195 } do
		local p = edge(degrees)
		local cf = CFrame.new(p.X, Site.ground(p.X, p.Y) - 0.4, p.Y) * CFrame.Angles(0, i * 2.1, 0)
		Site.place(shore, "Reeds_A", cf, V3(1, 1.1 + i % 3 * 0.15, 1), function(q)
			q.CanCollide, q.CanTouch, q.CanQuery = false, false, false
		end)
	end
	for i, degrees in { 140, 147, 155, 159, 176, 183, 190, 199 } do
		local p = edge(degrees)
		p += (tarn.c - p).Unit * (8 + i * 5 % 17)
		local wide = 1.2 + i % 3 * 0.35
		Site.place(
			shore,
			"LilyPads_A",
			CFrame.new(p.X, level, p.Y) * CFrame.Angles(0, i * 1.7, 0),
			V3(wide, 1.6, wide),
			function(q)
				q.CanCollide, q.CanTouch, q.CanQuery = false, false, false
			end
		)
	end
	local view = trail[8]
	local rest = edge(167)
	rest += (tarn.c - rest).Unit * 24
	local pad = V3(rest.X, level + 0.4, rest.Y)
	Art.slime(shore, CFrame.lookAt(pad, V3(view.X, pad.Y, view.Y)))

	for i, jelly in
		{
			{ at = V3(985, 24, 1642), s = 1, tint = Color3.fromRGB(150, 214, 255) },
			{ at = V3(1000, 33, 1564), s = 1.35, tint = Color3.fromRGB(196, 170, 255) },
		}
	do
		local hover = { HoverAmp = 2.4 + i * 0.6, HoverPeriod = 6 + i * 1.7, Spin = if i == 1 then 5 else -4 }
		local core = Art.jellyfish(shore, V3(jelly.at.X, level + jelly.at.Y, jelly.at.Z), jelly.s, jelly.tint, hover)
		Kit.light(core, jelly.tint, 34, 1.5)
		Kit.tag(core, "NightGlow", { GlowColor = jelly.tint })
	end

	-- thin tall trees: a straight trunk that is bare more than half way up, some with a crown squeezed from the kit's pines
	local trees = Kit.folder(folder, "Trees")
	Kit.tag(trees, "FarCullPlants")
	local random = Random.new(1772)
	local stand: { Vector2 } = {}
	local function along(s: number): (Vector2, Vector2)
		for i = 1, #trail - 1 do
			local step = trail[i + 1] - trail[i]
			if s <= step.Magnitude or i == #trail - 1 then
				return trail[i] + step.Unit * s, V2(-step.Unit.Y, step.Unit.X)
			end
			s -= step.Magnitude
		end
		error("no trail")
	end
	local function free(p: Vector2): boolean
		if off(p.X, p.Y) < swamp.clear + 2 or Site.H.blocked(p.X, p.Y, 4) then
			return false
		end
		local ground, water = Site.H.sample(p.X, p.Y)
		if water > ground - 0.5 or (math.abs(p.X - swamp.ribs.X) < 95 and math.abs(p.Y - swamp.ribs.Y) < 34) then
			return false
		end
		for _, clover in L.CLOVERS do
			if (clover.at - p).Magnitude < 18 then
				return false
			end
		end
		for _, group in MUSHROOMS do
			if (group.at - p).Magnitude < 8 then
				return false
			end
		end
		for _, other in stand do
			if (other - p).Magnitude < 9 then
				return false
			end
		end
		-- the view from the shore over the tarn stays open
		local look = p - view
		if look.Magnitude < 60 and look.Unit:Dot((tarn.c - view).Unit) > 0.6 then
			return false
		end
		return Site.touching(V3(p.X, Site.ground(p.X, p.Y) + 8, p.Y), 5, folder) == ""
	end
	local crowned, bare = 0, 0
	for _, stretch in TREES do
		for n = 1, stretch[3] + stretch[4] do
			local spot: Vector2? = nil
			for _ = 1, 40 do
				local p, side = along(random:NextNumber(stretch[1], stretch[2]))
				p += side * random:NextNumber(12, 34) * (if n % 2 == 0 then 1 else -1)
				if free(p) then
					spot = p
					break
				end
			end
			if not spot then
				continue
			end
			table.insert(stand, spot)
			local crown = n <= stretch[3]
			local tall = if crown then random:NextNumber(64, 88) else random:NextNumber(38, 66)
			local lean =
				CFrame.Angles(random:NextNumber(-0.05, 0.05), random:NextNumber(0, 6), random:NextNumber(-0.05, 0.05))
			local foot = CFrame.new(spot.X, Site.footing(spot.X, spot.Y, 1.5) - 1, spot.Y) * lean
			local tree = Site.model(trees, if crown then "SwampPine" else "SwampTrunk")
			local wide = tall * 0.034
			local mesh = Site.mesh("Env_ThinTree")
			if mesh then
				local size = V3(wide, tall * 0.55, wide)
				local hit = Kit.part(tree, "TrunkHit", size, foot * CFrame.new(0, tall * 0.275, 0), "Bark", true)
				hit.Transparency = 1
				local s = tall / mesh.Y
				local thin: any = Site.place(tree, "Env_ThinTree", foot, V3(s, s, s))
				if crown then
					crowned += 1
				else
					bare += 1
					thin.Needles:Destroy()
				end
				continue
			end
			Site.post(tree, "Trunk", wide, tall * 0.55, foot * CFrame.new(0, tall * 0.275, 0), "Bark", true)
			Site.post(tree, "Trunk", wide * 0.66, tall * 0.45, foot * CFrame.new(0, tall * 0.77, 0), "Bark", false)
			for _, trunk in tree:GetChildren() do
				(trunk :: BasePart).Color = TRUNK
			end
			if crown then
				crowned += 1
				local big = n % 3 == 0
				local high = if big then 47.99 else 33.82
				local across = tall * (if big then 0.17 / 26.6 else 0.19 / 18.4)
				local s = V3(across, tall * 0.44 / high, across)
				local pine = Site.place(tree, if big then "Pine_B" else "Pine_A", foot, s)
				local needles = pine:FindFirstChild("Pine") :: BasePart
				needles.CFrame += (foot * CFrame.new(0, tall * 0.8, 0)).Position - needles.CFrame.Position
				needles.CanCollide, needles.CanTouch, needles.CanQuery = false, false, false
				needles.Parent = tree
				pine:Destroy()
			else
				bare += 1
				for k, rise in { 0.62, 0.8 } do -- two broken branches
					local arm = foot * CFrame.new(0, tall * rise, 0) * CFrame.Angles(0, n + k * 2.4, 0.95)
					Kit.part(
						tree,
						"Branch",
						V3(wide * 0.35, 7, wide * 0.35),
						arm * CFrame.new(0, 3.5, 0),
						"Bark",
						false
					)
				end
			end
		end
	end

	-- motes over the wet ground; the client runs only the nearest few of these on a phone
	for _, s in { 60, 230, 430, 720, 900, 1180 } do
		local p = along(s)
		local host =
			Kit.part(folder, "Motes", V3(44, 8, 44), CFrame.new(p.X, Site.ground(p.X, p.Y) + 6, p.Y), "HRune", false)
		host.Transparency = 1
		host.CastShadow = false
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/whiteCircle.png"
		e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		e.Rate = 2
		e.Lifetime = NumberRange.new(5, 8)
		e.Speed = NumberRange.new(0.4, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new(0.22)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.25),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Color = ColorSequence.new(Color3.fromRGB(176, 240, 160))
		e.LightEmission, e.LightInfluence = 0.6, 0
		e.Parent = host
		host:AddTag("StandingFx")
	end

	Site.photo(folder, view.X, view.Y, "The Slime of Mirror Tarn")
	Site.photo(folder, trail[10].X, trail[10].Y, "Under the Ribs")
	return `{Kit.tally(folder)}; {math.floor(long)} studs of path, {#painted} columns painted, steepest {math.floor(
		steepest
	)} degrees` .. (if steepest > STEEPEST then " TOO STEEP" else "") .. `; {crowned} pines and {bare} bare trunks; {cleared} plants off the path, {math.min(
		PAYERS,
		#oaks
	)} oaks archived` .. (if #oaks < PAYERS then ` ONLY {#oaks} OAKS NEAR` else "") .. (if #blocked > 0
		then `; BLOCKED {table.concat(blocked, ", ")}`
		else "")
end
