--!strict
-- The starter lantern's switch: the player attribute "IsLightOn" is all the server keeps, and every client draws the
-- light from it. Off at each spawn and on death; not saved.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local function alive(player: Player): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function watch(player: Player)
	local function spawned(character: Model)
		player:SetAttribute("IsLightOn", false)
		local hum = character:WaitForChild("Humanoid", 10)
		if hum and hum:IsA("Humanoid") then
			hum.Died:Once(function()
				player:SetAttribute("IsLightOn", false)
			end)
		end
	end
	player.CharacterAdded:Connect(spawned)
	if player.Character then
		spawned(player.Character)
	end
end

local Lantern = {}

function Lantern.start()
	Net.on("Lantern.Set", {
		perSecond = 4,
		check = function(player, on)
			return type(on) == "boolean" and alive(player)
		end,
	}, function(player: Player, on: boolean)
		player:SetAttribute("IsLightOn", on)
	end)
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		task.spawn(watch, player)
	end
end

return Lantern
