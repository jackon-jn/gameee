--!strict
-- Shared bits of the journal tabs: the snapshot type and its checked parse, ink-on-paper builders, number formats.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PhoneLayout = require(ReplicatedStorage.Shared.PhoneLayout)
local Theme = require(script.Parent.Parent.Parent.Theme)

local Ui = {}

Ui.INK = Color3.fromRGB(58, 42, 28)
Ui.PAPER_DARK = Color3.fromRGB(205, 186, 146)
Ui.RIBBON = Color3.fromRGB(150, 52, 44)
Ui.GREEN = Color3.fromRGB(70, 110, 62)

export type Quest = {
	key: string,
	id: string,
	title: string,
	giver: string,
	text: string,
	kind: string,
	goal: number,
	n: number,
	claimed: boolean,
	state: string,
	gold: number,
}
export type Collection = {
	id: string,
	name: string,
	have: number,
	total: number,
	items: { { name: string, got: boolean, tip: string? } },
}
export type Data = {
	now: number,
	nextDay: number,
	nextWeek: number,
	tracked: string,
	nearBoard: boolean,
	daily: { Quest },
	weekly: { Quest },
	side: { Quest },
	stats: { [string]: number },
	collections: { Collection },
}
-- What a tab hands back: its root frame, and a refresh for new data (nil until the first snapshot arrives).
export type Tab = { root: Frame, update: (data: Data?) -> () }
export type Ctx = { phone: () -> boolean, open: () -> boolean, chapters: () -> (number, { number }) }

local function num(v: any, default: number): number
	return if type(v) == "number" and v == v then v else default
end

local function str(v: any, default: string): string
	return if type(v) == "string" then v else default
end

local function quests(raw: any, section: string): { Quest }
	local out: { Quest } = {}
	if type(raw) ~= "table" then
		return out
	end
	for i, q in raw do
		if type(q) == "table" then
			local state = str(q.state, "active")
			table.insert(out, {
				key = str(q.key, `{section}:{i}`),
				id = str(q.id, ""),
				title = str(q.title, "A quiet task"),
				giver = str(q.giver, ""),
				text = str(q.text, ""),
				kind = str(q.kind, ""),
				goal = math.max(num(q.goal, 1), 1),
				n = math.max(num(q.n, 0), 0),
				claimed = q.claimed == true or state == "claimed",
				state = state,
				gold = num(q.gold, 0),
			})
		end
	end
	return out
end

-- Checks the Journal.Data table from the server; nil if it is not a table.
function Ui.parse(raw: any): Data?
	if type(raw) ~= "table" then
		return nil
	end
	local stats: { [string]: number } = {}
	if type(raw.stats) == "table" then
		for k, v in raw.stats do
			if type(k) == "string" then
				stats[k] = num(v, 0)
			end
		end
	end
	local collections: { Collection } = {}
	if type(raw.collections) == "table" then
		for _, c in raw.collections do
			if type(c) == "table" then
				local items: { { name: string, got: boolean, tip: string? } } = {}
				for _, it in if type(c.items) == "table" then c.items else {} do
					if type(it) == "table" then
						local tip: string? = if type(it.tip) == "string" then it.tip else nil
						table.insert(items, { name = str(it.name, "?"), got = it.got == true, tip = tip })
					end
				end
				table.insert(collections, {
					id = str(c.id, ""),
					name = str(c.name, "Unnamed"),
					have = num(c.have, 0),
					total = num(c.total, #items),
					items = items,
				})
			end
		end
	end
	return {
		now = num(raw.now, os.time()),
		nextDay = num(raw.nextDay, 0),
		nextWeek = num(raw.nextWeek, 0),
		tracked = str(raw.tracked, "main"),
		nearBoard = raw.nearBoard == true,
		daily = quests(raw.daily, "daily"),
		weekly = quests(raw.weekly, "weekly"),
		side = quests(raw.side, "side"),
		stats = stats,
		collections = collections,
	}
end

-- 1234567 -> "1,234,567"
function Ui.thousands(n: number): string
	local out = tostring(math.floor(n))
	local count = 1
	while count > 0 do
		out, count = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1,%2")
	end
	return out
end

-- Seconds as "2 d 4 h", "5 h 12 m" or "12 m".
function Ui.span(seconds: number): string
	local minutes = math.max(math.floor(seconds / 60), 0)
	local days, hours = minutes // 1440, (minutes // 60) % 24
	if days > 0 then
		return `{days} d {hours} h`
	elseif hours > 0 then
		return `{hours} h {minutes % 60} m`
	end
	return `{minutes} m`
end

-- px a button of the book is high: a finger's size on a touch screen, where the held sheet draws a little smaller.
function Ui.hit(): number
	return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then PhoneLayout.HIT else 44
end

-- Ink text on paper (no stroke).
function Ui.text(parent: Instance, text: string, size: number, options: Theme.LabelOptions?): TextLabel
	local opts: Theme.LabelOptions = options or {}
	opts.size = size
	opts.color = opts.color or Ui.INK
	local label = Theme.label(parent, text, opts)
	label.TextStrokeTransparency = 1
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MinTextSize = math.min(size, 12)
	end
	return label
end

-- A paper-coloured button (chip or action) with ink text.
function Ui.chip(parent: Instance, text: string, width: number, height: number, on: boolean): TextButton
	local button = Theme.button(parent, text, 15)
	button.Size = UDim2.fromOffset(width, height)
	button.Selectable = true
	Ui.mark(button, on)
	return button
end

-- Chip look: filled gold when on, dark ink when off.
function Ui.mark(button: TextButton, on: boolean)
	button.BackgroundColor3 = if on then Theme.GOLD else Theme.INK
	button.BackgroundTransparency = if on then 0 else 0.1
	button.TextColor3 = if on then Ui.INK else Theme.PARCHMENT
end

-- px around and between a list's rows, so borders, a glow and the last row's button stay whole.
Ui.LIST_GAP = 8
Ui.LIST_TOP = 6
Ui.LIST_BOTTOM = 8

-- A vertical scroll list that sizes its canvas to its rows.
function Ui.list(parent: Instance): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Ui.INK
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, Ui.LIST_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	local inset = Instance.new("UIPadding")
	inset.PaddingTop = UDim.new(0, Ui.LIST_TOP)
	inset.PaddingLeft = UDim.new(0, 6)
	inset.PaddingRight = UDim.new(0, 12) -- the scroll bar
	inset.PaddingBottom = UDim.new(0, Ui.LIST_BOTTOM)
	inset.Parent = scroll
	scroll.Parent = parent
	return scroll
end

-- A row for underlined tabs (Ui.tab) along the top of a page; it scrolls sideways when a phone's page is narrower.
function Ui.tabRow(parent: Instance): ScrollingFrame
	local row = Instance.new("ScrollingFrame")
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.CanvasSize = UDim2.new()
	row.AutomaticCanvasSize = Enum.AutomaticSize.X
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.ScrollBarThickness = 3
	row.ScrollBarImageColor3 = Ui.INK
	row.Selectable = false
	row.Size = UDim2.new(1, -16, 0, Ui.hit() + 3) -- 3 for the bar
	row.Position = UDim2.fromOffset(8, 2)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	row.Parent = parent
	return row
end

-- One tab of a tabRow: Theme.openTab(tab, true) underlines it.
function Ui.tab(row: ScrollingFrame, name: string, width: number, order: number): TextButton
	local tab = Theme.tab(row, name, 16)
	tab.Size = UDim2.fromOffset(width, Ui.hit())
	tab.LayoutOrder = order
	return tab
end

local COUNT = 84 -- px for the "1,500 / 1,500" beside a bar

-- A thin progress bar with n / goal beside it, `width` wide together.
function Ui.bar(parent: Instance, n: number, goal: number, position: UDim2, width: UDim): Frame
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Ui.PAPER_DARK
	track.BorderSizePixel = 0
	track.Position = position
	track.Size = UDim2.new(width.Scale, width.Offset - COUNT - 6, 0, 10)
	Theme.corner(track, 2)
	Theme.stroke(track, Ui.INK, 1, 0.6)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = if n >= goal then Ui.GREEN else Theme.GOLD
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(math.clamp(n / goal, 0, 1), 1)
	Theme.corner(fill, 2)
	fill.Parent = track
	track.Parent = parent
	local count = Ui.text(parent, `{Ui.thousands(math.min(n, goal))} / {Ui.thousands(goal)}`, 13)
	count.Position = position + UDim2.new(width.Scale, width.Offset - COUNT, 0, -5)
	count.Size = UDim2.fromOffset(COUNT, 20)
	return track
end

return Ui
