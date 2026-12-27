--!strict
-- The journal's Quests tab: underlined filters, one card per quest (main, side, daily, weekly), the notice-board section and a
-- footer with the followed quest, counts and reset timers. The server owns every number; this only asks and shows.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Net = require(ReplicatedStorage.Shared.Net)
local StoryQuest = require(ReplicatedStorage.Shared.StoryQuest)
local Icons = require(script.Parent.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Ui = require(script.Parent.Ui)

local QuestsTab = {}

local FILTERS = { "All", "Main", "Side", "Daily", "Weekly", "Done" }
local MAX_ACTIVE_SIDE = 3 -- the server's cap (docs/MVP-SPEC.md, Quest journal); it enforces it, this only greys Take out
local ROW_MORE = 26 -- px the lowest quest card is higher than its buttons: the reward's line over them, 4 px under them
local TOP = 2 -- px of the page above the filters
local FOOTER = 24
local TEXT_X = 60 -- px: a card's text starts right of its icon
local SIDE = 208 -- px at a card's right for the reward and two buttons
local SIDE_ONE = 124 -- the same with one button
-- The Captain's Hunt (server Journal/Hunt) and the one to swap it for: their words are the clue, so their cards show them.
local SWAP = "side:swap"
local HUNT = { ["side:hunt"] = true, [SWAP] = true }
local HUNT_MORE = 32 -- px its card gets on a page narrower than HUNT_WIDE, where they take up to three lines
local HUNT_WIDE = 800
-- What each kind of quest shows on its card: a whole picture, or a cell of the Bag's sheet.
local PICTURE: { [string]: string } = {
	main = Icons.BOOK,
	travel = Icons.WAYSTONE,
	golem = Icons.GOLEM,
	meet = Icons.POI.worldTree,
}
local CELL: { [string]: string } = { forge = "Blade", walk = "Speed", mend = "Bandage" }
local EMPTY: { [string]: string } = {
	All = "Nothing is written here yet. Walk the world a while and this page will fill itself.",
	Main = "Every page of the main tale is turned. The next one is still being written.",
	Side = "No requests yet. The townsfolk on the plaza by the spawn always need a hand.",
	Daily = "Today's small tasks are all done. Come back when the sun turns over.",
	Weekly = "This week's pages are filled. A fresh set comes with the new week.",
	Done = "Nothing finished yet. Every deed you complete is pressed into this page.",
}

type Item = {
	key: string,
	title: string,
	sub: string,
	section: string,
	n: number,
	goal: number,
	gold: number,
	done: boolean, -- finished for good (claimed, or a story step or chapter that is over)
	ready: boolean, -- goal reached, waiting for a claim or hand-in
	followable: boolean,
	claim: (() -> ())?,
	quest: Ui.Quest?,
}

local player = Players.LocalPlayer

local function kindWord(kind: string): string
	local words: { [string]: string } = {
		forge = "Forging",
		travel = "Travel",
		walk = "Wayfaring",
		golem = "Hunting",
		meet = "Wildlife",
	}
	return words[kind] or "Errand"
end

local function questItem(q: Ui.Quest, section: string, index: number): Item
	local sub = if section == "side" then (if q.giver ~= "" then q.giver else "A request") else kindWord(q.kind)
	if HUNT[q.key] then
		sub = q.text
	end
	if section == "daily" then
		sub = `Daily · {sub}`
	elseif section == "weekly" then
		sub = `Weekly · {sub}`
	end
	local ready = q.n >= q.goal and not q.claimed
	local claim: (() -> ())? = nil
	if ready and section ~= "side" then
		claim = function()
			Net.fireServer("Journal.Claim", section, index)
		end
	end
	return {
		key = q.key,
		title = q.title,
		sub = sub,
		section = section,
		n = q.n,
		goal = q.goal,
		gold = q.gold,
		done = q.claimed,
		ready = ready,
		followable = not q.claimed,
		claim = claim,
		quest = q,
	}
end

-- Main rows come from the story step and the current chapter, never from the server's snapshot.
local function mainItems(ctx: Ui.Ctx): { Item }
	local items: { Item } = {}
	local step = StoryQuest.clamp(player:GetAttribute("StoryStep"))
	local hits = player:GetAttribute("StoryHits")
	for i, s in StoryQuest.STEPS do
		if i <= step then
			local goal = s.goal or 1
			table.insert(items, {
				key = "main",
				title = s.title,
				sub = `Main · {s.hint}`,
				section = "main",
				n = if i < step then goal elseif s.goal and type(hits) == "number" then math.min(hits, goal) else 0,
				goal = goal,
				gold = s.gold,
				done = i < step,
				ready = false,
				followable = i == step,
				claim = nil,
				quest = nil,
			})
		end
	end
	local current, counts = ctx.chapters()
	for i, chapter in Chapters.LIST do
		local finished: boolean = counts[i] >= chapter.need
		if finished or i == current then
			local item: Item = {
				key = "main",
				title = `Chapter {i} · {chapter.title}`,
				sub = `Main · {chapter.goal}`,
				section = "main",
				n = counts[i],
				goal = chapter.need,
				gold = 0,
				done = finished,
				ready = false,
				followable = false,
				claim = nil,
				quest = nil,
			}
			table.insert(items, item)
		end
	end
	return items
end

local function build(parent: Frame, ctx: Ui.Ctx): Ui.Tab
	local root = Instance.new("Frame")
	root.Name = "Quests"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = false
	root.Parent = parent

	local data: Ui.Data? = nil
	local receivedAt = os.clock()
	local filter = "All"
	local forcedBoard = false
	local tabs: { [string]: TextButton } = {}
	local refresh: () -> () = function() end

	local tabRow = Ui.tabRow(root)
	for i, name in FILTERS do
		local tab = Ui.tab(tabRow, name, 62, i)
		tabs[name] = tab
		tab.Activated:Connect(function()
			filter = name
			refresh()
		end)
	end
	local counts = Ui.text(root, "", 14, { alignX = Enum.TextXAlignment.Right })
	counts.AnchorPoint = Vector2.new(1, 0)
	counts.Position = UDim2.new(1, -14, 0, 2)
	counts.Size = UDim2.fromOffset(120, 44)

	local list = Ui.list(root)
	local top = TOP + Ui.hit()
	list.Position = UDim2.fromOffset(2, top)
	list.Size = UDim2.new(1, -6, 1, -top - FOOTER)

	-- Whole cards fill the page: as many as fit at the lowest height or more, stretched to share what is left.
	local function rowHeight(): number
		local lowest = Ui.hit() + ROW_MORE
		local room = list.AbsoluteSize.Y - Ui.LIST_TOP - Ui.LIST_BOTTOM + Ui.LIST_GAP
		local rows = math.floor(room / (lowest + Ui.LIST_GAP))
		return if rows < 2 then lowest else math.floor(room / rows) - Ui.LIST_GAP
	end
	local function fitRow(row: Frame)
		local more = if HUNT[row.Name] and list.AbsoluteSize.X < HUNT_WIDE then HUNT_MORE else 0
		row.Size = UDim2.new(1, 0, 0, rowHeight() + more)
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		for _, row in list:GetChildren() do
			if row:IsA("Frame") then
				fitRow(row)
			end
		end
	end)

	local empty = Ui.text(root, "", 17, { alignX = Enum.TextXAlignment.Center })
	empty.AnchorPoint = Vector2.new(0.5, 0.5)
	empty.Position = UDim2.new(0.5, 0, 0.5, -10)
	empty.Size = UDim2.new(0.7, 0, 0, 80)

	-- One line; its text ends well before the right corner, where the hand's thumb holds the book.
	local footer = Instance.new("Frame")
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 8, 1, -2)
	footer.Size = UDim2.new(1, -16, 0, FOOTER - 2)
	footer.Parent = root
	local ribbon = Ui.text(footer, "", 14, { bold = true })
	ribbon.Size = UDim2.new(0.42, -8, 1, 0)
	ribbon.TextTruncate = Enum.TextTruncate.AtEnd
	local timers = Ui.text(footer, "", 13)
	timers.Position = UDim2.fromScale(0.42, 0)
	timers.Size = UDim2.new(0.58, -60, 1, 0)

	local function follow(item: Item, followed: boolean)
		Net.fireServer("Journal.Track", if followed or item.section == "main" then "main" else item.key)
	end

	-- The dark plate at a card's left with the picture of its kind.
	local function addIcon(row: Frame, item: Item)
		local plate = Instance.new("Frame")
		plate.Name = "Kind"
		plate.AnchorPoint = Vector2.new(0, 0.5)
		plate.BackgroundColor3 = Theme.INK_TEXT
		plate.BackgroundTransparency = if item.done then 0.5 else 0.1
		plate.BorderSizePixel = 0
		plate.Position = UDim2.new(0, 8, 0.5, 0)
		plate.Size = UDim2.fromOffset(44, 44)
		Theme.corner(plate, 4)
		Theme.stroke(plate, Theme.EDGE, 1, Theme.EDGE_ALPHA)
		plate.Parent = row
		local kind = if item.quest then item.quest.kind else "main"
		local cell = CELL[kind]
		local icon = Icons.image(plate, PICTURE[kind] or Icons.BOOK, Theme.GOLD)
		icon.Size = UDim2.fromScale(0.66, 0.66)
		if cell then
			Icons.setBag(icon, cell)
		end
	end

	-- One card: icon, title, sub line, bar, reward, then the buttons that fit the quest's state. The followed one glows.
	local function addRow(
		item: Item,
		order: number,
		tracked: string,
		action: { text: string, run: () -> () }?
	): TextButton?
		local followed = item.key == tracked and item.followable
		local row = Instance.new("Frame")
		row.Name = item.key
		row.BackgroundColor3 = if followed then Theme.PAPER else Ui.PAPER_DARK
		row.BackgroundTransparency = if followed then 0.1 elseif item.done then 0.6 else 0.3
		row.BorderSizePixel = 0
		fitRow(row)
		row.LayoutOrder = order
		Theme.corner(row, 3)
		if followed then
			Theme.stroke(row, Theme.INK_GOLD, 1, 0)
			local glow = Instance.new("UIShadow")
			glow.Name = "Glow"
			glow.BlurRadius = UDim.new(0, 12)
			glow.Color = Theme.GOLD
			glow.ShowBehindParent = false
			glow.Transparency = 0.15
			glow.Parent = row
		end
		row.Parent = list
		addIcon(row, item)
		-- Only a finished quest has something beside its Follow button; the others give their words that room.
		local textWidth = UDim.new(1, -(TEXT_X + if item.ready then SIDE else SIDE_ONE))
		local title = Ui.text(row, item.title, 17, { bold = true })
		title.Position = UDim2.fromOffset(TEXT_X, 4)
		title.Size = UDim2.new(textWidth, UDim.new(0, 22))
		title.TextTruncate = Enum.TextTruncate.AtEnd
		local sub = Ui.text(row, item.sub, 13, { color = Color3.fromRGB(96, 76, 54) })
		sub.Position = UDim2.fromOffset(TEXT_X, 26)
		sub.Size = UDim2.new(textWidth, UDim.new(0, 16))
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		if HUNT[item.key] then
			sub.Size = UDim2.new(textWidth, UDim.new(1, -48)) -- down to the bar
			sub.TextYAlignment = Enum.TextYAlignment.Top
		end
		Ui.bar(row, item.n, item.goal, UDim2.new(0, TEXT_X, 1, -20), UDim.new(1, -(TEXT_X + SIDE)))
		if item.gold > 0 then
			local reward = Ui.text(row, `{item.gold} gold`, 15, { bold = true, alignX = Enum.TextXAlignment.Right })
			reward.AnchorPoint = Vector2.new(1, 0)
			reward.Position = UDim2.new(1, -10, 0, 4)
			reward.Size = UDim2.fromOffset(110, 18)
		end
		local x = -10
		if item.followable and not action then
			local button = Ui.chip(row, if followed then "Following" else "Follow", 92, Ui.hit(), followed)
			button.AnchorPoint = Vector2.new(1, 1)
			button.Position = UDim2.new(1, x, 1, -4)
			button.Activated:Connect(function()
				follow(item, followed)
			end)
			x -= 98
		end
		local act = action
		if not act and item.claim then
			local claim = item.claim
			act = { text = "Claim", run = claim }
		end
		if act then
			local button = Ui.chip(row, act.text, 92, Ui.hit(), true)
			button.AnchorPoint = Vector2.new(1, 1)
			button.Position = UDim2.new(1, x, 1, -4)
			button.Activated:Connect(act.run)
			return button
		elseif item.ready and item.section == "side" and not HUNT[item.key] then
			local note = Ui.text(row, "Hand it in to whoever asked", 12, { alignX = Enum.TextXAlignment.Right })
			note.AnchorPoint = Vector2.new(1, 1)
			note.Position = UDim2.new(1, x, 1, -10)
			note.Size = UDim2.fromOffset(96, 30)
		end
		return nil
	end

	local function header(text: string, order: number)
		local label = Ui.text(list, text, 18, { title = true })
		label.Size = UDim2.new(1, 0, 0, 26)
		label.LayoutOrder = order
	end

	local function timerText(d: Ui.Data): string
		local passed = os.clock() - receivedAt
		local day, week = d.nextDay - d.now - passed, d.nextWeek - d.now - passed
		return `Reset: daily {Ui.span(day)} · weekly {Ui.span(week)}`
	end

	refresh = function()
		for name, tab in tabs do
			Theme.openTab(tab, name == filter)
		end
		local hadFocus = GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(list)
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local d = data
		if not d then
			empty.Text = "The journal is still being opened..."
			empty.Visible = true
			ribbon.Text, counts.Text, timers.Text = "", "", ""
			return
		end
		local items: { Item } = mainItems(ctx)
		for i, q in d.daily do
			table.insert(items, questItem(q, "daily", i))
		end
		for i, q in d.weekly do
			table.insert(items, questItem(q, "weekly", i))
		end
		for _, q in d.side do
			if q.state ~= "open" then
				table.insert(items, questItem(q, "side", 0))
			end
		end

		local order = 0
		local board = forcedBoard or d.nearBoard
		if board then
			local active = 0
			for _, q in d.side do
				if q.state == "active" and not HUNT[q.key] then
					active += 1
				end
			end
			header("Notice board", 0)
			local listed = 0
			for _, q in d.side do
				local item = questItem(q, "side", 0)
				local action: { text: string, run: () -> () }? = nil
				if q.state == "open" then
					action = {
						text = if q.key == SWAP then "Swap" else "Take",
						run = function()
							Net.fireServer("Journal.Accept", q.id)
						end,
					}
				elseif item.ready and q.state == "active" then
					action = {
						text = "Hand in",
						run = function()
							Net.fireServer("Journal.HandIn", q.id)
						end,
					}
				end
				if action then
					listed += 1
					order += 1
					local button = addRow(item, order, d.tracked, action)
					if button and q.state == "open" and not HUNT[q.key] and active >= MAX_ACTIVE_SIDE then
						Theme.disable(button)
					end
				end
			end
			if listed == 0 then
				local none = Ui.text(list, "The board is bare for now. Someone will pin a request up soon.", 14)
				none.Size = UDim2.new(1, 0, 0, 36)
				none.LayoutOrder = 1
			end
			order += 1
			header("Your journal", order)
		end

		local shown = 0
		local open, done = 0, 0
		for _, item in items do
			if item.done then
				done += 1
			else
				open += 1
			end
			local match = if filter == "All"
				then not item.done
				elseif filter == "Done" then item.done
				else item.section == string.lower(filter) and not item.done
			if match then
				shown += 1
				order += 1
				addRow(item, order, d.tracked, nil)
			end
		end
		empty.Text = EMPTY[filter] or ""
		empty.Visible = shown == 0 and not board
		if shown == 0 and board then
			local none = Ui.text(list, EMPTY[filter] or "", 14)
			none.Size = UDim2.new(1, 0, 0, 40)
			none.LayoutOrder = order + 1
		end

		local followedTitle = "the main tale"
		for _, item in items do
			if item.key == d.tracked and not item.done and (item.section ~= "main" or item.followable) then
				followedTitle = item.title
				break
			end
		end
		ribbon.Text = `Following: {followedTitle}`
		counts.Text = `{open} open · {done} done`
		timers.Text = timerText(d)
		if hadFocus then
			for _, child in list:GetDescendants() do
				if child:IsA("TextButton") then
					GuiService.SelectedObject = child
					break
				end
			end
		end
	end

	-- Reset timers count down locally between snapshots.
	task.spawn(function()
		while root.Parent do
			task.wait(5)
			if root.Visible and data then
				timers.Text = timerText(data)
			end
		end
	end)

	QuestsTab.openBoard = function()
		forcedBoard = true
		filter = "All"
		refresh()
	end
	QuestsTab.closed = function()
		forcedBoard = false
	end
	refresh()

	return {
		root = root,
		update = function(d: Ui.Data?)
			data = d
			receivedAt = os.clock()
			refresh()
		end,
	}
end

QuestsTab.build = build
QuestsTab.openBoard = function() end
QuestsTab.closed = function() end

return QuestsTab
