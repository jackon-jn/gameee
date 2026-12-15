--!strict
-- Builds the Colossal Stone Golem: from the Blender mesh kit when the place has the model tagged GolemTemplate,
-- else from parts (rock legs, trunk, shoulders, arms, head and glowing runes; dev places without the kit).
-- Root (the PrimaryPart) sits at the feet; every other part is welded to it, so moving Root moves the giant.
local CollectionService = game:GetService("CollectionService")

local GolemModel = {}

local ROCK = Color3.fromRGB(104, 100, 94)
local DARK = Color3.fromRGB(70, 68, 66)
local RUNE = Color3.fromRGB(255, 170, 60)

function GolemModel.build(height: number, health: number): Model
	local u = height / 64 -- every size below is written for a 64 stud giant
	local model = Instance.new("Model")
	model.Name = "ColossalStoneGolem"

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(4, 1, 4)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new(0, 0.5, 0)
	root.Parent = model
	model.PrimaryPart = root

	local function weld(p: BasePart)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = root, p
		w.Parent = p
	end

	local function addLight(at: BasePart)
		local light = Instance.new("PointLight")
		light.Color = RUNE
		light.Range = 60
		light.Brightness = 2
		light.Parent = at
	end

	local function addHumanoid()
		local humanoid = Instance.new("Humanoid")
		humanoid.MaxHealth = health
		humanoid.Health = health
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.Parent = model
	end

	-- The mesh template: its pivot is at the feet; it is scaled to `height`.
	local template = CollectionService:GetTagged("GolemTemplate")[1]
	if template and template:IsA("Model") then
		local pivot = template:GetPivot()
		local _, box = template:GetBoundingBox()
		local s = height / box.Y
		local chest: BasePart? = nil
		for _, p in template:GetDescendants() do
			if p:IsA("BasePart") then
				local c = p:Clone()
				local rel = pivot:ToObjectSpace(p.CFrame)
				c.Size = p.Size * s
				c.CFrame = CFrame.new(rel.Position * s) * rel.Rotation
				c.Anchored = false
				c.CanCollide = false
				weld(c)
				c.Parent = model
				if c.Material == Enum.Material.Neon and (chest == nil or c.Size.Magnitude > chest.Size.Magnitude) then
					chest = c
				end
			end
		end
		if chest then
			addLight(chest)
		end
		addHumanoid()
		return model
	end

	local function add(
		name: string,
		size: Vector3,
		at: Vector3,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * u
		p.CFrame = CFrame.new(at * u)
		p.Color = color
		p.Material = material
		p.Shape = shape or Enum.PartType.Block
		p.Anchored = false
		p.CanCollide = false
		p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		weld(p)
		p.Parent = model
		return p
	end

	for _, sx in { -1, 1 } do
		add("Leg", Vector3.new(11, 26, 11), Vector3.new(sx * 8, 13, 0), ROCK, Enum.Material.Slate)
		add("Foot", Vector3.new(14, 4, 17), Vector3.new(sx * 8, 2, 2), DARK, Enum.Material.Rock)
		add("Arm", Vector3.new(9, 30, 9), Vector3.new(sx * 21, 37, 0), ROCK, Enum.Material.Slate)
		add("Fist", Vector3.new(13, 12, 13), Vector3.new(sx * 21, 19, 2), DARK, Enum.Material.Rock)
		add(
			"Shoulder",
			Vector3.new(16, 12, 16),
			Vector3.new(sx * 17, 51, 0),
			DARK,
			Enum.Material.Rock,
			Enum.PartType.Ball
		)
		add("Eye", Vector3.new(2.6, 1.6, 1), Vector3.new(sx * 3.4, 58, -5.4), RUNE, Enum.Material.Neon)
	end
	add("Pelvis", Vector3.new(24, 8, 14), Vector3.new(0, 28, 0), DARK, Enum.Material.Rock)
	add("Trunk", Vector3.new(26, 24, 16), Vector3.new(0, 44, 0), ROCK, Enum.Material.Slate)
	add("Head", Vector3.new(12, 12, 12), Vector3.new(0, 58, 0), DARK, Enum.Material.Rock)
	add("Crown", Vector3.new(14, 5, 14), Vector3.new(0, 64, 0), ROCK, Enum.Material.Slate)
	for i = 1, 3 do
		add("RuneBar", Vector3.new(14 - i * 2, 1.4, 1), Vector3.new(0, 38 + i * 5, -8.4), RUNE, Enum.Material.Neon)
	end
	local core =
		add("Core", Vector3.new(5, 5, 2), Vector3.new(0, 46, -8.6), RUNE, Enum.Material.Neon, Enum.PartType.Ball)
	addLight(core)
	addHumanoid()

	-- bodies of the welded parts stay put while Root is anchored; the whole assembly counts as anchored
	return model
end

return GolemModel
