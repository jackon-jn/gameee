--!strict
-- Island shop window: visitors see the owner's listings and buy; the owner also lists items from the inventory
-- (amount and price are typed) and takes listings back. Every number is re-checked on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.IslandCatalog)
local Items = require(ReplicatedStorage.Shared.Items)
local Net = require(ReplicatedStorage.Shared.Net)
local MenuKeys = require(script.Parent.Parent.Parent.MenuKeys)
local Theme = require(script.Parent.Parent.Parent.Theme)

local player = Players.LocalPlayer

local FORM_HEIGHT = 44

local Shop = {}

local gui: ScreenGui? = nil
local body: Frame? = nil
local status: TextLabel? = nil -- what the server last answered
local owned: { [string]: number } = {}
local locked: { [string]: boolean } = {}
local picked: string? = nil
local shownOwner = 0

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		child:Destroy()
	end
end

-- A list as tall as its parent, less `below` px at the bottom.
local function scroller(parent: Instance, below: number): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.new(1, 0, 1, -below)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 4
	list.ScrollBarImageColor3 = Theme.GOLD
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	Theme.rowInset(list)
	list.Parent = parent
	return list
end

local function numberBox(parent: Instance, placeholder: string, order: number, width: number): TextBox
	local box = Instance.new("TextBox")
	box.LayoutOrder = order
	box.Size = UDim2.new(width, -8, 1, 0)
	box.BackgroundColor3 = Theme.INK
	box.BackgroundTransparency = 0.1
	box.BorderSizePixel = 0
	box.FontFace = Theme.BODY_FONT
	box.TextColor3 = Theme.TEXT
	box.PlaceholderColor3 = Theme.MUTED
	box.PlaceholderText = placeholder
	box.Text = ""
	box.TextSize = 14
	box.ClearTextOnFocus = false
	Theme.corner(box)
	Theme.stroke(box, Theme.EDGE, 1, Theme.EDGE_ALPHA)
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
	-- The listings and the bag share one list, with the form fixed under it: on a phone three stacked lists ran off the screen.
	local list = scroller(body, if mine then FORM_HEIGHT + 8 else 0)
	if #rows == 0 then
		local empty = Theme.label(list, "Nothing for sale yet.", { color = Theme.MUTED })
		empty.Size = UDim2.new(1, 0, 0, 28)
	end
	for index, row in rows do
		local def = Items[row[1]]
		local line = Theme.panel(list, "Row")
		line.Size = UDim2.new(1, -6, 0, 52)
		line.LayoutOrder = index
		local text = Theme.label(line, `{def and def.name or row[1]}  x{row[3]}  -  {row[2]} gold each`, { size = 14 })
		text.Position = UDim2.fromOffset(8, 0)
		text.Size = UDim2.new(1, -100, 1, 0)
		local act = Theme.button(line, if mine then "Take back" else "Buy 1", 14)
		act.AnchorPoint = Vector2.new(1, 0.5)
		act.Position = UDim2.new(1, -6, 0.5, 0)
		act.Size = UDim2.fromOffset(84, 44)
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
	local head = Theme.label(list, "List an item from your bag", { size = 16, title = true, color = Theme.GOLD })
	head.LayoutOrder = C.SHOP.maxListings + 1
	head.Size = UDim2.new(1, 0, 0, 28)
	local picks: { [string]: TextButton } = {}
	local function showPicked()
		for id, pick in picks do
			local on = id == picked
			pick.TextColor3 = if on then Theme.GOLD else Theme.PARCHMENT
			Theme.stroke(
				pick,
				if on then Theme.GOLD else Theme.EDGE,
				if on then 2 else 1,
				if on then 0 else Theme.EDGE_ALPHA
			)
		end
	end
	for id, count in owned do
		local def = Items[id]
		if def and def.kind ~= "Gear" and count > 0 then -- the server refuses body gear
			local pick = Theme.button(list, `{def.name}  x{count}`, 14)
			pick.LayoutOrder = C.SHOP.maxListings + 2
			pick.Size = UDim2.new(1, -6, 0, 44)
			if locked[id] then -- locked in the bag: the server refuses it
				pick.Text = `{def.name}  x{count}  -  Locked`
				pick.TextColor3 = Theme.MUTED
			else
				pick.Activated:Connect(function()
					picked = id
					showPicked()
				end)
				picks[id] = pick
			end
		end
	end
	showPicked()
	if next(picks) == nil and next(owned) == nil then
		local none = Theme.label(list, "Your bag is empty.", { color = Theme.MUTED })
		none.LayoutOrder = C.SHOP.maxListings + 2
		none.Size = UDim2.new(1, 0, 0, 28)
	end
	local form = Instance.new("Frame")
	form.AnchorPoint = Vector2.new(0, 1)
	form.BackgroundTransparency = 1
	form.Position = UDim2.fromScale(0, 1)
	form.Size = UDim2.new(1, 0, 0, FORM_HEIGHT)
	form.Parent = body
	local formLayout = Instance.new("UIListLayout")
	formLayout.FillDirection = Enum.FillDirection.Horizontal
	formLayout.Padding = UDim.new(0, 8)
	formLayout.SortOrder = Enum.SortOrder.LayoutOrder
	formLayout.Parent = form
	local amount = numberBox(form, `Amount (1-{C.SHOP.maxAmount})`, 1, 0.28)
	local price = numberBox(form, `Price each (1-{C.SHOP.maxPrice})`, 2, 0.4)
	local sell = Theme.button(form, "List for sale", 16)
	sell.LayoutOrder = 3
	sell.Size = UDim2.fromScale(0.32, 1)
	sell.Activated:Connect(function()
		local n, p = whole(amount.Text, C.SHOP.maxAmount), whole(price.Text, C.SHOP.maxPrice)
		if picked and n and p then
			Net.fireServer("PlayerIsland.ShopList", picked, p, n)
		end
	end)
end

function Shop.close()
	if gui then
		gui:Destroy()
		gui, body, status = nil, nil, nil
	end
end

-- Writes the server's answer on the open window, which covers the toasts. False when no shop is open.
function Shop.say(ok: boolean, text: string): boolean
	if not status then
		return false
	end
	status.Text = text
	status.TextColor3 = if ok then Theme.GOLD else Theme.LOSS
	return true
end

function Shop.shows(ownerId: number): boolean
	return gui ~= nil and shownOwner == ownerId
end

function Shop.open(ownerId: number, rows: { any })
	if gui and shownOwner ~= ownerId then
		Shop.close()
	end
	shownOwner = ownerId
	if not gui then
		if player:GetAttribute("Cinematic") then -- no window opens in a camera shot
			return
		end
		Theme.claimPanel(Shop.close)
		local screen = Theme.screen("IslandShop", 21) -- as the Bag
		local panel = Theme.panel(screen, "Window")
		panel.AnchorPoint = Vector2.new(0.5, 0.5)
		panel.Position = UDim2.fromScale(0.5, 0.5)
		panel.Size = UDim2.fromScale(0.92, 0.8)
		panel.Active = true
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
		local answer = Theme.label(panel, "", { size = 14 })
		answer.Position = UDim2.fromOffset(12, 40)
		answer.Size = UDim2.new(1, -80, 0, 18)
		answer.TextScaled = true -- a long name shrinks to fit
		MenuKeys.window(Theme.sealButton(panel), Shop.close)
		Theme.ornaments(panel)
		local content = Instance.new("Frame")
		content.BackgroundTransparency = 1
		content.Position = UDim2.fromOffset(12, 62)
		content.Size = UDim2.new(1, -24, 1, -72)
		content.Parent = panel
		gui, body, status = screen, content, answer
	end
	render(ownerId, rows)
end

function Shop.start()
	Net.onClient("Inventory.Sync", function(items: any, locks: any)
		if type(items) == "table" then
			owned = items
			locked = if type(locks) == "table" then locks else {}
		end
	end)
end

return Shop
