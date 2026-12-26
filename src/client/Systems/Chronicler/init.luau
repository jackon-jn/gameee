--!strict
-- The Chronicler: shows the server's Chronicle lines one at a time, written on paper at the lower third (prose) or in
-- a paper strip near the top (Fable). While a dialogue or a window covers a line its paper is gone, and the line is
-- written again from the start afterwards. A line that belongs to a camera shot is written during it. Also fires the
-- local "golemSeen" line. Nothing is sent to the server.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CardsAside = require(ReplicatedStorage.Shared.CardsAside)
local Bosses = require(ReplicatedStorage.Shared.Bosses)
local Chronicle = require(ReplicatedStorage.Shared.Chronicle)
local ChronicleAge = require(ReplicatedStorage.Shared.ChronicleAge)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Minimap = require(script.Parent.Minimap)
local CombatHud = require(script.Parent.CombatHud)
local Dialogue = require(script.Parent.Dialogue)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local LETTERS_PER_SECOND = 15 -- twice this when others wait, so a line about a place comes while the player is there
local SHOT_LETTERS = 24
-- Notices nobody did anything to earn: at most one line in QUIET seconds, and never held back for later.
local AMBIENT = { nightFalls = true, dawnBreaks = true }
-- An event inside a fight: it goes before every waiting line and does not wait for calm. Only the latest is kept.
local URGENT = { bossPhase = true }
-- Lines of a camera shot (VistaReveal, BossPresentation): written over its bars, and before every other line.
local SHOT = { firstSteps = true, bossSeen = true, eventSeen = true }
-- What the server says on finding a zone. The arrival shot and the place cards (ZoneDiscovery) have better words for it.
local SAID_HERE = { firstSteps = true, zone = true }
local SHOT_ORDER = 63 -- over CameraShot's bars
local QUIET = 200
-- shortcut: a fight is "hurt in the last CALM seconds"; a shared combat flag would also see a player who is only hitting.
local CALM = 8
local HOLD = 4
local FADE = 1
local GOLEM_RANGE = 160
local GOLEM_EVERY = 0.5
local PROSE_GAP = 12 -- pixels between the prose and the skill cluster
local PROSE_HEIGHT = 0.16 -- of the screen
local CARDS_BOTTOM = 102 -- pixels: the foot of the quest cards (StoryQuest, and Objective's single line under it)
local STRIP_TOP = 62 -- pixels: under a phone's Bag and Settings buttons
local STRIP_SIDE = 204 -- pixels kept free on each side: a phone's minimap and the beacon line

local player = Players.LocalPlayer

local Chronicler = {}

type Queued = { id: string, arg: string?, at: number }
local queue: { Queued } = {}
local running = false
local prose: TextLabel? = nil
local shotProse: TextLabel? = nil -- the same paper on a screen the HUD fade leaves alone
local strip: CanvasGroup? = nil
local stripLabel: TextLabel? = nil
local spokeAt = -math.huge
local hurtAt = -math.huge

local function rootPart(): BasePart?
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

-- A line written behind a window is lost. The Bag, the held map and book, and photo mode switch world prompts off;
-- the settings and powers windows are screens of their own.
function Chronicler.covered(): boolean
	if Dialogue.isOpen() or not ProximityPromptService.Enabled then
		return true
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	for _, name in { "Settings", "AbilityMap" } do
		local window = gui and gui:FindFirstChild(name)
		if window and window:IsA("ScreenGui") and window.Enabled then
			return true
		end
	end
	return false
end

-- Seconds since the player last lost health.
function Chronicler.sinceHurt(): number
	return os.clock() - hurtAt
end

local function arrives(id: string): boolean
	return string.sub(id, 1, 7) == "arrive_"
end

local function rank(id: string): number
	return if URGENT[id] or SHOT[id] then 1 elseif id == "told" or arrives(id) then 2 else 3
end

-- Whether a line may be written now. What somebody earned waits out the fight; one that waits never holds up another.
local function ready(id: string): boolean
	if not player:GetAttribute("IntroDone") then
		return false
	elseif SHOT[id] then
		return not Chronicler.covered()
	elseif player:GetAttribute("Cinematic") then
		return false
	end
	local _, style = Chronicle.text(id)
	if style == "fable" and not Banners.cardFree() then
		return false -- a chapter or place card stands where the strip would
	end
	return URGENT[id] or AMBIENT[id] or (Chronicler.sinceHurt() >= CALM and not Chronicler.covered())
end

-- Whether a line on the paper has to go: something covers it, a shot runs that it is no part of, or a boss line waits.
local function cut(id: string): boolean
	if URGENT[id] then
		return false
	elseif Chronicler.covered() or (player:GetAttribute("Cinematic") and not SHOT[id]) then
		return true
	end
	for _, waiting in queue do
		if (URGENT[waiting.id] or (SHOT[waiting.id] and not SHOT[id])) and ready(waiting.id) then
			return true
		end
	end
	return false
end

local function standingBoss(): string?
	local state = workspace:GetAttribute("EventState")
	if state ~= "Gathering" and state ~= "Active" then
		return nil
	end
	local mini = Bosses.MINI[workspace:GetAttribute("EventBoss") :: any]
	return mini and mini.name
end

local function buildPage(screen: ScreenGui): TextLabel
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local page = Theme.paper(screen, "Prose")
	page.AnchorPoint = Vector2.new(0.5, 1) -- showProse places it above the vitals
	page.Size = UDim2.fromScale(0.9, PROSE_HEIGHT)
	page.Visible = false
	local label = Theme.label(
		page,
		"",
		{ size = Theme.TEXT_TITLE, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	label.Size = UDim2.new(1, -16, 1, -4)
	label.Position = UDim2.fromOffset(8, 2)
	label.TextScaled = true
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MinTextSize = 14
	end
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(640, 96)
	cap.Parent = page
	return label
end

local function build()
	local shotScreen = Theme.screen("ShotLine", SHOT_ORDER)
	shotScreen:SetAttribute("ShotScreen", true) -- HudFade leaves it alone
	shotProse = buildPage(shotScreen)
	local screen = Theme.screen("Chronicler", 7)
	prose = buildPage(screen)

	local group = Instance.new("CanvasGroup")
	group.Name = "FableStrip"
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.Position = UDim2.fromScale(0.5, 0.22)
	group.Size = UDim2.new(1, -2 * STRIP_SIDE, 0.1, 0)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.GroupTransparency = 1
	local stripCap = Instance.new("UISizeConstraint")
	stripCap.MinSize = Vector2.new(0, 48)
	stripCap.MaxSize = Vector2.new(480, 72) -- clears the top-left minimap on a 1280 px desktop
	stripCap.Parent = group
	group.Parent = screen
	local sheet = Theme.paper(group, "Sheet") -- a child: a gradient on the CanvasGroup would tint the words too
	sheet.Size = UDim2.fromScale(1, 1)
	local text = Theme.label(
		sheet,
		"",
		{ size = Theme.TEXT_HEADING, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	text.Size = UDim2.new(1, -20, 1, 0)
	text.Position = UDim2.fromOffset(10, 0)
	text.TextScaled = true
	local textLimit = text:FindFirstChildOfClass("UITextSizeConstraint")
	if textLimit then
		textLimit.MinTextSize = 12
	end
	strip, stripLabel = group, text
end

local function clearCards(top: number)
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	CardsAside.set(player, "chronicler", touch and top < CARDS_BOTTOM)
end

-- Pixels the prose keeps free at the bottom: a rider's key bar (Mount) stands above the vitals too, so it goes over that.
local function footOf(screen: ScreenGui, touch: boolean): number
	local free = CombatUIConfig.lineTop(touch)
	local keys = (screen.Parent :: Instance):FindFirstChild("MountKeys")
	local bar = keys and keys:FindFirstChild("Keys", true)
	if bar and bar:IsA("GuiObject") then
		local bottom = screen.AbsolutePosition.Y + screen.AbsoluteSize.Y
		free = math.max(free, bottom - bar.AbsolutePosition.Y + CombatUIConfig.HOTBAR.gap)
	end
	return free
end

-- Writes a line and takes it away again. False: it had to go before it could be read, so it comes again later.
local function showProse(id: string, text: string): boolean
	local label = (if SHOT[id] then shotProse else prose) :: TextLabel
	local page = label.Parent :: Frame
	local screen = page.Parent :: ScreenGui
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local free = footOf(screen, touch)
	page.Position = UDim2.new(0.5, 0, 1, -free)
	-- A short phone has no room between the quest cards and the health bar: they step aside while the line is up.
	clearCards(screen.AbsoluteSize.Y * (1 - PROSE_HEIGHT) - free)
	-- Centred and clear of what stands on both sides: the minimap and skill arc on touch, the skill cluster on a PC.
	page.Size = if touch
		then UDim2.fromScale(0.4, PROSE_HEIGHT)
		else UDim2.new(
			0,
			CombatUIConfig.lineWidth(screen.AbsoluteSize.X, CombatHud.reach() + PROSE_GAP, Minimap.menuInset(), 640),
			PROSE_HEIGHT,
			0
		)
	local centre, width = Minimap.lineSpan(screen.AbsoluteSize.X)
	if touch and centre then
		page.Position = UDim2.new(0, centre, 1, -free)
		page.Size = UDim2.new(0, width, PROSE_HEIGHT, 0)
	end
	player:SetAttribute("ProseUp", true) -- the first-forge hint (Intro) steps aside
	label.Text = text
	label.MaxVisibleGraphemes = 0
	label.TextTransparency = 0
	page.BackgroundTransparency = Theme.PAPER_ALPHA
	page.Visible = true
	Sounds.play("PenScratch")
	local letters = utf8.len(text) or #text
	local typed, held = 0, 0
	while held < (if #queue > 0 then HOLD / 2 else HOLD) and not cut(id) do
		local step = task.wait()
		if typed < letters then
			local rate = if SHOT[id]
				then SHOT_LETTERS
				elseif #queue > 0 then 2 * LETTERS_PER_SECOND
				else LETTERS_PER_SECOND
			typed += step * rate
			label.MaxVisibleGraphemes = math.floor(typed)
		else
			held += step
		end
	end
	local read = held >= HOLD / 2
	if read and not cut(id) then
		Sounds.play("PageTurn")
		TweenService:Create(page, TweenInfo.new(FADE), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(label, TweenInfo.new(FADE), { TextTransparency = 1 }):Play()
		task.wait(FADE)
	end
	page.Visible = false
	player:SetAttribute("ProseUp", nil)
	CardsAside.set(player, "chronicler", false)
	return read
end

local function showFable(text: string)
	local group = strip :: CanvasGroup
	(stripLabel :: TextLabel).Text = text
	local tall = group.AbsoluteSize.Y
	local middle = math.max((group.Parent :: ScreenGui).AbsoluteSize.Y * 0.22, STRIP_TOP + tall / 2)
	group.Position = UDim2.new(0.5, 0, 0, middle)
	clearCards(middle - tall / 2)
	Banners.makeRoom((group.Parent :: ScreenGui).AbsolutePosition.Y + middle + tall / 2)
	Sounds.play("ChronicleBell")
	Sounds.duck(2)
	TweenService:Create(group, TweenInfo.new(0.4), { GroupTransparency = 0 }):Play()
	task.wait(0.4 + HOLD)
	local fade = TweenService:Create(group, TweenInfo.new(FADE), { GroupTransparency = 1 })
	fade:Play()
	fade.Completed:Wait()
	Banners.makeRoom(nil)
	CardsAside.set(player, "chronicler", false)
end

-- The first line of the best rank that may be written now, taken out of the queue.
local function take(): Queued?
	local best: number? = nil
	for i, waiting in queue do
		if (not best or rank(waiting.id) < rank(queue[best].id)) and ready(waiting.id) then
			best = i
		end
	end
	return if best then table.remove(queue, best) else nil
end

-- A line about a moment or a place that is long gone.
local function stale(item: Queued, text: string): boolean
	local age = os.clock() - item.at
	return ChronicleAge.stale(item.id, text, age, standingBoss())
		or ((SHOT[item.id] or arrives(item.id)) and age > ChronicleAge.TOLD_LIFE)
end

local function drain()
	if running then
		return
	end
	running = true
	while #queue > 0 do
		local item = take()
		if not item then
			task.wait(0.25)
			continue
		end
		local text, style = Chronicle.text(item.id, item.arg)
		local missed = AMBIENT[item.id]
			and (Chronicler.sinceHurt() < CALM or os.clock() - spokeAt < QUIET or Chronicler.covered())
		if text and style and not missed and not stale(item, text) then
			if URGENT[item.id] then
				Dialogue.close() -- a boss line does not wait behind small talk
			end
			if not prose then
				build()
			end
			if style == "fable" then
				showFable(text)
			elseif not showProse(item.id, text) then
				table.insert(queue, 1, item)
			end
			spokeAt = os.clock()
		end
	end
	running = false
end

local function push(id: string, arg: string?)
	for i = #queue, 1, -1 do -- only the latest boss line, and the latest place
		local old = queue[i].id
		if (URGENT[id] and URGENT[old]) or (arrives(id) and arrives(old)) then
			table.remove(queue, i)
		end
	end
	table.insert(queue, { id = id, arg = arg, at = os.clock() })
	task.spawn(drain)
end
-- Other client systems queue a line too (TimeHints' night notices, BossPresentation's boss lines, the arrival shot, the
-- place cards).
Chronicler.say = push

local function watchHurt(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not (humanoid and humanoid:IsA("Humanoid")) then
		return
	end
	local health = humanoid.Health
	humanoid.HealthChanged:Connect(function(now: number)
		if now < health then
			hurtAt = os.clock()
		end
		health = now
	end)
end

function Chronicler.start()
	player.CharacterAdded:Connect(watchHurt)
	if player.Character then
		task.spawn(watchHurt, player.Character)
	end
	Net.onClient("Chronicle.Line", function(id: any, arg: any)
		if type(id) == "string" and not SAID_HERE[id] then
			push(id, if type(arg) == "string" then arg else nil)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(GOLEM_EVERY)
			local pos = workspace:GetAttribute("GolemPos") -- set by RoamingBoss; the model can stream out
			local root = rootPart()
			if typeof(pos) == "Vector3" and root and (pos - root.Position).Magnitude <= GOLEM_RANGE then
				push("golemSeen")
				return
			end
		end
	end)
end

return Chronicler
