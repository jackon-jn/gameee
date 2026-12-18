--!strict
-- Shared art for the world map and the minimap (made 2026-12-18): the painted world as 4x4 tiles and one icon
-- sprite sheet. The tiles cover -HALF..HALF on both axes; 1 tile = 2048 studs, row along Z, column along X.
local MapArt = {}

MapArt.SPRITE = "rbxassetid://110384716090093"
MapArt.CLOUD = "rbxassetid://137282176941166" -- tileable 512 px cloud, drawn over realms not yet found
local TILES = {
	{ "117432783085377", "118731554133256", "124851572188705", "101970071227419" },
	{ "91066163024315", "101818885710733", "126769177444175", "118530944198593" },
	{ "138733774902364", "85153155407572", "117608984904493", "99767513023224" },
	{ "109399062736456", "129968913608371", "120813981272504", "70566528019716" },
}

-- Custom pin colours; a pin stores its index (1..6).
MapArt.PIN_COLORS = {
	Color3.fromRGB(224, 106, 60),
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

export type Pin = { x: number, z: number, c: number }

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

-- The 16 map tiles in a frame that fills its parent; size the parent to 2 * HALF studs on screen.
function MapArt.tiles(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Tiles"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	for r, row in TILES do
		for c, id in row do
			local tile = Instance.new("ImageLabel")
			tile.BackgroundTransparency = 1
			tile.BorderSizePixel = 0
			tile.Image = "rbxassetid://" .. id
			tile.Position = UDim2.fromScale((c - 1) / 4, (r - 1) / 4)
			tile.Size = UDim2.new(0.25, 1, 0.25, 1) -- 1 px overlap hides seams
			tile.Parent = frame
		end
	end
	frame.Parent = parent
	return frame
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

-- Decodes the player attribute MapPins ("x,z,c;x,z,c", written by the server's MapPins system).
function MapArt.pins(text: any): { Pin }
	local list: { Pin } = {}
	if type(text) ~= "string" then
		return list
	end
	for _, part in string.split(text, ";") do
		local x, z, c = string.match(part, "^(%-?%d+),(%-?%d+),(%d)$")
		if x and z and c then
			table.insert(list, { x = tonumber(x) :: number, z = tonumber(z) :: number, c = tonumber(c) :: number })
		end
	end
	return list
end

return MapArt
