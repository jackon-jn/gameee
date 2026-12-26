--!strict
-- The admin panel (docs/spec/PHASE1.md, Admin commands): six tabs of buttons that each send one DevTools.Run. It is only
-- a screen, the server decides on every call who may do what. It is built once the server marks this player with the
-- attribute "Developer", and stays closed until its button is pressed. Flight.luau moves the character.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminCommands = require(ReplicatedStorage.Shared.AdminCommands)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local ReputationConfig = require(ReplicatedStorage.Shared.ReputationConfig)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Flight = require(script.Flight)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)

local WIDTH, HEIGHT = 420, 560 -- px at most
local LEFT = 148 -- px: clear of the test weapon buttons and the DEV button on the left edge
local ROW, GAP = 44, 8 -- px, a thumb's size and the room between two
local BUTTON = 80 -- px, a button at the end of a row
local COLUMNS = 4
local TEXT = 14
local SIGHT = 1200 -- studs

type Action = { text: string, run: () -> () }

local player = Players.LocalPlayer
local AdminPanel = {}

local function send(command: string, args: { [string]: any })
	Net.fireServer("DevTools.Run", command, args)
end

-- "StoneGolem" -> "Stone Golem"
local function spaced(id: string): string
	return (string.gsub(id, "(%l)(%u)", "%1 %2"))
end

local function sorted(set: { [string]: any }): { string }
	local ids = {}
	for id in set do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- A clear frame as tall as what is put into it, one thing under the other.
local function stack(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Size = UDim2.fromScale(1, 0)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	frame.Parent = parent
	return frame
end

-- One line of text with its buttons at the right end.
local function row(parent: Instance, text: string, actions: { Action }): { TextButton }
	local line = Instance.new("Frame")
	line.Name = text
	line.BackgroundTransparency = 1
	line.Size = UDim2.new(1, 0, 0, ROW)
	line.Parent = parent
	Theme.label(line, text, { size = TEXT }).Size = UDim2.new(1, -#actions * (BUTTON + GAP), 1, 0)
	local buttons = {}
	for i, action in actions do
		local button = Theme.button(line, action.text, TEXT)
		button.AnchorPoint = Vector2.new(1, 0)
		button.Position = UDim2.new(1, -(#actions - i) * (BUTTON + GAP), 0, 0)
		button.Size = UDim2.fromOffset(BUTTON, ROW)
		button.Activated:Connect(action.run)
		table.insert(buttons, button)
	end
	return buttons
end

-- A heading over a grid of buttons. Returns the heading.
local function choices(parent: Instance, text: string, actions: { Action }): TextLabel
	local block = stack(parent, text)
	local heading = Theme.label(block, text, { size = TEXT, bold = true })
	heading.Size = UDim2.new(1, 0, 0, 22)
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.Size = UDim2.fromScale(1, 0)
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromOffset(GAP, GAP)
	layout.CellSize = UDim2.new(1 / COLUMNS, -GAP * (COLUMNS - 1) / COLUMNS, 0, ROW)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	grid.Parent = block
	for _, action in actions do
		Theme.button(grid, action.text, TEXT).Activated:Connect(action.run)
	end
	return heading
end

-- A long list under a button that opens it. It is filled anew each time, so a list of players is never an old one.
local function fold(parent: Instance, text: string, fill: (Frame) -> ())
	local block = stack(parent, text)
	local head = Theme.button(block, `{text}  +`, TEXT)
	head.Size = UDim2.new(1, 0, 0, ROW)
	local list: Frame? = nil
	head.Activated:Connect(function()
		if list then
			list:Destroy()
			list = nil
		else
			local fresh = stack(block, "List")
			list = fresh
			fill(fresh)
		end
		head.Text = `{text}  {if list then "-" else "+"}`
	end)
end

local function toggle(parent: Instance, text: string, attribute: string, command: string)
	local button = row(parent, text, {
		{
			text = "",
			run = function()
				send(command, { on = player:GetAttribute(attribute) ~= true })
			end,
		},
	})[1]
	local function show()
		local on = player:GetAttribute(attribute) == true
		button.Text = if on then "On" else "Off"
		button.TextColor3 = if on then Theme.GOLD else Theme.PARCHMENT
	end
	player:GetAttributeChangedSignal(attribute):Connect(show)
	show()
end

-- The first solid thing in the middle of the view. A little off its face, so that a wall does not swallow the feet.
local function lookPoint(): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	if player.Character then
		params:AddToFilter(player.Character)
	end
	local view = workspace.CurrentCamera.CFrame
	local hit = workspace:Raycast(view.Position, view.LookVector * SIGHT, params)
	return if hit then hit.Position + hit.Normal * 2 else nil
end

local function values(command: string, list: { { text: string, args: { [string]: any } } }): { Action }
	local actions = {}
	for _, entry in list do
		table.insert(actions, {
			text = entry.text,
			run = function()
				send(command, entry.args)
			end,
		})
	end
	return actions
end

local function numbers(command: string, key: string, list: { number }, extra: { [string]: any }?): { Action }
	local entries = {}
	for _, n in list do
		local args = if extra then table.clone(extra) else {}
		args[key] = n
		table.insert(entries, { text = tostring(n), args = args })
	end
	return values(command, entries)
end

type Page = (page: Frame, say: (string, boolean) -> ()) -> ()
local PAGES: { { name: string, fill: Page } } = {
	{
		name = "Move",
		fill = function(page)
			toggle(page, "Fly (Space up, Shift down)", "AdminFly", "fly")
			toggle(page, "Walk through walls", "AdminNoclip", "noclip")
			local heading = choices(page, "Speed", numbers("speed", "mult", { 1, 2, 3, 4, 5, 6, 8, 10 }))
			local function show()
				heading.Text = `Speed: {player:GetAttribute("AdminSpeed") or 1}`
			end
			player:GetAttributeChangedSignal("AdminSpeed"):Connect(show)
			show()
		end,
	},
	{
		name = "Teleport",
		fill = function(page, say)
			row(page, "The middle of your view", {
				{
					text = "Go",
					run = function()
						local point = lookPoint()
						if point then
							send("goto", { x = point.X, y = point.Y, z = point.Z })
						else
							say("Nothing to stand on in the middle of your view", false)
						end
					end,
				},
			})
			fold(page, "Players", function(list)
				for _, other in Players:GetPlayers() do
					if other ~= player then
						row(
							list,
							other.DisplayName,
							values("goto", { { text = "Go", args = { player = other.UserId } } })
						)
					end
				end
				if #Players:GetPlayers() == 1 then
					row(list, "Nobody else is here", {})
				end
			end)
			fold(page, "Places", function(list)
				for _, place in AdminCommands.PLACES do
					row(list, place.label, values("goto", { { text = "Go", args = { place = place.id } } }))
				end
			end)
		end,
	},
	{
		name = "Items",
		fill = function(page)
			local amount = 1
			local counts: { Action } = {}
			local heading: TextLabel
			for _, n in { 1, 10, 99, 999 } do
				table.insert(counts, {
					text = tostring(n),
					run = function()
						amount = n
						heading.Text = `How many: {n}`
					end,
				})
			end
			heading = choices(page, "How many: 1", counts)
			fold(page, "Test weapons", function(list)
				row(list, "None", values("weapon", { { text = "Put away", args = { id = "" } } }))
				for i = #WeaponStyles.ORDER, 1, -1 do -- the strongest first
					local id = WeaponStyles.ORDER[i]
					row(list, WeaponStyles.DATA[id].name, values("weapon", { { text = "Take", args = { id = id } } }))
				end
			end)
			fold(page, "Gear", function(list)
				for _, id in sorted(AdminCommands.GEAR) do
					row(list, spaced(id), values("gear", { { text = "Give", args = { id = id } } }))
				end
			end)
			local kinds: { [string]: { [string]: boolean } } = {}
			for id, item in Items do
				kinds[item.kind] = kinds[item.kind] or {}
				kinds[item.kind][id] = true
			end
			for _, kind in sorted(kinds) do
				fold(page, kind, function(list)
					for _, id in sorted(kinds[kind]) do
						row(list, Items[id].name, {
							{
								text = "Give",
								run = function()
									send("give", { item = id, n = amount })
								end,
							},
							{
								text = "Take",
								run = function()
									send("take", { item = id, n = amount })
								end,
							},
						})
					end
				end)
			end
		end,
	},
	{
		name = "Stats",
		fill = function(page)
			choices(page, "Gold", numbers("gold", "n", { 100, 1000, 10000, 1e6, -100, -1000, -10000, -1e6 }))
			local health = numbers("stat", "value", { 0, 1, 50 }, { stat = "Health" })
			table.insert(health, {
				text = "Full",
				run = function()
					local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if humanoid then
						send("stat", { stat = "Health", value = humanoid.MaxHealth })
					end
				end,
			})
			choices(page, "Health", health)
			choices(page, "Mana", numbers("stat", "value", { 0, 25, 50, 100 }, { stat = "Mana" }))
			local scores = {
				ReputationConfig.MIN,
				ReputationConfig.SHADY_AT,
				0,
				ReputationConfig.HERO_AT,
				ReputationConfig.MAX,
			}
			choices(page, "Alignment", numbers("stat", "value", scores, { stat = "Alignment" }))
		end,
	},
	{
		name = "World",
		fill = function(page)
			choices(
				page,
				"Time of day",
				values("hour", {
					{ text = "Dawn", args = { hour = 5.5 } },
					{ text = "Morning", args = { hour = 9 } },
					{ text = "Noon", args = { hour = 12 } },
					{ text = "Golden", args = { hour = 16.2 } },
					{ text = "Dusk", args = { hour = 18.2 } },
					{ text = "Night", args = { hour = 21 } },
					{ text = "Midnight", args = { hour = 0 } },
				})
			)
			local weather = {}
			for _, id in sorted(WorldClock.WEATHER) do
				table.insert(weather, { text = id, args = { id = id } })
			end
			choices(page, "Weather", values("weather", weather))
			row(
				page,
				"Eclipse",
				values("eclipse", { { text = "On", args = { on = true } }, { text = "Off", args = { on = false } } })
			)
			for _, site in AdminCommands.EVENT_SITES do
				row(
					page,
					`Event: {spaced(site)}`,
					values("event", {
						{ text = "Start", args = { site = site, action = "start" } },
						{ text = "Stop", args = { site = site, action = "stop" } },
					})
				)
			end
		end,
	},
	{
		name = "Bosses",
		fill = function(page)
			local ids = table.clone(AdminCommands.BOSSES)
			table.insert(ids, AdminCommands.RANDOM)
			for _, id in ids do
				row(
					page,
					if id == AdminCommands.RANDOM then "Any one of them" else spaced(id),
					values("boss", {
						{ text = "Spawn", args = { id = id, action = "spawn" } },
						{ text = "Reset", args = { id = id, action = "reset" } },
					})
				)
			end
		end,
	},
}

local function build(gui: ScreenGui)
	local open = Theme.button(gui, "ADM", TEXT)
	open.Name = "Open"
	open.Size = UDim2.fromOffset(ROW, ROW)

	local panel = Theme.panel(gui, "Panel")
	panel.BackgroundTransparency = 0 -- the quest card under it must not shine through the header
	panel.Active = true -- a click on it is not a blow
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Visible = false

	local function place()
		local space = gui.AbsoluteSize
		if Minimap.cardSpan(space.X) == Minimap.MARGIN then -- under the DEV button
			open.AnchorPoint = Vector2.new(0, 0.5)
			open.Position = UDim2.new(0, 12, 0.5, ROW + GAP)
		else -- a phone: left of the DEV button, under the touch menu row
			open.AnchorPoint = Vector2.new(1, 0)
			open.Position = UDim2.new(1, -Minimap.menuInset() - ROW - GAP, 0, Minimap.MARGIN + ROW + 6)
		end
		panel.Position = UDim2.new(0, LEFT, 0.5, 0)
		panel.Size = UDim2.fromOffset(math.min(WIDTH, space.X - LEFT - GAP), math.min(HEIGHT, space.Y - 2 * GAP))
	end
	Minimap.resized:Connect(place)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	place()

	local function show(on: boolean)
		panel.Visible = on
		gui.DisplayOrder = if on then 15 else 13 -- the open panel covers the DEV button, which lies on its tabs on a phone
		open.Visible = not on and not player:GetAttribute("CardsAside") -- set while a line is written there on a phone
	end
	player:GetAttributeChangedSignal("CardsAside"):Connect(function()
		show(panel.Visible)
	end)
	local function close()
		show(false)
	end
	open.Activated:Connect(function()
		Theme.claimPanel(close)
		show(true)
	end)
	Theme.sealButton(panel).Activated:Connect(close)

	local status = Theme.label(panel, "Admin", { size = TEXT })
	status.Name = "Status"
	status.Position = UDim2.fromOffset(14, 4)
	status.Size = UDim2.new(1, -14 - ROW - 2 * GAP, 0, ROW)
	local function say(text: string, ok: boolean)
		status.Text = text
		status.TextColor3 = if ok then Theme.GAIN else Theme.LOSS
	end
	Net.onClient("DevTools.Reply", function(command: string, ok: boolean, message: string)
		say(`{command}: {message}`, ok)
	end)

	local bar = Instance.new("Frame")
	bar.Name = "Tabs"
	bar.BackgroundTransparency = 1
	bar.Position = UDim2.fromOffset(10, 4 + ROW + 4)
	bar.Size = UDim2.new(1, -20, 0, ROW)
	bar.Parent = panel

	local tabs: { TextButton } = {}
	local pages: { ScrollingFrame } = {}
	local function openPage(which: number)
		for i, tab in tabs do
			Theme.openTab(tab, i == which)
			pages[i].Visible = i == which
		end
	end
	for i, entry in PAGES do
		local tab = Theme.tab(bar, entry.name, TEXT)
		tab.Position = UDim2.new((i - 1) / #PAGES, GAP / 2, 0, 0)
		tab.Size = UDim2.new(1 / #PAGES, -GAP, 1, 0)
		tab.Activated:Connect(function()
			openPage(i)
		end)
		tabs[i] = tab

		local list = Instance.new("ScrollingFrame")
		list.Name = entry.name
		list.Position = UDim2.fromOffset(12, 4 + 2 * (ROW + 4) + 4)
		list.Size = UDim2.new(1, -20, 1, -(4 + 2 * (ROW + 4) + 4) - 10)
		list.BackgroundTransparency = 1
		list.BorderSizePixel = 0
		list.ScrollBarThickness = 6
		list.ScrollBarImageColor3 = Theme.GOLD
		list.ScrollingDirection = Enum.ScrollingDirection.Y
		list.AutomaticCanvasSize = Enum.AutomaticSize.Y
		list.CanvasSize = UDim2.new()
		list.Parent = panel
		Theme.rowInset(list)
		pages[i] = list
		local page = stack(list, "Page")
		page.Size = UDim2.new(1, -12, 0, 0) -- the scroll bar's room
		entry.fill(page, say)
	end
	openPage(1)
end

function AdminPanel.start()
	Flight.start()
	local gui: ScreenGui? = nil
	local function refresh()
		local on = player:GetAttribute("Developer") == true and player:GetAttribute("IntroDone") == true
		if on and not gui then
			local screen = Theme.screen("AdminPanel", 13) -- over the HUD, under the DEV list
			screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- same screen space as the minimap
			gui = screen
			build(screen)
		elseif gui then
			gui.Enabled = on
		end
	end
	player:GetAttributeChangedSignal("Developer"):Connect(refresh)
	player:GetAttributeChangedSignal("IntroDone"):Connect(refresh)
	refresh()
end

return AdminPanel
