--!strict
-- The ink plate on the tome's right page. To use finished art, put its id in IMAGE; while it is "", a simple ink
-- drawing of the Central Meadows is made from the map's own symbols.
local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Theme = require(script.Parent.Parent.Parent.Theme)

local IMAGE = "" -- "rbxassetid://..."; portrait art, about 4:5, is cropped to fit
local CAPTION = "The Central Meadows, where every page begins"

local INK = Theme.INK_TEXT

local function draw(plate: Frame)
	local function shape(x: number, y: number, w: number, h: number, shade: number, round: number): Frame
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0)
		frame.Position = UDim2.fromScale(x, y)
		frame.Size = UDim2.fromScale(w, h)
		frame.BackgroundColor3 = Theme.PAPER_SHADE:Lerp(INK, shade)
		frame.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(round, 0)
		corner.Parent = frame
		frame.Parent = plate
		return frame
	end
	local function symbol(name: string, x: number, y: number, size: number, alpha: number)
		local image = MapArt.image(plate, name, 10)
		image.Position = UDim2.fromScale(x, y)
		image.Size = UDim2.fromScale(size, size)
		image.SizeConstraint = Enum.SizeConstraint.RelativeXX
		image.ImageTransparency = alpha
	end
	symbol("glow", 0.5, 0.3, 1.3, 0.35)
	-- the great tower
	shape(0.5, 0.2, 0.09, 0.45, 0.34, 0)
	shape(0.5, 0.28, 0.14, 0.4, 0.38, 0)
	shape(0.5, 0.42, 0.2, 0.3, 0.42, 0)
	local spire = shape(0.5, 0.165, 0.064, 0.07, 0.34, 0)
	spire.Rotation = 45
	spire.SizeConstraint = Enum.SizeConstraint.RelativeXX
	spire.Size = UDim2.fromScale(0.064, 0.064)
	-- hills, far to near
	shape(0.12, 0.5, 0.9, 0.7, 0.22, 0.5)
	shape(0.92, 0.54, 0.9, 0.7, 0.28, 0.5)
	shape(0.45, 0.63, 1.5, 0.9, 0.12, 0.5)
	symbol("castle", 0.8, 0.56, 0.2, 0.1)
	symbol("tree", 0.14, 0.62, 0.2, 0)
	symbol("tree", 0.27, 0.68, 0.15, 0.1)
	symbol("tree", 0.9, 0.74, 0.2, 0)
	symbol("way", 0.5, 0.77, 0.26, 0)
end

-- Returns the framed plate (it can grow to fill the screen).
return function(parent: Frame, captionHeight: number): Frame
	local mount = Instance.new("Frame")
	mount.Name = "Mount"
	mount.BackgroundTransparency = 1
	mount.Size = UDim2.new(1, 0, 1, -captionHeight)
	mount.Parent = parent
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.BackgroundColor3 = Theme.PAPER_SHADE
	plate.BorderSizePixel = 0
	plate.ClipsDescendants = true
	plate.Position = UDim2.fromOffset(6, 6)
	plate.Size = UDim2.new(1, -12, 1, -12)
	plate.Parent = mount
	Theme.stroke(plate, INK, 2, 0.1)
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.Size = UDim2.fromScale(1, 1)
	rim.Parent = mount
	Theme.stroke(rim, Theme.INK_GOLD, 1, 0.1)
	if IMAGE == "" then
		draw(plate)
	else
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = IMAGE
		image.ScaleType = Enum.ScaleType.Crop
		image.Size = UDim2.fromScale(1, 1)
		image.Parent = plate
	end
	local caption = Theme.label(parent, CAPTION, { size = 18, title = true, alignX = Enum.TextXAlignment.Center })
	caption.AnchorPoint = Vector2.new(0, 1)
	caption.Position = UDim2.fromScale(0, 1)
	caption.Size = UDim2.new(1, 0, 0, captionHeight - 4)
	caption.TextScaled = true
	return plate
end
