--!strict
-- The apothecary who sells the first-aid kit (docs/MVP-SPEC.md "Limb injuries", First aid): stands on the NPC_Anchor
-- whose Role is Potions, with one held Buy prompt. The server checks range, room and gold before it takes gold.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Parent.Inventory)
local Reputation = require(script.Parent.Parent.Reputation)
local Townsfolk = require(script.Parent.Parent.Townsfolk)

local LOOK = {
	name = "Maren",
	title = "the Apothecary",
	skin = Color3.fromRGB(214, 172, 138),
	shirt = Color3.fromRGB(74, 98, 70),
	trousers = Color3.fromRGB(62, 52, 46),
}
local COOLDOWN = 0.5 -- seconds between two purchases

local Apothecary = {}

local function buy(player: Player): string
	for item in Limbs.KIT do
		if Inventory.count(player, item) + Limbs.KIT[item] > Inventory.MAX_STACK then
			return "full"
		end
	end
	local price = Reputation.price(player, Limbs.KIT_PRICE, nil, true)
	if not price or not Inventory.spendGold(player, price) then
		return "gold"
	end
	for item, n in Limbs.KIT do
		Inventory.add(player, item, n)
	end
	return "bought"
end

local function open(anchor: Instance)
	if not anchor:IsA("BasePart") or anchor:GetAttribute("Role") ~= "Potions" then
		return
	end
	local model, root = Townsfolk.figure(anchor, LOOK)
	if not model or not root then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = `Buy first-aid kit ({Limbs.KIT_PRICE} gold)`
	prompt.ObjectText = `{LOOK.name} {LOOK.title}`
	prompt.HoldDuration = Limbs.KIT_HOLD
	prompt.MaxActivationDistance = Limbs.SHOP_RANGE
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("FirstAidKit", true) -- each client writes its own price on it
	prompt.Parent = root
	local last: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
	prompt.Triggered:Connect(function(player)
		local char = player.Character
		local at = char and char:FindFirstChild("HumanoidRootPart")
		if
			not at
			or not at:IsA("BasePart")
			or (at.Position - root.Position).Magnitude > Limbs.SHOP_RANGE * 1.5
			or os.clock() - (last[player] or -math.huge) < COOLDOWN
		then
			return
		end
		last[player] = os.clock()
		Net.fire("Limbs.Shop", player, buy(player))
	end)
	model.Parent = workspace
end

function Apothecary.start()
	for _, anchor in CollectionService:GetTagged("NPC_Anchor") do
		open(anchor)
	end
end

return Apothecary
