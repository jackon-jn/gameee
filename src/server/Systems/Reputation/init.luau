--!strict
-- What each player's name is worth in town (docs/MVP-SPEC.md "Reputation"), saved under the `Reputation` key: a score
-- for good deeds and a bounty for bad ones. Other systems change them only through these functions. Everyone sees them
-- as the player attributes `Reputation` (the score) and `Bounty`, written only here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chronicle = require(script.Parent.Chronicle)
local ChronicleWords = require(ReplicatedStorage.Shared.ChronicleWords)
local CivilianConfig = require(ReplicatedStorage.Shared.CivilianConfig)
local Config = require(ReplicatedStorage.Shared.ReputationConfig)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)

type Saved = { score: number, bounty: number, debt: number }

local Reputation = {}

PlayerData.register("Reputation", { score = 0, bounty = 0, debt = 0 })

local lastBlow: { [Player]: number } = {}
local forgetting: { [Player]: thread } = {} -- the wait after which a small bounty is dropped
-- UserId to what has come off the debt, so `debtPaid` names the whole sum when it was paid in parts.
-- shortcut: per server, a debt paid off across two servers names the later part; save it if the contract gets a field.
local settled: { [number]: number } = {}
local paid: { [number]: boolean } = {} -- UserIds whose last paid rescue was under RESCUE_COOLDOWN ago (rejoining keeps it)

local function saved(player: Player): Saved?
	local data = PlayerData.get(player)
	return if data then data.Reputation else nil
end

local function stopForgetting(player: Player)
	local waiting = forgetting[player]
	if waiting then
		task.cancel(waiting)
		forgetting[player] = nil
	end
end

-- The one place a standing or a debt changes, so the server's book hears of both here. Nothing on the first publish.
local function publish(player: Player, rep: Saved, quiet: boolean?)
	local score, bounty, owed =
		player:GetAttribute("Reputation"), player:GetAttribute("Bounty"), player:GetAttribute("Debt")
	player:SetAttribute("Reputation", rep.score)
	player:SetAttribute("Bounty", rep.bounty)
	player:SetAttribute("Debt", Config.debt(rep.debt))
	if quiet or type(score) ~= "number" or type(bounty) ~= "number" or type(owed) ~= "number" then
		return
	end
	local standing = Config.standing(rep.score, rep.bounty)
	if standing ~= Config.standing(score, bounty) then
		Chronicle.note("standing", { who = player.UserId, to = standing })
	end
	local left = Config.debt(rep.debt)
	if left < owed then
		settled[player.UserId] = (settled[player.UserId] or 0) + owed - left
		if left == 0 then
			Chronicle.note("debtPaid", { who = player.UserId, gold = settled[player.UserId] })
			settled[player.UserId] = nil
		end
	end
end

-- A bounty too small for a chase is dropped after FORGET_AFTER from now. Called again at each blow, so the wait restarts.
local function forgetLater(player: Player, bounty: number)
	stopForgetting(player)
	if bounty <= 0 or bounty >= Config.WANTED_AT then
		return
	end
	forgetting[player] = task.delay(Config.FORGET_AFTER, function()
		forgetting[player] = nil
		local rep = saved(player)
		if rep then
			rep.bounty = 0
			publish(player, rep)
		end
	end)
end

-- For the admin command `stat`: sets the score, inside its range. False while the player's data is not loaded.
function Reputation.setScore(player: Player, score: number): boolean
	local rep = saved(player)
	if rep == nil then
		return false
	end
	rep.score = Config.clean(score, Config.MIN, Config.MAX)
	publish(player, rep, true) -- an admin command leaves no story behind
	return true
end

function Reputation.bounty(player: Player): number
	local rep = saved(player)
	return if rep then rep.bounty else 0
end

function Reputation.standing(player: Player): Config.Standing
	local rep = saved(player)
	return if rep then Config.standing(rep.score, rep.bounty) else "Neutral"
end

-- What `base` gold costs this player, nil when the seller will not deal. Never for Robux, rerolls or the horse.
function Reputation.price(player: Player, base: number, race: string?, healer: boolean?): number?
	return Config.shown(player, base, race, healer) -- publish() keeps the attributes equal to the save
end

local lastDeed: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

-- What the player did last, for the villagers' greetings. Forgotten when a witness would forget a blow.
function Reputation.deed(player: Player, deed: string, name: string?)
	local turn = (lastDeed[player] or 0) + 1
	lastDeed[player] = turn
	player:SetAttribute("DeedName", name)
	player:SetAttribute("Deed", deed)
	task.delay(CivilianConfig.WARY, function()
		if lastDeed[player] == turn then
			player:SetAttribute("Deed", nil)
			player:SetAttribute("DeedName", nil)
		end
	end)
end

-- One blow against a townsperson or a guard. "Warned" or "Wanted" when the player should hear about it.
function Reputation.struck(player: Player): string?
	local rep = saved(player)
	local now = os.clock()
	if rep == nil or now - (lastBlow[player] or -math.huge) < Config.HIT_EVERY then
		return nil
	end
	lastBlow[player] = now
	Reputation.deed(player, "struck")
	local before = rep.bounty
	rep.score, rep.bounty = Config.afterHit(rep.score, rep.bounty)
	publish(player, rep)
	forgetLater(player, rep.bounty)
	if rep.bounty < Config.WANTED_AT then
		return "Warned"
	end
	return if before < Config.WANTED_AT then "Wanted" else nil
end

function Reputation.debt(player: Player): number
	local rep = saved(player)
	return if rep then Config.debt(rep.debt) else 0
end

-- Work done for the town, taken off the debt.
function Reputation.worked(player: Player, amount: number)
	local rep = saved(player)
	if rep and Config.debt(rep.debt) > 0 then
		rep.debt = Config.worked(rep.debt, amount)
		publish(player, rep)
	end
end

-- An arrest: takes the bounty, or all the gold there is and leaves the rest owed. Returns the gold taken.
function Reputation.arrest(player: Player): number
	local rep = saved(player)
	if rep == nil then
		return 0
	end
	local gold, debt = Config.settle(rep.bounty, Inventory.gold(player), rep.debt)
	if gold > 0 and not Inventory.spendGold(player, gold) then
		gold, debt = 0, Config.debt(Config.debt(rep.debt) + rep.bounty)
	end
	rep.bounty, rep.debt = 0, debt
	publish(player, rep)
	Reputation.deed(player, "arrested")
	return gold
end

-- Pays a guard: the whole bounty, or without one as much of the debt as the gold covers. nil when nothing was taken.
function Reputation.payFine(player: Player): number?
	local rep = saved(player)
	if rep == nil then
		return nil
	end
	local bounty = rep.bounty
	local gold = if bounty > 0 then bounty else math.min(Config.debt(rep.debt), math.floor(Inventory.gold(player)))
	if gold <= 0 or not Inventory.spendGold(player, gold) then
		return nil
	end
	if bounty > 0 then
		rep.bounty = 0
	else
		rep.debt = Config.worked(rep.debt, gold)
	end
	publish(player, rep)
	Reputation.deed(player, "paid")
	return gold
end

-- A traveller brought home. Returns the gold paid: 0 when the last paid rescue was too short a time ago.
function Reputation.rescued(player: Player): number
	local rep = saved(player)
	local id = player.UserId
	if rep == nil then
		return 0
	end
	Reputation.worked(player, Config.WORK_RESCUE)
	if paid[id] then
		return 0
	end
	paid[id] = true
	task.delay(Config.RESCUE_COOLDOWN, function()
		paid[id] = nil
	end)
	rep.score = Config.afterRescue(rep.score)
	publish(player, rep)
	-- Only a counted rescue: the note is worth story points. NOBODY is capitalized by the book where it opens a sentence.
	Chronicle.note("travellerHome", { who = player.UserId, name = ChronicleWords.NOBODY, place = "Hub" })
	return if Inventory.addGold(player, Config.RESCUE_GOLD) then Config.RESCUE_GOLD else 0
end

function Reputation.start()
	PlayerData.onLoaded(function(player, data)
		local rep = data.Reputation
		rep.score = Config.clean(rep.score, Config.MIN, Config.MAX)
		rep.bounty = Config.clean(rep.bounty, 0, Config.MAX_BOUNTY)
		rep.debt = Config.debt(rep.debt)
		publish(player, rep)
		forgetLater(player, rep.bounty)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastBlow[player] = nil
		stopForgetting(player)
	end)
end

return Reputation
