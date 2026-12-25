--!strict
-- Builds the Pickaxe and Axe tools from parts: wooden haft, leather grip and a dark iron head (docs/MVP-SPEC.md
-- "Gathering").
local Tools = {}

local WOOD, LEATHER, IRON = Color3.fromRGB(96, 64, 40), Color3.fromRGB(70, 42, 28), Color3.fromRGB(70, 70, 76)
local TIPS: { [string]: string } = { Pickaxe = "Hold to mine ore", Axe = "Hold to chop trees" }

local function piece(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Massless = true
	return part
end

-- The haft runs up the handle's Y axis; the swing goes toward the handle's -Z. `name` is a GatheringConfig.TOOLS name.
function Tools.tool(name: string): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.ToolTip = TIPS[name]
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.3, 0) * CFrame.Angles(math.rad(35), 0, 0)
	local handle = piece("Handle", Vector3.new(0.3, 1.2, 0.3), LEATHER, Enum.Material.Leather)
	handle.Parent = tool

	local function add(part: Part, at: CFrame)
		part.CFrame = handle.CFrame * at
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = handle, part
		weld.Parent = part
		part.Parent = tool
	end
	add(piece("Haft", Vector3.new(0.22, 2, 0.22), WOOD, Enum.Material.Wood), CFrame.new(0, 1.6, 0))
	if name == "Axe" then
		add(piece("Head", Vector3.new(0.34, 0.5, 0.5), IRON, Enum.Material.Metal), CFrame.new(0, 2.35, 0))
		add(piece("Blade", Vector3.new(0.14, 0.95, 0.55), IRON, Enum.Material.Metal), CFrame.new(0, 2.35, -0.5))
		return tool
	end
	add(piece("Head", Vector3.new(0.4, 0.45, 0.6), IRON, Enum.Material.Metal), CFrame.new(0, 2.6, 0))
	for _, side in { -1, 1 } do
		add(
			piece("Point", Vector3.new(0.24, 0.24, 0.9), IRON, Enum.Material.Metal),
			CFrame.new(0, 2.48, side * 0.68) * CFrame.Angles(math.rad(side * 18), 0, 0)
		)
	end
	return tool
end

return Tools
