--!strict
-- Hidden runes: a server prompt on each, per-player session records, RunesFound and RuneAura (docs/MVP-SPEC.md, Secrets).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LightingPresetConfig = require(ReplicatedStorage.Shared.LightingPresetConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)

local TOTAL = 7
local READ_DISTANCE = 10 -- studs the server accepts
local PROMPT_DISTANCE = 8
local GOLDEN_FROM = LightingPresetConfig.GOLDEN_FROM -- GoldenHour runes wake with the golden light
local GOLDEN_TO = 18 -- and stay awake until the sun is nearly down
local DARK_HINT = "The rune is dark. It wakes in the evening light."
local READ_HINT = "You have read this rune."

local found: { [Player]: { [number]: boolean } } = {}

local function goldenHourNow(): boolean
	local start = workspace:GetAttribute("CycleStart")
	if type(start) ~= "number" then
		return false
	end
	local clockTime = WorldClock.phaseAt(workspace:GetServerTimeNow() - start)
	return clockTime >= GOLDEN_FROM and clockTime <= GOLDEN_TO
end

local function onTriggered(rune: BasePart, player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local mine = found[player]
	local index = rune:GetAttribute("Index")
	if not mine or not rune.Parent or not root or not root:IsA("BasePart") then
		return
	end
	if not humanoid or humanoid.Health <= 0 or (root.Position - rune.Position).Magnitude > READ_DISTANCE then
		return
	end
	if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > TOTAL then
		return
	end
	if mine[index] then
		Net.fire("Secrets.Hint", player, READ_HINT)
		return
	end
	if rune:GetAttribute("GoldenHour") == true and not goldenHourNow() then
		Net.fire("Secrets.Hint", player, DARK_HINT)
		return
	end
	mine[index] = true
	local count = 0
	for _ in mine do
		count += 1
	end
	player:SetAttribute("RunesFound", count)
	if count >= TOTAL then
		player:SetAttribute("RuneAura", true)
	end
	Net.fire("Secrets.Rune", player, index, count, TOTAL)
end

local function decorate(rune: Instance)
	if not rune:IsA("BasePart") or rune:FindFirstChild("ReadPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "ReadPrompt"
	prompt.ActionText = "Read the rune"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = rune
	prompt.Triggered:Connect(function(player)
		onTriggered(rune, player)
	end)
end

local function track(player: Player)
	found[player] = {}
	player:SetAttribute("RunesFound", 0)
end

local Secrets = {}

function Secrets.start()
	Net.declare("Secrets.Rune")
	Net.declare("Secrets.Hint")
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		found[player] = nil
	end)
	for _, rune in CollectionService:GetTagged("HiddenRune") do
		decorate(rune)
	end
	CollectionService:GetInstanceAddedSignal("HiddenRune"):Connect(decorate)
end

return Secrets
