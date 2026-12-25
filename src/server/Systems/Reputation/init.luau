--!strict
-- What each player's name is worth in town (docs/MVP-SPEC.md "Reputation"), saved under the `Reputation` key: a score
-- for good deeds and a bounty for bad ones. Other systems change them only through these functions. Everyone sees them
-- as the player attributes `Reputation` (the score) and `Bounty`, written only here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.ReputationConfig)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)

type Saved = { score: number, bounty: number }

local Reputation = {}

PlayerData.register("Reputation", { score = 0, bounty = 0 })

local lastBlow: { [Player]: number } = {}
local forgetting: { [Player]: thread } = {} -- the wait after which a small bounty is dropped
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

local function publish(player: Player, rep: Saved)
	player:SetAttribute("Reputation", rep.score)
	player:SetAttribute("Bounty", rep.bounty)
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
	publish(player, rep)
	return true
end

function Reputation.bounty(player: Player): number
	local rep = saved(player)
	return if rep then rep.bounty else 0
end

-- One blow against a townsperson or a guard. "Warned" or "Wanted" when the player should hear about it.
function Reputation.struck(player: Player): string?
	local rep = saved(player)
	local now = os.clock()
	if rep == nil or now - (lastBlow[player] or -math.huge) < Config.HIT_EVERY then
		return nil
	end
	lastBlow[player] = now
	local before = rep.bounty
	rep.score, rep.bounty = Config.afterHit(rep.score, rep.bounty)
	publish(player, rep)
	forgetLater(player, rep.bounty)
	if rep.bounty < Config.WANTED_AT then
		return "Warned"
	end
	return if before < Config.WANTED_AT then "Wanted" else nil
end

-- An arrest: takes the bounty, or all the gold there is, and clears it. Returns the gold taken.
function Reputation.arrest(player: Player): number
	local rep = saved(player)
	if rep == nil then
		return 0
	end
	local gold = Config.fine(rep.bounty, Inventory.gold(player))
	if gold > 0 and not Inventory.spendGold(player, gold) then
		gold = 0
	end
	rep.bounty = 0
	publish(player, rep)
	return gold
end

-- Pays the whole bounty; nil (and nothing taken) without one or without the gold for all of it.
function Reputation.payFine(player: Player): number?
	local rep = saved(player)
	if rep == nil or rep.bounty <= 0 or not Inventory.spendGold(player, rep.bounty) then
		return nil
	end
	local gold = rep.bounty
	rep.bounty = 0
	publish(player, rep)
	return gold
end

-- A traveller brought home. Returns the gold paid: 0 when the last paid rescue was too short a time ago.
function Reputation.rescued(player: Player): number
	local rep = saved(player)
	local id = player.UserId
	if rep == nil or paid[id] then
		return 0
	end
	paid[id] = true
	task.delay(Config.RESCUE_COOLDOWN, function()
		paid[id] = nil
	end)
	rep.score = Config.afterRescue(rep.score)
	publish(player, rep)
	return if Inventory.addGold(player, Config.RESCUE_GOLD) then Config.RESCUE_GOLD else 0
end

function Reputation.start()
	PlayerData.onLoaded(function(player, data)
		local rep = data.Reputation
		rep.score = Config.clean(rep.score, Config.MIN, Config.MAX)
		rep.bounty = Config.clean(rep.bounty, 0, Config.MAX_BOUNTY)
		publish(player, rep)
		forgetLater(player, rep.bounty)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastBlow[player] = nil
		stopForgetting(player)
	end)
end

return Reputation
