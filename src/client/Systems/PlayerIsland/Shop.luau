--!strict
-- Island shop window: visitors see the owner's listings and buy; the owner also lists items from the inventory
-- (amount and price are typed) and takes listings back. Every number is re-checked on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.IslandCatalog)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Parent.Theme)

local player = Players.LocalPlayer

local Shop = {}

local gui: ScreenGui? = nil
local body: Frame? = nil
local owned: { [string]: number } = {}
local picked: string? = nil
local shownOwner = 0

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		child:Destroy()
	end
end

local function scroller(parent: Instance, height: UDim): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.new(1, 0, height.Scale, height.Offset)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = Theme.GOLD
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	list.Parent = parent
	return list
end

local function numberBox(parent: Instance, placeholder: string, order: number): TextBox
	local box = Instance.new("TextBox")
	box.LayoutOrder = order
	box.Size = UDim2.new(0.5, -4, 0, 36)
	box.BackgroundColor3 = Theme.INK
	box.BackgroundTransparency = 0.1
	box.BorderSizePixel = 0
	box.FontFace = Theme.BODY_FONT
	box.TextColor3 = Theme.TEXT
	box.PlaceholderColor3 = Theme.MUTED
	box.PlaceholderText = placeholder
	box.Text = ""
	box.TextSize = 16
	box.ClearTextOnFocus = false
	Theme.corner(box)
	Theme.stroke(box, Theme.GOLD, 1, 0.4)
	box.Parent = parent
	return box
end

local function whole(text: string, hi: number): number?
	local n = tonumber(text)
	if n and n == n and n % 1 == 0 and n >= 1 and n <= hi then
		return n
	end
	return nil
end

local function render(ownerId: number, rows: { any })
	if not body then
		return
	end
	clear(body)
	local mine = ownerId == player.UserId
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = body

	local list = scroller(body, UDim.new(0, if mine then 130 else 250))
	list.LayoutOrder = 1
	if #rows == 0 then
		local empty = Theme.label(list, "Nothing for sale yet.", { color = Theme.MUTED })
		empty.Size = UDim2.new(1, 0, 0, 28)
	end
	for index, row in rows do
		local def = Items[row[1]]
		local line = Theme.panel(list, "Row")
		line.Size = UDim2.new(1, -6, 0, 44)
		line.LayoutOrder = index
		local text = Theme.label(line, `{def and def.name or row[1]}  x{row[3]}  -  {row[2]} gold each`, { size = 14 })
		text.Position = UDim2.fromOffset(8, 0)
		text.Size = UDim2.new(1, -96, 1, 0)
		local act = Theme.button(line, if mine then "Take back" else "Buy 1", 14)
		act.AnchorPoint = Vector2.new(1, 0.5)
		act.Position = UDim2.new(1, -6, 0.5, 0)
		act.Size = UDim2.fromOffset(84, 34)
		act.Activated:Connect(function()
			if mine then
				Net.fireServer("PlayerIsland.ShopUnlist", index)
			else
				Net.fireServer("PlayerIsland.ShopBuy", ownerId, index, 1, row[1], row[2])
			end
		end)
	end

	if not mine then
		return
	end
	local head = Theme.label(body, "List an item from your bag", { size = 16, title = true, color = Theme.GOLD })
	head.LayoutOrder = 2
	head.Size = UDim2.new(1, 0, 0, 22)
	local bag = scroller(body, UDim.new(0, 90))
	bag.LayoutOrder = 3
	local any = false
	for id, count in owned do
		local def = Items[id]
		if def and def.kind ~= "Gear" and count > 0 then -- the server refuses body gear
			any = true
			local pick = Theme.button(bag, `{def.name}  x{count}`, 14)
			pick.Size = UDim2.new(1, -6, 0, 30)
			pick.BackgroundTransparency = if picked == id then 0 else 0.5
			pick.Activated:Connect(function()
				picked = id
				render(ownerId, rows)
			end)
		end
	end
	if not any then
		local none = Theme.label(bag, "Your bag is empty.", { color = Theme.MUTED })
		none.Size = UDim2.new(1, 0, 0, 28)
	end
	local form = Instance.new("Frame")
	form.LayoutOrder = 4
	form.BackgroundTransparency = 1
	form.Size = UDim2.new(1, 0, 0, 36)
	form.Parent = body
	local formLayout = Instance.new("UIListLayout")
	formLayout.FillDirection = Enum.FillDirection.Horizontal
	formLayout.Padding = UDim.new(0, 8)
	formLayout.Parent = form
	local amount = numberBox(form, `Amount (1-{C.SHOP.maxAmount})`, 1)
	local price = numberBox(form, `Price each (1-{C.SHOP.maxPrice})`, 2)
	local list2 = Theme.button(body, "List for sale", 18)
	list2.LayoutOrder = 5
	list2.Size = UDim2.new(1, 0, 0, 40)
	list2.Activated:Connect(function()
		local n, p = whole(amount.Text, C.SHOP.maxAmount), whole(price.Text, C.SHOP.maxPrice)
		if picked and n and p then
			Net.fireServer("PlayerIsland.ShopList", picked, p, n)
		end
	end)
end

function Shop.close()
	if gui then
		gui:Destroy()
		gui, body = nil, nil
	end
end

function Shop.open(ownerId: number, rows: { any })
	if gui and shownOwner ~= ownerId then
		Shop.close()
	end
	shownOwner = ownerId
	if not gui then
		local screen = Theme.screen("IslandShop", 12)
		local panel = Theme.panel(screen, "Window")
		panel.BackgroundTransparency = 0.05
		panel.AnchorPoint = Vector2.new(0.5, 0.5)
		panel.Position = UDim2.fromScale(0.5, 0.5)
		panel.Size = UDim2.fromScale(0.92, 0.8)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(440, 470)
		limit.Parent = panel
		local owner = Players:GetPlayerByUserId(ownerId)
		local title = Theme.label(
			panel,
			if ownerId == player.UserId then "Your shop" else `{owner and owner.DisplayName or "Island"}'s shop`,
			{ size = 24, title = true, color = Theme.PARCHMENT }
		)
		title.Position = UDim2.fromOffset(12, 8)
		title.Size = UDim2.new(1, -110, 0, 32)
		local close = Theme.button(panel, "Close", 16)
		close.AnchorPoint = Vector2.new(1, 0)
		close.Position = UDim2.new(1, -8, 0, 6)
		close.Size = UDim2.fromOffset(84, 36)
		close.Activated:Connect(Shop.close)
		local content = Instance.new("Frame")
		content.BackgroundTransparency = 1
		content.Position = UDim2.fromOffset(12, 48)
		content.Size = UDim2.new(1, -24, 1, -58)
		content.Parent = panel
		gui, body = screen, content
	end
	render(ownerId, rows)
end

function Shop.start()
	Net.onClient("Inventory.Sync", function(items: any)
		if type(items) == "table" then
			owned = items
		end
	end)
end

return Shop
