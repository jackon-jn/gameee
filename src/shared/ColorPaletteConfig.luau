--!strict
-- The 60-30-10 world palette (pure data): ground, roof/timber/trim, and glow accents with their materials.
local ColorPaletteConfig = {}

export type Entry = { color: Color3, material: Enum.Material }

-- shortcut: headless lune has no Enum, so there the material is its name string; the game always has Enum.Material.
local M: { [string]: Enum.Material } = if Enum
	then Enum.Material :: any
	else setmetatable({}, {
		__index = function(_, name)
			return name
		end,
	}) :: any

local function e(r: number, g: number, b: number, material: Enum.Material): Entry
	return { color = Color3.fromRGB(r, g, b), material = material }
end

ColorPaletteConfig.SHARES = { primary = 60, secondary = 30, accent = 10 }

ColorPaletteConfig.PRIMARY = {
	Limestone = e(214, 206, 186, M.Limestone),
	MossyGranite = e(118, 124, 102, M.Granite),
	Emerald = e(70, 118, 56, M.Grass),
	Olive = e(112, 118, 66, M.LeafyGrass),
} :: { [string]: Entry }

ColorPaletteConfig.SECONDARY = {
	PatinaTeal = e(84, 150, 138, M.Slate),
	Copper = e(176, 110, 66, M.Metal),
	Walnut = e(92, 64, 44, M.WoodPlanks),
	GildedTrim = e(201, 164, 92, M.Metal),
	Marble = e(236, 232, 222, M.Marble),
} :: { [string]: Entry }

ColorPaletteConfig.ACCENT = {
	AetherGold = e(255, 198, 96, M.Neon),
	ArcaneCyan = e(96, 222, 238, M.Neon),
} :: { [string]: Entry }

return ColorPaletteConfig
