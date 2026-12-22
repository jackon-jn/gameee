--!strict
-- Sea chests on the Southern Sea islands and the chests of the two realms (Realms.CHESTS): each SeaChest model's
-- prompt pays its gold once per player, saved under "SeaTreasure"; the Player attribute SeaChests lists the opened ids (docs/MVP-SPEC.md "Sea chests").
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Realms = require(ReplicatedStorage.Shared.Realms)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)

PlayerData.register("SeaTreasure", { opened = {} })

local GOLD: { [string]: number } = {} -- by chest id
for _, chest in SeaLayout.CHESTS do
	GOLD[chest.id] = chest.gold
end
for _, chest in Realms.CHESTS do
	GOLD[chest.id] = chest.gold
end

local function publish(player: Player, opened: { [string]: boolean })
	local ids = {}
	for id in opened do
		table.insert(ids, id)
	end
	table.sort(ids)
	player:SetAttribute("SeaChests", table.concat(ids, ","))
end

local function onTriggered(model: Model, player: Player)
	local chestId = model:GetAttribute("ChestId")
	local gold = if type(chestId) == "string" then GOLD[chestId] else nil
	local data = PlayerData.get(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not gold or not data or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	if (root.Position - model:GetPivot().Position).Magnitude > SeaLayout.CHEST_RANGE then
		return
	end
	local opened = data.SeaTreasure.opened
	if opened[chestId] or not Inventory.addGold(player, gold) then
		return
	end
	opened[chestId] = true
	publish(player, opened)
end

local function bind(model: Instance)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt and model:IsA("Model") then
		prompt.Triggered:Connect(function(player)
			onTriggered(model, player)
		end)
	end
end

local SeaTreasure = {}

function SeaTreasure.start()
	PlayerData.onLoaded(function(player, data)
		for id in data.SeaTreasure.opened do
			if not GOLD[id] then
				data.SeaTreasure.opened[id] = nil -- a chest the map no longer has
			end
		end
		publish(player, data.SeaTreasure.opened)
	end)
	for _, model in CollectionService:GetTagged("SeaChest") do
		bind(model)
	end
	CollectionService:GetInstanceAddedSignal("SeaChest"):Connect(bind)
end

return SeaTreasure
