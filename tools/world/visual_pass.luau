--!strict
-- Visual and render-budget pass (2026-12-17), in every Map area we own, from ReplicatedStorage.Shared.GlowConfig and
-- VisualDirection:
--   Glow     windows and lamps tagged NightGlow were Neon by day: they become dark glass by day (Ambience turns them
--            amber at night); untagged house and tower window glows join NightGlow; flames take GlowConfig.FLAME;
--            spirit flora, fairy petals and the rift crystal are dimmed; golden-maple glow cores become leaves;
--            the World Tree crowns get one far-glow gold each.
--   Colour   rust canopies become ochre (AMBER_FOLIAGE), toy-red and toy-blue roofs are weathered, plastic roofs slate.
--   Texture  nature-kit leaves, pine, ivy and bark with no variant take a photo variant and a light tint
--            (FOLIAGE_TEXTURE), in our areas and in ServerStorage.GameeeKit; the leaf variants lose their metalness map.
--   Budget   no shadows from ground cover (NO_SHADOW_GROUPS) or parts under SHADOW_MIN_SIZE; non-colliding decoration
--            stops taking touch and raycast queries and keeps only a Box collision shape; solid scenery stops taking touch.
-- Every section is safe to run again. Undo: restore the place version saved before the run (version history).
-- Run through Studio MCP execute_luau in Edit, with Rojo synced:
--   return require(game.ServerStorage.WorldTools.visual_pass:Clone())

local CS = game:GetService("CollectionService")
local MS = game:GetService("MaterialService")
local RS = game:GetService("ReplicatedStorage")

local Glow: any = (require :: any)((RS :: any).Shared.GlowConfig:Clone())
local Visual: any = (require :: any)((RS :: any).Shared.VisualDirection:Clone())

local map: any = (workspace :: any).Map
local AREAS: { Instance } = {}
local skipped: { string } = {}
for _, area in map:GetChildren() do
	if area:GetAttribute("Owner") == "jackon-jn" then
		table.insert(AREAS, area)
	else
		table.insert(skipped, area.Name)
	end
end

local function rgbIs(c: Color3, r: number, g: number, b: number): boolean
	return math.round(c.R * 255) == r and math.round(c.G * 255) == g and math.round(c.B * 255) == b
end

local function modelName(p: Instance): string
	local m = p:FindFirstAncestorWhichIsA("Model")
	return if m then m.Name else ""
end

local function hasVariant(name: string): boolean
	return MS:FindFirstChild(name, true) ~= nil
end

local parts: { BasePart } = {}
for _, area in AREAS do
	for _, d in area:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
end

local counts: { [string]: number } = {}
local function count(key: string)
	counts[key] = (counts[key] or 0) + 1
end

local DAY_GLASS = (Enum.Material :: any)[Glow.DAY_GLASS.material]
-- tagged parts that go dark by day: windows, lanterns, and the hub's orbs (unlit crystal by day, lit at night)
local WINDOW_NAMES = {
	Glow = true,
	ShaftWindow = true,
	LobbyWindow = true,
	Lantern = true,
	CrownOrb = true,
	AltarOrb = true,
	EnchantOrb = true,
	Sun = true,
	LedgerStar = true,
}
local FLAME_NAMES = { BrazierFlame = true, FlankFlame = true, HearthFire = true }
local FLAME_CORE = Glow.FLAME_CORE
local FLAME_MODELS = { Brazier_A = true, BiomeCampfire = true, Campfire = true }
local MAPLE_MODELS = { BiomeMapleGolden = true, BiomeMapleGoldenSm = true }
local LAMP_MODELS = { LampPost_A = true, LanternPost = true }
-- untagged warm glows inside these models stay as they are (magic props)
local KEEP_MODELS = { SpiritStag = true, WkAstrolabe = true }
local OLD_CRYSTAL = { 110, 230, 255 } -- tools/world/vista_hook.luau's cyan gorge crystals before this pass

local function isOldWarm(c: Color3): boolean
	return c.R > 0.97 and c.G > 0.75 and c.B < 0.7 -- the old pale yellow family (255, 196..230, 110..170)
end

-- Glow ---------------------------------------------------------------------------------------------------------------
local leafVariant = if hasVariant("Aev_GoldenLeaf") then "Aev_GoldenLeaf" else ""
for _, p in parts do
	local tagged = CS:HasTag(p, "NightGlow")
	local model = modelName(p)
	local untaggedGlow = not tagged and p.Name == "Glow" and p.Material == Enum.Material.Neon
	if
		p.Material == Enum.Material.Neon
		and ((tagged and FLAME_NAMES[p.Name]) or (untaggedGlow and FLAME_MODELS[model]))
	then
		p.Color = Glow.FLAME
		p.Transparency = FLAME_CORE.transparency
		if p:IsA("Part") and p.Shape == Enum.PartType.Ball and p.Size.X > FLAME_CORE.maxSize then
			p.Size = Vector3.one * FLAME_CORE.maxSize -- shrinks around its centre, down into the bowl
		end
		count("flame")
	elseif tagged and WINDOW_NAMES[p.Name] and p.Material == Enum.Material.Neon then
		local glow = p:GetAttribute("GlowColor")
		if typeof(glow) ~= "Color3" or isOldWarm(glow) then
			p:SetAttribute(
				"GlowColor",
				if string.find(p.Name, "Window") or p.Name == "Glow" then Glow.NIGHT_WINDOW else Glow.NIGHT_LAMP
			)
		end
		p.Material = DAY_GLASS
		p.Color = Glow.DAY_GLASS.color
		count("dayGlass")
	elseif not tagged and p.Material == Enum.Material.Neon and MAPLE_MODELS[model] then
		p.Material = Enum.Material.LeafyGrass -- glowing leaves read as lamps; the maple keeps its gold as leaves
		p.MaterialVariant = leafVariant
		p.Color = Visual.AMBER_FOLIAGE[1]
		count("mapleCore")
	elseif untaggedGlow and LAMP_MODELS[model] then
		p:SetAttribute("GlowColor", Glow.NIGHT_LAMP) -- lamps burn at night only; Ambience also switches their light
		p.Material = DAY_GLASS
		p.Color = Glow.DAY_GLASS.color
		CS:AddTag(p, "NightGlow")
		count("lampTagged")
	elseif untaggedGlow and isOldWarm(p.Color) and not KEEP_MODELS[model] then
		p:SetAttribute("GlowColor", Glow.NIGHT_WINDOW)
		p.Material = DAY_GLASS
		p.Color = Glow.DAY_GLASS.color
		CS:AddTag(p, "NightGlow")
		count("windowTagged")
	elseif p.Material == Enum.Material.Neon and p.Name == "Glow" and rgbIs(p.Color, 120, 230, 200) then
		p.Color = Glow.SPIRIT_FLORA
		count("flora")
	elseif p.Material == Enum.Material.Neon and p.Name == "PetalGlow" and rgbIs(p.Color, 150, 230, 255) then
		p.Color = Glow.FAIRY_PETAL
		count("petal")
	elseif p.Name == "Crystal" and rgbIs(p.Color, OLD_CRYSTAL[1], OLD_CRYSTAL[2], OLD_CRYSTAL[3]) then
		p.Color = Glow.RIFT_CRYSTAL
		count("crystal")
	end
	for _, light in p:GetChildren() do
		if light:IsA("PointLight") and rgbIs(light.Color, OLD_CRYSTAL[1], OLD_CRYSTAL[2], OLD_CRYSTAL[3]) then
			light.Color = Glow.RIFT_CRYSTAL
			count("crystalLight")
		end
	end
	if CS:HasTag(p, "FarGlow") then
		local crown = string.match(p.Name, "^(WtCrown%u)")
		if crown and Glow.CROWN_TONES[crown] then
			p:SetAttribute("GlowColor", Glow.CROWN_TONES[crown])
			count("crown")
		end
	end
end

-- Colour -------------------------------------------------------------------------------------------------------------
local function isRust(c: Color3): boolean
	return c.G > 0 and c.R / c.G > 1.4 and c.R > 0.45 and c.B < c.G
end

local slateVariant = if hasVariant("Aev_SlateRoof") then "Aev_SlateRoof" else ""
local tones = Visual.AMBER_FOLIAGE
for _, p in parts do
	local name = p.Name
	if p.Material == Enum.Material.LeafyGrass and string.find(name, "Leaf") and isRust(p.Color) then
		local pos = p.Position
		local tone = tones[(math.floor(pos.X) * 73856093 + math.floor(pos.Z) * 19349663) % #tones + 1]
		if string.find(name, "Dark") then
			tone = tone:Lerp(Color3.new(0, 0, 0), 1 - Visual.AMBER_SHADE)
		end
		p.Color = tone
		count("canopy")
	elseif string.find(name, "Roof") then
		if p.Material == Enum.Material.ClayRoofTiles and p.MaterialVariant == "" and rgbIs(p.Color, 150, 70, 52) then
			p.Color = Visual.ROOF_TERRACOTTA
			count("roofTerracotta")
		elseif p.Material == Enum.Material.Plastic then
			p.Material = Enum.Material.RoofShingles
			p.MaterialVariant = slateVariant
			p.Color = Visual.ROOF_SLATE
			count("roofSlate")
		elseif
			(p.MaterialVariant == "Aev_BlueRoofTiles" or p.MaterialVariant == "Aev_TerracottaRoof")
			and rgbIs(p.Color, 255, 255, 255)
		then
			p.Color = Visual.ROOF_TILE_TINT
			count("roofTint")
		end
	end
end

-- Texture ------------------------------------------------------------------------------------------------------------
for _, name in Visual.LEAF_VARIANTS_MATTE do
	local variant = MS:FindFirstChild(name, true)
	if variant and variant:IsA("MaterialVariant") and variant.MetalnessMap ~= "" then
		variant:SetAttribute("OldMetalnessMap", variant.MetalnessMap)
		variant.MetalnessMap = ""
		count("leafMatte")
	end
end

local textured: { BasePart } = table.clone(parts)
local kit = game:GetService("ServerStorage"):FindFirstChild("GameeeKit")
if kit then
	for _, d in kit:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(textured, d)
		end
	end
end
for _, p in textured do
	local look = Visual.FOLIAGE_TEXTURE[p.Name]
	if look and p.MaterialVariant == "" and hasVariant(look.variant) then
		local base = (MS:FindFirstChild(look.variant, true) :: any).BaseMaterial
		local model = p:FindFirstAncestorWhichIsA("Model")
		local pos = if model then model:GetPivot().Position else p.Position
		p.Material = base
		p.MaterialVariant = look.variant
		p.Color = look.tones[(math.floor(pos.X) * 73856093 + math.floor(pos.Z) * 19349663) % #look.tones + 1]
		count("texture" .. p.Name)
	end
end

-- Budget -------------------------------------------------------------------------------------------------------------
local noShadow: { [Instance]: boolean } = {}
for _, area in AREAS do
	for _, groupName in Visual.NO_SHADOW_GROUPS do
		local group = area:FindFirstChild(groupName)
		if group then
			noShadow[group] = true
		end
	end
end

local function underNoShadow(p: Instance): boolean
	for group in noShadow do
		if p:IsDescendantOf(group) then
			return true
		end
	end
	return false
end

-- A part is plain when nothing reads it: no tag or attribute of its own (matte_stone's PbrOrig/PbrLook aside), no tag on a
-- model above it, no prompt or click detector, and no class that works by touch.
local function isPlain(p: BasePart): boolean
	if #CS:GetTags(p) > 0 or p:IsA("SpawnLocation") or p:IsA("Seat") or p:IsA("VehicleSeat") then
		return false
	end
	for name in p:GetAttributes() do
		if name ~= "PbrOrig" and name ~= "PbrLook" then
			return false
		end
	end
	if p:FindFirstChildWhichIsA("ProximityPrompt", true) or p:FindFirstChildWhichIsA("ClickDetector", true) then
		return false
	end
	local node = p.Parent
	while node and node ~= map do
		if #CS:GetTags(node) > 0 or node:FindFirstChildWhichIsA("ClickDetector") then
			return false
		end
		node = node.Parent
	end
	return true
end

local fidelityFailed = 0
for _, p in parts do
	if p.CastShadow then
		local size = p.Size
		if math.max(size.X, size.Y, size.Z) < Visual.SHADOW_MIN_SIZE or underNoShadow(p) then
			p.CastShadow = false
			count("shadowOff")
		end
	end
	if isPlain(p) then
		if not p.Anchored and #p:GetJoints() == 0 then
			p.Anchored = true -- loose by mistake; lifts and other moving parts have joints
			count("anchored")
		end
		if p.CanCollide then
			if p.Anchored and p.CanTouch then
				p.CanTouch = false -- still solid, and still found by raycasts (camera, foot placement)
				count("touchOff")
			end
			continue
		end
		if p.CanTouch or p.CanQuery then
			p.CanTouch = false
			p.CanQuery = false
			count("queryOff")
		end
		if p:IsA("MeshPart") and p.CollisionFidelity ~= Enum.CollisionFidelity.Box then
			local ok = pcall(function()
				(p :: any).CollisionFidelity = Enum.CollisionFidelity.Box
			end)
			if ok then
				count("boxCollision")
			else
				fidelityFailed += 1
			end
		end
	end
end

local keys = {}
for k in counts do
	table.insert(keys, k)
end
table.sort(keys)
local report = { `areas: {#AREAS} ({#parts} parts); skipped (not ours): {table.concat(skipped, ", ")}` }
for _, k in keys do
	table.insert(report, `{k}: {counts[k]}`)
end
if fidelityFailed > 0 then
	table.insert(report, `boxCollision failed: {fidelityFailed}`)
end
return table.concat(report, "\n")
