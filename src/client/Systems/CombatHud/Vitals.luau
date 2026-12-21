--!strict
-- CombatHud bottom-centre vitals: Reader rank, HP bar (Humanoid) and stamina bar (LocalPlayer attributes Stamina and
-- StaminaMax; the bar hides after STAMINA_HIDE_DELAY seconds at full, like Genshin).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Palette = require(ReplicatedStorage.Shared.ColorPaletteConfig)
local Theme = require(script.Parent.Parent.Parent.Theme)

local HP_RED = Color3.fromRGB(196, 62, 58)
local STAMINA = Palette.ACCENT.ArcaneCyan.color

local player = Players.LocalPlayer

local Vitals = {}

local root: Frame
local hpFill: Frame
local hpText: TextLabel
local rankText: TextLabel
local staminaBar: Frame
local staminaFill: Frame
local hideTicket = 0
local humanoidLinks: { RBXScriptConnection } = {}

local function bar(parent: Instance, height: number, color: Color3): (Frame, Frame)
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Theme.INK
	back.BackgroundTransparency = 0.3
	back.BorderSizePixel = 0
	back.Size = UDim2.new(1, 0, 0, height)
	Theme.corner(back, 2)
	Theme.stroke(back, Theme.GOLD, 1, 0.5)
	back.Parent = parent
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	Theme.corner(fill, 2)
	fill.Parent = back
	return back, fill
end

local function showHealth(humanoid: Humanoid)
	local max = math.max(humanoid.MaxHealth, 1)
	local health = math.clamp(humanoid.Health, 0, max)
	hpFill.Size = UDim2.fromScale(health / max, 1)
	hpText.Text = `{math.ceil(health)} / {math.ceil(max)}`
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
	showHealth(humanoid)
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
	hideTicket += 1
	if current < limit then
		staminaBar.Visible = true
		return
	end
	local mine = hideTicket
	task.delay(CombatUIConfig.STAMINA_HIDE_DELAY, function()
		if hideTicket == mine then
			staminaBar.Visible = false
		end
	end)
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

	local hp
	hp, hpFill = bar(root, 14, HP_RED)
	hp.LayoutOrder = 2
	staminaBar, staminaFill = bar(root, 6, STAMINA)
	staminaBar.LayoutOrder = 3

	showRank()
	player:GetAttributeChangedSignal("ReaderRank"):Connect(showRank)
	showStamina()
	player:GetAttributeChangedSignal("Stamina"):Connect(showStamina)
	player:GetAttributeChangedSignal("StaminaMax"):Connect(showStamina)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
	player.CharacterAdded:Connect(bindCharacter)
end

-- Bottom-centre, above Controls' hint line; on touch above the button row (which ends 76 px up).
function Vitals.layout(touch: boolean, scale: number)
	local width = CombatUIConfig.SIZES.vitalsWidth * (if touch then math.max(scale, 0.8) else scale)
	root.Size = UDim2.fromOffset(width, 16 + 3 + 14 + 3 + 6)
	local hotbar = CombatUIConfig.HOTBAR -- the vitals sit on top of the hotbar
	local above = if touch then hotbar.touchBottom + hotbar.touchSlot else hotbar.bottom + hotbar.slot
	root.Position = UDim2.new(0.5, 0, 1, -(above + hotbar.gap))
end

return Vitals
