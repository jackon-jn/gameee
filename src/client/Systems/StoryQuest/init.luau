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
local SOFT = "rbxasset://textures/glow.png" -- built-in soft round dot, as the surf glints use
local GLOW_SIZE = 1.4 -- studs across the image; its soft falloff leaves a core of about 0.6
local NEAR_GONE, NEAR_FULL = 5, 9 -- studs from the camera: a mote is gone at the first and whole at the second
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
type Mote = { part: Part, glow: ImageLabel, tail: Trail, along: number }
local motes: { Mote } = {}
local pillar: Part? = nil
local pillarBeam: Beam? = nil
local targetStep = 0
local FORGE = HubLayout.FORGE
local FORGE_WAY = table.clone(CapitalLayout.LANES.toStreet) -- from the gatehouse, through the market gate, to the forge
for i = 2, #CapitalLayout.LANES.street do -- its first point is the last one of toStreet
	local p = CapitalLayout.LANES.street[i]
	if p.X > FORGE.X then
		table.insert(FORGE_WAY, p)
	end
end
table.insert(FORGE_WAY, FORGE)
local targetGround: Vector3? = nil
local nextRay = 0
local nextPlace = 0
local placeCard = function() end -- set by buildTracker
local frames: RBXScriptConnection? = nil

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
		hintLabel.Text = if data.goal and type(hits) == "number"
			then `{data.hint} ({math.min(hits, data.goal)}/{data.goal})`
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
	hint:GetPropertyChangedSignal("TextBounds"):Connect(place)
	placeCard = place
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

-- Each mote is an invisible anchor part drawn as a soft gold glow (a billboard) with a short trail behind it.
local function buildLight()
	local group = Instance.new("Folder")
	group.Name = "GuidingLight"
	group.Parent = workspace
	for i = 1, MOTES do
		local mote = glowPart(Vector3.new(0.7, 0.7, 0.7))
		mote.Name = "Mote" .. i
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(GLOW_SIZE, GLOW_SIZE) -- studs
		gui.LightInfluence = 0
		gui.Parent = mote
		local glow = Instance.new("ImageLabel")
		glow.BackgroundTransparency = 1
		glow.Size = UDim2.fromScale(1, 1)
		glow.Image = SOFT
		glow.ImageColor3 = Theme.GOLD
		glow.ImageTransparency = 1
		glow.Parent = gui
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, 0.25, 0), Vector3.new(0, -0.25, 0)
		a0.Parent, a1.Parent = mote, mote
		local tail = Instance.new("Trail")
		tail.Attachment0, tail.Attachment1 = a0, a1
		tail.Lifetime = 0.35
		tail.FaceCamera = true
		tail.LightEmission = 1
		tail.Color = ColorSequence.new(Theme.GOLD)
		tail.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
		tail.Enabled = false
		tail.Parent = mote
		mote.Parent = group
		motes[i] = { part = mote, glow = glow, tail = tail, along = 0 }
	end
	-- The pillar's anchor part stays invisible; a camera-facing beam with a soft image is what is drawn.
	local anchor = glowPart(Vector3.new(1.2, PILLAR_HEIGHT, 1.2), Enum.PartType.Block)
	anchor.Name = "Pillar"
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, PILLAR_HEIGHT / 2, 0), Vector3.new(0, -PILLAR_HEIGHT / 2, 0)
	top.Parent, bottom.Parent = anchor, anchor
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = bottom, top
	beam.Texture = SOFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = 3, 3
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(Theme.GOLD)
	beam.Transparency = NumberSequence.new(0.8)
	beam.Enabled = false
	beam.Parent = anchor
	anchor.Parent = group
	pillar, pillarBeam = anchor, beam
	folder = group
end

local lit = false -- the guiding light stands somewhere
local pillarShade = -1

local function hideLight()
	lit = false
	for _, m in motes do
		m.glow.ImageTransparency = 1
		m.tail.Enabled = false
	end
	if pillarBeam then
		pillarBeam.Enabled = false
	end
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
	if not point and not lit and shownMetres == -1 then
		if frames then -- the story is over and nothing is left to put out
			frames:Disconnect()
			frames = nil
		end
		return
	end
	if os.clock() >= nextPlace then -- besides TextBounds changing: a font that loads under the menu changes it with no signal
		nextPlace = os.clock() + 0.5
		placeCard()
	end
	if not folder or not root or not root:IsA("BasePart") or not point then
		hideLight()
		showDistance(nil)
		return
	end
	-- once a second while the area is still streaming out of reach, not a 1,600-stud ray every frame
	if targetStep ~= n or (not targetGround and os.clock() >= nextRay) then
		targetStep = n
		nextRay = os.clock() + 1
		targetGround = groundAt(point)
	end
	local ground = targetGround or Vector3.new(point.X, root.Position.Y, point.Y)
	local offset = Vector3.new(ground.X - root.Position.X, 0, ground.Z - root.Position.Z)
	local dist = offset.Magnitude
	showDistance(dist)
	if dist < ARRIVED or CaveLayout.gloomAt(root.Position) > 0 then -- in a cave the straight way there is a wall
		hideLight()
		return
	end
	local dir = offset.Unit
	if n == 0 then -- along the way, not straight through the gatehouse wall
		local ahead = CapitalLayout.ahead(FORGE_WAY, Vector2.new(root.Position.X, root.Position.Z), REACH)
		dir = Vector3.new(ahead.X - root.Position.X, 0, ahead.Y - root.Position.Z).Unit
	end
	lit = true
	local side = Vector3.new(-dir.Z, 0, dir.X)
	local t = os.clock()
	local camPos = workspace.CurrentCamera.CFrame.Position
	for i, mote in motes do
		local along = (t * 7 + i * (REACH / MOTES)) % REACH
		local d = math.min(along + 4, dist - ARRIVED)
		local bob = math.sin(t * 2.2 + i * 1.7)
		local pos = root.Position + dir * d + side * (bob * 1.6) + Vector3.new(0, 1.5 + bob * 0.9 + along * 0.02, 0)
		mote.part.Position = pos
		local edge = math.min(along, REACH - along) / 8 -- fades in and out along its drift
		local near = math.clamp((pos - camPos).Magnitude, NEAR_GONE, NEAR_FULL) -- and out as it comes close to the camera
		local alpha = math.clamp(edge, 0, 1) * 0.75 * (near - NEAR_GONE) / (NEAR_FULL - NEAR_GONE)
		mote.glow.ImageTransparency = 1 - alpha
		mote.tail.Enabled = alpha > 0.05 and along >= mote.along -- not across the jump back to the start of its drift
		mote.along = along
	end
	if pillar and pillarBeam then
		pillar.Position = ground + Vector3.new(0, PILLAR_HEIGHT / 2, 0)
		pillarBeam.Enabled = true
		-- steps of 0.02: a new NumberSequence only when the pulse shows
		local shade = math.floor(
			(0.6 + 0.1 * math.sin(t * 2) + (1 - math.clamp((dist - ARRIVED) / 30, 0, 1)) * 0.3) * 50 + 0.5
		) / 50
		if shade ~= pillarShade then
			pillarShade = shade
			pillarBeam.Transparency = NumberSequence.new(shade)
		end
	end
end

function StoryQuest.start()
	buildTracker()
	buildLight()
	local function retarget()
		refresh()
		frames = frames or RunService.RenderStepped:Connect(update)
	end
	player:GetAttributeChangedSignal("StoryStep"):Connect(retarget)
	player:GetAttributeChangedSignal("StoryHits"):Connect(refresh)
	player:GetAttributeChangedSignal("CardsAside"):Connect(refresh)
	player:GetAttributeChangedSignal("ForgeHint"):Connect(retarget)
	retarget()
	Net.onClient("StoryQuest.Done", function(n: any, gold: any)
		local data = if type(n) == "number" then Quest.STEPS[n] else nil
		if data and type(gold) == "number" then
			task.spawn(function() -- step 1 completes under the title screen, which hides every other gui
				while not player:GetAttribute("IntroDone") do
					player:GetAttributeChangedSignal("IntroDone"):Wait()
				end
				Sounds.play("QuestChime")
				Banners.chapter(`Step {n} of {#Quest.STEPS} complete`, `{data.title}  +{gold} gold`)
			end)
		end
	end)
end

return StoryQuest
