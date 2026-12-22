--!strict
-- The player's own injuries (docs/MVP-SPEC.md "Limb injuries"): break feedback, the limb figure by the HP bar and the
-- first-aid key (J, DPadLeft, or a tap on the figure). Pose shows everyone's injuries on their bodies. The server decides
-- every state; this only reads character attributes, asks for a splint or bandage, and hides help prompts of no use.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Feel = require(script.Parent.Parent.Feel)
local Figure = require(script.Figure)
local Pose = require(script.Pose)
local ScreenFeel = require(script.Parent.Parent.FireballFx.Feel)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local KEYS = { Enum.KeyCode.J, Enum.KeyCode.DPadLeft }
local NAMES = {
	LeftArm = "Left arm",
	RightArm = "Right arm",
	LeftLeg = "Left leg",
	RightLeg = "Right leg",
} :: { [Limbs.Limb]: string }

local player = Players.LocalPlayer

local System = {}

local function supply(attribute: string): number
	local n = player:GetAttribute(attribute)
	return if type(n) == "number" then n else 0
end

local function status(limb: Limbs.Limb): Limbs.Status
	return Limbs.read(player.Character, limb)
end

local function nextLimb(): Limbs.Limb?
	return Limbs.nextTreatment(status, supply("Splints"), supply("Bandages"))
end

-- What the player can do about their injuries, for the input device in use; "" when nothing needs doing.
local function advice(): string
	local limb: Limbs.Limb? = nextLimb()
	if not limb then
		local broken = Limbs.nextTreatment(status, 1, 0) ~= nil
		return if broken then "Rest in the hub to heal" else ""
	end
	local input = UserInputService.PreferredInput
	local key = if input == Enum.PreferredInput.Touch
		then "Tap"
		elseif input == Enum.PreferredInput.Gamepad then "DPadLeft"
		else "J" -- not GetStringForKeyCode: it answers in Hangul while a Korean keyboard is active
	return if status(limb) == "Broken"
		then `{key}: splint ({supply("Splints")})`
		else `{key}: bandage ({supply("Bandages")})`
end

local function refresh()
	local character = player.Character
	local treating = character ~= nil and character:GetAttribute("LimbTreating") ~= nil
	Figure.show(character, if treating then "Hold still" else advice(), treating)
end

local function treat()
	local limb = nextLimb()
	if limb then
		Net.fireServer("Limbs.Treat", limb)
	end
end

local function onSync(limb: any, now: any, source: any)
	local name = NAMES[limb]
	if not name then
		return
	end
	if now == "Broken" then
		Sounds.play("BoneBreak")
		if not GuiService.ReducedMotionEnabled then
			Feel.shake(0.5)
		end
		ScreenFeel.vignette(Color3.fromRGB(120, 12, 8), 0.7, 0.8)
		Figure.pulse()
		local cause = Limbs.SOURCES[source]
		Banners.toast(`{name} broken`, if cause then `{cause.label}. {advice()}` else advice(), Theme.EMBER)
	elseif now == "Splinted" then
		Sounds.play("PaperRustle")
		Banners.toast(`{name} splinted`, `Healed in {Limbs.SPLINT_TIME} seconds`)
	end
end

local function onHelped(limb: any, other: any, iHelped: any)
	local name = NAMES[limb]
	if name then
		Sounds.play("PaperRustle")
		local part = string.lower(name)
		Banners.toast(
			if iHelped then `You set {other}'s {part}` else `{other} set your {part}`,
			"Fully healed",
			Theme.GOLD
		)
	end
end

local function onShop(result: any)
	if result == "bought" then
		Sounds.play("PaperRustle")
		Banners.toast("First-aid kit", "1 splint and 1 bandage", Theme.GOLD)
	elseif result == "gold" then
		Banners.toast("Not enough gold", `The kit costs {Limbs.KIT_PRICE} gold`)
	elseif result == "full" then
		Banners.toast("Your bag cannot hold more")
	end
end

-- Help prompts show only on other players and only while this player has a splint to give.
local function refreshPrompts()
	local canHelp = supply("Splints") > 0
	for _, other in Players:GetPlayers() do
		if other == player then
			continue -- bindCharacter hides that one the moment it appears
		end
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		local prompt = root and root:FindFirstChild(Limbs.HELP_PROMPT)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = canHelp
		end
	end
end

local function bindCharacter(character: Model)
	for _, limb: Limbs.Limb in Limbs.ORDER do
		character:GetAttributeChangedSignal(Limbs.attribute(limb)):Connect(refresh)
	end
	character:GetAttributeChangedSignal("LimbTreating"):Connect(refresh)
	character.DescendantAdded:Connect(function(child)
		if child.Name == Limbs.HELP_PROMPT and child:IsA("ProximityPrompt") then
			child.Enabled = false -- nobody splints themselves with the help prompt
		end
	end)
	refresh()
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Limbs"
	context.Priority = 1
	local action = Instance.new("InputAction")
	action.Name = "Splint"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	for _, code in KEYS do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			treat()
		end
	end)
	context.Parent = ReplicatedStorage
end

function System.start()
	Pose.start()
	Figure.build(treat)
	makeInput()
	Net.onClient("Limbs.Sync", onSync)
	Net.onClient("Limbs.Helped", onHelped)
	Net.onClient("Limbs.Shop", onShop)
	player:GetAttributeChangedSignal("Splints"):Connect(refresh)
	player:GetAttributeChangedSignal("Bandages"):Connect(refresh)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	if player.Character then
		bindCharacter(player.Character)
	end
	player.CharacterAdded:Connect(bindCharacter)
	while true do
		refreshPrompts()
		task.wait(0.1)
	end
end

return System
