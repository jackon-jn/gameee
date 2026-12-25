--!strict
-- Tells everyone what a player is holding up: the character attribute Holding is "WorldMap", "MemoryBook" or missing.
-- Looks only, no rules hang on it. A new character starts without it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local SHEETS = { WorldMap = true, MemoryBook = true, [""] = true } -- "" is hands empty

local HeldPaper = {}

function HeldPaper.start()
	Net.on("HeldPaper.Show", {
		perSecond = 5,
		check = function(_, sheet)
			return type(sheet) == "string" and SHEETS[sheet] == true
		end,
	}, function(player: Player, sheet: string)
		local character = player.Character
		if character then
			character:SetAttribute("Holding", if sheet == "" then nil else sheet)
		end
	end)
end

return HeldPaper
