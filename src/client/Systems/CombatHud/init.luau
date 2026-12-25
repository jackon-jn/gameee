--!strict
-- Combat HUD shell (display only, binds no ability keys): bottom-right skill cluster (Attack, Dash, Quick item, four
-- ability slots), chat window placement, and the vitals and the right-edge system menu
-- from the helper modules (the parchment hotbar is the Hotbar system). Hook API for Combat and
-- Abilities: setSlot, setCooldown, setCount, setMana, pressSlot, poor, onAbility, quickItem (see MVP-SPEC).
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)
local Menu = require(script.Menu)
local Vitals = require(script.Vitals)

local MENU_GAP = 6 -- between the system menu column and the top of the skill cluster
local NAME_MIN = 34 -- smallest slot whose name ("Locked") still fits at Theme's 8 px text floor

local quickEvent = Instance.new("BindableEvent")
local abilityEvent = Instance.new("BindableEvent") -- index, down

local CombatHud = {}
CombatHud.quickItem = quickEvent.Event -- fires when Z is tapped (Minimap decides tap versus hold-to-zoom)

export type SlotInfo = { name: string?, icon: string?, color: Color3?, locked: boolean? }

type SlotView = {
	def: CombatUIConfig.Slot,
	frame: CanvasGroup,
	name: TextLabel,
	key: TextLabel,
	icon: ImageLabel,
	overlay: Frame,
	countdown: TextLabel,
	count: TextLabel,
	flash: Frame,
	rim: UIStroke,
	press: UIScale,
	touch: TextButton?, -- abilities only
	diameter: number,
	sweep: Tween?,
}

local views: { [string]: SlotView } = {}
local screen: ScreenGui
local cooling: { [string]: number } = {} -- slot id -> os.clock() when its cooldown ends
local coolingLoop = false
local started = false
local pendingSlots: { [string]: SlotInfo } = {} -- setSlot calls that came before start() built the views

local function diameterOf(kind: string): number
	if kind == "attack" then
		return CombatUIConfig.SIZES.attack
	elseif kind == "ability" then
		return CombatUIConfig.SIZES.ability
	end
	return CombatUIConfig.SIZES.small
end

-- The Attack centre's distance from the right screen edge: touch hugs the edge, desktop leaves room for key labels.
local function anchorX(touch: boolean, scale: number): number
	return if touch then 8 + CombatUIConfig.SIZES.attack * scale / 2 else 56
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
	local frame = Instance.new("CanvasGroup") -- clips the cooldown sweep to the circle
	frame.Name = def.id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Theme.INK
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	circle(frame)
	local rim = Theme.stroke(frame, Theme.GOLD, 2, 0.35)
	local press = Instance.new("UIScale")
	press.Parent = frame
	frame.Parent = screen

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.46)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.ImageColor3 = Theme.PARCHMENT
	icon.Visible = false
	icon.Parent = frame

	local name = Theme.label(frame, "", { size = 11, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center })
	name.Position = UDim2.fromScale(0.08, 0.1)
	name.Size = UDim2.fromScale(0.84, 0.55)

	local key =
		Theme.label(frame, def.key, { size = 11, bold = true, color = Theme.GOLD, alignX = Enum.TextXAlignment.Center })
	key.Position = UDim2.fromScale(0, 0.68)
	key.Size = UDim2.fromScale(1, 0.3)
	key.TextWrapped = false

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

	local index = tonumber(string.match(def.id, "^Ability(%d)$"))
	return {
		def = def,
		frame = frame,
		name = name,
		key = key,
		icon = icon,
		overlay = overlay,
		countdown = countdown,
		count = count,
		flash = flash,
		rim = rim,
		press = press,
		touch = if index then touchButton(frame, index) else nil,
		diameter = diameterOf(def.kind),
	}
end

local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local scale = if touch then CombatUIConfig.SCALE.touch else CombatUIConfig.SCALE.desktop
	-- Roblox's jump button sizes itself from this same below-topbar area (the camera's size can lag behind it)
	local small = math.min(screen.AbsoluteSize.X, screen.AbsoluteSize.Y) <= 500
	-- Attack centre measured from the bottom-right corner. Touch: on the right edge, just above Roblox's jump button
	-- (its top is 90 px up on screens whose short side is 500 or less, 210 otherwise), so the arc fills the space
	-- under the time chip and clears the touch row (Theme.touchRowPosition).
	local ax, ay = anchorX(touch, scale), 76
	if touch then
		local half = CombatUIConfig.SIZES.attack * scale / 2
		-- the Quick slot hangs lowest; it clears the small 70 px jump sideways but sits over the large 120 px one
		local below = math.max(half, (CombatUIConfig.OFFSETS.Quick.y + CombatUIConfig.SIZES.small / 2) * scale)
		ay = if small then 90 + 4 + half else 210 + 4 + below
	end
	for id, view in views do
		local off = CombatUIConfig.OFFSETS[id]
		local size = view.diameter * scale
		view.frame.Size = UDim2.fromOffset(size, size)
		view.frame.Position = UDim2.new(1, -ax + off.x * scale, 1, -ay + off.y * scale)
		view.count.Position = view.frame.Position + UDim2.fromOffset(0, -size * 0.48) -- centred: a word must not reach the next slot
		view.key.Text = if gamepad then view.def.pad else view.def.key
		view.key.Visible = not touch
		if view.touch then
			view.touch.Visible = touch -- a mouse click on the slot is an attack like any other
		end
		view.name.Visible = not view.icon.Visible and size >= NAME_MIN
		view.frame.Visible = not (touch and id == "Dash") -- touch dashes with the Movement button in the thumb row
		view.name.TextSize = 11
	end
	Vitals.layout(touch, scale)
	-- the menu column stops above Ability4, the highest slot under the right edge
	local floor = ay - (CombatUIConfig.OFFSETS.Ability4.y - CombatUIConfig.SIZES.ability / 2) * scale + MENU_GAP
	Menu.layout(touch, small, floor)
end

-- How far the skill cluster reaches in from the right screen edge, in pixels, so centred text (the Chronicler) stays clear.
function CombatHud.reach(): number
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = if touch then CombatUIConfig.SCALE.touch else CombatUIConfig.SCALE.desktop
	local far = 0
	for _, def in CombatUIConfig.SLOTS do
		far = math.max(far, (diameterOf(def.kind) / 2 - CombatUIConfig.OFFSETS[def.id].x) * scale)
	end
	return anchorX(touch, scale) + far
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
	view.icon.Visible = icon ~= nil and icon ~= ""
	view.icon.Image = icon or ""
	view.icon.ImageColor3 = info.color or Theme.PARCHMENT
	local name = info.name or ""
	view.name.Text = if name == "" and locked then "Locked" else name
	view.name.Visible = not view.icon.Visible and view.frame.Size.X.Offset >= NAME_MIN
	local fade = if locked then 0.55 else 0
	view.name.TextTransparency = fade
	view.icon.ImageTransparency = fade
	view.frame.BackgroundTransparency = if locked then 0.5 else 0.25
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
		view.count.Visible = text ~= nil and text ~= ""
	end
end

function CombatHud.setMana(value: number, max: number)
	Vitals.setMana(value, max)
end

-- Calls back when a finger goes down on ability slot `index` (1 to 4) and when it lifts.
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
	for i = 1, 4 do
		CombatHud.setSlot(`Ability{i}`, { locked = true })
	end
	started = true
	for id, info in pendingSlots do -- early calls win over the defaults above
		CombatHud.setSlot(id, info)
	end
	table.clear(pendingSlots)

	Vitals.build(screen)
	Menu.build(screen)
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout) -- follows the viewport and the safe insets

	Minimap.quickTap:Connect(function()
		quickEvent:Fire()
	end)
	placeChat()
end

return CombatHud
