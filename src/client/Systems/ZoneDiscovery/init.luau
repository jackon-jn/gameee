--!strict
-- Place cards (docs/MVP-SPEC.md, "Shots, cards and narrator lines"): the first time at a place its name on a card, then
-- the Chronicler's line for it; on a later entry only the name, small and short (ShotRules.card). The player keeps
-- control. A place is a zone, or a spot without one (WorldLayout.PLACES), which no server, map or reward knows of.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chronicle = require(ReplicatedStorage.Shared.Chronicle)
local Net = require(ReplicatedStorage.Shared.Net)
local ShotRules = require(ReplicatedStorage.Shared.ShotRules)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Banners = require(script.Parent.Banners)
local Chronicler = require(script.Parent.Chronicler)
local Minimap = require(script.Parent.Minimap)
local Sounds = require(script.Parent.Parent.Sounds)

local EVERY = 0.5
-- Seconds the player stands in a place before its card, and from the card to the line. A special zone (one with a
-- subtitle) is looked at first.
local SETTLE, SETTLE_SPECIAL = 0.5, 2
local LINE_AFTER, LINE_AFTER_SPECIAL = 1, 0.6

local player = Players.LocalPlayer
local news: { [string]: true } = {} -- zones the server says are new to this save, until their line was read
local met: { [string]: true } = {} -- spots without a zone (WorldLayout.PLACES) whose line was read this session
local shownAt: { [string]: number } = {}

local ZoneDiscovery = {}

-- False: this place showed its card a moment ago.
local function show(id: string, name: string, first: boolean): boolean
	local kind = ShotRules.card(first, shownAt[id] and os.clock() - shownAt[id])
	if not kind then
		return false
	end
	shownAt[id] = os.clock()
	local arrival = Chronicle.ARRIVALS[id]
	local quiet = kind == "quiet"
	Sounds.play("ShardTake", nil, if quiet then 0.35 else 0.7)
	Banners.card(arrival.title or name, if quiet then nil else arrival.sub, quiet)
	if not quiet then
		task.delay(
			if arrival.sub then LINE_AFTER_SPECIAL else LINE_AFTER,
			Chronicler.say,
			"arrive_" .. id,
			nil,
			function()
				news[id], met[id] = nil, true -- a line lost to a fight or the next place comes with this place's next card
			end
		)
	end
	return true
end

local function watch()
	local at: string? = nil -- where the player stands ...
	local since, last = 0, -math.huge
	local waiting = false -- ... and whether its card is still to come
	while true do
		task.wait(EVERY)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local place = if root and root:IsA("BasePart")
			then ShotRules.placeAt(WorldLayout.ZONES, WorldLayout.PLACES, root.Position)
			else nil
		local id: string? = place and place.id
		if id ~= at then
			at, since, waiting = id, os.clock(), id ~= nil
		end
		local filmed = player:GetAttribute("Cinematic") or not player:GetAttribute("IntroDone")
		if filmed and player:GetAttribute("FirstArrival") then
			waiting = false -- the arrival shot is the entrance to the place it stands in
		end
		if not (waiting and place and id) then
			continue
		end
		local zone = table.find(WorldLayout.ZONES, place) ~= nil
		local settle = if Chronicle.ARRIVALS[id].sub then SETTLE_SPECIAL else SETTLE
		if
			os.clock() - since >= settle
			and os.clock() - last >= ShotRules.CARD_GAP
			and (not zone or player:GetAttribute("Zone") == id) -- the server names no zone behind a seal
			and not filmed
			and Banners.cardFree()
			and not Chronicler.covered()
		then
			waiting = false
			if show(id, place.name, if zone then news[id] == true else not met[id]) then
				last = os.clock()
			end
		end
	end
end

function ZoneDiscovery.start()
	Banners.lane = Minimap.lineSpan
	Net.onClient("ZoneDiscovery.Entered", function(id: any, first: any)
		if type(id) == "string" and first == true then
			news[id] = true
		end
	end)
	watch()
end

return ZoneDiscovery
