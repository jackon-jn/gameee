--!strict
-- The visible piece on an arm or leg: a sleeve and two bands a little wider than the R6 limb. A worn-out piece loses
-- its bands.
local GearLook = require(game:GetService("ReplicatedStorage").Shared.GearLook)
local Limbs = require(game:GetService("ReplicatedStorage").Shared.Limbs)
local Rules = require(game:GetService("ReplicatedStorage").Shared.LimbGear)

local PART: { [string]: string } =
	{ LeftArm = "Left Arm", RightArm = "Right Arm", LeftLeg = "Left Leg", RightLeg = "Right Leg" }

local Look = {}

local function ring(model: Model, limb: BasePart, wide: number, tall: number, y: number, class: string, band: boolean)
	GearLook.block(model, limb, limb.Size * Vector3.new(wide, tall, wide), limb.Size.Y * y, class, band)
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
	local class = Rules.PIECES[worn.id].class
	local model = Instance.new("Model")
	model.Name = name
	ring(model, on, 1.12, 0.42, -0.16, class, false)
	if worn.left > 0 then
		ring(model, on, 1.18, 0.07, 0.02, class, true)
		ring(model, on, 1.18, 0.07, -0.34, class, true)
	end
	model.Parent = character
end

return Look
