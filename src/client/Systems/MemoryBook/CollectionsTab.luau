--!strict
-- The journal's Collections tab: a chip per category and a grid of its entries. Found ones show their name, missing ones
-- a faded silhouette tile with "?". A found entry with a tip is a button that shows it under the grid
-- (docs/MVP-SPEC.md "Gathering"). The server sends the lists; this only draws them.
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
	local opened: string? = nil -- name of the entry whose tip shows
	local chipRow = Instance.new("ScrollingFrame") -- scrolls sideways: the chips are wider than a phone's page
	chipRow.BackgroundTransparency = 1
	chipRow.BorderSizePixel = 0
	chipRow.Position = UDim2.fromOffset(8, 4)
	chipRow.Size = UDim2.new(1, -16, 0, 48)
	chipRow.CanvasSize = UDim2.new()
	chipRow.AutomaticCanvasSize = Enum.AutomaticSize.X
	chipRow.ScrollingDirection = Enum.ScrollingDirection.X
	chipRow.ScrollBarThickness = 4
	chipRow.ScrollBarImageColor3 = Ui.INK
	chipRow.Selectable = false
	chipRow.Parent = root
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.Padding = UDim.new(0, 6)
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Parent = chipRow
	local inset = Instance.new("UIPadding") -- room for the chips' outline
	inset.PaddingTop, inset.PaddingLeft = UDim.new(0, 2), UDim.new(0, 2)
	inset.Parent = chipRow
	local count = Ui.text(root, "", 16, { bold = true, alignX = Enum.TextXAlignment.Right })
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.new(1, -10, 0, 52)
	count.Size = UDim2.fromOffset(160, 24)
	local grid = Ui.list(root)
	grid.Position = UDim2.fromOffset(8, 80)
	grid.Size = UDim2.new(1, -16, 1, -88)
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
		grid.Size = UDim2.new(1, -16, 1, if text then -128 else -88)
	end

	local refresh: () -> () = function() end
	refresh = function()
		for _, child in chipRow:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		for _, child in grid:GetChildren() do
			if not child:IsA("UIGridLayout") then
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
		for i, c in d.collections do
			local chip = Ui.chip(chipRow, c.name, 96, 40, i == picked)
			chip.LayoutOrder = i
			chip.Activated:Connect(function()
				picked, opened = i, nil
				refresh()
			end)
		end
		count.Text = `{collection.have} / {collection.total}`
		local phone = ctx.phone()
		cells.CellSize = if phone then UDim2.fromOffset(104, 52) else UDim2.fromOffset(136, 64)
		local openTip: string? = nil
		for i, item in collection.items do
			local note = if item.got then item.tip else nil
			local tile: GuiObject
			if note then
				local button = Instance.new("TextButton")
				button.Text = ""
				button.Activated:Connect(function()
					opened = if opened == item.name then nil else item.name
					showTip(if opened then note else nil)
				end)
				tile = button
				if opened == item.name then
					openTip = note
				end
			else
				tile = Instance.new("Frame")
			end
			tile.LayoutOrder = i
			tile.BorderSizePixel = 0
			tile.BackgroundColor3 = if item.got then Ui.PAPER_DARK else Ui.INK
			tile.BackgroundTransparency = if item.got then 0.1 else 0.78
			Theme.corner(tile, 3)
			Theme.stroke(tile, if item.got then Theme.GOLD else Ui.INK, 1, if item.got then 0.2 else 0.7)
			local label = Ui.text(tile, if item.got then item.name else "?", if item.got then 14 else 26, {
				alignX = Enum.TextXAlignment.Center,
				bold = item.got,
			})
			label.Size = UDim2.new(1, -8, 1, -4)
			label.Position = UDim2.fromOffset(4, 2)
			label.TextTransparency = if item.got then 0 else 0.6
			tile.Parent = grid
		end
		showTip(openTip)
	end
	refresh()

	return {
		root = root,
		update = function(d: Ui.Data?)
			data = d
			refresh()
		end,
	}
end

return CollectionsTab
