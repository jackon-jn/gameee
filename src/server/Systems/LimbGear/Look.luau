--!strict
-- The visible piece on an arm or leg: a sleeve and two bands a little wider than the R6 limb, welded to it. Massless
-- and untouchable, so it never changes how the character moves or what hits it. A worn-out piece loses its bands.
local Limbs = require(game:GetService("ReplicatedStorage").Shared.Limbs)
local Rules = require(game:GetService("ReplicatedStorage").Shared.LimbGear)

type Style = { material: Enum.Material, color: Color3, band: Color3 }

local STYLE: { [Rules.Class]: Style } = {
	Leather = {
		material = Enum.Material.Leather,
		color = Color3.fromRGB(104, 68, 42),
		band = Color3.fromRGB(58, 38, 26),
	},
	Iron = { material = Enum.Material.Metal, color = Color3.fromRGB(112, 118, 126), band = Color3.fromRGB(62, 66, 74) },
	Stone = {
		material = Enum.Material.Slate,
		color = Color3.fromRGB(128, 122, 108),
		band = Color3.fromRGB(178, 142, 74),
	},
}
local PART: { [string]: string } =
	{ LeftArm = "Left Arm", RightArm = "Right Arm", LeftLeg = "Left Leg", RightLeg = "Right Leg" }

local Look = {}

local function ring(model: Model, limb: BasePart, wide: number, tall: number, y: number, style: Style, band: boolean)
	local part = Instance.new("Part")
	part.Size = limb.Size * Vector3.new(wide, tall, wide)
	part.Material = style.material
	part.Color = if band then style.band else style.color
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CastShadow = false
	part.CFrame = limb.CFrame * CFrame.new(0, limb.Size.Y * y, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = limb, part
	weld.Parent = part
	part.Parent = model
end

function Look.dress(character: Model?, limb: Limbs.Limb, worn: Rules.Worn?)
	local on = character and character:FindFirstChild(PART[limb])
	if not character or not on or not on:IsA("BasePart") then
		return
	end
	local name = Rules.attribute(limb)
	local old = character:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	if not worn then
		return
	end
	local style = STYLE[Rules.PIECES[worn.id].class]
	local model = Instance.new("Model")
	model.Name = name
	ring(model, on, 1.12, 0.42, -0.16, style, false)
	if worn.left > 0 then
		ring(model, on, 1.18, 0.07, 0.02, style, true)
		ring(model, on, 1.18, 0.07, -0.34, style, true)
	end
	model.Parent = character
end

return Look
