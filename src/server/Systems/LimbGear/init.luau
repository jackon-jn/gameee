--!strict
-- Gear worn on one arm or leg (docs/MVP-SPEC.md "Limb gear"), saved under the `LimbGear` key: wearing moves a piece
-- out of the Inventory, taking it off puts it back, and `Used` remembers the wear of the pieces in the bag, so neither
-- repairs one. Limbs asks `absorb` before it hurts a limb. A client names a limb and an item id, nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local PartBreaks = require(ReplicatedStorage.Shared.PartBreaks)
local Rules = require(ReplicatedStorage.Shared.LimbGear)
local BodyGear = require(script.Parent.BodyGear)
local HubSafeZone = require(script.Parent.HubSafeZone)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local Reputation = require(script.Parent.Reputation)
local Look = require(script.Look)

type Save = { Worn: { [string]: Rules.Worn }, Used: { [string]: { number } } }

local System = {}

PlayerData.register("LimbGear", { Worn = {}, Used = {} })
for _, name in { "Found", "Result" } do
	Net.declare(`LimbGear.{name}`)
end

local function saveOf(player: Player): Save?
	local data = PlayerData.get(player)
	return if data then (data :: any).LimbGear else nil
end

-- Player attributes for the client, and the pieces on the character.
local function publish(player: Player, save: Save)
	for _, limb: Limbs.Limb in Limbs.ORDER do
		local worn = save.Worn[limb]
		player:SetAttribute(Rules.leftAttribute(limb), if worn then worn.left else nil)
		player:SetAttribute(Rules.attribute(limb), if worn then worn.id else nil)
		Look.dress(player.Character, limb, worn)
	end
	for id in Rules.PIECES do
		local used = save.Used[id]
		player:SetAttribute(Rules.usedAttribute(id), if used and used[1] then table.concat(used, ",") else nil)
	end
end

-- Puts what is on the limb back in the bag; false when the bag cannot take it.
local function takeOff(player: Player, save: Save, limb: Limbs.Limb): boolean
	local worn = save.Worn[limb]
	if not worn then
		return true
	elseif not Inventory.add(player, worn.id, 1) then
		return false
	end
	save.Worn[limb] = nil
	if worn.left < Rules.PIECES[worn.id].durability then
		local used = save.Used[worn.id] or {}
		table.insert(used, worn.left)
		save.Used[worn.id] = used
	end
	return true
end

local function wear(player: Player, limb: Limbs.Limb, id: string)
	local save = saveOf(player)
	if not save or (id ~= "" and not Rules.fits(id, limb)) then
		return
	end
	local count = if id == "" then 0 else Inventory.count(player, id)
	if id == "" and not save.Worn[limb] or id ~= "" and count < 1 then
		return
	end
	-- picked before the old piece goes back, so putting on the same kind swaps the two
	local left, used = 0, {}
	if id ~= "" then
		left, used = Rules.take(id, count, save.Used[id] or {})
		if not Inventory.remove(player, id, 1) then
			return
		end
		save.Used[id] = used
	end
	if not takeOff(player, save, limb) then
		if id ~= "" then -- cannot happen while stacks hold thousands, but nothing may be lost
			Inventory.add(player, id, 1)
			table.insert(used, left)
		end
		Net.fire("LimbGear.Result", player, "full")
		return
	end
	if id ~= "" then
		save.Worn[limb] = { id = id, left = left }
	end
	publish(player, save)
	Net.fire("LimbGear.Result", player, if id == "" then "off" else "worn")
end

local function repair(player: Player, limb: Limbs.Limb)
	local save = saveOf(player)
	local worn = save and save.Worn[limb]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not save or not worn or not root or not root:IsA("BasePart") then
		return
	end
	local base = Rules.repairPrice(worn)
	local price = Reputation.price(player, base)
	if base <= 0 or not price then
		return
	elseif not HubSafeZone.inHub(root.Position) then
		Net.fire("LimbGear.Result", player, "hub")
		return
	elseif not Inventory.spendGold(player, price) then
		Net.fire("LimbGear.Result", player, "gold")
		return
	end
	worn.left = Rules.PIECES[worn.id].durability
	publish(player, save)
	Net.fire("LimbGear.Result", player, "repaired")
end

-- Limb damage `amount` about to land on `limb`: wears its piece and returns what still reaches the limb.
function System.absorb(player: Player, limb: Limbs.Limb, amount: number): number
	local save = saveOf(player)
	local worn = save and save.Worn[limb]
	if not save or not worn or worn.left <= 0 or not (amount > 0) then
		return amount
	end
	local through
	through, worn.left = Rules.absorb(worn, amount)
	player:SetAttribute(Rules.leftAttribute(limb), worn.left)
	if worn.left <= 0 then
		Look.dress(player.Character, limb, worn)
	end
	return through
end

-- An enemy fell: `player` gets a bracer if an arm of it was broken, a greave if a leg was, and maybe body gear.
function System.loot(player: Player, enemy: Instance, class: Rules.Class)
	local save = saveOf(player)
	if not save then
		return
	end
	for _, kind in { { "Arm", "Bracer" }, { "Leg", "Greave" } } do
		local id = class .. kind[2]
		local count = Inventory.count(player, id)
		if
			PartBreaks.count(enemy, kind[1] :: Rules.Group) > 0
			and count < Rules.STOCK
			and Inventory.add(player, id, 1)
		then
			if count == 0 then -- used ones that were dropped and lost do not make this one used
				save.Used[id] = nil
			end
			publish(player, save)
			Net.fire("LimbGear.Found", player, id)
		end
	end
	BodyGear.loot(player, class)
end

-- The same for everyone near a fallen wolf or knight.
function System.lootNear(enemy: Model, class: Rules.Class)
	local at = enemy:GetPivot().Position
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if
			character
			and hum
			and hum.Health > 0
			and (character:GetPivot().Position - at).Magnitude <= Rules.LOOT_RADIUS
		then
			System.loot(player, enemy, class)
		end
	end
end

function System.start()
	local function isLimb(limb: any): boolean
		return type(limb) == "string" and table.find(Limbs.ORDER, limb :: any) ~= nil
	end
	Net.on("LimbGear.Wear", {
		perSecond = 6,
		check = function(_, limb, id)
			return isLimb(limb) and type(id) == "string" and (id == "" or Rules.PIECES[id] ~= nil)
		end,
	}, wear)
	Net.on("LimbGear.Repair", {
		perSecond = 4,
		check = function(_, limb)
			return isLimb(limb)
		end,
	}, repair)

	PlayerData.onLoaded(function(player, data)
		local save: Save = (data :: any).LimbGear
		for limb, worn in save.Worn do -- a piece that no longer exists
			if not Rules.PIECES[worn.id] then
				save.Worn[limb] = nil
			end
		end
		publish(player, save)
	end)
	local function join(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Left Leg", 10)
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
end

return System
