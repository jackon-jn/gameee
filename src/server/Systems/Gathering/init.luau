--!strict
-- What all gathering shares on the server (docs/MVP-SPEC.md "Gathering"), saved under the `Gathering` key: hands out
-- the goods under the hourly cap, remembers which a player has found, and keeps the tier of their pickaxe and axe.
-- Everyone sees the tiers as the player attributes `PickaxeTier` and `AxeTier`, written only here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local HerbData = require(ReplicatedStorage.Shared.HerbData)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Inventory)
local Reputation = require(script.Parent.Reputation)
local PlayerData = require(script.Parent.PlayerData)

type Saved = { Pickaxe: number, Axe: number, Found: { [string]: boolean } }

local Gathering = {}

PlayerData.register("Gathering", { Pickaxe = 1, Axe = 1, Found = {} })

local paid: { [number]: { GatheringConfig.Paid } } = {} -- by UserId, so rejoining keeps it
local finds: { [string]: boolean } = {}
for _, find in GatheringConfig.FINDS do
	finds[find.item] = true
end

local function saved(player: Player): Saved?
	local data = PlayerData.get(player)
	return if data then data.Gathering else nil
end

local function publish(player: Player, tiers: { [string]: any })
	for _, tool in GatheringConfig.TOOLS do
		player:SetAttribute(tool .. "Tier", GatheringConfig.tierOf(tiers[tool]))
	end
end

-- Puts n of a gathered item in the player's Bag, or tells them why not. False when nothing was given.
function Gathering.give(player: Player, item: string, n: number): boolean
	local data = saved(player)
	if not data then
		return false
	end
	local log = paid[player.UserId] or {}
	paid[player.UserId] = log
	local now = os.clock()
	local left, wait = GatheringConfig.left(log, now)
	if left <= 0 then
		Net.fire("Gathering.Got", player, item, math.ceil(wait / 60), "rest")
		return false
	end
	if not Inventory.add(player, item, n) then
		Net.fire("Gathering.Got", player, item, 0, "full")
		return false
	end
	-- an unidentified herb counts as what it is, or naming them later would step round the cap
	GatheringConfig.pay(log, now, n * Items[HerbData.speciesOf(item) or item].sell)
	local new = finds[item] and not data.Found[item]
	if new then
		data.Found[item] = true
	end
	Net.fire("Gathering.Got", player, item, n, if new then "new" else "")
	return true
end

-- The tier number of the player's own pickaxe or axe.
function Gathering.tier(player: Player, tool: string): number
	local data = saved(player) :: any
	return if data then GatheringConfig.tierOf(data[tool]) else 1
end

-- The tier the anvil makes next, nil at the top.
function Gathering.nextTier(player: Player, tool: string): GatheringConfig.Tier?
	return GatheringConfig.TIERS[Gathering.tier(player, tool) + 1]
end

function Gathering.canRaise(player: Player, tool: string): boolean
	local tier = Gathering.nextTier(player, tool)
	local price = tier and Reputation.price(player, tier.gold)
	if not tier or not price or Inventory.gold(player) < price then
		return false
	end
	for item, n in tier.cost do
		if Inventory.count(player, item) < n then
			return false
		end
	end
	return true
end

-- Takes the cost of the next tier and gives it, both or neither. The new tier number, nil when it did not happen.
function Gathering.raise(player: Player, tool: string): number?
	local data = saved(player) :: any
	local tier = Gathering.nextTier(player, tool)
	local price = tier and Reputation.price(player, tier.gold)
	if not data or not tier or not price or not Gathering.canRaise(player, tool) then
		return nil
	end
	if not Inventory.spendGold(player, price) then
		return nil
	end
	for item, n in tier.cost do
		Inventory.remove(player, item, n) -- counted above, and nothing yields between
	end
	data[tool] = Gathering.tier(player, tool) + 1
	publish(player, data)
	return data[tool]
end

-- A tool that shattered on the anvil: part of the materials are gone, the tier stays.
function Gathering.shatter(player: Player, tool: string)
	local tier = Gathering.nextTier(player, tool)
	if not tier then
		return
	end
	for item, n in GatheringConfig.lost(tier.cost) do
		Inventory.remove(player, item, math.min(n, Inventory.count(player, item)))
	end
end

function Gathering.start()
	Net.declare("Gathering.Got")
	PlayerData.onLoaded(function(player, data)
		publish(player, data.Gathering)
	end)
end

return Gathering
