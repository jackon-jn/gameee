--!strict
-- Top-centre toasts (below the story tracker; on a phone one at a time in the top-bar strip, the only free spot), plus a slim parchment banner under the minimap
-- (top-right on phones) with the time of day, the weather and the next-weather countdown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local OmenConfig = require(ReplicatedStorage.Shared.OmenConfig)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Theme = require(script.Parent.Parent.Theme)

local Banners = {}

local MAX_TOASTS = 3
local TOAST_SECONDS = 4.5
local TOAST_PLACE = UDim2.new(0.5, 0, 0, 98)
-- A phone: the quest cards, the vitals and the hotbar fill the middle, so toasts sit beside Roblox's own buttons.
local PHONE_PLACE = UDim2.new(0.5, 0, 0, -44)
local PHONE_WIDTH, PHONE_TALL = 300, 50 -- px; it ends above the cards, which start 12 px under the strip
local RIBBON_PLACE = UDim2.fromScale(0.5, 0.37) -- below the chapter ribbon while it shows
local RIBBON_TOP = 62 -- px, on a phone: under the Bag and Settings buttons
local STRIP_GAP = 6 -- px between the Chronicler's strip and the toasts under it
local FADE = 0.35
local QUIET_SECONDS = 1 -- no toasts for the state the player joined into
local CHIP_TALL, CHIP_SLIM = 42, 26 -- px: two lines, or one on a phone
Banners.CHIP_WIDTH = 190

local gui: ScreenGui? = nil
local stack: Frame? = nil
local active: { Frame } = {}
local queue: { () -> () } = {} -- toasts held back until the one on a phone has gone
local chapterGroup: CanvasGroup? = nil
local stripFoot: number? = nil -- screen px: the foot of the Chronicler's strip while it shows
local chipCentre, chipTop = -107, nil :: number? -- set by Minimap, maybe before the banner is built

local function onPhone(): boolean
	return chipTop == nil -- only a phone has no map above the time banner (Minimap)
end

local function toastPlace(): UDim2
	if onPhone() then
		return PHONE_PLACE
	elseif chapterGroup and chapterGroup.Visible then
		return RIBBON_PLACE
	elseif stripFoot and gui then
		return UDim2.new(0.5, 0, 0, math.max(TOAST_PLACE.Y.Offset, stripFoot - gui.AbsolutePosition.Y + STRIP_GAP))
	end
	return TOAST_PLACE
end

local function placeToasts()
	if stack then
		TweenService:Create(stack, TweenInfo.new(FADE), { Position = toastPlace() }):Play()
		local limit = stack:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
		limit.MaxSize = Vector2.new(if onPhone() then PHONE_WIDTH else 460, math.huge)
	end
end

local function ensureGui(): (ScreenGui, Frame)
	if gui and stack and gui.Parent then
		return gui, stack
	end
	local screen = Theme.screen("Banners", 20)
	local list = Instance.new("Frame")
	list.Name = "Toasts"
	list.BackgroundTransparency = 1
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Size = UDim2.fromScale(0.5, 0.5)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = list
	local limit = Instance.new("UISizeConstraint")
	limit.Parent = list
	list.Parent = screen
	gui, stack = screen, list
	list.Position = toastPlace()
	placeToasts()
	return screen, list
end

-- The Chronicler's strip shares the top centre: toasts stand under its foot until this is called with nil.
function Banners.makeRoom(foot: number?)
	stripFoot = foot
	placeToasts()
end

local function dismiss(slot: Frame)
	local index = table.find(active, slot)
	if index then
		table.remove(active, index)
		local nextToast = table.remove(queue, 1)
		if nextToast then
			task.delay(FADE, nextToast)
		end
	end
	local card = slot:FindFirstChildOfClass("CanvasGroup")
	if not card then
		slot:Destroy()
		return
	end
	local out =
		TweenService:Create(card, TweenInfo.new(FADE), { GroupTransparency = 1, Position = UDim2.fromOffset(0, -12) })
	out.Completed:Once(function()
		slot:Destroy()
	end)
	out:Play()
end

local toastCount = 0

-- `big` makes a taller, gold-edged toast for rare events.
function Banners.toast(title: string, body: string?, color: Color3?, big: boolean?)
	local _, list = ensureGui()
	local phone = onPhone()
	if phone and #active > 0 then
		table.insert(queue, function()
			Banners.toast(title, body, color, big)
		end)
		return
	end
	while #active >= MAX_TOASTS do
		dismiss(active[1])
	end
	toastCount += 1
	local height = if phone then PHONE_TALL elseif big then 78 else if body then 54 else 36
	local slot = Instance.new("Frame")
	slot.Name = "Toast"
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.new(1, 0, 0, height)
	slot.LayoutOrder = toastCount
	local card = Instance.new("CanvasGroup")
	card.BackgroundColor3 = Theme.PAPER
	card.BackgroundTransparency = Theme.PAPER_ALPHA
	card:SetAttribute("Paper", true)
	card.BorderSizePixel = 0
	card.Size = UDim2.fromScale(1, 1)
	card.Position = UDim2.fromOffset(0, -14)
	card.GroupTransparency = 1
	Theme.corner(card)
	Theme.stroke(card, if big then Theme.GOLD else Theme.WOOD_DARK, 2, 0)
	local tint = Theme.ink(color or Theme.TEXT)
	if color and tint == color then
		tint = color:Lerp(Theme.INK_TEXT, 0.5) -- an event's bright colour, dark enough to read on paper
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, Theme.PADDING)
	pad.PaddingRight = UDim.new(0, Theme.PADDING)
	pad.Parent = card
	local head = Theme.label(card, title, {
		size = if big then 28 else 20,
		title = true,
		color = tint,
		alignX = Enum.TextXAlignment.Center,
	})
	head.Size = UDim2.fromScale(1, if body then 0.55 else 1)
	head.TextScaled = true -- shrinks to fit, never over its size
	if body then
		local line = Theme.label(
			card,
			body,
			{ size = 14, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center, alignY = Enum.TextYAlignment.Top }
		)
		line.Position = UDim2.fromScale(0, 0.55)
		line.Size = UDim2.fromScale(1, 0.45)
		line.TextScaled = true
	end
	card.Parent = slot
	slot.Parent = list
	table.insert(active, slot)
	TweenService:Create(card, TweenInfo.new(FADE, Enum.EasingStyle.Quad), {
		GroupTransparency = 0,
		Position = UDim2.fromOffset(0, 0),
	}):Play()
	task.delay(TOAST_SECONDS, function()
		if slot.Parent and table.find(active, slot) then
			dismiss(slot)
		end
	end)
end

-- A chapter banner: a parchment ribbon across the upper third (same look as the zone banner), one at a time.
local chapterGui: ScreenGui? = nil
local chapterHead: TextLabel? = nil
local chapterBody: TextLabel? = nil
local chapterTicket = 0

function Banners.chapterShows(): boolean
	return chapterGroup ~= nil and chapterGroup.Visible
end

function Banners.chapter(title: string, subtitle: string)
	if not chapterGui or not chapterGroup or not chapterHead or not chapterBody then
		local screen = Theme.screen("ChapterBanner", 16)
		screen.IgnoreGuiInset = true
		local group = Instance.new("CanvasGroup")
		group.BackgroundColor3 = Color3.fromRGB(226, 211, 176)
		group.BorderSizePixel = 0
		group.AnchorPoint = Vector2.new(0, 0.5)
		group.Position = UDim2.fromScale(0, 0.3)
		group.Size = UDim2.fromScale(1, 0.14)
		group.GroupTransparency = 1
		group.Visible = false
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.08),
			NumberSequenceKeypoint.new(0.75, 0.08),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = group
		local head = Theme.label(
			group,
			"",
			{ size = 40, title = true, color = Color3.fromRGB(58, 42, 28), alignX = Enum.TextXAlignment.Center }
		)
		head.AnchorPoint = Vector2.new(0.5, 0)
		head.Position = UDim2.fromScale(0.5, 0.08)
		head.Size = UDim2.fromScale(0.9, 0.55)
		head.TextScaled = true
		head.TextStrokeTransparency = 1
		local body = Theme.label(
			group,
			"",
			{ size = 20, color = Color3.fromRGB(120, 84, 40), alignX = Enum.TextXAlignment.Center }
		)
		body.AnchorPoint = Vector2.new(0.5, 0)
		body.Position = UDim2.fromScale(0.5, 0.64)
		body.Size = UDim2.fromScale(0.9, 0.28)
		body.TextScaled = true
		body.TextStrokeTransparency = 1
		group.Parent = screen
		chapterGui, chapterGroup, chapterHead, chapterBody = screen, group, head, body
	end
	local group, head, body = chapterGroup :: CanvasGroup, chapterHead :: TextLabel, chapterBody :: TextLabel
	chapterTicket += 1
	local ticket = chapterTicket
	while stripFoot do -- the Chronicler's strip stands in the same place: one after the other
		task.wait(0.25)
	end
	if ticket ~= chapterTicket then
		return
	end
	head.Text = title
	body.Text = subtitle
	if onPhone() then
		local inset = -(chapterGui :: ScreenGui).AbsolutePosition.Y
		group.Position = UDim2.new(0, 0, 0.07, inset + RIBBON_TOP) -- 0.07: half its height
		Players.LocalPlayer:SetAttribute("CardsAside", true) -- the quest cards stand there
	end
	group.Visible = true
	placeToasts()
	TweenService:Create(group, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { GroupTransparency = 0 }):Play()
	task.delay(3.6, function()
		if ticket ~= chapterTicket then
			return
		end
		local out = TweenService:Create(group, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
		out.Completed:Once(function()
			if ticket == chapterTicket then
				group.Visible = false
				Players.LocalPlayer:SetAttribute("CardsAside", nil)
				placeToasts()
			end
		end)
		out:Play()
	end)
end

local function formatCountdown(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 3600 then
		return string.format("%d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
	end
	return string.format("%02d:%02d", seconds // 60, seconds % 60)
end

local function phaseName(clockTime: number, isNight: boolean): string
	if isNight then
		return "Night"
	elseif clockTime < 8 then
		return "Dawn"
	elseif clockTime < 17 then
		return "Day"
	end
	return "Dusk"
end

local function weatherName(id: string): string
	local weather = WorldClock.WEATHER[id]
	return if weather then weather.name else id
end

local function mutationFor(condition: string): Mutations.Mutation?
	for _, mutation in Mutations.LIST do
		if mutation.condition == condition then
			return mutation
		end
	end
	return nil
end

local function currentWeather(): string
	local id = workspace:GetAttribute("Weather")
	return if type(id) == "string" and id ~= "" then id else "Clear"
end

local chip: Frame? = nil
local function fitChip()
	if chip then
		local top = chipTop
		-- centred under the map, but never past the right margin; without a map above it, in the corner on one line
		local centre = if top then math.min(chipCentre, -12 - Banners.CHIP_WIDTH / 2) else -12 - Banners.CHIP_WIDTH / 2
		chip.Position = UDim2.new(1, centre, 0, top or 12)
		chip.Size = UDim2.fromOffset(Banners.CHIP_WIDTH, if top then CHIP_TALL else CHIP_SLIM)
	end
end

-- Puts the time banner under the minimap: its centre from the right screen edge and its top, or nil for the corner.
function Banners.placeTime(centre: number, top: number?)
	chipCentre, chipTop = centre, top
	placeToasts()
	fitChip()
end

local function buildChip(): (TextLabel, TextLabel)
	local screen = Theme.screen("TimeChip", 1) -- its own low HUD screen, so it fades with the HUD while a map is held
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- same screen space as the minimap
	local box = Theme.panel(screen, "Chip")
	box.AnchorPoint = Vector2.new(0.5, 0)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = box
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = box
	local function row(size: number, color: Color3?, order: number): TextLabel
		local label =
			Theme.label(box, "", { size = size, bold = order == 1, color = color, alignX = Enum.TextXAlignment.Center })
		label.Size = UDim2.new(1, 0, 0, size + 5)
		label.LayoutOrder = order
		return label
	end
	chip = box
	fitChip()
	return row(13, nil, 1), row(12, Theme.MUTED, 2)
end

-- Toast for a weather that is active now or has just begun.
local function announceWeather(id: string)
	local info = WorldClock.WEATHER[id]
	local mutation = mutationFor(id)
	local body = if mutation then `Forge now: {math.round(mutation.chance * 100)}% {mutation.id}` else nil
	if info and info.rare then
		Banners.toast(string.upper(info.name), body, Theme.GOLD, true)
	else
		Banners.toast(weatherName(id), body, if mutation then mutation.color else nil)
	end
end

local function announceNight()
	local mutation = mutationFor("Night")
	local body = if mutation then `{string.lower(mutation.id)} forges may carry a mutation` else nil
	Banners.toast("Night falls", body, Theme.PARCHMENT)
end

local started = false

-- Today's omen, the reason to come back each day.
local function announceOmen()
	local id = workspace:GetAttribute("Omen")
	local omen = if type(id) == "string" then OmenConfig.byId(id) else nil
	if omen then
		Banners.toast(omen.title, omen.body, Theme.GOLD, true)
	end
end

function Banners.start()
	if started then
		return
	end
	started = true
	local startedAt = os.clock()
	local function quiet(): boolean
		return os.clock() - startedAt < QUIET_SECONDS
	end

	local timeLabel, nextLabel = buildChip()
	local wasNight: boolean? = nil
	local lastWeather = currentWeather()

	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		local id = currentWeather()
		if id == lastWeather then
			return
		end
		lastWeather = id
		if id == "Clear" or quiet() then
			return
		end
		announceWeather(id)
	end)

	workspace:GetAttributeChangedSignal("NextWeather"):Connect(function()
		local id = workspace:GetAttribute("NextWeather")
		local info = if type(id) == "string" then WorldClock.WEATHER[id] else nil
		if not info or not info.rare or quiet() then
			return
		end
		task.defer(function() -- NextWeatherAt may be written just after NextWeather
			local at = workspace:GetAttribute("NextWeatherAt")
			local left = if type(at) == "number" then formatCountdown(at - workspace:GetServerTimeNow()) else "soon"
			Banners.toast(`A {info.name} is coming`, `in {left}`, Theme.GOLD, true)
		end)
	end)

	-- Once the intro ends, say what the world is like right now (once).
	local player = Players.LocalPlayer
	local function announceNow()
		local cycleStart = workspace:GetAttribute("CycleStart")
		if type(cycleStart) == "number" then
			local _, isNight = WorldClock.phaseAt(workspace:GetServerTimeNow() - cycleStart)
			if isNight then
				announceNight()
			end
		end
		local id = currentWeather()
		if id ~= "Clear" then
			announceWeather(id)
		end
		announceOmen()
	end
	Net.onClient("Referral.Paid", function(side: string, gold: number)
		while not player:GetAttribute("IntroDone") do -- sent at load, under the title screen
			player:GetAttributeChangedSignal("IntroDone"):Wait()
		end
		if side == "Invited" then
			Banners.toast("A friend's welcome", `+{gold} gold for joining by invite`, Theme.GOLD, true)
		else
			Banners.toast("Your invite was answered", `A friend joined: +{gold} gold`, Theme.GOLD, true)
		end
	end)
	workspace:GetAttributeChangedSignal("Omen"):Connect(function()
		if not quiet() then
			announceOmen()
		end
	end)
	if player:GetAttribute("IntroDone") then
		announceNow()
	else
		local waiting: RBXScriptConnection
		waiting = player:GetAttributeChangedSignal("IntroDone"):Connect(function()
			if player:GetAttribute("IntroDone") then
				waiting:Disconnect()
				announceNow()
			end
		end)
	end

	local lastSecond = -1
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		if math.floor(now) == lastSecond then -- chip text changes once a second
			return
		end
		lastSecond = math.floor(now)
		local cycleStart = workspace:GetAttribute("CycleStart")
		if type(cycleStart) == "number" then
			local clockTime, isNight = WorldClock.phaseAt(now - cycleStart)
			local hours = math.floor(clockTime)
			local minutes = math.floor((clockTime - hours) * 60)
			timeLabel.Text = string.format(
				"%s %02d:%02d  ·  %s",
				phaseName(clockTime, isNight),
				hours,
				minutes,
				weatherName(currentWeather())
			)
			if wasNight == false and isNight and not quiet() then -- TimeHints says the dawn line
				announceNight()
			end
			wasNight = isNight
		end
		local nextId = workspace:GetAttribute("NextWeather")
		local nextAt = workspace:GetAttribute("NextWeatherAt")
		local info = if type(nextId) == "string" then WorldClock.WEATHER[nextId] else nil
		if info and type(nextAt) == "number" and nextAt > now then
			nextLabel.Text = `{info.name} in {formatCountdown(nextAt - now)}`
		else
			nextLabel.Text = ""
		end
		nextLabel.Visible = nextLabel.Text ~= "" and chipTop ~= nil -- the one-line banner has no room for it
	end)
end

return Banners
