--!strict
-- Gear worn on the head and the chest, and one charm (docs/MVP-SPEC.md "Body gear"), saved under the `BodyGear` key:
-- wearing moves a piece out of the Inventory, taking it off puts it back. Bloodline adds the health attribute to max
-- health. A client names a slot and an item id, nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.BodyGear)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local Look = require(script.Look)

type Save = { Worn: { [string]: string } }

local System = {}

PlayerData.register("BodyGear", { Worn = {} })
for _, name in { "Found", "Result" } do
	Net.declare(`BodyGear.{name}`)
end

local rng = Random.new()
local carry: { [Player]: number } = {} -- the part of a gold piece a charm still owes

local function saveOf(player: Player): Save?
	local data = PlayerData.get(player)
	return if data then (data :: any).BodyGear else nil
end

local function totals(player: Player): { health: number, luck: number, gold: number }
	local save = saveOf(player)
	return Rules.total(function(slot)
		return if save then save.Worn[slot] else nil
	end)
end

-- Player attributes for the client and Bloodline, and the pieces on the character.
local function publish(player: Player, save: Save)
	for _, slot: Rules.Slot in Rules.SLOTS do
		player:SetAttribute(Rules.attribute(slot), save.Worn[slot])
		Look.dress(player.Character, slot, save.Worn[slot])
	end
	player:SetAttribute(Rules.HEALTH_ATTRIBUTE, totals(player).health)
end

local function wear(player: Player, slot: Rules.Slot, id: string)
	local save = saveOf(player)
	local old = save and save.Worn[slot]
	if not save or id == (old or "") or (id ~= "" and not Inventory.remove(player, id, 1)) then
		return
	end
	if old and not Inventory.add(player, old, 1) then
		if id ~= "" then -- cannot happen while stacks hold thousands, but nothing may be lost
			Inventory.add(player, id, 1)
		end
		Net.fire("BodyGear.Result", player, "full")
		return
	end
	save.Worn[slot] = if id == "" then nil :: any else id
	publish(player, save)
	Net.fire("BodyGear.Result", player, if id == "" then "off" else "worn")
end

-- An enemy of `class` fell: maybe one piece `player` neither carries nor wears.
function System.loot(player: Player, class: Rules.Class)
	local save = saveOf(player)
	if not save then
		return
	end
	local id = Rules.drop(class, function(piece)
		return save.Worn[Rules.PIECES[piece].slot] == piece or Inventory.count(player, piece) > 0
	end, rng:NextNumber(), rng:NextNumber())
	if id and Inventory.add(player, id, 1) then
		Net.fire("BodyGear.Found", player, id)
	end
end

-- Pays gold won from an enemy or a drop, and the worn charm's share on top. False (and nothing paid) when the wallet
-- cannot take the gold itself; a full wallet only loses the share.
function System.winGold(player: Player, amount: number): boolean
	if not Inventory.addGold(player, amount) then
		return false
	end
	local extra
	extra, carry[player] = Rules.bonus(amount, totals(player).gold, carry[player] or 0)
	if extra > 0 then
		Inventory.addGold(player, extra)
	end
	return true
end

-- What the worn charm multiplies the fishing luck by.
function System.luck(player: Player): number
	return totals(player).luck
end

function System.start()
	Net.on("BodyGear.Wear", {
		perSecond = 6,
		check = function(_, slot, id)
			return type(slot) == "string"
				and type(id) == "string"
				and table.find(Rules.SLOTS, slot :: any) ~= nil
				and (id == "" or Rules.fits(id, slot))
		end,
	}, wear)

	PlayerData.onLoaded(function(player, data)
		local save: Save = (data :: any).BodyGear
		for slot, id in save.Worn do -- a piece that no longer exists
			if not Rules.fits(id, slot) then
				save.Worn[slot] = nil
			end
		end
		publish(player, save)
	end)
	local function join(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Head", 10)
			local save = saveOf(player)
			if save and player.Character == character then
				publish(player, save)
			end
		end)
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		carry[player] = nil
	end)
end

return System
