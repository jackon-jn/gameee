--!strict
-- Exploration (server): Memory Shards, the ink-stain a death spills, the story ranking (./Story) and the leaderboards
-- of both (docs/MVP-SPEC.md, "Chronicle"). Saved key "Exploration" = { shards, story, ink = { x, y, z, n }? }. Clients
-- send nothing; they only draw.
local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Rank = require(ReplicatedStorage.Shared.ChronicleRank)
local Rules = require(ReplicatedStorage.Shared.Exploration)
local Admins = require(script.Parent.Parent.Admins)
local PlayerData = require(script.Parent.PlayerData)
local Story = require(script.Story)

local BOARD_FACE = Enum.NormalId.Back -- the tablet stands with its frame and rune on +Z
local GROUND_TICK = 1 -- seconds between samples of each player's last grounded spot
local STAIN_FOLDER = "InkStains"
local TEXT = Color3.fromRGB(232, 222, 196)
local TITLE = Color3.fromRGB(201, 164, 92)

type Row = { name: string, shards: number }

local Exploration = {}

PlayerData.register("Exploration", { shards = 0, story = 0 })
Net.declare("Exploration.Shards")
Net.declare("Chronicle.Line")

local grounded: { [Player]: Vector3 } = {}
local stains: { [Player]: BasePart } = {}
local lastSaved: { [Player]: number } = {}
local names: { [number]: string } = {}
local globalRows: { Row }? = nil
local store: OrderedDataStore? = nil
local storyStore: OrderedDataStore? = nil
local storyPage = false -- the tablets show their story list, not their shards

local function save(player: Player): any?
	local data = PlayerData.get(player)
	return if data then data.Exploration else nil
end

local function stainPosition(ink: any): Vector3?
	return if ink then Vector3.new(ink.x, ink.y, ink.z) else nil
end

local function send(player: Player)
	local mine = save(player)
	if mine then
		Net.fire("Exploration.Shards", player, mine.shards, stainPosition(mine.ink))
		local stats = player:FindFirstChild("leaderstats")
		local value = if stats then stats:FindFirstChild("Shards") else nil
		if value and value:IsA("IntValue") then
			value.Value = mine.shards
		end
	end
end

-- One board's rows: this server's players by shards.
local function hereRows(): { Row }
	local rows: { Row } = {}
	for _, player in Players:GetPlayers() do
		local mine = save(player)
		if mine and not Admins.has(player) then
			table.insert(rows, { name = player.DisplayName, shards = mine.shards })
		end
	end
	table.sort(rows, function(a, b)
		return a.shards > b.shards
	end)
	return rows
end

local function buildGui(face: BasePart): Frame
	local gui = face:FindFirstChild("BoardGui") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		gui = g
		g.Name = "BoardGui"
		g.Face = BOARD_FACE
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.LightInfluence = 0
		g.Parent = face
		local frame = Instance.new("Frame")
		frame.Name = "Body"
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundTransparency = 1
		frame.Parent = g
		for i = 0, Rules.BOARD_SIZE do
			local label = Instance.new("TextLabel")
			label.Name = if i == 0 then "Title" else "Row" .. i
			label.Size = UDim2.fromScale(0.9, 0.8 / Rules.BOARD_SIZE)
			label.Position = UDim2.fromScale(0.05, if i == 0 then 0.03 else 0.12 + (i - 1) * 0.085)
			if i == 0 then
				label.Size = UDim2.fromScale(0.9, 0.08)
			end
			label.BackgroundTransparency = 1
			label.Font = if i == 0 then Enum.Font.Garamond else Enum.Font.Merriweather -- the Theme families (Theme is client-only)
			label.TextColor3 = if i == 0 then TITLE else TEXT
			label.TextScaled = true
			label.TextXAlignment = if i == 0 then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			label.Text = ""
			label.Parent = frame
		end
	end
	return (gui :: SurfaceGui):FindFirstChild("Body") :: Frame
end

local function shardLines(rows: { Row }): { string }
	local lines: { string } = {}
	for i, row in rows do
		table.insert(lines, `{i}. {row.name}  -  {row.shards}`)
	end
	return lines
end

local function storyLines(rows: { Rank.Row }?): { string }
	if not rows then
		return { "Not available right now" }
	elseif #rows == 0 then
		return { "Nobody yet" }
	end
	local lines: { string } = {}
	for i, row in rows do
		table.insert(lines, `{i}. {row.name}  -  {row.points}`)
	end
	return lines
end

local function render(board: Model)
	local face = board.PrimaryPart
	local kind = board:GetAttribute("Board")
	if not face or (kind ~= "Shards" and kind ~= "ShardsHere") then
		return
	end
	local everywhere = kind == "Shards"
	local lines: { string }, title: string
	if storyPage then
		lines = storyLines(if everywhere then Story.allTime() else Story.today())
		title = if everywhere then "Story points, all time" else "Story points today"
	elseif everywhere and globalRows then
		lines, title = shardLines(globalRows), "Memory Shards"
	else
		lines, title = shardLines(hereRows()), "This realm"
	end
	local body = buildGui(face)
	local head = body:FindFirstChild("Title") :: TextLabel
	head.Text = title
	for i = 1, Rules.BOARD_SIZE do
		local label = body:FindFirstChild("Row" .. i) :: TextLabel
		label.Text = lines[i] or ""
	end
end

local function renderAll()
	for _, board in CollectionService:GetTagged("Leaderboard") do
		if board:IsA("Model") then
			render(board)
		end
	end
end

local function nameOf(userId: number): string
	if not names[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		names[userId] = if ok then name else "Unknown"
	end
	return names[userId]
end

local function refreshGlobal()
	local ds = store
	if not ds then
		return
	end
	local ok, page = pcall(function()
		return ds:GetSortedAsync(false, Rules.BOARD_SIZE):GetCurrentPage()
	end)
	if ok then
		local rows: { Row } = {}
		for _, item in page do
			table.insert(rows, { name = nameOf(tonumber(item.key) or 0), shards = item.value })
		end
		globalRows = rows
	else
		globalRows = nil
	end
	renderAll()
end

local function saveScore(player: Player)
	local ds, mine = store, save(player)
	-- what an admin command brings stays out of the ranking
	if ds and mine and lastSaved[player] ~= mine.shards and not Admins.has(player) then
		local n = mine.shards
		-- mark saved only on success, so a failed or skipped write is retried (next tick or next join)
		if pcall(ds.SetAsync, ds, tostring(player.UserId), n) and player.Parent then
			lastSaved[player] = n
		end
	end
end

local function folder(): Instance
	local f = workspace:FindFirstChild(STAIN_FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = STAIN_FOLDER
		f.Parent = workspace
	end
	return f
end

local function clearStain(player: Player)
	local part = stains[player]
	stains[player] = nil
	if part then
		part:Destroy()
	end
end

local function buildStain(player: Player, at: Vector3, n: number)
	clearStain(player)
	local part = Instance.new("Part")
	part.Name = "InkStain"
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(0.2, 7, 7)
	part.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2) -- a cylinder's axis is X; lay it flat
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = Color3.fromRGB(10, 8, 14)
	part.Transparency = 0.15
	part:SetAttribute("OwnerId", player.UserId)
	part:SetAttribute("Shards", n)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(40, 30, 70)
	light.Brightness = 0.6
	light.Range = 8
	light.Parent = part
	CollectionService:AddTag(part, "InkStain")
	part.Parent = folder()
	stains[player] = part
end

local function root(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local part = character and character:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part else nil, humanoid
end

-- The floor point under the root (R6 legs are 2 studs, like Lava's feet).
local function feet(part: BasePart, humanoid: Humanoid): Vector3
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	return part.Position - Vector3.new(0, legs + part.Size.Y / 2 - 0.1, 0)
end

local function died(player: Player)
	local mine = save(player)
	if not mine then
		return
	end
	if mine.ink then
		mine.ink = nil
		clearStain(player)
		Net.fire("Chronicle.Line", player, "inkLost")
	end
	local spill = Rules.spill(mine.shards)
	if spill > 0 then
		local part, humanoid = root(player)
		local at = grounded[player] or (if part and humanoid then feet(part, humanoid) else nil)
		if at and at.Magnitude < 1e5 then -- false for NaN/inf: one bad number fails the whole profile write
			mine.shards -= spill
			mine.ink = { x = at.X, y = at.Y, z = at.Z, n = spill }
			buildStain(player, at, spill)
			Net.fire("Chronicle.Line", player, "inkDropped")
		end
	end
	send(player)
	renderAll()
end

local function watchCharacter(player: Player, character: Model)
	grounded[player] = nil
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Once(function()
			died(player)
		end)
	end
end

-- Adds shards for a new Memory Book entry (called only by the MemoryBook server system).
function Exploration.grant(player: Player, id: string)
	local mine, n = save(player), Rules.forEntry(id)
	if mine and n > 0 then
		mine.shards += n
		send(player)
		renderAll()
	end
end

-- The book wrote a note: its story points (called only by the Chronicle server system). Never yields.
Exploration.wrote = Story.add

function Exploration.start()
	local ok, ds, storyDs = pcall(function()
		local name = (if RunService:IsStudio() then "MemoryShards_Studio_" else "MemoryShards_") .. game.PlaceId
		return DataStoreService:GetOrderedDataStore(name), DataStoreService:GetOrderedDataStore(name, "Story")
	end)
	if ok then
		store, storyStore = ds, storyDs
	end

	PlayerData.onLoaded(function(player, data)
		Story.loaded(player, data.Exploration)
		local stats = Instance.new("Folder")
		stats.Name = "leaderstats"
		local value = Instance.new("IntValue")
		value.Name = "Shards"
		value.Parent = stats
		stats.Parent = player
		local ink = data.Exploration.ink
		if ink then
			buildStain(player, stainPosition(ink) :: Vector3, ink.n)
		end
		send(player)
		renderAll()
	end)
	local function track(player: Player)
		player.CharacterAdded:Connect(function(character)
			watchCharacter(player, character)
		end)
		if player.Character then
			task.spawn(watchCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		if storyStore then
			task.spawn(Story.write, storyStore, player)
		end
		saveScore(player)
		clearStain(player)
		grounded[player] = nil
		lastSaved[player] = nil
		task.defer(renderAll)
	end)

	CollectionService:GetInstanceAddedSignal("Leaderboard"):Connect(function(inst)
		if inst:IsA("Model") then
			render(inst)
		end
	end)
	renderAll()

	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local part, humanoid = root(player)
				if part and humanoid and humanoid.Health > 0 and humanoid.FloorMaterial ~= Enum.Material.Air then
					grounded[player] = feet(part, humanoid)
				end
			end
			task.wait(GROUND_TICK)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Rules.INK_TICK)
			for _, player in Players:GetPlayers() do
				-- one player's error must not stop stain recovery for the whole server
				local recovered, err = pcall(function()
					local mine = save(player)
					local part, humanoid = root(player)
					if mine and mine.ink and part and humanoid and humanoid.Health > 0 then
						local at = stainPosition(mine.ink) :: Vector3
						if (part.Position - at).Magnitude <= Rules.INK_RANGE then
							local n = mine.ink.n
							mine.shards += n
							mine.ink = nil
							clearStain(player)
							send(player)
							Net.fire("Chronicle.Line", player, "inkRecovered", tostring(n))
							renderAll()
						end
					end
				end)
				if not recovered then
					warn(`[Exploration] stain recovery for {player.Name}: {err}`)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Rules.SAVE_SCORE_EVERY)
			for _, player in Players:GetPlayers() do
				saveScore(player)
				if storyStore then
					Story.write(storyStore, player)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			refreshGlobal()
			if storyStore then
				Story.refresh(storyStore)
			end
			task.wait(Rules.BOARD_REFRESH)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Rank.BOARD_TURN)
			storyPage = not storyPage
			Story.turnDay()
			renderAll()
		end
	end)
end

return Exploration
