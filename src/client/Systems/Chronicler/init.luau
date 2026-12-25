--!strict
-- The Chronicler: shows the server's Chronicle lines one at a time, as ink bleeding in at the lower third (prose) or a
-- gold-edged glass strip (Fable). Also fires the local "golemSeen" line. Nothing is sent to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Chronicle = require(ReplicatedStorage.Shared.Chronicle)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local CombatHud = require(script.Parent.CombatHud)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local LETTERS_PER_SECOND = 15
-- Notices nobody did anything to earn: at most one line in QUIET seconds, and never held back for later.
local AMBIENT = { nightFalls = true, dawnBreaks = true }
-- An event inside a fight: it goes before every waiting line and does not wait for calm. Only the latest is kept.
local URGENT = { bossPhase = true }
local QUIET = 200
-- shortcut: a fight is "hurt in the last CALM seconds"; a shared combat flag would also see a player who is only hitting.
local CALM = 8
local HOLD = 4
local FADE = 1
local GOLEM_RANGE = 160
local GOLEM_EVERY = 0.5
local MOVED = 2 -- studs the character walks before "firstSteps" may show
local PROSE_GAP = 12 -- pixels between the prose and the skill cluster
local PROSE_HEIGHT = 0.16 -- of the screen
local CARDS_BOTTOM = 102 -- pixels: the foot of the quest cards (StoryQuest, and Objective's single line under it)
local STRIP_TOP = 62 -- pixels: under a phone's Bag and Settings buttons
local STRIP_SIDE = 193 -- pixels kept free on each side: a phone's minimap

local player = Players.LocalPlayer

local Chronicler = {}

local queue: { { id: string, arg: string? } } = {}
local running = false
local prose: TextLabel? = nil
local strip: CanvasGroup? = nil
local stripLabel: TextLabel? = nil
local spokeAt = -math.huge
local hurtAt = -math.huge

local function rootPart(): BasePart?
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function build()
	local screen = Theme.screen("Chronicler", 7)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local label = Theme.label(
		screen,
		"",
		{ size = 24, title = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	label.AnchorPoint = Vector2.new(0.5, 1) -- showProse places it above the vitals
	label.Size = UDim2.fromScale(0.9, 0.16)
	label.TextScaled = true
	label.TextStrokeColor3 = Theme.INK
	label.TextStrokeTransparency = 0
	label.TextTransparency = 1
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MinTextSize = 13
	end
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(640, 96)
	cap.Parent = label
	prose = label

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

-- The first-forge hint (Intro) stands where the prose is written, so it steps aside.
local function setHintHidden(hidden: boolean)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local hint = gui and gui:FindFirstChild("ForgeHint")
	local panel = hint and hint:FindFirstChildWhichIsA("GuiObject") -- not Enabled: Intro turns that off itself on phones
	if panel then
		panel.Visible = not hidden
	end
end

local function clearCards(top: number)
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	player:SetAttribute("CardsAside", touch and top < CARDS_BOTTOM)
end

-- Pixels the prose keeps free at the bottom: a rider's key bar (Mount) stands above the vitals too, so it goes over that.
local function footOf(screen: ScreenGui, touch: boolean): number
	local free = CombatUIConfig.stackTop(touch)
	local keys = (screen.Parent :: Instance):FindFirstChild("MountKeys")
	local bar = keys and keys:FindFirstChild("Keys", true)
	if bar and bar:IsA("GuiObject") then
		local bottom = screen.AbsolutePosition.Y + screen.AbsoluteSize.Y
		free = math.max(free, bottom - bar.AbsolutePosition.Y + CombatUIConfig.HOTBAR.gap)
	end
	return free
end

local function showProse(text: string)
	local label = prose :: TextLabel
	local screen = label.Parent :: ScreenGui
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local free = footOf(screen, touch)
	label.Position = UDim2.new(0.5, 0, 1, -free)
	-- A short phone has no room between the quest cards and the health bar: they step aside while the line is up.
	clearCards(screen.AbsoluteSize.Y * (1 - PROSE_HEIGHT) - free)
	-- Centred and clear of what stands on both sides: the minimap and skill arc on touch, the skill cluster on a PC.
	label.Size = if touch
		then UDim2.fromScale(0.4, PROSE_HEIGHT)
		else UDim2.new(1, -2 * (CombatHud.reach() + PROSE_GAP), PROSE_HEIGHT, 0)
	setHintHidden(true)
	label.Text = text
	label.MaxVisibleGraphemes = 0
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0
	Sounds.play("PenScratch")
	for i = 1, utf8.len(text) or #text do
		label.MaxVisibleGraphemes = i
		task.wait(1 / LETTERS_PER_SECOND)
	end
	task.wait(HOLD)
	Sounds.play("PageTurn")
	local fade = TweenService:Create(label, TweenInfo.new(FADE), { TextTransparency = 1, TextStrokeTransparency = 1 })
	fade:Play()
	fade.Completed:Wait()
	setHintHidden(false)
	player:SetAttribute("CardsAside", nil)
end

local function showFable(text: string)
	local group = strip :: CanvasGroup
	while Banners.chapterShows() do -- the chapter ribbon stands in the same place: one after the other
		task.wait(0.25)
	end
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
	player:SetAttribute("CardsAside", nil)
end

-- Holds a line until the opening intro is over, and "firstSteps" until the character first walks.
local function waitFor(id: string)
	while not player:GetAttribute("IntroDone") do
		task.wait(0.25)
	end
	if id ~= "firstSteps" then
		return
	end
	local start: Vector3? = nil
	while true do
		local root = rootPart()
		if root then
			local from = start or root.Position
			start = from
			if (root.Position - from).Magnitude > MOVED then
				return
			end
		end
		task.wait(0.25)
	end
end

local function drain()
	if running then
		return
	end
	running = true
	while #queue > 0 do
		local at = 1
		for i, waiting in queue do
			if URGENT[waiting.id] then
				at = i
				break
			end
		end
		local head = queue[at]
		-- everything else that somebody earned waits out the fight; looked at again so an urgent line can pass it
		if not (URGENT[head.id] or AMBIENT[head.id]) and os.clock() - hurtAt < CALM then
			task.wait(0.5)
			continue
		end
		local item = table.remove(queue, at) :: { id: string, arg: string? }
		local text, style = Chronicle.text(item.id, item.arg)
		if text and style then
			waitFor(item.id)
			local ambient = AMBIENT[item.id] == true
			if not (ambient and (os.clock() - hurtAt < CALM or os.clock() - spokeAt < QUIET)) then
				if not prose then
					build()
				end
				if style == "fable" then
					showFable(text)
				else
					showProse(text)
				end
				spokeAt = os.clock()
			end
		end
	end
	running = false
end

local function push(id: string, arg: string?)
	if URGENT[id] then
		for i = #queue, 1, -1 do
			if URGENT[queue[i].id] then
				table.remove(queue, i)
			end
		end
	end
	table.insert(queue, { id = id, arg = arg })
	task.spawn(drain)
end
-- Other client systems queue a line too (TimeHints' night notices, BossPresentation's phase line).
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
		if type(id) == "string" then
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
