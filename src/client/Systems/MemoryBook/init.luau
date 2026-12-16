--!strict
-- The Memory Book: a parchment book of everything the player has done, in chapters, opened with T (or the Book
-- button). The server owns the entries; this only shows them, flips pages, and pops a small toast on a new entry.
-- It also keeps the entries for other client systems and adds the chapter, shard and prophecy pages.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Book = require(ReplicatedStorage.Shared.MemoryBook)
local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Net = require(ReplicatedStorage.Shared.Net)
local Icons = require(script.Parent.Parent.Icons)
local Theme = require(script.Parent.Parent.Theme)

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
local TOAST_HOLD = 3.5

local MemoryBook = {}

type Row = { chapter: string, line: string, at: number, plain: boolean? }

local entries: { Book.Entry } = {}
local changed: { () -> () } = {}
local shards = 0
local gotData = false
local pages: { { chapter: string, rows: { Row }, art: number?, faded: boolean? } } = {}
local pageIndex = 1
local isOpen = false
local flipping = false

local gui: ScreenGui? = nil
local leftTitle: TextLabel? = nil
local leftCount: TextLabel? = nil
local leftIcon: ImageLabel? = nil
local leftArt: ImageLabel? = nil
local rightPage: CanvasGroup? = nil
local rowLabels: { TextLabel } = {}
local prevButton: TextButton? = nil
local nextButton: TextButton? = nil
local closeContext: InputContext? = nil
local toastLabel: TextLabel? = nil
local toastTicket = 0
local closeButton: TextButton? = nil

-- Raises the smallest size a Theme label may shrink to, so scaled text stays readable on phones.
local function minText(label: GuiObject, size: number)
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MinTextSize = size
	end
end

-- Buttons sized by Scale never drop under a 44 px touch target.
local function touchSize(button: GuiObject, minWidth: number)
	local bounds = Instance.new("UISizeConstraint")
	bounds.MinSize = Vector2.new(minWidth, 44)
	bounds.Parent = button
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
	prevButton.Visible = pageIndex > 1
	nextButton.Visible = pageIndex < #pages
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

local function pageFrame(parent: Instance, name: string, position: UDim2): CanvasGroup
	local page = Instance.new("CanvasGroup")
	page.Name = name
	page.BackgroundColor3 = PAPER
	page.BorderSizePixel = 0
	page.Position = position
	page.Size = UDim2.fromScale(0.46, 0.76)
	Theme.corner(page, 3)
	local shade = Instance.new("UIGradient") -- paper darkens toward the spine
	shade.Color = ColorSequence.new(PAPER_DARK, PAPER)
	shade.Rotation = if name == "Left" then 0 else 180
	shade.Parent = page
	page.Parent = parent
	return page
end

local function build()
	local screen = Theme.screen("MemoryBook", 20)
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- keep the book off notches and Roblox's own buttons
	screen.Enabled = false
	local dim = Instance.new("Frame")
	dim.Name = "Backdrop"
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = screen

	local cover = Instance.new("Frame") -- dark leather cover with a gold edge
	cover.Name = "Cover"
	cover.AnchorPoint = Vector2.new(0.5, 0.5)
	cover.Position = UDim2.fromScale(0.5, 0.5)
	cover.Size = UDim2.fromScale(0.96, 0.96)
	local coverMax = Instance.new("UISizeConstraint") -- on desktop the book stops growing
	coverMax.MaxSize = Vector2.new(1000, 590)
	coverMax.Parent = cover
	cover.BackgroundColor3 = Color3.fromRGB(46, 30, 22)
	cover.BorderSizePixel = 0
	Theme.corner(cover, 6)
	Theme.stroke(cover, Theme.GOLD, 2, 0.2)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1.7
	ratio.Parent = cover
	cover.Parent = dim

	local left = pageFrame(cover, "Left", UDim2.fromScale(0.03, 0.04))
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
	local title = Theme.label(left, "", { size = 34, title = true, color = INK, alignX = Enum.TextXAlignment.Center })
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

	local right = pageFrame(cover, "Right", UDim2.fromScale(0.51, 0.04))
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

	local prev = Theme.button(cover, "< Back", 18)
	prev.AnchorPoint = Vector2.new(0, 1)
	prev.Position = UDim2.fromScale(0.05, 0.97)
	prev.Size = UDim2.fromScale(0.18, 0.13)
	touchSize(prev, 72)
	prev.Activated:Connect(function()
		flipTo(pageIndex - 1)
	end)
	local nxt = Theme.button(cover, "Next >", 18)
	nxt.AnchorPoint = Vector2.new(1, 1)
	nxt.Position = UDim2.fromScale(0.95, 0.97)
	nxt.Size = UDim2.fromScale(0.18, 0.13)
	touchSize(nxt, 72)
	nxt.Activated:Connect(function()
		flipTo(pageIndex + 1)
	end)
	local close = Theme.button(cover, "Close", 18)
	close.AnchorPoint = Vector2.new(0.5, 1)
	close.Position = UDim2.fromScale(0.5, 0.97)
	close.Size = UDim2.fromScale(0.18, 0.13)
	touchSize(close, 72)
	closeButton = close
	close.Activated:Connect(function()
		MemoryBook.setOpen(false)
	end)

	gui, leftTitle, leftCount, rightPage, prevButton, nextButton = screen, title, count, right, prev, nxt
	leftIcon = icon
	leftArt = plate
end

function MemoryBook.setOpen(open: boolean)
	if open == isOpen then
		return
	end
	if open then
		Theme.claimPanel(function()
			MemoryBook.setOpen(false)
		end)
	end
	isOpen = open
	if open then
		if not gui then
			build()
		end
		(gui :: ScreenGui).Enabled = true
		Net.fireServer("MemoryBook.Open")
		rebuildPages()
		render()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = closeButton
		end
	elseif gui then
		gui.Enabled = false
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil -- else the gamepad keeps driving a hidden screen
		end
	end
	if closeContext then
		closeContext.Enabled = open
	end
end

local function toast(line: string)
	if not toastLabel then
		local screen = Theme.screen("MemoryBookToast", 6)
		screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		local label = Theme.label(
			screen,
			"",
			{ size = 20, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
		)
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.fromScale(0.5, 0.02)
		label.Size = UDim2.fromScale(0.7, 0.1)
		label.TextScaled = true
		minText(label, 12)
		label.TextTransparency = 1
		toastLabel = label
	end
	local label = toastLabel :: TextLabel
	toastTicket += 1
	local ticket = toastTicket
	label.Text = "The Memory Book remembers: " .. line
	label.TextTransparency = 0.05
	task.delay(TOAST_HOLD, function()
		if ticket == toastTicket then
			TweenService:Create(label, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
		end
	end)
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "MemoryBookOpen"
	context.Priority = 1
	local open = Instance.new("InputAction")
	open.Name = "ToggleMemoryBook"
	open.Type = Enum.InputActionType.Bool
	open.Parent = context
	for _, code in { Enum.KeyCode.T, Enum.KeyCode.ButtonY } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = open
	end
	context.Parent = ReplicatedStorage
	open.Pressed:Connect(function()
		MemoryBook.setOpen(not isOpen)
	end)

	local shutContext = Instance.new("InputContext")
	shutContext.Name = "MemoryBookClose"
	shutContext.Priority = 100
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
	shutContext.Parent = ReplicatedStorage
	shut.Pressed:Connect(function()
		MemoryBook.setOpen(false)
	end)
	closeContext = shutContext
end

local function makeButton()
	local screen = Theme.screen("MemoryBookButton", 4)
	local button = Theme.button(screen, "Book", 16)
	button.AnchorPoint = Vector2.new(1, 1)
	button.Activated:Connect(function()
		MemoryBook.setOpen(not isOpen)
	end)
	local function place()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		-- left of the Map button on desktop and on touch
		button.Position = if touch then Theme.touchRowPosition(1) else UDim2.new(1, -112, 1, -16)
		button.Text = if touch then "Book" else "Book (T)"
		button.Size = if touch then UDim2.fromOffset(56, 56) else UDim2.fromOffset(86, 44)
	end
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
end

function MemoryBook.start()
	makeInput()
	makeButton()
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
		table.insert(entries, entry)
		local _, line = Book.page(entry)
		toast(line)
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

return MemoryBook
