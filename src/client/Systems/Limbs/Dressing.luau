--!strict
-- What is tied on a hurt limb, on every body: a splint while Splinted, a linen wrap for a while after a treatment.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GearLook = require(ReplicatedStorage.Shared.GearLook)
local Limbs = require(ReplicatedStorage.Shared.Limbs)

local NAME = "LimbDressing"

type Seen = { status: Limbs.Status, wrapUntil: number }
type Body = { character: Model, limbs: { [Limbs.Limb]: Seen } }

local seen: { [Player]: Body } = {}
Players.PlayerRemoving:Connect(function(player)
	seen[player] = nil
end)

local Dressing = {}

local function build(on: BasePart, look: string)
	local model = Instance.new("Model")
	model.Name = NAME
	model:SetAttribute("Look", look)
	local size = on.Size
	if look == "Splint" then
		-- One plank through the limb reads as two slats.
		GearLook.block(model, on, size * Vector3.new(1.25, 0.7, 0.4), 0, "Wood", false)
		for _, y in { -0.2, 0.2 } do
			GearLook.block(model, on, size * Vector3.new(1.3, 0.09, 1.3), y * size.Y, "Linen", true)
		end
	else
		GearLook.block(model, on, size * Vector3.new(1.22, 0.3, 1.22), 0, "Linen", false)
	end
	model.Parent = on -- not the character: the limb can stream out and back, and the dressing must go with it
end

function Dressing.step(player: Player, character: Model)
	if not seen[player] or seen[player].character ~= character then
		seen[player] = { character = character, limbs = {} }
	end
	local limbs = seen[player].limbs
	local now = os.clock()
	for partName, limb: Limbs.Limb in Limbs.PARTS do
		local status: Limbs.Status = Limbs.read(character, limb)
		local last = limbs[limb]
		if not last then
			last = { status = status, wrapUntil = 0 }
			limbs[limb] = last
		elseif status ~= last.status then
			local treated = status == "Normal" and (last.status == "Sprained" or last.status == "Broken")
			last.wrapUntil = if treated then now + Limbs.WRAP_TIME else 0
			last.status = status
		end

		local part = character:FindFirstChild(partName)
		if not part or not part:IsA("BasePart") then
			continue
		end
		local want: string? = if status == "Splinted" then "Splint" elseif now < last.wrapUntil then "Wrap" else nil
		local worn = part:FindFirstChild(NAME)
		local look = if worn then worn:GetAttribute("Look") else nil
		if look ~= want then
			if worn then
				worn:Destroy()
			end
			if want then
				build(part, want)
			end
		end
	end
end

return Dressing
