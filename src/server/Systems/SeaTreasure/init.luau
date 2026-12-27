--!strict
-- Sea chests on the Southern Sea islands, the chests of the two realms (Realms.CHESTS), of the plateau and of the
-- special places (SiteChests), and the wild-site chests (WorldEventConfig.chestId): each SeaChest model's prompt pays once per player, saved under "SeaTreasure"; the Player
-- attribute SeaChests lists the opened ids (docs/MVP-SPEC.md "Sea chests"). A sea or realm chest pays its gold; a
-- wild-site chest leaves a personal drop (Loot) of its gold and one LOOT roll, kept until there is room for it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlateauLayout = require(ReplicatedStorage.Shared.PlateauLayout)
local Realms = require(ReplicatedStorage.Shared.Realms)
local SeaLayout = require(ReplicatedStorage.Shared.SeaLayout)
local SiteChests = require(ReplicatedStorage.Shared.SiteChests)
local WorldEventConfig = require(ReplicatedStorage.Shared.WorldEventConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Inventory = require(script.Parent.Inventory)
local Loot = require(script.Parent.Loot)
local PlayerData = require(script.Parent.PlayerData)

PlayerData.register("SeaTreasure", { opened = {} })

local GOLD: { [string]: number } = {} -- by chest id
for _, chest in SeaLayout.CHESTS do
	GOLD[chest.id] = chest.gold
end
for _, chest in Realms.CHESTS do
	GOLD[chest.id] = chest.gold
end
for _, chest in PlateauLayout.CHESTS do
	GOLD[chest.id] = chest.gold
end
for _, chest in SiteChests do
	GOLD[chest.id] = chest.gold
end
local WILD: { [string]: boolean } = {} -- chest ids that pay through Loot
for _, site in WorldLayout.WILD_SITES do
	if not site.beacon then
		local id = WorldEventConfig.chestId(site.id)
		GOLD[id] = WorldEventConfig.chestGold(site.tier)
		WILD[id] = true
	end
end

local function publish(player: Player, opened: { [string]: boolean })
	local ids = {}
	for id in opened do
		table.insert(ids, id)
	end
	table.sort(ids)
	player:SetAttribute("SeaChests", table.concat(ids, ","))
	player:SetAttribute("SharkUnlocked", opened[SeaLayout.SHARK_CHEST])
end

local function onTriggered(model: Model, player: Player)
	local raw = model:GetAttribute("ChestId")
	local chestId = if type(raw) == "string" then raw else ""
	local gold = GOLD[chestId]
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
	if opened[chestId] then
		return
	end
	if WILD[chestId] then
		opened[chestId] = true
		Loot.drop(player, model:GetPivot().Position + Vector3.new(0, 1, 0), {
			gold = gold,
			items = { [WorldEventConfig.roll(math.random())] = 1 },
		})
	elseif Inventory.addGold(player, gold) then
		opened[chestId] = true
	else
		return
	end
	publish(player, opened)
end

local function bind(model: Instance)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt and model:IsA("Model") then
		prompt.KeyboardKeyCode = Enum.KeyCode.T -- the map builder's older chests carry E
		prompt.Triggered:Connect(function(player)
			onTriggered(model, player)
		end)
	end
end

local SeaTreasure = {}

function SeaTreasure.start()
	PlayerData.onLoaded(function(player, data)
		-- unknown ids stay: a server of an older version must not forget a newer chest, or it would pay twice
		publish(player, data.SeaTreasure.opened)
	end)
	for _, model in CollectionService:GetTagged("SeaChest") do
		bind(model)
	end
	CollectionService:GetInstanceAddedSignal("SeaChest"):Connect(bind)
end

return SeaTreasure
