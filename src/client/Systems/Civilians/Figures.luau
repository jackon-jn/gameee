--!strict
-- The drawn bodies of the hub's people: a copy of the rig the server shares, in the person's colours, with hair or a
-- hood, sleeves and a belt, and dark iron armour for a guard. Only the root is anchored and moved; the limbs hang on it and nothing here touches physics.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Kin = require(script.Parent.Kin)
local Theme = require(script.Parent.Parent.Parent.Theme)

local IRON = Color3.fromRGB(62, 64, 70)
local IRON_DARK = Color3.fromRGB(42, 43, 48)
local STEEL = Color3.fromRGB(120, 122, 128)

-- The spear against the torso: upright by the left hand while standing, across the back on the move.
local IN_HAND = CFrame.new(-1.5, 0.6, -0.6)
local ON_BACK = CFrame.new(0, 0.3, 0.75) * CFrame.Angles(0, 0, math.rad(35))

export type Figure = {
	model: Model,
	root: BasePart,
	height: number, -- from the feet up to the root
	spear: Weld?,
	hover: number?, -- studs a fairy floats above its feet
}

-- A villager's people, place among the village's six and the village's colour.
export type Folk = { race: string, i: number, accent: Color3 }

local Figures = {}

local rig: Model? = nil

local function piece(
	model: Model,
	on: BasePart,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	class: string?
): (BasePart, Weld)
	local part = Instance.new(class or "Part") :: BasePart
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.CastShadow = false
	part.Massless = true
	part.CFrame = on.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = on, part, offset
	weld.Parent = part
	part.Parent = model
	return part, weld
end

-- Breastplate, belt, pauldrons, an open helm and a spear.
local function arm(model: Model): Weld?
	local torso, head = model:FindFirstChild("Torso"), model:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return nil
	end
	local metal, leather = Enum.Material.Metal, Enum.Material.Leather
	local v3, at, turn = Vector3.new, CFrame.new, CFrame.Angles
	piece(model, torso, v3(2.1, 1.5, 1.2), at(0, 0.25, 0), IRON, metal)
	piece(model, torso, v3(0.25, 1.3, 0.12), at(0, 0.25, -0.62), IRON_DARK, metal) -- the ridge down the front
	piece(model, torso, v3(2.06, 0.35, 1.14), at(0, -0.7, 0), Theme.LEATHER, leather)
	for side, name in { [-1] = "Left Arm", [1] = "Right Arm" } do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			piece(model, limb, v3(1.25, 0.55, 1.3), at(side * 0.06, 0.85, 0) * turn(0, 0, side * -0.2), IRON, metal)
			piece(model, limb, v3(1.1, 0.7, 1.1), at(0, -0.45, 0), IRON_DARK, metal)
		end
	end
	piece(model, head, v3(1.4, 0.4, 1.4), at(0, 0.55, 0), IRON, metal)
	piece(model, head, v3(0.18, 0.22, 1.45), at(0, 0.83, 0), IRON_DARK, metal) -- the comb on top
	piece(model, head, v3(1.4, 1, 0.2), at(0, 0, 0.62), IRON, metal)
	for side = -1, 1, 2 do
		piece(model, head, v3(0.16, 0.95, 0.8), at(side * 0.64, 0, 0.18), IRON, metal)
	end
	local shaft, hold = piece(model, torso, v3(0.18, 6.6, 0.18), IN_HAND, Theme.WOOD_DARK, Enum.Material.Wood)
	piece(model, shaft, v3(0.3, 0.3, 0.3), at(0, 3.3, 0), IRON_DARK, metal)
	for side = 0, 1 do -- two wedges back to back make the blade
		local half = turn(0, side * math.pi, 0) * at(0, 3.9, -0.11)
		piece(model, shaft, v3(0.1, 0.95, 0.22), half, STEEL, metal, "WedgePart")
	end
	return hold
end

-- Hair or a hood, bare hands under the sleeves, a belt and the hem of a tunic.
local function dress(model: Model, look: Config.Look)
	local torso, head = model:FindFirstChild("Torso"), model:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return
	end
	local cloth = Enum.Material.Fabric
	local v3, at = Vector3.new, CFrame.new
	piece(model, torso, v3(2.06, 0.3, 1.08), at(0, -0.72, 0), Theme.LEATHER, Enum.Material.Leather)
	piece(model, torso, v3(2.04, 0.45, 1.06), at(0, -1.08, 0), look.shirt, cloth)
	for _, name in { "Left Arm", "Right Arm" } do
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			piece(model, limb, v3(1.04, 0.42, 1.04), at(0, -0.81, 0), look.skin, Enum.Material.SmoothPlastic)
		end
	end
	local hair = look.hair
	local color, material = hair or look.shirt, if hair then Enum.Material.SmoothPlastic else cloth
	local crown =
		piece(model, head, v3(0.42, 1.36, 1.36), at(0, 0.5, 0.05) * CFrame.Angles(0, 0, math.pi / 2), color, material)
	if crown:IsA("Part") then
		crown.Shape = Enum.PartType.Cylinder -- as round as the head it sits on
	end
	local fall = if look.long or hair == nil then 1.3 else 0.75
	piece(model, head, v3(1.16, fall, 0.36), at(0, 0.55 - fall / 2, 0.5), color, material)
	for side = -1, 1, 2 do
		piece(model, head, v3(0.18, fall * 0.8, 0.75), at(side * 0.6, 0.55 - fall * 0.4, 0.2), color, material)
	end
	if hair == nil then
		piece(model, torso, v3(2.12, 0.4, 1.14), at(0, 0.84, 0), color, material) -- the hood's collar
	end
end

-- A new figure, not yet in the world; nil until the rig has arrived (or for good when the place has none).
function Figures.build(role: string, look: Config.Look, folk: Folk?): Figure?
	local model = if rig then rig:Clone() else nil
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	if not model or not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	model.Name = look.name
	humanoid.EvaluateStateMachine = false -- it only wears the colours
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local colors = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	colors.HeadColor3 = look.skin
	colors.TorsoColor3, colors.LeftArmColor3, colors.RightArmColor3 = look.shirt, look.shirt, look.shirt
	colors.LeftLegColor3, colors.RightLegColor3 = look.trousers, look.trousers
	if folk and folk.race == "beastfolk" then
		colors.LeftArmColor3, colors.RightArmColor3 = look.skin, look.skin -- bare arms
	end
	colors.Parent = model
	if role ~= "Guard" then
		dress(model, look)
	end
	local body: Kin.Body = if folk then Kin.body(folk.race, folk.i) else { scale = 1 }
	local spear = if role == "Guard" then arm(model) else nil
	if folk then
		local function add(
			on: BasePart,
			size: Vector3,
			offset: CFrame,
			color: Color3,
			material: Enum.Material,
			class: string?
		): BasePart
			local part = piece(model :: Model, on, size, offset, color, material, class)
			return part
		end
		Kin.dress(add, model, folk.race, folk.i, look.skin, look.hair or look.trousers, folk.accent)
		model:ScaleTo(body.scale)
	end
	return {
		model = model,
		root = root,
		height = humanoid.HipHeight + root.Size.Y / 2 + (if humanoid.RigType == Enum.HumanoidRigType.R6
			then 2 * body.scale
			else 0),
		spear = spear,
		hover = body.hover,
	}
end

-- A guard's spear: over the back on the move, in hand when standing.
function Figures.carrySpear(figure: Figure, moving: boolean)
	local spear = figure.spear
	local hold = if moving then ON_BACK else IN_HAND
	if spear and spear.C0 ~= hold then
		spear.C0 = hold
	end
end

function Figures.start()
	local found = ReplicatedStorage:WaitForChild("CivilianRig", 60)
	if found and found:IsA("Model") then
		rig = found
	end
end

return Figures
