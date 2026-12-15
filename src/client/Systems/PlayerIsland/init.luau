--!strict
-- Player sky island client: the hub portal menu (Sky Archipelago / My Island / visit others), build mode and the shop window. All
-- decisions are the server's; this shows results from PlayerIsland.Result and opens windows from server messages.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Theme = require(script.Parent.Parent.Theme)
local Build = require(script.Build)
local Shop = require(script.Shop)

local PlayerIsland = {}

local menu: ScreenGui? = nil

local function closeMenu()
	if menu then
		menu:Destroy()
		menu = nil
	end
end

local function openMenu(list: any)
	closeMenu()
	if type(list) ~= "table" then
		return
	end
	local screen = Theme.screen("IslandMenu", 12)
	menu = screen
	local panel = Theme.panel(screen, "Window")
	panel.BackgroundTransparency = 0.05
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.9, 0.7)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(380, 440)
	limit.Parent = panel
	local title = Theme.label(panel, "Sky Islands", { size = 26, title = true, color = Theme.PARCHMENT })
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -110, 0, 34)
	local close = Theme.button(panel, "Close", 16)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 6)
	close.Size = UDim2.fromOffset(84, 36)
	close.Activated:Connect(closeMenu)
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(12, 52)
	scroll.Size = UDim2.new(1, -24, 1, -64)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Theme.GOLD
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	scroll.Parent = panel
	local sky = Theme.button(scroll, "Sky Archipelago", 18)
	sky.LayoutOrder = -1
	sky.Size = UDim2.new(1, -6, 0, 48)
	sky.Activated:Connect(function()
		closeMenu()
		Net.fireServer("PlayerIsland.Archipelago")
	end)
	if #list == 0 then
		local empty =
			Theme.label(scroll, "Your island is still loading. Try again in a moment.", { color = Theme.MUTED })
		empty.Size = UDim2.new(1, 0, 0, 40)
	end
	for i, row in list do
		local userId, name, mine = row[1], row[2], row[3]
		local button = Theme.button(scroll, if mine then "My Island" else `Visit {name}'s island`, 18)
		button.LayoutOrder = if mine then 0 else i
		button.Size = UDim2.new(1, -6, 0, 48)
		button.Activated:Connect(function()
			closeMenu()
			Net.fireServer("PlayerIsland.Visit", userId)
		end)
	end
end

function PlayerIsland.start()
	Build.start()
	Shop.start()
	Net.onClient("PlayerIsland.Menu", openMenu)
	Net.onClient("PlayerIsland.ShopView", function(ownerId: any, rows: any)
		if type(ownerId) == "number" and type(rows) == "table" then
			Shop.open(ownerId, rows)
		end
	end)
	Net.onClient("PlayerIsland.Result", function(ok: any, text: any)
		if type(text) ~= "string" then
			return
		end
		Build.say(ok == true, text)
		Banners.toast(
			if ok == true then "Island" else "Island - not done",
			text,
			if ok == true then Theme.GOLD else Theme.EMBER
		)
	end)
	Players.LocalPlayer.CharacterRemoving:Connect(function()
		closeMenu()
		Shop.close()
	end)
end

return PlayerIsland
