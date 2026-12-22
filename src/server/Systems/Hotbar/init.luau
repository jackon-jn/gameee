--!strict
-- Saves which item each hotbar slot holds (Shared.QuickSlots) and mirrors it to the player attribute "HotbarSlots",
-- joined with "|". It grants nothing: the client still equips its own tools and asks Consumables to use an item.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local QuickSlots = require(ReplicatedStorage.Shared.QuickSlots)
local PlayerData = require(script.Parent.PlayerData)

PlayerData.register("Hotbar", { slots = table.clone(QuickSlots.DEFAULT) })

local function put(player: Player, slots: { string })
	local data = PlayerData.get(player)
	if data then
		data.Hotbar = { slots = slots }
		player:SetAttribute("HotbarSlots", table.concat(slots, "|"))
	end
end

local function saved(player: Player): { string }
	local data = PlayerData.get(player)
	return QuickSlots.clean(data and type(data.Hotbar) == "table" and data.Hotbar.slots)
end

local Hotbar = {}

function Hotbar.start()
	Net.on("Hotbar.Set", {
		perSecond = 5,
		check = function(_, i, value)
			return QuickSlots.valid(i, value)
		end,
	}, function(player: Player, i: number, value: string)
		put(player, QuickSlots.assign(saved(player), i, value))
	end)
	PlayerData.onLoaded(function(player: Player)
		put(player, saved(player))
	end)
end

return Hotbar
