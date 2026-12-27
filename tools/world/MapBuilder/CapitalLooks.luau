--!strict
-- Takes the last photo and generated stone, plaster, timber and roof pictures off the capital: every visible part of
-- Map.SpawnHub that still wears one gets the painted look that replaced it. Builders that run again read the new rows
-- of aev_materials by themselves; this is for what stands already. The plaza's two bands and the spawn pads leave their
-- dark setts for the registry's Kerb row. Safe to run again. Run it after the capital's builders, before slim_buildings.
-- "roads" does it for the Waystones and the kit's signposts of the open world, which stood black beside bright roads:
-- the tint stays, the dark photo goes, and the stones at a signpost's foot take the lighter tint of WorldSites.
-- "stones" gives the villages, the kit ruins and the citadel their own stone where a part shows the terrain's (Kit.stone);
-- run it again after one of STONE_GROUPS is built from the kit, whose templates stay plain.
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
	"OpenWorld.VistaHook.CathedralRuins",
	"OpenWorld.WildSites.BarrowCamp",
	"OpenWorld.WildSites.FrontierWatch",
}

local function stones(Kit: any): string
	local notes = {}
	for _, path in STONE_GROUPS do
		local names, n = string.split(path, "."), 0
		local at = Kit.area(table.remove(names, 1), "jackon-jn") :: any
		for _, name in names do
			at = at[name]
		end
		for _, part in at:GetDescendants() do
			if part:IsA("BasePart") and Kit.stone(part) then
				n += 1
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
				finish = if row and row ~= "WhiteStone" then { look = row, tone = part.Color } else nil
				if part.Name == "Rock" and part.Color ~= ROCK_TINT then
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
	local notes = {}
	for name, n in counts do
		table.insert(notes, `{name} {n}`)
	end
	table.sort(notes)
	return `repainted: {table.concat(notes, ", ")}`
end
