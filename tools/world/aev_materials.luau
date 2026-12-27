--!strict
-- Aevrathos look table: mesh suffix -> base material, MaterialVariant (Aev_*: MaterialService.AssistantMaterials,
-- generated 2026-12-15; Cap_*: our own painted set) and tint. Part.Color multiplies a variant's colour map, so white =
-- as drawn. Stone, plaster, timber and roofs are painted; MapBuilder "CapitalLooks" moves standing parts to them.
-- Variants exist only in the Gameeee place; Studio falls back to the plain material where one is missing.

local M = Enum.Material
local C = Color3.fromRGB

export type Look = { material: Enum.Material, variant: string?, color: Color3 }

local function look(material: Enum.Material, variant: string?, color: Color3): Look
	return { material = material, variant = variant, color = color }
end

-- matte stone, inlay and firelight looks (ReplicatedStorage.Shared.PBRMaterialRegistry)
local Registry: any = (require :: any)((game:GetService("ReplicatedStorage") :: any).Shared.PBRMaterialRegistry:Clone())
local function pbr(name: string): Look
	local l = Registry.LOOKS[name]
	return look((M :: any)[l.material], l.variant, l.color)
end

local LOOKS: { [string]: Look } = {
	-- stone
	Stone = look(M.Limestone, "Cap_CastleAshlar", C(245, 238, 210)), -- hand-cut walls, steps
	Paving = pbr("Flagstone"), -- plaza, yards and wall walks: large matte flagstones
	Cobble = pbr("Cobble"), -- roads: mossy setts
	DarkStone = look(M.Limestone, "Cap_CastleAshlar", C(172, 160, 136)), -- foundations, ruins
	NightStone = look(M.Slate, "Pbr_Flagstone", C(54, 45, 70)), -- deep window and gate recesses (citadel kit)
	WhiteStone = look(M.Plaster, "Cap_CreamPlaster", C(234, 236, 234)), -- gazebo, book tower
	Rune = pbr(Registry.RUNE_DEFAULT), -- old rune accents; Kit.apply picks the look by part name (RUNE_PARTS)
	Crystal = look(M.Glacier, "Aev_MagicalCrystal", C(255, 255, 255)), -- crystal grove only
	Marble = look(M.Marble, nil, C(238, 232, 218)), -- smooth ivory columns and trims (IvoryStone reads as bricks)
	-- houses
	Plaster = pbr("CreamPlaster"),
	Timber = pbr("DarkTimber"),
	Roof = pbr("SlateRoof"), -- blue-grey slate
	RoofBlue = look(M.RoofShingles, "Cap_SlateRoof", C(206, 222, 255)),
	RoofRed = pbr("TerracottaRoof"),
	Thatch = look(M.Fabric, "Aev_ThatchRoof", C(235, 225, 205)), -- cottage and stable roofs
	Brick = look(M.Brick, "Aev_RedBrick", C(235, 220, 210)), -- forge chimney, kiln, hearths
	Basalt = look(M.Basalt, "Aev_VolcanicBasalt", C(150, 140, 138)), -- Ashfall and forge stone
	-- metal and cloth
	Gold = look(M.Metal, "Aev_GoldTrim", C(255, 255, 255)),
	Iron = look(M.Metal, "Aev_IronPlain", C(255, 255, 255)),
	ClothBlue = look(M.Fabric, "Aev_BlueCloth", C(170, 180, 210)),
	Cloth = look(M.Fabric, nil, C(150, 40, 46)),
	Canvas = look(M.Fabric, nil, C(124, 100, 72)),
	-- ground
	Path = look(M.Ground, "Aev_PathEarth", C(205, 172, 138)),
	-- plain materials (no variant)
	Wood = look(M.WoodPlanks, "Cap_WoodPlanks", C(200, 190, 180)), -- floors and posts: plank texture
	Bark = look(M.Wood, "Aev_OakBark", C(190, 170, 150)), -- oak, gnarled and sanctuary trunks
	BarkBirch = look(M.Wood, "Aev_BirchBark", C(240, 236, 226)), -- Sylvana silver birches
	-- leaves are smooth: plain Grass and LeafyGrass wear the terrain's photo (PbrMaps), near-black on a crown
	Leaf = look(M.SmoothPlastic, nil, C(104, 156, 66)),
	LeafDark = look(M.SmoothPlastic, nil, C(62, 108, 54)),
	LeafGold = look(M.SmoothPlastic, nil, C(232, 184, 72)), -- world tree
	Moss = look(M.SmoothPlastic, nil, C(78, 112, 58)), -- village ivy and roof moss
	Turf = look(M.LeafyGrass, nil, C(78, 112, 58)), -- ground laid on stone: that photo suits it, under a light tint
	Grass = look(M.Grass, nil, C(110, 160, 70)),
	Rock = look(M.Rock, "Cap_MossyCliff", C(179, 174, 162)),
	Water = look(M.Glass, nil, C(70, 150, 170)),
	Glow = look(M.Neon, nil, C(255, 196, 110)), -- flames, lantern cores: lit day and night
	Glass = look(M.SmoothPlastic, nil, C(64, 56, 48)), -- window panes: dark by day, NightGlow turns them warm
	Lava = look(M.Neon, nil, C(255, 100, 30)),
	Paper = look(M.SmoothPlastic, nil, C(245, 236, 212)),
	CreamCanvas = look(M.Fabric, nil, C(236, 226, 200)), -- market awnings (Canvas is sackcloth brown)
	Hay = look(M.Fabric, "Aev_ThatchRoof", C(236, 206, 120)),
	Petal = look(M.SmoothPlastic, nil, C(226, 110, 128)),
}
for name in Registry.LOOKS do
	LOOKS[name] = pbr(name)
end

return LOOKS
