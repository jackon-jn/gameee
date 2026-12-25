--!strict
-- Icon images from game-icons.net by Lorc and Delapouite (CC BY 3.0; credited in docs/CREDITS.md and on the world
-- map). They are white on transparent, so ImageColor3 tints them.
local Icons = {}

Icons.CREDIT = "Icons by Lorc and Delapouite, game-icons.net, CC BY 3.0"

Icons.GOLEM = "rbxassetid://128216538979794"
Icons.WAYSTONE = "rbxassetid://107071732046042"
Icons.BOOK = "rbxassetid://93055834037799"

-- Memory Book chapter (MemoryBook.CHAPTERS) -> icon.
Icons.CHAPTER = {
	["Places"] = "rbxassetid://128205939790645",
	["Waystones"] = "rbxassetid://72025375715276",
	["Blood"] = "rbxassetid://122269577641792",
	["The Story"] = Icons.BOOK,
	["Your Island"] = "rbxassetid://89776247364655",
	["Great Deeds"] = "rbxassetid://75702757887950",
	["The Unwritten"] = "rbxassetid://114919482712819",
} :: { [string]: string }

local HOUSE = "rbxassetid://89776247364655"
local RIFT = "rbxassetid://81001197979051"

-- WorldLayout.POI key -> icon; a POI without one keeps the plain diamond.
Icons.POI = {
	hilltopShrine = "rbxassetid://97118168798916",
	castle = "rbxassetid://128394273577534",
	cinderhold = "rbxassetid://132909828919485",
	worldTree = "rbxassetid://96957955332701",
	wellHouse = "rbxassetid://81094732470721",
	villageMillbrook = HOUSE,
	villageRiverbend = HOUSE,
	villagePinehollow = HOUSE,
	villageAshford = HOUSE,
	templeRuins = RIFT,
	sealCircleWest = RIFT,
	sealCircleSouth = RIFT,
	catacombs = "rbxassetid://132909828919485",
	crystalMineGate = "rbxassetid://113777888742845",
	whisperdeepCave = "rbxassetid://113777888742845",
	sableveinMine = "rbxassetid://113777888742845",
} :: { [string]: string }

function Icons.image(parent: Instance, image: string, color: Color3): ImageLabel
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.8, 0.8)
	icon.BackgroundTransparency = 1
	icon.Image = image
	icon.ImageColor3 = color
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Parent = parent
	return icon
end

-- The Bag's icons: one 768 px sheet of 128 px cells, six to a row, counted from 0 (docs/CREDITS.md lists each cell).
local SHEET = "rbxassetid://120065521661641"
local SHEET_CELL, SHEET_COLUMNS = 128, 6
Icons.BAG = {
	Moonpetal = 0,
	Emberroot = 1,
	Glowcap = 2,
	IronOre = 3,
	Amethyst = 4,
	Starglass = 5,
	WildHerb = 6,
	RawMeat = 7,
	Fish = 8,
	Wheat = 9,
	HealingDraught = 10,
	SwiftTonic = 11,
	EmberElixir = 12,
	StarlightPhial = 13,
	HerbStew = 14,
	RoastMeat = 15,
	GrilledFish = 16,
	HoneyBread = 17,
	Blade = 18, -- every forged blade and any tool without its own icon
	GolemCore = 19,
	WardenSigil = 20,
	Head = 21,
	Chest = 22,
	Legs = 23,
	OffHand = 24,
	Accessory = 25,
	Lock = 26,
	Attack = 27,
	Health = 28,
	Stamina = 29,
	Defense = 30,
	Gold = 31,
	Splint = 28, -- first aid shares the heart until it has its own cells
	Bandage = 28,
	["Fishing Rod"] = 8,
	Sword = 18, -- the tools, by name
	Fireball = 32,
	Blink = 33,
	Speed = 35,
	Mana = 13, -- the starlight phial
	Pickaxe = 3,
	-- #158's goods share the nearest cell until they have their own
	Timber = 1,
	Heartwood = 1,
	Blackwood = 1,
	Widowleaf = 6,
	Palebane = 0,
	Cinderthorn = 1,
	Rotcap = 2,
	RawWildHerb = 6,
	RawWidowleaf = 6,
	RawMoonpetal = 0,
	RawPalebane = 0,
	RawEmberroot = 1,
	RawCinderthorn = 1,
	RawGlowcap = 2,
	RawRotcap = 2,
} :: { [string]: number }

-- Points an ImageLabel at one Bag icon.
function Icons.setBag(icon: ImageLabel, name: string)
	local cell = Icons.BAG[name] or Icons.BAG.Blade
	icon.Image = SHEET
	icon.ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL)
	icon.ImageRectOffset = Vector2.new(cell % SHEET_COLUMNS, cell // SHEET_COLUMNS) * SHEET_CELL
end

-- What an item or tool is tinted on dark glass (4.5:1 or more), in the hotbar and the Bag; one without an entry is drawn in
-- pale gold. Two meanings on one picture always differ here. Raw (unidentified) herbs are grey: a twin must not show.
Icons.TINT = {
	Pickaxe = Color3.fromRGB(176, 186, 198),
	Axe = Color3.fromRGB(206, 160, 112),
	Widowleaf = Color3.fromRGB(198, 150, 226),
	Palebane = Color3.fromRGB(198, 150, 226),
	Cinderthorn = Color3.fromRGB(198, 150, 226),
	Rotcap = Color3.fromRGB(198, 150, 226),
	HealingDraught = Color3.fromRGB(236, 104, 92),
	SwiftTonic = Color3.fromRGB(92, 190, 220),
	EmberElixir = Color3.fromRGB(240, 140, 70),
	StarlightPhial = Color3.fromRGB(170, 146, 240),
	HerbStew = Color3.fromRGB(146, 190, 96),
	RoastMeat = Color3.fromRGB(214, 140, 92),
	["Fishing Rod"] = Color3.fromRGB(126, 176, 214),
	Bandage = Color3.fromRGB(236, 232, 220),
	Splint = Color3.fromRGB(204, 158, 106),
	Timber = Color3.fromRGB(190, 150, 104),
	Heartwood = Color3.fromRGB(226, 114, 98),
	Blackwood = Color3.fromRGB(146, 162, 196),
	RawWildHerb = Color3.fromRGB(170, 170, 170),
	RawWidowleaf = Color3.fromRGB(170, 170, 170),
	RawMoonpetal = Color3.fromRGB(170, 170, 170),
	RawPalebane = Color3.fromRGB(170, 170, 170),
	RawEmberroot = Color3.fromRGB(170, 170, 170),
	RawCinderthorn = Color3.fromRGB(170, 170, 170),
	RawGlowcap = Color3.fromRGB(170, 170, 170),
	RawRotcap = Color3.fromRGB(170, 170, 170),
	GrilledFish = Color3.fromRGB(126, 176, 214),
	HoneyBread = Color3.fromRGB(236, 182, 84),
	Fireball = Color3.fromRGB(246, 128, 64),
	Blink = Color3.fromRGB(176, 140, 244),
} :: { [string]: Color3 }

-- The HUD's line icons, drawn by tools/ui/make_hud_icons.py: 128 px cells, three to a row.
local HUD_SHEET = "rbxassetid://99888082395075"
local HUD_COLUMNS = 3
local HUD =
	{ Satchel = 0, Sword = 1, Map = 2, Scroll = 3, Dots = 4, Lantern = 5, Compass = 6, Pin = 7, Dash = 8, Wave = 9 }

-- Points an ImageLabel at one HUD icon.
function Icons.setHud(icon: ImageLabel, name: string)
	local cell = HUD[name]
	icon.Image = HUD_SHEET
	icon.ImageRectSize = Vector2.new(SHEET_CELL, SHEET_CELL)
	icon.ImageRectOffset = Vector2.new(cell % HUD_COLUMNS, cell // HUD_COLUMNS) * SHEET_CELL
end

function Icons.hud(parent: Instance, name: string, color: Color3): ImageLabel
	local icon = Icons.image(parent, HUD_SHEET, color)
	Icons.setHud(icon, name)
	return icon
end

return Icons
