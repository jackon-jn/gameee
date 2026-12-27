--!strict
-- Top-centre toasts (below the story tracker; on a phone one at a time in the top-bar strip, the only free spot), plus a slim badge on the minimap's lower rim
-- (top-right on phones) with the time of day and the weather, and the next weather's countdown under it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local CardsAside = require(ReplicatedStorage.Shared.CardsAside)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Kingdoms = require(ReplicatedStorage.Shared.Kingdoms)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local OmenConfig = require(ReplicatedStorage.Shared.OmenConfig)
local ToastRule = require(ReplicatedStorage.Shared.ToastRule)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Icons = require(script.Parent.Parent.Icons)
local Steady = require(script.Parent.Parent.Steady)
local Theme = require(script.Parent.Parent.Theme)

local Banners = {}

local TOAST_TOP = 98 -- px
-- A phone: the quest cards, the vitals and the hotbar fill the middle, so toasts sit beside Roblox's own buttons.
local PHONE_PLACE = UDim2.new(0.5, 0, 0, -44)
local WIDTH, BESIDE = 460, 280 -- px: a toast at most, and what the quest cards take of each side of the screen
local PHONE_WIDTH, PHONE_TALL = 300, 50 -- px; it ends above the cards, which start 12 px under the strip
local UNDER_CARD = 0.37 -- of the screen: the toasts' top while a chapter or place card shows
local CARD_Y, CARD_TALL = 0.24, 0.14 -- of the screen: its middle, and its height
local STRIP_GAP = 6 -- px between the Chronicler's strip or the dialogue box and the toasts under it
local FADE = Theme.MOTION.fade
local ICON = 26 -- px: the picture of goods gained
local QUIET_SECONDS = 1 -- no toasts for the state the player joined into
-- On a phone: the centre x and width a card may take at this screen width (Minimap.lineSpan, set by ZoneDiscovery).
Banners.lane = nil :: ((screenWidth: number) -> (number?, number))?
Banners.CHIP_TALL = 26
Banners.CHIP_WIDTH = 190 -- on a phone; on the map's rim the badge is as wide as its text
Banners.CHIP_UNDER = 32 -- px the badge's lower half and the next-weather line take under the map's rim

local gui: ScreenGui? = nil
local stack: Frame? = nil
local active: { Frame } = {}
type Up = { entry: ToastRule.Entry, head: TextLabel, born: number, till: number }
local up: { [Frame]: Up } = {} -- what each active toast says, and until when
local queue: { ToastRule.Entry } = {} -- toasts that wait (ToastRule)
type Card = { screen: ScreenGui, group: CanvasGroup, name: TextLabel, rule: Frame, sub: TextLabel }
local placeCard: Card? = nil
local feet: { [string]: number } = {} -- screen px: the feet of the Chronicler's strip and the dialogue box while they show
local chipCentre, chipTop = -107, nil :: number? -- set by Minimap, maybe before the badge is built

local function onPhone(): boolean
	return chipTop == nil -- only a phone has no map under the time badge (Minimap)
end

local function toastPlace(): UDim2
	if onPhone() then
		return PHONE_PLACE
	end
	local top = TOAST_TOP
	if gui then
		if placeCard and placeCard.group.Visible then
			top = UNDER_CARD * gui.AbsoluteSize.Y
		end
		for _, foot in feet do
			top = math.max(top, foot - gui.AbsolutePosition.Y + STRIP_GAP)
		end
	end
	return UDim2.new(0.5, 0, 0, top)
end

-- How many toasts fit between their place and the tool bar.
local function fits(): number
	local tall = if gui then gui.AbsoluteSize.Y else math.huge
	return ToastRule.fit(tall - toastPlace().Y.Offset - CombatUIConfig.lineTop(false))
end

local function dismiss(slot: Frame)
	local index = table.find(active, slot)
	if index then
		table.remove(active, index)
	end
	up[slot] = nil
	local card = slot:FindFirstChildOfClass("CanvasGroup")
	if not card then
		slot:Destroy()
		return
	end
	local edge = card:FindFirstChildOfClass("UIStroke")
	if edge then
		TweenService:Create(edge, FADE, { Transparency = 1 }):Play()
	end
	local out = TweenService:Create(card, FADE, { GroupTransparency = 1, Position = UDim2.fromOffset(0, -12) })
	out.Completed:Once(function()
		slot:Destroy()
	end)
	out:Play()
end

local function placeToasts()
	if stack then
		while #active > fits() do -- pushed down, the last ones would stand over the tool bar
			dismiss(active[1])
		end
		TweenService:Create(stack, FADE, { Position = toastPlace() }):Play()
		local limit = stack:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint
		local view = workspace.CurrentCamera.ViewportSize.X
		local map = -2 * chipCentre - 4 -- the map's left edge and a gap, from the right screen edge
		local width = if onPhone() then PHONE_WIDTH else CombatUIConfig.lineWidth(view, BESIDE, map, WIDTH)
		limit.MaxSize = Vector2.new(width, math.huge)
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
	layout.Padding = UDim.new(0, Theme.SPACE.s)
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

-- The Chronicler's strip and the dialogue box (`who`) share the top centre: toasts stand under their feet until this is
-- called with nil.
function Banners.makeRoom(foot: number?, who: "strip" | "dialogue")
	if feet[who] ~= foot then
		feet[who] = foot :: any
		placeToasts()
	end
end

local toastCount = 0
local releasing = false -- one loop empties the queue
local narrated = false -- the narrator's first line has gone up and come down
local show: (entry: ToastRule.Entry) -> ()

local function held(): boolean
	return ToastRule.held(Players.LocalPlayer, narrated)
end

-- Shows what waits in `queue`, oldest first and one at a time: on every screen what ToastRule held back, on a phone every
-- toast.
local function releaseNext()
	if held() then
		return
	end
	local _, list = ensureGui()
	local count = if list:FindFirstChild("Toast") then math.max(#active, 1) else 0 -- one that fades out counts
	if ToastRule.nextMay(count) then
		local entry = ToastRule.take(queue, os.clock())
		if entry then
			task.spawn(show, entry)
		end
	end
end
local function release()
	releasing = true
	while #queue > 0 do
		Steady.step("Banners.release", releaseNext)
		task.wait(0.1)
	end
	releasing = false
end

local function raise(new: ToastRule.Entry, over: string?)
	local entry = ToastRule.add(queue, new, over)
	if ToastRule.atOnce(held(), onPhone() or fits() == 1, #active, #queue - 1, new.lasts) then
		table.remove(queue, table.find(queue, entry))
		show(entry)
	elseif not releasing then
		task.spawn(release)
	end
end

-- `big` makes a taller, gold-edged toast for rare events. `lasts` is for news of the world: seconds it may wait before it
-- is too old to show (10 with a time left in it, the omen 120, else 30). `over`: the title of a waiting toast that this one makes
-- untrue; that one goes and this one waits first.
function Banners.toast(title: string, body: string?, color: Color3?, big: boolean?, lasts: number?, over: string?)
	raise({ title = title, body = body, color = color, big = big, lasts = lasts, at = os.clock() }, over)
end

-- Goods the player got: "+3 Iron Ore", with their Bag picture if `icon` names one. More of the same while the toast is up
-- counts it up in place.
function Banners.gain(name: string, count: number, body: string?, color: Color3?, icon: string?)
	local new = { title = name, body = body, color = color, count = count, icon = icon, at = os.clock() }
	for _, shown in up do
		if ToastRule.gather(shown.entry, new) then
			shown.head.Text = ToastRule.head(shown.entry)
			local rest = shown.entry.color or Theme.TEXT
			shown.head.TextColor3 = if rest == Theme.GOLD then Theme.TEXT else Theme.GOLD
			TweenService:Create(shown.head, Theme.MOTION.settle, { TextColor3 = rest }):Play()
			shown.till = ToastRule.till(shown.born, shown.till, os.clock(), #queue)
			return
		end
	end
	raise(new)
end

function show(entry: ToastRule.Entry)
	local body, big, icon = entry.body, entry.big, entry.icon
	local _, list = ensureGui()
	local phone = onPhone()
	while #active >= fits() do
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
	card.BackgroundColor3 = Theme.GLASS
	card.BackgroundTransparency = Theme.GLASS_ALPHA
	card.BorderSizePixel = 0
	card.Size = UDim2.fromScale(1, 1)
	card.Position = UDim2.fromOffset(0, -14)
	card.GroupTransparency = 1
	Theme.corner(card)
	-- A CanvasGroup's own stroke is drawn outside it and ignores GroupTransparency, so it fades by itself.
	local edge = Theme.stroke(card, if big then Theme.GOLD else Theme.EDGE, if big then 2 else 1, 1)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, Theme.PADDING)
	pad.PaddingRight = UDim.new(0, Theme.PADDING)
	pad.Parent = card
	if icon and Icons.BAG[icon] then
		local room = UDim.new(0, Theme.PADDING + ICON + Theme.SPACE.s)
		pad.PaddingLeft, pad.PaddingRight = room, room -- both, so the words stay in the middle
		local picture = Icons.image(card, "", Icons.TINT[icon] or Theme.TAN_LIGHT)
		Icons.setBag(picture, icon)
		picture.AnchorPoint = Vector2.new(1, 0.5)
		picture.Position = UDim2.new(0, -Theme.SPACE.s, 0.5, 0)
		picture.Size = UDim2.fromOffset(ICON, ICON)
	end
	local head = Theme.label(card, ToastRule.head(entry), {
		size = if big then 28 else 20,
		title = true,
		color = entry.color or Theme.TEXT,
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
	local now = os.clock()
	local this = { entry = entry, head = head, born = now, till = now + ToastRule.SECONDS }
	up[slot] = this
	TweenService:Create(edge, FADE, { Transparency = if big then 0 else Theme.EDGE_ALPHA }):Play()
	TweenService:Create(card, FADE, {
		GroupTransparency = 0,
		Position = UDim2.fromOffset(0, 0),
	}):Play()
	task.spawn(function()
		while up[slot] and os.clock() < this.till do
			task.wait(this.till - os.clock())
		end
		if up[slot] then
			dismiss(slot)
		end
	end)
end

-- The one card style, for a chapter, a village and a special zone: a serif name over a thin gold rule and a small line,
-- straight on the world without a slab.
local function buildCard(): Card
	local screen = Theme.screen("ChapterBanner", 16)
	screen.IgnoreGuiInset = true
	local group = Instance.new("CanvasGroup")
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.GroupTransparency = 1
	group.Visible = false
	local function text(y: number, tall: number, color: Color3, serif: boolean): TextLabel
		local label = Theme.label(group, "", { title = serif, color = color, alignX = Enum.TextXAlignment.Center })
		label.Position = UDim2.fromScale(0, y)
		label.Size = UDim2.fromScale(1, tall)
		label.TextScaled = true
		local shade = label:FindFirstChildOfClass("UIShadow")
		if shade then -- wider and darker than a HUD label's: these words stand on a bright sky
			shade.BlurRadius = UDim.new(0, 6)
			shade.Transparency = 0.1
		end
		return label
	end
	local name = text(0.03, 0.5, Theme.PARCHMENT, true)
	local sub = text(0.66, 0.31, Theme.TAN_LIGHT, false)
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0.5)
	rule.Position = UDim2.fromScale(0.5, 0.6)
	rule.Size = UDim2.new(0.3, 0, 0, 1)
	rule.BackgroundColor3 = Theme.LINE
	rule.BorderSizePixel = 0
	local ends = Instance.new("UIGradient")
	ends.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	ends.Parent = rule
	rule.Parent = group
	group.Parent = screen
	return { screen = screen, group = group, name = name, rule = rule, sub = sub }
end

-- False while a card shows, or something that a card would cover or be lost under: the Chronicler's strip, a camera shot.
function Banners.cardFree(): boolean
	return not (placeCard and placeCard.group.Visible)
		and not feet.strip
		and not Players.LocalPlayer:GetAttribute("Cinematic")
end

-- Shows a card; the caller has asked cardFree. `quiet`: the name alone, smaller and shorter.
function Banners.card(title: string, subtitle: string?, quiet: boolean?)
	local shown = placeCard or buildCard()
	placeCard = shown
	local group, view = shown.group, shown.screen.AbsoluteSize
	Theme.resize(shown.name, math.min(100, view.Y * (if quiet then 0.04 else 0.055)))
	Theme.resize(shown.sub, math.max(Theme.TEXT_CAPTION, view.Y * 0.024))
	shown.name.Text, shown.sub.Text = title, subtitle or ""
	shown.rule.Visible = not quiet
	local centre: number?, width = nil, 0
	if Banners.lane then
		centre, width = Banners.lane(view.X)
	end
	-- on a phone in the gap between the map and the menu row, where the quest cards step aside for it
	group.Position = UDim2.new(if centre then 0 else 0.5, centre or 0, CARD_Y, 0)
	group.Size = UDim2.new(if centre then 0 else 0.6, width, CARD_TALL, 0)
	CardsAside.set(Players.LocalPlayer, "chapter", centre ~= nil)
	group.Visible = true
	placeToasts()
	local fadeIn, hold, fadeOut = 0.6, 2.5, 0.8
	if quiet then
		fadeIn, hold, fadeOut = 0.3, 0.8, 0.4
	end
	TweenService:Create(group, TweenInfo.new(fadeIn, Enum.EasingStyle.Sine), { GroupTransparency = 0 }):Play()
	task.spawn(function()
		local left = fadeIn + hold
		while left > 0 and not Players.LocalPlayer:GetAttribute("DialogueUp") do
			left -= task.wait(0.1)
		end
		-- a talk opens over it: it goes at once, not under the box
		local out = if left > 0 then FADE else TweenInfo.new(fadeOut, Enum.EasingStyle.Sine)
		TweenService:Create(group, out, { GroupTransparency = 1 }):Play()
		task.wait(out.Time)
		group.Visible = false
		CardsAside.set(Players.LocalPlayer, "chapter", false)
		placeToasts()
	end)
end

function Banners.chapter(title: string, subtitle: string)
	-- one after the other, not behind the dialogue box that a chapter often starts from, and not over the Bag, the held
	-- map or book, or photo mode (they switch world prompts off)
	while
		not Banners.cardFree()
		or Players.LocalPlayer:GetAttribute("DialogueUp")
		or not ProximityPromptService.Enabled
	do
		task.wait(0.25)
	end
	Banners.card(title, subtitle)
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
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	-- too hot to snow in Draconic: Ambience drops rain there
	if id == "Snow" and root and Kingdoms.realmAt(WorldLayout.ZONES, root.Position) == "RealmDraconic" then
		id = "Rain"
	end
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
local timeLabel: TextLabel
local nextLabel: TextLabel
local function fitChip()
	if chip then
		local top = chipTop
		-- centred on the map's rim, but never past the right margin; without a map there, in the corner
		local width = if top then math.ceil(timeLabel.TextBounds.X) + 28 else Banners.CHIP_WIDTH
		local centre = if top then math.min(chipCentre, -12 - width / 2) else -12 - width / 2
		chip.Position = UDim2.new(1, centre, 0, top or 12 + Banners.CHIP_TALL / 2)
		chip.Size = UDim2.fromOffset(width, Banners.CHIP_TALL)
		nextLabel.Position = UDim2.new(1, centre, 0, (top or 0) + Banners.CHIP_TALL / 2 + 2)
	end
end

-- Puts the time badge on the minimap: its centre from the right screen edge and the map's lower rim, or nil for the corner.
function Banners.placeTime(centre: number, top: number?)
	chipCentre, chipTop = centre, top
	placeToasts()
	fitChip()
end

local function buildChip()
	-- its own low HUD screen just over the minimap's, so it fades with the HUD while a map is held
	local screen = Theme.screen("TimeChip", 6)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- same screen space as the minimap
	local box = Theme.panel(screen, "Chip")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	local function line(parent: Instance, size: number, color: Color3?): TextLabel
		local label =
			Theme.label(parent, "", { size = size, bold = true, color = color, alignX = Enum.TextXAlignment.Center })
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Size = UDim2.fromOffset(300, size + 5)
		label.TextWrapped = false
		return label
	end
	timeLabel, nextLabel = line(box, 13), line(screen, 12, Theme.PARCHMENT)
	timeLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	timeLabel.Position = UDim2.fromScale(0.5, 0.5)
	timeLabel:GetPropertyChangedSignal("TextBounds"):Connect(fitChip)
	chip = box
	fitChip()
end

-- Toast for a weather that is active now or has just begun.
local function announceWeather(id: string)
	if Players.LocalPlayer:GetAttribute("FirstArrival") then -- the arrival sky is shown clear (Ambience)
		return
	end
	local info = WorldClock.WEATHER[id]
	local mutation = mutationFor(id)
	local body = if mutation then `Forge now: {math.round(mutation.chance * 100)}% {mutation.id}` else nil
	if info and info.rare then
		Banners.toast(string.upper(info.name), body, Theme.GOLD, true, 30)
	else
		Banners.toast(weatherName(id), body, if mutation then mutation.color else nil, nil, 30)
	end
end

local function announceNight()
	if Players.LocalPlayer:GetAttribute("FirstArrival") then -- the sky is held at the arrival hour (Ambience)
		return
	end
	local mutation = mutationFor("Night")
	local body = if mutation then `{string.lower(mutation.id)} forges may carry a mutation` else nil
	Banners.toast("Night falls", body, Theme.PARCHMENT, nil, 30)
end

local started = false

-- Today's omen, the reason to come back each day.
local function announceOmen()
	local id = workspace:GetAttribute("Omen")
	local omen = if type(id) == "string" then OmenConfig.byId(id) else nil
	if omen then
		Banners.toast(omen.title, omen.body, Theme.GOLD, true, 120)
	end
end

function Banners.start()
	if started then
		return
	end
	started = true
	local startedAt = os.clock()
	local function quiet(): boolean -- announceNow tells what came under the title screen
		return not Players.LocalPlayer:GetAttribute("IntroDone") or os.clock() - startedAt < QUIET_SECONDS
	end

	buildChip()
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

	local coming: { [string]: boolean } = {} -- the weathers whose notice waits, so that each waits once
	workspace:GetAttributeChangedSignal("NextWeather"):Connect(function()
		local id = workspace:GetAttribute("NextWeather")
		local info = if type(id) == "string" then WorldClock.WEATHER[id] else nil
		if not info or not info.rare or coming[id] or os.clock() - startedAt < QUIET_SECONDS then
			return
		end
		coming[id] = true
		task.defer(function() -- NextWeatherAt may be written just after NextWeather
			while held() do -- the time left is told when the toast shows
				task.wait(0.5)
			end
			coming[id] = nil
			if workspace:GetAttribute("NextWeather") ~= id then -- it has begun meanwhile, and that has its own toast
				return
			end
			local at = workspace:GetAttribute("NextWeatherAt")
			local left = if type(at) == "number" then formatCountdown(at - workspace:GetServerTimeNow()) else "soon"
			Banners.toast(`A {info.name} is coming`, `in {left}`, Theme.GOLD, true, 10)
		end)
	end)

	-- Once the intro ends, say what the world is like right now (once).
	local player = Players.LocalPlayer
	local lineUp = false
	player:GetAttributeChangedSignal("ProseUp"):Connect(function() -- first up, then down
		narrated, lineUp = lineUp, true
	end)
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
		-- sent at load, under the title screen: the queue in `toast` holds it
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

	local function tellTime()
		local now = workspace:GetServerTimeNow()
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
			nextLabel.Text = `{weatherName(nextId :: string)} in {formatCountdown(nextAt - now)}`
		else
			nextLabel.Text = ""
		end
		-- the sky is held at the arrival hour on a first arrival (Ambience), so no other hour is shown beside it
		local told = player:GetAttribute("FirstArrival") ~= true
		if chip then
			chip.Visible = told
		end
		nextLabel.Visible = told and nextLabel.Text ~= "" and chipTop ~= nil -- on a phone the menu row and the quest card leave no room for it
	end
	while true do -- once a second, on the second: the countdown's step
		task.wait(1 - workspace:GetServerTimeNow() % 1)
		Steady.step("Banners.tellTime", tellTime)
	end
end

return Banners
