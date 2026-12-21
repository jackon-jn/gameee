--!strict
-- The journal's Quests tab: filter chips, one row per quest (main, side, daily, weekly), the notice-board section and a
-- footer with the followed quest, counts and reset timers. The server owns every number; this only asks and shows.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Net = require(ReplicatedStorage.Shared.Net)
local StoryQuest = require(ReplicatedStorage.Shared.StoryQuest)
local Theme = require(script.Parent.Parent.Parent.Theme)
local Ui = require(script.Parent.Ui)

local QuestsTab = {}

local FILTERS = { "All", "Main", "Side", "Daily", "Weekly", "Done" }
local MAX_ACTIVE_SIDE = 3 -- the server's cap (docs/MVP-SPEC.md, Quest journal); it enforces it, this only greys Take out
local EMPTY: { [string]: string } = {
	All = "Nothing is written here yet. Walk the world a while and this page will fill itself.",
	Main = "Every page of the main tale is turned. The next one is still being written.",
	Side = "No requests yet. The notice board by the town gate always has someone asking for help.",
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
	for i, s in StoryQuest.STEPS do
		if i <= step then
			table.insert(items, {
				key = "main",
				title = s.title,
				sub = `Main · {s.hint}`,
				section = "main",
				n = if i < step then 1 else 0,
				goal = 1,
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
	local chips: { [string]: TextButton } = {}
	local refresh: () -> () = function() end

	local chipRow = Ui.chipRow(root)
	for i, name in FILTERS do
		local chip = Ui.chip(chipRow, name, 62, 40, name == filter)
		chip.LayoutOrder = i
		chips[name] = chip
		chip.Activated:Connect(function()
			filter = name
			refresh()
		end)
	end

	local list = Ui.list(root)
	list.Position = UDim2.fromOffset(8, 52)
	list.Size = UDim2.new(1, -16, 1, -52 - 50)

	local empty = Ui.text(root, "", 17, { alignX = Enum.TextXAlignment.Center })
	empty.AnchorPoint = Vector2.new(0.5, 0.5)
	empty.Position = UDim2.new(0.5, 0, 0.5, -10)
	empty.Size = UDim2.new(0.7, 0, 0, 80)

	local footer = Instance.new("Frame")
	footer.BackgroundTransparency = 1
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 8, 1, -4)
	footer.Size = UDim2.new(1, -16, 0, 44)
	footer.Parent = root
	local ribbon = Ui.text(footer, "", 14, { bold = true })
	ribbon.Size = UDim2.new(0.62, 0, 0, 22)
	local counts = Ui.text(footer, "", 14, { alignX = Enum.TextXAlignment.Right })
	counts.AnchorPoint = Vector2.new(1, 0)
	counts.Position = UDim2.fromScale(1, 0)
	counts.Size = UDim2.new(0.36, 0, 0, 22)
	local timers = Ui.text(footer, "", 13)
	timers.Position = UDim2.fromOffset(0, 22)
	timers.Size = UDim2.new(1, 0, 0, 20)

	local function follow(item: Item, followed: boolean)
		Net.fireServer("Journal.Track", if followed or item.section == "main" then "main" else item.key)
	end

	-- One row: title, sub line, bar, reward, then the buttons that fit the quest's state.
	local function addRow(
		item: Item,
		order: number,
		tracked: string,
		action: { text: string, run: () -> () }?
	): TextButton?
		local followed = item.key == tracked and not item.done
		local row = Instance.new("Frame")
		row.BackgroundColor3 = Ui.PAPER_DARK
		row.BackgroundTransparency = if item.done then 0.6 else 0.3
		row.BorderSizePixel = 0
		row.Size = UDim2.new(1, -8, 0, 84)
		row.LayoutOrder = order
		Theme.corner(row, 3)
		if followed then
			Theme.stroke(row, Theme.EMBER, 2, 0)
		end
		row.Parent = list
		local title = Ui.text(row, item.title, 17, { bold = true })
		title.Position = UDim2.fromOffset(10, 4)
		title.Size = UDim2.new(0.58, -10, 0, 24)
		title.TextTruncate = Enum.TextTruncate.AtEnd
		local sub = Ui.text(row, item.sub, 13, { color = Color3.fromRGB(96, 76, 54) })
		sub.Position = UDim2.fromOffset(10, 28)
		sub.Size = UDim2.new(0.58, -10, 0, 18)
		sub.TextTruncate = Enum.TextTruncate.AtEnd
		Ui.bar(row, item.n, item.goal, UDim2.fromOffset(10, 62), 0.58)
		if item.gold > 0 then
			local reward = Ui.text(row, `{item.gold} gold`, 15, { bold = true, alignX = Enum.TextXAlignment.Right })
			reward.AnchorPoint = Vector2.new(1, 0)
			reward.Position = UDim2.new(1, -10, 0, 4)
			reward.Size = UDim2.fromOffset(110, 22)
		end
		local x = -10
		if item.followable and not action then
			local button = Ui.chip(row, if followed then "Following" else "Follow", 92, 44, followed)
			button.AnchorPoint = Vector2.new(1, 1)
			button.Position = UDim2.new(1, x, 1, -6)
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
			local button = Ui.chip(row, act.text, 92, 44, true)
			button.AnchorPoint = Vector2.new(1, 1)
			button.Position = UDim2.new(1, x, 1, -6)
			button.Activated:Connect(act.run)
			return button
		elseif item.ready and item.section == "side" then
			local note = Ui.text(row, "Hand in at the notice board", 12, { alignX = Enum.TextXAlignment.Right })
			note.AnchorPoint = Vector2.new(1, 1)
			note.Position = UDim2.new(1, x, 1, -6)
			note.Size = UDim2.fromOffset(130, 30)
		end
		return nil
	end

	local function header(text: string, order: number)
		local label = Ui.text(list, text, 18, { title = true })
		label.Size = UDim2.new(1, -8, 0, 26)
		label.LayoutOrder = order
	end

	local function timerText(d: Ui.Data): string
		local passed = os.clock() - receivedAt
		return `New dailies in {Ui.span(d.nextDay - d.now - passed)}  ·  New weeklies in {Ui.span(
			d.nextWeek - d.now - passed
		)}`
	end

	refresh = function()
		for name, chip in chips do
			Ui.mark(chip, name == filter)
		end
		local hadFocus = GuiService.SelectedObject ~= nil and GuiService.SelectedObject:IsDescendantOf(list)
		for _, child in list:GetChildren() do
			if not child:IsA("UIListLayout") then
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
				if q.state == "active" then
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
						text = "Take",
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
					if button and q.state == "open" and active >= MAX_ACTIVE_SIDE then
						Theme.disable(button)
					end
				end
			end
			if listed == 0 then
				local none = Ui.text(list, "The board is bare for now. Someone will pin a request up soon.", 14)
				none.Size = UDim2.new(1, -8, 0, 36)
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
			none.Size = UDim2.new(1, -8, 0, 40)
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
