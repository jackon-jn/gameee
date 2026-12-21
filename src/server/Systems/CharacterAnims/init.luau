--!strict
-- Relays each player's head look direction (degrees) to the other clients as character attributes LookYaw and
-- LookPitch, crouch and crawl as attributes Crouching and Crawling, and the parkour move as attribute Parkour; Client.Systems.CharacterAnims
-- poses them. Display only: nothing in the game reads them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimSets = require(ReplicatedStorage.Shared.AnimSets)
local Net = require(ReplicatedStorage.Shared.Net)
local Parkour = require(ReplicatedStorage.Shared.Parkour)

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
	Net.on("CharacterAnims.Crouch", {
		perSecond = 4,
		check = function(_, on)
			return type(on) == "boolean"
		end,
	}, function(player: Player, on: boolean)
		local char = player.Character
		if char then
			char:SetAttribute("Crouching", on)
			if not on then
				char:SetAttribute("Crawling", false)
			end
		end
	end)
	Net.on("CharacterAnims.Crawl", {
		perSecond = 4,
		check = function(player, on)
			local char = player.Character
			-- Crawling starts from a crouch only.
			return type(on) == "boolean" and (not on or (char ~= nil and char:GetAttribute("Crouching") == true))
		end,
	}, function(player: Player, on: boolean)
		local char = player.Character
		if char then
			char:SetAttribute("Crawling", on)
		end
	end)
	Net.on("CharacterAnims.Parkour", {
		perSecond = 10,
		check = function(_, kind)
			return kind == "" or Parkour.isKind(kind)
		end,
	}, function(player: Player, kind: string)
		local char = player.Character
		if char then
			char:SetAttribute("Parkour", if kind == "" then nil else kind)
		end
	end)
end

return CharacterAnims
