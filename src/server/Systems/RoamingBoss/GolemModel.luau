--!strict
-- Builds the Colossal Stone Golem: from the Blender mesh kit when the place has the model tagged GolemTemplate,
-- else from parts (dev places without the kit). Root (the PrimaryPart, anchored, invisible) sits at the feet.
-- The body is nine groups (GolemModel.JOINTS): each group's parts are welded to its largest part, and a Motor6D
-- named after the group joins it to its parent group at the kit's pivot, so each client can pose the arms, head
-- and hammer (RoamingBoss client). Moving Root moves the whole giant.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartBreaks = require(ReplicatedStorage.Shared.PartBreaks)

local GolemModel = {}

-- Pivots of the 64 stud kit (tools/blender_creature_kit.py GOLEM_JOINTS in Roblox axes, facing -Z, right hand +X)
-- and the group each one hangs from. Parents come before children.
GolemModel.JOINTS = {
	{ name = "Torso", parent = "Root", at = Vector3.new(0, 26, 0) },
	{ name = "LegL", parent = "Root", at = Vector3.new(-8.5, 26, 0) },
	{ name = "LegR", parent = "Root", at = Vector3.new(8.5, 26, 0) },
	{ name = "Head", parent = "Torso", at = Vector3.new(0, 52.5, -1) },
	{ name = "UpperArmL", parent = "Torso", at = Vector3.new(-20.5, 50, 0) },
	{ name = "UpperArmR", parent = "Torso", at = Vector3.new(20.5, 50, 0) },
	{ name = "LowerArmL", parent = "UpperArmL", at = Vector3.new(-21, 34, 0) },
	{ name = "LowerArmR", parent = "UpperArmR", at = Vector3.new(21, 34, 0) },
	{ name = "Hammer", parent = "LowerArmR", at = Vector3.new(21, 18.5, -1.5) },
}

local ROCK = Color3.fromRGB(104, 100, 94)
local DARK = Color3.fromRGB(70, 68, 66)
local RUNE = Color3.fromRGB(255, 170, 60)
local WOOD = Color3.fromRGB(92, 66, 44)

local parentOf: { [string]: string } = {}
for _, joint in GolemModel.JOINTS do
	parentOf[joint.name] = joint.parent
end

-- The kit names its groups "CreatureGolem<Group>" (a child Model, or the part's own name before "_").
local function kitGroup(part: Instance, template: Instance): string
	local node: Instance? = part
	while node and node ~= template do
		local group = node.Name:match("^CreatureGolem(%a+)")
		if group and parentOf[group] then
			return group
		end
		node = node.Parent
	end
	return "Torso"
end

local function volume(p: BasePart): number
	return p.Size.X * p.Size.Y * p.Size.Z
end

function GolemModel.build(height: number, health: number): Model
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

	local groups: { [string]: { BasePart } } = {}
	local function put(group: string, p: BasePart)
		local list = groups[group] or {}
		groups[group] = list
		table.insert(list, p)
		p.Anchored = false
		p.CanCollide = false
		if group == "Hammer" then
			PartBreaks.tag(p, "Arm", true) -- it falls with the arm that holds it
		else
			local limb, side = group:match("^%a-(%u%l+)([LR])$")
			if limb == "Arm" or limb == "Leg" then
				PartBreaks.tag(p, limb, side == "R")
			end
		end
		p.Parent = model
	end

	local function addLight(at: BasePart)
		local light = Instance.new("PointLight")
		light.Color = RUNE
		light.Range = 60
		light.Brightness = 2
		light.Parent = at
	end

	local scale: number
	local template = CollectionService:GetTagged("GolemTemplate")[1]
	if template and template:IsA("Model") then
		-- The mesh template: its pivot is at the feet; it is scaled to `height`.
		local pivot = template:GetPivot()
		local _, box = template:GetBoundingBox()
		scale = height / box.Y
		local chest: BasePart? = nil
		for _, p in template:GetDescendants() do
			if p:IsA("BasePart") then
				local c = p:Clone()
				local rel = pivot:ToObjectSpace(p.CFrame)
				c.Size = p.Size * scale
				c.CFrame = CFrame.new(rel.Position * scale) * rel.Rotation
				put(kitGroup(p, template), c)
				if c.Material == Enum.Material.Neon and (chest == nil or volume(c) > volume(chest)) then
					chest = c
				end
			end
		end
		if chest then
			addLight(chest)
		end
	else
		scale = height / 64 -- every size below is written for a 64 stud giant
		local function add(
			group: string,
			name: string,
			size: Vector3,
			at: Vector3,
			color: Color3,
			material: Enum.Material,
			shape: Enum.PartType?
		): Part
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size * scale
			p.CFrame = CFrame.new(at * scale)
			p.Color = color
			p.Material = material
			p.Shape = shape or Enum.PartType.Block
			p.CastShadow = true
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			put(group, p)
			return p
		end

		for _, sx in { -1, 1 } do
			local side = if sx < 0 then "L" else "R"
			add("Leg" .. side, "Leg", Vector3.new(11, 26, 11), Vector3.new(sx * 8, 13, 0), ROCK, Enum.Material.Slate)
			add("Leg" .. side, "Foot", Vector3.new(14, 4, 17), Vector3.new(sx * 8, 2, 2), DARK, Enum.Material.Rock)
			local upper, lower = "UpperArm" .. side, "LowerArm" .. side
			add(upper, "UpperArm", Vector3.new(9, 17, 9), Vector3.new(sx * 21, 43, 0), ROCK, Enum.Material.Slate)
			add(lower, "LowerArm", Vector3.new(9, 14, 9), Vector3.new(sx * 21, 28, 0), ROCK, Enum.Material.Slate)
			add(lower, "Fist", Vector3.new(13, 12, 13), Vector3.new(sx * 21, 19, 2), DARK, Enum.Material.Rock)
			add(
				upper,
				"Shoulder",
				Vector3.new(16, 12, 16),
				Vector3.new(sx * 17, 51, 0),
				DARK,
				Enum.Material.Rock,
				Enum.PartType.Ball
			)
			add("Head", "Eye", Vector3.new(2.6, 1.6, 1), Vector3.new(sx * 3.4, 58, -5.4), RUNE, Enum.Material.Neon)
		end
		add("Torso", "Pelvis", Vector3.new(24, 8, 14), Vector3.new(0, 28, 0), DARK, Enum.Material.Rock)
		add("Torso", "Trunk", Vector3.new(26, 24, 16), Vector3.new(0, 44, 0), ROCK, Enum.Material.Slate)
		add("Head", "Head", Vector3.new(12, 12, 12), Vector3.new(0, 58, 0), DARK, Enum.Material.Rock)
		add("Head", "Crown", Vector3.new(14, 5, 14), Vector3.new(0, 64, 0), ROCK, Enum.Material.Slate)
		for i = 1, 3 do
			local size = Vector3.new(14 - i * 2, 1.4, 1)
			add("Torso", "RuneBar", size, Vector3.new(0, 38 + i * 5, -8.4), RUNE, Enum.Material.Neon)
		end
		local core = add(
			"Torso",
			"Core",
			Vector3.new(5, 5, 2),
			Vector3.new(0, 46, -8.6),
			RUNE,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		addLight(core)
		-- the hammer hangs from the right fist, its head resting on the ground
		add("Hammer", "HammerHead", Vector3.new(10, 7, 12), Vector3.new(21, 3.5, -3), DARK, Enum.Material.Basalt)
		add("Hammer", "HammerHandle", Vector3.new(2.4, 12, 2.4), Vector3.new(21, 13, -3), WOOD, Enum.Material.Wood)
	end

	-- weld each group to its largest part, then hinge the groups together at the kit's pivots
	local mains: { [string]: BasePart } = { Root = root }
	for group, parts in groups do
		local main = parts[1]
		for _, p in parts do
			if volume(p) > volume(main) then
				main = p
			end
		end
		mains[group] = main
		for _, p in parts do
			if p ~= main then
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = main, p
				weld.Parent = p
			end
		end
	end
	for _, joint in GolemModel.JOINTS do
		local parent = joint.parent
		while not mains[parent] do -- a kit without this group: hang from the next one up
			parent = parentOf[parent]
		end
		local part0, part1 = mains[parent], mains[joint.name]
		if part1 then
			local pivot = CFrame.new(joint.at * scale)
			local motor = Instance.new("Motor6D")
			motor.Name = joint.name
			motor.Part0, motor.Part1 = part0, part1
			motor.C0 = part0.CFrame:ToObjectSpace(pivot)
			motor.C1 = part1.CFrame:ToObjectSpace(pivot)
			motor.Parent = part1
		end
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = health
	humanoid.Health = health
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	return model
end

return GolemModel
