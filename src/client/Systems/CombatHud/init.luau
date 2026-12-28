--!strict
-- Combat HUD shell (display only, binds no ability keys): the skills bottom-right as round medallions (with a mouse or
-- gamepad a row, Q E R, with the other set small above it; on touch a cluster with Attack and Quick item), chat window placement, and the vitals and the
-- system menu from the helper modules (the hotbar is the Hotbar system). Hook API for Combat and Abilities: setSlot,
-- setCooldown, setCount, pressSlot, poor, onAbility, quickItem (see MVP-SPEC).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Mana = require(ReplicatedStorage.Shared.Mana)
local Icons = require(script.Parent.Parent.Icons)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)
local Menu = require(script.Menu)
local Passive = require(script.Passive)
local Vitals = require(script.Vitals)

local EDGE = 16 -- the skill row's distance from the right and bottom screen edges
local KEYS = 3 -- abilities in a set, left to right: Q E R
local WAITING = 12 -- the set that waits stands this far above the one in use
local NAME_ICONS = { Attack = "Attack" } -- bag-sheet icons for slots that bring none
local player = Players.LocalPlayer

local quickEvent = Instance.new("BindableEvent")
local abilityEvent = Instance.new("BindableEvent") -- index (0: the swap button), down

local CombatHud = {}
CombatHud.quickItem = quickEvent.Event -- fires when Z is tapped (Minimap decides tap versus hold-to-zoom)

-- `cost` is the ability's mana: shown on the slot, which greys while the player has less.
export type SlotInfo = { name: string?, icon: string?, color: Color3?, locked: boolean?, cost: number? }

type SlotView = {
	def: CombatUIConfig.Slot,
	frame: CanvasGroup,
	name: TextLabel,
	key: TextLabel,
	cost: TextLabel,
	icon: ImageLabel,
	overlay: Frame,
	countdown: TextLabel,
	count: TextLabel,
	flash: Frame,
	rim: UIStroke,
	press: UIScale,
	touch: TextButton?, -- abilities and Swap only
	diameter: number,
	locked: boolean,
	mana: number?,
	tint: Color3,
	sweep: Tween?,
}

local views: { [string]: SlotView } = {}
local screen: ScreenGui
local cooling: { [string]: number } = {} -- slot id -> os.clock() when its cooldown ends
local coolingLoop = false
local started = false
local set = 1 -- the set of abilities on the keys, 1 or 2
local pendingSlots: { [string]: SlotInfo } = {} -- setSlot calls that came before start() built the views

local function diameterOf(kind: string): number
	if kind == "attack" then
		return CombatUIConfig.SIZES.attack
	elseif kind == "ability" then
		return CombatUIConfig.SIZES.ability
	end
	return CombatUIConfig.SIZES.small
end

-- The Attack centre's distance from the right screen edge on touch.
local function anchorX(scale: number): number
	return 8 + CombatUIConfig.SIZES.attack * scale / 2
end

-- The Attack centre's distance from the bottom screen edge on touch: just above Roblox's jump button (its top is 90 px up
-- on screens whose short side is 500 or less, 210 otherwise), so the arc fills the space under the time chip and clears
-- the touch row (Theme.touchRowPosition).
local function anchorY(scale: number): number
	local half = CombatUIConfig.SIZES.attack * scale / 2
	-- Roblox's jump button sizes itself from this same below-topbar area (the camera's size can lag behind it)
	if math.min(screen.AbsoluteSize.X, screen.AbsoluteSize.Y) <= 500 then
		return 90 + 4 + half
	end
	-- the Quick slot hangs lowest; it clears the small 70 px jump sideways but sits over the large 120 px one
	return 210 + 4 + math.max(half, (CombatUIConfig.OFFSETS.Quick.y + CombatUIConfig.SIZES.small / 2) * scale)
end

-- Width of the skill row.
local function rowWidth(): number
	return KEYS * (CombatUIConfig.SIZES.skill + CombatUIConfig.HOTBAR.gap) - CombatUIConfig.HOTBAR.gap
end

local function circle(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

-- An invisible button over an ability slot that reports the finger on it until that finger lifts, wherever it is then.
local function touchButton(parent: Instance, index: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = "Touch"
	button.Text = ""
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromScale(1, 1)
	button.ZIndex = 8
	button.Parent = parent
	button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or input.UserInputState ~= Enum.UserInputState.Begin then
			return -- a finger that slides onto the slot does not press it
		end
		abilityEvent:Fire(index, true)
		local lifted: RBXScriptConnection
		lifted = UserInputService.InputEnded:Connect(function(ended: InputObject)
			if ended == input then
				lifted:Disconnect()
				abilityEvent:Fire(index, false)
			end
		end)
	end)
	return button
end

local function buildSlot(def: CombatUIConfig.Slot): SlotView
	local frame = Instance.new("CanvasGroup") -- clips the cooldown sweep to its rounded shape
	frame.Name = def.id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	circle(frame)
	Theme.brown(frame)
	local rim = frame:FindFirstChildOfClass("UIStroke") :: UIStroke -- the gold edge `poor` turns red
	local press = Instance.new("UIScale")
	press.Parent = frame
	frame.Parent = screen

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.46)
	icon.ImageColor3 = Theme.TAN_LIGHT
	icon.Visible = false
	icon.Parent = frame

	local name = Theme.label(frame, "", { size = 11, color = Theme.TAN_LIGHT, alignX = Enum.TextXAlignment.Center })
	name.Position = UDim2.fromScale(0.1, 0.22)
	name.Size = UDim2.fromScale(0.8, 0.46)
	name.TextScaled = true -- a phone's circles are 32 px wide: a long name shrinks instead of losing letters

	-- Small text on the circle's top or bottom edge.
	local function edgeLabel(text: string, color: Color3, y: UDim): TextLabel
		local label =
			Theme.label(frame, text, { size = 11, bold = true, color = color, alignX = Enum.TextXAlignment.Center })
		label.Position = UDim2.new(UDim.new(), y)
		label.Size = UDim2.new(1, 0, 0, 13)
		label.TextStrokeColor3 = Theme.INK
		label.TextStrokeTransparency = 0
		label.ZIndex = 6
		return label
	end
	local key = edgeLabel(def.key, Theme.TAN_LIGHT, UDim.new(1, -15))
	local cost = edgeLabel("", Theme.MANA, UDim.new(0, 2))

	local overlay = Instance.new("Frame") -- shrinks from full to nothing over the cooldown
	overlay.AnchorPoint = Vector2.new(0, 1)
	overlay.Position = UDim2.fromScale(0, 1)
	overlay.Size = UDim2.fromScale(1, 0)
	overlay.BackgroundColor3 = Theme.SHADOW
	overlay.BackgroundTransparency = 0.4
	overlay.BorderSizePixel = 0
	overlay.ZIndex = 5
	overlay.Parent = frame

	local countdown =
		Theme.label(frame, "", { size = 16, bold = true, color = Theme.TEXT, alignX = Enum.TextXAlignment.Center })
	countdown.Size = UDim2.fromScale(1, 1)
	countdown.ZIndex = 6
	countdown.TextWrapped = false

	local flash = Instance.new("Frame") -- lights up for a moment when the cooldown ends
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Theme.PARCHMENT
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 7
	flash.Parent = frame

	-- beside the frame, not in it, so the circle does not cut it off
	local count =
		Theme.label(screen, "", { size = 11, bold = true, color = Theme.TEXT, alignX = Enum.TextXAlignment.Center })
	count.Name = def.id .. "Count"
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.AutomaticSize = Enum.AutomaticSize.X
	count.Size = UDim2.fromOffset(16, 16)
	count.BackgroundColor3 = Theme.INK
	count.BackgroundTransparency = 0.1
	count.TextWrapped = false
	count.ZIndex = 9
	count.Visible = false
	Theme.corner(count, 8)

	local index = if def.kind == "swap" then 0 else tonumber(string.match(def.id, "^Ability(%d)$"))
	return {
		def = def,
		frame = frame,
		name = name,
		key = key,
		cost = cost,
		icon = icon,
		overlay = overlay,
		countdown = countdown,
		count = count,
		flash = flash,
		rim = rim,
		press = press,
		touch = if index then touchButton(frame, index) else nil,
		diameter = diameterOf(def.kind),
		locked = false,
		tint = Theme.TAN_LIGHT,
	}
end

local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local scale = if touch then CombatUIConfig.SCALE.touch else CombatUIConfig.SCALE.desktop
	local ax, ay = anchorX(scale), anchorY(scale) -- the Attack centre from the bottom-right corner, on touch
	local riding = player:GetAttribute("Riding") == true -- a rider has no abilities, and the mount has their keys
	local width = screen.AbsoluteSize.X
	local bar, across = CombatUIConfig.HOTBAR, CombatUIConfig.SIZES.skill
	-- a window too narrow for the hotbar and the skills side by side lifts the skills above the row
	-- and one too narrow for the vitals beside them lifts them above the vitals too
	local free = width / 2 - rowWidth() - EDGE - bar.gap
	local rowUp = EDGE
	if free < CombatUIConfig.VITALS.width / 2 then
		rowUp = CombatUIConfig.stackTop(false)
	elseif free < CombatUIConfig.bottomRow(width).half then
		rowUp = bar.bottom + bar.slot + bar.gap
	end
	for id, view in views do
		view.count.Visible = view.count.Text ~= "" and not riding
		view.key.Text = if gamepad then view.def.pad else view.def.key
		view.key.Visible = not touch
		view.cost.Position = if touch then UDim2.new(0, 0, 1, -14) else UDim2.fromOffset(0, 2) -- a small circle's name reaches the top
		if view.touch then
			view.touch.Visible = touch -- a mouse click on the slot is an attack like any other
		end
		if not touch then
			local index = if id == "Swap" then 0 else tonumber(string.match(id, "^Ability(%d)$"))
			view.frame.Visible = index ~= nil and not riding -- Attack, Dash and Quick keep their keys but need no button
			if index then
				local active = math.ceil(index / KEYS) == set
				local at = if index == 0 then 0 else (index - 1) % KEYS + 1 -- Swap stands left of the set that waits
				local x = -EDGE - rowWidth() + (at - 1) * (across + bar.gap) + across / 2
				local size = if active then across else CombatUIConfig.SIZES.small
				local up = if active then across / 2 else across + WAITING + size / 2
				view.frame.Size = UDim2.fromOffset(size, size)
				view.frame.Position = UDim2.new(1, x, 1, -rowUp - up)
				view.count.Position = view.frame.Position + UDim2.fromOffset(0, -size * 0.48)
				view.key.Visible = active or index == 0
				view.cost.Visible = active
				view.countdown.TextSize = if active then 16 else 12
			elseif id == "Attack" then -- no button, but the hits to the weapon's power still show, over the row
				view.count.Position =
					UDim2.new(1, -EDGE - across / 2, 1, -rowUp - across - WAITING - CombatUIConfig.SIZES.small - 22)
			end
			continue
		end
		local off = CombatUIConfig.OFFSETS[id]
		local size = view.diameter * scale
		view.frame.Size = UDim2.fromOffset(size, size)
		view.frame.Position = UDim2.new(1, -ax + off.x * scale, 1, -ay + off.y * scale)
		view.count.Position = view.frame.Position + UDim2.fromOffset(0, -size * 0.48) -- centred: a word must not reach the next slot
		local index = tonumber(string.match(id, "^Ability(%d)$"))
		local hidden = if index then riding or math.ceil(index / KEYS) ~= set else riding and id == "Swap"
		view.cost.Visible, view.countdown.TextSize = true, 16
		view.count.Visible = view.count.Visible and not hidden
		view.frame.Visible = id ~= "Dash" and not hidden -- touch dashes with the Movement button in the thumb row
	end
	Vitals.layout(touch)
	Passive.layout(touch, width)
	Menu.layout(touch)
end

-- The bottom-right corner of a rider's extra touch button: left of Attack, where the hidden abilities were, above Quick.
function CombatHud.riderSpot(): UDim2
	local scale = CombatUIConfig.SCALE.touch
	local left = anchorX(scale) + CombatUIConfig.SIZES.attack * scale / 2 + 8
	return UDim2.new(1, -left, 1, -(anchorY(scale) - 10))
end

-- How far the skill cluster reaches in from the right screen edge, in pixels, so centred text (the Chronicler) stays clear.
function CombatHud.reach(): number
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if not touch then
		return EDGE + rowWidth() + 5
	end
	local scale = CombatUIConfig.SCALE.touch
	local far = 0
	for _, def in CombatUIConfig.SLOTS do
		far = math.max(far, (diameterOf(def.kind) / 2 - CombatUIConfig.OFFSETS[def.id].x) * scale)
	end
	return anchorX(scale) + far
end

-- Greys the skills the player's mana does not cover, and looks again when the first of them is affordable. Only a look:
-- the server's Mana.trySpend decides.
local manaCheck = 0
local function checkMana()
	manaCheck += 1
	local mine = manaCheck
	local mana, short = Mana.of(player), math.huge
	for _, view in views do
		local missing = (view.mana or 0) - mana
		local low = missing > 0
		if low then
			short = math.min(short, missing)
		end
		view.icon.ImageColor3 = if low then Theme.MUTED else view.tint
		view.icon.ImageTransparency = if low then 0.6 elseif view.locked then 0.35 else 0
		view.name.TextTransparency = if low then 0.5 else 0
	end
	if short < math.huge then
		task.delay(short / Mana.REGEN + 0.05, function()
			if manaCheck == mine then
				checkMana()
			end
		end)
	end
end

function CombatHud.setSlot(slotId: string, info: SlotInfo)
	local view = views[slotId]
	if not view then
		if not started then
			pendingSlots[slotId] = info
		end
		return
	end
	local locked = info.locked == true
	local icon = info.icon
	local name = info.name or ""
	local sheetIcon = if locked then "Lock" else NAME_ICONS[name]
	if sheetIcon then
		Icons.setBag(view.icon, sheetIcon)
	else
		view.icon.Image = icon or ""
		view.icon.ImageRectSize, view.icon.ImageRectOffset = Vector2.zero, Vector2.zero
	end
	view.icon.Visible = view.icon.Image ~= ""
	view.icon.Size = if locked then UDim2.fromScale(0.38, 0.38) else UDim2.fromScale(0.6, 0.6) -- a small padlock
	view.name.Text = name
	view.name.Visible = not view.icon.Visible
	view.frame.BackgroundTransparency = if locked then 0.3 else Theme.GLASS_ALPHA
	view.locked, view.mana, view.tint = locked, info.cost, info.color or Theme.TAN_LIGHT
	view.cost.Text = if info.cost then tostring(info.cost) else ""
	checkMana()
end

local function finishCooldown(view: SlotView)
	if view.sweep then
		view.sweep:Cancel()
		view.sweep = nil
	end
	view.overlay.Size = UDim2.fromScale(1, 0)
	view.countdown.Text = ""
	view.name.TextTransparency = view.icon.ImageTransparency -- the same fade setSlot gave both
end

local function coolingTick()
	if coolingLoop then
		return
	end
	coolingLoop = true
	task.spawn(function()
		while next(cooling) do
			local now = os.clock()
			for id, ends in cooling do
				local view = views[id]
				local left = ends - now
				if left <= 0 then
					cooling[id] = nil
					if view then
						finishCooldown(view)
						view.flash.BackgroundTransparency = 0.35
						TweenService:Create(view.flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
					end
				elseif view then
					view.name.TextTransparency = 1 -- the number stands where the name is
					view.countdown.Text = if left >= 10 then tostring(math.ceil(left)) else string.format("%.1f", left)
				end
			end
			task.wait(0.1)
		end
		coolingLoop = false
	end)
end

-- shortcut: a cooldown set before start() is dropped (nothing can be on cooldown before the HUD exists); buffer it if Combat ever does
function CombatHud.setCooldown(slotId: string, seconds: number)
	local view = views[slotId]
	if not view then
		return
	end
	if seconds <= 0 then
		cooling[slotId] = nil
		finishCooldown(view)
		return
	end
	cooling[slotId] = os.clock() + seconds
	if view.sweep then
		view.sweep:Cancel()
	end
	view.overlay.Size = UDim2.fromScale(1, 1)
	local sweep = TweenService:Create(
		view.overlay,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ Size = UDim2.fromScale(1, 0) }
	)
	view.sweep = sweep
	sweep:Play()
	coolingTick()
end

-- A short press-in, when the ability's key goes down.
function CombatHud.pressSlot(slotId: string)
	local view = views[slotId]
	if view then
		view.press.Scale = 0.88
		TweenService:Create(view.press, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

-- Not enough mana: a dull red rim and a short shake.
function CombatHud.poor(slotId: string)
	local view = views[slotId]
	if not view then
		return
	end
	view.rim.Color = Theme.WAX
	TweenService:Create(view.rim, TweenInfo.new(0.4), { Color = Theme.GOLD }):Play()
	if not GuiService.ReducedMotionEnabled then
		view.frame.Rotation = -7
		TweenService:Create(view.frame, TweenInfo.new(0.35, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	end
end

-- A small text on the slot's rim (charges, "again", the hits to a weapon's power); nil takes it away.
function CombatHud.setCount(slotId: string, text: string?)
	local view = views[slotId]
	if view then
		view.count.Text = text or ""
		local empty = view.count.Text == ""
		view.count.Visible = not empty and player:GetAttribute("Riding") ~= true -- a rider's slots are put away
		view.cost.Visible = empty -- they share the top rim
	end
end

-- Puts set 1 or 2 of the abilities on the keys: large, and the other one small above it (on touch hidden).
function CombatHud.showSet(which: number)
	set = which
	if started then
		layout()
		CombatHud.pressSlot("Swap")
	end
end

-- Calls back when a finger goes down on ability slot `index` (1 to 6, 0 is the swap button) and when it lifts.
function CombatHud.onAbility(callback: (index: number, down: boolean) -> ())
	abilityEvent.Event:Connect(callback)
end

-- Chat bottom-left with a lighter background. pcall: a property may not be settable in every client.
local function placeChat()
	local ok, err = pcall(function()
		local config = TextChatService.ChatWindowConfiguration
		config.HorizontalAlignment = Enum.HorizontalAlignment.Left
		config.VerticalAlignment = Enum.VerticalAlignment.Bottom
		config.BackgroundTransparency = 0.6
	end)
	if not ok then
		warn("CombatHud: chat window not placed: " .. tostring(err))
	end
end

function CombatHud.start()
	screen = Theme.screen("CombatHud", 6)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	for _, def in CombatUIConfig.SLOTS do
		views[def.id] = buildSlot(def)
	end
	-- Before Combat and Abilities fill them: the basics are named, the abilities are locked.
	CombatHud.setSlot("Attack", { name = "Attack" })
	CombatHud.setSlot("Dash", { name = "Dash" })
	CombatHud.setSlot("Quick", { name = "Item", locked = true })
	CombatHud.setSlot("Swap", { name = "Swap" })
	for i = 1, KEYS * 2 do
		CombatHud.setSlot(`Ability{i}`, { locked = true })
	end
	player:GetAttributeChangedSignal(Mana.ATTRIBUTE):Connect(checkMana)
	started = true
	for id, info in pendingSlots do -- early calls win over the defaults above
		CombatHud.setSlot(id, info)
	end
	table.clear(pendingSlots)

	Vitals.build(screen)
	Passive.build(screen)
	Menu.build(screen)
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	player:GetAttributeChangedSignal("Riding"):Connect(layout)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout) -- follows the viewport and the safe insets

	Minimap.quickTap:Connect(function()
		quickEvent:Fire()
	end)
	Minimap.resized:Connect(layout) -- the menu row stands under the map, or beside it on touch
	placeChat()
end

return CombatHud
