--!strict
-- The special places: Hilltop Shrine, Temple Ruins, the Sealed Catacombs, the Crystal Mine Gate, the volcano ring
-- round Cinderhold and its landing on the west coast. Positions and sizes come from SpecialSitesRuins and
-- SpecialSitesVolcano; this module only makes the parts.
-- MB("SpecialSites") builds the greybox: grey walls, green floors, blue route, yellow things to use, red danger,
-- purple landmark masses, orange frames. MB("SpecialSites", "art") builds the same pieces in the colours of each
-- place, with lamps, and makes the things to use live: the tags and attributes their systems read.
-- In the greybox they are plain blocks that only name their use in a `PlannedUse` attribute.
-- Replaces Workspace.Map.SpecialSites and touches nothing else. Map step 18b is the only way to build it: that step
-- runs after the plateau step and before WorldZones, WorldGrass, WorldHearth and TriCut. WorldAll does not build it.
local rgb = Color3.fromRGB

local GREYBOX: { [string]: Color3 } = {
	Wall = rgb(150, 150, 150),
	Walk = rgb(96, 170, 96),
	Route = rgb(70, 120, 220),
	Use = rgb(240, 200, 50),
	Danger = rgb(210, 50, 50),
	Mass = rgb(140, 90, 180),
	Frame = rgb(230, 130, 50),
}
local TRIANGLES: { [string]: number } = { Block = 12, Wedge = 8, CornerWedge = 6, Cylinder = 96 }
-- Thin dressing: its shadow costs a draw and shows nothing.
local NO_SHADOW = { TrailFlag = true, Fern = true, GraveGrass = true, GraveFlower = true, DryGrass = true }
local OWNER = "jackon-jn"

-- Kept for the walk and the triangle counts, but neither seen nor touched.
local function hide(part: BasePart)
	part.Transparency, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = 1, false, false, false, false
end

-- What a photo taken at each spot is captioned with.
local CAPTIONS = { LookoutBench = "The Hilltop Shrine", SkeletonView = "Cinderhold", RidgeView = "Ember Landing" }

-- What each planned use becomes. The numbers behind them are in src/shared: SiteChests, Readables, MiningConfig,
-- Townsfolk and SwimConfig.
local function live(Kit: any, part: BasePart, row: any)
	local use = row.use
	if use == "Readable" or use == "Signpost" then
		assert(Kit.shared("Readables").PAGES[row.name], `SpecialSites: no Readables page {row.name}`)
		local read = part
		if row.reach then -- the piece hangs out of reach: its prompt sits on a part of its own, `reach` studs under it
			local at = CFrame.new(part.CFrame.Position - Vector3.new(0, row.reach, 0))
			read = Kit.part(part.Parent, `{row.name}Prompt`, Vector3.one, at, "HPaper", false)
			hide(read)
		end
		Kit.tag(read, "Readable", { Page = row.name })
	elseif use == "Lava" then
		-- The server's LavaZone rule reads a Part: an unseen one in the lava's own shape, standing 0.9 studs over it, so
		-- feet on the lava are inside. A cylinder's own X axis is its height.
		local round = (part :: any).Shape == Enum.PartType.Cylinder
		local grow = if round then Vector3.new(1.8, 0, 0) else Vector3.new(0, 1.8, 0)
		local zone = Kit.part(part.Parent, "LavaZone", part.Size + grow, part.CFrame, "HPaper", false)
		if round then
			zone.Shape = Enum.PartType.Cylinder
		end
		hide(zone)
		Kit.tag(zone, "Lava")
	elseif use == "PhotoSpot" then
		assert(CAPTIONS[row.name], `SpecialSites: no caption for {row.name}`)
		Kit.tag(part, use, { Label = CAPTIONS[row.name] })
	elseif use == "CookingFire" then
		Kit.tag(part, use)
	elseif use == "StarLanding" then
		Kit.tag(part, use, { Label = "the hilltop shrine" })
	elseif use == "RuneRing" then
		Kit.tag(part, use, { SpinSpeed = 6 })
	elseif use == "NPC_Anchor" then
		local person = Kit.shared("Townsfolk").PASSERSBY[string.lower(row.name)]
		assert(person, `SpecialSites: nobody to stand at {row.name}`)
		hide(part)
		Kit.tag(part, use, { Role = "Townsfolk", Giver = person.id, Label = person.name })
	elseif use == "Iron ore" or use == "Amethyst ore" or use == "Starglass ore" then
		hide(part) -- the server stands the real rock here (MiningConfig.SPOTS), on the bed of stone beside it
	else
		-- The skiffs come from SwimConfig.MOORINGS: the post at the jetty stays a post.
		assert(use == "Skiff mooring", `SpecialSites: nothing makes a {use}`)
	end
end

-- The same Model, prompt and lid as every other chest (WorldSea), made of the parts of this place's chest.
local function chest(Kit: any, folder: Instance, body: BasePart): Model
	local model = Kit.model(folder, body.Name)
	body.Parent = model
	model.PrimaryPart = body
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Chest"
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	Kit.tag(model, "SeaChest", { ChestId = body.Name })
	return model
end

return function(Kit: any, mode: string?): string
	assert(mode == nil or mode == "art", `SpecialSites: unknown mode {mode}`)
	local art = mode == "art"
	local L: any = Kit.shared("WorldLayout")
	local map = workspace:FindFirstChild("Map")
	assert(map, "SpecialSites: no Workspace.Map")
	local old = map:FindFirstChild("SpecialSites")
	local owner = if old then old:GetAttribute("Owner") else OWNER
	assert(
		owner == OWNER,
		`SpecialSites: Workspace.Map.SpecialSites belongs to {owner}, not to {OWNER}: nothing changed`
	)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local function ground(x: number, z: number): number
		local hit = workspace:Raycast(Vector3.new(x, 1500, z), Vector3.new(0, -2000, 0), params)
		assert(hit, `SpecialSites: no terrain at {x}, {z}`)
		return hit.Position.Y
	end

	-- The old area goes only when the new one is complete: an error on the way leaves the map as it was.
	local sites = {}
	for _, layout in { script.Parent.SpecialSitesRuins, script.Parent.SpecialSitesVolcano } do
		for _, site in (require :: any)(layout)(ground, L) do
			table.insert(sites, site)
		end
	end

	local area = Instance.new("Folder")
	area.Name = "SpecialSites"
	area:SetAttribute("Owner", OWNER)
	area:SetAttribute("Greybox", not art)
	local report = {}
	for _, site in sites do
		local folder = Kit.folder(area, site.name)
		-- The masses are the outline seen from beyond the streaming radius (600): the only thing that is always there.
		local far = Kit.model(folder, "Far")
		far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local triangles, lights = 0, 0
		local box: Model? = nil -- the chest whose lid and bands come next
		for _, row in site.rows do
			local make = if row.shape == "Wedge" then Kit.wedge else Kit.part
			local home = if row.role == "Mass" or row.role == "Frame" then far else folder
			local part = make(home, row.name, row.size, row.cf, "HPaper", row.solid)
			if row.shape == "Cylinder" or row.shape == "CornerWedge" then
				part.Shape = (Enum.PartType :: any)[row.shape]
			end
			part.Color = if art then site.tones[row.tone] else GREYBOX[row.role]
			part.CanTouch = false
			if NO_SHADOW[row.name] or math.min(row.size.X, row.size.Y, row.size.Z) <= 1.5 then
				part.CastShadow = false
			elseif row.name == "TrailPost" then
				Kit.small(folder, part)
			end
			if row.use and not art then
				part:SetAttribute("PlannedUse", row.use)
			elseif row.use == "SeaChest" then
				box = chest(Kit, folder, part)
			elseif row.use then
				live(Kit, part, row)
			elseif box and row.name == "ChestLid" then
				part.Name = "Lid" -- what the client swings open, about its front edge, so that it rises
				part.Parent = box
				part:SetAttribute("Hinge", Vector3.new(0, -row.size.Y / 2, -row.size.Z / 2))
			elseif box and row.name == "ChestBand" then
				part.Parent = box
			end
			if art and row.glow then
				part.Material = Enum.Material.Neon
			end
			if art and row.flame then
				(require :: any)(script.Parent.Hearth).flame(part, row.flame)
			end
			if art and row.lamp then
				local light = Kit.light(part, site.tones.lamp, row.lamp, 1)
				if row.flame then
					Kit.tag(light, "TorchFlicker") -- the flicker goes on the light, not on the part
				end
				lights += 1
			end
			triangles += TRIANGLES[row.shape]
		end
		table.insert(report, `{site.name} {#site.rows} parts, {triangles} triangles, {lights} lights`)
	end
	if old then
		old:Destroy()
	end
	area.Parent = map
	return `SpecialSites {if art then "art" else "greybox"}: {table.concat(report, "; ")}`
end
