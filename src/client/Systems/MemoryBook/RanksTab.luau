--!strict
-- The journal's Ranks tab: who has written the most of the server's story, today on this server or all time. The server
-- publishes both lists as JSON attributes on the workspace and the reader's own points on their Player; this only draws.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Theme = require(script.Parent.Parent.Parent.Theme)
local Ui = require(script.Parent.Ui)

local RanksTab = {}

local ROWS = 10
local ROW_HEIGHT = 30
local PAGES = {
	{
		name = "Today",
		list = "StoryToday",
		own = "StoryToday",
		empty = "Nobody is on today's page yet.",
		unwritten = "Today's page is still being written.",
	},
	{
		name = "All time",
		list = "StoryAllTime",
		own = "StoryTotal",
		empty = "Nobody is on this page yet.",
		unwritten = "The all-time page is still being written.",
	},
}

type Entry = { id: number, name: string, points: number }

-- nil when the attribute is missing or is not a list; rows of the wrong shape are left out.
local function read(attribute: string): { Entry }?
	local raw = workspace:GetAttribute(attribute)
	if type(raw) ~= "string" then
		return nil
	end
	local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(decoded) ~= "table" then
		return nil
	end
	local out: { Entry } = {}
	for _, row in ipairs(decoded) do
		if
			#out < ROWS
			and type(row) == "table"
			and type(row.id) == "number"
			and type(row.name) == "string"
			and type(row.points) == "number"
		then
			table.insert(out, { id = row.id, name = row.name, points = row.points })
		end
	end
	return out
end

-- One line: place, name (cut when long), points. The reader's own line is bold.
local function line(parent: Instance, place: string, name: string, points: number, mine: boolean): Frame
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	local rank = Ui.text(row, place, 16, { bold = mine })
	rank.Size = UDim2.new(0, 34, 1, 0)
	local who = Ui.text(row, name, 16, { bold = mine })
	who.Position = UDim2.fromOffset(38, 0)
	who.Size = UDim2.new(1, -134, 1, 0)
	who.TextWrapped = false
	who.TextTruncate = Enum.TextTruncate.AtEnd
	local score = Ui.text(row, Ui.thousands(points), 16, { bold = mine, alignX = Enum.TextXAlignment.Right })
	score.AnchorPoint = Vector2.new(1, 0)
	score.Position = UDim2.fromScale(1, 0)
	score.Size = UDim2.new(0, 92, 1, 0)
	row.Parent = parent
	return row
end

function RanksTab.build(parent: Frame, ctx: Ui.Ctx): Ui.Tab
	local player = Players.LocalPlayer
	local root = Instance.new("Frame")
	root.Name = "Ranks"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = parent

	local picked = 1
	local tabRow = Ui.tabRow(root)
	local list = Ui.list(root)
	list.Position = UDim2.fromOffset(6, 52)
	local layout = list:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	layout.Padding = UDim.new(0, 0)

	local note = Ui.text(root, "", 16, { alignX = Enum.TextXAlignment.Center })
	note.AnchorPoint = Vector2.new(0.5, 0.5)
	note.Position = UDim2.fromScale(0.5, 0.5)
	note.Size = UDim2.new(0.8, 0, 0, 60)

	-- the reader's line under the list, for when they are not among the ten
	local footer = Instance.new("Frame")
	footer.Name = "You"
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 12, 1, -6)
	footer.Size = UDim2.new(1, -30, 0, ROW_HEIGHT) -- lines up with the list's padded rows
	footer.Parent = root
	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = Theme.INK_TEXT
	rule.BackgroundTransparency = 0.6
	rule.BorderSizePixel = 0
	rule.Size = UDim2.new(1, 0, 0, 1)
	rule.Parent = footer

	local tabs: { TextButton } = {}
	local function refresh()
		local page = PAGES[picked]
		local rows = read(page.list)
		for i, tab in tabs do
			Theme.openTab(tab, i == picked)
		end
		for _, child in list:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local listed = false
		local shown: { Entry } = rows or {}
		for i, entry in shown do
			local mine = entry.id == player.UserId
			listed = listed or mine
			line(list, `{i}.`, entry.name, entry.points, mine).LayoutOrder = i
		end
		note.Visible = rows == nil or #rows == 0
		note.Text = if rows then page.empty else page.unwritten
		local old = footer:FindFirstChild("Line")
		if old then
			old:Destroy()
		end
		-- people on the admin list have no points and never score
		local points = player:GetAttribute(page.own)
		footer.Visible = not listed and type(points) == "number"
		if footer.Visible then
			line(footer, "", "You", points :: number, true).Name = "Line"
		end
		list.Size = UDim2.new(1, -12, 1, if footer.Visible then -92 else -58)
	end

	-- the server's scores move all the time: rows are only rebuilt while the tab is on screen (showing it refreshes)
	local function changed()
		if root.Visible and ctx.open() then
			refresh()
		end
	end

	for i, page in PAGES do
		local tab = Ui.tab(tabRow, page.name, 112, i)
		tabs[i] = tab
		tab.Activated:Connect(function()
			picked = i
			refresh()
		end)
		workspace:GetAttributeChangedSignal(page.list):Connect(changed)
		player:GetAttributeChangedSignal(page.own):Connect(changed)
	end

	return { root = root, update = changed }
end

return RanksTab
