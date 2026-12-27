--!strict
-- Dropping an item from the Bag (docs/MVP-SPEC.md "Inventory"): one piece a press leaves the inventory first, then
-- lies in a small sack beside the player. Only the one who dropped it can pick it up, so a drop is never a trade.
-- A sack lasts a minute; pieces of the same item dropped close together share one. It is picked up at its prompt or by
-- walking over it: on a small phone the hotbar covers the ground at the player's feet, and the prompt with it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)

local ASIDE = 3 -- studs to the player's right: the Bag turns them round, so a sack in front ends up behind them
local ASIDE_DOWN = 6 -- studs below the root part, about 3 below the feet: ground lower than that is a ledge
local DROP_DOWN = 14 -- studs below the root part to look for ground under the player
local SHARE_WITHIN = 8 -- studs
local LASTS = 60 -- seconds
local MAX_SACKS = 10 -- a player
local SETTLE = 1.5 -- seconds after a drop before walking over the sack picks it up
local TAG = "DroppedItem" -- with the attribute Owner (UserId): the client hides the prompt from everyone else

type Change = (player: Player, itemId: string, n: number) -> boolean
type Sack = { part: Part, prompt: ProximityPrompt, itemId: string, count: number, filledAt: number, expiry: thread? }

local Drops = {}

local sacks: { [Player]: { Sack } } = {}
local folder: Folder

-- The ground beside the character, or under them when a wall or a drop is there.
local function groundFor(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local aside = root.CFrame.RightVector * ASIDE
	local hit = if workspace:Raycast(root.Position, aside, params)
		then nil
		else workspace:Raycast(root.Position + aside, Vector3.yAxis * -ASIDE_DOWN, params)
	hit = hit or workspace:Raycast(root.Position, Vector3.yAxis * -DROP_DOWN, params)
	return hit and hit.Position
end

local function discard(owned: { Sack }, sack: Sack)
	local at = table.find(owned, sack)
	if at then
		table.remove(owned, at)
	end
	sack.part:Destroy()
end

local function refresh(owned: { Sack }, sack: Sack)
	sack.prompt.ObjectText = `{Items[sack.itemId].name} x{sack.count}`
	if sack.expiry then
		task.cancel(sack.expiry)
	end
	sack.expiry = task.delay(LASTS, discard, owned, sack)
end

local function makeSack(player: Player, itemId: string, at: Vector3): Sack
	local part = Instance.new("Part")
	part.Name = "DroppedItem"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * 1.3
	part.Material = Enum.Material.Fabric
	part.Color = Color3.fromRGB(150, 116, 76)
	part.Anchored = true
	part.CanCollide = false
	part.Position = at + Vector3.yAxis * 0.5
	part:SetAttribute("Owner", player.UserId)
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Pick up"
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = SHARE_WITHIN
	prompt.Parent = part
	part:AddTag(TAG)
	part.Parent = folder
	return { part = part, prompt = prompt, itemId = itemId, count = 0, filledAt = 0 }
end

-- `add` and `remove` are Inventory's own: this module never touches saved data.
function Drops.start(add: Change, remove: Change, locked: (Player, string) -> boolean)
	folder = Instance.new("Folder")
	folder.Name = "DroppedItems"
	folder.Parent = workspace

	Net.on("Inventory.Drop", {
		perSecond = 4,
		check = function(_, itemId)
			return type(itemId) == "string" and Items[itemId] ~= nil
		end,
	}, function(player: Player, itemId: string)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local at = if character and humanoid and humanoid.Health > 0 then groundFor(character) else nil
		if not at or not player:IsDescendantOf(Players) then
			return
		end
		local owned: { Sack } = sacks[player] or {}
		sacks[player] = owned
		local sack: Sack? = nil
		for _, other in owned do
			if other.itemId == itemId and (other.part.Position - at).Magnitude <= SHARE_WITHIN then
				sack = other
				break
			end
		end
		if locked(player, itemId) or (not sack and #owned >= MAX_SACKS) or not remove(player, itemId, 1) then
			return
		end
		if not sack then
			local made = makeSack(player, itemId, at)
			table.insert(owned, made)
			local function pickUp(by: Player?)
				-- `add` refuses a full stack: the sack then keeps what is in it.
				if by == player and made.count > 0 and add(player, itemId, made.count) then
					made.count = 0
					if made.expiry then
						task.cancel(made.expiry)
					end
					discard(owned, made)
				end
			end
			made.prompt.Triggered:Connect(pickUp)
			made.part.Touched:Connect(function(hit: BasePart)
				if hit.Parent and os.clock() - made.filledAt > SETTLE then
					pickUp(Players:GetPlayerFromCharacter(hit.Parent))
				end
			end)
			sack = made
		end
		local filled = sack :: Sack
		filled.count += 1
		filled.filledAt = os.clock()
		refresh(owned, filled)
	end)

	Players.PlayerRemoving:Connect(function(player)
		local owned: { Sack } = sacks[player] or {}
		for _, sack in owned do
			if sack.expiry then
				task.cancel(sack.expiry)
			end
			sack.part:Destroy()
		end
		sacks[player] = nil
	end)
end

return Drops
