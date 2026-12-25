--!strict
-- While the Starfall weather runs, drops stars on a timer and lets players take the shards (docs/MVP-SPEC.md, Starfall).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local FIRST_DELAY = 20 -- seconds from the weather start to the first star
local GAP_MIN = 90
local GAP_MAX = 150
local WARN = 4 -- seconds between Starfall.Fall and the landing
local SHARD_SECONDS = 60
local TAKE_DISTANCE = 12 -- studs from the character to the shard
local FALLBACK_RADIUS = 40
local SHARD_LIFT = Vector3.new(0, 3, 0)

local rng = Random.new()
local token = 0 -- changes whenever the weather changes, so an old loop stops
local lastLanding: Instance? = nil
local takenBy: { [BasePart]: { [Player]: boolean } } = {}

local function weatherCentre(): Vector3
	local centre = CollectionService:GetTagged("WeatherCentre")[1]
	if centre and centre:IsA("BasePart") then
		return centre.Position
	elseif centre and centre:IsA("Model") then
		return centre:GetPivot().Position
	end
	return Vector3.zero
end

-- Returns the landing point and its label; never the same StarLanding twice in a row when there are others.
local function pickLanding(): (Vector3, string)
	local spots: { BasePart } = {}
	for _, spot in CollectionService:GetTagged("StarLanding") do
		if spot:IsA("BasePart") and (spot ~= lastLanding or #CollectionService:GetTagged("StarLanding") == 1) then
			table.insert(spots, spot)
		end
	end
	if #spots == 0 then
		local angle = rng:NextNumber(0, 2 * math.pi)
		local distance = FALLBACK_RADIUS * math.sqrt(rng:NextNumber())
		return weatherCentre() + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance), "the plaza"
	end
	local spot = spots[rng:NextInteger(1, #spots)]
	lastLanding = spot
	local label = spot:GetAttribute("Label")
	return spot.Position, if type(label) == "string" and label ~= "" then label else "the plaza"
end

local function refuse(player: Player, reason: string)
	Net.fire("Starfall.Taken", player, false, reason)
end

local function onTriggered(shard: BasePart, player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not shard.Parent or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return refuse(player, "You can't take it now")
	end
	local taken = takenBy[shard]
	if not taken or taken[player] then
		return refuse(player, "You already took a shard from this star")
	end
	if player:GetAttribute("StarShard") == true then
		return refuse(player, "You already hold a star shard")
	end
	if (root.Position - shard.Position).Magnitude > TAKE_DISTANCE then
		return refuse(player, "Too far away")
	end
	taken[player] = true
	player:SetAttribute("StarShard", true)
	Net.fire("Starfall.Taken", player, true, "Your next forge is Starforged")
end

local function placeShard(position: Vector3)
	local shard = Instance.new("Part")
	shard.Name = "StarShard"
	shard.Size = Vector3.new(1.2, 3.5, 1.2)
	shard.Material = Enum.Material.Neon
	shard.Color = Color3.fromRGB(196, 170, 255)
	shard.Anchored = true
	shard.CanCollide = false
	shard.CanQuery = true
	shard.CanTouch = false
	shard.CFrame = CFrame.new(position + SHARD_LIFT) * CFrame.Angles(math.rad(20), math.rad(35), math.rad(15))
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Take a star shard"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = shard
	takenBy[shard] = {}
	prompt.Triggered:Connect(function(player)
		onTriggered(shard, player)
	end)
	shard.Destroying:Connect(function()
		takenBy[shard] = nil
	end)
	CollectionService:AddTag(shard, "StarShard")
	shard.Parent = workspace
	task.delay(SHARD_SECONDS, function()
		shard:Destroy()
	end)
end

local function run(mine: number)
	task.wait(FIRST_DELAY)
	while token == mine do
		local position, label = pickLanding()
		Net.fireAll("Starfall.Fall", position, workspace:GetServerTimeNow() + WARN, label)
		task.delay(WARN, function()
			if token == mine then
				placeShard(position)
			end
		end)
		task.wait(rng:NextNumber(GAP_MIN, GAP_MAX))
	end
end

local Starfall = {}

function Starfall.start()
	Net.declare("Starfall.Fall")
	Net.declare("Starfall.Taken")
	Players.PlayerRemoving:Connect(function(player)
		for _, taken in takenBy do
			taken[player] = nil
		end
	end)
	local function onWeather()
		token += 1
		if workspace:GetAttribute("Weather") == "Starfall" then
			task.spawn(run, token)
		end
	end
	workspace:GetAttributeChangedSignal("Weather"):Connect(onWeather)
	onWeather()
end

return Starfall
