--!strict
-- Takes the last photo and generated stone, plaster, timber and roof pictures off the capital: every visible part of
-- Map.SpawnHub that still wears one gets the painted look that replaced it. Builders that run again read the new rows
-- of aev_materials by themselves; this is for what stands already. The plaza's two bands and the spawn pads leave their
-- dark setts for the registry's Kerb row. Safe to run again. Run it after the capital's builders, before slim_buildings.
-- "roads" does it for the Waystones and the kit's signposts of the open world, which stood black beside bright roads:
-- the tint stays, the dark photo goes, and the stones at a signpost's foot take the lighter tint of WorldSites. Carved
-- stone keeps its variant there, whose maps are light now (PbrMaps SAME).
-- "stones" gives the villages, the kit ruins and the citadel their own stone where a part shows the terrain's (Kit.stone),
-- and the watchtowers planks. Run it again after one of STONE_GROUPS is built from the kit, whose templates stay plain.
-- "plain" walks all our areas and both kits: leaves that name no variant turn smooth in their own colour, plain runes take
-- the rune stone. Run it after every builder that still makes plain Grass or LeafyGrass leaves, and before "stones".
-- "lighter" lifts the two dark tints over the leaf photo, "darker" puts exactly those back.
local CapitalParts = require(script.Parent.CapitalParts)

type Finish = CapitalParts.Finish

local C = Color3.fromRGB

-- Old picture -> its row in aev_materials.
local ROWS: { [string]: string } = {
	Aev_CarvedStone = "Stone",
	Aev_WeatheredStone = "DarkStone",
	Aev_IvoryStone = "WhiteStone",
	Aev_WeatheredMarble = "WhiteStone",
	Aev_PlasterWall = "Plaster",
	Aev_DarkTimber = "Timber",
	Aev_AgedTimber = "Wood",
	Aev_SlateRoof = "Roof",
	Aev_SlateRoofTiles = "Roof",
	Aev_BlueRoofTiles = "RoofBlue",
	Aev_TerracottaRoof = "RoofRed",
}
-- The registry's photo stones change here only, as the intro's stage and every other area read those rows too.
local STONES: { [string]: Finish } = {
	Pbr_Flagstone = { look = "PlazaPaving", tone = C(172, 166, 152) },
	Pbr_MossCobble = { look = "PlazaPaving", tone = C(150, 146, 130) },
	Pbr_DarkAshlar = { look = "CastleAshlar", tone = C(118, 114, 108) },
	Pbr_KerbSetts = { look = "Kerb", tone = C(206, 198, 182) },
}

local ROCK_TINT = C(196, 188, 176)

local STONE_GROUPS = {
	"Ashford.Grey",
	"Millbrook.Grey",
	"Pinehollow.Grey",
	"Riverbend.Grey",
	"SpawnHub.SpawnGrove",
	"OpenWorld.KitDress.Trees",
	"OpenWorld.LandmarkGreybox.CitadelGreybox",
	"OpenWorld.MicroPois",
	"OpenWorld.VistaHook.CathedralRuins",
	"OpenWorld.WildSites.BarrowCamp",
	"OpenWorld.WildSites.FrontierWatch",
}

-- What the kits and builders call a leaf. Ground laid on stone (Isle, Bank, Mound, CliffCap) wears the terrain's photo on
-- purpose and is not here.
local LEAVES: { [string]: boolean } = {}
for _, name in
	string.split(
		"Grass Moss Ivy Leaf LeafDark LeafGold LeafAutumn Pine Fern Grip Stem Strand Leaves Cap Hedge HerbBundle"
			.. " SkyTrees_Leaf SkyTrees_LeafGold",
		" "
	)
do
	LEAVES[name] = true
end

-- FoliageKit's old and new tint. No other part has the new ones, so "darker" finds only what "lighter" changed.
local LEAF_TONES = {
	{ C(104, 112, 58), C(191, 197, 139) }, -- Leaf of the oaks
	{ C(74, 100, 52), C(161, 171, 113) }, -- Fern
}

local function report(counts: { [string]: number }): string
	local notes = {}
	for name, n in counts do
		table.insert(notes, `{name} {n}`)
	end
	table.sort(notes)
	return `repainted: {table.concat(notes, ", ")}`
end

-- Shows every part of our areas and of the two kits to `paint`, which returns what it changed there, if anything.
local function everywhere(paint: (BasePart) -> string?): string
	local roots: { Instance } = {}
	for _, area in (workspace :: any).Map:GetChildren() do
		if area:GetAttribute("Owner") == "jackon-jn" then
			table.insert(roots, area)
		end
	end
	for _, name in { "GameeeKit", "FoliageKit" } do
		local kit = game:GetService("ServerStorage"):FindFirstChild(name)
		if kit then
			table.insert(roots, kit)
		end
	end
	local counts: { [string]: number } = {}
	for _, root in roots do
		for _, part in root:GetDescendants() do
			local what = if part:IsA("BasePart") then paint(part) else nil
			if what then
				counts[what] = (counts[what] or 0) + 1
			end
		end
	end
	return report(counts)
end

local function plain(part: BasePart): string?
	if part.MaterialVariant ~= "" then
		return nil
	elseif (part.Name == "HRune" or part.Name == "Rune") and part.Material == Enum.Material.Slate then
		part.MaterialVariant = "Aev_RuneStone2"
	elseif
		LEAVES[part.Name] and (part.Material == Enum.Material.Grass or part.Material == Enum.Material.LeafyGrass)
	then
		part.Material = Enum.Material.SmoothPlastic
	else
		return nil
	end
	return part.Name
end

local function tones(from: number, to: number): string
	return everywhere(function(part)
		for _, pair in LEAF_TONES do
			if part.MaterialVariant == "Aev_LeafCanopy" and part.Color:ToHex() == pair[from]:ToHex() then
				part.Color = pair[to]
				return part.Name
			end
		end
		return nil
	end)
end

local function stones(Kit: any): string
	local notes = {}
	for _, path in STONE_GROUPS do
		local names, n = string.split(path, "."), 0
		local at = Kit.area(table.remove(names, 1), "jackon-jn") :: any
		for _, name in names do
			at = at[name]
		end
		for _, part in at:GetDescendants() do
			if part:IsA("BasePart") then
				-- a watchtower's boards are one big box: plain wood reads bright orange from the road
				local boards = part.Name == "Wood" and (part.Parent :: Instance).Name == "ArcherPerch_A"
				if boards and part.Material == Enum.Material.Wood then
					Kit.apply(part, "Wood")
					n += 1
				elseif Kit.stone(part) then
					n += 1
				end
			end
		end
		if n > 0 then
			table.insert(notes, `{path} {n}`)
		end
	end
	return `repainted: {table.concat(notes, ", ")}`
end

return function(Kit: any, only: string?): string
	if only == "stones" then
		return stones(Kit)
	elseif only == "plain" then
		return everywhere(plain)
	elseif only == "lighter" then
		return tones(1, 2)
	elseif only == "darker" then
		return tones(2, 1)
	end
	local roads = only == "roads"
	local parts: { Instance } = {}
	local grove: Instance? = nil -- its photo stones come from "stones" and stay
	if roads then
		local world = Kit.area("OpenWorld", "jackon-jn") :: any
		parts = world.Waystones:GetDescendants()
		for _, model in world.KitDress.Roads:GetChildren() do
			if model.Name == "BiomeSignpost" then
				table.move(model:GetChildren(), 1, #model:GetChildren(), #parts + 1, parts)
			end
		end
	else
		local hub = Kit.area("SpawnHub", "jackon-jn")
		parts, grove = hub:GetDescendants(), hub:FindFirstChild("SpawnGrove")
	end
	local counts: { [string]: number } = {}
	for _, part in parts do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local old = part.MaterialVariant
			local row = ROWS[old]
			local finish = if row then { look = row, tone = Kit.LOOKS[row].color } else STONES[old]
			if not row and grove and part:IsDescendantOf(grove) then
				finish = nil :: any
			end
			if roads then
				local light = row == "WhiteStone" or old == "Aev_CarvedStone"
				finish = if row and not light then { look = row, tone = part.Color } else nil
				if part.Name == "Rock" and part.Color:ToHex() ~= ROCK_TINT:ToHex() then
					part.Color = ROCK_TINT
					counts["foot stones"] = (counts["foot stones"] or 0) + 1
				end
			end
			if finish then
				CapitalParts.paint(Kit, part, finish)
				counts[old] = (counts[old] or 0) + 1
			end
		end
	end
	return report(counts)
end
