--!strict
-- The wild sites (WorldLayout.WILD_SITES, docs/MVP-SPEC.md "Wild sites"), blockout stage: one Model per site under
-- Workspace.Map.OpenWorld.WildSites, built from parts on the measured ground, facing the hub, with each site's
-- silhouette cue (a tower, spire, crag, ribcage or cap) tall enough to read from its road. Each beacon site first
-- levels its event arena: terrain inside WorldEventConfig.ARENA_RADIUS is cut and filled to one height (the median
-- ground 60 studs out), blended back to the old ground over PAD_BLEND; the height is kept on the WildSites folder
-- (attribute <id>PadY), so a rebuild reuses it and never grades twice (run again after a WorldTerrain rebuild of those
-- chunks: clear the attribute first). Each other site holds one greybox RewardMarker (attribute RewardKind: chest or
-- node) where its reward will go. Foliage and micro props standing in a site's footprint are moved to
-- ServerStorage.WildSitesCleared (kept, so they can be put back).
--   MapBuilder("WorldSites")            -- (re)builds every site
--   MapBuilder("WorldSites", "Sunwatch") -- (re)builds one
local SS = game:GetService("ServerStorage")
local V3 = Vector3.new
local M = Enum.Material
local PAD_BLEND = 50
local SHELL = 20 -- terrain is a shell this deep under the surface (WorldTerrain DEPTH): a cut refills it

return function(Kit: any, only: string?): string
	local W = Kit.shared("WorldLayout")
	local ARENA: number = Kit.shared("WorldEventConfig").ARENA_RADIUS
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
		if type(kept) == "number" and math.abs(ground(V3(site.at.X, 0, site.at.Y)) - kept) <= 3 then
			return kept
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
		local function brazier(name: string, x: number, z: number, top: number)
			local bowl = block(name, x, z, V3(3, 4, 3), top, "Iron")
			local flame = piece(name .. "Flame", CFrame.new(x, top + 1.2, z), V3(1.6, 1.6, 1.6), "Glow", false)
			Kit.tag(Kit.light(flame, Color3.fromRGB(255, 150, 64), 26, 1.4), "TorchFlicker")
			return bowl
		end
		local function banner(name: string, o: CFrame, look: string)
			piece(name, o, V3(5, 14, 0.4), look, false)
		end
		-- a column of rising air (the Playground system lifts a player inside it), up to a reward on high
		local function updraft(o: CFrame, height: number)
			local column = piece("Updraft", o, V3(14, height, 14), "Glow", false)
			column.Transparency = 1
			column.CanQuery = false
			column.CanTouch = false
			column.CastShadow = false
			Kit.tag(column, "Updraft")
		end
		-- where the site's reward (a chest, or a resource node) will stand; no system reads it yet
		local function reward(kindOf: string, o: CFrame)
			local mark = piece("RewardMarker", o, V3(4, 3, 3), "Iron")
			mark:SetAttribute("RewardKind", kindOf)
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
			local ray =
				piece("SunShaft", CFrame.new(0, 40, 10) * CFrame.Angles(0.35, 0, 0), V3(14, 80, 14), "Glow", false)
			ray.Transparency = 1 -- an invisible anchor: Rays draws the shaft
			Kit.tag(ray, "GodRay")
			brazier("Beacon", 0, 50, 8)
		elseif kind == "roost" then
			-- a crag of rock spires with bones round its foot; the tallest carries the nest ledge
			-- the ground round it rises 230 to 300 studs within 500, so the main spire stands taller still
			for i, s in { { 0, 0, 34, 270 }, { 26, 14, 22, 160 }, { -22, 18, 20, 110 }, { 8, -26, 16, 80 } } do
				block(`Spire{i}`, s[1], s[2], V3(s[3], 20, s[3]), s[4], "Rock", i * 0.7)
			end
			piece("Nest", CFrame.new(0, 271, 0), V3(40, 3, 40), "Timber")
			reward("chest", CFrame.new(6, 274.5, 4))
			updraft(CFrame.new(-26, 145, -10), 290) -- the way up: ride it and drift onto the nest
			for i = 1, 6 do
				local a = i * 1.05
				piece(
					`Bone{i}`,
					CFrame.new(math.cos(a) * 40, 2, math.sin(a) * 40) * CFrame.Angles(0, a, 0.3),
					V3(2, 2, 14),
					"Stone"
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
			brazier("Lookout", 6, -6, 52)
			reward("chest", CFrame.new(-4, 52.5, 4))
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
					brazier(`TowerFire{side}{back}`, side * 40, back * 40, top)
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
			brazier("Beacon", 0, 20, 4)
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
			brazier("BridgeLamp1", 5, -span / 2 + 8, deckY + 4)
			brazier("BridgeLamp2", -5, span / 2 - 8, deckY + 4)
			reward(
				"chest",
				CFrame.new(10, ground((f * CFrame.new(10, 0, -span / 2 + 6)).Position) - cy + 1.5, -span / 2 + 6)
			)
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
				block(`Stem{i}`, s[1], s[2], V3(s[4] * 0.18, 10, s[4] * 0.18), s[3], "BarkBirch")
				local cap = piece(`Cap{i}`, CFrame.new(s[1], s[3] + 3, s[2]), V3(s[4], 8, s[4]), "LeafGold")
				cap.Shape = Enum.PartType.Cylinder
				cap.Size = V3(8, s[4], s[4])
				cap.CFrame = f * CFrame.new(s[1], s[3] + 3, s[2]) * CFrame.Angles(0, 0, math.rad(90))
			end
			reward("node", CFrame.new(0, 98.5, 0))
			updraft(CFrame.new(0, 58, 42), 120) -- the way up to the tallest cap, clear of every cap above it
		elseif kind == "barrow" then
			-- a ring of standing stones round a hunters' fire, a barrow mound with its door, and tents
			for i = 0, 11 do
				local a = i / 12 * math.pi * 2
				block(`Stone{i}`, math.cos(a) * 44, math.sin(a) * 44, V3(6, 20, 4), 18 + (i % 3) * 5, "Rock", a)
			end
			brazier("Beacon", 6, 6, 3) -- off the centre, so the boss waits on the ground, not on the fire
			block("Mound", 0, 70, V3(40, 20, 30), 14, "Rock")
			block("MoundDoor", 0, 54, V3(8, 10, 3), 10, "NightStone")
			-- the king stone on the mound: the cue over the hub-side rise (113 studs up at 150, 171 at 300)
			block("KingStone", 0, 76, V3(12, 30, 9), 120, "Rock", 0.1)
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
			brazier("Fire1", -6, -10, 4)
			brazier("Fire2", 6, -10, 4)
			block("Spire", 0, 18, V3(5, 64, 5), 64, "WhiteStone")
			reward("chest", CFrame.new(0, 3.5, 9))
		elseif kind == "fossil" then
			-- the half-buried ribcage of something vast; its spine leads the eye down the road toward Cinderhold
			for i = 0, 9 do
				local z = -54 + i * 12
				block(`Vertebra{i}`, 0, z, V3(8, 8, 6), 10 + math.sin(i / 9 * math.pi) * 14, "Stone")
				if i >= 2 and i <= 8 then
					for side = -1, 1, 2 do
						local h = 40 + math.sin(i / 9 * math.pi) * 24
						piece(
							`Rib{i}{side}`,
							CFrame.new(side * 14, h / 2, z) * CFrame.Angles(0, 0, -side * 0.42),
							V3(3, h, 3),
							"Stone"
						)
					end
				end
			end
			block("Skull", 0, -66, V3(18, 14, 22), 12, "Stone")
			reward("chest", CFrame.new(0, 1.5, -6))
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
			end
			for i = 0, 7 do
				local a = i / 8 * math.pi * 2 + 0.2
				block(`Spike{i}`, math.cos(a) * 66, math.sin(a) * 66, V3(7, 30, 7), 34 + (i % 3) * 14, "Basalt", a)
			end
			block("Altar", 0, 0, V3(14, 6, 14), 7, "Basalt") -- the Warden waits on it between fights
			brazier("Beacon", 5, 5, 11)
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
			reward("chest", CFrame.new(8, 2.5, -10))
		end
		return `{site.id} ({kind}) moved {moved}`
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
