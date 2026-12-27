--!strict
-- The wild sites (WorldLayout.WILD_SITES, docs/MVP-SPEC.md "Wild sites"), blockout stage: one Model per site under
-- Workspace.Map.OpenWorld.WildSites, built from parts on the measured ground, facing the hub, with each site's
-- silhouette cue (a tower, spire, crag, ribcage or cap) tall enough to read from its road. Each beacon site first
-- levels its event arena: terrain inside WorldEventConfig.ARENA_RADIUS is cut and filled to one height (the median
-- ground 60 studs out), blended back to the old ground over PAD_BLEND; the height is kept on the WildSites folder
-- (attribute <id>PadY), so a rebuild reuses it and never grades twice (run again after a WorldTerrain rebuild of those
-- chunks: clear the attribute first). Each other site holds its one-time chest (a SeaChest model, ChestId =
-- WorldEventConfig.chestId). Foliage and micro props standing in a site's footprint are moved to
-- ServerStorage.WildSitesCleared (kept, so they can be put back).
-- Dressing (Phase 2, after Fable Gate 1): each site wears its own ground (terrain painted within DRESS.r of its
-- centre), relief on its structures, cel flames with two-layer light on every brazier (a focal fire also carries the
-- FireLoop), mist, light shafts and ambient loops where they fit, a gold rune circle at each updraft's foot, and the
-- kingdom's own trees, rocks and ferns (the WorldKitDress sets) round its edge: never inside a beacon's reach, near its
-- waystone or on water. Props fall from a fixed seed, so a rebuild puts them back where they were.
--   MapBuilder("WorldSites")            -- (re)builds every site
--   MapBuilder("WorldSites", "Sunwatch") -- (re)builds one
local SS = game:GetService("ServerStorage")
local HK = require(script.Parent.HubHeroKit)
local Hearth = require(script.Parent.Hearth)
local P = require(script.Parent.HubParts)
local V3 = Vector3.new
local M = Enum.Material
local SEED = 8513
local LANE = 22 -- props keep this far either side of a site's approach axis, so the way in and the view stay open
-- the kit sets WorldKitDress plants in each kingdom
local TREES: { [string]: { string } } = {
	Dawn = { "BiomeOakAncient", "BiomeMapleGolden", "BiomeOakAncientSm", "BiomeMapleGoldenSm" },
	Sylvana = { "BiomeMapleGolden", "BiomeMapleGoldenSm", "BiomeOakAncient", "BiomeBirchGhostSm" },
	Noctis = { "BiomeBirchGhost", "BiomeBirchGhostSm", "BiomeBirchGhostSm" },
	Ashfall = { "BiomeEmberTree", "BiomeEmberTreeSm", "BiomeEmberTreeSm" },
}
local ROCKS: { [string]: { string } } = {
	Dawn = { "BiomeBoulderA", "BiomeBoulderB", "BiomeBoulderC" },
	Sylvana = { "BiomeBoulderA", "BiomeBoulderC" },
	Noctis = { "BiomeBoulderB", "BiomeCrystalM" },
	Ashfall = { "BiomeBoulderB" },
}
local TRUNK: { [string]: number } = { OakAncient = 9, MapleGolden = 7, BirchGhost = 4, EmberTree = 4 } -- at scale 1
local SOLID = { "Rock", "Crystal", "DarkStone", "Stone" } -- kit mesh parts that collide
-- each kind's ground (painted within r of the centre) and how many trees, rocks and ferns frame it
type Dress = { soil: Enum.Material?, r: number, trees: number, rocks: number, ferns: number }
local DRESS: { [string]: Dress } = {
	nave = { soil = M.Cobblestone, r = 75, trees = 6, rocks = 6, ferns = 8 },
	roost = { soil = M.Slate, r = 55, trees = 0, rocks = 10, ferns = 0 },
	tower = { soil = M.Ground, r = 28, trees = 4, rocks = 4, ferns = 6 },
	fort = { soil = M.Ground, r = 70, trees = 5, rocks = 6, ferns = 4 },
	bridge = { r = 0, trees = 3, rocks = 6, ferns = 6 },
	fungal = { soil = M.LeafyGrass, r = 80, trees = 0, rocks = 4, ferns = 14 },
	barrow = { soil = M.Ground, r = 40, trees = 5, rocks = 6, ferns = 6 },
	shrine = { soil = M.Cobblestone, r = 20, trees = 4, rocks = 3, ferns = 8 },
	fossil = { r = 85, trees = 0, rocks = 8, ferns = 0 }, -- keeps the realm's dark ash, so the ivory bones stand out
	scar = { soil = M.Basalt, r = 110, trees = 3, rocks = 6, ferns = 0 },
	gate = { soil = M.Slate, r = 36, trees = 5, rocks = 5, ferns = 8 },
}
local SOIL = { M.Grass, M.LeafyGrass, M.Ground, M.Mud, M.Sand, M.Rock, M.Slate, M.Sandstone, M.Cobblestone }
local PAD_BLEND = 50
local CRAG = Color3.fromRGB(150, 126, 104) -- the roost crag: sandstone like its hills (Rock maps near-black on a tall face)
local ROCK_TINT = Color3.fromRGB(196, 188, 176) -- kit rock: the place's Rock texture turns its grey near-black
local PERCH_ROOT = 2.5 -- a standing player's root above its floor, less the boss root's above its own
local STANDOFF = 4.5 -- the boss's body stops BODY (4) off a wall it cannot climb (Boss.luau), plus half a stud
local FOOT_R = 6.5 -- an updraft's gold circle reaches this far from its centre
local DAIS = 1.5 -- the circle's stone dais tops the highest ground under its rim by this and reaches below the
-- lowest, so on a slope it never shows a gap under the circle
local SHELL = 20 -- terrain is a shell this deep under the surface (WorldTerrain DEPTH): a cut refills it

return function(Kit: any, only: string?): string
	local W = Kit.shared("WorldLayout")
	local C = Kit.shared("WorldEventConfig")
	local Bosses = Kit.shared("Bosses")
	local ARENA: number = C.ARENA_RADIUS
	local REACH: number = C.ARENA_RADIUS + C.LEASH -- the boss chases this far from the centre
	local Glow = Kit.shared("GlowConfig")
	local H = require(script.Parent.WorldHeight)(Kit)
	local ferns = SS:FindFirstChild("FernBush", true)
	local area = Kit.area("OpenWorld", "jackon-jn")
	local root = area:FindFirstChild("WildSites") or Kit.folder(area, "WildSites")

	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
	terrainOnly.IgnoreWater = true
	local function ground(p: Vector3): number
		local hit = workspace:Raycast(V3(p.X, 3000, p.Z), V3(0, -4000, 0), terrainOnly)
		return if hit then hit.Position.Y else 0
	end
	local withWater = RaycastParams.new()
	withWater.FilterType = Enum.RaycastFilterType.Include
	withWater.FilterDescendantsInstances = { workspace.Terrain }

	-- levels a beacon site's arena once and returns its height (graded again when the terrain under the kept height
	-- has changed since, as after a terrain rebuild)
	local function level(site: any): number
		local key = `{site.id}PadY`
		local kept = root:GetAttribute(key)
		local now = ground(V3(site.at.X, 0, site.at.Y))
		if type(kept) == "number" and math.abs(now - kept) <= 3 then
			root:SetAttribute(key, now)
			return now
		end
		local ring = {}
		for k = 0, 15 do
			local a = k / 16 * math.pi * 2
			table.insert(ring, ground(V3(site.at.X + math.cos(a) * 60, 0, site.at.Y + math.sin(a) * 60)))
		end
		table.sort(ring)
		local h = math.floor((ring[8] + ring[9]) / 2 + 0.5)
		local reach = ARENA + PAD_BLEND
		for x = site.at.X - reach, site.at.X + reach, 4 do
			for z = site.at.Y - reach, site.at.Y + reach, 4 do
				local d = Vector2.new(x - site.at.X, z - site.at.Y).Magnitude
				local solid = workspace:Raycast(V3(x, 3000, z), V3(0, -4000, 0), terrainOnly)
				local top = workspace:Raycast(V3(x, 3000, z), V3(0, -4000, 0), withWater)
				if d > reach or not solid or (top and top.Material == M.Water) then
					continue
				end
				local g = solid.Position.Y
				local t = math.clamp((d - ARENA) / PAD_BLEND, 0, 1)
				local s = t * t * (3 - 2 * t)
				local want = h + (g - h) * s
				if math.abs(want - g) < 0.5 then
					continue
				end
				local steep = math.abs(g - h) * 6 * t * (1 - t) / PAD_BLEND > 1
				local mat = if steep then M.Rock else solid.Material
				local low, high = math.min(g, want) - SHELL, math.max(g, want) + 4
				workspace.Terrain:FillBlock(CFrame.new(x, (want + high) / 2, z), V3(4, high - want, 4), M.Air)
				workspace.Terrain:FillBlock(CFrame.new(x, (low + want) / 2, z), V3(4, want - low, 4), mat)
				Kit.flush(60)
			end
		end
		-- a filled block's flat top reads about 2 studs above the height asked for, and a ray sees it one step later
		task.wait()
		h = ground(V3(site.at.X, 0, site.at.Y))
		root:SetAttribute(key, h)
		return h
	end

	local cleared = SS:FindFirstChild("WildSitesCleared") or Instance.new("Folder")
	cleared.Name = "WildSitesCleared"
	cleared.Parent = SS
	local function clearFootprint(site: any): number
		local n = 0
		local r = if site.beacon then math.max(site.half * 0.85, ARENA + PAD_BLEND) else site.half * 0.85
		local holders = { area:FindFirstChild("FoliageClusters"), area:FindFirstChild("MicroPois") }
		local vale = workspace.Map:FindFirstChild("GoldenVale")
		if vale and vale:GetAttribute("Owner") == "jackon-jn" then
			table.insert(holders, vale:FindFirstChild("Groves"))
		end
		for _, holder in holders do
			if holder then
				for _, thing in holder:GetDescendants() do
					if thing:IsA("Model") and thing.Parent and not thing.Parent:IsA("Model") then
						local p = thing:GetPivot().Position
						if Vector2.new(p.X - site.at.X, p.Z - site.at.Y).Magnitude < r then
							thing:SetAttribute("ClearedFrom", thing.Parent:GetFullName())
							thing.Parent = cleared
							n += 1
						end
					end
				end
			end
		end
		return n
	end

	local function build(site: any): string
		local old = root:FindFirstChild(site.id)
		if old then
			old:Destroy()
		end
		local m = Kit.model(root, site.id)
		m:SetAttribute("SiteId", site.id)
		m:SetAttribute("Tier", site.tier)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- MAP_STYLE_GUIDE: whole sites stream in at once
		pcall(function()
			m.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
		end)
		local c = V3(site.at.X, 0, site.at.Y)
		local moved = clearFootprint(site)
		local cy = if site.beacon then level(site) else ground(c)
		local face = if site.across then V3(site.across.X, 0, site.across.Y) else -V3(c.X, 0, c.Z).Unit
		local f = CFrame.lookAt(V3(c.X, cy, c.Z), V3(c.X, cy, c.Z) + face) -- -Z faces the hub (or along a bridge)

		-- a block at local (x, z) whose top is `top` studs above the centre ground, sunk to the lowest ground under it
		local function block(
			name: string,
			x: number,
			z: number,
			size: Vector3,
			top: number,
			look: string,
			spin: number?
		): Part
			local at = f * CFrame.new(x, 0, z) * CFrame.Angles(0, spin or 0, 0)
			local low = math.huge
			for _, dx in { -0.5, 0.5 } do
				for _, dz in { -0.5, 0.5 } do
					low = math.min(low, ground((at * CFrame.new(size.X * dx, 0, size.Z * dz)).Position))
				end
			end
			local bottom = math.min(low - 2, cy + top - size.Y)
			local height = cy + top - bottom
			local p = Kit.part(
				m,
				name,
				V3(size.X, height, size.Z),
				at * CFrame.new(0, cy - at.Position.Y + top - height / 2, 0),
				look
			)
			return p
		end
		-- a free part at local offset `o` (studs above the centre ground), not sunk
		local function piece(name: string, o: CFrame, size: Vector3, look: string, collide: boolean?): Part
			return Kit.part(m, name, size, f * o, look, collide)
		end
		-- an invisible, non-colliding, non-query part: a light shaft, mist, sound or zone anchor
		local function anchor(name: string, o: CFrame, size: Vector3, tag: string, attrs: { [string]: any }?): Part
			local a = piece(name, o, size, "Glow", false)
			a.Transparency = 1
			a.CanQuery = false
			a.CanTouch = false
			a.CastShadow = false
			Kit.tag(a, tag, attrs)
			return a
		end
		-- an iron bowl with a cel flame on its half-clear core and a two-layer light; a focal fire (given a `size`)
		-- burns bigger and carries the fire loop
		local function brazier(name: string, x: number, z: number, top: number, size: number?)
			local bowl = block(name, x, z, V3(3, 4, 3), top, "Iron")
			local flame = piece(name .. "Flame", CFrame.new(x, top + 1.2, z), V3(1.6, 1.6, 1.6), "Glow", false)
			flame.Color = Glow.FLAME
			flame.Transparency = Glow.FLAME_CORE.transparency
			flame.CastShadow = false
			Hearth.flame(flame, size or 4)
			local light = Kit.light(flame, Glow.FLAME, 26, 1.4)
			Kit.tag(light, "TorchFlicker")
			Hearth.fill(light)
			if size then
				Kit.tag(bowl, "AmbientLoop", { Loop = "FireLoop", Range = 50 })
			end
			return bowl
		end
		local function banner(name: string, o: CFrame, look: string)
			piece(name, o, V3(5, 14, 0.4), look, false)
		end
		-- a column of rising air (the Playground system lifts a player inside it), up to a reward on high
		-- (its foot marked by a gold rune circle on a low stone dais; the column reaches down to the lowest ground under
		-- the dais, so a player walks in from any side)
		local function updraft(o: CFrame, height: number)
			local foot = (f * o).Position
			local low, seat = ground(foot), ground(foot)
			for k = 1, 8 do
				local t = k * math.pi / 4
				local g = ground(foot + V3(math.cos(t), 0, math.sin(t)) * FOOT_R)
				low, seat = math.min(low, g), math.max(seat, g)
			end
			local top = o.Y + height / 2
			local bottom = math.min(o.Y - height / 2, low - 2 - cy)
			anchor(
				"Updraft",
				CFrame.new(o.X, (top + bottom) / 2, o.Z) * o.Rotation,
				V3(FOOT_R * 2 + 5, top - bottom, FOOT_R * 2 + 5), -- 2 studs past the dais all round: touching it lifts you
				"Updraft"
			)
			local dais = seat + DAIS
			Kit.disc(m, "UpdraftDais", Vector2.new(foot.X, foot.Z), dais, FOOT_R * 2 + 1, dais - low + 2, "Marble").Color =
				Color3.fromRGB(210, 206, 198)
			HK.place("HubQueueCircleGold", m, CFrame.new(foot.X, dais + 0.05, foot.Z), Vector3.one * 0.9, "UpdraftFoot")
		end
		-- the site's one-time chest (server SeaTreasure), the same chest as WorldSea's and WorldRealms': a body, and a
		-- lid that swings on its Hinge; `o` is its centre, 1.5 above the floor it stands on, facing the site's front
		local function reward(o: CFrame)
			local model = Kit.model(m, C.chestId(site.id))
			local at = f * o * CFrame.new(0, -1.5, 0)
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
			Kit.tag(model, "SeaChest", { ChestId = C.chestId(site.id) })
		end

		local kind = site.kind
		if kind == "nave" then
			-- a roofless Gothic nave on a raised floor, its long axis along `across` (the door and belfry at its -Z end),
			-- every third wall bay fallen to a stub low enough to step over, so the fight crosses the walls
			block("Floor", 0, 0, V3(56, 4, 120), 2, "Paving")
			for side = -1, 1, 2 do
				for i = 0, 7 do
					local h = if i % 3 == 1 then 6 else 34 + (i % 2) * 8
					block(`Wall{side}_{i}`, side * 26, -52 + i * 15, V3(5, h, 9), 2 + h, "DarkStone")
					if i % 2 == 0 then
						banner(`Banner{side}_{i}`, CFrame.new(side * 23, 22, -52 + i * 15), "BanCrimson")
					end
					if i % 2 == 0 and i < 6 then -- the beacon lights the apse end
						brazier(`Torch{side}_{i}`, side * 20, -45 + i * 15, 6)
					end
				end
			end
			for i = 0, 6 do
				local a = math.pi * i / 6
				block(`Apse{i}`, math.cos(a) * 24, 60 + math.sin(a) * 14, V3(5, 30, 5), 32, "DarkStone")
			end
			-- the nave sits in a valley whose sides stand ~120 studs above its floor: the belfry rises well clear of them
			block("Belfry", -40, -56, V3(20, 160, 20), 180, "DarkStone") -- beside the door, never in its way
			piece("Spire", CFrame.new(-40, 200, -56), V3(10, 40, 10), "NightStone")
			anchor("SunShaft", CFrame.new(0, 40, 10) * CFrame.Angles(0.35, 0, 0), V3(14, 80, 14), "GodRay")
			brazier("Beacon", 0, 50, 8, 6)
			-- dressing: capstones on the standing bays, a worn stone runner down the aisle, mist on the sunken floor
			for side = -1, 1, 2 do
				for i = 0, 7 do
					if i % 3 ~= 1 then
						local h = 34 + (i % 2) * 8
						piece(`Cap{side}_{i}`, CFrame.new(side * 26, 2.75 + h, -52 + i * 15), V3(6.4, 1.5, 10), "Stone")
					end
				end
			end
			-- matte carved stone: a Marble runner read as a glowing lavender strip from above
			piece("Aisle", CFrame.new(0, 2.1, -4), V3(8, 0.2, 104), "HStone")
			anchor("NaveHaze", CFrame.new(0, 44, 0), V3(44, 8, 110), "ValleyMist") -- at the wall tops, clear of the fight
		elseif kind == "roost" then
			-- a crag of rock spires with bones round its foot; the tallest carries the nest ledge
			-- the ground round it rises 230 to 300 studs within 500, so the main spire stands taller still
			for i, s in { { 0, 0, 34, 270 }, { 26, 14, 22, 160 }, { -22, 18, 20, 110 }, { 8, -26, 16, 80 } } do
				for k, share in { 1, 0.82, 0.64 } do -- a stepped tower: each tier narrower, turned and taller
					local tier = block(
						if k == 1 then `Spire{i}` else `Spire{i}_{k}`,
						s[1],
						s[2],
						V3(s[3] * share, 20, s[3] * share),
						s[4] * (0.4 + 0.2 * k),
						"Rock",
						i * 0.7 + k * 0.45
					)
					tier.Material = Enum.Material.Sandstone
					tier.MaterialVariant = ""
					tier.Color = CRAG
				end
			end
			piece("Nest", CFrame.new(0, 271, 0), V3(40, 3, 40), "Timber")
			for i = 0, 9 do -- the nest's rim of branches
				local a = i / 10 * math.pi * 2
				piece(
					`Twig{i}`,
					CFrame.new(math.cos(a) * 18, 273, math.sin(a) * 18) * CFrame.Angles(0, -a, 0.5),
					V3(1.4, 1.4, 16),
					"Bark",
					false
				)
			end
			reward(CFrame.new(6, 274.5, 4))
			updraft(CFrame.new(-26, 145, -10), 290) -- the way up: ride it and drift onto the nest
			for i = 1, 6 do
				local a = i * 1.05
				piece(
					`Bone{i}`,
					CFrame.new(math.cos(a) * 40, 2, math.sin(a) * 40) * CFrame.Angles(0, a, 0.3),
					V3(2, 2, 14),
					"Marble"
				)
			end
		elseif kind == "tower" then
			-- a ruined square watchtower with a stair ramp to a lookout deck, beside its road
			block("Base", 0, 0, V3(18, 10, 18), 4, "DarkStone")
			for i, s in { { -7, -7 }, { 7, -7 }, { -7, 7 }, { 7, 7 } } do
				block(`Corner{i}`, s[1], s[2], V3(4, 60, 4), 64 - (i % 2) * 10, "DarkStone")
			end
			piece("Deck", CFrame.new(0, 50, 0), V3(18, 2, 18), "Wood")
			-- a straight stair up the west side: risers under 3 studs, landing on the deck between its corner posts
			for i = 0, 15 do
				piece(`Step{i}`, CFrame.new(-12, 4 + i * 2.9, 30 - i * 2), V3(6, 1.6, 4), "Stone")
			end
			brazier("Lookout", 6, -6, 52, 5)
			for i, s in { { 9, -3 }, { 9, 3 }, { -3, -9 }, { 3, -9 }, { -3, 9 }, { 3, 9 } } do -- merlons, the stair side open
				piece(`Merlon{i}`, CFrame.new(s[1], 52.25, s[2]), V3(2, 2.5, 2), "DarkStone")
			end
			anchor("Birds", CFrame.new(0, 30, 0), V3(1, 1, 1), "AmbientLoop", { Loop = "BirdsLoop", Range = 90 })
			reward(CFrame.new(-4, 52.5, 4))
		elseif kind == "fort" then
			-- a walled watch fort: corner towers, one of them a tall signal keep that shows over the hills round its
			-- basin, a gate toward the hub and a breach in the back and both side walls: the courtyard is the arena
			for side = -1, 1, 2 do
				for half = -1, 1, 2 do
					block(`WallL{side}{half}`, side * 40, half * 24, V3(6, 18, 28), 18, "DarkStone")
				end
				block(`WallF{side}`, side * 24, -40, V3(30, 18, 6), 18, "DarkStone")
				block(`WallB{side}`, side * 24, 40, V3(30, 18, 6), 18, "DarkStone")
				for back = -1, 1, 2 do
					local keep = side == -1 and back == 1
					local top = if keep then 270 else 40
					block(
						`Tower{side}{back}`,
						side * 40,
						back * 40,
						V3(if keep then 20 else 14, 40, if keep then 20 else 14),
						top,
						"DarkStone"
					)
					brazier(`TowerFire{side}{back}`, side * 40, back * 40, top, if keep then 16 else nil)
					if keep then -- long crimson pennants on every face, so the keep reads against the sealed east skyline
						for k = 0, 3 do
							local turn = CFrame.Angles(0, k * math.pi / 2, 0)
							piece(
								`KeepBanner{k}`,
								CFrame.new(-40, top - 34, 40) * turn * CFrame.new(0, 0, -10.4),
								V3(12, 50, 0.6),
								"BanCrimson",
								false
							)
						end
					end
				end
				banner(`GateBanner{side}`, CFrame.new(side * 12, 14, -43.5), "BanEmber")
			end
			block("Yard", 0, 0, V3(74, 2, 74), 1, "Paving")
			brazier("Beacon", 0, 20, 4, 6)
			-- dressing: merlons on every wall run; the keep's crown, wider than its shaft, with corner turrets round the
			-- signal fire, so it reads from the west by day
			for side = -1, 1, 2 do
				for half = -1, 1, 2 do
					for k = -1.5, 1.5 do
						piece(
							`MerlonL{side}{half}{k}`,
							CFrame.new(side * 40, 19.5, half * 24 + k * 6.6),
							V3(6.4, 3, 3),
							"DarkStone"
						)
					end
				end
				for back = -1, 1, 2 do
					for k = -1.5, 1.5 do
						piece(
							`MerlonW{side}{back}{k}`,
							CFrame.new(side * 24 + k * 7, 19.5, back * 40),
							V3(3, 3, 6.4),
							"DarkStone"
						)
					end
				end
			end
			piece("KeepCrown", CFrame.new(-40, 268.6, 40), V3(28, 3, 28), "DarkStone") -- its top just over the shaft's
			for k = 0, 3 do
				local turn = CFrame.Angles(0, k * math.pi / 2, 0)
				piece(
					`KeepParapet{k}`,
					CFrame.new(-40, 272, 40) * turn * CFrame.new(0, 0, -13),
					V3(22, 4, 2),
					"DarkStone"
				)
				piece(
					`KeepTurret{k}`,
					CFrame.new(-40, 274, 40) * turn * CFrame.new(12, 0, -12),
					V3(6, 14, 6),
					"DarkStone"
				)
			end
		elseif kind == "bridge" then
			-- a stone bridge along `across`: piers on each bank and in the river, a deck with low parapets
			local span = 110
			local deckY = math.max(
				ground((f * CFrame.new(0, 0, -span / 2)).Position),
				ground((f * CFrame.new(0, 0, span / 2)).Position)
			) - cy + 3
			piece("Deck", CFrame.new(0, deckY, 0), V3(14, 2, span), "Paving")
			for side = -1, 1, 2 do
				piece(`Parapet{side}`, CFrame.new(side * 6.5, deckY + 2, 0), V3(1.5, 3, span), "Stone")
			end
			for i = -2, 2 do
				block(`Pier{i}`, 0, i * 24, V3(10, 10, 6), deckY - 1, "DarkStone")
			end
			-- a gate arch at each end, its banner the cue seen from the bank
			for e = -1, 1, 2 do
				local z = e * (span / 2 - 3)
				for side = -1, 1, 2 do
					block(`Arch{e}{side}`, side * 8, z, V3(3, 10, 3), deckY + 28, "DarkStone")
				end
				piece(`Lintel{e}`, CFrame.new(0, deckY + 29.5, z), V3(20, 3, 3.4), "DarkStone")
				banner(`ArchBanner{e}`, CFrame.new(0, deckY + 21, z), "BanCrimson")
			end
			brazier("BridgeLamp1", 5, -span / 2 + 8, deckY + 4, 4)
			for side = -1, 1, 2 do -- parapet posts
				for k = 0, 9 do
					piece(
						`Post{side}{k}`,
						CFrame.new(side * 6.5, deckY + 3, -span / 2 + 5 + k * 11),
						V3(2.2, 4.4, 2.2),
						"DarkStone"
					)
				end
			end
			anchor(
				"River",
				CFrame.new(0, deckY - 4, 0),
				V3(1, 1, 1),
				"AmbientLoop",
				{ Loop = "FountainLoop", Range = 60 }
			)
			brazier("BridgeLamp2", -5, span / 2 - 8, deckY + 4)
			reward(CFrame.new(10, ground((f * CFrame.new(10, 0, -span / 2 + 6)).Position) - cy + 1.5, -span / 2 + 6))
		elseif kind == "fungal" then
			-- a grove of giant caps; the tallest shows over the forest from the south road
			for i, s in
				{
					{ 0, 0, 90, 64 },
					{ 40, 20, 60, 44 },
					{ -36, 26, 52, 40 },
					{ 18, -38, 44, 34 },
					{ -30, -30, 36, 28 },
					{ 56, -14, 30, 24 },
				}
			do
				local stem = block(`Stem{i}`, s[1], s[2], V3(s[4] * 0.18, 10, s[4] * 0.18), s[3], "BarkBirch")
				stem.Shape = Enum.PartType.Cylinder -- round, its axis turned upright
				stem.Size = V3(stem.Size.Y, stem.Size.X, stem.Size.Z)
				stem.CFrame *= CFrame.Angles(0, 0, math.rad(90))
				local cap = piece(`Cap{i}`, CFrame.new(s[1], s[3] + 3, s[2]), V3(s[4], 8, s[4]), "LeafGold")
				cap.Shape = Enum.PartType.Cylinder
				cap.Size = V3(8, s[4], s[4])
				cap.CFrame = f * CFrame.new(s[1], s[3] + 3, s[2]) * CFrame.Angles(0, 0, math.rad(90))
				local gill =
					piece(`Gill{i}`, CFrame.new(s[1], s[3] - 1.5, s[2]), V3(1.5, s[4] * 0.8, s[4] * 0.8), "Wood")
				gill.Shape = Enum.PartType.Cylinder
				gill.CFrame = f * CFrame.new(s[1], s[3] - 1.5, s[2]) * CFrame.Angles(0, 0, math.rad(90))
				local rim = s[4] * 0.4 -- the gill's edge: by night only a thin ring of it glows, never the whole disc
				for k = 1, 8 do
					local a = k * math.pi / 4
					local seg = piece(
						`GillRim{i}_{k}`,
						CFrame.new(s[1] + math.cos(a) * rim, s[3] - 2.3, s[2] + math.sin(a) * rim)
							* CFrame.Angles(0, -a, 0),
						V3(0.8, 0.5, rim * 0.8),
						"Wood",
						false
					)
					seg.CastShadow = false
					Kit.tag(seg, "NightGlow", { GlowColor = Glow.LANTERN_GILL })
				end
				for k = 1, 3 do -- pale spots flat on the cap's top
					local a, r = i * 2.1 + k * 2.2, s[4] * (0.12 + k * 0.08)
					local spot = s[4] * 0.22
					local dot = piece(`Spot{i}_{k}`, CFrame.new(), V3(0.6, spot, spot), "Plaster", false)
					dot.Shape = Enum.PartType.Cylinder
					dot.CFrame = f
						* CFrame.new(s[1] + math.cos(a) * r, s[3] + 7.2, s[2] + math.sin(a) * r)
						* CFrame.Angles(0, 0, math.rad(90))
				end
			end
			anchor("CapShaft", CFrame.new(22, 34, 8) * CFrame.Angles(0.3, 0, 0.2), V3(12, 60, 12), "GodRay")
			anchor("Birds", CFrame.new(0, 20, 0), V3(1, 1, 1), "AmbientLoop", { Loop = "BirdsLoop", Range = 90 })
			reward(CFrame.new(0, 98.5, 0))
			updraft(CFrame.new(0, 58, 42), 120) -- the way up to the tallest cap, clear of every cap above it
		elseif kind == "barrow" then
			-- a ring of standing stones round a hunters' fire, a barrow mound with its door, and tents
			for i = 0, 11 do
				local a = i / 12 * math.pi * 2
				if i ~= 3 then -- the ring opens before the mound's door
					block(
						`Stone{i}`,
						math.cos(a) * 44,
						math.sin(a) * 44,
						V3(6, 20, 4),
						18 + (i % 3) * 5,
						"DarkStone",
						a
					)
				end
			end
			brazier("Beacon", 6, 6, 3, 6) -- off the centre, so the boss waits on the ground, not on the fire
			-- the mound stands over every boss's swipe height, so a player on it is out of the fight, never a free perch
			block("Mound", 0, 70, V3(40, 20, 30), 30, "Moss").Color = Color3.fromRGB(150, 182, 112) -- moss lit through the
			-- place's LeafyGrass override, which turns the look's own green near-black
			block("MoundDoor", 0, 54, V3(8, 10, 3), 10, "NightStone")
			for side = -1, 1, 2 do -- the door's stone frame
				block(`DoorPost{side}`, side * 5.5, 53, V3(2, 11, 3), 11, "DarkStone")
			end
			piece("DoorLintel", CFrame.new(0, 12, 53), V3(13, 2, 3.6), "DarkStone")
			for i = 1, 2 do -- hide racks by the tents
				local a = 2.4 + i * 0.7
				local o = CFrame.new(math.cos(a) * 34, 0, math.sin(a) * 34) * CFrame.Angles(0, a, 0)
				for side = -1, 1, 2 do
					piece(`RackPost{i}{side}`, o * CFrame.new(side * 3, 3, 0), V3(0.6, 6, 0.6), "Timber", false)
				end
				piece(`RackBar{i}`, o * CFrame.new(0, 5.8, 0), V3(7, 0.5, 0.5), "Timber", false)
				piece(`Hide{i}`, o * CFrame.new(0, 4, 0), V3(5, 3.4, 0.2), "Canvas", false)
			end
			-- the king stone on the mound: the cue over the hub-side rise (113 studs up at 150, 171 at 300)
			block("KingStone", 0, 76, V3(12, 30, 9), 120, "DarkStone", 0.1)
			for i = 1, 3 do
				local a = 2.2 + i * 0.5
				piece(
					`Tent{i}`,
					CFrame.new(math.cos(a) * 26, 4, math.sin(a) * 26) * CFrame.Angles(0, a, 0),
					V3(8, 7, 10),
					"Canvas"
				)
			end
		elseif kind == "shrine" then
			-- a small open shrine beside the Pilgrim Road: columns, a roof slab, a statue and two fires
			block("Plinth", 0, 0, V3(24, 3, 24), 2, "Paving")
			for i, s in { { -9, -9 }, { 9, -9 }, { -9, 9 }, { 9, 9 } } do
				block(`Column{i}`, s[1], s[2], V3(2.5, 18, 2.5), 20, "WhiteStone")
			end
			piece("Roof", CFrame.new(0, 21, 0), V3(26, 2, 26), "Roof")
			block("Statue", 0, 4, V3(4, 10, 4), 12, "Marble")
			brazier("Fire1", -6, -10, 4, 4)
			block("Step", 0, 0, V3(30, 2, 30), 1, "Paving")
			piece("RoofCrown", CFrame.new(0, 23, 0), V3(18, 2, 18), "Roof")
			anchor("Birds", CFrame.new(0, 12, 0), V3(1, 1, 1), "AmbientLoop", { Loop = "BirdsLoop", Range = 90 })
			brazier("Fire2", 6, -10, 4)
			block("Spire", 0, 18, V3(5, 64, 5), 64, "WhiteStone")
			reward(CFrame.new(0, 3.5, 9))
		elseif kind == "fossil" then
			-- the half-buried ribcage of something vast; its spine leads the eye down the road toward Cinderhold
			for i = 0, 9 do
				local z = -54 + i * 12
				local top = 10 + math.sin(i / 9 * math.pi) * 14
				block(`Vertebra{i}`, 0, z, V3(8, 8, 6), top, "Marble")
				piece(`Spine{i}`, CFrame.new(0, top + 3.5, z) * CFrame.Angles(-0.3, 0, 0), V3(1.5, 8, 2), "Marble")
				if i >= 2 and i <= 8 then
					for side = -1, 1, 2 do
						local h = 40 + math.sin(i / 9 * math.pi) * 24
						piece(
							`Rib{i}{side}`,
							CFrame.new(side * 14, h / 2, z) * CFrame.Angles(0, 0, side * 0.42), -- leaning in over the spine: a cage
							V3(3, h, 3),
							"Marble"
						)
					end
				end
			end
			block("Skull", 0, -66, V3(18, 14, 22), 12, "Marble")
			for k = -2, 2 do -- the jaw's teeth
				piece(`Tooth{k}`, CFrame.new(k * 3, 4, -77.5) * CFrame.Angles(0.25, 0, 0), V3(1.2, 5, 1.2), "Marble")
			end
			reward(CFrame.new(0, 1.5, -6))
		elseif kind == "scar" then
			-- a basalt arena cracked by glowing fissures that burn (a Lava zone over each), ringed by obsidian spikes, a
			-- broken altar at its heart: the fight is fought round the cracks
			block("Arena", 0, 0, V3(120, 3, 120), 2, "Basalt")
			for i = 1, 5 do
				local a = i * 1.26
				local at = CFrame.new(math.cos(a) * 26, 2.2, math.sin(a) * 26) * CFrame.Angles(0, a, 0)
				local crack = piece(`Fissure{i}`, at, V3(3, 0.4, 44), "Lava", false)
				crack.Transparency = 0.15
				local zone = piece(`FissureLava{i}`, at * CFrame.new(0, 1.2, 0), V3(3, 3, 44), "Basalt", false)
				zone.Transparency = 1
				zone.CanQuery = false
				zone.CanTouch = false
				zone.CastShadow = false
				Kit.tag(zone, "Lava")
				P.sparks(crack)
			end
			for i = 0, 7 do
				local a = i / 8 * math.pi * 2 + 0.2
				block(`Spike{i}`, math.cos(a) * 66, math.sin(a) * 66, V3(7, 30, 7), 34 + (i % 3) * 14, "Basalt", a)
			end
			block("Altar", 0, 0, V3(14, 6, 14), 7, "Basalt") -- the Warden waits on it between fights
			brazier("Beacon", 5, 5, 11, 6)
			for i = 0, 7 do -- obsidian shards leaning on the spikes
				local a = i / 8 * math.pi * 2 + 0.32
				piece(
					`Shard{i}`,
					CFrame.new(math.cos(a) * 63, 4, math.sin(a) * 63) * CFrame.Angles(0.4, a, 0.2),
					V3(3, 10, 3),
					"Basalt",
					false
				)
			end
		elseif kind == "gate" then
			-- a Gothic undercroft facade set into the slope: a pointed doorway between buttress towers, a paved threshold
			block("Facade", 0, 0, V3(52, 40, 8), 40, "DarkStone")
			block("DoorDark", 0, -4.5, V3(16, 26, 1), 24, "NightStone")
			piece("ArchTip", CFrame.new(0, 30, -4.5) * CFrame.Angles(0, 0, math.rad(45)), V3(11, 11, 1.2), "NightStone")
			for side = -1, 1, 2 do
				block(`Buttress{side}`, side * 30, 0, V3(10, 54, 12), 54, "DarkStone")
				piece(`Pinnacle{side}`, CFrame.new(side * 30, 62, 0), V3(5, 16, 5), "NightStone")
				brazier(`DoorTorch{side}`, side * 12, -8, 12)
				banner(`Banner{side}`, CFrame.new(side * 19, 24, -4.6), "BanObs")
			end
			block("Threshold", 0, -10, V3(22, 2, 10), 1, "Paving")
			block("Stair", 0, -17, V3(18, 1, 5), 0.5, "Paving")
			piece("Band", CFrame.new(0, 39, -4.6), V3(52, 2, 1), "Stone")
			reward(CFrame.new(8, 2.5, -10))
		end
		-- dressing: the site's ground, then the kingdom's trees, rocks and ferns round its edge
		local dress = DRESS[kind]
		local soil = dress.soil
		if soil then
			for x = -dress.r, dress.r, 12 do
				for z = -dress.r, dress.r, 12 do
					local edge = dress.r * (0.85 + 0.15 * math.noise(x / 24, z / 24, #site.id))
					if x * x + z * z <= edge * edge then
						local p = (f * CFrame.new(x, 0, z)).Position
						local g = ground(p)
						local region = Region3.new(V3(p.X - 8, g - 12, p.Z - 8), V3(p.X + 8, g + 8, p.Z + 8))
							:ExpandToGrid(4)
						for _, from in SOIL do
							if from ~= soil then
								workspace.Terrain:ReplaceMaterial(region, 4, from, soil)
							end
						end
					end
				end
				Kit.flush(1)
			end
		end
		local stone: Vector2? = nil
		for _, w in W.WAYSTONES do
			if w.id == site.id then
				stone = w.at
			end
		end
		local biome = H.biome(c.X, c.Z)
		local rMin = if site.beacon then math.max(site.half * 0.55, REACH + 8) else site.half * 0.55
		local rMax = site.half * 1.1
		-- a collidable top in a beacon's reach a boss of the site cannot step onto, low enough that it still targets a
		-- player there (the boss may stand a stride up), and wider than its swipe lands from its standoff, is a free perch.
		-- Each part is judged alone: two parts joined into one wide top are not.
		local function perch(p: BasePart): boolean
			if not p.CanCollide then
				return false
			end
			local cf, size = p.CFrame, p.Size
			local ext = (
				(cf.RightVector * size.X):Abs()
				+ (cf.UpVector * size.Y):Abs()
				+ (cf.LookVector * size.Z):Abs()
			) / 2
			local top = p.Position.Y + ext.Y - cy
			local flat = Vector2.new(p.Position.X - c.X, p.Position.Z - c.Z).Magnitude
			for _, id in C.BOSSES[site.id] or {} do
				local spec = Bosses.MINI[id]
				if
					flat - math.max(ext.X, ext.Z) <= REACH
					and top > C.STEP_UP
					and top + PERCH_ROOT <= spec.height + C.STEP_UP
					and math.min(ext.X, ext.Z) + STANDOFF > spec.swipeRadius
				then
					return true
				end
			end
			return false
		end
		local rng = Random.new(SEED + math.floor(c.X) * 7 + math.floor(c.Z))
		local overlap = OverlapParams.new()
		overlap.RespectCanCollide = true
		local placed = 0
		-- `count` props from `names` on dry, even ground clear of every solid part and of the approach lane, each
		-- finished to the clutter rule
		local function scatter(names: { string }?, count: number, s0: number, s1: number, how: string)
			if not names or #names == 0 then
				return
			end
			local tries = 0
			while count > 0 and tries < 40 do
				tries += 1
				local a = rng:NextNumber(0, math.pi * 2)
				local r = math.sqrt(rng:NextNumber(rMin * rMin, rMax * rMax))
				local x, z = c.X + math.cos(a) * r, c.Z + math.sin(a) * r
				local top = workspace:Raycast(V3(x, 3000, z), V3(0, -4000, 0), withWater)
				local near = stone and Vector2.new(x - stone.X, z - stone.Y).Magnitude < 30
				local inLane = math.abs(V3(x - c.X, 0, z - c.Z):Cross(face.Unit).Y) < LANE
				if near or inLane or not top or top.Material == M.Water or H.blocked(x, z, 6) then
					continue
				end
				local g = top.Position.Y
				if math.abs(ground(V3(x + 5, 0, z)) - g) > 3 or math.abs(ground(V3(x, 0, z + 5)) - g) > 3 then
					continue
				end
				local s = rng:NextNumber(s0, s1)
				if #workspace:GetPartBoundsInBox(CFrame.new(x, g + 6, z), V3(10, 10, 10) * s, overlap) > 0 then
					continue
				end
				local name = names[rng:NextInteger(1, #names)]
				local at = CFrame.new(x, g - 0.5, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				local model: Model
				if how == "fern" then
					model = (ferns :: Model):Clone()
					model:ScaleTo(s)
					model:PivotTo(at)
					model.Parent = m
				else
					model = HK.place(name, m, at, V3(s, s, s))
				end
				for _, part in model:GetDescendants() do
					if part:IsA("BasePart") then
						local hard = how == "rock" and table.find(SOLID, part.Name) ~= nil
						part.CanCollide = hard
						part.CanQuery = hard
						part.CanTouch = false
						if part.Material == M.Rock and part.MaterialVariant == "" then
							part.Color = ROCK_TINT -- reads as the terrain's own rock
						end
						if how == "fern" or math.max(part.Size.X, part.Size.Y, part.Size.Z) < 4 then
							part.CastShadow = false
						end
					end
				end
				local blocked = false
				for _, part in model:GetDescendants() do
					blocked = blocked or (part:IsA("BasePart") and perch(part))
				end
				if blocked then -- a rock the boss would have to walk round, with room on top: no free perch
					model:Destroy()
					continue
				end
				if how == "tree" then -- kit trees do not collide: an invisible trunk does
					local base = name:gsub("^Biome", ""):gsub("Sm$", "")
					local w = (TRUNK[base] or 5) * s * (if name:sub(-2) == "Sm" then 0.6 else 1)
					local h = model:GetExtentsSize().Y * 0.5
					local trunk = Kit.part(model, "Collider", V3(w, h, w), CFrame.new(x, g + h / 2, z), "Bark", true)
					trunk.Transparency = 1
					trunk.CastShadow = false
				end
				count -= 1
				placed += 1
				Kit.flush(10)
			end
		end
		scatter(TREES[biome], dress.trees, 0.8, 1.1, "tree")
		scatter(ROCKS[biome], dress.rocks, 0.7, 1.3, "rock")
		if ferns then
			scatter({ "FernBush" }, dress.ferns, 0.8, 1.4, "fern")
		end
		-- refuse a free perch (judged after the site is built, so a refused site is still in the place to inspect)
		local perches = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and perch(p) then
				table.insert(perches, `{p.Name} (top {math.floor(p.Position.Y + p.Size.Y / 2 - cy)})`)
			end
		end
		assert(#perches == 0, `{site.id}: free perches in the boss's reach: {table.concat(perches, ", ")}`)
		return `{site.id} ({kind}, {biome}) moved {moved}, dressed with {placed} props`
	end

	local done = {}
	for _, site in W.WILD_SITES do
		if only == nil or site.id == only then
			table.insert(done, build(site))
			Kit.flush(1)
		end
	end
	return table.concat(done, "; ")
end
