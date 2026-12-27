--!strict
-- The journal's Collections tab: an underlined tab per category and a grid of its entries. Found ones show their name,
-- missing ones a faded silhouette tile with "?", or "Where to look?" if they have a tip. An entry with a tip is a button
-- that shows it under the grid (docs/MVP-SPEC.md "Gathering"). The server sends the lists; this only draws them.
local Theme = require(script.Parent.Parent.Parent.Theme)
local Ui = require(script.Parent.Ui)

local CollectionsTab = {}

function CollectionsTab.build(parent: Frame, ctx: Ui.Ctx): Ui.Tab
	local root = Instance.new("Frame")
	root.Name = "Collections"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = parent

	local data: Ui.Data? = nil
	local picked = 1
	local opened: number? = nil -- place in the list of the entry whose tip shows
	local tabRow = Ui.tabRow(root)
	local count = Ui.text(root, "", 16, { bold = true, alignX = Enum.TextXAlignment.Right })
	count.AnchorPoint = Vector2.new(1, 0)
	local top = Ui.hit() + 2 -- px of the page the tabs take
	count.Position = UDim2.new(1, -14, 0, top)
	count.Size = UDim2.fromOffset(160, 24)
	local grid = Ui.list(root)
	grid.Position = UDim2.fromOffset(2, top + 24)
	grid.Size = UDim2.new(1, -6, 1, -top - 28)
	local layout = grid:FindFirstChildOfClass("UIListLayout")
	if layout then
		layout:Destroy() -- the grid has its own layout
	end
	local cells = Instance.new("UIGridLayout")
	cells.SortOrder = Enum.SortOrder.LayoutOrder
	cells.CellPadding = UDim2.fromOffset(8, 8)
	cells.Parent = grid
	local empty = Ui.text(root, "No pages here yet. Go and find something worth keeping.", 17, {
		alignX = Enum.TextXAlignment.Center,
	})
	empty.AnchorPoint = Vector2.new(0.5, 0.5)
	empty.Position = UDim2.fromScale(0.5, 0.5)
	empty.Size = UDim2.new(0.7, 0, 0, 60)

	local tip = Ui.text(root, "", 14, { alignX = Enum.TextXAlignment.Center })
	tip.AnchorPoint = Vector2.new(0, 1)
	tip.Position = UDim2.new(0, 8, 1, -4)
	tip.Size = UDim2.new(1, -16, 0, 36)

	local function showTip(text: string?)
		tip.Text = text or ""
		tip.Visible = text ~= nil
		grid.Size = UDim2.new(1, -6, 1, -top - (if text then 68 else 28))
	end

	local refresh: () -> () = function() end
	refresh = function()
		for _, child in tabRow:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		for _, child in grid:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local d = data
		local collection = if d then d.collections[picked] else nil
		empty.Visible = collection == nil
		count.Text = ""
		if not d or not collection then
			showTip(nil)
			return
		end
		local phone = ctx.phone()
		-- on a phone the tabs share the page's width, so the last is not cut off (no width yet before the first layout)
		local share = tabRow.AbsoluteSize.X // #d.collections - 6
		local width = if not phone then 112 elseif share > 0 then math.min(share, 74) else 74
		for i, c in d.collections do
			local tab = Ui.tab(tabRow, c.name, width, i)
			tab.TextWrapped = true
			Theme.openTab(tab, i == picked)
			tab.Activated:Connect(function()
				picked, opened = i, nil
				refresh()
			end)
		end
		count.Text = `{collection.have} / {collection.total}`
		cells.CellSize = if phone then UDim2.fromOffset(104, Ui.hit()) else UDim2.fromOffset(136, 64)
		local openTip: string? = nil
		for i, item in collection.items do
			local note = item.tip
			local tile: GuiObject
			if note then
				local button = Instance.new("TextButton")
				button.Text = ""
				button.Activated:Connect(function()
					opened = if opened == i then nil else i
					showTip(if opened then note else nil)
				end)
				tile = button
				if opened == i then
					openTip = note
				end
			else
				tile = Instance.new("Frame")
			end
			tile.LayoutOrder = i
			tile.BorderSizePixel = 0
			tile.BackgroundColor3 = if item.got then Ui.PAPER_DARK else Theme.INK_TEXT
			tile.BackgroundTransparency = if item.got then 0.1 else 0.78
			Theme.corner(tile, 3)
			Theme.stroke(tile, if item.got then Theme.GOLD else Theme.INK_TEXT, 1, if item.got then 0.2 else 0.7)
			local text = if item.got then item.name elseif note then "Where to look?" else "?"
			local label = Ui.text(tile, text, if text == "?" then 26 else 14, {
				alignX = Enum.TextXAlignment.Center,
				bold = item.got,
			})
			label.Size = UDim2.new(1, -8, 1, -4)
			label.Position = UDim2.fromOffset(4, 2)
			label.TextTransparency = if item.got then 0 elseif note then 0.25 else 0.6
			tile.Parent = grid
		end
		showTip(openTip)
	end
	refresh()
	tabRow:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		refresh()
	end)

	return {
		root = root,
		update = function(d: Ui.Data?)
			data = d
			refresh()
		end,
	}
end

return CollectionsTab
