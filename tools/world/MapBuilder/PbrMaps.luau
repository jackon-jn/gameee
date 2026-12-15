--!strict
-- Puts the CC0 photo-scanned PBR maps (Poly Haven, ambientCG; see docs/CREDITS.md) on the Aev_* MaterialVariants,
-- and through Terrain_* variants set as base-material overrides on Grass, Ground and Rock everywhere. The map ids a
-- variant had before stay in its Old<Map> attributes so it can be put back. Run again safely: it only sets values.
--   return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("PbrMaps")

type Maps = { c: number, n: number, r: number, m: number? }

-- Uploaded 2026-12-15 from C:\dev\references\cc0\textures (1K, OpenGL normals).
local MAPS: { [string]: Maps } = {
	Aev_AgedTimber = { c = 134620209240775, n = 88270919240075, r = 83990640030228 },
	Aev_CarvedStone = { c = 89994619764143, n = 95340719801394, r = 107230646601191 },
	Aev_CelestialRunestone = { c = 89096634428889, n = 105682925521630, r = 87346037114161 },
	Aev_CharredWood = { c = 118797103079200, n = 76444814104049, r = 100212009735861 },
	Aev_CobblePaving = { c = 106511148914427, n = 99301566834301, r = 93113826588317 },
	Aev_DarkTimber = { c = 131417365835187, n = 86623231358141, r = 137993755222000 },
	-- r: bark_brown_02 roughness failed moderation; bark_brown_01 roughness (byte-identical to the OakBark map) stands in.
	Aev_GnarledBark = { c = 95215324093630, n = 116057823081369, r = 123538023046278 },
	Aev_IronPlain = { c = 135747420207691, n = 140255764144579, r = 90583992154905, m = 128937603775021 },
	Aev_IvoryStone = { c = 125221283367248, n = 110191368594639, r = 89568217912453 },
	Aev_MossyRock = { c = 96747419139713, n = 123633482750189, r = 78357123514683 },
	Aev_ObsidianCrimson = { c = 128199222964121, n = 139237119519913, r = 94956682434094 },
	Aev_PathEarth = { c = 78912817594932, n = 76427819115538, r = 77582094350594 },
	Aev_PlasterWall = { c = 71578875455343, n = 82629119274526, r = 72358046375600 },
	Aev_SlateRoofTiles = { c = 127891399994273, n = 135808941382300, r = 109607495603104 },
	Aev_TarnishedGold = { c = 131278226288083, n = 76483148891860, r = 88216091235062, m = 81284347483655 },
	Aev_TerracottaRoof = { c = 73002743339831, n = 76478814845649, r = 76215423108570 },
	Aev_WeatheredMarble = { c = 128777356409121, n = 84258127003113, r = 126493210089372 },
	Aev_WeatheredStone = { c = 97577627536516, n = 82371523070214, r = 99579758647893 },
	-- Uploaded 2026-12-16 (tools/pbr/fetch_pbr.py): Sanctuary Village roofs, brick, Ashfall basalt and tree bark.
	Aev_ThatchRoof = { c = 78853699729300, n = 119632084837565, r = 85462328985976 },
	Aev_RedBrick = { c = 108959633466761, n = 140308849581652, r = 138161862484357 },
	Aev_VolcanicBasalt = { c = 114173036535276, n = 72148772571040, r = 114134651581119 },
	Aev_BirchBark = { c = 92630437309959, n = 96044621144190, r = 100631598737164 },
	Aev_OakBark = { c = 109955840916843, n = 95367897898233, r = 123538023046278 },
	-- r: upload_image returned the OakBark roughness id for this file twice; a bark roughness stands in (both matte).
	Aev_AutumnFoliage = { c = 123242188736966, n = 115998775948885, r = 123538023046278 },
	Aev_WetCavernRock = { c = 132793277105745, n = 75219111046385, r = 138511548038510 },
	Terrain_Grass = { c = 103116353222217, n = 81972432277747, r = 107669899721759 },
	Terrain_Ground = { c = 90211820473912, n = 113068213750748, r = 74104375596211 },
	Terrain_Rock = { c = 126642431795921, n = 75980847163704, r = 99095555414890 },
}

local TERRAIN: { [string]: Enum.Material } = {
	Terrain_Grass = Enum.Material.Grass,
	Terrain_Ground = Enum.Material.Ground,
	Terrain_Rock = Enum.Material.Rock,
}

-- Variants that did not exist before their maps: made here with this base material and tile size.
local NEW: { [string]: { base: Enum.Material, tile: number } } = {
	Aev_ThatchRoof = { base = Enum.Material.Fabric, tile = 8 },
	Aev_RedBrick = { base = Enum.Material.Brick, tile = 8 },
	Aev_VolcanicBasalt = { base = Enum.Material.Basalt, tile = 16 },
	Aev_BirchBark = { base = Enum.Material.Wood, tile = 6 },
	Aev_OakBark = { base = Enum.Material.Wood, tile = 6 },
	Aev_AutumnFoliage = { base = Enum.Material.Grass, tile = 8 },
	Aev_WetCavernRock = { base = Enum.Material.Slate, tile = 12 },
}

local KEYS = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }

local function id(n: number?): string
	return if n then `rbxassetid://{n}` else ""
end

return function(_: any): string
	local service = game:GetService("MaterialService")
	local set, made, missing = 0, 0, {}
	for name, maps in MAPS do
		local found = service:FindFirstChild(name, true)
		local variant: MaterialVariant
		if found and found:IsA("MaterialVariant") then
			variant = found
		elseif TERRAIN[name] or NEW[name] then
			variant = Instance.new("MaterialVariant")
			variant.Name = name
			variant.BaseMaterial = if NEW[name] then NEW[name].base else TERRAIN[name]
			variant.StudsPerTile = if NEW[name] then NEW[name].tile else 12
			variant.Parent = service
			made += 1
		else
			table.insert(missing, name)
			continue
		end
		if variant:GetAttribute("OldColorMap") == nil then
			for _, key in KEYS do
				variant:SetAttribute("Old" .. key, (variant :: any)[key])
			end
		end
		variant.ColorMap = id(maps.c)
		variant.NormalMap = id(maps.n)
		variant.RoughnessMap = id(maps.r)
		-- No metalness map means a non-metal surface.
		variant.MetalnessMap = id(maps.m)
		set += 1
	end
	for name, base in TERRAIN do
		service:SetBaseMaterialOverride(base, name)
	end
	table.sort(missing)
	return `set {set} variants ({made} new), missing: {table.concat(missing, ", ")}`
end
