--!strict
-- Intro story client: a compact tracker (top-left, inside the safe area, with the distance to the target in metres) and
-- a GuidingLight of drifting motes and a faint pillar pointing at the current step's place. The server owns the step; this only reads attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CapitalLayout = require(ReplicatedStorage.Shared.CapitalLayout)
local CaveLayout = require(ReplicatedStorage.Shared.CaveLayout)
local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Net = require(ReplicatedStorage.Shared.Net)
local Quest = require(ReplicatedStorage.Shared.StoryQuest)
local Banners = require(script.Parent.Banners)
local Minimap = require(script.Parent.Minimap)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local MOTES = 8
local REACH = 44 -- studs ahead of the player the motes drift over
local ARRIVED = 14 -- studs from the target at which the light fades out
local PILLAR_HEIGHT = 120
local NARROW = 200 -- px; a card under this (a small phone) has no room for the step count beside the distance

local player = Players.LocalPlayer

local StoryQuest = {}

local panel: Frame? = nil
local titleLabel: TextLabel? = nil
local hintLabel: TextLabel? = nil
local distanceLabel: TextLabel? = nil
local shownMetres = -1
local narrow = false
local folder: Folder? = nil
local motes: { Part } = {}
local pillar: Part? = nil
local targetStep = 0
local YARD = HubLayout.FORGE_YARD
local FORGE = Vector2.new((YARD.x0 + YARD.x1) / 2, (YARD.z0 + YARD.z1) / 2)
local FORGE_WAY = table.clone(CapitalLayout.LANES.toStreet) -- from the gatehouse, through the market gate, to the forge
for i = 2, #CapitalLayout.LANES.street do -- its first point is the last one of toStreet
	local p = CapitalLayout.LANES.street[i]
	if p.X > FORGE.X then
		table.insert(FORGE_WAY, p)
	end
end
table.insert(FORGE_WAY, FORGE)
local targetGround: Vector3? = nil

local function step(): number
	return Quest.clamp(player:GetAttribute("StoryStep"))
end

local function showDistance(studs: number?)
	local metres = if studs then math.floor(studs * CombatUIConfig.METRES_PER_STUD + 0.5) else -1
	if distanceLabel and metres ~= shownMetres then
		shownMetres = metres
		distanceLabel.Text = if studs then `{metres} m` else ""
	end
end

local function refresh()
	if not panel or not titleLabel or not hintLabel then
		return
	end
	local n = step()
	local data = Quest.STEPS[n]
	panel.Visible = data ~= nil
		and not player:GetAttribute("CardsAside") -- set while the Chronicler writes there
		and not player:GetAttribute("ForgeHint") -- the first errand comes alone
	if data then
		titleLabel.Text = if narrow then data.title else `{n}/{#Quest.STEPS}  {data.title}`
		local hits = player:GetAttribute("StoryHits")
		hintLabel.Text = if data.id == "Dummies" and type(hits) == "number"
			then `{data.hint} ({math.min(hits, Quest.DUMMY_HITS)}/{Quest.DUMMY_HITS})`
			else data.hint
	end
end

local function buildTracker()
	local screen = Theme.screen("StoryTracker", 5)
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- under Roblox's own buttons, like the minimap
	local box = Theme.strip(screen, "Tracker")
	local hint = Theme.label(box, "", { size = 13, color = Theme.TEXT, alignY = Enum.TextYAlignment.Top })
	local function place() -- top-left; right of the minimap on phones, which keep it on that side
		local x, width = Minimap.cardSpan(screen.AbsoluteSize.X)
		box.Position = UDim2.fromOffset(x, Minimap.MARGIN)
		box.Size = UDim2.fromOffset(width, 34 + math.clamp(hint.TextBounds.Y, 14, 28)) -- one or two lines
		if narrow ~= (width < NARROW) then
			narrow = not narrow
			refresh()
		end
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	Minimap.resized:Connect(place)
	local title = Theme.label(box, "", { size = 17, title = true, color = Theme.GOLD })
	title.Position = UDim2.fromOffset(10, 4)
	title.TextScaled = true -- a small phone's card is narrow
	title.Size = UDim2.new(1, -72, 0, 24)
	local distance =
		Theme.label(box, "", { size = 14, bold = true, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Right })
	distance.Position = UDim2.new(1, -62, 0, 4)
	distance.Size = UDim2.fromOffset(52, 24)
	hint.Position = UDim2.fromOffset(10, 28)
	hint.Size = UDim2.new(1, -20, 0, 30)
	hint.TextScaled = true -- shrinks a little on a small phone, where the text would need a third line
	-- Every frame, not on TextBounds changing: a font that loads under the menu changes it with no signal.
	RunService.RenderStepped:Connect(place)
	panel, titleLabel, hintLabel, distanceLabel = box, title, hint, distance
	place()
end

local function glowPart(size: Vector3, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Theme.GOLD
	part.Size = size
	part.Shape = shape or Enum.PartType.Ball
	part.Transparency = 1
	return part
end

local function buildLight()
	local group = Instance.new("Folder")
	group.Name = "GuidingLight"
	group.Parent = workspace
	for i = 1, MOTES do
		local mote = glowPart(Vector3.new(0.7, 0.7, 0.7))
		mote.Name = "Mote" .. i
		mote.Parent = group
		motes[i] = mote
	end
	local beam = glowPart(Vector3.new(1.2, PILLAR_HEIGHT, 1.2), Enum.PartType.Block)
	beam.Name = "Pillar"
	beam.Parent = group
	pillar = beam
	folder = group
end

-- Ground under the target, found with a downward ray once the area has streamed in.
local function groundAt(flat: Vector2): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = {}
	if folder then
		table.insert(skip, folder)
	end
	if player.Character then
		table.insert(skip, player.Character)
	end
	params.FilterDescendantsInstances = skip
	local hit = workspace:Raycast(Vector3.new(flat.X, 800, flat.Y), Vector3.new(0, -1600, 0), params)
	return if hit then hit.Position else nil
end

local function update()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local n = if player:GetAttribute("ForgeHint") then 0 else step() -- 0: a new player's first errand, the forge
	local point = if n == 0 then FORGE else HubLayout.STORY[n]
	if not folder or not root or not root:IsA("BasePart") or not point then
		for _, part in motes do
			part.Transparency = 1
		end
		if pillar then
			pillar.Transparency = 1
		end
		showDistance(nil)
		return
	end
	if targetStep ~= n or not targetGround then
		targetStep = n
		targetGround = groundAt(point)
	end
	local ground = targetGround or Vector3.new(point.X, root.Position.Y, point.Y)
	local offset = Vector3.new(ground.X - root.Position.X, 0, ground.Z - root.Position.Z)
	local dist = offset.Magnitude
	showDistance(dist)
	if dist < ARRIVED or CaveLayout.gloomAt(root.Position) > 0 then -- in a cave the straight way there is a wall
		for _, part in motes do
			part.Transparency = 1
		end
		if pillar then
			pillar.Transparency = 1
		end
		return
	end
	local dir = offset.Unit
	if n == 0 then -- along the way, not straight through the gatehouse wall
		local ahead = CapitalLayout.ahead(FORGE_WAY, Vector2.new(root.Position.X, root.Position.Z), REACH)
		dir = Vector3.new(ahead.X - root.Position.X, 0, ahead.Y - root.Position.Z).Unit
	end
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local t = os.clock()
	for i, mote in motes do
		local along = (t * 7 + i * (REACH / MOTES)) % REACH
		local d = math.min(along + 4, dist - ARRIVED)
		local bob = math.sin(t * 2.2 + i * 1.7)
		mote.Position = root.Position + dir * d + side * (bob * 1.6) + Vector3.new(0, 1.5 + bob * 0.9 + along * 0.02, 0)
		local edge = math.min(along, REACH - along) / 8 -- fades in and out along its drift
		mote.Transparency = 1 - math.clamp(edge, 0, 1) * 0.7
	end
	if pillar then
		pillar.Position = ground + Vector3.new(0, PILLAR_HEIGHT / 2, 0)
		pillar.Transparency = 0.85 + 0.1 * math.sin(t * 2) + (1 - math.clamp((dist - ARRIVED) / 30, 0, 1)) * 0.15
	end
end

function StoryQuest.start()
	buildTracker()
	buildLight()
	refresh()
	player:GetAttributeChangedSignal("StoryStep"):Connect(refresh)
	player:GetAttributeChangedSignal("StoryHits"):Connect(refresh)
	player:GetAttributeChangedSignal("CardsAside"):Connect(refresh)
	player:GetAttributeChangedSignal("ForgeHint"):Connect(refresh)
	RunService.RenderStepped:Connect(update)
	Net.onClient("StoryQuest.Done", function(n: any, gold: any)
		local data = if type(n) == "number" then Quest.STEPS[n] else nil
		if data and type(gold) == "number" then
			task.spawn(function() -- step 1 completes under the title screen, which hides every other gui
				while not player:GetAttribute("IntroDone") do
					player:GetAttributeChangedSignal("IntroDone"):Wait()
				end
				Sounds.play("QuestChime")
				Banners.chapter(`Chapter {n} complete`, `{data.title}  +{gold} gold`)
			end)
		end
	end)
end

return StoryQuest
