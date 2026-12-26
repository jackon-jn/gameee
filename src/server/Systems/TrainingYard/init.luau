--!strict
-- Keeps training dummies alive, measures DPS, and runs the counter dummy's telegraphed attack.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Harm = require(script.Parent.Combat.Harm)
local JustDodge = require(script.Parent.JustDodge)
local Net = require(ReplicatedStorage.Shared.Net)

local DUMMY_HEALTH = 5000
local REFILL_FRACTION = 0.1
local REFILL_IDLE = 4 -- seconds without damage before a refill
local DPS_WINDOW = 5
local COUNTER_PERIOD = 6
local COUNTER_RANGE = 30
local TELEGRAPH_RADIUS = 10
local TELEGRAPH_TIME = 1.2
local COUNTER_DAMAGE = 12
local DPS_TICK = 0.5
local COUNTER_FLOOR = 0.25 -- the counter never takes a player below this share of MaxHealth

local watched: { [Model]: boolean } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function rootOf(model: Model): BasePart?
	local root = model:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Players whose character is within `radius` studs of `center`, with their humanoid.
local function playersNear(center: Vector3, radius: number): { [Player]: Model }
	local found = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			if (root.Position - center).Magnitude <= radius then
				found[player] = character
			end
		end
	end
	return found
end

local function hitPlayer(dummy: Model, player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local damage = math.min(COUNTER_DAMAGE, humanoid.Health - COUNTER_FLOOR * humanoid.MaxHealth)
	if damage <= 0 then
		return
	end
	local before = character:GetAttribute("Guard")
	if Harm.deal(dummy, character, damage, "weapon") <= 0 then
		local guard = character:GetAttribute("Guard") -- "kind|seq": only a new one tells of this blow
		local parried = guard ~= before and type(guard) == "string" and string.sub(guard, 1, 6) == "parry|"
		Net.fire("TrainingYard.Dodged", player, if parried then "Parry" else "Dodge") -- else blocked or shielded
	end
end

local function runCounter(dummy: Model)
	local nextAt = now() + COUNTER_PERIOD
	while dummy:IsDescendantOf(workspace) do
		task.wait(math.max(0, nextAt - now()))
		nextAt += COUNTER_PERIOD -- start to start, not wait plus telegraph
		local root = rootOf(dummy)
		if not root or next(playersNear(root.Position, COUNTER_RANGE)) == nil then
			continue
		end
		local strikeAt = now() + TELEGRAPH_TIME
		dummy:SetAttribute("TelegraphRadius", TELEGRAPH_RADIUS)
		dummy:SetAttribute("TelegraphAt", strikeAt)
		local inside = playersNear(root.Position, TELEGRAPH_RADIUS)
		local judgeDodges = JustDodge.watch(TELEGRAPH_TIME, function(p)
			return (p - (rootOf(dummy) or root).Position).Magnitude <= TELEGRAPH_RADIUS
		end)
		task.wait(math.max(0, strikeAt - now()))
		if not dummy:IsDescendantOf(workspace) then
			break
		end
		local center = (rootOf(dummy) or root).Position
		local hit = playersNear(center, TELEGRAPH_RADIUS)
		for player, character in hit do
			hitPlayer(dummy, player, character)
		end
		judgeDodges()
		for player in inside do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not hit[player] and player.Parent == Players and humanoid and humanoid.Health > 0 then
				Net.fire("TrainingYard.Dodged", player, "Dodge")
			end
		end
	end
end

local function setup(instance: Instance)
	if not instance:IsA("Model") or watched[instance] then
		return
	end
	local humanoid = instance:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	watched[instance] = true
	humanoid.MaxHealth = DUMMY_HEALTH
	humanoid.Health = DUMMY_HEALTH
	humanoid.BreakJointsOnDeath = false
	for _, part in instance:GetDescendants() do
		if part:IsA("BasePart") and not part.Anchored and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(nil)
		end
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)

	local drops: { { at: number, amount: number } } = {}
	local lastHealth = humanoid.Health
	local lastHitAt = 0
	humanoid.HealthChanged:Connect(function(health)
		local drop = lastHealth - health
		lastHealth = health
		if drop > 0 then
			lastHitAt = now()
			table.insert(drops, { at = lastHitAt, amount = drop })
			instance:SetAttribute("LastHitAt", lastHitAt)
		end
		if health < humanoid.MaxHealth * REFILL_FRACTION then
			humanoid.Health = humanoid.MaxHealth
		end
	end)

	task.spawn(function()
		while instance:IsDescendantOf(workspace) do
			task.wait(DPS_TICK)
			local t = now()
			local total = 0
			local kept = {}
			for _, drop in drops do
				if t - drop.at <= DPS_WINDOW then
					total += drop.amount
					table.insert(kept, drop)
				end
			end
			drops = kept
			instance:SetAttribute("Dps", math.floor(total / DPS_WINDOW + 0.5))
			if lastHitAt > 0 and t - lastHitAt >= REFILL_IDLE and humanoid.Health < humanoid.MaxHealth then
				humanoid.Health = humanoid.MaxHealth
			end
		end
		watched[instance] = nil
	end)

	if instance:GetAttribute("Counter") == true then
		task.spawn(runCounter, instance)
	end
end

local TrainingYard = {}

function TrainingYard.start()
	Net.declare("TrainingYard.Dodged")
	CollectionService:GetInstanceAddedSignal("TrainingDummy"):Connect(setup)
	for _, instance in CollectionService:GetTagged("TrainingDummy") do
		setup(instance)
	end
end

return TrainingYard
