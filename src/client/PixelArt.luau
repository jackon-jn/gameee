--!strict
-- Draws small pixel pictures (the heart and bolt of the vitals, the death screen's skull) from rows of characters.
local PixelArt = {}

export type Colors = { [string]: Color3 }

-- One square Frame of `pixel` px per character that has a colour in `colors`; any other character stays empty.
function PixelArt.draw(parent: Instance, rows: { string }, pixel: number, colors: Colors): Frame
	local holder = Instance.new("Frame")
	holder.Name = "PixelArt"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(#rows[1] * pixel, #rows * pixel)
	for y, row in rows do
		for x = 1, #row do
			local color = colors[string.sub(row, x, x)]
			if color then
				local cell = Instance.new("Frame")
				cell.BackgroundColor3 = color
				cell.BorderSizePixel = 0
				cell.Position = UDim2.fromOffset((x - 1) * pixel, (y - 1) * pixel)
				cell.Size = UDim2.fromOffset(pixel, pixel)
				cell.Parent = holder
			end
		end
	end
	holder.Parent = parent
	return holder
end

-- Recolours every pixel of a picture.
function PixelArt.tint(picture: Frame, color: Color3)
	for _, cell in picture:GetChildren() do
		if cell:IsA("Frame") then
			cell.BackgroundColor3 = color
		end
	end
end

return PixelArt
