--!strict
-- Custom world-map pins (right click / long press on the map). Saved per player, at most MAX, and mirrored to the
-- player attribute MapPins as "x,z,c;x,z,c" (whole studs, colour index) for the client maps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local PlayerData = require(script.Parent.PlayerData)

local MAX = 40
local COLORS = 6

PlayerData.register("MapPins", { List = {} })

local function listOf(player: Player): { any }?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	if type(data.MapPins) ~= "table" or type(data.MapPins.List) ~= "table" then
		data.MapPins = { List = {} }
	end
	return data.MapPins.List
end

local function publish(player: Player, list: { any })
	local parts = table.create(#list)
	for i, pin in list do
		parts[i] = `{pin.x},{pin.z},{pin.c}`
	end
	player:SetAttribute("MapPins", table.concat(parts, ";"))
end

local function coord(v: any): boolean
	return type(v) == "number" and v == v and math.abs(v) <= WorldLayout.HALF
end

local function whole(v: any, low: number, high: number): boolean
	return type(v) == "number" and v == v and v % 1 == 0 and v >= low and v <= high
end

local MapPins = {}

function MapPins.start()
	Net.on("MapPins.Add", {
		perSecond = 3,
		check = function(_, x, z, c)
			return coord(x) and coord(z) and whole(c, 1, COLORS)
		end,
	}, function(player: Player, x: number, z: number, c: number)
		local list = listOf(player)
		if not list or #list >= MAX then
			return
		end
		table.insert(list, { x = math.floor(x), z = math.floor(z), c = c })
		publish(player, list)
	end)
	Net.on("MapPins.Remove", {
		perSecond = 5,
		check = function(_, i)
			return whole(i, 1, MAX)
		end,
	}, function(player: Player, i: number)
		local list = listOf(player)
		if list and list[i] then
			table.remove(list, i)
			publish(player, list)
		end
	end)
	PlayerData.onLoaded(function(player: Player)
		local list = listOf(player)
		if list then
			publish(player, list)
		end
	end)
end

return MapPins
