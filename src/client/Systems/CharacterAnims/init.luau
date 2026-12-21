--!strict
-- Puts the player's animation set (Shared.AnimSets) into the default Animate script of each new character, so the
-- built-in walk/run/jump logic plays our clips. The set name comes from the player attribute AnimSet (none = Default).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)

local player = Players.LocalPlayer
local CharacterAnims = {}

local function apply(char: Model)
	local animate = char:WaitForChild("Animate", 10)
	if not animate then
		return
	end
	local setName = player:GetAttribute("AnimSet")
	for _, slot in animate:GetChildren() do
		local id = slot:IsA("StringValue")
			and AnimSets.idFor(if type(setName) == "string" then setName else nil, slot.Name)
		if id then
			for _, anim in slot:GetChildren() do
				-- Animate listens to each Animation's Changed signal and reloads the slot.
				if anim:IsA("Animation") then
					anim.AnimationId = `rbxassetid://{id}`
				end
			end
		end
	end
end

function CharacterAnims.start()
	player.CharacterAdded:Connect(apply)
	player:GetAttributeChangedSignal("AnimSet"):Connect(function()
		if player.Character then
			apply(player.Character)
		end
	end)
	if player.Character then
		apply(player.Character)
	end
end

return CharacterAnims
