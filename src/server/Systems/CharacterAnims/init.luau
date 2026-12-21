--!strict
-- Relays each player's head look direction (degrees) to the other clients as character attributes LookYaw and
-- LookPitch; Client.Systems.CharacterAnims turns the head. Display only: nothing in the game reads it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)
local Net = require(ReplicatedStorage.Shared.Net)

local function inRange(x: any, limit: number): boolean
	return type(x) == "number" and x == x and math.abs(x) <= limit
end

local CharacterAnims = {}

function CharacterAnims.start()
	Net.on("CharacterAnims.Look", {
		perSecond = 8,
		check = function(_, yaw, pitch)
			return inRange(yaw, AnimSets.HEAD.yaw) and inRange(pitch, AnimSets.HEAD.pitch)
		end,
	}, function(player: Player, yaw: number, pitch: number)
		local char = player.Character
		if char then
			char:SetAttribute("LookYaw", math.round(yaw))
			char:SetAttribute("LookPitch", math.round(pitch))
		end
	end)
end

return CharacterAnims
