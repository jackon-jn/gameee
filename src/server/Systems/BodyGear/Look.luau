--!strict
-- The visible helm and cuirass on the R6 head and torso. A charm is too small to show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearLook = require(ReplicatedStorage.Shared.GearLook)
local Rules = require(ReplicatedStorage.Shared.BodyGear)

local HEAD = 1.34 -- studs: a little wider than the 1.25-stud R6 head mesh

local Look = {}

function Look.dress(character: Model?, slot: Rules.Slot, id: string?)
	local on = character and character:FindFirstChild(if slot == "Head" then "Head" else "Torso")
	if slot == "Accessory" or not character or not on or not on:IsA("BasePart") then
		return
	end
	local name = Rules.attribute(slot)
	local old = character:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	if not id then
		return
	end
	local class = Rules.PIECES[id].class
	local model = Instance.new("Model")
	model.Name = name
	if slot == "Head" then
		GearLook.block(model, on, Vector3.new(HEAD, 0.46, HEAD), 0.67, class, false)
		GearLook.block(model, on, Vector3.new(HEAD + 0.1, 0.14, HEAD + 0.1), 0.5, class, true) -- above the eyes
	else
		local size = on.Size
		GearLook.block(model, on, Vector3.new(size.X * 1.02, size.Y * 0.62, size.Z * 1.16), size.Y * 0.17, class, false)
		GearLook.block(model, on, Vector3.new(size.X * 1.04, 0.16, size.Z * 1.22), size.Y * 0.44, class, true)
		GearLook.block(model, on, Vector3.new(size.X * 1.04, 0.16, size.Z * 1.22), size.Y * -0.14, class, true)
	end
	model.Parent = character
end

return Look
