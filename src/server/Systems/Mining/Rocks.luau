--!strict
-- Builds one ore rock from boulders on the ground at its spot. The Model's pivot sits on the ground, so a client can
-- shrink it with ScaleTo and it stays standing. Also gives a rock the look of a rare variant (docs/MVP-SPEC.md
-- "Gathering").
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MiningConfig = require(ReplicatedStorage.Shared.MiningConfig)
local Mutations = require(ReplicatedStorage.Shared.Mutations)

local Rocks = {}

local BOULDER = "rbxassetid://77540803402899" -- the mesh of Boulder_C, already all over the map
local STONE = Color3.fromRGB(135, 130, 124)
local VARIANT_GLOW = 1.6 -- light of a variant on a rock that has none of its own

local function addLight(body: BasePart, color: Color3, brightness: number)
	local above = Instance.new("Attachment")
	above.Name = "Glow"
	above.Position = Vector3.new(0, body.Size.X * 0.65, 0)
	above.Parent = body
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = 16
	light.Parent = above
end

local function ownLight(kind: MiningConfig.Kind): Color3
	return kind.color:Lerp(Color3.new(1, 1, 1), 0.35)
end

-- Makes the rock a Mutations.LIST variant, or puts its normal look back when `id` is nil.
function Rocks.mutate(model: Model, kind: MiningConfig.Kind, id: string?)
	local mutation = if id then Mutations.get(id) else nil
	model:SetAttribute("Mutation", if mutation then mutation.id else nil)
	for _, thing in model:GetChildren() do
		if thing:IsA("BasePart") and (thing.Name == "Ore" or thing.Name == "Vein") then
			thing.Color = if mutation then mutation.color else kind.color
			if thing.Name == "Vein" then
				thing.Material = if mutation or kind.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
	local body = model.PrimaryPart :: BasePart
	local above = body:FindFirstChild("Glow")
	if not mutation and not kind.glow then
		if above then
			above:Destroy()
		end
		return
	end
	local color = if mutation then mutation.color else ownLight(kind)
	local light = above and above:FindFirstChildOfClass("PointLight")
	if light then
		light.Color = color
	else
		addLight(body, color, VARIANT_GLOW)
	end
end

local shape: BasePart? = nil

-- The boulder every piece is a copy of. Yields the first time; a plain block when the mesh does not load.
local function boulder(): BasePart
	if not shape then
		local ok, made = pcall(function()
			return AssetService:CreateMeshPartAsync(
				Content.fromUri(BOULDER),
				{ CollisionFidelity = Enum.CollisionFidelity.Hull }
			)
		end)
		if not ok then
			warn(`[Mining] the boulder mesh did not load, rocks are blocks: {made}`)
		end
		shape = if ok then made else Instance.new("Part")
	end
	return shape :: BasePart
end

local function piece(model: Model, name: string, size: Vector3, at: CFrame, color: Color3): BasePart
	local part = boulder():Clone()
	part.Name = name
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = Enum.Material.Granite -- the map's Slate and Rock pictures are too dark to take a colour
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Parent = model
	return part
end

function Rocks.build(kind: MiningConfig.Kind, ground: Vector3, seed: number): Model
	local rng = Random.new(seed)
	local size = assert(kind.size, "a rock kind needs a size")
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
		Vector3.new(size, size * 0.8, size * 0.9),
		tilted(Vector3.new(0, size * 0.28, 0), 0.15),
		STONE
	)
	body.CanCollide, body.CanQuery, body.CastShadow = true, true, true
	body.PivotOffset = body.CFrame:ToObjectSpace(CFrame.new(ground))
	model.PrimaryPart = body

	for i = 1, 3 do
		local angle = i * 2.1 + rng:NextNumber(0, 1)
		local lump = size * rng:NextNumber(0.3, 0.55)
		local offset = Vector3.new(math.cos(angle) * size * 0.45, lump * 0.25, math.sin(angle) * size * 0.45)
		piece(model, "Lump", Vector3.new(lump, lump * 0.8, lump), tilted(offset, 0.4), STONE:Lerp(Color3.new(), 0.15))
	end
	-- Ore lies on the boulder, taken as an egg shape of the same size, and sticks out by about half its thickness.
	-- Only the two narrow veins glow: Neon has no shading, so a whole glowing slab looks like flat paper.
	local half = body.Size / 2
	for i = 1, 7 do
		local vein = i > 5
		local angle, up = i * 0.9 + rng:NextNumber(0, 0.5), rng:NextNumber(0.1, 1.2)
		local out = Vector3.new(math.cos(angle) * math.cos(up), math.sin(up), math.sin(angle) * math.cos(up))
		local long, thick = size * rng:NextNumber(0.25, 0.42), size * rng:NextNumber(0.12, 0.18)
		local at = CFrame.lookAlong(out * half, (out / half).Unit) * CFrame.Angles(0, 0, rng:NextNumber(0, math.pi))
		local wide = if vein then thick * 0.35 else thick
		local ore =
			piece(model, if vein then "Vein" else "Ore", Vector3.new(wide, long, thick), body.CFrame * at, kind.color)
		ore.Material = if vein and kind.glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	if kind.glow then
		addLight(body, ownLight(kind), kind.glow)
	end

	model:SetAttribute("Kind", kind.id)
	model:SetAttribute("Health", kind.hp)
	model:SetAttribute("MaxHealth", kind.hp)
	CollectionService:AddTag(model, MiningConfig.TAG)
	return model
end

return Rocks
