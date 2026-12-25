--!strict
-- The objective card, top-left (the tracked quest, or the current chapter and its count once the story steps are done) and the G guide: a short trail of glowing pages
-- toward the nearest target of the chapter. The server owns every entry; this only reads them and draws.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Book = require(ReplicatedStorage.Shared.MemoryBook)
local Chapters = require(ReplicatedStorage.Shared.Chapters)
local Frontier = require(ReplicatedStorage.Shared.Frontier)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Quest = require(ReplicatedStorage.Shared.StoryQuest)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local MemoryBook = require(script.Parent.MemoryBook)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)

local PAGES = 8
local REACH = 60 -- studs the trail covers
local FADE = 4 -- seconds the pages take to fade out
local COOLDOWN = 3
local STORY_CARD = 62 + 6 -- the StoryQuest card's height and a gap: this card goes under it
local PROPHECY_HINT = "The Cyber Zone stirs in the east."
local SKIP_ZONES = { Hub = true, DawnMeadow = true, Wilds = true }

local player = Players.LocalPlayer

local Objective = {}

local card: Frame? = nil
local label: TextLabel? = nil
local title: TextLabel? = nil
local lastGuide = -COOLDOWN

local function current(): (number, { number })
	local counts = Chapters.tally(MemoryBook.entries() :: any)
	return Chapters.current(counts), counts
end

local function refresh()
	if not card or not label or not title then
		return
	end
	local aside = player:GetAttribute("CardsAside") == true -- the Chronicler is writing there (a short phone)
	local inStory = Quest.STEPS[Quest.clamp(player:GetAttribute("StoryStep"))] ~= nil
	local x, width = Minimap.cardSpan((card.Parent :: ScreenGui).AbsoluteSize.X)
	card.Position = UDim2.fromOffset(x, Minimap.MARGIN + if inStory then STORY_CARD else 0)
	-- Beside the map (a phone) there is no room for two full cards above the health bar: this one becomes a single line.
	local slim = inStory and x > Minimap.MARGIN
	if slim then
		card.Position -= UDim2.fromOffset(0, 4)
	end
	local progress = player:GetAttribute("TrackedProgress")
	local count = if type(progress) == "string" and #progress > 5 then 68 else 42 -- px, on the single line: "3/10" leaves the title more room
	card.Size = UDim2.fromOffset(width, if slim then 24 else 56)
	title.Position = UDim2.fromOffset(10, if slim then 1 else 4)
	title.Size = UDim2.new(1, if slim then -count - 22 else -20, 0, 22)
	label.Position = if slim then UDim2.new(1, -count - 10, 0, 1) else UDim2.fromOffset(10, 26)
	label.Size = if slim then UDim2.fromOffset(count, 22) else UDim2.new(1, -20, 0, 26)
	label.TextXAlignment = if slim then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	label.TextYAlignment = if slim then Enum.TextYAlignment.Center else Enum.TextYAlignment.Top
	local tracked = player:GetAttribute("TrackedQuest")
	if type(tracked) == "string" and tracked ~= "" then
		title.Text = tracked
		label.Text = if type(progress) == "string" then progress else ""
		card.Visible = not aside
		return
	end
	card.Visible = not inStory and not aside -- the story card already says what to do
	local n, counts = current()
	local chapter = Chapters.LIST[n]
	title.Text = if chapter then `Chapter {n}  {chapter.title}` else "The next chapter"
	label.Text = if chapter then `{chapter.goal} ({counts[n]}/{chapter.need})` else PROPHECY_HINT
end

local function nearest(from: Vector2, points: { Vector2 }): Vector2?
	local best: Vector2? = nil
	local bestDistance = math.huge
	for _, point in points do
		local distance = (point - from).Magnitude
		if distance < bestDistance then
			best, bestDistance = point, distance
		end
	end
	return best
end

-- The first point inside a region when walking from the hub toward its seed (its border on that line).
local function borderToward(regionId: string): Vector2?
	for _, region in Frontier.REGIONS do
		if region.id == regionId then
			local seed = Vector2.new(region.seed.x, region.seed.z)
			for k = 1, math.ceil(seed.Magnitude / 50) + 1 do
				local point = if seed.Magnitude > 0 then seed.Unit * 50 * k else seed
				if Frontier.regionAt(point.X, point.Y).id == regionId then
					return point
				end
			end
		end
	end
	return nil
end

-- The flat (x, z) point to guide toward for chapter n, or nil.
local function target(n: number, from: Vector2): Vector2?
	local entries = MemoryBook.entries()
	local points: { Vector2 } = {}
	local story = HubLayout.STORY[Quest.clamp(player:GetAttribute("StoryStep"))]
	if story then -- the errand on the tracker comes before the chapter's own goal
		return story
	elseif n == 2 then
		for _, stone in WorldLayout.WAYSTONES do
			if stone.layer == "Overworld" and stone.id ~= "Hub" and not Book.has(entries, "way:" .. stone.id) then
				table.insert(points, stone.at)
			end
		end
	elseif n == 3 then
		for _, zone in WorldLayout.ZONES do
			if zone.layer == "Overworld" and not SKIP_ZONES[zone.id] and not Book.has(entries, "zone:" .. zone.id) then
				local centre = (zone.min + zone.max) / 2
				if Frontier.isOpen(Frontier.regionAt(centre.X, centre.Z), Frontier.CURRENT_WEEK) then
					table.insert(points, Vector2.new(centre.X, centre.Z))
				end
			end
		end
	elseif n == 4 then
		local pos = workspace:GetAttribute("GolemPos") -- set by RoamingBoss; the model can stream out
		return if typeof(pos) == "Vector3" then Vector2.new(pos.X, pos.Z) else nil
	elseif n == 5 then
		for _, mini in WorldLayout.MINIBOSSES do
			if not Book.has(entries, "mini:" .. mini.id) then
				table.insert(points, mini.home)
			end
		end
	elseif n == 6 then
		for _, seal in Chapters.SEALS do
			local point = if Book.has(entries, seal) then nil else borderToward(string.sub(seal, 6))
			if point then
				table.insert(points, point)
			end
		end
	end
	return nearest(from, points)
end

local function guide()
	local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") or os.clock() - lastGuide < COOLDOWN then
		return
	end
	local n = current()
	local from = Vector2.new(root.Position.X, root.Position.Z)
	local goal = target(n, from)
	if not goal or goal == from then
		return
	end
	lastGuide = os.clock()
	local dir = (goal - from).Unit
	local reach = math.min(REACH, (goal - from).Magnitude)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	for i = 1, PAGES do
		local flat = from + dir * (reach * i / PAGES)
		local hit =
			workspace:Raycast(Vector3.new(flat.X, root.Position.Y + 200, flat.Y), Vector3.new(0, -400, 0), params)
		local at = Vector3.new(flat.X, (if hit then hit.Position.Y else root.Position.Y - 3) + 3, flat.Y)
		local page = Instance.new("Part")
		page.Name = "GuidePage"
		page.Anchored = true
		page.CanCollide = false
		page.CanQuery = false
		page.CanTouch = false
		page.CastShadow = false
		page.Material = Enum.Material.Neon
		page.Color = Theme.PARCHMENT
		page.Size = Vector3.new(1.4, 1.8, 0.1)
		page.CFrame = CFrame.lookAt(at, at + Vector3.new(dir.X, 0, dir.Y))
		local glow = Instance.new("PointLight")
		glow.Color = Theme.GOLD
		glow.Range = 9
		glow.Brightness = 1.5
		glow.Parent = page
		page.Parent = workspace
		local info = TweenInfo.new(FADE, Enum.EasingStyle.Sine)
		TweenService:Create(page, info, { Transparency = 1, Position = at + Vector3.new(0, 2, 0) }):Play()
		TweenService:Create(glow, info, { Brightness = 0 }):Play()
		Debris:AddItem(page, FADE + 0.5)
	end
end

local function makeInput()
	local context = Instance.new("InputContext")
	context.Name = "ObjectiveGuide"
	context.Priority = 1
	local action = Instance.new("InputAction")
	action.Name = "Guide"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	for _, code in { Enum.KeyCode.G, Enum.KeyCode.DPadUp } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	context.Parent = ReplicatedStorage
	action.Pressed:Connect(function()
		if UserInputService:GetFocusedTextBox() == nil then
			guide()
		end
	end)
end

local function makeButton(screen: ScreenGui)
	local button = Theme.touchButton(screen, "Guide", "Compass")
	button.Activated:Connect(guide)
	local function show()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		button.Visible = touch
		button.Position = Theme.touchRowPosition(2)
	end
	show()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(show)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(show)
end

function Objective.start()
	local screen = Theme.screen("Objective", 5)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- same screen space as the minimap
	local box = Theme.strip(screen, "Objective")
	local name = Theme.label(box, "", { size = 16, title = true, color = Theme.GOLD })
	name.TextScaled = true -- shrinks to fit a small phone's narrow card, like the line under it
	local line = Theme.label(box, "", { size = 13, color = Theme.TEXT, alignY = Enum.TextYAlignment.Top })
	line.TextScaled = true
	card, title, label = box, name, line
	Minimap.resized:Connect(refresh)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	player:GetAttributeChangedSignal("StoryStep"):Connect(refresh)
	makeButton(Theme.screen("GuideButton", 4)) -- the touch row is laid out on a full screen, like MapButton
	makeInput()
	MemoryBook.onChanged(refresh)
	player:GetAttributeChangedSignal("TrackedQuest"):Connect(refresh)
	player:GetAttributeChangedSignal("CardsAside"):Connect(refresh)
	player:GetAttributeChangedSignal("TrackedProgress"):Connect(refresh)
	refresh()
end

return Objective
