--!strict
-- CombatHud bottom-centre vitals: Reader rank, HP bar (Humanoid) and stamina bar (LocalPlayer attributes Stamina and
-- StaminaMax). Lost health leaves a pale strip that drains away a moment later.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Palette = require(ReplicatedStorage.Shared.ColorPaletteConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local HP_RED = Color3.fromRGB(196, 62, 58)
local TRAIL = Color3.fromRGB(246, 226, 176)
local DRAIN_HOLD = 0.35 -- seconds the pale strip waits before it drains
local STAMINA = Palette.ACCENT.ArcaneCyan.color
local STAMINA_OUT = Color3.fromRGB(180, 60, 60) -- while the player attribute Exhausted is true

local player = Players.LocalPlayer

local Vitals = {}

local root: Frame
local hpFill: Frame
local hpTrail: Frame
local drainTicket = 0
local hpText: TextLabel
local rankText: TextLabel
local staminaFill: Frame
local humanoidLinks: { RBXScriptConnection } = {}

-- A smooth bar in the HUD's wood-and-tan frame: its frame, its fill, and the pale strip behind the fill.
local function bar(parent: Instance, height: number, color: Color3): (Frame, Frame, Frame)
	local back = Instance.new("Frame")
	Theme.brown(back)
	back.Size = UDim2.new(1, 0, 0, height)
	Theme.corner(back, 3)
	back.Parent = parent
	local function strip(name: string, tint: Color3): Frame
		local frame = Instance.new("Frame")
		frame.Name = name
		frame.BackgroundColor3 = tint
		frame.BorderSizePixel = 0
		frame.Size = UDim2.fromScale(1, 1)
		Theme.corner(frame, 3)
		frame.Parent = back
		return frame
	end
	local trail = strip("Trail", TRAIL)
	return back, strip("Fill", color), trail
end

local function showHealth(humanoid: Humanoid, instant: boolean?)
	local max = math.max(humanoid.MaxHealth, 1)
	local health = math.clamp(humanoid.Health, 0, max)
	local size = UDim2.fromScale(health / max, 1)
	hpText.Text = `{math.ceil(health)} / {math.ceil(max)}`
	drainTicket += 1
	if instant then
		hpFill.Size, hpTrail.Size = size, size
		return
	end
	TweenService:Create(hpFill, Theme.MOTION.quick, { Size = size }):Play()
	if hpTrail.Size.X.Scale <= size.X.Scale then
		TweenService:Create(hpTrail, Theme.MOTION.quick, { Size = size }):Play()
		return
	end
	local mine = drainTicket
	task.delay(DRAIN_HOLD, function()
		if drainTicket == mine then -- a newer change drains the whole strip itself
			TweenService:Create(hpTrail, Theme.MOTION.drain, { Size = size }):Play()
		end
	end)
end

local function bindCharacter(character: Model)
	for _, link in humanoidLinks do
		link:Disconnect()
	end
	table.clear(humanoidLinks)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	showHealth(humanoid, true)
	table.insert(
		humanoidLinks,
		humanoid.HealthChanged:Connect(function()
			showHealth(humanoid)
		end)
	)
	table.insert(
		humanoidLinks,
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
			showHealth(humanoid)
		end)
	)
end

local function showStamina()
	local value = player:GetAttribute("Stamina")
	local max = player:GetAttribute("StaminaMax")
	local current = if type(value) == "number" then value else 100
	local limit = if type(max) == "number" and max > 0 then max else 100
	staminaFill.Size = UDim2.fromScale(math.clamp(current / limit, 0, 1), 1)
	staminaFill.BackgroundColor3 = if player:GetAttribute("Exhausted") == true then STAMINA_OUT else STAMINA
end

local function showRank()
	local rank = player:GetAttribute("ReaderRank")
	rankText.Text = if type(rank) == "number" or type(rank) == "string" then `Reader {rank}` else "Reader"
end

function Vitals.build(screen: ScreenGui)
	root = Instance.new("Frame")
	root.Name = "Vitals"
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.BackgroundTransparency = 1
	root.Parent = screen
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 3)
	list.Parent = root

	local top = Instance.new("Frame")
	top.Name = "Top"
	top.BackgroundTransparency = 1
	top.Size = UDim2.new(1, 0, 0, 16)
	top.LayoutOrder = 1
	top.Parent = root
	rankText = Theme.label(top, "Reader", { size = 14, title = true, color = Theme.GOLD })
	rankText.Size = UDim2.fromScale(0.5, 1)
	hpText = Theme.label(top, "", { size = 12, color = Theme.TEXT, alignX = Enum.TextXAlignment.Right })
	hpText.AnchorPoint = Vector2.new(1, 0)
	hpText.Position = UDim2.fromScale(1, 0)
	hpText.Size = UDim2.fromScale(0.5, 1)
	for _, label in { rankText, hpText } do -- readable over bright ground
		label.TextStrokeColor3 = Theme.INK
		label.TextStrokeTransparency = 0
	end

	local hp
	hp, hpFill, hpTrail = bar(root, 14, HP_RED)
	hp.LayoutOrder = 2
	local stamina
	stamina, staminaFill = bar(root, 6, STAMINA)
	stamina.LayoutOrder = 3

	showRank()
	player:GetAttributeChangedSignal("ReaderRank"):Connect(showRank)
	showStamina()
	player:GetAttributeChangedSignal("Stamina"):Connect(showStamina)
	player:GetAttributeChangedSignal("StaminaMax"):Connect(showStamina)
	player:GetAttributeChangedSignal("Exhausted"):Connect(showStamina)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
	player.CharacterAdded:Connect(bindCharacter)
end

-- Bottom-centre, on top of the hotbar's row.
function Vitals.layout(touch: boolean, scale: number)
	local width = CombatUIConfig.SIZES.vitalsWidth * (if touch then math.max(scale, 0.8) else scale)
	root.Size = UDim2.fromOffset(width, 16 + 3 + 14 + 3 + 6)
	local hotbar = CombatUIConfig.HOTBAR -- the vitals sit on top of the hotbar
	local above = if touch then hotbar.touchBottom + hotbar.touchSlot else hotbar.bottom + hotbar.slot
	root.Position = UDim2.new(0.5, 0, 1, -(above + hotbar.gap))
end

return Vitals
