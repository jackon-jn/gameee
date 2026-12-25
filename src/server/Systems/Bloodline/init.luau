--!strict
-- Bloodlines (saved key "Bloodline" {id, at, spins, locked}; docs/spec/SYSTEMS.md): rolled in the tome menu
-- (`Bloodline.Roll`) or at the Bloodline Shrine. A roll uses a free spin first, then gold. The server rolls, charges,
-- locks and applies the passive's health; the client only asks and shows.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local BodyGear = require(ReplicatedStorage.Shared.BodyGear)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local Funnel = require(script.Parent.Funnel)

local PROMPT_RANGE = 24 -- studs from the altar part the server accepts a prompt use
local USE_GAP = 1 -- seconds between two prompt uses per player

local Bloodline = {}

PlayerData.register("Bloodline", { id = "", at = 0, spins = Bloodlines.START_SPINS, locked = false })
Net.declare("Bloodline.Revealed")
Net.declare("Bloodline.Refused")

local rng = Random.new()
local lastUse: { [Player]: number } = {}
local rolledListeners: { (Player, string) -> () } = {}

-- The player's bloodline id, or nil before the first roll.
function Bloodline.get(player: Player): string?
	local data = PlayerData.get(player)
	local id = if data then data.Bloodline.id else ""
	return if Bloodlines.get(id) then id else nil
end

-- Runs fn(player, id) whenever a bloodline is rolled or loaded from a save.
function Bloodline.onRolled(fn: (Player, string) -> ())
	table.insert(rolledListeners, fn)
end

-- The attributes the client reads; Bloodline last, because the menu takes its change as the roll's result.
local function announce(player: Player, data: any, id: string)
	player:SetAttribute("BloodlineSpins", data.Bloodline.spins)
	player:SetAttribute("BloodlineLocked", data.Bloodline.locked)
	player:SetAttribute("Bloodline", id)
	for _, fn in rolledListeners do
		task.spawn(fn, player, id)
	end
end

-- Max health = the rig's own plus the passive's and the worn body gear's; a hurt player keeps the same share of it.
local function applyHealth(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local base = humanoid:GetAttribute("BaseMaxHealth")
	if type(base) ~= "number" then
		base = humanoid.MaxHealth
		humanoid:SetAttribute("BaseMaxHealth", base)
	end
	local line = Bloodlines.get(Bloodline.get(player))
	local share = humanoid.Health / math.max(humanoid.MaxHealth, 1)
	local gear = player:GetAttribute(BodyGear.HEALTH_ATTRIBUTE)
	humanoid.MaxHealth = (base :: number)
		+ (if line then line.health else 0)
		+ (if type(gear) == "number" then gear else 0)
	if share > 0 then
		humanoid.Health = share * humanoid.MaxHealth
	end
end

-- One roll: refuses a locked bloodline, takes a free spin or (only when `payGold`) the price, then rolls a new one
-- (never the current one). Nothing here yields, so the charge and the result always land in the save together.
local function tryRoll(player: Player, data: any, payGold: boolean)
	local saved = data.Bloodline
	local current = Bloodline.get(player)
	if current and saved.locked then
		Net.fire("Bloodline.Refused", player, "locked")
		return
	end
	if saved.spins > 0 then
		saved.spins -= 1
	elseif current and not (payGold and Inventory.spendGold(player, Bloodlines.REROLL_COST)) then
		Net.fire("Bloodline.Refused", player, "gold")
		return
	end
	local id = Bloodlines.pick(rng:NextNumber(), current)
	local line = Bloodlines.get(id) :: Bloodlines.Bloodline
	saved.id = id
	saved.at = os.time()
	saved.locked = Bloodlines.RARITIES[line.rarity].rank >= Bloodlines.GUARD_RANK
	Net.fire("Bloodline.Revealed", player, id, current == nil)
	Funnel.log(player, "Bloodline") -- logged once per player per session
	announce(player, data, id)
	applyHealth(player)
end

local function partOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	return if inst:IsA("Model") then inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true) else nil
end

local function onTriggered(altar: BasePart, player: Player)
	local data = PlayerData.get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not data or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	if (root.Position - altar.Position).Magnitude > PROMPT_RANGE then
		return
	end
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < USE_GAP then
		return
	end
	lastUse[player] = now

	tryRoll(player, data, true)
end

local function setup(inst: Instance)
	local altar = partOf(inst)
	if not altar or altar:FindFirstChild("BloodlinePrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "BloodlinePrompt"
	prompt.ActionText = "Reroll bloodline"
	prompt.ObjectText = `{Bloodlines.REROLL_COST} gold`
	prompt.HoldDuration = 1.5 -- holding is the confirm for a paid roll
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = altar
	prompt.Triggered:Connect(function(player)
		onTriggered(altar, player)
	end)
end

function Bloodline.start()
	PlayerData.onLoaded(function(player, data)
		local id = data.Bloodline.id
		if Bloodlines.get(id) then
			announce(player, data, id)
			applyHealth(player)
		else
			player:SetAttribute("BloodlineSpins", data.Bloodline.spins)
			player:SetAttribute("Bloodline", "") -- loaded, none yet: the menu offers the first roll
		end
	end)
	-- A roll from the menu. `seen` is the bloodline the player was looking at when they confirmed: a second click or a
	-- late packet names the old one and is dropped, so it can never overwrite the new result.
	Net.on("Bloodline.Roll", {
		check = function(_player, ...)
			local seen, payGold = ...
			return select("#", ...) == 2
				and type(payGold) == "boolean"
				and (seen == "" or (type(seen) == "string" and Bloodlines.get(seen) ~= nil))
		end,
		perSecond = 2,
	}, function(player, seen, payGold)
		local data = PlayerData.get(player)
		if data and (Bloodline.get(player) or "") == seen then
			tryRoll(player, data, payGold)
		end
	end)
	Net.on("Bloodline.Lock", {
		check = function(_player, ...)
			return select("#", ...) == 1 and type((...)) == "boolean"
		end,
		perSecond = 4,
	}, function(player, locked)
		local data = PlayerData.get(player)
		if data and Bloodline.get(player) then
			data.Bloodline.locked = locked
			player:SetAttribute("BloodlineLocked", locked)
		end
	end)
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			applyHealth(player)
		end)
		player:GetAttributeChangedSignal(BodyGear.HEALTH_ATTRIBUTE):Connect(function()
			applyHealth(player)
		end)
		applyHealth(player)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
	CollectionService:GetInstanceAddedSignal("BloodlineShrine"):Connect(setup)
	for _, inst in CollectionService:GetTagged("BloodlineShrine") do
		setup(inst)
	end
end

return Bloodline
