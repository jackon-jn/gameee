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

return Icons
