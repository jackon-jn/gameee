--!strict
-- Use a potion or food from the hotbar (docs/MVP-SPEC.md "Consumables"). The client names an item; the server checks
-- the character, the cooldown and ownership, spends one item, then applies the effect from Shared.Consumables.
-- A speed buff is the Humanoid attribute `SpeedBuff` (read by the client Movement system). An unidentified herb is
-- tasted: it names itself, and a poison one sets the player attribute `PoisonedUntil` ("Gathering"). The player
-- attributes `SpeedUntil` and `LuckUntil` (server time) are for the HUD's countdowns only; no check reads them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Consumables = require(ReplicatedStorage.Shared.Consumables)
local HerbData = require(ReplicatedStorage.Shared.HerbData)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local Herbs = require(script.Parent.Herbs)
local Inventory = require(script.Parent.Inventory)

local readyAt: { [Player]: number } = {} -- os.clock() when the next item may be used
local healToken: { [Player]: number } = {}
local speedToken: { [Player]: number } = {}
local luckToken: { [Player]: number } = {}
local poisonToken: { [Player]: number } = {}
local poisonSlow: { [Player]: number } = {} -- the speedToken of the poison's slow, so a cure leaves a later tonic alone

local function bump(tokens: { [Player]: number }, player: Player): number
	local n = (tokens[player] or 0) + 1
	tokens[player] = n
	return n
end

local function healOverTime(player: Player, hum: Humanoid, total: number, seconds: number)
	local token = bump(healToken, player)
	local character = player.Character
	local ticks = math.max(1, math.floor(seconds))
	task.spawn(function()
		for _ = 1, ticks do
			task.wait(1)
			if healToken[player] ~= token or player.Character ~= character or hum.Health <= 0 then
				return
			end
			hum.Health = math.min(hum.MaxHealth, hum.Health + total / ticks)
		end
	end)
end

local watched: { [Humanoid]: boolean } = setmetatable({} :: any, { __mode = "k" })

local function speedBuff(player: Player, hum: Humanoid, mult: number, seconds: number)
	local token = bump(speedToken, player)
	hum:SetAttribute("SpeedBuff", mult)
	-- a slow is the poison's, which has its own countdown
	player:SetAttribute("SpeedUntil", if mult > 1 then workspace:GetServerTimeNow() + seconds else nil)
	local function over()
		if speedToken[player] == token then
			hum:SetAttribute("SpeedBuff", nil)
			player:SetAttribute("SpeedUntil", nil)
		end
	end
	if not watched[hum] then -- one death hook per body, however many it drinks
		watched[hum] = true
		hum.Died:Once(function()
			player:SetAttribute("SpeedUntil", nil)
		end)
	end
	task.delay(seconds, over)
end

-- Takes health by setting it, never below 1, so poison never kills. Waystones sees the drop as damage and refuses
-- travel until it ends. Eaten again it starts over.
local function poison(player: Player, hum: Humanoid)
	local token = bump(poisonToken, player)
	local character = player.Character
	local rules = HerbData.POISON
	player:SetAttribute("PoisonedUntil", workspace:GetServerTimeNow() + rules.seconds)
	speedBuff(player, hum, rules.slow, rules.seconds)
	poisonSlow[player] = speedToken[player]
	task.spawn(function()
		for _ = 1, rules.seconds do
			task.wait(1)
			if poisonToken[player] ~= token then
				return
			end
			if player.Character ~= character or hum.Health <= 0 then
				break
			end
			local bite = hum.MaxHealth * rules.share / rules.seconds
			hum.Health = math.max(math.min(hum.Health, 1), hum.Health - bite)
		end
		player:SetAttribute("PoisonedUntil", nil)
	end)
end

local function cure(player: Player, hum: Humanoid)
	bump(poisonToken, player)
	player:SetAttribute("PoisonedUntil", nil)
	if speedToken[player] == poisonSlow[player] then
		bump(speedToken, player)
		hum:SetAttribute("SpeedBuff", nil)
	end
end

-- On the Player, not the Humanoid: a long meal outlives a respawn. The server's Fishing system reads it.
local function luckBuff(player: Player, luck: number, seconds: number)
	local token = bump(luckToken, player)
	player:SetAttribute("FishingLuck", luck)
	player:SetAttribute("LuckUntil", workspace:GetServerTimeNow() + seconds)
	task.delay(seconds, function()
		if luckToken[player] == token then
			player:SetAttribute("FishingLuck", nil)
			player:SetAttribute("LuckUntil", nil)
		end
	end)
end

local System = {}

function System.start()
	Net.declare("Consumables.Used")
	Net.on("Consumables.Use", {
		perSecond = 4,
		check = function(_, itemId)
			return type(itemId) == "string" and Consumables.EFFECTS[itemId] ~= nil
		end,
	}, function(player: Player, itemId: string)
		local effect = Consumables.EFFECTS[itemId]
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not effect or not hum or hum.Health <= 0 then
			return
		end
		if os.clock() < (readyAt[player] or 0) then
			return
		end
		local cures = effect.cure == true and player:GetAttribute("PoisonedUntil") ~= nil
		if effect.seconds == nil and not effect.taste and not cures and hum.Health >= hum.MaxHealth then
			return -- heal-only item at full health: nothing spent
		end
		if not Inventory.remove(player, itemId, 1) then
			return
		end
		local cooldown = Consumables.COOLDOWN
			* (if Limbs.read(player.Character, "LeftArm") == "Broken" then Limbs.ARM_COOLDOWN else 1)
		readyAt[player] = os.clock() + cooldown

		if cures then
			cure(player, hum)
		end

		local heal = effect.heal
		local species = if effect.taste then HerbData.speciesOf(itemId) else nil
		if species then
			Herbs.learn(player, species, "taste")
			if HerbData.SPECIES[species].poison then
				poison(player, hum)
			else
				heal = HerbData.RAW_HEAL
			end
		end
		if heal then
			local over = effect.healOver
			if over then
				healOverTime(player, hum, heal, over)
			else
				hum.Health = math.min(hum.MaxHealth, hum.Health + heal)
			end
		end
		if effect.speed and effect.seconds then
			speedBuff(player, hum, effect.speed, effect.seconds)
		end
		if effect.luck and effect.seconds then
			luckBuff(player, effect.luck, effect.seconds)
		end
		Net.fire("Consumables.Used", player, itemId, cooldown)
	end)

	-- Studio only: setting the workspace attribute DebugConsumables to true tops every player up to 3 of each (playtests).
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("DebugConsumables"):Connect(function()
			if workspace:GetAttribute("DebugConsumables") == true then
				for _, player in Players:GetPlayers() do
					for _, id in Consumables.ORDER do
						local short = 3 - Inventory.count(player, id)
						if short > 0 then
							Inventory.add(player, id, short)
						end
					end
				end
			end
		end)
	end

	Players.PlayerRemoving:Connect(function(player)
		readyAt[player] = nil
		healToken[player] = nil
		speedToken[player] = nil
		luckToken[player] = nil
		poisonToken[player] = nil
		poisonSlow[player] = nil
	end)
end

return System
