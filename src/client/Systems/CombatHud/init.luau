--!strict
-- Combat HUD shell (display only, binds no ability keys): the skills bottom-right as round medallions (with a mouse or
-- gamepad a row, Q E R F C; on touch a cluster with Attack and Quick item), the ultimate's charge ring, chat window
-- placement, and the vitals and the system menu from the helper modules (the hotbar is the Hotbar system). Hook API for
-- Combat: setSlot, setCooldown, setUltCharge, quickItem (see MVP-SPEC).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Mana = require(ReplicatedStorage.Shared.Mana)
local Palette = require(ReplicatedStorage.Shared.ColorPaletteConfig)
local Icons = require(script.Parent.Parent.Icons)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)
local Menu = require(script.Menu)
local Vitals = require(script.Vitals)

local GOLD = Palette.ACCENT.AetherGold.color
local EDGE = 16 -- the skill row's distance from the right and bottom screen edges
local ROW = { "Ultimate", "Ability1", "Ability2", "Ability3", "Ability4" } -- left to right: Q E R F C
local NAME_ICONS = { Attack = "Attack", ["Wind Slash"] = "Blade" } -- bag-sheet icons for skills that bring none

local player = Players.LocalPlayer
local quickEvent = Instance.new("BindableEvent")

local CombatHud = {}
CombatHud.quickItem = quickEvent.Event -- fires when Z is tapped (Minimap decides tap versus hold-to-zoom)

-- `cost` is the skill's mana: shown on the slot, which greys while the player has less.
export type SlotInfo = { name: string, icon: string?, locked: boolean?, cost: number? }

type SlotView = {
	def: CombatUIConfig.Slot,
	frame: CanvasGroup,
	name: TextLabel,
	key: TextLabel,
	cost: TextLabel,
	icon: ImageLabel,
	overlay: Frame,
	countdown: TextLabel,
	diameter: number,
	locked: boolean,
	mana: number?,
	sweep: Tween?,
}

local views: { [string]: SlotView } = {}
local ring: Frame
local ringGradient: UIGradient
local ringLink: RBXScriptConnection? = nil
local screen: ScreenGui
local charge = 0
local cooling: { [string]: number } = {} -- slot id -> os.clock() when its cooldown ends
local coolingLoop = false
local started = false
local pendingSlots: { [string]: SlotInfo } = {} -- setSlot calls that came before start() built the views

local function diameterOf(kind: string): number
	if kind == "attack" then
		return CombatUIConfig.SIZES.attack
	elseif kind == "ultimate" then
		return CombatUIConfig.SIZES.ultimate
	elseif kind == "ability" then
		return CombatUIConfig.SIZES.ability
	end
	return CombatUIConfig.SIZES.small
end

-- The Attack centre's distance from the right screen edge on touch.
local function anchorX(scale: number): number
	return 8 + CombatUIConfig.SIZES.attack * scale / 2
end

-- Width of the skill row.
local function rowWidth(): number
	return #ROW * (CombatUIConfig.SIZES.skill + CombatUIConfig.HOTBAR.gap) - CombatUIConfig.HOTBAR.gap
end

local function circle(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function buildSlot(def: CombatUIConfig.Slot): SlotView
	local frame = Instance.new("CanvasGroup") -- clips the cooldown sweep to its rounded shape
	frame.Name = def.id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	circle(frame)
	Theme.brown(frame)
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

	return {
		def = def,
		frame = frame,
		name = name,
		key = key,
		cost = cost,
		icon = icon,
		overlay = overlay,
		countdown = countdown,
		diameter = diameterOf(def.kind),
		locked = false,
	}
end

-- Gold ring around the ultimate: rises with the charge, and at 1 shows rotating gold bands.
local function paintRing()
	if charge >= 1 then
		ringGradient.Transparency = NumberSequence.new(0)
		ringGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, GOLD),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 244, 214)),
			ColorSequenceKeypoint.new(0.7, GOLD),
			ColorSequenceKeypoint.new(1, GOLD),
		})
		if not ringLink then
			ringLink = RunService.Heartbeat:Connect(function(dt: number)
				ringGradient.Rotation = (ringGradient.Rotation + dt * 160) % 360 -- the only per-frame work in the HUD
			end)
		end
		return
	end
	if ringLink then
		ringLink:Disconnect()
		ringLink = nil
	end
	ringGradient.Color = ColorSequence.new(GOLD)
	ringGradient.Rotation = 270 -- offset 0 at the bottom: the ring fills upward
	ringGradient.Transparency = if charge <= 0
		then NumberSequence.new(1)
		else NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(math.min(charge, 0.998), 0), -- keypoints must stay below 1 and in order
			NumberSequenceKeypoint.new(math.min(charge, 0.998) + 0.001, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
end

local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = if touch then CombatUIConfig.SCALE.touch else CombatUIConfig.SCALE.desktop
	-- Roblox's jump button sizes itself from this same below-topbar area (the camera's size can lag behind it)
	local small = math.min(screen.AbsoluteSize.X, screen.AbsoluteSize.Y) <= 500
	-- Attack centre measured from the bottom-right corner. Touch: on the right edge, just above Roblox's jump button
	-- (its top is 90 px up on screens whose short side is 500 or less, 210 otherwise), so the arc fills the space
	-- under the time chip and clears the touch row (Theme.touchRowPosition).
	local ax, ay = anchorX(scale), 0
	if touch then
		local half = CombatUIConfig.SIZES.attack * scale / 2
		-- the Quick slot hangs lowest; it clears the small 70 px jump sideways but sits over the large 120 px one
		local below = math.max(half, (CombatUIConfig.OFFSETS.Quick.y + CombatUIConfig.SIZES.small / 2) * scale)
		ay = if small then 90 + 4 + half else 210 + 4 + below
	end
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
		view.key.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		if not touch then
			local at = table.find(ROW, id)
			view.frame.Visible = at ~= nil -- Attack, Dash and Quick keep their keys but need no button
			if at then
				local x = -EDGE - rowWidth() + (at - 1) * (across + bar.gap) + across / 2
				view.frame.Size = UDim2.fromOffset(across, across)
				view.frame.Position = UDim2.new(1, x, 1, -rowUp - across / 2)
			end
			continue
		end
		local off = CombatUIConfig.OFFSETS[id]
		local size = view.diameter * scale
		view.frame.Size = UDim2.fromOffset(size, size)
		view.frame.Position = UDim2.new(1, -ax + off.x * scale, 1, -ay + off.y * scale)
		view.frame.Visible = id ~= "Dash" -- touch dashes with the Movement button in the thumb row
	end
	local ultimate = views.Ultimate.frame
	ring.Size = ultimate.Size + UDim2.fromOffset(10, 10)
	ring.Position = ultimate.Position
	Vitals.layout(touch, scale)
	Menu.layout(touch)
end

-- How far the skill cluster reaches in from the right screen edge, in pixels (the ultimate ring's 5 px rim included),
-- so centred text such as the Chronicler's prose can stay clear of it.
function CombatHud.reach(): number
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if not touch then
		return EDGE + rowWidth() + 5
	end
	local scale = CombatUIConfig.SCALE.touch
	local far = 0
	for _, def in CombatUIConfig.SLOTS do
		local rim = if def.kind == "ultimate" then 5 else 0
		far = math.max(far, (diameterOf(def.kind) / 2 - CombatUIConfig.OFFSETS[def.id].x) * scale + rim)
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
		view.icon.ImageColor3 = if low then Theme.MUTED else Theme.TAN_LIGHT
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
	local sheetIcon = if locked then "Lock" else NAME_ICONS[info.name]
	if sheetIcon then
		Icons.setBag(view.icon, sheetIcon)
	else
		view.icon.Image = icon or ""
		view.icon.ImageRectSize, view.icon.ImageRectOffset = Vector2.zero, Vector2.zero
	end
	view.icon.Visible = view.icon.Image ~= ""
	view.icon.Size = if locked then UDim2.fromScale(0.38, 0.38) else UDim2.fromScale(0.6, 0.6) -- a small padlock
	view.name.Text = info.name
	view.name.Visible = not view.icon.Visible
	view.frame.BackgroundTransparency = if locked then 0.3 else Theme.GLASS_ALPHA
	view.locked, view.mana = locked, info.cost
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
					end
				elseif view then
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

function CombatHud.setUltCharge(fraction: number)
	charge = math.clamp(fraction, 0, 1)
	if started then -- before start() the charge is kept and painted when the ring is built
		paintRing()
	end
end

local function refreshWindSlash()
	if player:GetAttribute("WindSlash") == true then
		CombatHud.setSlot("Ability1", { name = "Wind Slash" })
	else
		CombatHud.setSlot("Ability1", { name = "", locked = true })
	end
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

	ring = Instance.new("Frame")
	ring.Name = "UltRing"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	circle(ring)
	ring.Parent = screen
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = ring
	ringGradient = Instance.new("UIGradient")
	ringGradient.Parent = stroke

	for _, def in CombatUIConfig.SLOTS do
		views[def.id] = buildSlot(def)
	end
	-- Before Combat fills them: the basics are named, abilities and the ultimate are locked.
	CombatHud.setSlot("Attack", { name = "Attack" })
	CombatHud.setSlot("Dash", { name = "Dash" })
	CombatHud.setSlot("Quick", { name = "Item", locked = true })
	CombatHud.setSlot("Ability2", { name = "", locked = true })
	CombatHud.setSlot("Ability3", { name = "", locked = true })
	CombatHud.setSlot("Ability4", { name = "", locked = true })
	CombatHud.setSlot("Ultimate", { name = "", locked = true })
	refreshWindSlash()
	player:GetAttributeChangedSignal("WindSlash"):Connect(refreshWindSlash)
	player:GetAttributeChangedSignal(Mana.ATTRIBUTE):Connect(checkMana)
	started = true
	for id, info in pendingSlots do -- Combat's early calls win over the defaults above
		CombatHud.setSlot(id, info)
	end
	table.clear(pendingSlots)
	paintRing()

	Vitals.build(screen)
	Menu.build(screen)
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout) -- follows the viewport and the safe insets

	Minimap.quickTap:Connect(function()
		quickEvent:Fire()
	end)
	Minimap.resized:Connect(layout) -- the menu row stands under the map, or beside it on touch
	placeChat()
end

return CombatHud
