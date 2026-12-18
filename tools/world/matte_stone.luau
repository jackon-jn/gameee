--!strict
-- Matte stone pass (2026-12-17): swaps the cyan rune-texture bands, pads, trims and obelisks, the cyan Neon runes and
-- lantern cores for the matte stone looks in ReplicatedStorage.Shared.PBRMaterialRegistry, in every Map area we own.
-- It makes or retunes the registry's MaterialVariants in MaterialService, re-lays every "Paving" surface (plaza,
-- yards, wall walks: stone_brick_wall bricks) as flagstone and every cobble road as mossy setts, and lays one thin
-- gold inlay line along each plaza kerb segment. Spirit flora, anomalies, portals and abyss crystals keep their glow.
-- Every changed part keeps its old look in the attribute PbrOrig ("Material|Variant|r,g,b") and its look name in
-- PbrLook, so a second run retunes it from the registry and MODE = "Revert" puts it back.
-- Run through Studio MCP execute_luau in Edit, with Rojo synced. Run it again after any MapBuilder or kit rebuild.

local MODE = "Apply" -- "Apply" or "Revert"

local MS = game:GetService("MaterialService")
local RS = game:GetService("ReplicatedStorage")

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
local streets: Instance = map.SpawnHub.Streets
assert(table.find(AREAS, map.SpawnHub), "SpawnHub is not ours to change")

local Registry: any = (require :: any)((RS :: any).Shared.PBRMaterialRegistry:Clone()) -- a clone: no stale cache

local function isCyan(c: Color3): boolean
	return c.B > 0.55 and c.G > 0.5 and c.R < 0.55
end

local function rgbIs(c: Color3, r: number, g: number, b: number): boolean
	return math.round(c.R * 255) == r and math.round(c.G * 255) == g and math.round(c.B * 255) == b
end

local function encode(part: BasePart): string
	local c = part.Color
	return string.format(
		"%s|%s|%d,%d,%d",
		part.Material.Name,
		part.MaterialVariant,
		math.round(c.R * 255),
		math.round(c.G * 255),
		math.round(c.B * 255)
	)
end

local function restore(part: BasePart)
	local orig = part:GetAttribute("PbrOrig")
	if type(orig) ~= "string" then
		return
	end
	local mat, variant, r, g, b = string.match(orig, "^([^|]+)|([^|]*)|(%d+),(%d+),(%d+)$")
	assert(mat, `bad PbrOrig on {part:GetFullName()}`)
	part.Material = (Enum.Material :: any)[mat]
	part.MaterialVariant = variant :: string
	part.Color = Color3.fromRGB(tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number)
	part:SetAttribute("PbrOrig", nil)
	part:SetAttribute("PbrLook", nil)
end

if MODE == "Revert" then
	local n = 0
	for _, area in AREAS do
		for _, d in area:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("PbrOrig") ~= nil then
				restore(d)
				n += 1
			end
		end
	end
	local inlays = streets:FindFirstChild("KerbInlay")
	if inlays then
		inlays:Destroy()
	end
	return `reverted {n} parts`
end

-- 1. MaterialVariants from the registry
for name, v in Registry.VARIANTS do
	local mv: any = MS:FindFirstChild(name)
	if not mv then
		mv = Instance.new("MaterialVariant")
		mv.Name = name
		mv.Parent = MS
	end
	mv.BaseMaterial = (Enum.Material :: any)[v.base]
	mv.ColorMap = `rbxassetid://{v.color}`
	mv.NormalMap = `rbxassetid://{v.normal}`
	mv.RoughnessMap = `rbxassetid://{v.roughness}`
	mv.MetalnessMap = if v.metalness then `rbxassetid://{v.metalness}` else ""
	mv.StudsPerTile = v.studsPerTile
	mv.MaterialPattern = if v.organic then Enum.MaterialPattern.Organic else Enum.MaterialPattern.Regular
end

-- 2. Which look each part takes (nil = leave it alone)
local function lookFor(part: BasePart): string?
	local current = part:GetAttribute("PbrLook")
	if type(current) == "string" then
		return current -- already swapped: retune from the registry
	end
	local variant = part.MaterialVariant
	if part.Name == "DeckGold" then
		return "DarkAshlar" -- the 36-stud polished gold disc in the colonnade read as a glowing pool
	elseif part.Name == "SpawnPad" and variant == "Aev_GoldTrim" then
		return "Kerb" -- six 16-stud gold slabs round the plaza
	elseif variant == "Aev_RuneStone" then
		return Registry.RUNE_PARTS[part.Name] or Registry.RUNE_DEFAULT
	elseif variant == "Aev_CelestialRunestone" then
		return "InlayTeal"
	elseif part.Material == Enum.Material.Neon then
		if part.Name == "PadCore" then
			return "InlayGold"
		elseif isCyan(part.Color) and part.Name == "Rune" then
			return "InlayTeal"
		elseif isCyan(part.Color) and part.Name == "Glow" and part.Parent and part.Parent.Name == "LanternPost" then
			return "Firelight"
		end
	elseif variant == "Aev_CarvedStone" and rgbIs(part.Color, 215, 205, 190) then
		return "Flagstone" -- the old "Paving" look: brick-wall texture laid on floors
	elseif variant == "Aev_CobblePaving" then
		return "Cobble"
	end
	return nil
end

local counts: { [string]: number } = {}
local kerbs: { BasePart } = {}
for _, area in AREAS do
	for _, d in area:GetDescendants() do
		if d:IsA("BasePart") then
			local name = lookFor(d)
			if name then
				local look = Registry.LOOKS[name]
				assert(look, `no look {name}`)
				if d:GetAttribute("PbrOrig") == nil then
					d:SetAttribute("PbrOrig", encode(d))
				end
				d:SetAttribute("PbrLook", name)
				d.Material = (Enum.Material :: any)[look.material]
				d.MaterialVariant = look.variant or ""
				d.Color = look.color
				counts[name] = (counts[name] or 0) + 1
			end
			-- after the swap, so kerbs a MapBuilder rebuild already laid as setts (no PbrLook) get their inlay too
			if d.Name == "RuneRing" and d.MaterialVariant == Registry.LOOKS.Kerb.variant then
				table.insert(kerbs, d)
			end
		end
	end
end

-- 3. One thin gold line down the middle of each kerb segment (the segments run along their Z axis, thin on Y)
local old = streets:FindFirstChild("KerbInlay")
if old then
	old:Destroy()
end
local inlays = Instance.new("Folder")
inlays.Name = "KerbInlay"
local gold = Registry.LOOKS.InlayGold
for _, kerb in kerbs do
	local line = Instance.new("Part")
	line.Name = "Inlay"
	line.Anchored = true
	line.CanCollide = false
	line.CanTouch = false
	line.CanQuery = false
	line.CastShadow = false
	line.Material = (Enum.Material :: any)[gold.material]
	line.MaterialVariant = gold.variant or ""
	line.Color = gold.color
	line.Size = Vector3.new(Registry.KERB_INLAY_WIDTH, kerb.Size.Y, kerb.Size.Z)
	line.CFrame = kerb.CFrame * CFrame.new(0, 0.02, 0)
	line.Parent = inlays
end
inlays.Parent = streets

local rows = {}
for name, n in counts do
	table.insert(rows, `{name}={n}`)
end
table.sort(rows)
return `applied: {table.concat(rows, " ")}; kerb inlays={#kerbs}; skipped areas: {table.concat(skipped, ",")}`
