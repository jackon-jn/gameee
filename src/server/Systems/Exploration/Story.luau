--!strict
-- Exploration/Story (server): the story ranking (docs/MVP-SPEC.md, "The story ranking"). Points come only from notes in
-- the server's book. Today's list lives in this server's memory, the total in the save (`Exploration.story`) and in an
-- ordered store for all servers. The lists are published as attributes, so there is no remote.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserService = game:GetService("UserService")

local Chronicle = require(ReplicatedStorage.Shared.Chronicle)
local Rank = require(ReplicatedStorage.Shared.ChronicleRank)
local Admins = require(script.Parent.Parent.Parent.Admins)
local PlayerData = require(script.Parent.Parent.PlayerData)

local TODAY = "StoryToday" -- on workspace: this server's list; on a player: their own points
local ALL_TIME = "StoryAllTime" -- on workspace; nil until the first good read: "not available"
local TOTAL = "StoryTotal" -- on a player

local Story = {}

local day = Rank.day(os.time())
local today: Rank.Points = {}
local names: { [number]: string } = {}
local written: { [number]: number } = {} -- the total the store is known to have
local triedAt: { [number]: number } = {} -- by UserId, so a rejoin does not write sooner
local shown: { [number]: string } = {} -- display names for the list of all servers
local allTime: { Rank.Row }? = nil

local function save(player: Player): any?
	local data = PlayerData.get(player)
	return if data then data.Exploration else nil
end

-- What an admin command brings stays out of the ranking, so an admin has no points to show.
local function show(player: Player)
	local mine = save(player)
	if mine and not Admins.has(player) then
		player:SetAttribute(TODAY, today[player.UserId] or 0)
		player:SetAttribute(TOTAL, mine.story)
	end
end

local function publish()
	workspace:SetAttribute(TODAY, HttpService:JSONEncode(Rank.top(today, names)))
end

-- Starts a new list at 0:00 UTC.
local function turnDay()
	local now = Rank.day(os.time())
	if now == day then
		return
	end
	day = now
	table.clear(today)
	table.clear(names)
	for _, player in Players:GetPlayers() do
		show(player)
	end
	publish()
end

-- The book wrote this note. Never yields.
function Story.add(kind: string, data: Chronicle.Data)
	turnDay()
	local changed = false
	for userId, n in Rank.points(kind, data) do
		local player = Players:GetPlayerByUserId(userId)
		local mine = if player then save(player) else nil
		if player and mine and not Admins.has(player) then
			today[userId] = (today[userId] or 0) + n
			names[userId] = player.DisplayName
			if not Rank.HERE_ONLY[kind] then
				mine.story = math.min(Rank.total(mine.story) + n, Rank.MAX)
			end
			show(player)
			changed = true
		end
	end
	if changed then
		publish()
	end
end

-- Called once the player's save is there.
function Story.loaded(player: Player, mine: any)
	mine.story = Rank.total(mine.story)
	show(player)
end

-- Writes the player's total if it grew and their last write is long enough ago. A total that stays behind when they leave
-- is in their save and goes out on their next visit. Yields.
function Story.write(store: OrderedDataStore, player: Player)
	local mine, id, now = save(player), player.UserId, os.clock()
	if not mine or mine.story == 0 or written[id] == mine.story or Admins.has(player) then
		return
	end
	if triedAt[id] and now - triedAt[id] < Rank.WRITE_EVERY then
		return
	end
	triedAt[id] = now
	local total: number = mine.story
	local ok = pcall(store.UpdateAsync, store, tostring(id), function(old: any): any
		return if type(old) == "number" and old >= total then nil else total
	end)
	if ok then
		written[id] = total
	end
end

-- Finds the display names it does not know yet. Yields.
local function learnNames(ids: { number })
	local unknown: { number } = {}
	for _, id in ids do
		local player = Players:GetPlayerByUserId(id)
		if player then
			shown[id] = player.DisplayName
		elseif not shown[id] then
			table.insert(unknown, id)
		end
	end
	if #unknown == 0 then
		return
	end
	local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, unknown)
	if ok then
		for _, info in infos do
			shown[info.Id] = info.DisplayName
		end
	end
end

-- Reads the list of all servers; a failed read keeps the last good one. Yields.
function Story.refresh(store: OrderedDataStore)
	local ok, page = pcall(function()
		return store:GetSortedAsync(false, Rank.ROWS):GetCurrentPage()
	end)
	if not ok then
		return
	end
	local ids: { number } = {}
	local points: Rank.Points = {}
	for _, item in page do
		local id = tonumber(item.key)
		if id then
			table.insert(ids, id)
			points[id] = item.value
		end
	end
	learnNames(ids)
	local rows = Rank.top(points, shown)
	allTime = rows
	workspace:SetAttribute(ALL_TIME, HttpService:JSONEncode(rows))
end

function Story.today(): { Rank.Row }
	return Rank.top(today, names)
end

function Story.allTime(): { Rank.Row }?
	return allTime
end

Story.turnDay = turnDay
publish()

return Story
