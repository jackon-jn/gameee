--!strict
-- The tool bar, in place of Roblox's Backpack bar (turned off for good here), shown only when wanted: until the first
-- press of a slot, when something new enters it, after a number key, while a tool is held (mouse), when Tools is
-- tapped (touch), with a gamepad or with the Bag open. The
-- saved slots (Shared.QuickSlots, the player attribute "HotbarSlots"): what they placed, and in the slots that fill
-- themselves their tools, then the potions and food they carry; keys 1 to 6, click or tap. A tool slot equips or puts
-- away the tool; an item slot asks the server to use one (Consumables.Use) and, once it confirms (Consumables.Used),
-- every item slot sweeps the shared cooldown; the lantern's slot lights it. With an item picked in the open Bag a slot
-- takes that item instead (Hotbar.pick).
-- Contract: docs/MVP-SPEC.md "Hotbar and Bag". Bag reads the counts and tools through Hotbar.counts,
-- Hotbar.tools and Hotbar.changed, and moves the bar under its panel with Hotbar.dock.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Consumables = require(ReplicatedStorage.Shared.Consumables)
local Net = require(ReplicatedStorage.Shared.Net)
local QuickSlots = require(ReplicatedStorage.Shared.QuickSlots)
local Icons = require(script.Parent.Parent.Icons)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local Lantern = require(script.Parent.Lantern)

local BAR = CombatUIConfig.HOTBAR
local KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
}

local player = Players.LocalPlayer
local changedEvent = Instance.new("BindableEvent")

local Hotbar = {}
Hotbar.changed = changedEvent.Event -- fires after the item counts or the tools change

type Entry = { value: string, tool: Tool?, item: string?, lantern: boolean? } -- no tool nor item: placed, not carried
type View = {
	button: TextButton,
	stroke: UIStroke,
	key: TextLabel,
	count: TextLabel,
	icon: ImageLabel,
	sweep: Frame,
}

local counts: { [string]: number } = {}
local locks: { [string]: boolean } = {}
local entries: { Entry } = {}
local views: { View } = {}
local seen: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any -- arrival order; weak, so old tools go
local nextSeen = 0
local readyAt = 0 -- os.clock() when the shared item cooldown ends
local row: Frame
local list: UIListLayout
local queued = false
local picked: string? = nil -- the QuickSlots value a slot takes while the Bag is open
local ORDER = 5
local SHOWN_FOR = 4 -- seconds the bar stays after a number key
local NEW_FOR = 6 -- and after something new enters it
local shownUntil = 0
local used = false -- a slot was pressed this visit: until then the bar stays, so nobody loses their first tool
local had: { [string]: boolean } = {} -- what the slots carried at the last repaint
local open = false -- touch: the Tools button
local docked: { x: number, bottom: number, width: number }? = nil -- px of the bar's gui, while the Bag is open

local function humanoid(): Humanoid?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return if hum and hum.Health > 0 then hum else nil
end

-- The player's tools, held or stowed, in the order they arrived.
function Hotbar.tools(): { Tool }
	local tools: { Tool } = {}
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, child in holder:GetChildren() do
				if child:IsA("Tool") then
					if not seen[child] then
						nextSeen += 1
						seen[child] = nextSeen
					end
					table.insert(tools, child)
				end
			end
		end
	end
	table.sort(tools, function(a, b)
		return seen[a] < seen[b]
	end)
	return tools
end

local function makeView(i: number): View
	local button = Theme.slot(row, `Slot{i}`)
	button.LayoutOrder = i
	local stroke = Theme.stroke(button, Theme.TAN, 1, 0.2)

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.Visible = false
	icon.Parent = button
	local key = Theme.label(button, tostring(i), { size = 12, bold = true })
	key.Position = UDim2.fromOffset(6, 3)
	key.Size = UDim2.fromOffset(12, 13)
	key.TextWrapped = false
	local count = Theme.label(button, "", { size = 13, bold = true, alignX = Enum.TextXAlignment.Right })
	count.AnchorPoint = Vector2.new(1, 1)
	count.Position = UDim2.new(1, -6, 1, -3)
	count.Size = UDim2.new(1, -10, 0, 14)
	count.TextWrapped = false

	local sweep = Instance.new("Frame") -- shrinks from full to nothing over the item cooldown
	sweep.AnchorPoint = Vector2.new(0, 1)
	sweep.Position = UDim2.fromScale(0, 1)
	sweep.Size = UDim2.fromScale(1, 0)
	sweep.BackgroundColor3 = Theme.INK
	sweep.BackgroundTransparency = 0.45
	sweep.BorderSizePixel = 0
	sweep.ZIndex = 3
	Theme.corner(sweep, 6)
	sweep.Parent = button

	button.Activated:Connect(function()
		Hotbar.activate(i)
	end)
	return { button = button, stroke = stroke, key = key, count = count, icon = icon, sweep = sweep }
end

local function refresh()
	local input = UserInputService.PreferredInput
	local held = player.Character ~= nil and player.Character:FindFirstChildOfClass("Tool") ~= nil
	-- on touch only the Tools button opens it, so the screen stays free; a pad has no number keys
	row.Visible = docked ~= nil
		or if input == Enum.PreferredInput.Touch
			then open
			else not used or os.clock() < shownUntil or input == Enum.PreferredInput.Gamepad or held
end

local function reveal(seconds: number)
	shownUntil = math.max(shownUntil, os.clock() + seconds)
	refresh()
	task.delay(seconds, refresh)
end

-- The phone's Tools button.
function Hotbar.toggle()
	open = not row.Visible
	used, shownUntil = true, 0
	refresh()
end

-- What the two potion places of the combat line hold: the first two item slots of the bar.
function Hotbar.potions(): { { slot: number, item: string, count: number } }
	local found = {}
	for i, entry in entries do
		if entry.item and #found < 2 then
			table.insert(found, { slot = i, item = entry.item, count = counts[entry.item] or 0 })
		end
	end
	return found
end

local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local width = (row.Parent :: ScreenGui).AbsoluteSize.X
	local size, position
	local across = BAR.slots -- fewer on a touch screen too narrow for one row: the rest wrap onto a second
	local anchor = Vector2.new(0.5, 1)
	if docked then
		if touch then
			size, across = CombatUIConfig.barFit(docked.width, BAR.slot)
		else
			size = math.clamp((docked.width - (BAR.slots - 1) * BAR.gap) // BAR.slots, 28, BAR.slot)
		end
		position = UDim2.new(0, docked.x, 1, -docked.bottom)
	elseif touch then
		-- open over the vitals, on the whole width the skill arc leaves
		-- shortcut: the hint line above assumes one row; a second row (under about 520 px wide) may sit under a hint
		size, across = CombatUIConfig.touchSlot(width)
		local half = (across * size + (across - 1) * BAR.gap) / 2
		local shift = math.min(0, width / 2 - half - CombatUIConfig.touchReach(false) - BAR.gap)
		position = UDim2.new(0.5, shift, 1, -CombatUIConfig.stackTop(true))
	else
		-- bottom right; over the vitals where the combat line leaves no room beside it
		size = BAR.tool
		local wide = BAR.slots * size + (BAR.slots - 1) * BAR.gap
		local fits = width / 2 - CombatUIConfig.bottomRow(width).half - BAR.gap >= wide + BAR.bottom
		anchor = if fits then Vector2.one else Vector2.new(0.5, 1)
		position = if fits
			then UDim2.new(1, -BAR.bottom, 1, -BAR.bottom)
			else UDim2.new(0.5, 0, 1, -CombatUIConfig.stackTop(false))
	end
	list.Padding = UDim.new(0, BAR.gap)
	row.AnchorPoint = anchor
	row.Position = position
	local rows = math.ceil(BAR.slots / across)
	list.Wraps = rows > 1
	row.Size = UDim2.fromOffset(across * size + (across - 1) * BAR.gap, rows * size + (rows - 1) * BAR.gap)
	for _, view in views do
		view.button.Size = UDim2.fromOffset(size, size)
		view.key.Visible = not touch
	end
end

local function savedSlots(): { string }
	local text = player:GetAttribute("HotbarSlots")
	return QuickSlots.clean(if type(text) == "string" then string.split(text, "|") else nil)
end

local function paint()
	queued = false
	table.clear(entries)
	local tools, names = Hotbar.tools(), {}
	for i, tool in tools do
		names[i] = tool.Name
	end
	for i, value in QuickSlots.resolve(savedSlots(), names, counts) do
		local name = string.match(value, "^tool:(.+)$")
		local at = name and table.find(names, name)
		if at then
			names[at] = "" -- a second tool of this name goes to the next slot that asks for it
		end
		entries[i] = {
			value = value,
			tool = if at then tools[at] else nil,
			item = if Consumables.EFFECTS[value] then value else nil,
			lantern = value == QuickSlots.LANTERN,
		}
	end
	local char = player.Character
	local has, new = {}, false
	for i, view in views do
		local entry = entries[i]
		local tool, item = entry.tool, entry.item
		local filled = entry.value ~= ""
		local carried = tool ~= nil or entry.lantern or (item ~= nil and (counts[item] or 0) > 0)
		if carried then
			has[entry.value] = true
			new = new or not had[entry.value]
		end
		view.button.BackgroundTransparency = if carried then Theme.GLASS_ALPHA else 0.3
		view.icon.Visible = filled
		view.icon.ImageTransparency = if carried then 0 else 0.6
		view.sweep.Visible = item ~= nil
		local lampKey = entry.lantern and view.key.Visible
		view.count.Text = if item then tostring(counts[item] or 0) elseif lampKey then "L" else ""
		local held = (tool ~= nil and char ~= nil and tool.Parent == char)
			or (entry.lantern and player:GetAttribute("IsLightOn") == true)
		view.stroke.Color = if held then Theme.GOLD else Theme.TAN
		view.stroke.Thickness = if held then 3 else 1
		if tool and tool.TextureId ~= "" then
			view.icon.Image = tool.TextureId
			view.icon.ImageRectSize, view.icon.ImageRectOffset = Vector2.zero, Vector2.zero
			view.icon.ImageColor3 = Color3.new(1, 1, 1)
		elseif entry.lantern then
			Icons.setHud(view.icon, "Lantern")
			view.icon.ImageColor3 = Theme.TAN_LIGHT
		elseif filled then
			local name = string.gsub(entry.value, "^tool:", "")
			Icons.setBag(view.icon, name)
			view.icon.ImageColor3 = Icons.TINT[name] or Theme.TAN_LIGHT
		end
	end
	had = has
	if new then
		reveal(NEW_FOR)
	else
		refresh()
	end
	changedEvent:Fire()
end

-- Coalesces bursts (respawn, a Backpack refill) into one repaint next frame.
local function repaint()
	if not queued then
		queued = true
		task.defer(paint)
	end
end

local function startSweep(seconds: number)
	readyAt = os.clock() + seconds
	for _, view in views do
		view.sweep.Size = UDim2.fromScale(1, 1)
		TweenService
			:Create(view.sweep, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 0) })
			:Play()
	end
end

-- Briefly swaps a slot's count for a short reason (a refused use).
local function flash(view: View, text: string)
	local before = view.count.Text
	view.count.Text = text
	task.delay(1, function()
		if view.count.Text == text then
			view.count.Text = before
		end
	end)
end

-- Moves the bar to centre `x`, `bottom` px above the screen edge and at most `width` px wide, over the Bag's screen;
-- nil puts it back.
function Hotbar.dock(place: { x: number, bottom: number, width: number }?)
	docked = place
	open = false
	refresh()
	local gui = row.Parent :: ScreenGui
	gui.DisplayOrder = if place then 22 else ORDER
	local from = row.AbsolutePosition - gui.AbsolutePosition
	layout()
	if GuiService.ReducedMotionEnabled then
		return
	end
	local to = row.Position
	row.Position =
		UDim2.fromOffset(from.X + row.Size.X.Offset * row.AnchorPoint.X, from.Y + row.Size.Y.Offset * row.AnchorPoint.Y)
	TweenService:Create(row, Theme.MOTION.settle, { Position = to }):Play()
end

function Hotbar.counts(): { [string]: number }
	return counts
end

function Hotbar.locked(itemId: string): boolean
	return locks[itemId] == true
end

-- Uses one of `itemId` (a Consumables item the player has), as the hotbar and the Bag do.
function Hotbar.use(itemId: string): boolean
	local hum = humanoid()
	local effect = Consumables.EFFECTS[itemId]
	if not hum or not effect or (counts[itemId] or 0) <= 0 or os.clock() < readyAt then
		return false
	end
	local poisoned = ((player:GetAttribute("PoisonedUntil") :: number?) or 0) > workspace:GetServerTimeNow()
	local needed = effect.taste or (effect.cure and poisoned) -- worth using at full health
	if effect.seconds == nil and not needed and hum.Health >= hum.MaxHealth then
		return false -- the server refuses it too: nothing would be spent
	end
	Net.fireServer("Consumables.Use", itemId)
	return true
end

-- The Bag's shown item (a QuickSlots value) for the next slot pressed, or nil. Pressing the slot it was placed in lets
-- that slot fill itself again.
function Hotbar.pick(value: string?)
	picked = value
end

-- Keeps `value` (a QuickSlots value; "" lets the slot fill itself) in slot `i`.
function Hotbar.place(i: number, value: string)
	if QuickSlots.valid(i, value) then
		Net.fireServer("Hotbar.Set", i, value)
		Sounds.play("PaperRustle")
	end
end

-- The slot that keeps `value`; for "", the first one that fills itself.
function Hotbar.slotOf(value: string): number?
	return table.find(savedSlots(), value)
end

-- The slot that shows `value`, whether it is kept there or filled in by itself.
function Hotbar.slotShowing(value: string): number?
	for i, entry in entries do
		if entry.value == value then
			return i
		end
	end
	return nil
end

-- The slot at a screen point (an InputObject's Position).
function Hotbar.slotAt(x: number, y: number): number?
	for i, view in views do
		local from, size = view.button.AbsolutePosition, view.button.AbsoluteSize
		if x >= from.X and y >= from.Y and x <= from.X + size.X and y <= from.Y + size.Y then
			return i
		end
	end
	return nil
end

function Hotbar.activate(i: number)
	used = true
	local value = picked
	if docked and value and QuickSlots.valid(i, value) then
		Hotbar.place(i, if savedSlots()[i] == value then "" else value)
		return
	end
	local entry = entries[i]
	local hum = humanoid()
	if not entry or not hum or player:GetAttribute("IntroDone") ~= true then
		return
	end
	local tool, item = entry.tool, entry.item
	if open and (tool or entry.lantern) then
		open = false -- the choice is made: the phone's bar closes
		refresh()
	end
	if entry.lantern then
		Lantern.toggle()
	elseif tool then
		if tool.Parent == player.Character then
			hum:UnequipTools()
		else
			hum:EquipTool(tool)
		end
		Sounds.play("UiClick")
	elseif item and not Hotbar.use(item) then
		local effect = Consumables.EFFECTS[item]
		flash(
			views[i],
			if os.clock() < readyAt
				then "Wait"
				elseif (counts[item] or 0) > 0 and effect.seconds == nil then "Full"
				else ""
		)
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "Hotbar"
	context.Priority = 1
	for i, code in KEYS do
		local action = Instance.new("InputAction")
		action.Name = `HotbarSlot{i}`
		action.Type = Enum.InputActionType.Bool
		action.Parent = context
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
		action.Pressed:Connect(function()
			if UserInputService:GetFocusedTextBox() == nil then
				reveal(SHOWN_FOR)
				Hotbar.activate(i)
			end
		end)
	end
	context.Parent = ReplicatedStorage
end

local function watch(holder: Instance?)
	if holder then
		holder.ChildAdded:Connect(repaint)
		holder.ChildRemoved:Connect(repaint)
	end
end

function Hotbar.start()
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)

	local screen = Theme.screen("Hotbar", ORDER)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	row = Instance.new("Frame")
	row.Name = "Row"
	row.AnchorPoint = Vector2.new(0.5, 1)
	row.BackgroundTransparency = 1
	row.Parent = screen
	list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, BAR.gap)
	list.Parent = row
	for i = 1, BAR.slots do
		views[i] = makeView(i)
	end
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		layout()
		repaint()
	end)
	player:GetAttributeChangedSignal("HotbarSlots"):Connect(repaint)
	player:GetAttributeChangedSignal("IsLightOn"):Connect(repaint)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout) -- a narrow phone or a rotation re-fits the slots
	makeInput()

	watch(player:FindFirstChildOfClass("Backpack"))
	watch(player.Character)
	player.ChildAdded:Connect(function(child)
		if child:IsA("Backpack") then
			watch(child)
			repaint()
		end
	end)
	player.CharacterAdded:Connect(function(char)
		watch(char)
		repaint()
	end)
	Net.onClient("Inventory.Sync", function(items: any, locked: any)
		locks = if type(locked) == "table" then locked else {}
		if type(items) ~= "table" then
			return
		end
		table.clear(counts)
		for id, n in items do
			if type(id) == "string" and type(n) == "number" then
				counts[id] = n
			end
		end
		repaint()
	end)
	Net.onClient("Consumables.Used", function(itemId: any, seconds: any)
		if type(itemId) == "string" and type(seconds) == "number" and seconds > 0 and seconds < 60 then
			startSweep(seconds)
			Sounds.play("ShardTake")
		end
	end)
	repaint()
end

return Hotbar
