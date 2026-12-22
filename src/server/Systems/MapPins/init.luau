--!strict
-- Custom world-map pins (right click / long press on the map). Saved per player, at most MAX, and mirrored to the
-- player attribute MapPins (text form: MapPinData) for the client maps. A pin has a colour, an icon and a short note;
-- the note is only ever shown to its author, and still goes through Roblox's text filter.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local MapPinData = require(ReplicatedStorage.Shared.MapPinData)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local PlayerData = require(script.Parent.PlayerData)

local MAX = 40
local COLORS = 6
local MAX_NOTE_BYTES = MapPinData.MAX_NOTE * 4 -- UTF-8 uses up to 4 bytes a character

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
	player:SetAttribute("MapPins", MapPinData.encode(list))
end

-- The note as the filter lets its author see it, or nil when the filter could not be reached. Yields.
local function filtered(player: Player, note: string): string?
	local ok, text = pcall(function()
		return TextService:FilterStringAsync(note, player.UserId):GetNonChatStringForUserAsync(player.UserId)
	end)
	return if ok then MapPinData.cleanNote(text) else nil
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
	Net.on("MapPins.Edit", {
		perSecond = 3,
		check = function(_, i, c, icon, note)
			return whole(i, 1, MAX)
				and whole(c, 1, COLORS)
				and whole(icon, 1, #MapPinData.ICONS)
				and type(note) == "string"
				and #note <= MAX_NOTE_BYTES
		end,
	}, function(player: Player, i: number, c: number, icon: number, note: string)
		local list = listOf(player)
		local pin = list and list[i]
		if not list or not pin then
			return
		end
		pin.c = c
		pin.i = icon
		local wanted = MapPinData.cleanNote(note)
		if wanted ~= (pin.n or "") then
			local text = if wanted == "" then "" else filtered(player, wanted)
			if not player.Parent or listOf(player) ~= list or not table.find(list, pin) then
				return
			end
			if text then -- otherwise the old note stays
				pin.n = if text ~= "" then text else nil
			end
		end
		publish(player, list) -- once, after the filter: the client's card follows this text
	end)
	PlayerData.onLoaded(function(player: Player)
		local list = listOf(player)
		if list then
			publish(player, list)
		end
	end)
end

return MapPins
