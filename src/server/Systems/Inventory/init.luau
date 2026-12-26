--!strict
-- Gold and items, saved under the `Inventory` key (docs/MVP-SPEC.md "Inventory"). Other systems change them only
-- through these functions with server-made amounts; the client never names an amount. The owner sees gold as the
-- player attribute `Gold`, the item counts and their locks (Shared.ItemLock) through `Inventory.Sync`. Dropping an item
-- on the ground is Drops.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemLock = require(ReplicatedStorage.Shared.ItemLock)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Drops = require(script.Drops)

local MAX_GOLD = 1e9

local Inventory = {}
local listeners: { (Player) -> () } = {}

Inventory.MAX_STACK = 9999

PlayerData.register("Inventory", { Gold = 0, Items = {}, Locked = {} })
Net.declare("Inventory.Sync")

local function inv(player: Player): any
	local data = PlayerData.get(player)
	return if data then data.Inventory else nil
end

local function whole(n: number): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n > 0 and n < math.huge
end

local function sync(player: Player, state: any)
	player:SetAttribute("Gold", state.Gold)
	Net.fire("Inventory.Sync", player, table.clone(state.Items), table.clone(state.Locked))
	for _, fn in listeners do
		task.defer(fn, player) -- after the change that is under way: a payment is often followed by what it buys
	end
end

-- Runs fn after every change of a player's gold or items.
function Inventory.onChanged(fn: (Player) -> ())
	table.insert(listeners, fn)
end

-- True when the player locked this item: the caller does not drop or sell it.
function Inventory.locked(player: Player, itemId: string): boolean
	local state = inv(player)
	return state ~= nil and ItemLock.is(state.Locked, itemId)
end

function Inventory.gold(player: Player): number
	local state = inv(player)
	return if state then state.Gold else 0
end

function Inventory.addGold(player: Player, n: number): boolean
	local state = inv(player)
	if not state or not whole(n) then
		return false
	end
	-- Refuse rather than clamp, so a payment to a capped wallet rolls back instead of vanishing.
	if state.Gold + n > MAX_GOLD then
		return false
	end
	state.Gold += n
	sync(player, state)
	return true
end

-- Takes n gold if the player has it all; false (and nothing taken) otherwise.
function Inventory.spendGold(player: Player, n: number): boolean
	local state = inv(player)
	if not state or not whole(n) or state.Gold < n then
		return false
	end
	state.Gold -= n
	sync(player, state)
	return true
end

function Inventory.count(player: Player, itemId: string): number
	local state = inv(player)
	return if state then state.Items[itemId] or 0 else 0
end

-- Adds n of a known item; false if unknown, not loaded, or the stack would pass MAX_STACK.
function Inventory.add(player: Player, itemId: string, n: number): boolean
	local state = inv(player)
	if not state or Items[itemId] == nil or not whole(n) then
		return false
	end
	local have = state.Items[itemId] or 0
	if have + n > Inventory.MAX_STACK then
		return false
	end
	state.Items[itemId] = have + n
	sync(player, state)
	return true
end

-- Removes n if the player has them all; false (and nothing removed) otherwise.
function Inventory.remove(player: Player, itemId: string, n: number): boolean
	local state = inv(player)
	if not state or not whole(n) then
		return false
	end
	local have = state.Items[itemId] or 0
	if have < n then
		return false
	end
	state.Items[itemId] = if have == n then nil else have - n
	sync(player, state)
	return true
end

function Inventory.start()
	PlayerData.onLoaded(function(player, data)
		sync(player, data.Inventory)
	end)
	Drops.start(Inventory.add, Inventory.remove, Inventory.locked)
	Net.on("Inventory.Lock", {
		perSecond = 4,
		check = function(_, itemId, on)
			return type(itemId) == "string" and Items[itemId] ~= nil and type(on) == "boolean"
		end,
	}, function(player: Player, itemId: string, on: boolean)
		local state = inv(player)
		if state and ItemLock.set(state.Locked, state.Items, itemId, on) then
			sync(player, state)
		end
	end)
end

return Inventory
