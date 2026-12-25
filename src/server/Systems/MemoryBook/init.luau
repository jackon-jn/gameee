--!strict
-- The Memory Book: records milestones into the saved key "MemoryBook" {entries = {{id, at, note}}}. It watches the
-- attributes and world objects other systems already publish (zones, waystones, bloodline, story step, island pieces,
-- bosses, UnwrittenError anomalies), so no other system calls into it. The client may only ask to read the book.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Book = require(ReplicatedStorage.Shared.MemoryBook)
local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Bosses = require(ReplicatedStorage.Shared.Bosses)
local Net = require(ReplicatedStorage.Shared.Net)
local FishData = require(ReplicatedStorage.Shared.FishData)
local StoryRules = require(ReplicatedStorage.Shared.StoryQuest)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Chronicle = require(script.Parent.Chronicle)
local Exploration = require(script.Parent.Exploration)
local Frontier = require(script.Parent.Frontier)
local PlayerData = require(script.Parent.PlayerData)

local ERROR_TAG = "UnwrittenError"
local ERROR_TICK = 1 -- seconds between two proximity checks

local MemoryBookSystem = {}

local watching: { [Player]: { RBXScriptConnection } } = {} -- each loaded player's attribute connections

PlayerData.register("MemoryBook", { entries = {} })
Net.declare("MemoryBook.Data")
Net.declare("MemoryBook.Added")
Net.declare("Chronicle.Line")

-- The Chronicler's line for a new entry id: line id and its argument.
local function lineFor(id: string, note: string): (string?, string?)
	local kind = string.match(id, "^(%a+):")
	if id == "zone:Hub" then
		return "firstSteps", nil
	elseif id == "way:Meadowgate" then
		return "meadowgate", nil -- the first stone names the three roads it reveals
	elseif kind == "zone" or kind == "way" or kind == "seal" then
		return kind, note
	elseif kind == "boss" then
		return "golemFell", nil
	elseif kind == "mini" then
		return "wardenFell", note
	elseif kind == "delve" then
		return "delve", note
	end
	return nil, nil
end

-- ReaderRank = 1 + the chapters the player has completed (published for other systems and the client).
local function setRank(player: Player, entries: { { id: string } })
	local done = 0
	for i, count in Chapters.tally(entries) do
		if count >= Chapters.LIST[i].need then
			done += 1
		end
	end
	player:SetAttribute("ReaderRank", 1 + done)
end

local function say(player: Player, lineId: string, arg: string?)
	Net.fire("Chronicle.Line", player, lineId, arg)
	Chronicle.heard(player)
end

-- Fishing records only first catches of the rarest fish, so each of them is news for the server's book.
local function noteFish(player: Player, entryId: string)
	local fish = FishData.BY_ID[string.match(entryId, "^fish:(.+)$") or ""]
	if fish then
		local zone = player:GetAttribute("Zone")
		local note: Chronicle.Data = { who = player.UserId, fish = fish.name }
		if type(zone) == "string" and zone ~= "" then
			note.place = zone
		end
		Chronicle.note("rareFish", note)
	end
end

local function record(player: Player, id: string, note: string)
	local data = PlayerData.get(player)
	if not data or player.Parent ~= Players then
		return
	end
	local entries = data.MemoryBook.entries
	local before = Chapters.tally(entries)
	local entry = Book.add(entries, id, os.time(), note)
	if entry then
		Net.fire("MemoryBook.Added", player, entry.id, entry.at, entry.note)
		Exploration.grant(player, entry.id)
		local lineId, arg = lineFor(entry.id, entry.note)
		if lineId then
			say(player, lineId, arg)
		end
		noteFish(player, entry.id)
		setRank(player, entries)
		local after = Chapters.tally(entries)
		for i, chapter in Chapters.LIST do
			if after[i] >= chapter.need and before[i] < chapter.need then
				say(player, "chapter", chapter.title)
				Chronicle.note("chapterDone", { who = player.UserId, title = chapter.title })
			end
		end
	end
end
-- Other systems record their own moments (the island shop records the first sale; Frontier records seals).
MemoryBookSystem.record = record
MemoryBookSystem.note = record

local function zoneName(id: string): string
	for _, zone in WorldLayout.ZONES do
		if zone.id == id then
			return zone.name
		end
	end
	return id
end

-- Runs read() now and whenever the player's attribute changes, until they leave.
local function watch(player: Player, attribute: string, read: () -> ())
	table.insert(watching[player], player:GetAttributeChangedSignal(attribute):Connect(read))
	read()
end

-- Calls fn(id) for every id of a comma-list attribute; repeats are dropped by Book.add.
local function watchList(player: Player, attribute: string, fn: (string) -> ())
	watch(player, attribute, function()
		for id in ZoneRules.decode(player:GetAttribute(attribute)) do
			fn(id)
		end
	end)
end

local function bossFell(model: Model)
	local bossId = model:GetAttribute("BossId")
	if type(bossId) ~= "string" then
		return
	end
	local mini = CollectionService:HasTag(model, "MiniBoss")
	local at = model:GetPivot().Position
	local spec = if mini then Bosses.MINI[bossId] else Bosses.GOLEM
	local note = if spec then spec.name else bossId
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and (root.Position - at).Magnitude <= Book.CREDIT_RANGE
			and Frontier.allows(player, root.Position)
		then
			record(player, (if mini then "mini:" else "boss:") .. bossId, note)
		end
	end
end

local function trackEnemy(inst: Instance)
	if not inst:IsA("Model") or type(inst:GetAttribute("BossId")) ~= "string" then
		return
	end
	local humanoid = inst:FindFirstChildOfClass("Humanoid") or inst:WaitForChild("Humanoid", 5)
	if humanoid and humanoid:IsA("Humanoid") then
		-- Not Died: boss bodies are anchored, so their Humanoid never enters the Dead state (the boss systems poll Health).
		local fell = false
		humanoid.HealthChanged:Connect(function(health)
			if health <= 0 and not fell then
				fell = true
				bossFell(inst)
			end
		end)
	end
end

local function errorLoop()
	while true do
		task.wait(ERROR_TICK)
		local anomalies = CollectionService:GetTagged(ERROR_TAG)
		if #anomalies > 0 then
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") and Frontier.allows(player, root.Position) then
					for _, thing in anomalies do
						local pos = if thing:IsA("BasePart")
							then thing.Position
							elseif thing:IsA("Model") then thing:GetPivot().Position
							else nil
						-- The tag sits on each anomaly's "Slab" part; the site's id is its AnomalyId.
						local id = thing:GetAttribute("AnomalyId")
						if type(id) == "string" and pos and (pos - root.Position).Magnitude <= Book.ERROR_RANGE then
							record(player, "error:" .. id, (id:gsub("(%l)(%u)", "%1 %2")))
						end
					end
				end
			end
		end
	end
end

function MemoryBookSystem.start()
	Frontier.onBlocked = function(player, regionId, regionName)
		record(player, "seal:" .. regionId, regionName)
	end
	PlayerData.onLoaded(function(player)
		watching[player] = {}
		local data = PlayerData.get(player)
		if data then
			setRank(player, data.MemoryBook.entries)
		end
		watchList(player, "ZonesDiscovered", function(id)
			record(player, "zone:" .. id, zoneName(id))
		end)
		watchList(player, "WaystonesUnlocked", function(id)
			for _, stone in WorldLayout.WAYSTONES do
				if stone.id == id and id ~= "Hub" then -- the hub stone is awake from the start
					record(player, "way:" .. id, stone.label)
				end
			end
		end)
		local function readBlood()
			local id = player:GetAttribute("Bloodline")
			if type(id) == "string" and id ~= "" then
				record(player, "blood:" .. id, id)
			end
		end
		watch(player, "Bloodline", readBlood)
		local function readStory()
			local step = player:GetAttribute("StoryStep")
			if type(step) == "number" then
				for n = 1, math.min(step - 1, #StoryRules.STEPS) do
					record(player, "story:" .. StoryRules.STEPS[n].id, StoryRules.STEPS[n].title)
				end
			end
		end
		watch(player, "StoryStep", readStory)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local conns = watching[player]
		watching[player] = nil
		if conns then
			for _, conn in conns do
				conn:Disconnect()
			end
		end
	end)

	-- Island pieces live in workspace.PlayerIslands.<UserId>.Pieces; the first one an owner has placed is recorded.
	task.spawn(function()
		local folder = workspace:WaitForChild("PlayerIslands")
		folder.DescendantAdded:Connect(function(inst)
			if inst:IsA("Model") and inst:GetAttribute("IslandPiece") == true then
				local owner = inst:GetAttribute("Owner")
				local player = if type(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
				if player then
					record(player, "island:first", "You laid the first stone of your island.")
				end
			end
		end)
	end)

	for _, inst in CollectionService:GetTagged("Enemy") do
		task.spawn(trackEnemy, inst)
	end
	CollectionService:GetInstanceAddedSignal("Enemy"):Connect(function(inst)
		task.spawn(trackEnemy, inst)
	end)
	task.spawn(errorLoop)

	Net.on("MemoryBook.Open", {
		check = function()
			return true
		end,
		perSecond = 2,
	}, function(player)
		local data = PlayerData.get(player)
		if not data then
			return
		end
		local rows = {}
		for _, entry in data.MemoryBook.entries do
			table.insert(rows, { entry.id, entry.at, entry.note })
		end
		Net.fire("MemoryBook.Data", player, rows)
	end)
end

return MemoryBookSystem
