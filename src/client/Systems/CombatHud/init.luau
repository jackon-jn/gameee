--!strict
-- Combat HUD shell (display only, binds no ability keys): the skills as round medallions and the two potions (with a
-- mouse or gamepad one line bottom centre, Q E R F then the potions; on touch the skills on an arc round the jump
-- button, and Tools and the potions bottom centre), chat window placement, and the vitals and the system menu from the
-- helper modules (the tool bar is the Hotbar system). Hook API for Combat and Abilities: setSlot,
-- setCooldown, setCount, pressSlot, poor, onAbility, quickItem (see MVP-SPEC).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Abilities = require(ReplicatedStorage.Shared.Abilities)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Mana = require(ReplicatedStorage.Shared.Mana)
local Net = require(ReplicatedStorage.Shared.Net)
local Hotbar = require(script.Parent.Hotbar)
local Icons = require(script.Parent.Parent.Icons)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)
local Menu = require(script.Menu)
local Vitals = require(script.Vitals)

local ROW = { "Ability1", "Ability2", "Ability3", "Ability4", "Potion1", "Potion2" } -- the line, left to right
local NAME_ICONS = { Attack = "Attack" } -- bag-sheet icons for slots that bring none
-- A skill's picture by its role, from the bag sheet; the slot tints it with the element's colour.
local ROLE_ICONS = {
	Projectile = "Fireball",
	Dash = "Blink",
	Melee = "Attack",
	Defence = "Defense",
	Heal = "Health",
	Buff = "Speed",
	Control = "Starglass",
	Zone = "Amethyst",
	Trap = "WardenSigil",
	Summon = "Head",
	Transformation = "GolemCore",
	Counter = "OffHand",
}
local player = Players.LocalPlayer

local quickEvent = Instance.new("BindableEvent")
local abilityEvent = Instance.new("BindableEvent") -- index, down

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
	touch: TextButton?, -- abilities only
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
local pendingSlots: { [string]: SlotInfo } = {} -- setSlot calls that came before start() built the views

-- A screen whose short side is over 500 px has Roblox's large jump button.
-- Measured below the top bar, as Roblox's jump button measures it.
local function bigScreen(): boolean
	local size = if screen then screen.AbsoluteSize else workspace.CurrentCamera.ViewportSize
	return math.min(size.X, size.Y) > 500
end

-- A name as it fits a 46 px circle at the smallest text size: a long one becomes its initials or first letters.
local function circleName(name: string): string
	if #name <= 6 then
		return name
	end
	local words = string.split(name, " ")
	if #words == 1 then
		return string.sub(name, 1, 4)
	end
	local initials = ""
	for i = 1, math.min(#words, 3) do
		initials ..= string.sub(words[i], 1, 1)
	end
	return initials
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
	name.Position = UDim2.fromScale(0.04, 0.22)
	name.Size = UDim2.fromScale(0.92, 0.46)
	name.TextScaled = true -- a long name shrinks or wraps in the circle

	-- Small text on the circle's top or bottom edge.
	local function edgeLabel(text: string, color: Color3, y: UDim): TextLabel
		local label =
			Theme.label(frame, text, { size = 14, bold = true, color = color, alignX = Enum.TextXAlignment.Center })
		label.Position = UDim2.new(UDim.new(), y)
		label.Size = UDim2.new(1, 0, 0, 16)
		label.TextStrokeColor3 = Theme.INK
		label.TextStrokeTransparency = 0
		label.ZIndex = 6
		return label
	end
	local key = edgeLabel(def.key, Theme.TAN_LIGHT, UDim.new(1, -17))
	local cost = edgeLabel("", Theme.MANA, UDim.new(0, 2))
	cost.TextSize = 12
	cost.Size = UDim2.fromScale(0.5, 0.25) -- small, up in the right corner of the circle
	cost.Position = UDim2.fromScale(0.42, 0.08)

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
		cost = cost,
		icon = icon,
		overlay = overlay,
		countdown = countdown,
		count = count,
		flash = flash,
		rim = rim,
		press = press,
		touch = if index then touchButton(frame, index) else nil,
		locked = false,
		tint = Theme.TAN_LIGHT,
	}
end

local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local big = bigScreen()
	local riding = player:GetAttribute("Riding") == true -- a rider has no abilities, and the mount has their keys
	local aside = player:GetAttribute("SkillsAside") == true -- the touch dialogue box stands where the arc is
	local width = screen.AbsoluteSize.X
	local bar = CombatUIConfig.HOTBAR
	local line = CombatUIConfig.bottomRow(width) -- a narrow window shrinks the line
	local across = if touch then CombatUIConfig.SIZES.touch else math.floor(bar.slot * line.scale)
	local step = across + bar.gap * (if touch then 1 else line.scale)
	local lineUp = if touch then bar.touchBottom else bar.bottom
	-- places in the bottom line: Q E R F P P with a mouse; Tools and the potions on a phone
	local places = if touch then { "Tools", "Potion1", "Potion2" } else ROW
	for id, view in views do
		local item = view.def.kind == "item" -- a rider still drinks: only the skills' keys go to the mount
		view.count.Visible = view.count.Text ~= "" and (item or not riding)
		if not item then
			view.key.Text = if gamepad then view.def.pad else view.def.key
		end
		view.key.Visible = not touch
		if view.touch then
			view.touch.Visible = touch -- a mouse click on the slot is an attack like any other
		end
		-- Attack, Dash and Quick keep their keys and need no button (a tap on the world attacks)
		local at = table.find(places, id)
		local skill = table.find(ROW, id)
		view.frame.Visible = (at ~= nil or (touch and skill ~= nil and skill <= 4))
			and (item or not riding)
			and not aside
		if not view.frame.Visible then
			if item then
				view.count.Visible = false
			elseif id == "Attack" then -- the hits to the weapon's power still show, over the skills
				view.count.Position = if touch
					then UDim2.new(1, -CombatUIConfig.jump(big).right, 1, -CombatUIConfig.arc(3, big).bottom - 40)
					else UDim2.new(0.5, -line.half - 24, 1, -lineUp - across / 2)
			end
			if not skill then
				continue
			end
		end
		view.frame.Size = UDim2.fromOffset(across, across)
		if touch and skill and skill <= 4 then
			local spot = CombatUIConfig.arc(skill, big)
			view.frame.Position = UDim2.new(1, -spot.right, 1, -spot.bottom)
		elseif at then
			local x = (at - (#places + 1) / 2) * step
			view.frame.Position = UDim2.new(0.5, x, 1, -lineUp - across / 2)
		end
		view.count.Position = view.frame.Position + UDim2.fromOffset(0, -across * 0.48)
	end
	Vitals.layout(touch)
	Menu.layout(touch)
end

-- The bottom-right corner of a rider's extra 56 px touch button: on the arc, where the hidden skills were.
function CombatHud.riderSpot(): UDim2
	local spot = CombatUIConfig.arc(2, bigScreen())
	return UDim2.new(1, -(spot.right - 28), 1, -(spot.bottom - 28))
end

-- How far the skills reach in from the right screen edge, in pixels, so centred text (the Chronicler) stays clear:
-- the arc on touch; with a mouse they stand in the bottom line, under everything, and only the menu's edge is kept.
function CombatHud.reach(): number
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	return if touch then CombatUIConfig.touchReach(bigScreen()) else 16
end

-- The two potion places show what the tool bar's first two item slots hold.
local function showPotions()
	local potions = Hotbar.potions()
	for i = 1, 2 do
		local view = views[`Potion{i}`]
		local potion = potions[i]
		view.key.Text = if potion then tostring(potion.slot) else ""
		view.icon.Visible = potion ~= nil
		if potion then
			Icons.setBag(view.icon, potion.item)
			view.tint = Icons.TINT[potion.item] or Theme.TAN_LIGHT
			view.icon.ImageColor3 = view.tint
			view.icon.ImageTransparency = if potion.count > 0 then 0 else 0.6
		end
		view.count.Text = if potion then tostring(potion.count) else ""
		view.frame.BackgroundTransparency = if potion and potion.count > 0 then Theme.GLASS_ALPHA else 0.3
	end
end

-- Greys the skills the player's mana does not cover, and looks again when the first of them is affordable. Only a look:
-- the server's Mana.trySpend decides.
local manaCheck = 0
local function checkMana()
	manaCheck += 1
	local mine = manaCheck
	local mana, short = Mana.of(player), math.huge
	for _, view in views do
		if view.def.kind == "item" then
			continue -- a potion's dimming is its count (showPotions)
		end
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
	local ability = Abilities.BY_NAME[name]
	local sheetIcon = if locked
		then "Lock"
		else NAME_ICONS[name] or (if ability and not icon then ROLE_ICONS[ability.role] else nil)
	if sheetIcon then
		Icons.setBag(view.icon, sheetIcon)
	else
		view.icon.Image = icon or ""
		view.icon.ImageRectSize, view.icon.ImageRectOffset = Vector2.zero, Vector2.zero
	end
	view.icon.Visible = view.icon.Image ~= ""
	view.icon.Size = if locked then UDim2.fromScale(0.38, 0.38) else UDim2.fromScale(0.6, 0.6) -- a small padlock
	view.name.Text = circleName(name)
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
					view.countdown.Text = tostring(math.ceil(left))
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

local RETURN = TweenInfo.new(0.4)

-- Brings a screen back softly: every part that shows starts clear and settles on its own value.
local function fadeIn(shown: ScreenGui)
	for _, item in shown:GetDescendants() do
		local names: { string } = if item:IsA("CanvasGroup")
			then { "GroupTransparency" }
			elseif item:IsA("TextLabel") or item:IsA("TextButton") then {
				"BackgroundTransparency",
				"TextTransparency",
			}
			elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then {
				"BackgroundTransparency",
				"ImageTransparency",
			}
			elseif item:IsA("GuiObject") then { "BackgroundTransparency" }
			elseif item:IsA("UIStroke") then { "Transparency" }
			else {}
		local goal: { [string]: number } = {}
		for _, name in names do
			local value = (item :: any)[name]
			if value < 1 then
				goal[name] = value;
				(item :: any)[name] = 1
			end
		end
		if next(goal) then
			TweenService:Create(item, RETURN, goal):Play()
		end
	end
end

-- While dead, and while a camera shot plays (the player's `Cinematic` attribute), no HUD stands there: only the death
-- screen, the engine's touch controls and a screen marked `ShotScreen` stay. A screen made or switched on meanwhile is
-- held off too, and all of them fade back afterwards.
-- shortcut: a screen its owner switches off while held comes back on; give it an attribute if one ever does that.
local function hideWhileDeadOrInShot()
	local playerGui = player:WaitForChild("PlayerGui")
	local off: { [ScreenGui]: boolean } = {}
	local watches: { RBXScriptConnection } = {}
	local dead, hidden = false, false

	local function hold(gui: Instance)
		if not gui:IsA("ScreenGui") or gui.Name == "Death" or gui.Name == "TouchGui" then
			return
		end
		local function keepOff()
			if gui.Enabled and not gui:GetAttribute("ShotScreen") then
				off[gui] = true
				gui.Enabled = false
			end
		end
		table.insert(watches, gui:GetPropertyChangedSignal("Enabled"):Connect(keepOff))
		keepOff()
	end

	local function update()
		local want = dead or player:GetAttribute("Cinematic") == true
		if want == hidden then
			return
		end
		hidden = want
		if want then
			table.insert(watches, playerGui.ChildAdded:Connect(hold))
			for _, gui in playerGui:GetChildren() do
				hold(gui)
			end
			return
		end
		for _, watch in watches do
			watch:Disconnect()
		end
		table.clear(watches)
		for gui in off do
			if gui.Parent then
				gui.Enabled = true
				fadeIn(gui)
			end
		end
		table.clear(off)
	end

	local function watch(character: Model)
		dead = false
		update()
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Once(function()
				dead = true
				update()
			end)
		end
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
	player:GetAttributeChangedSignal("Cinematic"):Connect(update)
	update()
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
	for i, id in { "Potion1", "Potion2", "Tools" } do
		local view = buildSlot({ id = id, key = "", pad = "", kind = "item" })
		views[id] = view
		view.icon.Size = UDim2.fromScale(0.6, 0.6)
		local button = Instance.new("TextButton")
		button.Name = "Press"
		button.Text = ""
		button.BackgroundTransparency = 1
		button.Size = UDim2.fromScale(1, 1)
		button.ZIndex = 8
		button.Parent = view.frame
		button.Activated:Connect(function()
			if id == "Tools" then
				Hotbar.toggle()
				return
			end
			local potion = Hotbar.potions()[i]
			if potion and player:GetAttribute("IntroDone") == true and not Hotbar.use(potion.item) then
				CombatHud.poor(id) -- nothing left, still cooling, or full health
			end
		end)
	end
	CombatHud.setSlot("Tools", { name = "Tools" })
	player:GetAttributeChangedSignal(Mana.ATTRIBUTE):Connect(checkMana)
	started = true
	hideWhileDeadOrInShot()
	for id, info in pendingSlots do -- early calls win over the defaults above
		CombatHud.setSlot(id, info)
	end
	table.clear(pendingSlots)

	Vitals.build(screen)
	Menu.build(screen)
	showPotions()
	layout()
	Hotbar.changed:Connect(function()
		showPotions()
		layout()
	end)
	Net.onClient("Consumables.Used", function(_itemId: any, seconds: any)
		if type(seconds) == "number" and seconds > 0 and seconds < 60 then
			CombatHud.setCooldown("Potion1", seconds)
			CombatHud.setCooldown("Potion2", seconds)
		end
	end)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	player:GetAttributeChangedSignal("Riding"):Connect(layout)
	player:GetAttributeChangedSignal("SkillsAside"):Connect(layout)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout) -- follows the viewport and the safe insets

	Minimap.quickTap:Connect(function()
		quickEvent:Fire()
	end)
	Minimap.resized:Connect(layout) -- the menu row stands under the map, or beside it on touch
	placeChat()
end

return CombatHud
