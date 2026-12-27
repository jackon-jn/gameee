--!strict
-- CombatHud bottom-centre vitals: Reader rank and health number, then three thin lines with a gold diamond on each end:
-- health (Humanoid), stamina (LocalPlayer attributes Stamina and StaminaMax) and mana (Shared.Mana). Lost health leaves
-- a pale strip that drains away a moment later.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Limbs = require(ReplicatedStorage.Shared.Limbs)
local Mana = require(ReplicatedStorage.Shared.Mana)
local Steady = require(script.Parent.Parent.Parent.Steady)
local Theme = require(script.Parent.Parent.Parent.Theme)

local SIZE = CombatUIConfig.VITALS
local DRAIN_HOLD = 0.5 -- seconds the pale strip waits before it drains
local NOW = TweenInfo.new(0)
local LOW = 0.25 -- the share of health under which the line pulses
local LOW_PULSE = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

local player = Players.LocalPlayer

local Vitals = {}

local root: Frame
local healthFill: Frame
local healthTrail: Frame
local healthText: TextLabel
local lowPulse: Tween
local low = false
local drainTicket = 0
local rankText: TextLabel
local staminaFill: Frame
local manaFill: Frame
local chips: Frame
local across: UIListLayout
local moreChip: TextLabel -- "+2": the words that did not fit
local chipRoom = math.huge -- px
local humanoidLinks: { RBXScriptConnection } = {}

-- A thin line: its fill and its frame.
local function line(name: string, height: number, color: Color3, order: number): (Frame, Frame)
	local back = Instance.new("Frame")
	back.Name = name
	Theme.brown(back)
	back.BackgroundTransparency = 0.05 -- darker than other glass, so the colours hold in front of a bright sky
	back.Size = UDim2.new(1, 0, 0, height)
	back.LayoutOrder = order
	Theme.corner(back, 2)
	back.Parent = root
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.ZIndex = 2
	Theme.corner(fill, 2)
	fill.Parent = back
	return fill, back
end

-- Always through a tween: a newer one on the same line replaces the one that still runs.
local function slide(fill: Frame, share: number, info: TweenInfo)
	TweenService:Create(fill, info, { Size = UDim2.fromScale(math.clamp(share, 0, 1), 1) }):Play()
end

local function showLow(on: boolean)
	if on == low then
		return
	end
	low = on
	healthText.TextColor3 = if on then Theme.LOSS else Theme.TEXT
	if on and not GuiService.ReducedMotionEnabled then
		lowPulse:Play()
	else
		lowPulse:Cancel()
		healthFill.BackgroundColor3 = Theme.HEALTH
	end
end

local function showHealth(humanoid: Humanoid, instant: boolean?)
	local max = math.max(humanoid.MaxHealth, 1)
	local health = math.clamp(humanoid.Health, 0, max)
	local share = health / max
	healthText.Text = `{math.ceil(health)} / {math.ceil(max)}`
	showLow(share < LOW)
	drainTicket += 1
	if instant then
		slide(healthFill, share, NOW)
		slide(healthTrail, share, NOW)
		return
	end
	slide(healthFill, share, Theme.MOTION.quick)
	if healthTrail.Size.X.Scale <= share then
		slide(healthTrail, share, Theme.MOTION.quick)
		return
	end
	local mine = drainTicket
	task.delay(DRAIN_HOLD, function()
		if drainTicket == mine then -- a newer change drains the whole strip itself
			slide(healthTrail, share, Theme.MOTION.drain)
		end
	end)
end

local function newChip(name: string, order: number): TextLabel
	local made = Theme.label(chips, "", { size = 12, bold = true, alignX = Enum.TextXAlignment.Center })
	made.Name = name
	made.AutomaticSize = Enum.AutomaticSize.X
	made.Size = UDim2.fromScale(0, 1)
	made.TextWrapped = false
	made.LayoutOrder = order
	made.BackgroundColor3 = Theme.INK
	made.BackgroundTransparency = Theme.INK_ALPHA
	made.Visible = false
	Theme.corner(made, 4)
	local pad = Instance.new("UIPadding")
	local side = UDim.new(0, CombatUIConfig.CHIP.pad)
	pad.PaddingLeft, pad.PaddingRight = side, side
	pad.Parent = made
	return made
end

-- Shows the words that fit, first ones first, and counts the rest.
local function fitChips()
	local on: { TextLabel } = {}
	for _, label in chips:GetChildren() do
		if label:IsA("TextLabel") and label ~= moreChip and label.Text ~= "" then
			table.insert(on, label)
		end
	end
	table.sort(on, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	local words = {}
	for i, label in on do
		words[i] = label.Text
	end
	local fit = CombatUIConfig.chipsThatFit(words, chipRoom)
	for i, label in on do
		label.Visible = i <= fit
	end
	moreChip.Text = `+{#on - fit}`
	moreChip.Visible = fit < #on
end

-- One word of the status row, made on first use; nil hides it. Each has its own `order`: the first ones show first.
local function chip(name: string, text: string?, color: Color3, order: number)
	local label = chips:FindFirstChild(name) :: TextLabel? or newChip(name, order)
	label.TextColor3 = color
	if label.Text ~= (text or "") then
		label.Text = text or ""
		label.Visible = text ~= nil
		fitChips()
	end
end

-- The countdowns, from the player's end times (server time). True while one runs.
local function showTimed(): boolean
	local now = workspace:GetServerTimeNow()
	local running = false
	local function timed(name: string, attribute: string, color: Color3, order: number)
		local untilAt = player:GetAttribute(attribute)
		local on = type(untilAt) == "number" and untilAt > now
		running = running or on
		chip(name, if on then `{name} {math.ceil((untilAt :: number) - now)} s` else nil, color, order)
	end
	timed("Poisoned", "PoisonedUntil", Theme.HEALTH, 4)
	timed("Swift", "SpeedUntil", Theme.STAMINA, 40)
	timed("Lucky", "LuckUntil", Theme.GOLD, 41)
	return running
end

local counting = false
local function countDown()
	if counting then
		return -- the loop that runs reads the new time itself
	end
	counting = true
	local on = true
	while on do
		on = false -- after an error too: the next change of a time starts it again
		Steady.step("Vitals", function()
			on = showTimed()
		end)
		if on then
			task.wait(0.25)
		end
	end
	counting = false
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
	-- what is on you now, from the character attributes Status and Limbs publish
	local function showStatus()
		local stunned = character:GetAttribute("Stunned") ~= nil
		chip("Stunned", if stunned then "Stunned" else nil, Theme.HEALTH, 1)
		local silenced = character:GetAttribute("Silenced") ~= nil
		chip("Silenced", if silenced then "Silenced" else nil, Theme.MANA, 2)
		local layers = character:GetAttribute("Layers") -- "Fire=3,Ice=1": what magic left on you, by the type's own word
		for i, kind in Abilities.TYPES do
			local many = if type(layers) == "string" then string.match(layers, `{kind}=(%d+)`) else nil
			if many or chips:FindFirstChild(kind) then
				local text = if many then `{Abilities.BY_TYPE[kind].status} {many}` else nil
				chip(kind, text, Theme.EMBER, 4 + i)
			end
		end
		for i, limb: Limbs.Limb in Limbs.ORDER do
			local state: Limbs.Status = Limbs.read(character, limb)
			local part = string.match(limb, "Arm$") or "Leg"
			local text = if state == "Normal" then nil else `{state} {string.lower(part)}`
			chip(limb, text, if state == "Broken" then Theme.HEALTH else Theme.GOLD, 41 + i)
		end
	end
	showStatus()
	for _, attribute in { "Stunned", "Silenced", "Layers" } do
		table.insert(humanoidLinks, character:GetAttributeChangedSignal(attribute):Connect(showStatus))
	end
	for _, limb: Limbs.Limb in Limbs.ORDER do
		local changed = character:GetAttributeChangedSignal(Limbs.attribute(limb :: any))
		table.insert(humanoidLinks, changed:Connect(showStatus))
	end
	table.insert(
		humanoidLinks,
		humanoid.HealthChanged:Connect(function()
			showHealth(humanoid)
		end)
	)
	table.insert(
		humanoidLinks,
		humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(function()
			showHealth(humanoid, true) -- a gear change is no hit: no pale strip
		end)
	)
end

local function showStamina()
	local value = player:GetAttribute("Stamina")
	local max = player:GetAttribute("StaminaMax")
	local current = if type(value) == "number" then value else 100
	local limit = if type(max) == "number" and max > 0 then max else 100
	staminaFill.Size = UDim2.fromScale(math.clamp(current / limit, 0, 1), 1)
end

local function showExhausted()
	local out = player:GetAttribute("Exhausted") == true
	staminaFill.BackgroundColor3 = if out then Theme.EMBER else Theme.STAMINA
	chip("Exhausted", if out then "Exhausted" else nil, Theme.EMBER, 3)
end

-- One tween carries the line to full at the regeneration speed, so nothing runs while the mana is full.
local function showMana()
	local mana = Mana.of(player)
	if mana >= Mana.MAX then
		slide(manaFill, 1, NOW)
		return
	end
	manaFill.Size = UDim2.fromScale(mana / Mana.MAX, 1)
	slide(manaFill, 1, TweenInfo.new((Mana.MAX - mana) / Mana.REGEN, Enum.EasingStyle.Linear))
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
	list.Padding = UDim.new(0, SIZE.gap)
	list.Parent = root

	local top = Instance.new("Frame")
	top.Name = "Top"
	top.BackgroundTransparency = 1
	top.Size = UDim2.new(1, 0, 0, SIZE.text)
	top.LayoutOrder = 1
	top.Parent = root
	rankText = Theme.label(top, "Reader", { size = 14, title = true, color = Theme.GOLD })
	rankText.Size = UDim2.fromScale(0.5, 1)
	healthText = Theme.label(top, "", { size = 12, color = Theme.TEXT, alignX = Enum.TextXAlignment.Right })
	healthText.AnchorPoint = Vector2.new(1, 0)
	healthText.Position = UDim2.fromScale(1, 0)
	healthText.Size = UDim2.fromScale(0.5, 1)

	local health
	healthFill, health = line("Health", SIZE.health, Theme.HEALTH, 2)
	healthTrail = healthFill:Clone()
	healthTrail.Name = "Trail"
	healthTrail.BackgroundColor3 = Theme.TAN_LIGHT
	healthTrail.ZIndex = 1 -- behind the fill
	healthTrail.Parent = health
	lowPulse = TweenService:Create(healthFill, LOW_PULSE, { BackgroundColor3 = Theme.LOSS })
	staminaFill = line("Stamina", SIZE.line, Theme.STAMINA, 3)
	manaFill = line("Mana", SIZE.line, Theme.MANA, 4)

	chips = Instance.new("Frame")
	chips.Name = "Status"
	chips.BackgroundTransparency = 1
	chips.Size = UDim2.new(1, 0, 0, SIZE.chips)
	chips.LayoutOrder = 5
	chips.Parent = root
	across = Instance.new("UIListLayout")
	across.FillDirection = Enum.FillDirection.Horizontal
	across.HorizontalAlignment = Enum.HorizontalAlignment.Center
	across.SortOrder = Enum.SortOrder.LayoutOrder
	across.Padding = UDim.new(0, SIZE.gap)
	across.Parent = chips
	moreChip = newChip("More", 99)

	showRank()
	player:GetAttributeChangedSignal("ReaderRank"):Connect(showRank)
	showStamina()
	player:GetAttributeChangedSignal("Stamina"):Connect(showStamina)
	player:GetAttributeChangedSignal("StaminaMax"):Connect(showStamina)
	showExhausted()
	player:GetAttributeChangedSignal("Exhausted"):Connect(showExhausted)
	showMana()
	player:GetAttributeChangedSignal(Mana.ATTRIBUTE):Connect(showMana)
	if player.Character then
		task.spawn(bindCharacter, player.Character)
	end
	player.CharacterAdded:Connect(bindCharacter)
	task.spawn(countDown)
	for _, attribute in { "PoisonedUntil", "SpeedUntil", "LuckUntil" } do
		player:GetAttributeChangedSignal(attribute):Connect(countDown)
	end
end

-- Bottom-centre, on top of the hotbar.
function Vitals.layout(touch: boolean)
	root.Size = UDim2.fromOffset(if touch then SIZE.touchWidth else SIZE.width, SIZE.tall)
	-- on a phone the free room is on the left, toward the thumb stick: a long row grows that way, off the touch buttons
	across.HorizontalAlignment = if touch then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Center
	local size = (root.Parent :: ScreenGui).AbsoluteSize
	if touch then
		local big = math.min(size.X, size.Y) > 500
		chipRoom = CombatUIConfig.chipRoom(size.X, big)
		root.Position = UDim2.new(0, CombatUIConfig.vitalsCentre(size.X, big), 1, -SIZE.touchBottom)
	else
		chipRoom = size.X
		root.Position = UDim2.new(0.5, 0, 1, CombatUIConfig.HOTBAR.gap + SIZE.tall - CombatUIConfig.stackTop(false))
	end
	fitChips()
end

return Vitals
