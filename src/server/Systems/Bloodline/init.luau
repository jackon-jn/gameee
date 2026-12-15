--!strict
-- Bloodline Shrine: the first prompt use rolls a bloodline, later uses reroll it after a cooldown (saved key
-- "Bloodline" {id, at}; docs/spec/SYSTEMS.md). The server rolls and checks the time; the client only shows the result.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)

local PROMPT_RANGE = 24 -- studs from the altar part the server accepts a prompt use
local USE_GAP = 1 -- seconds between two prompt uses per player

local Bloodline = {}

PlayerData.register("Bloodline", { id = "", at = 0 })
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

local function announce(player: Player, id: string)
	player:SetAttribute("Bloodline", id)
	for _, fn in rolledListeners do
		task.spawn(fn, player, id)
	end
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

	local state = data.Bloodline
	local current = Bloodline.get(player)
	local left = if current then Bloodlines.cooldownLeft(state.at, os.time()) else 0
	if left > 0 then
		Net.fire("Bloodline.Refused", player, math.ceil(left))
		return
	end
	local id = Bloodlines.pick(rng:NextNumber(), current)
	state.id = id
	state.at = os.time()
	Net.fire("Bloodline.Revealed", player, id, current == nil)
	announce(player, id)
end

local function setup(inst: Instance)
	local altar = partOf(inst)
	if not altar or altar:FindFirstChild("BloodlinePrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BloodlinePrompt"
	prompt.ActionText = "Awaken bloodline"
	prompt.ObjectText = "Bloodline Shrine"
	prompt.HoldDuration = 0.5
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
			announce(player, id)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end)
	CollectionService:GetInstanceAddedSignal("BloodlineShrine"):Connect(setup)
	for _, inst in CollectionService:GetTagged("BloodlineShrine") do
		setup(inst)
	end
end

return Bloodline
