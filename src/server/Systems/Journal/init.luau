--!strict
-- The quest journal's server half (docs/MVP-SPEC.md "Quest journal"): daily, weekly and side quests, stats and
-- collections under the saved key "Journal". Other systems report events through Journal.count; the 1 s loop adds
-- playtime, walked metres and creatures met. The client only asks (open, claim, track, take, hand in). The hunt (Hunt)
-- is one more side row with its own record, `hunt`, and is taken and paid only at the board.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local ChronicleHunt = require(ReplicatedStorage.Shared.ChronicleHunt)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Eco = require(ReplicatedStorage.Shared.Ecosystem)
local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local HerbData = require(ReplicatedStorage.Shared.HerbData)
local Items = require(ReplicatedStorage.Shared.Items)
local Rules = require(ReplicatedStorage.Shared.Journal)
local Net = require(ReplicatedStorage.Shared.Net)
local Readables = require(ReplicatedStorage.Shared.Readables)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local Reputation = require(script.Parent.Reputation)
local Hunt = require(script.Hunt)

type Data = { [string]: any }

local SEND_GAP = 0.5 -- seconds between two snapshots to one player
local MIN_STEP, MAX_STEP = 1, 40 -- studs one second of walking may add; a bigger jump is a teleport or a lift
local MEET_EVERY = 2 -- seconds between creature checks
local SPECIES_ORDER = { "Stag", "Wolf", "Warhorse", "Knight", "Drake" }
local STAT_OF =
	{ forge = "forged", travel = "travels", golem = "golems", walk = "walked", mend = "mended" } :: { [string]: string }

PlayerData.register("Journal", {
	day = -1,
	daily = {},
	week = -1,
	weekly = {},
	side = {},
	tracked = "main",
	met = {},
	stats = {},
	hunt = {},
})
for _, name in { "Data", "Board", "Done" } do
	Net.declare(`Journal.{name}`)
end

local function indexOf(list: { any }): { [string]: any }
	local map: { [string]: any } = {}
	for _, q in list do
		map[q.id] = q
	end
	return map
end
local DAILY_BY = indexOf(Rules.DAILY)
local WEEKLY_BY = indexOf(Rules.WEEKLY)
local SIDE_BY = indexOf(Rules.SIDE)

local Journal = {}

local lastSent: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local pending: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local lastPos: { [Player]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any

local WALK_GAP = 5 -- seconds between snapshots that only carry walking progress

local function rootOf(player: Player): BasePart?
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- The saved table, with every field present and the right type.
local function journalOf(data: Data): Data
	if type(data.Journal) ~= "table" then
		data.Journal = {}
	end
	local j = data.Journal
	for key, default in { day = -1, week = -1, tracked = "main" } do
		if type(j[key]) ~= type(default) then
			j[key] = default
		end
	end
	for _, key in { "daily", "weekly", "side", "met", "stats" } do
		if type(j[key]) ~= "table" then
			j[key] = {}
		end
	end
	for _, key in { "day", "week", "side", "ever" } do
		if type(j.met[key]) ~= "table" then
			j.met[key] = {}
		end
	end
	for _, key in { "walked", "forged", "travels", "golems", "playtime", "questGold", "mended" } do
		if type(j.stats[key]) ~= "number" then
			j.stats[key] = 0
		end
	end
	for id in j.side do
		if not SIDE_BY[id] then
			j.side[id] = nil
		end
	end
	j.hunt = ChronicleHunt.repair(j.hunt, os.time())
	return j
end

local function picked(pool: { Rules.Quest }, count: number, userId: number, key: number): { Data }
	local list = {}
	for _, q in Rules.pick(pool, count, userId, key) do
		table.insert(list, { id = q.id, n = 0, claimed = false })
	end
	return list
end

local function listValid(list: any, by: { [string]: any }, count: number): boolean
	if type(list) ~= "table" or #list ~= count then
		return false
	end
	for _, entry in list do
		if type(entry) ~= "table" or not by[entry.id] or type(entry.n) ~= "number" then
			return false
		end
	end
	return true
end

-- Picks again for any period whose key differs from the saved one (unclaimed rewards of the old one are lost).
local function refresh(player: Player, j: Data)
	local now = os.time()
	local day, week = Rules.dayKey(now), Rules.weekKey(now)
	if j.day ~= day or not listValid(j.daily, DAILY_BY, Rules.DAILY_COUNT) then
		j.day, j.daily, j.met.day = day, picked(Rules.DAILY, Rules.DAILY_COUNT, player.UserId, day), {}
	end
	if j.week ~= week or not listValid(j.weekly, WEEKLY_BY, Rules.WEEKLY_COUNT) then
		j.week, j.weekly, j.met.week = week, picked(Rules.WEEKLY, Rules.WEEKLY_COUNT, player.UserId, week), {}
	end
end

local function loaded(player: Player): Data?
	local data = PlayerData.get(player)
	if not data then
		return nil
	end
	local j = journalOf(data)
	refresh(player, j)
	return j
end

-- The quest a tracked key names: title, n, goal; nil when it is gone or finished.
local function resolve(j: Data, key: string): (string?, number, number)
	local kind, rest = string.match(key, "^(%a+):(.+)$")
	if kind == "daily" or kind == "weekly" then
		local i = tonumber(rest)
		local entry = if i then j[kind][i] else nil
		local def = if entry then (if kind == "daily" then DAILY_BY else WEEKLY_BY)[entry.id] else nil
		if def and not entry.claimed then
			return def.title, entry.n, def.goal
		end
	elseif kind == "side" and rest == ChronicleHunt.ID then
		if j.hunt.site then
			return ChronicleHunt.TITLE, j.hunt.n, ChronicleHunt.GOAL
		end
	elseif kind == "side" then
		local entry, def = j.side[rest :: string], SIDE_BY[rest :: string]
		if def and entry and entry.state == "active" then
			return def.title, entry.n, def.goal
		end
	end
	return nil, 0, 0
end

local function publish(player: Player, j: Data)
	local title, n, goal = resolve(j, j.tracked)
	if not title then
		j.tracked = "main"
	end
	player:SetAttribute("TrackedQuest", title or "")
	player:SetAttribute("TrackedProgress", if title then `{math.floor(n)}/{goal}` else "")
end

local function boardNear(player: Player): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	for _, inst in CollectionService:GetTagged("Readable") do
		if inst:GetAttribute("Page") == "QuestBoard" then
			local at: Vector3? = if inst:IsA("BasePart")
				then inst.Position
				elseif inst:IsA("Model") then inst:GetPivot().Position
				else nil
			if at and (at - root.Position).Magnitude <= Rules.BOARD_RANGE then
				return true
			end
		end
	end
	return false
end

local function questRows(j: Data, kind: "daily" | "weekly"): { Data }
	local rows = {}
	local by, gold =
		if kind == "daily" then DAILY_BY else WEEKLY_BY, if kind == "daily" then Rules.DAILY_GOLD else Rules.WEEKLY_GOLD
	for i, entry in j[kind] do
		local def = by[entry.id]
		table.insert(rows, {
			key = `{kind}:{i}`,
			id = def.id,
			title = def.title,
			kind = def.kind,
			goal = def.goal,
			n = math.floor(entry.n),
			claimed = entry.claimed == true,
			gold = gold,
		})
	end
	return rows
end

type Entry = { name: string, got: boolean, tip: string? }

local function collection(id: string, name: string, items: { Entry }): Data
	local have = 0
	for _, item in items do
		if item.got then
			have += 1
		end
	end
	return { id = id, name = name, have = have, total = #items, items = items }
end

-- Read-only: built from what other systems saved, never written back.
local function collections(data: Data, j: Data): { Data }
	local entries: { [string]: boolean } = {}
	if type(data.MemoryBook) == "table" and type(data.MemoryBook.entries) == "table" then
		for _, entry in data.MemoryBook.entries do
			if type(entry) == "table" and type(entry.id) == "string" then
				entries[entry.id] = true
			end
		end
	end
	local lorePages = {}
	for id, page in Readables.PAGES do
		if page.lore then
			table.insert(lorePages, id)
		end
	end
	table.sort(lorePages)
	local lore = {}
	for _, id in lorePages do
		table.insert(lore, { name = Readables.PAGES[id].title, got = entries[`lore:{id}`] == true })
	end
	local found: { [string]: boolean } = {}
	if type(data.ZoneDiscovery) == "table" and type(data.ZoneDiscovery.found) == "table" then
		for _, id in data.ZoneDiscovery.found do
			found[id] = true
		end
	end
	local places = {}
	for _, zone in WorldLayout.ZONES do
		table.insert(places, { name = zone.name, got = found[zone.id] == true })
	end
	local unlocked = if type(data.Waystones) == "table" and type(data.Waystones.Unlocked) == "table"
		then data.Waystones.Unlocked
		else {}
	local stones = {}
	for _, stone in WorldLayout.WAYSTONES do
		table.insert(stones, { name = stone.label, got = unlocked[stone.id] == true })
	end
	local foes = { { name = Bosses.GOLEM.name, got = entries["boss:StoneGolem"] == true } }
	local minis = {}
	for id in Bosses.MINI do
		table.insert(minis, id)
	end
	table.sort(minis)
	for _, id in minis do
		table.insert(foes, { name = Bosses.MINI[id].name, got = entries[`mini:{id}`] == true })
	end
	local creatures = {}
	for _, id in SPECIES_ORDER do
		table.insert(creatures, { name = id, got = j.met.ever[id] == true })
	end
	-- What is not yet found keeps its name on the server; ore and wood still say where to look.
	local finds = if type(data.Gathering) == "table" and type(data.Gathering.Found) == "table"
		then data.Gathering.Found
		else {}
	local goods: { Entry } = {}
	for _, find in GatheringConfig.FINDS do
		local got = finds[find.item] == true
		table.insert(goods, { name = if got then Items[find.item].name else "?", got = got, tip = find.tip })
	end
	local known = if type(data.Herbs) == "table" and type(data.Herbs.Known) == "table" then data.Herbs.Known else {}
	local herbs: { Entry } = {}
	for _, id in HerbData.ORDER do
		local got = known[id] == true
		table.insert(herbs, {
			name = if got then Items[id].name else "?",
			got = got,
			tip = if got then HerbData.SPECIES[id].tip else nil,
		})
	end
	return {
		collection("lore", "Lore", lore),
		collection("places", "Places", places),
		collection("waystones", "Waystones", stones),
		collection("foes", "Foes", foes),
		collection("creatures", "Creatures", creatures),
		collection("gathering", "Ores and wood", goods),
		collection("herbs", "Herbs and poisons", herbs),
	}
end

local function send(player: Player)
	local data = PlayerData.get(player)
	local j = loaded(player)
	if not data or not j then
		return
	end
	lastSent[player] = os.clock()
	publish(player, j)
	local atBoard = boardNear(player)
	local side = {}
	for _, def in Rules.SIDE do
		local entry = j.side[def.id]
		table.insert(side, {
			key = `side:{def.id}`,
			id = def.id,
			title = def.title,
			giver = def.giver,
			text = def.text,
			kind = def.kind,
			goal = def.goal,
			n = if entry then math.floor(entry.n) else 0,
			state = if entry then entry.state else "open",
			gold = def.gold,
		})
	end
	for _, row in Hunt.rows(player, j.hunt, atBoard) do
		table.insert(side, row)
	end
	local stats = {}
	for key, value in j.stats do
		stats[key] = math.floor(value)
	end
	local now = os.time()
	Net.fire("Journal.Data", player, {
		now = now,
		nextDay = Rules.nextDay(now),
		nextWeek = Rules.nextWeek(now),
		tracked = j.tracked,
		nearBoard = atBoard,
		daily = questRows(j, "daily"),
		weekly = questRows(j, "weekly"),
		side = side,
		stats = stats,
		collections = collections(data, j),
	})
end

-- At most one snapshot per SEND_GAP per player.
local function requestSend(player: Player)
	if pending[player] then
		return
	end
	pending[player] = true
	task.delay(math.max(0, (lastSent[player] or 0) + SEND_GAP - os.clock()), function()
		pending[player] = nil
		if player.Parent == Players then
			send(player)
		end
	end)
end

local function changed(player: Player, j: Data)
	publish(player, j)
	requestSend(player)
end

local function reach(player: Player, title: string, entry: Data, goal: number, amount: number): boolean
	local before = entry.n
	entry.n = Rules.apply(before, goal, amount)
	if before < goal and entry.n >= goal then
		Net.fire("Journal.Done", player, title)
		return true
	end
	return false
end

-- Adds `amount` to every open quest of `kind`; allow(scope, id) can refuse one (used for once-per-period meets).
local function advance(player: Player, j: Data, kind: string, amount: number, allow: ((string, string) -> boolean)?)
	local done = false
	for _, entry in j.daily do
		local def = DAILY_BY[entry.id]
		if def.kind == kind and not entry.claimed and (not allow or allow("daily", def.id)) then
			done = reach(player, def.title, entry, def.goal, amount) or done
		end
	end
	for _, entry in j.weekly do
		local def = WEEKLY_BY[entry.id]
		if def.kind == kind and not entry.claimed and (not allow or allow("weekly", def.id)) then
			done = reach(player, def.title, entry, def.goal, amount) or done
		end
	end
	for id: string, entry in j.side do
		local def = SIDE_BY[id]
		if entry.state == "active" and def.kind == kind and (not allow or allow("side", id)) then
			done = reach(player, def.title, entry, def.goal, amount) or done
		end
	end
	-- Walking moves a little every second: refresh the HUD attributes, but send a snapshot at most every WALK_GAP
	-- seconds unless a goal was just reached.
	if kind == "walk" and not done then
		publish(player, j)
		if os.clock() - (lastSent[player] or 0) >= WALK_GAP then
			requestSend(player)
		end
		return
	end
	changed(player, j)
end

-- The one entry point other systems call. Ignores a player whose data is not loaded.
function Journal.count(player: Player, kind: string, amount: number)
	if not Rules.KINDS[kind] or type(amount) ~= "number" or not (amount > 0 and amount < math.huge) then
		return
	end
	local j = loaded(player)
	if not j then
		return
	end
	local stat = STAT_OF[kind]
	if stat then
		j.stats[stat] += amount
	end
	advance(player, j, kind, amount)
end

-- Side request `id` for the player: its state (nil before it is taken, "active" or "claimed") and progress. The
-- caller checks `id` (SIDE_BY).
function Journal.sideState(player: Player, id: string): (string?, number)
	local j = loaded(player)
	local entry = if j then j.side[id] else nil
	return if entry then entry.state else nil, if entry then entry.n else 0
end

-- Takes side request `id` (the board or its giver checked the range): "taken", "full" (MAX_ACTIVE_SIDE active), or
-- nil when it is unknown, not loaded or already taken.
function Journal.accept(player: Player, id: string): string?
	local j = loaded(player)
	if not j or SIDE_BY[id] == nil or j.side[id] then
		return nil
	end
	local active = 0
	for _, entry in j.side do
		if entry.state == "active" then
			active += 1
		end
	end
	if active >= Rules.MAX_ACTIVE_SIDE then
		return "full"
	end
	j.side[id] = { n = 0, state = "active" }
	changed(player, j)
	return "taken"
end

-- Hands in side request `id` once its goal is met and pays its gold; true when paid.
function Journal.handIn(player: Player, id: string): boolean
	local j = loaded(player)
	local entry, def = if j then j.side[id] else nil, SIDE_BY[id]
	if
		j
		and def
		and entry
		and entry.state == "active"
		and entry.n >= def.goal
		and Inventory.addGold(player, def.gold)
	then
		entry.state = "claimed"
		j.stats.questGold += def.gold
		changed(player, j)
		Reputation.worked(player, ReputationConfig.WORK_BOARD)
		return true
	end
	return false
end

-- `fn` starts the rally when a hunter stands at the lair of their beast (WorldEvent). It answers true when it did, and
-- does not yield.
function Journal.onSighting(fn: Hunt.Sighting)
	Hunt.sighting = fn
end

-- True while a hunter follows the notice: WorldEvent lights no rally of its own then.
function Journal.onTrail(): boolean
	return Hunt.onTrail()
end

-- Whether `player` took a hunt that leads to beacon site `siteId` and isn't over. Does not yield.
function Journal.hunting(player: Player, siteId: string): boolean
	local j = loaded(player)
	return j ~= nil and j.hunt.site == siteId and j.hunt.n < ChronicleHunt.GOAL
end

-- The beast at beacon site `siteId` fell and `player` is paid `part` for it: their hunt for it is done. Never yields or
-- throws, since the pay-out of everyone after them waits behind it.
function Journal.felled(player: Player, siteId: string, part: number)
	local ok, err = pcall(function()
		local j = loaded(player)
		if j and Hunt.felled(j.hunt, siteId, part) then
			Net.fire("Journal.Done", player, ChronicleHunt.TITLE)
			changed(player, j)
		end
	end)
	if not ok then
		warn(`[Journal] hunt: {err}`)
	end
end

-- Sends the data, then tells the client to open on the board view.
function Journal.openBoard(player: Player)
	if PlayerData.get(player) then
		send(player)
		Net.fire("Journal.Board", player)
	end
end

local function met(player: Player, j: Data, species: string)
	j.met.ever[species] = true
	advance(player, j, "meet", 1, function(scope: string, id: string): boolean
		local set: Data
		if scope == "daily" then
			set = j.met.day
		elseif scope == "weekly" then
			set = j.met.week
		else
			if type(j.met.side[id]) ~= "table" then
				j.met.side[id] = {}
			end
			set = j.met.side[id]
		end
		if set[species] then
			return false
		end
		set[species] = true
		return true
	end)
end

local function nearestSpecies(root: BasePart): string?
	local best, bestDistance = nil, Rules.MEET_RANGE
	for _, model in CollectionService:GetTagged(Eco.TAGS.creature) do
		local species = model:GetAttribute("EcoSpecies")
		local part = if model:IsA("Model") then model.PrimaryPart else nil
		if type(species) == "string" and part then
			local distance = (part.Position - root.Position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = species, distance
			end
		end
	end
	return best
end

local function sample(player: Player, tick: number)
	local j = loaded(player)
	if not j then
		return
	end
	j.stats.playtime += 1
	local root = rootOf(player)
	local before = lastPos[player]
	lastPos[player] = (if root then root.Position else nil) :: any
	if root and before then
		local flat = Vector3.new(root.Position.X - before.X, 0, root.Position.Z - before.Z).Magnitude
		if flat >= MIN_STEP and flat <= MAX_STEP then
			Journal.count(player, "walk", flat * CombatUIConfig.METRES_PER_STUD)
		end
	end
	if root and tick % MEET_EVERY == 0 then
		local species = nearestSpecies(root)
		if species then
			met(player, j, species)
		end
	end
	if root and Hunt.step(player, j.hunt, root.Position) then
		changed(player, j)
	end
end

local function validId(id: any): boolean
	return type(id) == "string" and #id <= 32 and (SIDE_BY[id] ~= nil or id == ChronicleHunt.ID)
end

local function wholeIn(v: any, low: number, high: number): boolean
	return type(v) == "number" and v == v and v % 1 == 0 and v >= low and v <= high
end

function Journal.start()
	Net.on("Journal.Open", {
		perSecond = 2,
		check = function()
			return true
		end,
	}, function(player: Player)
		requestSend(player)
	end)

	Net.on("Journal.Claim", {
		perSecond = 3,
		check = function(_, kind, index)
			return (kind == "daily" or kind == "weekly")
				and wholeIn(index, 1, if kind == "daily" then Rules.DAILY_COUNT else Rules.WEEKLY_COUNT)
		end,
	}, function(player: Player, kind: string, index: number)
		local j = loaded(player)
		local entry = if j then j[kind][index] else nil
		if not j or not entry then
			return
		end
		local isDaily = kind == "daily"
		local def = (if isDaily then DAILY_BY else WEEKLY_BY)[entry.id]
		local gold = if isDaily then Rules.DAILY_GOLD else Rules.WEEKLY_GOLD
		local saved, current =
			if isDaily then j.day else j.week, if isDaily then Rules.dayKey(os.time()) else Rules.weekKey(os.time())
		if Rules.canClaim(entry, def.goal, saved, current) and Inventory.addGold(player, gold) then
			entry.claimed = true
			j.stats.questGold += gold
			changed(player, j)
		end
	end)

	Net.on("Journal.Track", {
		perSecond = 3,
		check = function(player, key)
			if type(key) ~= "string" or #key > 32 then
				return false
			end
			local j = loaded(player)
			return key == "main" or (j ~= nil and resolve(j, key) ~= nil)
		end,
	}, function(player: Player, key: string)
		local j = loaded(player)
		if j then
			j.tracked = key
			changed(player, j)
		end
	end)

	Net.on("Journal.Accept", {
		perSecond = 3,
		check = function(player, id)
			return (id == ChronicleHunt.SWAP or validId(id)) and boardNear(player)
		end,
	}, function(player: Player, id: string)
		local j = loaded(player)
		if id ~= ChronicleHunt.ID and id ~= ChronicleHunt.SWAP then
			Journal.accept(player, id)
		elseif j then
			Hunt.take(player, j.hunt, id == ChronicleHunt.SWAP)
			changed(player, j) -- also when it was refused: their board shows an old notice
		end
	end)

	Net.on("Journal.HandIn", {
		perSecond = 3,
		check = function(player, id)
			return validId(id) and boardNear(player)
		end,
	}, function(player: Player, id: string)
		local j = loaded(player)
		local gold = if j and id == ChronicleHunt.ID then Hunt.handIn(player, j.hunt) else nil
		if id ~= ChronicleHunt.ID then
			Journal.handIn(player, id)
		elseif j and gold then
			j.stats.questGold += gold
			changed(player, j)
			Reputation.worked(player, ReputationConfig.WORK_BOARD)
		end
	end)

	PlayerData.onLoaded(function(player: Player)
		local j = loaded(player)
		if j then
			j.hunt.called = false -- that rally burns on the server they left: a dropped connection must not cost the hunt
			publish(player, j)
			requestSend(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastPos[player], lastSent[player], pending[player] = nil, nil, nil
	end)

	local built, problem = pcall(Hunt.start :: () -> any)
	if not built then
		warn(`[Journal] hunt: {problem}`) -- the rest of the journal works without it
	end

	local tick = 0
	while true do
		task.wait(1)
		tick += 1
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(sample :: (Player, number) -> any, player, tick)
			if not ok then
				warn(`[Journal] {err}`)
			end
		end
	end
end

return Journal
