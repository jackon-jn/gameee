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
local SPACING = 6 -- studs between players who arrive on the hill together
local RAY_TOP = 400 -- the hill is near y 99; the ray finds the ground under this
local FALLBACK_Y = 99 -- ground height used when the ray finds nothing

local Arrivals = {}

local turn = 0
local hillTurn = 0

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
	hillTurn = hillTurn % 5 + 1
	local x, z = at.X, at.Y + (hillTurn - 3) * SPACING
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
	-- Held until the title screen is over: the client simulates this body and may not have the ground yet, and a body
	-- that falls out of the world there never respawns.
	root.Anchored = true
	character:PivotTo(CFrame.lookAt(spot, spot + Vector3.xAxis))
	character:SetAttribute("OnHill", true)
	while player.Parent == Players and not player:GetAttribute("IntroDone") do
		task.wait(0.5)
	end
	task.wait(1) -- a respawn after the title screen: the same wait for the ground
	root.Anchored = false
end

-- Ends the first arrival: in the capital, or CAPITAL_AFTER seconds after the title screen is over.
local function watch(player: Player)
	local deadline: number? = nil
	while player.Parent == Players and player:GetAttribute("FirstArrival") do
		if not deadline and player:GetAttribute("IntroDone") then
			deadline = os.clock() + CAPITAL_AFTER
		end
		local character = player.Character
		local inCapital = false
		-- Not before the title screen is over: an earlier end takes the reveal away from a player who has not seen it.
		if deadline and character and character:GetAttribute("OnHill") then
			local at = character:GetPivot().Position
			inCapital = math.abs(at.X) < HubLayout.HALF and math.abs(at.Z) < HubLayout.HALF
		end
		if inCapital or (deadline and os.clock() >= deadline) then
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
		player:SetAttribute("FirstArrival", true)
		local character = player.Character
		if character then
			task.spawn(placeOnHill, player, character)
		end
		watch(player)
	end)
end

return Arrivals
