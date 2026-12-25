--!strict
-- The big bell: a server prompt with a server-wide and per-player cooldown, announced to everyone (docs/MVP-SPEC.md, Playground).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local RING_COOLDOWN = 8 -- seconds, for the whole server and for each player
local PROMPT_DISTANCE = 10
local RING_DISTANCE = 16 -- studs the server accepts (prompt distance plus slack for lag)

local lastRingAll = -math.huge
local lastRingBy: { [Player]: number } = {}

local function pivotPosition(bell: Instance): Vector3?
	if bell:IsA("BasePart") then
		return bell.Position
	elseif bell:IsA("Model") then
		return bell:GetPivot().Position
	end
	return nil
end

local function onTriggered(bell: Instance, player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local position = pivotPosition(bell)
	if not bell.Parent or not position or not root or not root:IsA("BasePart") then
		return
	end
	if not humanoid or humanoid.Health <= 0 or (root.Position - position).Magnitude > RING_DISTANCE then
		return
	end
	local now = os.clock()
	if now - lastRingAll < RING_COOLDOWN or now - (lastRingBy[player] or -math.huge) < RING_COOLDOWN then
		return
	end
	lastRingAll = now
	lastRingBy[player] = now
	Net.fireAll("Playground.Bell", bell, player.DisplayName)
end

local function decorate(bell: Instance)
	if not (bell:IsA("BasePart") or bell:IsA("Model")) or bell:FindFirstChild("RingPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "RingPrompt"
	prompt.ActionText = "Ring the bell"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = bell
	prompt.Triggered:Connect(function(player)
		onTriggered(bell, player)
	end)
end

local Playground = {}

function Playground.start()
	Net.declare("Playground.Bell")
	Players.PlayerRemoving:Connect(function(player)
		lastRingBy[player] = nil
	end)
	for _, bell in CollectionService:GetTagged("BigBell") do
		decorate(bell)
	end
	CollectionService:GetInstanceAddedSignal("BigBell"):Connect(decorate)
end

return Playground
