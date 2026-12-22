--!strict
-- CombatHud bottom-centre vitals: Reader rank, pixel HP bar (Humanoid), stamina bar (LocalPlayer attributes Stamina and
-- StaminaMax) and mana bar (Vitals.setMana); the last two hide after BAR_HIDE_DELAY seconds at full, like Genshin.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local PixelArt = require(script.Parent.Parent.Parent.PixelArt)
local Theme = require(script.Parent.Parent.Parent.Theme)

-- Pixel look and colours from Arczi's pack (docs/CREDITS.md).
local SEGMENTS = 10
local ICON = 20 -- px kept free for the icon
local HURT_TIME = 0.35 -- seconds
local EMPTY = Color3.fromRGB(25, 25, 25)
local HP_FULL = Color3.fromRGB(230, 40, 40)
local HP_MID = Color3.fromRGB(255, 170, 30)
local HP_LOW = Color3.fromRGB(255, 60, 60)
local STAMINA_FULL = Color3.fromRGB(80, 200, 120)
local STAMINA_MID = Color3.fromRGB(200, 220, 60)
local STAMINA_LOW = Color3.fromRGB(220, 100, 40)
local STAMINA_OUT = Color3.fromRGB(180, 60, 60) -- exhausted
local STAMINA_RIM = Color3.fromRGB(255, 120, 0) -- the rim while exhausted
local MANA = Color3.fromRGB(70, 140, 255)
local HEART = { "01100110", "11111111", "11111111", "11111111", "01111110", "00111100", "00011000" }
local DROP = { "001100", "001100", "011110", "111111", "111111", "011110" }
local BOLT = { "001110", "011100", "111110", "001100", "011000", "110000" }

type Bar = { holder: Frame, body: Frame, icon: Frame, rim: UIStroke, cells: { Frame }, ticket: number } -- ticket: counts the repaints, so a late hide knows it is stale

local player = Players.LocalPlayer

local Vitals = {}

local root: Frame
local health: Bar
local stamina: Bar
local mana: Bar
local manaValue, manaMax = 1, 1 -- kept so a setMana before build is shown
local lastHealth = 0
local hurtTicket = 0
local hpText: TextLabel
local rankText: TextLabel
local humanoidLinks: { RBXScriptConnection } = {}

-- A row of ten blocks in a black frame with a white rim, a pixel icon at its left end.
local function bar(parent: Instance, height: number, icon: { string }, order: number): Bar
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = order
	holder.Size = UDim2.new(1, 0, 0, height)
	holder.Parent = parent
	local body = Instance.new("Frame") -- shakes inside the holder, which the list layout pins
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = holder
	local picture = PixelArt.draw(body, icon, 2, { ["1"] = HP_FULL })
	picture.AnchorPoint = Vector2.new(0, 0.5)
	picture.Position = UDim2.fromScale(0, 0.5)
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Color3.new()
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromOffset(ICON, 1)
	frame.Size = UDim2.new(1, -ICON - 1, 1, -2)
	frame.Parent = body
	local rim = Theme.stroke(frame, Color3.new(1, 1, 1), 1, 0)
	local cells: { Frame } = {}
	for i = 1, SEGMENTS do
		local cell = Instance.new("Frame")
		cell.BorderSizePixel = 0
		cell.Position = UDim2.new((i - 1) / SEGMENTS, 2, 0, 2)
		cell.Size = UDim2.new(1 / SEGMENTS, if i == SEGMENTS then -4 else -3, 1, -4)
		cell.Parent = frame
		cells[i] = cell
	end
	return { holder = holder, body = body, icon = picture, rim = rim, cells = cells, ticket = 0 }
end

local function fill(target: Bar, share: number, color: Color3, iconColor: Color3)
	local full = math.ceil(share * SEGMENTS)
	for i, cell in target.cells do
		cell.BackgroundColor3 = if i <= full then color else EMPTY
	end
	PixelArt.tint(target.icon, iconColor)
end

-- Damage: the bar flashes red and shakes for a moment.
local function hurt()
	hurtTicket += 1
	local mine = hurtTicket
	local start = os.clock()
	health.rim.Color = HP_LOW
	while hurtTicket == mine do
		local left = 1 - (os.clock() - start) / HURT_TIME
		if left <= 0 then
			health.rim.Color = Color3.new(1, 1, 1)
			health.body.Position = UDim2.new()
			health.body.Rotation = 0
			return
		end
		if not GuiService.ReducedMotionEnabled then
			health.body.Position =
				UDim2.fromOffset((math.random() * 2 - 1) * 10 * left, (math.random() * 2 - 1) * 4 * left)
			health.body.Rotation = (math.random() * 2 - 1) * 4 * left
		end
		task.wait()
	end
end

local function showHealth(humanoid: Humanoid)
	local max = math.max(humanoid.MaxHealth, 1)
	local value = math.clamp(humanoid.Health, 0, max)
	local share = value / max
	local color = if share > 0.5 then HP_FULL elseif share > 0.25 then HP_MID else HP_LOW
	fill(health, share, color, if share > 0.25 then HP_FULL else HP_LOW)
	hpText.Text = `{math.ceil(value)} / {math.ceil(max)}`
	if value < lastHealth then
		task.spawn(hurt)
	end
	lastHealth = value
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
	lastHealth = 0 -- a new character is not a hit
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

-- Shows a bar while it is not full, and a little longer.
local function settle(target: Bar, full: boolean)
	target.ticket += 1
	if not full then
		target.holder.Visible = true
		return
	end
	local mine = target.ticket
	task.delay(CombatUIConfig.BAR_HIDE_DELAY, function()
		if target.ticket == mine then
			target.holder.Visible = false
		end
	end)
end

function Vitals.setMana(value: number, max: number)
	manaValue, manaMax = value, math.max(max, 1)
	if mana then
		fill(mana, math.clamp(manaValue / manaMax, 0, 1), MANA, MANA)
		settle(mana, manaValue >= manaMax)
	end
end

local function showStamina()
	local value = player:GetAttribute("Stamina")
	local max = player:GetAttribute("StaminaMax")
	local current = if type(value) == "number" then value else 100
	local limit = if type(max) == "number" and max > 0 then max else 100
	local share = math.clamp(current / limit, 0, 1)
	local out = player:GetAttribute("Exhausted") == true
	local color = if out
		then STAMINA_OUT
		elseif share <= 0.25 then STAMINA_LOW
		elseif share <= 0.5 then STAMINA_MID
		else STAMINA_FULL
	fill(stamina, share, color, color)
	stamina.rim.Color = if out then STAMINA_RIM else Color3.new(1, 1, 1)
	settle(stamina, current >= limit)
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

	health = bar(root, 22, HEART, 2)
	stamina = bar(root, 16, BOLT, 3)
	mana = bar(root, 16, DROP, 4)
	Vitals.setMana(manaValue, manaMax)

	showRank()
	player:GetAttributeChangedSignal("ReaderRank"):Connect(showRank)
	showStamina()
	player:GetAttributeChangedSignal("Stamina"):Connect(showStamina)
	player:GetAttributeChangedSignal("Exhausted"):Connect(showStamina)
	player:GetAttributeChangedSignal("StaminaMax"):Connect(showStamina)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
	player.CharacterAdded:Connect(bindCharacter)
end

-- Bottom-centre, above Controls' hint line; on touch above the button row (which ends 76 px up).
function Vitals.layout(touch: boolean, scale: number)
	local width = CombatUIConfig.SIZES.vitalsWidth * (if touch then math.max(scale, 0.8) else scale)
	root.Size = UDim2.fromOffset(width, CombatUIConfig.SIZES.vitalsHeight)
	local hotbar = CombatUIConfig.HOTBAR -- the vitals sit on top of the hotbar
	local above = if touch then hotbar.touchBottom + hotbar.touchSlot else hotbar.bottom + hotbar.slot
	root.Position = UDim2.new(0.5, 0, 1, -(above + hotbar.gap))
end

return Vitals
