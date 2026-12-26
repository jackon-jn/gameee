--!strict
-- Test tools, client half: a small DEV button on the left edge that only developers see (the server marks them with the
-- Player attribute "Developer"). It opens a list: the next time of day, and the recipe-tree weapons to try.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)

local DevTools = {}

local ROW = 44 -- px
-- Each stop starts a little before a change (dawn, dusk), so the switch plays out on screen.
local STOPS = {
	{ name = "Before dawn", clock = 5.5 },
	{ name = "Morning", clock = 9 },
	{ name = "Noon", clock = 12 },
	{ name = "Golden hour", clock = 16.8 },
	{ name = "Before dusk", clock = 18.2 },
	{ name = "Night", clock = 21 },
	{ name = "Midnight", clock = 0 },
}

local function build(gui: ScreenGui)
	local open = Theme.button(gui, "DEV", 14)
	open.Name = "Open"
	open.Size = UDim2.fromOffset(44, 44)
	local function place()
		if Minimap.cardSpan(gui.AbsoluteSize.X) == Minimap.MARGIN then
			open.AnchorPoint = Vector2.new(0, 0.5)
			open.Position = UDim2.new(0, 12, 0.5, 0)
		else -- a phone has its map on the left edge: under the touch menu row
			open.AnchorPoint = Vector2.new(1, 0)
			open.Position = UDim2.new(1, -Minimap.menuInset(), 0, Minimap.MARGIN + 44 + 6)
		end
	end
	Minimap.resized:Connect(place)
	place()

	local panel = Theme.panel(gui, "Panel")
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0, 0.5)
	panel.Position = UDim2.new(0, 12, 0.5, 0)
	panel.Size = UDim2.new(0, 300, 0.7, 0)
	panel.Visible = false

	local player = Players.LocalPlayer
	local function show(on: boolean)
		panel.Visible = on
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

	local title = Theme.label(panel, "Test tools", { size = 18, title = true })
	title.Position = UDim2.fromOffset(14, 8)
	title.Size = UDim2.new(1, -70, 0, 40)
	local shut = Theme.sealButton(panel)
	shut.AnchorPoint = Vector2.new(1, 0)
	shut.Position = UDim2.new(1, -8, 0, 6)
	shut.Activated:Connect(close)

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(10, 56)
	list.Size = UDim2.new(1, -20, 1, -66)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Theme.GOLD
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	Theme.rowInset(list)

	local function row(order: number, text: string): TextButton
		local button = Theme.button(list, text, 14)
		button.LayoutOrder = order
		button.Size = UDim2.new(1, -12, 0, ROW)
		return button
	end

	local time = row(-1, "Next time of day")
	local index = 0
	time.Activated:Connect(function()
		index = index % #STOPS + 1
		local stop = STOPS[index]
		Net.fireServer("DevTools.Clock", stop.clock)
		time.Text = `{stop.name} {string.format("%02d:%02d", stop.clock // 1, stop.clock % 1 * 60 // 1)}`
	end)

	local function weapon(order: number, text: string, id: string, color: Color3?)
		local button = row(order, text)
		if color then
			Theme.stroke(button, color, 2, 0.1)
		end
		button.Activated:Connect(function()
			Net.fireServer("DevTools.Weapon", id)
			close()
		end)
	end
	-- The weapon tree is not in this repo yet: without its table there is only the time of day.
	local module = ReplicatedStorage.Shared:FindFirstChild("WeaponStyles")
	if module then
		local styles = (require :: any)(module)
		for i, id in styles.ORDER do
			local style = styles.DATA[id]
			weapon(#styles.ORDER - i, `T{style.tier}  {style.name}  ({style.class or style.kind})`, id, style.glow) -- the strongest first
		end
		weapon(#styles.ORDER, "Put away", "")
	end
end

function DevTools.start()
	local player = Players.LocalPlayer
	local gui: ScreenGui? = nil
	local function refresh()
		local on = player:GetAttribute("Developer") == true and player:GetAttribute("IntroDone") == true
		if on and not gui then
			local screen = Theme.screen("DevTools", 14) -- over the HUD; the Bag and a held sheet hide it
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

return DevTools
