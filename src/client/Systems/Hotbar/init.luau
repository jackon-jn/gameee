--!strict
-- The parchment hotbar at the bottom centre, in place of Roblox's Backpack bar (turned off for good here): the
-- player's tools first (in the order they arrived), then the potions and food they carry with counts, keys 1 to 9,
-- click or tap a slot. A tool slot equips or puts away the tool; an item slot asks the server to use one
-- (Consumables.Use) and, once it confirms (Consumables.Used), every item slot sweeps the shared cooldown.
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
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Icons = require(script.Parent.Parent.Icons)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local BAR = CombatUIConfig.HOTBAR
local KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
}

local player = Players.LocalPlayer
local changedEvent = Instance.new("BindableEvent")

local Hotbar = {}
Hotbar.changed = changedEvent.Event -- fires after the item counts or the tools change

type Entry = { tool: Tool?, item: string? }
type View = {
	button: TextButton,
	stroke: UIStroke,
	key: TextLabel,
	name: TextLabel,
	count: TextLabel,
	icon: ImageLabel,
	sweep: Frame,
}

local counts: { [string]: number } = {}
local entries: { Entry } = {}
local views: { View } = {}
local seen: { [Tool]: number } = setmetatable({}, { __mode = "k" }) :: any -- arrival order; weak, so old tools go
local nextSeen = 0
local readyAt = 0 -- os.clock() when the shared item cooldown ends
local row: Frame
local queued = false
local ORDER = 5
local docked: { x: number, bottom: number, width: number }? = nil -- px of the bar's gui, while the Bag is open

local function humanoid(): Humanoid?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return if hum and hum.Health > 0 then hum else nil
end

-- The player's tools, held or stowed, in the order they arrived.
function Hotbar.tools(): { Tool }
	local list: { Tool } = {}
	for _, holder in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if holder then
			for _, child in holder:GetChildren() do
				if child:IsA("Tool") then
					if not seen[child] then
						nextSeen += 1
						seen[child] = nextSeen
					end
					table.insert(list, child)
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return seen[a] < seen[b]
	end)
	return list
end

local function makeView(i: number): View
	local button = Instance.new("TextButton")
	button.Name = `Slot{i}`
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = Theme.PAPER
	button.BackgroundTransparency = Theme.PAPER_ALPHA
	button.BorderSizePixel = 0
	button.LayoutOrder = i
	button:SetAttribute("Paper", true)
	button.Parent = row
	Theme.corner(button)
	local stroke = Theme.stroke(button, Theme.WOOD_DARK, 2, 0)
	local shade = Instance.new("UIGradient")
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Theme.PAPER_SHADE)
	shade.Rotation = 90
	shade.Parent = button

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.62, 0.62)
	icon.Visible = false
	icon.Parent = button
	local name = Theme.label(button, "", { size = 11, alignX = Enum.TextXAlignment.Center })
	name.TextScaled = true -- long names ("Starlight Phial") shrink instead of breaking mid-word on a phone slot
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = 11
	fit.Parent = name
	local key = Theme.label(button, tostring(i), { size = 11, bold = true, color = Theme.GOLD })
	key.Position = UDim2.fromOffset(4, 1)
	key.Size = UDim2.fromOffset(12, 13)
	key.TextWrapped = false
	local count = Theme.label(button, "", { size = 12, bold = true, alignX = Enum.TextXAlignment.Right })
	count.AnchorPoint = Vector2.new(1, 1)
	count.Position = UDim2.new(1, -4, 1, -1)
	count.Size = UDim2.new(1, -8, 0, 14)
	count.TextWrapped = false

	local sweep = Instance.new("Frame") -- shrinks from full to nothing over the item cooldown
	sweep.AnchorPoint = Vector2.new(0, 1)
	sweep.Position = UDim2.fromScale(0, 1)
	sweep.Size = UDim2.fromScale(1, 0)
	sweep.BackgroundColor3 = Theme.WOOD_DARK
	sweep.BackgroundTransparency = 0.45
	sweep.BorderSizePixel = 0
	sweep.ZIndex = 3
	sweep.Parent = button

	button.Activated:Connect(function()
		Hotbar.activate(i)
	end)
	return { button = button, stroke = stroke, key = key, name = name, count = count, icon = icon, sweep = sweep }
end

local function layout()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local size = if touch then CombatUIConfig.touchSlot((row.Parent :: ScreenGui).AbsoluteSize.X) else BAR.slot
	local position = UDim2.new(0.5, 0, 1, -(if touch then BAR.touchBottom else BAR.bottom))
	if docked then
		local shown = math.max(1, #entries)
		size = math.clamp((docked.width - (shown - 1) * BAR.gap) // shown, 28, size)
		position = UDim2.new(0, docked.x, 1, -docked.bottom)
	end
	row.Position = position
	row.Size = UDim2.fromOffset(BAR.slots * size + (BAR.slots - 1) * BAR.gap, size)
	local top = if touch then 2 else 13 -- desktop: under the key caption in the top-left corner
	for _, view in views do
		view.button.Size = UDim2.fromOffset(size, size)
		view.key.Visible = not touch
		view.name.Position = UDim2.new(0.06, 0, 0, top)
		view.name.Size = UDim2.new(0.88, 0, 1, -(top + 15)) -- ends above the count line (14 px at the bottom)
	end
end

local function paint()
	queued = false
	table.clear(entries)
	for _, tool in Hotbar.tools() do
		table.insert(entries, { tool = tool })
	end
	for _, id in Consumables.ORDER do
		if (counts[id] or 0) > 0 then
			table.insert(entries, { item = id })
		end
	end
	local char = player.Character
	for i = 1, BAR.slots do
		local entry = entries[i]
		local view = views[i]
		view.button.Visible = entry ~= nil
		if entry then
			local tool, item = entry.tool, entry.item
			local texture = if tool then tool.TextureId else ""
			local pictured = docked ~= nil and texture == "" -- a docked slot is too small for a name
			if pictured then
				Icons.setBag(view.icon, if tool then tool.Name else item :: string)
				view.icon.ImageColor3 = Theme.WOOD_DARK
			else
				view.icon.Image = texture
				view.icon.ImageRectSize, view.icon.ImageRectOffset = Vector2.zero, Vector2.zero
				view.icon.ImageColor3 = Color3.new(1, 1, 1)
			end
			view.icon.Visible = pictured or texture ~= ""
			view.name.Visible = not view.icon.Visible
			view.name.Text = if tool then tool.Name elseif item then (Items :: any)[item].name else ""
			view.count.Text = if item then `x{counts[item]}` else ""
			local held = tool ~= nil and char ~= nil and tool.Parent == char
			view.stroke.Color = if held then Theme.GOLD else Theme.WOOD_DARK
			view.stroke.Thickness = if held then 3 else 2
			view.sweep.Visible = item ~= nil
		end
	end
	if docked then
		layout() -- the docked size follows the number of slots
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
	local gui = row.Parent :: ScreenGui
	gui.DisplayOrder = if place then 22 else ORDER
	local from = row.AbsolutePosition - gui.AbsolutePosition
	paint() -- item slots switch between name and icon
	layout()
	if GuiService.ReducedMotionEnabled then
		return
	end
	local to = row.Position
	row.Position = UDim2.fromOffset(from.X + row.Size.X.Offset / 2, from.Y + row.Size.Y.Offset)
	TweenService:Create(row, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = to })
		:Play()
end

function Hotbar.counts(): { [string]: number }
	return counts
end

-- Uses one of `itemId` (a Consumables item the player has), as the hotbar and the Bag do.
function Hotbar.use(itemId: string): boolean
	local hum = humanoid()
	local effect = Consumables.EFFECTS[itemId]
	if not hum or not effect or (counts[itemId] or 0) <= 0 or os.clock() < readyAt then
		return false
	end
	if effect.seconds == nil and hum.Health >= hum.MaxHealth then
		return false -- the server refuses it too: nothing would be spent
	end
	Net.fireServer("Consumables.Use", itemId)
	return true
end

function Hotbar.activate(i: number)
	local entry = entries[i]
	local hum = humanoid()
	if not entry or not hum or player:GetAttribute("IntroDone") ~= true then
		return
	end
	local tool, item = entry.tool, entry.item
	if tool then
		if tool.Parent == player.Character then
			hum:UnequipTools()
		else
			hum:EquipTool(tool)
		end
		Sounds.play("UiClick")
	elseif item and not Hotbar.use(item) then
		local effect = Consumables.EFFECTS[item]
		flash(views[i], if os.clock() < readyAt then "Wait" elseif effect.seconds == nil then "Full" else "")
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
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, BAR.gap)
	list.Parent = row
	for i = 1, BAR.slots do
		views[i] = makeView(i)
	end
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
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
	Net.onClient("Inventory.Sync", function(items: any)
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
