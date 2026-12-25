--!strict
-- Personal loot (docs/MVP-SPEC.md "Personal loot"): a drop belongs to one player. The server pays it at once, so a
-- crash or a leave loses nothing, and tells only that player where it lies: they alone see its glow pillar and walk
-- over it to collect the toast. When the wallet or a stack is full the drop stays unpaid, and is paid when its owner
-- takes it from within TAKE_RANGE or when a later retry succeeds; an unpaid drop is lost if its owner leaves first.
-- Nobody else can see or take it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.WorldEventConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local BodyGear = require(script.Parent.BodyGear)
local Inventory = require(script.Parent.Inventory)

export type Grant = { gold: number?, items: { [string]: number }? }
type Drop = { owner: Player, at: Vector3, grant: Grant, paid: boolean, expires: number }

local drops: { [string]: Drop } = {}
local openCount: { [Player]: number } = {}
local serial = 0
local NO_ITEMS: { [string]: number } = {}

local Loot = {}

local function label(grant: Grant): (string, string)
	local parts: { string } = {}
	local rarity = "gold"
	if grant.gold and grant.gold > 0 then
		table.insert(parts, `{grant.gold} gold`)
	end
	for id, count in grant.items or NO_ITEMS do
		local item = Items[id]
		local name = if item then item.name else id
		table.insert(parts, if count > 1 then `{count} x {name}` else name)
		if item and item.kind == "Trophy" then
			rarity = "rare"
		elseif rarity == "gold" then
			rarity = "uncommon"
		end
	end
	return table.concat(parts, ", "), rarity
end

-- Pays a whole grant or nothing: false when the wallet or a stack is full.
local function pay(player: Player, grant: Grant): boolean
	local added: { [string]: number } = {}
	local function undo()
		for id, count in added do
			Inventory.remove(player, id, count)
		end
	end
	for id, count in grant.items or NO_ITEMS do
		if not Inventory.add(player, id, count) then
			undo()
			return false
		end
		added[id] = count
	end
	if grant.gold and grant.gold > 0 and not BodyGear.winGold(player, grant.gold) then
		undo()
		return false
	end
	return true
end

local function close(id: string, drop: Drop)
	drops[id] = nil
	openCount[drop.owner] = math.max((openCount[drop.owner] or 1) - 1, 0)
	Net.fire("Loot.Taken", drop.owner, id, true)
end

-- Pays `grant` to `player` and shows it as their own drop at `at`. Past MAX_OPEN shown drops a paid grant shows no
-- pillar; an unpaid one is always kept.
function Loot.drop(player: Player, at: Vector3, grant: Grant)
	if not player.Parent then
		return
	end
	local paid = pay(player, grant)
	if paid and (openCount[player] or 0) >= C.MAX_OPEN then
		return
	end
	serial += 1
	local id = `L{serial}`
	drops[id] = { owner = player, at = at, grant = grant, paid = paid, expires = os.clock() + C.TTL }
	openCount[player] = (openCount[player] or 0) + 1
	local text, rarity = label(grant)
	Net.fire("Loot.Show", player, id, at, text, rarity)
end

function Loot.start()
	Net.declare("Loot.Show")
	Net.declare("Loot.Taken")
	Net.on("Loot.Take", {
		check = function(_player, id)
			return type(id) == "string" and #id <= 16
		end,
		perSecond = 6,
	}, function(player, id: string)
		local drop = drops[id]
		if not drop or drop.owner ~= player then
			return -- someone else's drop, or gone: nothing happens
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			return
		end
		if (root.Position - drop.at).Magnitude > C.TAKE_RANGE + 4 then
			return -- a little slack for the root moving between the client's check and this one
		end
		if drop.paid or pay(player, drop.grant) then
			close(id, drop)
		else
			Net.fire("Loot.Taken", player, id, false) -- still full: the drop stays
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		for id, drop in drops do
			if drop.owner == player then
				drops[id] = nil
			end
		end
		openCount[player] = nil
	end)

	-- a shown drop goes after TTL; an unpaid one is tried again and kept while the bag stays full
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for id, drop in drops do
				if now >= drop.expires then
					if drop.paid or pay(drop.owner, drop.grant) then
						close(id, drop)
					else
						drop.expires = now + C.TTL
					end
				end
			end
		end
	end)
end

return Loot
