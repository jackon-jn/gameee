--!strict
-- Makes the ghost bridge solid only during Fog and lets players light the veil candle for a Veiled forge (docs/MVP-SPEC.md, FogPaths).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local PROMPT_NAME = "FogCandlePrompt"
local HOLD_SECONDS = 1
local PROMPT_DISTANCE = 10
local LIGHT_DISTANCE = 12 -- studs from the character to the candle
local BLESSING = "Veiled"

-- Calls fn on the instance if it is a part, else on every part inside it.
local function eachPart(instance: Instance, fn: (BasePart) -> ())
	if instance:IsA("BasePart") then
		fn(instance)
		return
	end
	for _, child in instance:GetDescendants() do
		if child:IsA("BasePart") then
			fn(child)
		end
	end
end

local function refresh(bridge: Instance)
	local solid = workspace:GetAttribute("Weather") == "Fog"
	eachPart(bridge, function(part)
		part.CanCollide = solid
	end)
end

local function refuse(player: Player, reason: string)
	Net.fire("FogPaths.Blessed", player, false, reason)
end

local function onTriggered(shrine: BasePart, player: Player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not shrine.Parent or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return refuse(player, "You can't light it now")
	end
	if workspace:GetAttribute("Weather") ~= "Fog" then
		return refuse(player, "The candle will not light without the fog")
	end
	if (root.Position - shrine.Position).Magnitude > LIGHT_DISTANCE then
		return refuse(player, "Too far away")
	end
	if player:GetAttribute("StarShard") == true then
		return refuse(player, "You already hold a star shard")
	end
	if player:GetAttribute("ForgeBlessing") ~= nil then
		return refuse(player, "You already carry a blessing")
	end
	player:SetAttribute("ForgeBlessing", BLESSING)
	Net.fire("FogPaths.Blessed", player, true, "Your next forge is Veiled")
end

local function addShrine(instance: Instance)
	local part: BasePart? = nil
	eachPart(instance, function(found)
		part = part or found
	end)
	local shrine = part
	if not shrine or shrine:FindFirstChild(PROMPT_NAME) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = PROMPT_NAME
	prompt.ActionText = "Light the veil candle"
	prompt.ObjectText = ""
	prompt.HoldDuration = HOLD_SECONDS
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = shrine
	prompt.Triggered:Connect(function(player)
		onTriggered(shrine, player)
	end)
end

local FogPaths = {}

function FogPaths.start()
	Net.declare("FogPaths.Blessed")
	for _, bridge in CollectionService:GetTagged("FogBridge") do
		refresh(bridge)
	end
	CollectionService:GetInstanceAddedSignal("FogBridge"):Connect(refresh)
	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		for _, bridge in CollectionService:GetTagged("FogBridge") do
			refresh(bridge)
		end
	end)
	for _, shrine in CollectionService:GetTagged("FogShrine") do
		addShrine(shrine)
	end
	CollectionService:GetInstanceAddedSignal("FogShrine"):Connect(addShrine)
end

return FogPaths
