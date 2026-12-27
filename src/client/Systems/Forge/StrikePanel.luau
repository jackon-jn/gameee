--!strict
-- Forge strike panel: base, value bar with rarity ticks, shatter chance, heat pips, charges, STRIKE and Stop & keep.
-- Opened by Forge.Begin; the server owns every number, this only shows the last Forge.Hit and sends intent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ForgeRules = require(ReplicatedStorage.Shared.Forge)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Parent.Theme)

local StrikePanel = {}

export type Hit = {
	value: number,
	rarity: string,
	heat: number,
	hotFor: number,
	risk: number,
	riskAfter: number, -- the shatter chance once White-hot ends
	warded: boolean,
}
-- goal: the value that finishes a tool job; nil for a blade
export type Info = { base: string, tempered: boolean, keeps: boolean, resetIn: number, goal: number? }

local WARD_SECONDS = 0.8 -- how long "Ward!" replaces the shatter chance

local STRIKE_GAP = ForgeRules.MIN_GAP + 0.02 -- a hair over the server's gap so network jitter never wastes a strike
local STALE_SECONDS = ForgeRules.IDLE_SECONDS + 5 -- the server banks or cancels by then; close if its message was lost
local HOT_COLOR = Color3.fromRGB(255, 244, 225)

type Panel = {
	anvil: BasePart,
	frame: Frame,
	fill: Frame,
	rarityLabel: TextLabel,
	riskLabel: TextLabel,
	pips: { Frame },
	hotLabel: TextLabel,
	chips: { [string]: TextLabel },
	strikeButton: TextButton,
	stopButton: TextButton,
	conns: { RBXScriptConnection },
	heat: number,
	hotUntil: number,
	riskAfter: number,
	goal: number?,
	hitCount: number, -- bumped by every Forge.Hit; a delayed label restore checks it
	lastAt: number,
	ended: boolean,
}

local gui: ScreenGui? = nil
local panel: Panel? = nil
local context: InputContext? = nil
local lastStrike = 0

local function ensureGui(): ScreenGui
	if gui and gui.Parent then
		return gui
	end
	local screen = Theme.screen("Forge", 10)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui = screen
	return screen
end

local function charges(attribute: string): number
	local value = Players.LocalPlayer:GetAttribute(attribute)
	return if type(value) == "number" then value else 0
end

function StrikePanel.close()
	local current = panel
	if not current then
		return
	end
	panel = nil
	for _, conn in current.conns do
		conn:Disconnect()
	end
	current.frame:Destroy()
	if context then
		context.Enabled = false
		Players.LocalPlayer:SetAttribute("KeysTaken", nil)
	end
end

function StrikePanel.anvil(): BasePart?
	return if panel then panel.anvil else nil
end

local function strike()
	local current = panel
	local now = os.clock()
	if not current or current.ended or now - lastStrike < STRIKE_GAP then
		return
	end
	lastStrike = now
	Net.fireServer("Forge.Strike")
	current.strikeButton.BackgroundColor3 = Theme.EMBER
	TweenService:Create(current.strikeButton, TweenInfo.new(0.2), { BackgroundColor3 = Theme.GLASS_LIFT }):Play()
end

local function stop()
	local current = panel
	if not current or current.ended then
		return
	end
	current.ended = true
	Net.fireServer("Forge.Stop")
	Theme.disable(current.strikeButton)
	Theme.disable(current.stopButton)
end

-- Keyboard and gamepad through the Input Action System; mouse and touch use the buttons' Activated.
local function ensureInput()
	if context then
		return
	end
	local ctx = Instance.new("InputContext")
	ctx.Name = "ForgeInput"
	ctx.Enabled = false
	ctx.Sink = true
	local function bind(name: string, handler: () -> (), keys: { Enum.KeyCode })
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = Enum.InputActionType.Bool
		for _, key in keys do
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
		end
		action.Pressed:Connect(handler)
		action.Parent = ctx
	end
	-- F and X: no other system binds them (Controls, Movement, Minimap, MemoryBook, WorldMap, Objective use M T G B Z R Shift).
	bind("Strike", strike, { Enum.KeyCode.F, Enum.KeyCode.ButtonR2 })
	bind("Stop", stop, { Enum.KeyCode.X, Enum.KeyCode.ButtonL2 })
	ctx.Parent = ensureGui()
	context = ctx
end

local function row(parent: Instance, height: number, order: number): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.LayoutOrder = order
	frame.Parent = parent
	return frame
end

local function horizontal(parent: Instance, gap: number)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
end

-- Filled pips up to the heat count; all of them bright while White-hot.
local function paintPips(current: Panel, hot: boolean)
	for i, pip in current.pips do
		local on = hot or i <= current.heat
		pip.BackgroundColor3 = if hot then HOT_COLOR else Theme.EMBER
		pip.BackgroundTransparency = if on then 0 else 0.85
	end
end

local function paintChips(current: Panel)
	for _, boost in ForgeRules.BOOSTS do
		local chip = current.chips[boost.id]
		local count = charges(boost.attribute)
		if chip then
			chip.Visible = count > 0 and not current.goal
			chip.Text = `{boost.name} x{count}`
		end
	end
end

local function setRisk(current: Panel, risk: number)
	local percent = math.floor(risk * 100 + 0.5)
	current.riskLabel.Text = `Shatter chance {percent}%`
	current.riskLabel.TextColor3 = if percent > 0 then Theme.LOSS else Theme.MUTED
end

local function setRarity(current: Panel, rarity: ForgeRules.Rarity, value: number)
	current.rarityLabel.Text = if current.goal then `{value} / {current.goal}` else `{rarity.id}  {value}`
	current.rarityLabel.TextColor3 = rarity.color
	current.fill.BackgroundColor3 = rarity.color
	local size = UDim2.fromScale(math.clamp(value / (current.goal or ForgeRules.MAX_VALUE), 0, 1), 1)
	TweenService:Create(current.fill, TweenInfo.new(0.12), { Size = size }):Play()
end

function StrikePanel.open(anvil: BasePart, info: Info)
	StrikePanel.close()
	ensureInput()
	lastStrike = 0

	local frame = Theme.panel(ensureGui(), "Panel")
	Theme.goldLines(frame)
	frame.BackgroundTransparency = 0.04 -- it covers the vitals: a health bar showing through reads as a second heat bar
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -16)
	frame.Size = UDim2.fromScale(0.46, 0)
	frame.Active = true
	frame.AutomaticSize = Enum.AutomaticSize.Y
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(280, 0)
	limit.MaxSize = Vector2.new(460, 10000)
	limit.Parent = frame
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, Theme.PADDING)
	pad.PaddingBottom = UDim.new(0, Theme.PADDING)
	pad.PaddingLeft = UDim.new(0, Theme.PADDING)
	pad.PaddingRight = UDim.new(0, Theme.PADDING)
	pad.Parent = frame
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, Theme.SPACE.s)
	list.Parent = frame

	-- base name and the Tempered badge
	local top = row(frame, 28, 1)
	local baseLabel = Theme.label(top, info.base, { size = 22, title = true, color = Theme.PARCHMENT })
	baseLabel.Size = UDim2.fromScale(0.6, 1)
	if info.tempered then
		local badge = Theme.label(top, "Tempered", { size = 16, title = true, color = Theme.GOLD })
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.fromScale(1, 0)
		badge.Size = UDim2.fromScale(0.4, 1)
		badge.TextXAlignment = Enum.TextXAlignment.Right
	end

	-- current rarity and the next strike's shatter chance
	local status = row(frame, 22, 2)
	local rarityLabel = Theme.label(status, "", { size = 18, bold = true })
	rarityLabel.Size = UDim2.fromScale(0.45, 1)
	local riskLabel = Theme.label(status, "", { size = 16, alignX = Enum.TextXAlignment.Right })
	riskLabel.AnchorPoint = Vector2.new(1, 0)
	riskLabel.Position = UDim2.fromScale(1, 0)
	riskLabel.Size = UDim2.fromScale(0.55, 1)

	if not info.keeps then
		local limitLabel = Theme.label(frame, "", { size = Theme.TEXT_SMALL, color = Theme.EMBER })
		local minutes = math.ceil(info.resetIn / 60)
		limitLabel.Text = `Hourly limit reached: this blade won't be kept and uses no charges (next in {minutes} min)`
		limitLabel.Size = UDim2.new(1, 0, 0, 22)
		limitLabel.LayoutOrder = 0
		limitLabel.TextWrapped = true
		limitLabel.AutomaticSize = Enum.AutomaticSize.Y
	end

	-- value bar: ticks where each rarity starts
	local bar = row(frame, 16, 3)
	bar.BackgroundTransparency = Theme.INK_ALPHA
	bar.BackgroundColor3 = Theme.INK
	Theme.stroke(bar, Theme.EDGE, 1, Theme.EDGE_ALPHA)
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = ForgeRules.RARITIES[1].color
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bar
	for _, rarity in ForgeRules.RARITIES do
		if rarity.value > 0 and not info.goal then
			local tick = Instance.new("Frame")
			tick.Name = `Tick{rarity.id}`
			tick.AnchorPoint = Vector2.new(0.5, 0)
			tick.BorderSizePixel = 0
			tick.BackgroundColor3 = rarity.color
			tick.Position = UDim2.fromScale(rarity.value / ForgeRules.MAX_VALUE, 0)
			tick.Size = UDim2.new(0, 2, 1, 0)
			tick.ZIndex = 2
			tick.Parent = bar
		end
	end

	-- heat pips and the White-hot countdown
	local heatRow = row(frame, 22, 4)
	local pipBox = Instance.new("Frame")
	pipBox.BackgroundTransparency = 1
	pipBox.Size = UDim2.fromScale(0.5, 1)
	pipBox.Parent = heatRow
	horizontal(pipBox, 4)
	local pips: { Frame } = {}
	for i = 1, ForgeRules.HEAT_MAX do
		local pip = Instance.new("Frame")
		pip.Name = `Heat{i}`
		pip.BorderSizePixel = 0
		pip.Size = UDim2.fromOffset(14, 14)
		Theme.corner(pip, 2)
		Theme.stroke(pip, Theme.EMBER, 1, 0.3)
		pip.Parent = pipBox
		pips[i] = pip
	end
	local hotLabel = Theme.label(heatRow, "", { size = 18, title = true, color = HOT_COLOR })
	hotLabel.AnchorPoint = Vector2.new(1, 0)
	hotLabel.Position = UDim2.fromScale(1, 0)
	hotLabel.Size = UDim2.fromScale(0.5, 1)
	hotLabel.TextXAlignment = Enum.TextXAlignment.Right
	hotLabel.Visible = false

	-- charges
	local chipRow = row(frame, 22, 5)
	horizontal(chipRow, Theme.SPACE.xs)
	local chips: { [string]: TextLabel } = {}
	for _, boost in ForgeRules.BOOSTS do
		local chip = Theme.label(chipRow, "", { size = Theme.TEXT_SMALL, color = Theme.GOLD })
		chip.Name = boost.id
		chip.AutomaticSize = Enum.AutomaticSize.X
		chip.Size = UDim2.fromOffset(0, 22)
		chip.TextWrapped = false
		chip.BackgroundTransparency = 0.15
		chip.BackgroundColor3 = Theme.INK
		chip.TextColor3 = Theme.GOLD
		Theme.corner(chip, 2)
		Theme.stroke(chip, Theme.EDGE, 1, Theme.EDGE_ALPHA)
		local chipPad = Instance.new("UIPadding")
		chipPad.PaddingLeft = UDim.new(0, Theme.SPACE.xs)
		chipPad.PaddingRight = UDim.new(0, Theme.SPACE.xs)
		chipPad.Parent = chip
		chips[boost.id] = chip
	end

	-- buttons (at least 44 px tall)
	local buttons = row(frame, 52, 6)
	horizontal(buttons, 8)
	local strikeButton = Theme.button(buttons, "STRIKE  [F]", 24)
	strikeButton.Name = "Strike"
	strikeButton.Size = UDim2.new(0.6, -4, 1, 0)
	local stopButton =
		Theme.button(buttons, if info.keeps and not info.goal then "Stop & keep  [X]" else "Stop  [X]", 16)
	stopButton.Name = "Stop"
	stopButton.Size = UDim2.new(0.4, -4, 1, 0)
	strikeButton.Activated:Connect(strike)
	stopButton.Activated:Connect(stop)

	local current: Panel = {
		anvil = anvil,
		frame = frame,
		fill = fill,
		rarityLabel = rarityLabel,
		riskLabel = riskLabel,
		pips = pips,
		hotLabel = hotLabel,
		chips = chips,
		strikeButton = strikeButton,
		stopButton = stopButton,
		conns = {},
		heat = 0,
		hotUntil = 0,
		riskAfter = 0,
		hitCount = 0,
		goal = info.goal,
		lastAt = os.clock(),
		ended = false,
	}
	panel = current

	local boosted = info.keeps and not info.goal
	-- the first strike's chance, worked out like the server does (Tempered and Steady Hand)
	local blade = ForgeRules.newBlade(
		info.tempered,
		boosted and charges("ForgeSteady") > 0,
		boosted and charges("ForgeLongHeat") > 0
	)
	setRisk(current, ForgeRules.risk(blade, 0))
	setRarity(current, ForgeRules.RARITIES[1], 0)
	paintPips(current, false)
	paintChips(current)

	for _, boost in ForgeRules.BOOSTS do
		table.insert(
			current.conns,
			Players.LocalPlayer:GetAttributeChangedSignal(boost.attribute):Connect(function()
				paintChips(current)
			end)
		)
	end
	local wasHot = false
	table.insert(
		current.conns,
		RunService.RenderStepped:Connect(function()
			local remaining = current.hotUntil - os.clock()
			local hot = remaining > 0
			current.hotLabel.Visible = hot
			if hot then
				current.hotLabel.Text = `WHITE-HOT {string.format("%.1f", remaining)}s`
			end
			if hot ~= wasHot then
				wasHot = hot
				paintPips(current, hot)
				if not hot then
					setRisk(current, current.riskAfter)
				end
			end
			if os.clock() - current.lastAt > STALE_SECONDS then
				StrikePanel.close()
			end
		end)
	)
	if context then
		context.Enabled = true
		Players.LocalPlayer:SetAttribute("KeysTaken", true) -- F strikes here: the abilities stay quiet
	end
end

-- The last Forge.Hit of the local session.
function StrikePanel.update(hit: Hit)
	local current = panel
	if not current then
		return
	end
	current.lastAt = os.clock()
	current.heat = hit.heat
	-- hotFor was the time left when the server sent it: take off the trip back to this client
	local ping = math.min(Players.LocalPlayer:GetNetworkPing(), hit.hotFor)
	current.hotUntil = if hit.hotFor > 0 then os.clock() + hit.hotFor - ping else 0
	current.riskAfter = hit.riskAfter
	current.hitCount += 1
	local hitCount = current.hitCount
	local rarity = ForgeRules.rarity(hit.rarity)
	if rarity then
		setRarity(current, rarity, hit.value)
	end
	-- a hit that arrives after its White-hot already ended shows the chance after it
	local hot = current.hotUntil > os.clock()
	setRisk(current, if hot then hit.risk else hit.riskAfter)
	paintPips(current, hot)
	paintChips(current)
	if hit.warded then
		current.riskLabel.Text = "Ward!"
		current.riskLabel.TextColor3 = Theme.GOLD
		task.delay(WARD_SECONDS, function()
			-- a newer hit has repainted the label; leave it alone
			if panel == current and current.hitCount == hitCount then
				setRisk(current, if os.clock() < current.hotUntil then hit.risk else current.riskAfter)
			end
		end)
	end
end

return StrikePanel
