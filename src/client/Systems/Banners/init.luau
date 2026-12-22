--!strict
-- Top-centre toasts (below the story tracker), plus a top-right chip with time of day, weather and the next-weather countdown.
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
local FADE = 0.35
local QUIET_SECONDS = 1 -- no toasts for the state the player joined into
local SHORT_SCREEN = 320 -- screen height under the topbar below which the chip shrinks to one line

local gui: ScreenGui? = nil
local stack: Frame? = nil
local active: { Frame } = {}

local function ensureGui(): (ScreenGui, Frame)
	if gui and stack and gui.Parent then
		return gui, stack
	end
	local screen = Theme.screen("Banners", 20)
	local list = Instance.new("Frame")
	list.Name = "Toasts"
	list.BackgroundTransparency = 1
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Position = UDim2.new(0.5, 0, 0, 98) -- below the tracker and the time chip (16 + 76 px), which narrow screens overlap
	list.Size = UDim2.fromScale(0.5, 0.5)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = list
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(460, math.huge)
	limit.Parent = list
	list.Parent = screen
	gui, stack = screen, list
	return screen, list
end

local function dismiss(slot: Frame)
	local index = table.find(active, slot)
	if index then
		table.remove(active, index)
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
	while #active >= MAX_TOASTS do
		dismiss(active[1])
	end
	toastCount += 1
	local height = if big then 78 else if body then 54 else 36
	local slot = Instance.new("Frame")
	slot.Name = "Toast"
	slot.BackgroundTransparency = 1
	slot.Size = UDim2.new(1, 0, 0, height)
	slot.LayoutOrder = toastCount
	local card = Instance.new("CanvasGroup")
	card.BackgroundColor3 = Theme.INK
	card.BackgroundTransparency = Theme.INK_ALPHA
	card.BorderSizePixel = 0
	card.Size = UDim2.fromScale(1, 1)
	card.Position = UDim2.fromOffset(0, -14)
	card.GroupTransparency = 1
	Theme.corner(card)
	Theme.stroke(card, if big then Theme.GOLD else color or Theme.GOLD, if big then 2 else 1, if big then 0 else 0.5)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, Theme.PADDING)
	pad.PaddingRight = UDim.new(0, Theme.PADDING)
	pad.Parent = card
	local head = Theme.label(card, title, {
		size = if big then 28 else 20,
		title = true,
		color = color or Theme.TEXT,
		alignX = Enum.TextXAlignment.Center,
	})
	head.Size = UDim2.fromScale(1, if body then 0.55 else 1)
	if body then
		local line = Theme.label(
			card,
			body,
			{ size = 14, color = Theme.MUTED, alignX = Enum.TextXAlignment.Center, alignY = Enum.TextYAlignment.Top }
		)
		line.Position = UDim2.fromScale(0, 0.55)
		line.Size = UDim2.fromScale(1, 0.45)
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
local chapterGroup: CanvasGroup? = nil
local chapterHead: TextLabel? = nil
local chapterBody: TextLabel? = nil
local chapterTicket = 0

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
	head.Text = title
	body.Text = subtitle
	group.Visible = true
	TweenService:Create(group, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { GroupTransparency = 0 }):Play()
	task.delay(3.6, function()
		if ticket ~= chapterTicket then
			return
		end
		local out = TweenService:Create(group, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { GroupTransparency = 1 })
		out.Completed:Once(function()
			if ticket == chapterTicket then
				group.Visible = false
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

local function buildChip(): (TextLabel, TextLabel, TextLabel)
	local screen = Theme.screen("TimeChip", 1) -- its own low HUD screen, so it fades with the HUD while a map is held
	local chip = Theme.panel(screen, "Chip")
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.Position = UDim2.new(1, -8, 0, 16) -- clear of the StoryQuest tracker's bottom on narrow screens
	chip.Size = UDim2.fromOffset(240, 76)
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = chip
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = chip
	local function row(text: string, size: number, color: Color3, order: number): TextLabel
		local label = Theme.label(chip, text, { size = size, color = color, alignX = Enum.TextXAlignment.Right })
		label.Size = UDim2.new(1, 0, 0, size + 4)
		label.LayoutOrder = order
		return label
	end
	local timeRow, weatherRow, nextRow =
		row("", 16, Theme.PARCHMENT, 1), row("", 16, Theme.TEXT, 2), row("", 16, Theme.GOLD, 3)
	-- shortcut: short phones get one line (time and weather, no forecast): the CombatHud touch cluster reaches 227 px up
	-- from the bottom there; give the forecast a slot when the HUD gets a drawer
	local function fit()
		local short = screen.AbsoluteSize.Y < SHORT_SCREEN
		chip.Size = UDim2.fromOffset(240, if short then 28 else 76)
		weatherRow.Visible = not short
		nextRow.Visible = not short
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return timeRow, weatherRow, nextRow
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

	local timeLabel, weatherLabel, nextLabel = buildChip()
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
			timeLabel.Text = string.format("%s  %02d:%02d", phaseName(clockTime, isNight), hours, minutes)
				.. if weatherLabel.Visible then "" else "  ·  " .. weatherName(currentWeather())
			if wasNight ~= nil and wasNight ~= isNight and not quiet() then
				if isNight then
					announceNight()
				else
					Banners.toast("Day breaks", nil, Theme.PARCHMENT)
				end
			end
			wasNight = isNight
		end
		weatherLabel.Text = weatherName(currentWeather())
		local nextId = workspace:GetAttribute("NextWeather")
		local nextAt = workspace:GetAttribute("NextWeatherAt")
		local info = if type(nextId) == "string" then WorldClock.WEATHER[nextId] else nil
		if info and type(nextAt) == "number" and nextAt > now then
			nextLabel.Text = `{info.name} in {formatCountdown(nextAt - now)}`
		else
			nextLabel.Text = ""
		end
		nextLabel.Visible = nextLabel.Text ~= "" and weatherLabel.Visible -- the one-line chip hides both
	end)
end

return Banners
