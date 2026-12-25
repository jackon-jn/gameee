--!strict
-- The book of this server (docs/MVP-SPEC.md, "One book per server"). Other systems tell it what happened with
-- Chronicle.note; it decides who reads a line about it, in which tone and how often. The last pages say where the story
-- points (Chronicle.omens). Nothing is saved, and no client can write in it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.Chronicle)
local Words = require(ReplicatedStorage.Shared.ChronicleWords)
local Exploration = require(script.Parent.Exploration)

local NO_FIRST_VISIT = { Hub = true, DawnMeadow = true, Wilds = true } -- where everybody starts, and the open country

export type Data = Rules.Data

local Chronicle = {}

type Reader = { heardAt: number, used: { [string]: number } } -- the last line, and when they had each of the texts

local readers: { [Player]: Reader } = {}
local pages: { Rules.Page } = {} -- oldest first
local untilAgain: { [string]: number } = {} -- Rules.key -> when the same event may be written again
local warned: { [string]: boolean } = {}
local lastPageAt = os.clock()

Net.declare("Chronicle.Line")

local function readerOf(player: Player): Reader
	local reader = readers[player]
	if not reader then
		reader = { heardAt = -math.huge, used = {} }
		if player.Parent == Players then
			readers[player] = reader
		end
	end
	return reader
end

local function flatPosition(player: Player): Vector2?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then Vector2.new(root.Position.X, root.Position.Z) else nil
end

-- Where it happened: the note's own spot, else the player it is about, else the middle of the place it names.
local function spotOf(data: Rules.Data): Vector2?
	if type(data.x) == "number" and type(data.z) == "number" then
		return Vector2.new(data.x, data.z)
	end
	local doer = if type(data.who) == "number" then Players:GetPlayerByUserId(data.who) else nil
	local place = if type(data.place) == "string" then Rules.place(data.place) else nil
	return (doer and flatPosition(doer)) or (place and place.at)
end

local function nameOf(userId: number): string?
	local player = Players:GetPlayerByUserId(userId)
	return if player then player.DisplayName else nil
end

local function tell(kind: string, data: Rules.Data, now: number)
	local rule = Rules.KINDS[kind]
	local spot = spotOf(data)
	for _, player in Players:GetPlayers() do
		local reader = readerOf(player)
		local about = Rules.isAbout(data, player.UserId)
		local at = flatPosition(player)
		local distance = if at and spot then (at - spot).Magnitude else nil
		if Rules.hears(rule, about, distance, now - reader.heardAt) then
			local tone: Rules.Tone = Rules.tone(player:GetAttribute("Reputation"), player:GetAttribute("Bounty"))
			local values = Words.values(data, player.UserId, nameOf)
			local line = Words.compose(kind, about, tone, values, reader.used, now, math.random())
			if line then
				reader.heardAt = now
				Net.fire("Chronicle.Line", player, "told", line)
			end
		end
	end
end

-- Another system sent this player a line of its own, so the book leaves them the same silence after it.
function Chronicle.heard(player: Player)
	readerOf(player).heardAt = os.clock()
end

-- The only way into the book: Rules.KINDS lists the kinds and what each must carry. It never yields and never errors; a
-- note it cannot read is dropped with one warning.
function Chronicle.note(kind: string, data: Rules.Data)
	local problem = Rules.problem(kind, data)
	if problem then
		if not warned[problem] then
			warned[problem] = true
			warn(`[Chronicle] note dropped: {problem}`)
		end
		return
	end
	local now = os.clock()
	for key, at in untilAgain do
		if at <= now then
			untilAgain[key] = nil
		end
	end
	local key = Rules.key(kind, data)
	if untilAgain[key] then
		return
	end
	untilAgain[key] = now + Rules.KINDS[kind].again
	Exploration.wrote(kind, data) -- after the check for a repeat, so one deed is paid once
	if Rules.KINDS[kind].range ~= 0 then -- a line for the doer alone is no page: it would push the server's own out
		lastPageAt = now
		-- Only what points at a place, or ends such a page, is kept: arrests and other small news can't push an omen out.
		local keep = Rules.KINDS[kind].omen ~= nil or kind == "bossFell"
		if keep then
			table.insert(pages, { kind = kind, data = table.clone(data), at = now })
			if #pages > Rules.PAGES then
				table.remove(pages, 1)
			end
		end
	end
	tell(kind, data, now)
end

-- { [place id]: weight }: the places the last pages point at, empty on a new server.
function Chronicle.omens(): { [string]: number }
	return Rules.omens(pages, os.clock())
end

local function watchZone(player: Player)
	player:GetAttributeChangedSignal("Zone"):Connect(function()
		local id = player:GetAttribute("Zone")
		if type(id) == "string" and id ~= "" and not NO_FIRST_VISIT[id] then
			-- Deferred: a place that is new to them too gets MemoryBook's own line in this same moment, and that one comes first.
			task.defer(Chronicle.note, "firstVisit", { who = player.UserId, place = id } :: Rules.Data)
		end
	end)
end

-- The place the pages point at most.
local function strongestOmen(): string?
	local place: string?, most = nil, 0
	for id, weight in Chronicle.omens() do
		if weight > most then
			place, most = id, weight
		end
	end
	return place
end

function Chronicle.start()
	Players.PlayerAdded:Connect(watchZone)
	for _, player in Players:GetPlayers() do
		watchZone(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		readers[player] = nil
	end)
	-- WorldClock publishes the weather. The eclipse comes as a note: an admin's own switch must not write a page.
	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		if workspace:GetAttribute("Weather") == "Storm" then
			Chronicle.note("stormBreaks", {})
		end
	end)

	while true do
		task.wait(math.max(1, lastPageAt + Rules.QUIET_AFTER - os.clock()))
		if os.clock() - lastPageAt >= Rules.QUIET_AFTER then
			local place = strongestOmen()
			Chronicle.note("quiet", if place then { place = place } :: Rules.Data else {})
		end
	end
end

return Chronicle
