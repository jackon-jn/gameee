--!strict
-- Bloodlines (saved key "Bloodline" {id, at}; docs/spec/SYSTEMS.md): the free first roll comes from the title screen
-- (`Bloodline.Roll`), rerolls at the Bloodline Shrine cost gold. The server rolls and charges; the client only shows.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bloodlines = require(ReplicatedStorage.Shared.Bloodlines)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local Funnel = require(script.Parent.Funnel)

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

-- Rolls a new bloodline (never the current one), saves it and tells the player. Callers have checked and charged.
local function roll(player: Player, data: any)
	local current = Bloodline.get(player)
	local id = Bloodlines.pick(rng:NextNumber(), current)
	data.Bloodline.id = id
	data.Bloodline.at = os.time()
	Net.fire("Bloodline.Revealed", player, id, current == nil)
	Funnel.log(player, "Bloodline") -- logged once per player per session
	announce(player, id)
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

	-- The first roll is free here too, for a player who never got one on the title screen.
	if Bloodline.get(player) and not Inventory.spendGold(player, Bloodlines.REROLL_COST) then
		Net.fire("Bloodline.Refused", player, Bloodlines.REROLL_COST)
		return
	end
	roll(player, data)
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
			announce(player, id)
		else
			player:SetAttribute("Bloodline", "") -- loaded, none yet: the title screen offers the first roll
		end
	end)
	-- The free first roll from the title screen; only ever works while the player has no bloodline.
	Net.on("Bloodline.Roll", {
		check = function(_player, ...)
			return select("#", ...) == 0
		end,
		perSecond = 2,
	}, function(player)
		local data = PlayerData.get(player)
		if data and not Bloodline.get(player) then
			roll(player, data)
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
