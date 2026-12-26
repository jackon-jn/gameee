--!strict
-- The skill tree (docs/MVP-SPEC.md "Skill tree"), saved under the `SkillTree` key {taken, freeUsed}. The server owns all
-- of it: points are counted from the saved Memory Book at each request, and a client only names a node or asks for a
-- reset. Combat asks `SkillTree.has`; the screen reads the player attributes `SkillNodes` (the taken ids, comma
-- separated; nil until the save is loaded), `SkillResetFree` and `InFight`, written only here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Harm = require(script.Parent.Combat.Harm)
local Inventory = require(script.Parent.Inventory)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Rules = require(ReplicatedStorage.Shared.SkillTree)

local SkillTree = {}

PlayerData.register("SkillTree", { taken = {}, freeUsed = false })

local fightEnds: { [Player]: number } = {} -- os.clock() at which the last fight is over; no key = not fighting

-- Whether the player has taken this node. False before their save is loaded.
function SkillTree.has(player: Player, id: string): boolean
	local data = PlayerData.get(player)
	return data ~= nil and table.find(data.SkillTree.taken, id) ~= nil
end

-- Here and not in start(): its rule for a landing blow must come before the one that saves a dying fighter (Cast.start).
require(script.Effects)(SkillTree.has)

local function publish(player: Player, tree: Rules.Saved)
	player:SetAttribute("SkillNodes", table.concat(tree.taken, ","))
	player:SetAttribute("SkillResetFree", not tree.freeUsed)
end

-- Every blow given or taken keeps the tree closed for FIGHT_TIME more. One wait per player, however many blows.
local function fight(player: Player)
	local waiting = fightEnds[player] ~= nil
	fightEnds[player] = os.clock() + Rules.FIGHT_TIME
	if waiting then
		return
	end
	player:SetAttribute("InFight", true)
	while fightEnds[player] and os.clock() < fightEnds[player] do
		task.wait(fightEnds[player] - os.clock())
	end
	fightEnds[player] = nil
	player:SetAttribute("InFight", nil)
end

function SkillTree.start()
	PlayerData.onLoaded(function(player, data)
		-- A node that is no longer in the game gives its point back.
		data.SkillTree = Rules.clean(data.SkillTree)
		publish(player, data.SkillTree)
	end)

	local function blow(attacker: Model?, target: Model)
		for _, side in { attacker and Harm.master(attacker), target } do
			local player = Players:GetPlayerFromCharacter(side)
			if player then
				task.spawn(fight, player)
			end
		end
	end
	Harm.onDealt(blow)
	Harm.onParry(blow)
	Players.PlayerRemoving:Connect(function(player)
		fightEnds[player] = nil
	end)

	Net.on("SkillTree.Take", {
		check = function(_, id, extra)
			return type(id) == "string" and Rules.BY_ID[id] ~= nil and extra == nil
		end,
		perSecond = 5,
	}, function(player, id)
		local data = PlayerData.get(player)
		if not data or fightEnds[player] then
			return
		end
		local tree: Rules.Saved = data.SkillTree
		if Rules.refusal(tree.taken, (Rules.earned(data.MemoryBook.entries)), id) == nil then
			table.insert(tree.taken, id)
			publish(player, tree)
		end
	end)

	Net.on("SkillTree.Reset", {
		check = function(_, extra)
			return extra == nil
		end,
		perSecond = 2,
	}, function(player)
		local data = PlayerData.get(player)
		-- An empty tree is refused, so a second press neither uses up the free reset nor pays again.
		if not data or fightEnds[player] or #data.SkillTree.taken == 0 then
			return
		end
		local tree: Rules.Saved = data.SkillTree
		local price = Rules.resetPrice(tree.freeUsed)
		-- Nothing from here on waits, so the gold and the nodes always go in the same save.
		if price > 0 and not Inventory.spendGold(player, price) then
			return
		end
		tree.freeUsed = true
		table.clear(tree.taken)
		publish(player, tree)
	end)
end

return SkillTree
