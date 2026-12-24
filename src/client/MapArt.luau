--!strict
-- Shared art for the world map and the minimap (made 2026-12-18, redrawn in colour 2026-12-23 by tools/map): the
-- painted world as 4x4 tiles, a gold sprite sheet and a sheet of coloured map icons. The tiles cover -HALF..HALF on both axes; 1 tile = 2048 studs, row along Z, column along X.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPinData = require(ReplicatedStorage.Shared.MapPinData)

local MapArt = {}

MapArt.SPRITE = "rbxassetid://110384716090093"
MapArt.ICONS = "rbxassetid://99683579455701"
MapArt.PUFF = "rbxassetid://117803043074277" -- soft white blot, solid out to 0.38 of its width; tint it
MapArt.FRAME = "rbxassetid://108990488210688" -- 512 px paper frame to slice at 96 px: worn rim, ink lines at 16 and 24 px
MapArt.BEAD = "rbxassetid://115330566745452" -- one bead of the line round the map, to tile
local TILES = {
	{ "93827622238630", "76675056602620", "104197569507028", "79397095528707" },
	{ "87486342532313", "100991337936570", "86356137261838", "73864698807988" },
	{ "70852093477026", "138320383426144", "74240009463635", "76182836445932" },
	{ "100712592811796", "100264654661444", "95563165718200", "127687982459526" },
}
-- The same 16 tiles with only sea, lakes and rivers on them, to lie over land not found yet.
local WATER = {
	{ "71988660280200", "116047498146249", "132608231700398", "87773955649839" },
	{ "115092619977141", "83082176868294", "101489150514205", "104890416300762" },
	{ "127408248535346", "105876449598809", "134002424460098", "136705266188591" },
	{ "130914592755143", "80535951774834", "136482869825779", "139850493781257" },
}

-- Custom pin colours; a pin stores its index (1..6).
MapArt.PIN_COLORS = {
	Color3.fromRGB(190, 48, 36), -- red ink
	Color3.fromRGB(240, 200, 110),
	Color3.fromRGB(100, 170, 235),
	Color3.fromRGB(100, 200, 140),
	Color3.fromRGB(180, 130, 235),
	Color3.fromRGB(240, 235, 222),
}

-- Top-left pixel of each 128 px cell in the sprite sheet.
local CELLS: { [string]: Vector2 } = {
	pin = Vector2.new(0, 0),
	ring = Vector2.new(128, 0),
	arrow = Vector2.new(256, 0),
	compass = Vector2.new(384, 0),
	glow = Vector2.new(512, 0),
	way = Vector2.new(0, 128),
	hub = Vector2.new(128, 128),
	shrine = Vector2.new(256, 128),
	ruin = Vector2.new(384, 128),
	town = Vector2.new(512, 128),
	castle = Vector2.new(640, 128),
	boss = Vector2.new(768, 128),
	tree = Vector2.new(896, 128),
	mine = Vector2.new(0, 256),
	well = Vector2.new(128, 256),
	fall = Vector2.new(256, 256),
	seal = Vector2.new(384, 256),
	flag = Vector2.new(512, 256),
}

-- Cells of the coloured icon sheet, 8 to a row.
local ICON_CELLS = {
	"town",
	"castle",
	"ruin",
	"tree",
	"mine",
	"shrine",
	"well",
	"fall",
	"seal",
	"flag",
	"way",
	"hub",
	"boss",
	"blank",
	"compass",
	"you",
}

function MapArt.image(parent: Instance?, name: string, size: number): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Size = UDim2.fromOffset(size, size)
	image.Image = MapArt.SPRITE
	image.ImageRectOffset = CELLS[name] or Vector2.zero
	image.ImageRectSize = Vector2.new(128, 128)
	image.Parent = parent
	return image
end

-- A coloured map icon with an ink outline; leave its ImageColor3 white. "blank" is a patch of unexplored paper, "you"
-- the empty ring of the player's marker, its pointer up.
function MapArt.icon(parent: Instance?, name: string, size: number): ImageLabel
	local image = MapArt.image(parent, name, size)
	local i = (table.find(ICON_CELLS, name) or 10) - 1
	image.Image = MapArt.ICONS
	image.ImageRectOffset = Vector2.new(i % 8, i // 8) * 128
	return image
end

-- Thin gold line with a diamond, drawn under realm names.
function MapArt.divider(parent: Instance?, width: number): ImageLabel
	local image = MapArt.image(parent, "divider", width)
	image.Size = UDim2.fromOffset(width, width / 2)
	image.ImageRectOffset = Vector2.new(640, 0)
	image.ImageRectSize = Vector2.new(256, 128)
	return image
end

-- A map pin: gold teardrop with an ink core and a glyph. AnchorPoint is its tip, so Position is the spot it marks.
function MapArt.pin(parent: Instance?, glyph: string, size: number): ImageLabel
	local pin = MapArt.image(parent, "pin", size)
	pin.AnchorPoint = Vector2.new(0.5, 0.98)
	local mark = MapArt.image(pin, glyph, size * 0.5)
	mark.Name = "Glyph"
	mark.Position = UDim2.fromScale(0.5, 0.4)
	return pin
end

-- The land was painted in fresh greens; every map shows it aged to olive and sage, so the icons on it stand out.
local AGED = Color3.fromRGB(255, 225, 190)
local WASH, WASH_CLEAR = Color3.fromRGB(168, 158, 112), 0.55

local function sheet(parent: Instance, name: string, tiles: { { string } }, clear: number?, tint: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	for r, row in tiles do
		for c, id in row do
			local tile = Instance.new("ImageLabel")
			tile.BackgroundTransparency = 1
			tile.BorderSizePixel = 0
			tile.Image = "rbxassetid://" .. id
			tile.Position = UDim2.fromScale((c - 1) / 4, (r - 1) / 4)
			tile.ImageTransparency = clear or 0
			tile.ImageColor3 = tint or Color3.new(1, 1, 1)
			local lap = if clear then 0 else 1 -- 1 px overlap hides seams; see-through tiles would show it as a line
			tile.Size = UDim2.new(0.25, lap, 0.25, lap)
			tile.Parent = frame
		end
	end
	frame.Parent = parent
	return frame
end

-- The 16 map tiles in a frame that fills its parent; size the parent to 2 * HALF studs on screen.
function MapArt.tiles(parent: Instance, clear: number?): Frame
	local frame = sheet(parent, "Tiles", TILES, clear, AGED)
	local wash = Instance.new("Frame")
	wash.Name = "Wash"
	wash.BackgroundColor3 = WASH
	wash.BackgroundTransparency = 1 - (1 - WASH_CLEAR) * (1 - (clear or 0))
	wash.BorderSizePixel = 0
	wash.Size = UDim2.fromScale(1, 1)
	wash.ZIndex = 2
	wash.Parent = frame
	return frame
end

-- The water alone, clear over land.
function MapArt.water(parent: Instance): Frame
	return sheet(parent, "Water", WATER, nil, AGED)
end

function MapArt.poiGlyph(key: string): string
	if string.find(key, "^village") then
		return "town"
	elseif string.find(key, "[Rr]uins") or key == "catacombs" then
		return "ruin"
	elseif string.find(key, "^sealCircle") then
		return "seal"
	end
	local named: { [string]: string } = {
		castle = "castle",
		cinderhold = "castle",
		hilltopShrine = "shrine",
		worldTree = "tree",
		wellHouse = "well",
		greatWaterfall = "fall",
		crystalMineGate = "mine",
	}
	return named[key] or "flag"
end

-- What a custom pin looks like off the paper map, where the ink cross (icon 1) shows as a flag.
function MapArt.pinGlyph(icon: number?): string
	local glyph = MapPinData.ICONS[icon or 1]
	return if glyph and glyph ~= "cross" then glyph else "flag"
end

return MapArt
