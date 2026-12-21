--!strict
-- Death: the body goes limp instead of falling apart, the player attribute "Deaths" counts up (this session only), and
-- the respawn waits for the death screen (client Death). Respawning itself stays Roblox's own (Players.RespawnTime), so
-- every system that listens to CharacterAdded keeps working.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local Ragdoll = require(script.Parent.Surf.Ragdoll)

local Death = {}

local function onCharacter(player: Player, char: Model)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum or not hum:IsA("Humanoid") then
		return
	end
	hum.BreakJointsOnDeath = false
	hum.RequiresNeck = false -- the ragdoll switches the neck joint off
	hum.Died:Once(function()
		player:SetAttribute("Deaths", (player:GetAttribute("Deaths") :: number? or 0) + 1)
		Ragdoll.knock(char)
	end)
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

function Death.start()
	Players.RespawnTime = BodyConfig.DEATH_SCREEN + BodyConfig.DEATH_FADE
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return Death
