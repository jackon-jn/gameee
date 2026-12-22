--!strict
-- The player's own injuries (docs/MVP-SPEC.md "Limb injuries"): break feedback, the limb figure by the HP bar and the
-- splint key (J, DPadLeft, or a tap on the figure). Pose shows everyone's injuries on their bodies. The server decides
-- every state; this only reads character attributes and asks for a splint.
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
local TREAT_ORDER = { "LeftLeg", "RightLeg", "RightArm", "LeftArm" } :: { Limbs.Limb } -- what slows you down most first

local player = Players.LocalPlayer

local System = {}

local function worst(): Limbs.Limb?
	for _, limb: Limbs.Limb in TREAT_ORDER do
		if Limbs.read(player.Character, limb) == "Broken" then
			return limb
		end
	end
	return nil
end

-- What the player can do about a broken limb, for the input device in use.
local function advice(): string
	local count = player:GetAttribute("Splints")
	if type(count) ~= "number" or count <= 0 then
		return "Rest in the hub to heal"
	end
	local input = UserInputService.PreferredInput
	local key = if input == Enum.PreferredInput.Touch
		then "Tap"
		elseif input == Enum.PreferredInput.Gamepad then "DPadLeft"
		else "J" -- not GetStringForKeyCode: it answers in Hangul while a Korean keyboard is active
	return `{key}: splint ({count})`
end

local function refresh()
	local character = player.Character
	local treating = character ~= nil and character:GetAttribute("LimbTreating") ~= nil
	Figure.show(character, if treating then "Hold still" elseif worst() then advice() else "", treating)
end

local function treat()
	local limb = worst()
	if limb then
		Net.fireServer("Limbs.Treat", limb)
	end
end

local function onSync(limb: any, status: any, source: any)
	local name = NAMES[limb]
	if not name then
		return
	end
	if status == "Broken" then
		Sounds.play("BoneBreak")
		if not GuiService.ReducedMotionEnabled then
			Feel.shake(0.5)
		end
		ScreenFeel.vignette(Color3.fromRGB(120, 12, 8), 0.7, 0.8)
		Figure.pulse()
		local cause = Limbs.SOURCES[source]
		Banners.toast(`{name} broken`, if cause then `{cause.label}. {advice()}` else advice(), Theme.EMBER)
	elseif status == "Splinted" then
		Sounds.play("PaperRustle")
		Banners.toast(`{name} splinted`, `Healed in {Limbs.SPLINT_TIME} seconds`)
	end
end

local function bindCharacter(character: Model)
	for _, limb: Limbs.Limb in Limbs.ORDER do
		character:GetAttributeChangedSignal(Limbs.attribute(limb)):Connect(refresh)
	end
	character:GetAttributeChangedSignal("LimbTreating"):Connect(refresh)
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
	player:GetAttributeChangedSignal("Splints"):Connect(refresh)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	if player.Character then
		bindCharacter(player.Character)
	end
	player.CharacterAdded:Connect(bindCharacter)
end

return System
