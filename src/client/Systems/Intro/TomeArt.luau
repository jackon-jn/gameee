--!strict
-- The tome's own art and colours: painted by tools/book/paint_tome.py, uploaded once, used only by the menu.
local Theme = require(script.Parent.Parent.Parent.Theme)

local TomeArt = {}

TomeArt.PAGE = "rbxassetid://98202625274204" -- a left page, 820 x 1024; the right page is its mirror
TomeArt.TORN = "rbxassetid://100626644516760" -- a torn paper rim, clear in the middle
TomeArt.PLATE = "rbxassetid://106446059892699" -- the watercolour of the Meadows, 720 x 860, clear behind
TomeArt.COVER = "rbxassetid://119438087785517" -- the closed front, without its title
TomeArt.SHEET = "rbxassetid://78029762925958" -- everything in RECTS

TomeArt.PAGE_SIZE = Vector2.new(820, 1024)
TomeArt.CLOTH = Theme.CLOTH
TomeArt.PAPER = Color3.fromRGB(216, 184, 137)
TomeArt.TILE = Theme.TILE
TomeArt.LINE = Theme.LINE
TomeArt.TEAL = Color3.fromRGB(16, 86, 80) -- picked, pointed at, or the way on
TomeArt.MUTED = Color3.fromRGB(96, 70, 46)
TomeArt.BACK = Color3.fromRGB(134, 56, 34)

-- x, y, width, height on SHEET. The vine and the corner sit in a page's top left; the icons are white, to be tinted.
local RECTS: { [string]: { number } } = {
	vine = { 0, 0, 512, 512 },
	corner = { 512, 0, 256, 256 },
	leaf = { 768, 0, 128, 128 },
	curl = { 896, 0, 128, 128 },
	scrap = { 768, 128, 128, 128 },
	ring = { 512, 256, 256, 256 },
	skin = { 0, 512, 128, 128 },
	face = { 128, 512, 128, 128 },
	hair = { 256, 512, 128, 128 },
	outfit = { 384, 512, 128, 128 },
	blood = { 512, 512, 128, 128 },
}

function TomeArt.picture(parent: Instance, image: string): ImageLabel
	local label = Instance.new("ImageLabel")
	label.BackgroundTransparency = 1
	label.Image = image
	label.Size = UDim2.fromScale(1, 1)
	label.Parent = parent
	return label
end

-- One picture from the sheet; `flipX` and `flipY` mirror it.
function TomeArt.sprite(parent: Instance, name: string, flipX: boolean?, flipY: boolean?): ImageLabel
	local rect = RECTS[name]
	-- 3 px in, so a scaled-down picture never shows its neighbour's edge.
	local x, y, w, h = rect[1] + 3, rect[2] + 3, rect[3] - 6, rect[4] - 6
	local label = TomeArt.picture(parent, TomeArt.SHEET)
	label.Name = name
	label.ImageRectOffset = Vector2.new(if flipX then x + w else x, if flipY then y + h else y)
	label.ImageRectSize = Vector2.new(if flipX then -w else w, if flipY then -h else h)
	return label
end

return TomeArt
