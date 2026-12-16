--!strict
-- Combat HUD shell (display only, binds no ability keys): bottom-right skill cluster (Attack, Dash, Quick item, four
-- ability slots, ultimate with a charge ring), right-edge Bookmarks, chat window placement, and the vitals and system
-- menu from the helper modules. Hook API for Combat: setSlot, setCooldown, setUltCharge, quickItem (see MVP-SPEC).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Palette = require(ReplicatedStorage.Shared.ColorPaletteConfig)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)
local Menu = require(script.Menu)
local Vitals = require(script.Vitals)

local GOLD = Palette.ACCENT.AetherGold.color
local BOOKMARK_GAP = 6
local BOOKMARK_MIN = 26 -- smallest bookmark a short window shrinks to
local NAME_MIN = 34 -- smallest slot whose name ("Locked") still fits at Theme's 8 px text floor

local player = Players.LocalPlayer
local quickEvent = Instance.new("BindableEvent")

local CombatHud = {}
CombatHud.quickItem = quickEvent.Event -- fires when Z is tapped (Minimap decides tap versus hold-to-zoom)

export type SlotInfo = { name: string, icon: string?, locked: boolean? }

type SlotView = {
	def: CombatUIConfig.Slot,
	frame: CanvasGroup,
	name: TextLabel,
	key: TextLabel,
	icon: ImageLabel,
	overlay: Frame,
	countdown: TextLabel,
	diameter: number,
	sweep: Tween?,
}

local views: { [string]: SlotView } = {}
local bookmarkPanels: { Frame } = {}
local bookmarkColumn: Frame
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

-- The Attack centre's distance from the right screen edge: touch hugs the edge, desktop leaves room for key labels.
local function anchorX(touch: boolean, scale: number): number
	return if touch then 8 + CombatUIConfig.SIZES.attack * scale / 2 else 56
end

local function circle(frame: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
end

local function buildSlot(def: CombatUIConfig.Slot): SlotView
	local frame = Instance.new("CanvasGroup") -- clips the cooldown sweep to the circle
	frame.Name = def.id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = Theme.INK
	frame.BackgroundTransparency = 0.25
	frame.BorderSizePixel = 0
	circle(frame)
	Theme.stroke(frame, Theme.GOLD, 2, 0.35)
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

	return {
		def = def,
		frame = frame,
		name = name,
		key = key,
		icon = icon,
		overlay = overlay,
		countdown = countdown,
		diameter = diameterOf(def.kind),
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
		view.key.Visible = not touch
		view.name.Visible = not view.icon.Visible and size >= NAME_MIN
		view.frame.Visible = not (touch and id == "Dash") -- touch dashes with the Movement button in the thumb row
		view.name.TextSize = 11
		if id == "Ultimate" then
			local outer = size + 10
			ring.Size = UDim2.fromOffset(outer, outer)
			ring.Position = view.frame.Position
		end
	end
	Vitals.layout(touch, scale)
	-- Bookmarks hang under the menu readout and stop above whatever sits under the right edge: Ability4 on desktop,
	-- Roblox's jump button on touch. Short windows shrink them rather than overlap.
	local top = Menu.layout(touch, small) + BOOKMARK_GAP
	local floor = ay - (CombatUIConfig.OFFSETS.Ability4.y - CombatUIConfig.SIZES.ability / 2) * scale + BOOKMARK_GAP
	-- shortcut: the four slots are locked placeholders, so small phones drop them; place them when they carry content
	bookmarkColumn.Visible = not (touch and small)
	local count = CombatUIConfig.BOOKMARKS
	local fit = (screen.AbsoluteSize.Y - floor - top - (count - 1) * BOOKMARK_GAP) / count
	local book = math.floor(math.clamp(fit, BOOKMARK_MIN, CombatUIConfig.SIZES.bookmark * scale))
	bookmarkColumn.Position = UDim2.new(1, -8, 0, top)
	bookmarkColumn.Size = UDim2.fromOffset(book, count * book + (count - 1) * BOOKMARK_GAP)
	for _, panel in bookmarkPanels do
		panel.Size = UDim2.fromOffset(book, book)
		local lock = panel:FindFirstChild("Lock") :: TextLabel
		lock.Visible = book >= 32 -- below that "Locked" no longer fits at Theme's 8 px floor
	end
end

-- How far the skill cluster reaches in from the right screen edge, in pixels (the ultimate ring's 5 px rim included),
-- so centred text such as the Chronicler's prose can stay clear of it.
function CombatHud.reach(): number
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = if touch then CombatUIConfig.SCALE.touch else CombatUIConfig.SCALE.desktop
	local far = 0
	for _, def in CombatUIConfig.SLOTS do
		local rim = if def.kind == "ultimate" then 5 else 0
		far = math.max(far, (diameterOf(def.kind) / 2 - CombatUIConfig.OFFSETS[def.id].x) * scale + rim)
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
	view.name.Text = if info.name ~= "" then info.name else if locked then "Locked" else ""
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

local function buildBookmarks()
	bookmarkColumn = Instance.new("Frame")
	bookmarkColumn.Name = "Bookmarks"
	bookmarkColumn.AnchorPoint = Vector2.new(1, 0)
	bookmarkColumn.BackgroundTransparency = 1
	bookmarkColumn.Parent = screen
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, BOOKMARK_GAP)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = bookmarkColumn
	for i = 1, CombatUIConfig.BOOKMARKS do
		local panel = Theme.panel(bookmarkColumn, `Bookmark{i}`)
		panel.LayoutOrder = i
		local number = Theme.label(panel, tostring(i), { size = 12, bold = true, color = Theme.GOLD })
		number.Position = UDim2.fromOffset(4, 1)
		number.Size = UDim2.fromOffset(14, 14)
		local lock =
			Theme.label(panel, "Locked", { size = 9, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center })
		lock.Name = "Lock"
		lock.Position = UDim2.fromScale(0.05, 0.3)
		lock.Size = UDim2.fromScale(0.9, 0.6)
		table.insert(bookmarkPanels, panel)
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
	started = true
	for id, info in pendingSlots do -- Combat's early calls win over the defaults above
		CombatHud.setSlot(id, info)
	end
	table.clear(pendingSlots)
	paintRing()

	buildBookmarks()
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
