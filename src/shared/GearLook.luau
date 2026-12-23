--!strict
-- The material and colours of worn gear per class, and the block both limb gear and body gear build their pieces from:
-- welded to a character part, massless and untouchable, so it never changes how the character moves or what hits it.
type Style = { material: Enum.Material, color: Color3, band: Color3 }

local STYLE: { [string]: Style } = {
	Leather = {
		material = Enum.Material.Leather,
		color = Color3.fromRGB(104, 68, 42),
		band = Color3.fromRGB(58, 38, 26),
	},
	Iron = { material = Enum.Material.Metal, color = Color3.fromRGB(112, 118, 126), band = Color3.fromRGB(62, 66, 74) },
	Stone = {
		material = Enum.Material.Granite, -- the place turns Slate into its near-black terrain rock
		color = Color3.fromRGB(128, 122, 108),
		band = Color3.fromRGB(178, 142, 74),
	},
}

local GearLook = {}

-- A block of `size` with its centre `y` studs above the middle of `on`; `band` takes the class's trim colour.
function GearLook.block(model: Model, on: BasePart, size: Vector3, y: number, class: string, band: boolean): Part
	local style = STYLE[class]
	local part = Instance.new("Part")
	part.Size = size
	part.Material = style.material
	part.Color = if band then style.band else style.color
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CastShadow = false
	part.CFrame = on.CFrame * CFrame.new(0, y, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = on, part
	weld.Parent = part
	part.Parent = model
	return part
end

return GearLook
