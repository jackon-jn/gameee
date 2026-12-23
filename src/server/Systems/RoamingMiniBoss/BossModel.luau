--!strict
-- Builds an ambush mini-boss from parts in the colours of its Bosses.MINI entry: a hunched trunk, a head with
-- glowing eyes, two long claws and back spikes. Root (the PrimaryPart) sits at the feet; every part is welded to it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local PartBreaks = require(ReplicatedStorage.Shared.PartBreaks)

local BossModel = {}

function BossModel.build(id: string): Model
	local spec = Bosses.MINI[id]
	assert(spec, `BossModel: no data for {id}`)
	local u = spec.height / 20 -- written for a 20 stud creature
	local model = Instance.new("Model")
	model.Name = spec.name

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(3, 1, 3)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new(0, 0.5, 0)
	root.Parent = model
	model.PrimaryPart = root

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
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, p
		weld.Parent = p
		p.Parent = model
		return p
	end

	for _, sx in { -1, 1 } do
		local leg = add("Leg", Vector3.new(4, 8, 4), Vector3.new(sx * 3, 4, 0), spec.body, Enum.Material.Slate)
		local claw = add("Claw", Vector3.new(3, 12, 3.4), Vector3.new(sx * 7.5, 9, -2), spec.body, Enum.Material.Rock)
		local tip = Vector3.new(sx * 7.5, 2.4, -3)
		local clawTip = add("ClawTip", Vector3.new(1.6, 3, 1.6), tip, spec.accent, Enum.Material.Neon)
		PartBreaks.tag(leg, "Leg", sx > 0)
		PartBreaks.tag(claw, "Arm", sx > 0)
		PartBreaks.tag(clawTip, "Arm", sx > 0)
		add("Eye", Vector3.new(1.2, 1, 0.6), Vector3.new(sx * 1.6, 15, -3.7), spec.accent, Enum.Material.Neon)
	end
	add("Trunk", Vector3.new(10, 9, 7), Vector3.new(0, 11, 0), spec.body, Enum.Material.Slate)
	add("Head", Vector3.new(6, 5, 5.5), Vector3.new(0, 15.5, -2), spec.body, Enum.Material.Rock)
	for i = 1, 4 do
		add("Spike", Vector3.new(1.4, 4, 1.4), Vector3.new((i - 2.5) * 2.2, 17.5, 1.8), spec.accent, Enum.Material.Neon)
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = spec.health
	humanoid.Health = spec.health
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	return model
end

-- Sets every visible part's transparency in one go (the lurk fade; Root stays invisible). An unseen body cannot be hit.
function BossModel.setTransparency(model: Model, value: number)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Name ~= "Root" then
			part.Transparency = value
			part.CanQuery = value < 1 and not PartBreaks.gone(model, part)
		end
	end
end

return BossModel
