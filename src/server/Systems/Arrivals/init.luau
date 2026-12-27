--!strict
-- Arrivals server: players take the arrival pads (tag ArrivalPad) in turn, so a wave of joins or respawns spreads out
-- instead of stacking on one pad (docs/spec/HUB.md, "Royal capital pilot"). A first session starts on the hill west of
-- the capital instead (docs/spec/PHASE1.md, "First arrival"): the player attribute FirstArrival is set while it lasts.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local PlayerData = require(script.Parent.PlayerData)

local CAPITAL_AFTER = 60 -- seconds after IntroDone that end a first arrival, if the capital is not reached first
local LONGEST = 600 -- seconds from the save load that end it without an IntroDone (a menu step that failed never sends one)
local HOLD = 60 -- seconds from the save load in which a body may be held on the hill: time for the ground to load
-- z of the players who arrive on the hill together, the middle first: each of these lines runs over the lake's bridge
local LANES = { 6, 9.5, 2.5, 13, -1 }
local RAY_TOP = 400 -- the hill is near y 99; the ray finds the ground under this
local FALLBACK_Y = 99 -- ground height used when the ray finds nothing

local Arrivals = {}

local turn = 0
local hillTurn = 0
local holdEnds: { [Player]: number } = {} -- os.clock() when a first arrival's bodies are no longer held

local function nextPad(player: Player)
	local pads = CollectionService:GetTagged("ArrivalPad")
	if #pads > 0 then
		turn = turn % #pads + 1
		player.RespawnLocation = pads[turn] :: SpawnLocation
	end
end

-- Puts a fresh character on the hill, facing the capital (east). Marks it so only a placed character can end the
-- arrival by standing in the capital: before this it stands on a pad inside it.
local function placeOnHill(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then
		return
	end
	while not character:IsDescendantOf(workspace) do
		character.AncestryChanged:Wait()
	end
	task.wait() -- after the engine has put the character on its spawn
	local at = HubLayout.HILL.at
	hillTurn = hillTurn % #LANES + 1
	local x, z = at.X, at.Y + LANES[hillTurn]
	pcall(player.RequestStreamAroundAsync, player, Vector3.new(x, FALLBACK_Y, z), 5)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(Vector3.new(x, RAY_TOP, z), Vector3.new(0, -RAY_TOP, 0), params)
	local ground = if hit then hit.Position.Y else FALLBACK_Y
	if player.Character ~= character or not player:GetAttribute("FirstArrival") then
		return
	end
	local spot = Vector3.new(x, ground + 3.5, z)
	-- Held until the title screen is over: the client simulates this body and may not have the ground yet, and it would
	-- fall out of the world, over and over. Not for longer than HOLD: IntroDone may never come.
	root.Anchored = true
	character:PivotTo(CFrame.lookAt(spot, spot + Vector3.xAxis))
	character:SetAttribute("OnHill", true)
	task.wait(1) -- a respawn after the title screen waits for the ground too
	local left = (holdEnds[player] or 0) - os.clock()
	if player:GetAttribute("IntroDone") or left <= 0 then
		root.Anchored = false
		return
	end
	local held: RBXScriptConnection
	local function letGo()
		if held.Connected then -- once: something else may have anchored the body since
			held:Disconnect()
			root.Anchored = false
		end
	end
	held = player:GetAttributeChangedSignal("IntroDone"):Connect(letGo)
	task.delay(left, letGo)
end

-- Ends the first arrival: in the capital, CAPITAL_AFTER seconds after the title screen is over, or at LONGEST.
local function watch(player: Player)
	local deadline = os.clock() + LONGEST
	local introDone = false
	while player.Parent == Players and player:GetAttribute("FirstArrival") do
		if not introDone and player:GetAttribute("IntroDone") then
			introDone = true
			deadline = os.clock() + CAPITAL_AFTER
		end
		local character = player.Character
		local inCapital = false
		-- Under the title screen the body stands on the hill, so only a player who has walked here counts.
		if character and character:GetAttribute("OnHill") then
			local at = character:GetPivot().Position
			inCapital = math.abs(at.X) < HubLayout.HALF and math.abs(at.Z) < HubLayout.HALF
		end
		if inCapital or os.clock() >= deadline then
			player:SetAttribute("FirstArrival", nil)
		end
		task.wait(0.5)
	end
end

local function onPlayer(player: Player)
	nextPad(player)
	player.CharacterAdded:Connect(function(character)
		nextPad(player) -- for the respawn after this one
		if player:GetAttribute("FirstArrival") then
			placeOnHill(player, character) -- died before the arrival was over: back to the hill
		end
	end)
end

function Arrivals.start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	-- Only a loaded save says whether this is a first session, so a save that fails to load arrives nowhere new.
	PlayerData.onLoaded(function(player)
		if not PlayerData.isFirstSession(player) then
			return
		end
		holdEnds[player] = os.clock() + HOLD
		player:SetAttribute("FirstArrival", true)
		local character = player.Character
		if character then
			task.spawn(placeOnHill, player, character)
		end
		watch(player)
		holdEnds[player] = nil
	end)
end

return Arrivals
