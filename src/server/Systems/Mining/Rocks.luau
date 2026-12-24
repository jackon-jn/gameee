--!strict
-- Builds one ore rock from parts on the ground at its spot. The Model's pivot sits on the ground, so a client can
-- shrink it with ScaleTo and it stays standing.
local CollectionService = game:GetService("CollectionService")

local MiningConfig = require(game:GetService("ReplicatedStorage").Shared.MiningConfig)

local Rocks = {}

local STONE = Color3.fromRGB(96, 92, 88)

local function piece(model: Model, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = Enum.Material.Slate
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Parent = model
	return part
end

function Rocks.build(kind: MiningConfig.Kind, ground: Vector3, seed: number): Model
	local rng = Random.new(seed)
	local size = kind.size
	local model = Instance.new("Model")
	model.Name = kind.name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local base = CFrame.new(ground) * CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
	local function tilted(offset: Vector3, tilt: number): CFrame
		local x, z = rng:NextNumber(-tilt, tilt), rng:NextNumber(-tilt, tilt)
		return base * CFrame.new(offset) * CFrame.Angles(x, rng:NextNumber(0, 1), z)
	end

	local body = piece(
		model,
		"Rock",
		Vector3.new(size, size * 0.7, size * 0.85),
		tilted(Vector3.new(0, size * 0.28, 0), 0.15),
		STONE
	)
	body.CanCollide, body.CanQuery = true, true
	body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new(ground))
	model.PrimaryPart = body

	for i = 1, 3 do
		local angle = i * 2.1 + rng:NextNumber(0, 1)
		local lump = size * rng:NextNumber(0.3, 0.55)
		local offset = Vector3.new(math.cos(angle) * size * 0.45, lump * 0.25, math.sin(angle) * size * 0.45)
		piece(model, "Lump", Vector3.new(lump, lump * 0.8, lump), tilted(offset, 0.4), STONE:Lerp(Color3.new(), 0.15))
	end
	for i = 1, 6 do
		local angle = i * 1.05 + rng:NextNumber(0, 0.6)
		local long, thick = size * rng:NextNumber(0.28, 0.45), size * rng:NextNumber(0.1, 0.16)
		local reach = size * rng:NextNumber(0.25, 0.45)
		local offset = Vector3.new(math.cos(angle) * reach, size * rng:NextNumber(0.4, 0.65), math.sin(angle) * reach)
		local ore = piece(model, "Ore", Vector3.new(thick, long, thick), tilted(offset, 0.6), kind.color)
		if kind.glow then
			ore.Material = Enum.Material.Neon -- a dark colour: it shows in the dark without blooming
		end
	end
	if kind.glow then
		local above = Instance.new("Attachment")
		above.Position = Vector3.new(0, size * 0.65, 0)
		above.Parent = body
		local light = Instance.new("PointLight")
		light.Color = kind.color:Lerp(Color3.new(1, 1, 1), 0.35)
		light.Brightness = kind.glow
		light.Range = 16
		light.Parent = above
	end

	model:SetAttribute("Kind", kind.id)
	model:SetAttribute("Health", kind.hp)
	model:SetAttribute("MaxHealth", kind.hp)
	CollectionService:AddTag(model, MiningConfig.TAG)
	return model
end

return Rocks
