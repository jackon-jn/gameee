--!strict
-- One keeper at the first stall of each village (docs/MVP-SPEC.md "Village people"): a held T buys the apothecary's
-- first-aid kit at what the player's name is worth to that people, and says what it cost.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Body = require(script.Parent.Body)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local Inventory = require(script.Parent.Parent.Inventory)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local PartBreaks = require(script.Parent.Parent.PartBreaks)
local Reputation = require(script.Parent.Parent.Reputation)
local Villages = require(ReplicatedStorage.Shared.Villages)

local COOLDOWN = 0.5 -- seconds between two purchases
local BEHIND = 6 -- studs back from the stall spot, clear of the villagers who stand there and their prompts

local Keepers = {}

local function buy(player: Player, race: string): (string, number)
	for item, n in Limbs.KIT do
		if Inventory.count(player, item) + n > Inventory.MAX_STACK then
			return "Full", 0
		end
	end
	local price = Reputation.price(player, Limbs.KIT_PRICE, race)
	if not price then
		return "NoSale", 0
	end
	if not Inventory.spendGold(player, price) then
		return "Short", price
	end
	for item, n in Limbs.KIT do
		Inventory.add(player, item, n)
	end
	return "Bought", price
end

function Keepers.start(folder: Folder, now: number, struck: (Vector3, Body.Person?) -> Player?)
	local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	for id, village in Villages do
		local spot = village.stalls[1]
		spot += (spot - village.meeting).Unit * BEHIND
		local at = Body.land(spot)
		if not at then
			warn(`Civilians: no ground under the keeper of {id}`)
			continue
		end
		local race = village.race
		local yaw = Body.yawTo(at, Vector3.new(village.meeting.X, at.Y, village.meeting.Y))
		local body = Body.new(`{id}0`, "Villager", Config.KEEPERS[race], 1, at, yaw, now)
		body.model:SetAttribute("Race", race)
		body.model:SetAttribute("Village", id)
		body.model:SetAttribute("Keeper", true)
		body.prompt.ActionText = "Buy first-aid kit"
		body.prompt.HoldDuration = Limbs.KIT_HOLD
		PartBreaks.watch(body.model, function(from)
			local who = struck(from, body)
			if who then
				Body.wary(body, who)
			end
		end)
		body.prompt.Triggered:Connect(function(player)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if
				not humanoid
				or humanoid.Health <= 0
				or not root
				or not root:IsA("BasePart")
				or (root.Position - at).Magnitude > Config.SERVER_RANGE
				or os.clock() - (last[player] or -math.huge) < COOLDOWN
			then
				return
			end
			last[player] = os.clock()
			local wary = (tonumber(body.model:GetAttribute(`Wary{player.UserId}`)) or 0) > workspace:GetServerTimeNow()
			if wary or (tonumber(player:GetAttribute("Bounty")) or 0) > 0 then
				Net.fire("Civilians.News", player, "NoSale", 0)
			else
				Net.fire("Civilians.News", player, buy(player, race))
			end
		end)
		body.model.Parent = folder
	end
end

return Keepers
