--!strict
-- The journal's Stats tab: time played, distance, blades, trips, golems, quest gold, then have / total for each collection
-- and the chapters finished, in two columns on a wide page (one on a narrow one). The server counts everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Ui = require(script.Parent.Ui)

local StatsTab = {}

local TWO_COLUMNS = 520 -- px of page width from which the stats sit side by side

function StatsTab.build(parent: Frame, ctx: Ui.Ctx): Ui.Tab
	local root = Instance.new("Frame")
	root.Name = "Stats"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = parent
	local list = Ui.list(root)
	list.Position = UDim2.fromOffset(12, 10)
	list.Size = UDim2.new(1, -24, 1, -20)
	local oneColumn = list:FindFirstChildOfClass("UIListLayout")
	if oneColumn then
		oneColumn:Destroy()
	end
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	local function fit()
		local columns = if list.AbsoluteSize.X >= TWO_COLUMNS then 2 else 1
		grid.CellSize = UDim2.new(1 / columns, -(8 + 6 * (columns - 1)) / columns, 0, 36)
		grid:SetAttribute("Columns", columns)
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local empty = Ui.text(root, "The journal is still being opened...", 17, { alignX = Enum.TextXAlignment.Center })
	empty.AnchorPoint = Vector2.new(0.5, 0.5)
	empty.Position = UDim2.fromScale(0.5, 0.5)
	empty.Size = UDim2.new(0.7, 0, 0, 60)

	local function row(order: number, name: string, value: string)
		local line = Instance.new("Frame")
		line.BackgroundColor3 = Ui.PAPER_DARK
		local columns = grid:GetAttribute("Columns") :: number? or 1
		line.BackgroundTransparency = if math.ceil(order / columns) % 2 == 0 then 0.55 else 0.8 -- shade every other row
		line.BorderSizePixel = 0
		line.LayoutOrder = order
		Theme.corner(line, 3)
		local left = Ui.text(line, name, 17)
		left.Position = UDim2.fromOffset(10, 0)
		left.Size = UDim2.new(0.6, -10, 1, 0)
		local right = Ui.text(line, value, 17, { bold = true, alignX = Enum.TextXAlignment.Right })
		right.Position = UDim2.fromScale(0.6, 0)
		right.Size = UDim2.new(0.4, -10, 1, 0)
		line.Parent = list
	end

	local function refresh(d: Ui.Data?)
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		empty.Visible = d == nil
		if not d then
			return
		end
		local s = d.stats
		local minutes = math.floor((s.playtime or 0) / 60)
		local order = 0
		local function add(name: string, value: string)
			order += 1
			row(order, name, value)
		end
		add("Time played", `{minutes // 60} h {minutes % 60} m`)
		add("Distance walked", `{Ui.thousands(s.walked or 0)} m`)
		add("Blades struck", Ui.thousands(s.forged or 0))
		add("Waystone trips", Ui.thousands(s.travels or 0))
		add("Golems felled", Ui.thousands(s.golems or 0))
		add("Friends splinted", Ui.thousands(s.mended or 0))
		add("Quest gold earned", `{Ui.thousands(s.questGold or 0)} gold`)
		for _, c in d.collections do
			add(c.name, `{c.have} / {c.total}`)
		end
		local _, counts = ctx.chapters()
		local finished = 0
		for i, chapter in Chapters.LIST do
			if counts[i] >= chapter.need then
				finished += 1
			end
		end
		add("Chapters finished", `{finished} / {#Chapters.LIST}`)
	end
	refresh(nil)

	return { root = root, update = refresh }
end

return StatsTab
