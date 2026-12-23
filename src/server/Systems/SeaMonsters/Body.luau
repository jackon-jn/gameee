--!strict
-- Builds a sea monster from parts: an invisible anchored HumanoidRootPart at the head, and a tail of segments, each hung from the
-- one before by a Motor6D the client bends (client SeaMonsters). It faces -Z.
local Data = require(game:GetService("ReplicatedStorage").Shared.SeaMonsterData)

local Body = {}

local function piece(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, glow: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = if glow then Enum.Material.Neon else Enum.Material.Slate
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = name == "Head" or name == "Segment" -- eyes and fins move every frame for nothing
	p.Massless = true
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

local function rounded(p: Part)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
end

function Body.build(kind: Data.Kind): Model
	local g = kind.girth
	local model = Instance.new("Model")
	model.Name = kind.name

	local root = piece(model, "HumanoidRootPart", Vector3.one * g, CFrame.identity, kind.body)
	root.Transparency = 1
	root.Anchored = true
	root.CanQuery = false
	model.PrimaryPart = root

	local head = piece(model, "Head", Vector3.new(g, g * 0.8, g * 1.5), CFrame.identity, kind.body)
	rounded(head)
	weld(root, head)
	for _, s in { -1, 1 } do
		local eye = CFrame.new(s * g * 0.36, g * 0.16, -g * 0.45)
		weld(head, piece(model, "Eye", Vector3.one * g * 0.16, eye, kind.accent, true))
		local fin = CFrame.new(s * g * 0.65, 0, g * 0.3) * CFrame.Angles(0, s * 0.5, s * -0.3)
		weld(head, piece(model, "Fin", Vector3.new(g * 0.8, g * 0.06, g * 0.5), fin, kind.accent))
	end

	local before: BasePart, reach = head, g * 0.55
	local z = 0
	for i = 1, kind.segments do
		local w = g * (0.95 - 0.75 * i / kind.segments)
		local length = g * 0.9
		z += reach
		local joint = CFrame.new(0, 0, z)
		local seg = piece(
			model,
			"Segment",
			Vector3.new(w, w * 0.9, length * 1.35),
			joint * CFrame.new(0, 0, length * 0.45),
			kind.body
		)
		rounded(seg)
		local crest = piece(
			model,
			"Crest",
			Vector3.new(g * 0.06, w * 0.7, length * 0.7),
			seg.CFrame * CFrame.new(0, w * 0.6, 0),
			kind.accent,
			i % 3 == 0
		)
		weld(seg, crest)
		local motor = Instance.new("Motor6D")
		motor.Name = "Spine"
		motor.Part0, motor.Part1 = before, seg
		motor.C0 = before.CFrame:ToObjectSpace(joint)
		motor.C1 = seg.CFrame:ToObjectSpace(joint)
		motor:SetAttribute("Order", i)
		motor.Parent = seg
		before, reach = seg, length * 0.9
	end
	local tail = CFrame.new(0, 0, z + g)
	weld(before, piece(model, "TailFin", Vector3.new(g * 0.08, g * 1.1, g * 0.7), tail, kind.accent))

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = kind.health
	humanoid.Health = kind.health
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model
	return model
end

return Body
