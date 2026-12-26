--!strict
-- The Memory Book: a parchment book of everything the player has done, in chapters, opened with T (or the Book
-- button). The server owns the entries; this only shows them, flips pages, and pops a small toast on a new entry.
-- It also keeps the entries for other client systems and adds the chapter, shard and prophecy pages.
-- It is also the quest journal: six bookmark ribbons along the top edge (Quests, Story, Collections, Stats, Ranks, Runes);
-- all but Story live in their own modules, fed by the server's Journal.Data snapshot (Ranks and Runes: by published
-- attributes; Runes is the SkillTree system's page).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Book = require(ReplicatedStorage.Shared.MemoryBook)
local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Net = require(ReplicatedStorage.Shared.Net)
local SkillRules = require(ReplicatedStorage.Shared.SkillTree)
local Banners = require(script.Parent.Banners)
local Icons = require(script.Parent.Parent.Icons)
local HeldPaper = require(script.Parent.Parent.HeldPaper)
local MenuKeys = require(script.Parent.Parent.MenuKeys)
local SkillTree = require(script.Parent.SkillTree)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local CollectionsTab = require(script.CollectionsTab)
local QuestsTab = require(script.QuestsTab)
local RanksTab = require(script.RanksTab)
local StatsTab = require(script.StatsTab)
local Ui = require(script.Ui)

local PER_PAGE = 5
-- Watercolor plates for Chapters.LIST, in order: art/renders/chapter_N.png (tools/book/paint_chapters.py).
local CHAPTER_ART = {
	"rbxassetid://108353777487901",
	"rbxassetid://92694466270380",
	"rbxassetid://87853619177681",
	"rbxassetid://126373075984455",
	"rbxassetid://126537894215649",
	"rbxassetid://98277791541493",
}
local INK = Color3.fromRGB(58, 42, 28)
local PAPER = Color3.fromRGB(226, 211, 176)
local PAPER_DARK = Color3.fromRGB(205, 186, 146)
local FLIP = 0.18
local TABS = { "Quests", "Story", "Collections", "Stats", "Ranks", "Runes" }
local PHONE_SHORT_SIDE = 500 -- a touch screen whose shorter side is this or less counts as small
local LOW_SCREEN = 560 -- px: so does any lower screen; on a small one the book opens as wide as it can
local TAB_ROW = 56 -- px of the cover the ribbon tabs hang in
local PAGE_BUTTONS = 60 -- px of the cover under the Story pages, for Back and Next
local COVER = Color3.fromRGB(46, 30, 22) -- the leather
local RIBBON_CLOSED = Color3.fromRGB(88, 38, 34)
local COVER_MAX = Vector2.new(1000, 590) -- canvas px: on a big screen the book's layout stops growing (it shows larger)

local MemoryBook = {}

type Row = { chapter: string, line: string, at: number, plain: boolean? }

local entries: { Book.Entry } = {}
local changed: { () -> () } = {}
local shards = 0
local gotData = false
local pages: { { chapter: string, rows: { Row }, art: number?, faded: boolean? } } = {}
local pageIndex = 1
local isOpen = false
local touchWasOn = true -- Roblox's touch controls before the book opened
local flipping = false

local paper: HeldPaper.Paper? = nil
local gui: SurfaceGui? = nil
local leftTitle: TextLabel? = nil
local leftCount: TextLabel? = nil
local leftIcon: ImageLabel? = nil
local leftArt: ImageLabel? = nil
local rightPage: CanvasGroup? = nil
local rowLabels: { TextLabel } = {}
local prevButton: TextButton? = nil
local nextButton: TextButton? = nil
local closeContext: InputContext? = nil
local closeButton: GuiButton? = nil
local leftPage: CanvasGroup? = nil
local content: Frame? = nil
local tabButtons: { [string]: TextButton } = {}
local tabModules: { [string]: Ui.Tab } = {}
local currentTab = "Quests" -- the last tab used; the book opens on it
local journal: Ui.Data? = nil

-- Raises the smallest size a Theme label may shrink to, so scaled text stays readable on phones.
local function minText(label: GuiObject, size: number)
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MinTextSize = size
	end
end

local function isPhone(): boolean
	local viewport = workspace.CurrentCamera.ViewportSize
	return viewport.Y < LOW_SCREEN
		or UserInputService.PreferredInput == Enum.PreferredInput.Touch
			and math.min(viewport.X, viewport.Y) <= PHONE_SHORT_SIDE
end

-- Entries the server sent, for other client systems.
function MemoryBook.entries(): { Book.Entry }
	return entries
end

-- Runs fn whenever the entries change (a full list or one new entry).
function MemoryBook.onChanged(fn: () -> ())
	table.insert(changed, fn)
end

local function rebuildPages()
	pages = {}
	for _, chapter in Book.CHAPTERS do
		local rows: { Row } = {}
		for _, entry in Book.inChapter(entries, chapter) do
			local _, line = Book.page(entry)
			table.insert(rows, { chapter = chapter, line = line, at = entry.at })
		end
		for first = 1, #rows, PER_PAGE do
			table.insert(
				pages,
				{ chapter = chapter, rows = table.move(rows, first, math.min(first + PER_PAGE - 1, #rows), 1, {}) }
			)
		end
	end
	-- chapter progress, the shard count and the prophecy (or its sealed line) close the book
	local counts = Chapters.tally(entries :: any)
	local rows: { Row } = {}
	for i, chapter in Chapters.LIST do
		local mark = if counts[i] >= chapter.need then "Done" else "    "
		table.insert(rows, {
			chapter = "The Chronicle",
			line = `{mark}  {i}. {chapter.title}: {chapter.goal} ({counts[i]}/{chapter.need})`,
			at = 0,
			plain = true,
		})
	end
	table.insert(rows, { chapter = "The Chronicle", line = `Memory Shards: {shards}`, at = 0, plain = true })
	table.insert(rows, {
		chapter = "The Chronicle",
		line = if Chapters.current(counts) > #Chapters.LIST
			then Chapters.PROPHECY
			else "The next page is not yet written.",
		at = 0,
		plain = true,
	})
	-- the Chronicle shows the plate of the newest finished chapter; a faded first plate until one is done
	local newest = 0
	for i, chapter in Chapters.LIST do
		if counts[i] >= chapter.need then
			newest = i
		end
	end
	for first = 1, #rows, PER_PAGE do
		table.insert(pages, {
			chapter = "The Chronicle",
			rows = table.move(rows, first, math.min(first + PER_PAGE - 1, #rows), 1, {}),
			art = math.max(newest, 1),
			faded = newest == 0,
		})
	end
	pageIndex = math.clamp(pageIndex, 1, math.max(#pages, 1))
end

local function render()
	if not leftTitle or not leftCount or not prevButton or not nextButton then
		return
	end
	local page = pages[pageIndex]
	leftTitle.Text = if page then page.chapter else "The Memory Book"
	local art = if page then page.art else nil
	if leftIcon then
		leftIcon.Image = if page then Icons.CHAPTER[page.chapter] or Icons.BOOK else Icons.BOOK
		leftIcon.Visible = art == nil
	end
	if leftArt then
		leftArt.Visible = art ~= nil
		if art and page then
			leftArt.Image = CHAPTER_ART[art] or ""
			leftArt.ImageTransparency = if page.faded then 0.65 else 0
		end
	end
	-- the plate takes the icon's place and pushes the title down
	leftTitle.Position = UDim2.fromScale(0.5, if art then 0.43 else 0.3)
	leftTitle.Size = UDim2.fromScale(0.86, if art then 0.1 else 0.22)
	leftCount.Text = if page
		then `Page {pageIndex} of {#pages}`
		else "Nothing is written here yet.\nGo and make a memory."
	for i, label in rowLabels do
		local row = if page then page.rows[i] else nil
		label.Visible = row ~= nil
		if row then
			label.Text = if row.plain then row.line else `{os.date("%d %b", row.at)}  -  {row.line}`
		end
	end
	prevButton.Visible = currentTab == "Story" and pageIndex > 1
	nextButton.Visible = currentTab == "Story" and pageIndex < #pages
end

local function flipTo(target: number)
	if flipping or target < 1 or target > #pages then
		return
	end
	flipping = true
	local group = rightPage :: CanvasGroup
	local out = TweenService:Create(group, TweenInfo.new(FLIP, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
	out:Play()
	out.Completed:Wait()
	pageIndex = target
	render()
	TweenService:Create(group, TweenInfo.new(FLIP, Enum.EasingStyle.Sine), { GroupTransparency = 0 }):Play()
	task.wait(FLIP)
	flipping = false
end

-- A bookmark ribbon hanging from the cover's top edge: gold threads along its sides and a swallow-tail end.
local function ribbonTab(parent: Frame, name: string, order: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = `Tab{name}`
	button.AutoButtonColor = true
	button.BorderSizePixel = 0
	button.LayoutOrder = order
	button.Selectable = true
	button.Text = ""
	local bounds = Instance.new("UISizeConstraint")
	bounds.MaxSize = Vector2.new(140, math.huge)
	bounds.Parent = button
	for side = 0, 1 do
		local thread = Instance.new("Frame")
		thread.AnchorPoint = Vector2.new(side, 0)
		thread.BackgroundColor3 = Theme.GOLD
		thread.BackgroundTransparency = 0.4
		thread.BorderSizePixel = 0
		thread.Position = UDim2.new(side, if side == 0 then 4 else -4, 0, 0)
		thread.Size = UDim2.new(0, 1, 1, 0)
		thread.Parent = button
	end
	local notch = Instance.new("Frame")
	notch.AnchorPoint = Vector2.new(0.5, 0.5)
	notch.BackgroundColor3 = COVER
	notch.BorderSizePixel = 0
	notch.Position = UDim2.fromScale(0.5, 1)
	notch.Rotation = 45
	notch.Size = UDim2.fromOffset(16, 16)
	notch.Parent = button
	local label = Theme.label(
		button,
		name,
		{ size = 16, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	label.Size = UDim2.new(1, 0, 0, 34)
	label.TextWrapped = false
	label.TextScaled = true -- "Collections" has to shrink a little on a phone
	Theme.hover(button)
	button.Parent = parent
	return button
end

local function pageFrame(parent: Instance, name: string, x: number): CanvasGroup
	local page = Instance.new("CanvasGroup")
	page.Name = name
	page.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient carries the paper's colour
	page.BorderSizePixel = 0
	page.Position = UDim2.new(x, 0, 0, TAB_ROW)
	page.Size = UDim2.new(0.46, 0, 1, -TAB_ROW - PAGE_BUTTONS)
	Theme.corner(page, 3)
	local shade = Instance.new("UIGradient") -- paper darkens toward the spine
	shade.Color = ColorSequence.new(PAPER_DARK, PAPER)
	shade.Rotation = if name == "Left" then 0 else 180
	shade.Parent = page
	page.Parent = parent
	return page
end

-- The sheet's shape, the ribbons and the Story buttons follow the screen and the open tab.
local function layout()
	if paper then
		local small = isPhone()
		paper.setShape(if small then nil else 1.7, if small then nil else COVER_MAX)
	end
	for _, name in TABS do
		local on = name == currentTab
		tabButtons[name].BackgroundColor3 = if on then Ui.RIBBON else RIBBON_CLOSED
		tabButtons[name].Size = UDim2.new(1 / #TABS, -6, 0, if on then 52 else Ui.hit()) -- the open one hangs lower
	end
	if prevButton and nextButton then
		prevButton.Visible = currentTab == "Story" and pageIndex > 1
		nextButton.Visible = currentTab == "Story" and pageIndex < #pages
	end
end

local function showTab(name: string)
	currentTab = name
	if leftPage and rightPage and content then
		leftPage.Visible = name == "Story"
		rightPage.Visible = name == "Story"
		content.Visible = name ~= "Story"
	end
	for tabName, module in tabModules do
		module.root.Visible = tabName == name
		if tabName == name then
			module.update(journal) -- chapter counts may have moved since the last snapshot
		end
	end
	layout()
end

local function build()
	local held = HeldPaper.new("MemoryBook", function()
		MemoryBook.setOpen(false)
	end)
	paper = held
	local screen = held.surface

	local cover = Instance.new("Frame") -- dark leather cover with a gold edge, held in one hand
	cover.Name = "Cover"
	cover.AnchorPoint = Vector2.new(0.5, 0.5)
	cover.Position = UDim2.fromScale(0.5, 0.5)
	cover.Size = UDim2.new(1, -6, 1, -6) -- room for the edge inside the sheet
	cover.BackgroundColor3 = COVER
	cover.BorderSizePixel = 0
	Theme.corner(cover, 6)
	Theme.stroke(cover, Theme.EDGE, 2, 0.2)
	cover.Parent = screen

	local left = pageFrame(cover, "Left", 0.03)
	leftPage = left
	local icon = Icons.image(left, Icons.BOOK, INK)
	icon.Position = UDim2.fromScale(0.5, 0.17)
	icon.Size = UDim2.fromScale(0.24, 0.24)
	icon.ImageTransparency = 0.15
	local plate = Instance.new("ImageLabel")
	plate.Name = "ChapterArt"
	plate.BackgroundTransparency = 1
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.fromScale(0.5, 0.03)
	plate.Size = UDim2.fromScale(0.62, 0.4)
	plate.ScaleType = Enum.ScaleType.Fit
	plate.Visible = false
	local plateRatio = Instance.new("UIAspectRatioConstraint")
	plateRatio.AspectRatio = 1.6 -- the plates are 640x400
	plateRatio.Parent = plate
	plate.Parent = left
	local title = Theme.label(left, "", { size = 26, title = true, color = INK, alignX = Enum.TextXAlignment.Center })
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, 0.3)
	title.Size = UDim2.fromScale(0.86, 0.22)
	title.TextScaled = true
	title.TextStrokeTransparency = 1
	minText(title, 14)
	local rule = Instance.new("Frame")
	rule.BackgroundColor3 = Theme.GOLD
	rule.BorderSizePixel = 0
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.fromScale(0.5, 0.54)
	rule.Size = UDim2.fromScale(0.5, 0.004)
	rule.Parent = left
	local count = Theme.label(left, "", { size = 18, color = INK, alignX = Enum.TextXAlignment.Center })
	count.AnchorPoint = Vector2.new(0.5, 0)
	count.Position = UDim2.fromScale(0.5, 0.58)
	count.Size = UDim2.fromScale(0.8, 0.14)
	count.TextScaled = true
	count.TextStrokeTransparency = 1
	minText(count, 12)

	local right = pageFrame(cover, "Right", 0.51)
	for i = 1, PER_PAGE do
		local row = Theme.label(right, "", { size = 19, color = INK })
		row.Position = UDim2.fromScale(0.07, 0.03 + (i - 1) * 0.19)
		row.Size = UDim2.fromScale(0.86, 0.17)
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextStrokeTransparency = 1
		minText(row, 12)
		row.Visible = false
		table.insert(rowLabels, row)
	end

	-- the other tabs share one paper frame over both pages
	local body = Instance.new("Frame")
	body.Name = "Journal"
	body.BackgroundColor3 = Color3.new(1, 1, 1) -- the gradient carries the paper's colour
	body.BorderSizePixel = 0
	body.Position = UDim2.new(0.03, 0, 0, TAB_ROW)
	body.Size = UDim2.new(0.94, 0, 1, -TAB_ROW - 10)
	body:SetAttribute("Paper", true)
	body.Visible = false
	Theme.corner(body, 3)
	local shade = Instance.new("UIGradient")
	local edge = PAPER:Lerp(PAPER_DARK, 0.4)
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, edge),
		ColorSequenceKeypoint.new(0.5, PAPER),
		ColorSequenceKeypoint.new(1, edge),
	})
	shade.Parent = body
	body.Parent = cover
	content = body
	local ctx: Ui.Ctx = {
		phone = isPhone,
		open = function()
			return isOpen
		end,
		chapters = function()
			local counts = Chapters.tally(entries :: any)
			return Chapters.current(counts), counts
		end,
	}
	tabModules.Quests = QuestsTab.build(body, ctx)
	tabModules.Collections = CollectionsTab.build(body, ctx)
	tabModules.Stats = StatsTab.build(body, ctx)
	tabModules.Ranks = RanksTab.build(body, ctx)
	local runes = SkillTree.build(body, ctx, MemoryBook.entries :: any)
	tabModules.Runes = runes
	MemoryBook.onChanged(function()
		runes.update(nil) -- a new entry can be a new point
	end)
	local tabRow = Instance.new("Frame")
	tabRow.Name = "Ribbons"
	tabRow.BackgroundTransparency = 1
	tabRow.Position = UDim2.fromScale(0.03, 0)
	tabRow.Size = UDim2.new(0.97, -56, 0, 52) -- the seal has the corner
	tabRow.ZIndex = 0 -- under the pages, so an open ribbon's notch never covers them
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabRow
	tabRow.Parent = cover
	for i, name in TABS do
		tabButtons[name] = ribbonTab(tabRow, name, i)
		tabButtons[name].Activated:Connect(function()
			Sounds.play("PageTurn", nil, 0.5)
			showTab(name)
			if name == "Story" then
				render()
			end
		end)
	end

	local prev = Theme.button(cover, "< Back", 18)
	prev.AnchorPoint = Vector2.new(0, 1)
	prev.Position = UDim2.new(0.05, 0, 1, -8)
	prev.Size = UDim2.new(0.18, 0, 0, Ui.hit())
	prev.Activated:Connect(function()
		flipTo(pageIndex - 1)
	end)
	local nxt = Theme.button(cover, "Next >", 18)
	nxt.AnchorPoint = Vector2.new(1, 1)
	nxt.Position = UDim2.new(0.95, 0, 1, -8)
	nxt.Size = UDim2.new(0.18, 0, 0, Ui.hit())
	nxt.Activated:Connect(function()
		flipTo(pageIndex + 1)
	end)
	local close = Theme.sealButton(cover, Ui.hit())
	closeButton = close
	close.Activated:Connect(function()
		MemoryBook.setOpen(false)
	end)

	gui, leftTitle, leftCount, rightPage, prevButton, nextButton = screen, title, count, right, prev, nxt
	leftIcon = icon
	leftArt = plate
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
end

function MemoryBook.setOpen(open: boolean)
	if open == isOpen or (open and Players.LocalPlayer:GetAttribute("Cinematic")) then -- no menu opens in a camera shot
		return
	end
	if open then
		Theme.claimPanel(function()
			MemoryBook.setOpen(false)
		end)
	end
	isOpen = open
	if closeContext then
		closeContext.Enabled = open -- before the rest: an error below must not leave it taking the world's keys
	end
	if open then
		if not gui then
			build()
		end
		(paper :: HeldPaper.Paper).setOpen(true)
		touchWasOn = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false -- the thumbstick and jump button draw over the pages' bottom corners
		Net.fireServer("MemoryBook.Open")
		task.spawn(Net.fireServer, "Journal.Open")
		rebuildPages()
		showTab(currentTab)
		render()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = closeButton
		end
	elseif gui then
		GuiService.TouchControlsEnabled = touchWasOn
		QuestsTab.closed()
		SkillTree.closed()
		if paper then
			paper.setOpen(false)
		end
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil -- else the gamepad keeps driving a hidden screen
		end
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "MemoryBookOpen"
	context.Priority = 1
	local open = Instance.new("InputAction")
	open.Name = "ToggleMemoryBook"
	open.Type = Enum.InputActionType.Bool
	open.Parent = context
	for _, code in { Enum.KeyCode.J, Enum.KeyCode.DPadLeft } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = open
	end
	context.Parent = ReplicatedStorage
	open.Pressed:Connect(function()
		-- Not over the title screen or the cinematic, nor while writing a map note.
		if Players.LocalPlayer:GetAttribute("IntroDone") and UserInputService:GetFocusedTextBox() == nil then
			MemoryBook.setOpen(not isOpen)
		end
	end)

	local shutContext = Instance.new("InputContext")
	shutContext.Name = "MemoryBookClose"
	shutContext.Priority = MenuKeys.PRIORITY -- lower, B dashes as well and the D-pad reaches the minimap
	shutContext.Sink = true
	shutContext.Enabled = false
	local shut = Instance.new("InputAction")
	shut.Name = "CloseMemoryBook"
	shut.Type = Enum.InputActionType.Bool
	shut.Parent = shutContext
	for _, code in { Enum.KeyCode.Escape, Enum.KeyCode.ButtonB } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = shut
	end
	MenuKeys.dpad(shutContext, function()
		GuiService.SelectedObject = closeButton
	end)
	shutContext.Parent = ReplicatedStorage
	shut.Pressed:Connect(function()
		MemoryBook.setOpen(false)
	end)
	closeContext = shutContext
end

function MemoryBook.start()
	makeInput()
	Net.onClient("MemoryBook.Data", function(rows: any)
		if type(rows) ~= "table" then
			return
		end
		entries = {}
		for _, row in rows do
			if type(row) == "table" and type(row[1]) == "string" and type(row[2]) == "number" then
				table.insert(
					entries,
					{ id = row[1], at = row[2], note = if type(row[3]) == "string" then row[3] else "" }
				)
			end
		end
		gotData = true
		rebuildPages()
		if isOpen then
			render()
		end
		for _, fn in changed do
			fn()
		end
	end)
	Net.onClient("MemoryBook.Added", function(id: any, at: any, note: any)
		if type(id) ~= "string" or type(at) ~= "number" then
			return
		end
		local entry = { id = id, at = at, note = if type(note) == "string" then note else "" }
		local points = SkillRules.earned(entries :: any)
		table.insert(entries, entry)
		if gotData and SkillRules.earned(entries :: any) > points then
			Banners.toast("You can take a new rune", "Memory Book, the Runes page")
		end
		local _, line = Book.page(entry)
		Banners.toast("The Memory Book remembers", line) -- the shared top-centre list, clear of the tracker
		rebuildPages()
		if isOpen then
			render()
		end
		for _, fn in changed do
			fn()
		end
	end)
	Net.onClient("Exploration.Shards", function(count: any)
		if type(count) == "number" then
			shards = count
			rebuildPages()
			if isOpen then
				render()
			end
		end
	end)
	-- the journal's remotes may not exist yet while the server starts, so each listener waits in its own thread
	task.spawn(function()
		Net.onClient("Journal.Data", function(raw: any)
			journal = Ui.parse(raw)
			for _, module in tabModules do
				module.update(journal)
			end
		end)
	end)
	task.spawn(function()
		Net.onClient("Journal.Board", function()
			local player = Players.LocalPlayer
			if not player:GetAttribute("IntroDone") or player:GetAttribute("Cinematic") then
				return
			end
			currentTab = "Quests"
			MemoryBook.setOpen(true)
			showTab("Quests")
			QuestsTab.openBoard()
		end)
	end)
	task.spawn(function()
		Net.onClient("Journal.Done", function(title: any)
			if type(title) == "string" then
				Banners.toast("Quest complete", title)
			end
		end)
	end)
	-- ask once so other systems know the entries before the first open; the server may still be loading the save
	task.spawn(function()
		for _ = 1, 10 do
			Net.fireServer("MemoryBook.Open")
			task.wait(3)
			if gotData then
				return
			end
		end
	end)
end

function MemoryBook.toggle()
	MemoryBook.setOpen(not isOpen)
end

return MemoryBook
