--!strict
-- Puts the CC0 photo-scanned PBR maps (Poly Haven, ambientCG; see docs/CREDITS.md) on the Aev_* MaterialVariants,
-- and through Terrain_* variants set as base-material overrides on Grass, Ground, Rock and the kingdom bases (LeafyGrass, Limestone, Pavement, Sandstone, Mud, Slate, Basalt, CrackedLava, Asphalt, Cobblestone) everywhere. The map ids a
-- variant had before stay in its Old<Map> attributes so it can be put back. Run again safely: it only sets values.
--   return require(game.ServerStorage.WorldTools.MapBuilder:Clone())("PbrMaps")
--   PbrMaps "Aev_CarvedStone"   -- this one variant only

type Maps = { c: number, n: number, r: number, m: number?, tile: number? }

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
	-- 2026-12-17: the Aev_PathEarth maps; forest_ground_04 read near-black under golden-hour shade.
	Terrain_Ground = { c = 78912817594932, n = 76427819115538, r = 77582094350594 },
	-- the painted Cap_MossyCliff maps: the old rock photo was dark purple-brown under any tint
	Terrain_Rock = { c = 89831144939851, n = 108553622063554, r = 112138916651554, tile = 28 },
	-- Uploaded 2026-12-16: kingdom sets (roughness re-uploaded after fetch_pbr.py stopped clipping 16-bit greys to white).
	Terrain_LeafyGrass = { c = 133884320664959, n = 102076762002734, r = 71810809468449 },
	Terrain_Limestone = { c = 99636191368006, n = 130289576654796, r = 138855380876507 },
	Terrain_Pavement = { c = 120603684286218, n = 138259054437712, r = 79394889755680 },
	Terrain_Sandstone = { c = 106089495050168, n = 88558489379537, r = 86493882216835 },
	Terrain_Mud = { c = 111285190504212, n = 110731095930588, r = 77038898760409 },
	Terrain_Slate = { c = 136375932389577, n = 98951679367030, r = 107551005019594 },
	Terrain_Basalt = { c = 125938796651713, n = 116947079655122, r = 100456579330784 },
	Terrain_CrackedLava = { c = 92398017156164, n = 74970187905950, r = 75442530813499 },
	Terrain_Asphalt = { c = 106620623523905, n = 124736270364947, r = 89297491993297 },
	Terrain_Cobblestone = { c = 108021753614553, n = 113928550148445, r = 110846374704861 },
	Aev_WhiteMarble = { c = 101759642094680, n = 139481275080355, r = 71139974140099 },
	Aev_GothicBlackStone = { c = 129547534199174, n = 137867533860738, r = 136690108245499 },
	-- Uploaded 2026-12-16 after the QA gate: shore and Solarian sand had no photo map.
	Terrain_Sand = { c = 122868482188763, n = 95148870886516, r = 74639395637924 },
}

-- Wears the maps of a variant that exists in the place alone (generated in Studio, so its ids are only printed): the
-- photo in MAPS is near-black under any tint (mean 76, 65, 47), this one is light. Undo: empty the table, run again.
local SAME: { [string]: string } = { Aev_CarvedStone = "Aev_CarvedStone2" }

local TERRAIN: { [string]: Enum.Material } = {
	Terrain_Grass = Enum.Material.Grass,
	Terrain_Ground = Enum.Material.Ground,
	Terrain_Rock = Enum.Material.Rock,
	Terrain_LeafyGrass = Enum.Material.LeafyGrass,
	Terrain_Limestone = Enum.Material.Limestone,
	Terrain_Pavement = Enum.Material.Pavement,
	Terrain_Sandstone = Enum.Material.Sandstone,
	Terrain_Mud = Enum.Material.Mud,
	Terrain_Slate = Enum.Material.Slate,
	Terrain_Basalt = Enum.Material.Basalt,
	Terrain_CrackedLava = Enum.Material.CrackedLava,
	Terrain_Asphalt = Enum.Material.Asphalt,
	Terrain_Cobblestone = Enum.Material.Cobblestone,
	Terrain_Sand = Enum.Material.Sand,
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
	Aev_WhiteMarble = { base = Enum.Material.Marble, tile = 12 },
	Aev_GothicBlackStone = { base = Enum.Material.Granite, tile = 10 },
	Terrain_LeafyGrass = { base = Enum.Material.LeafyGrass, tile = 8 },
	Terrain_Limestone = { base = Enum.Material.Limestone, tile = 16 },
	Terrain_Pavement = { base = Enum.Material.Pavement, tile = 8 },
	Terrain_Sandstone = { base = Enum.Material.Sandstone, tile = 16 },
	Terrain_Mud = { base = Enum.Material.Mud, tile = 10 },
	Terrain_Slate = { base = Enum.Material.Slate, tile = 14 },
	Terrain_Basalt = { base = Enum.Material.Basalt, tile = 16 },
	Terrain_CrackedLava = { base = Enum.Material.CrackedLava, tile = 12 },
	Terrain_Asphalt = { base = Enum.Material.Asphalt, tile = 10 },
	Terrain_Cobblestone = { base = Enum.Material.Cobblestone, tile = 8 },
	Terrain_Sand = { base = Enum.Material.Sand, tile = 12 },
}

local KEYS = { "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }

local function id(n: number?): string
	return if n then `rbxassetid://{n}` else ""
end

return function(_: any, only: string?): string
	local service = game:GetService("MaterialService")
	local set, made, missing, shared = 0, 0, {}, ""
	for name, maps in MAPS do
		if only and only ~= name then
			continue
		end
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
		variant.ColorMap, variant.NormalMap, variant.RoughnessMap = id(maps.c), id(maps.n), id(maps.r)
		if SAME[name] then
			local twin = service:FindFirstChild(SAME[name], true) :: any
			if twin then
				variant.ColorMap, variant.NormalMap, variant.RoughnessMap =
					twin.ColorMap, twin.NormalMap, twin.RoughnessMap
				shared ..= `; {name} = {SAME[name]}: {twin.ColorMap} {twin.NormalMap} {twin.RoughnessMap}`
			else
				shared ..= `; {name} keeps its own maps, no {SAME[name]} here`
			end
		end
		variant.StudsPerTile = maps.tile or variant.StudsPerTile
		if name == "Terrain_Grass" then
			-- the meadows showed the tile in rows from far; Organic turns the tiles against each other
			variant.MaterialPattern = Enum.MaterialPattern.Organic
		end
		-- No metalness map means a non-metal surface.
		variant.MetalnessMap = id(maps.m)
		set += 1
	end
	for name, base in TERRAIN do -- parts of these materials wear it too, unless they name a variant (Kit.stone)
		if not only then
			service:SetBaseMaterialOverride(base, name)
		end
	end
	table.sort(missing)
	return `set {set} variants ({made} new), missing: {table.concat(missing, ", ")}{shared}`
end
