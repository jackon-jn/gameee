--!strict
-- Phase 2 of the gazebo hub re-theme (docs/MVP-SPEC.md, Spawn hub): swaps the greybox that
-- tools/world/gazebo_retheme.luau marked KitPlanned for the GazeboKit and DistrictPropsKit meshes (art/gazebo_kit,
-- art/district_props; in ServerStorage.GameeeKit through assemble_kit.luau). Every kit piece's origin is its base
-- centre and its front is local +Z.
-- - The dais steps and the kiosk base and table stay as invisible colliders (the table keeps its Readable tag); those
--   meshes are dressing only, so feet and rays meet the same flat shapes as before.
-- - The grimoire (hub Waystone), the rune rings and the spawn pads keep their models, tags and Hover/Pulse attributes;
--   the mesh goes inside them, so HubFx moves it with them. Spawn locations rise to the pad mesh top.
-- - Banners hang on all six columns, facing out; three Bush_A per hedge arc; the enchant crystal keeps its hover,
--   sparks and light on the mesh crystal; the cauldron smoke moves to the mesh stew; the cooking shop smoke goes to
--   the highest point of its house (the chimney), found with rays.
-- Replaced parts go to ServerStorage.GreyboxBackup.GazeboHub. Run once through Studio MCP execute_luau in Edit after
-- gazebo_retheme and vista_upgrade; swapped pieces lose KitPlanned, so a second run changes nothing.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local hub = (workspace :: any).Map.SpawnHub
local centre = hub.CenterSpawn
local gazebo = centre.Gazebo
local GOLD = Color3.fromRGB(226, 178, 74) -- gazebo_retheme's GOLD
local COL_R = 15 -- column ring radius (gazebo_retheme)
local HEDGE_R = 35.2 -- bush ring: just past the bottom step (r 32), inside the pads (r 42 - 4.3)

local backup: Instance = SS:FindFirstChild("GreyboxBackup") or Instance.new("Folder")
backup.Name = "GreyboxBackup"
backup.Parent = SS
local old: Instance = backup:FindFirstChild("GazeboHub") or Instance.new("Folder")
old.Name = "GazeboHub"
old.Parent = backup

local counts: { [string]: number } = {}
local retired = 0
local notes: { string } = {}

local function retire(inst: Instance)
	for _, d in { inst, unpack(inst:GetDescendants()) } do
		for _, tag in CS:GetTags(d) do
			if tag ~= "Pulse" and tag ~= "Hover" then
				table.insert(notes, "retired tag " .. tag .. " on " .. d:GetFullName())
			end
		end
	end
	inst:SetAttribute("From", inst:GetFullName())
	inst.Parent = old
	retired += 1
end

local function kit(name: string, cf: CFrame, parent: Instance, scale: number?): Model
	local source = KIT:FindFirstChild(name) :: Model?
	assert(source, "no kit piece " .. name)
	local m = source:Clone()
	m:SetAttribute("KitAsset", name)
	if scale then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			if p.Material == Enum.Material.Neon then
				p.CastShadow = false
			end
		end
	end
	m.Parent = parent
	counts[name] = (counts[name] or 0) + 1
	return m
end

-- Dressing: never stood on, touched or hit by a ray.
local function dressing(m: Model): Model
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		end
	end
	return m
end

local function part(m: Instance, name: string): BasePart
	local p = m:FindFirstChild(name, true)
	assert(p and p:IsA("BasePart"), m:GetFullName() .. " has no part " .. name)
	return p
end

-- Hidden collider: keeps its shape for feet, rays and prompts; the mesh shows.
local function hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
end

local function dir(deg: number): Vector3
	local a = math.rad(deg)
	return Vector3.new(math.sin(a), 0, math.cos(a))
end

-- At `at`, local +Z (a kit piece's front) along the flat direction `d`.
local function facing(at: Vector3, d: Vector3): CFrame
	return CFrame.lookAt(at, at - d)
end

local function inward(at: Vector3): Vector3
	return -Vector3.new(at.X, 0, at.Z).Unit
end

local G = part(gazebo, "Step1").Position.Y - 0.5
local TOP = G + 4

-- One handler per kit piece; each clears KitPlanned on what it swapped.
local handlers: { [string]: (inst: Instance) -> () } = {}

handlers.GazeboDais_A = function(dais)
	for k = 1, 4 do
		hide(part(dais, "Step" .. k))
	end
	retire(part(dais, "TopLip"))
	local plaque = part(dais, "NarratorPlaque")
	plaque.CFrame += Vector3.new(0, 0, 0.12) -- clear of the mesh's gold riser band (r 32.14)
	dressing(kit("GazeboDais_A", CFrame.new(0, G, 0), dais))
	dais:SetAttribute("KitPlanned", nil)
end

handlers.GazeboColumn_A = function(col)
	local at = part(col, "Shaft").Position
	local base = Vector3.new(at.X, TOP, at.Z)
	kit("GazeboColumn_A", facing(base, inward(base)), col.Parent :: Instance).Name = "Column"
	retire(col)
end

handlers.GazeboArch_A = function(arches)
	dressing(kit("GazeboArch_A", CFrame.new(0, TOP, 0), gazebo)).Name = "Arches"
	retire(arches)
end

local bannersDone = false
handlers.BannerRoyal_A = function(banner)
	retire(banner)
	if bannersDone then
		return
	end
	bannersDone = true
	for k = 0, 5 do
		local u = dir(30 + k * 60)
		local rod = Vector3.new(0, TOP + 15.6, 0) + u * (COL_R + 2) -- 2 out: the cloth's ripple clears the shaft
		dressing(kit("BannerRoyal_A", facing(rod - Vector3.new(0, 9.42, 0), u), gazebo)).Name = "Banner"
	end
end

handlers.OctPedestal_A = function(pedestal)
	kit("OctPedestal_A", CFrame.new(0, TOP, 0), gazebo, 1.5).Name = "GrimoirePedestal"
	retire(pedestal)
end

handlers.Grimoire_A = function(grimoire)
	local cover = (grimoire :: Model).PrimaryPart :: BasePart
	hide(cover) -- the Waystone: keeps its tag, attributes and light
	retire(part(grimoire, "Pages"))
	retire(part(grimoire, "Emblem"))
	local m = dressing(kit("Grimoire_A", cover.CFrame * CFrame.new(0, -cover.Size.Y / 2, 0), grimoire, 1.5))
	local boards = part(m, "ClothBlue")
	boards.Material = Enum.Material.Metal
	boards.Color = GOLD
	-- MVP-SPEC: a Waystone's Model is Persistent (the Hover helper had made this one Atomic).
	local model = grimoire :: Model
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	grimoire:SetAttribute("KitPlanned", nil)
end

handlers.RuneRing_A = function(ring)
	local r = if ring.Name == "RuneRing2" then 23 else 19
	for _, p in ring:GetChildren() do
		if p.Name == "Rune" then
			retire(p)
		end
	end
	dressing(kit("RuneRing_A", ((ring :: Model).PrimaryPart :: BasePart).CFrame, ring, r / 19))
	ring:SetAttribute("KitPlanned", nil)
end

handlers.SpawnPad_A = function(pad)
	local ringPart = part(pad, "Ring")
	local at = Vector3.new(ringPart.Position.X, G, ringPart.Position.Z)
	for _, p in pad:GetChildren() do
		if p.Name == "Ring" or p.Name == "Disc" or p.Name == "Glyph" then
			retire(p)
		end
	end
	local m = kit("SpawnPad_A", facing(at, inward(at)), pad)
	local glow = part(m, "Glow")
	CS:AddTag(glow, "Pulse")
	glow:SetAttribute("PulseLow", 0)
	glow:SetAttribute("PulseHigh", 0.35)
	glow:SetAttribute("PulsePeriod", 2.4)
	-- The greybox light pillar read as a frosted box up close; rising gold motes mark the pad instead.
	retire(part(pad, "Pillar"))
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(Color3.fromRGB(255, 214, 120))
	motes.LightEmission = 1
	motes.Rate = 6
	motes.Lifetime = NumberRange.new(2, 3.2)
	motes.Speed = NumberRange.new(1.5, 3)
	motes.SpreadAngle = Vector2.new(8, 8)
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.7, 0.15),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new(0.1, 1)
	motes.Parent = glow
	-- A soft camera-facing beam makes the pad read as glowing by day (the Neon disc alone looked like marble).
	local a0 = Instance.new("Attachment")
	a0.Name = "BeamBase"
	a0.Position = Vector3.new(0, 0.1, 0)
	a0.Parent = glow
	local a1 = Instance.new("Attachment")
	a1.Name = "BeamTop"
	a1.Position = Vector3.new(0, 7, 0)
	a1.Parent = glow
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = 6, 5
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 205, 110))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	beam.Segments = 1
	beam.Parent = glow
	local spawn = pad:FindFirstChildWhichIsA("SpawnLocation") :: SpawnLocation
	spawn.CFrame += Vector3.new(0, G + 0.8 - (spawn.Position.Y + spawn.Size.Y / 2), 0) -- top on the mesh's top
	pad:SetAttribute("KitPlanned", nil)
end

handlers.EnchantPedestal_A = function(enchant)
	local base = part(enchant, "Base")
	local oldCrystal = enchant:FindFirstChild("Crystal") :: Model
	local m = kit("EnchantPedestal_A", CFrame.new(base.Position - Vector3.new(0, base.Size.Y / 2, 0)), enchant)
	local spin = Instance.new("Model")
	spin.Name = "Crystal"
	local crystal = part(m, "CrystalGlow")
	crystal.CanCollide, crystal.CanQuery, crystal.CanTouch = false, false, false -- it hovers
	crystal.Parent = spin
	spin.PrimaryPart = crystal
	for _, fx in part(oldCrystal, "Crystal"):GetChildren() do
		fx.Parent = crystal -- sparks and light
	end
	for _, name in { "HoverAmp", "HoverPeriod", "Spin", "Hover" } do
		spin:SetAttribute(name, oldCrystal:GetAttribute(name))
	end
	CS:AddTag(spin, "Hover")
	spin.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	spin.Parent = m
	retire(base)
	retire(part(enchant, "Plate"))
	retire(oldCrystal)
	enchant:SetAttribute("KitPlanned", nil)
end

handlers.PotionShelf_A = function(shelf)
	local sf = part(shelf, "Shelf").CFrame * CFrame.new(0, -2.25, 0)
	kit("PotionShelf_A", sf, shelf.Parent :: Instance).Name = "PotionShelf"
	retire(shelf)
end

handlers.Cauldron_A = function(cauldron)
	local at = part(cauldron, "Pot").Position - Vector3.new(0, 1.3, 0)
	local m = kit("Cauldron_A", CFrame.new(at), cauldron.Parent :: Instance)
	m.Name = "Cauldron"
	for _, fx in part(cauldron, "Stew"):GetChildren() do
		fx.Parent = part(m, "Glow") -- steam
	end
	retire(cauldron)
end

handlers.GuildCrest_A = function(crest)
	-- The greybox faces out along -Z; the mesh's front is +Z, so it turns half round.
	local cf = part(crest, "Rim").CFrame * CFrame.new(0, -3.2, 0) * CFrame.Angles(0, math.pi, 0)
	dressing(kit("GuildCrest_A", cf, crest.Parent :: Instance)).Name = "GuildCrest"
	retire(crest)
end

handlers.ArcheryTarget_A = function(target)
	local sum, n = Vector3.zero, 0
	for _, p in target:GetChildren() do
		if p.Name == "Leg" and p:IsA("BasePart") then
			sum += p.Position
			n += 1
		end
	end
	assert(n == 2, target:GetFullName() .. " legs")
	local mid = sum / n
	kit("ArcheryTarget_A", CFrame.new(mid.X, mid.Y - 3, mid.Z + 0.6), target.Parent :: Instance).Name = "ArcheryTarget"
	retire(target)
end

handlers.MapKiosk_A = function(kiosk)
	local base = part(kiosk, "Base")
	local mapTable = part(kiosk, "Table")
	local kf = base.CFrame * CFrame.new(0, -1.6, 0)
	hide(base)
	hide(mapTable) -- keeps the Readable tag and Page
	local m = dressing(kit("MapKiosk_A", kf, kiosk))
	for _, p in kiosk:GetChildren() do
		if p:IsA("BasePart") and p ~= base and p ~= mapTable then
			if p.Name == "Holo" then
				local light = p:FindFirstChildWhichIsA("PointLight")
				if light then
					light.Parent = part(m, "Rune")
				end
			end
			retire(p)
		end
	end
	kiosk:SetAttribute("KitPlanned", nil)
end

handlers.Bush_A = function(hedges)
	local rng = Random.new(15)
	for k = 0, 5 do
		for _, off in { 23, 30, 37 } do -- the old hedge arc, k*60 + 20..40 (a gap faces each pad)
			local at = dir(k * 60 + off) * HEDGE_R + Vector3.new(0, G, 0)
			local cf = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
			kit("Bush_A", cf, hedges, rng:NextNumber(0.9, 1.1)).Name = "Bush"
		end
	end
	for _, h in hedges:GetChildren() do
		if h.Name == "Hedge" then
			retire(h)
		end
	end
	hedges:SetAttribute("KitPlanned", nil)
end

local planned: { Instance } = {}
for _, d in hub:GetDescendants() do
	if d:GetAttribute("KitPlanned") ~= nil then
		table.insert(planned, d)
	end
end
for _, inst in planned do
	local name = inst:GetAttribute("KitPlanned") :: string
	local handler = handlers[name]
	if handler then
		handler(inst)
	else
		table.insert(notes, "no handler for " .. name .. " on " .. inst:GetFullName())
	end
	task.wait()
end

-- Cooking shop smoke: from the house's highest point (its chimney), not the middle of its roof.
local cooking = hub.EastDistrict.CookingShop
local house = cooking:FindFirstChild("CookingShop") :: Model?
local smoke = cooking:FindFirstChild("ChimneySmoke") :: BasePart?
if house and smoke and not smoke:GetAttribute("OnChimney") then
	local cf, size = house:GetBoundingBox()
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { house }
	local top: Vector3? = nil
	for i = 0, 24 do
		for j = 0, 24 do
			local from = cf * CFrame.new((i / 24 - 0.5) * size.X, size.Y, (j / 24 - 0.5) * size.Z)
			local hit = workspace:Raycast(from.Position, Vector3.new(0, -2 * size.Y, 0), rp)
			if hit and (top == nil or hit.Position.Y > top.Y) then
				top = hit.Position
			end
		end
	end
	if top then
		smoke.Position = top + Vector3.new(0, 0.5, 0)
		smoke:SetAttribute("OnChimney", true)
		table.insert(notes, string.format("chimney smoke at %.1f, %.1f, %.1f", top.X, top.Y, top.Z))
	end
end

-- Gate 1 note: Metal gold reads olive-brown at pad eye height, so the guide ring and the forge line go flat bright gold.
for _, d in hub:GetDescendants() do
	if d:IsA("BasePart") and (d.Name == "RingSegment" or d.Name == "ForgeGuideLine") then
		d.Material = Enum.Material.SmoothPlastic
		d.Color = Color3.fromRGB(244, 200, 96)
	end
end

hub:SetAttribute("KitSwap", true)
local c = {}
for k, v in counts do
	table.insert(c, k .. "=" .. v)
end
table.sort(c)
return string.format(
	"%s | retired %d | G=%.2f | notes: %s",
	table.concat(c, " "),
	retired,
	G,
	#notes > 0 and table.concat(notes, " ; ") or "none"
)
