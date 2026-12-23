--!strict
-- Builds the Fishing Rod tool, and the bobber with its line, from parts. The rod's tip is the Attachment "Tip".
local FishingConfig = require(game:GetService("ReplicatedStorage").Shared.FishingConfig)

local Rod = {}

local WOOD, LEATHER, BRASS = Color3.fromRGB(96, 64, 40), Color3.fromRGB(70, 42, 28), Color3.fromRGB(176, 138, 72)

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

-- The rod runs up the handle's Y axis.
function Rod.tool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = FishingConfig.TOOL_NAME
	tool.ToolTip = "Hold to cast at any water"
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.3, 0) * CFrame.Angles(math.rad(35), 0, 0)
	local handle = piece("Handle", Vector3.new(0.26, 1.5, 0.26), LEATHER, Enum.Material.Leather)
	handle.Parent = tool

	local function add(part: Part, at: CFrame)
		part.CFrame = handle.CFrame * at
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = handle, part
		weld.Parent = part
		part.Parent = tool
	end
	add(piece("Butt", Vector3.new(0.17, 2.4, 0.17), WOOD, Enum.Material.Wood), CFrame.new(0, 1.9, 0))
	local pole = piece("Pole", Vector3.new(0.1, 3, 0.1), WOOD, Enum.Material.Wood)
	add(pole, CFrame.new(0, 4.55, 0))
	local reel = piece("Reel", Vector3.new(0.3, 0.5, 0.5), BRASS, Enum.Material.Metal)
	reel.Shape = Enum.PartType.Cylinder
	add(reel, CFrame.new(0, 0.95, -0.3))

	local tip = Instance.new("Attachment")
	tip.Name = "Tip"
	tip.Position = Vector3.new(0, 1.5, 0)
	tip.Parent = pole
	return tool
end

-- A floating bobber at `at`, tied to the held rod. Every player sees both.
function Rod.bobber(player: Player, tool: Tool, at: Vector3): Part
	local bobber = piece("Bobber", Vector3.new(0.7, 0.7, 0.7), Color3.fromRGB(196, 60, 48), Enum.Material.SmoothPlastic)
	bobber.Shape = Enum.PartType.Ball
	bobber.Anchored = true
	bobber.Position = at
	bobber:SetAttribute("UserId", player.UserId)
	local ring = Instance.new("Attachment")
	ring.Position = Vector3.new(0, 0.35, 0)
	ring.Parent = bobber
	local line = Instance.new("Beam")
	line.Name = "Line"
	line.Attachment0 = tool:FindFirstChild("Tip", true) :: Attachment
	line.Attachment1 = ring
	line.Width0, line.Width1 = 0.05, 0.05
	line.FaceCamera = true
	line.LightInfluence = 1
	line.Color = ColorSequence.new(Color3.fromRGB(235, 228, 210))
	line.Transparency = NumberSequence.new(0.25)
	line.Parent = bobber
	bobber.Parent = workspace
	return bobber
end

return Rod
