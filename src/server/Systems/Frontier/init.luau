--!strict
-- Frontier server: locked regions are sealed off for regular players, admins bypass (docs/MVP-SPEC.md, Frontier).
local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Rules = require(ReplicatedStorage.Shared.Frontier)
local WorldEraConfig = require(ReplicatedStorage.Shared.WorldEraConfig)
local Admins = require(script.Parent.Parent.Admins)

local SEAL_GROUP = "FrontierSeal"
local DEV_GROUP = "DevCharacter"
local RESPAWN_LIFT = 3 -- studs above the last good spot
local TOUCH = 10 -- flat studs from a locked border at which a root stands against its wall (half 12 thick + the root)
local FALLBACK_SPAWN = Vector3.new(0, 24, 19) -- the hub lawn by the gazebo, used only if the hub waystone is missing

local lastGood: { [Player]: CFrame } = {}
local lastBlockedAt: { [Player]: number } = {}
local atWall: { [Player]: boolean } = {} -- touching a locked border wall since the last check
local bodyless: { [Player]: Model } = {} -- the character that had no root part at the last check
local settled: { [Player]: Model } = {} -- the character that needs no rescue: it died, or its rescue has begun

local function debugOpen(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("DebugFrontierOpen") == true -- a saved attribute never opens live servers
end

-- Asked on every use. In Studio nobody bypasses, because playtests must meet the barriers.
local function isBypass(player: Player): boolean
	return not RunService:IsStudio() and Admins.has(player)
end

local function setGroup(root: Instance, group: string)
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = group
		end
	end
end

local function hubSpawn(): Vector3
	for _, stone in CollectionService:GetTagged("Waystone") do
		local landing = stone:GetAttribute("Landing")
		if stone:GetAttribute("Hub") == true and typeof(landing) == "Vector3" then
			return landing
		end
	end
	return FALLBACK_SPAWN
end

local function updateSeal(seal: Instance)
	local id = seal:GetAttribute("Region")
	if not seal:IsA("BasePart") or type(id) ~= "string" then
		return
	end
	seal.CollisionGroup = SEAL_GROUP
	local open = debugOpen()
	for _, region in Rules.REGIONS do
		if region.id == id and Rules.isOpen(region, Rules.CURRENT_WEEK) then
			open = true
		end
	end
	seal.CanCollide = not open
	-- an open region's wall goes; a sealed one keeps the look it was built with
	local built = seal:GetAttribute("BuiltTransparency")
	if type(built) ~= "number" then
		built = seal.Transparency
		seal:SetAttribute("BuiltTransparency", built)
	end
	seal.Transparency = if open then 1 else built :: number
end

local function watchPlayer(player: Player)
	local bypass = isBypass(player)
	player:SetAttribute("FrontierBypass", bypass) -- a hint for the client's haze; no check here reads it
	if not bypass then
		return
	end
	local function onCharacter(character: Model)
		setGroup(character, DEV_GROUP)
		character.DescendantAdded:Connect(function(part)
			if part:IsA("BasePart") then
				part.CollisionGroup = DEV_GROUP
			end
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

-- Set by MemoryBook (which requires this system, so this one cannot require it back).
local Frontier = {}
Frontier.onBlocked = nil :: ((Player, string, string) -> ())?

local function blocked(player: Player, region: Rules.Region)
	local now = os.clock()
	if now - (lastBlockedAt[player] or -math.huge) >= Rules.BLOCKED_COOLDOWN then
		lastBlockedAt[player] = now
		Net.fire("Frontier.Blocked", player, region.id)
		if Frontier.onBlocked then
			Frontier.onBlocked(player, region.id, region.name)
		end
	end
end

local function check(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	if root.Position.Y >= Rules.SKY_Y then
		if humanoid.FloorMaterial ~= Enum.Material.Air then
			lastGood[player] = root.CFrame -- a standing spot only, so a fall from the sky returns onto the island
		end
		return
	end
	local region = Rules.regionAt(root.Position.X, root.Position.Z)
	if debugOpen() then
		lastGood[player] = root.CFrame
		return
	end
	if Rules.isOpen(region, Rules.CURRENT_WEEK) then
		lastGood[player] = root.CFrame
		-- the walls stand on the border itself, so a walker never crosses it: touching the wall counts as blocked
		local distance, near = Rules.lockedEdge(root.Position.X, root.Position.Z, Rules.CURRENT_WEEK)
		local touching = near ~= nil and distance <= TOUCH
		if touching and not atWall[player] and near then
			blocked(player, near) -- once per walk up to the wall, not every cooldown while leaning on it
		end
		atWall[player] = touching
		return
	end
	local back = lastGood[player]
	local lift = Vector3.new(0, RESPAWN_LIFT, 0) -- Landing is the floor point; the root goes above it
	local target = if back then back + lift else CFrame.new(hubSpawn() + lift)
	character:PivotTo(target)
	root.AssemblyLinearVelocity = Vector3.zero
	blocked(player, region)
end

-- A fall out of the world destroys the body at workspace.FallenPartsDestroyHeight, but a Humanoid with RequiresNeck off
-- never dies of it, not even at Health 0, so the engine never respawns the player. Two checks in a row without a root
-- part mean that, and a new character starts at the usual spawn. A body that already died is left to the engine.
local function rescue(player: Player)
	local character = player.Character
	if not character or character == settled[player] or character:FindFirstChild("HumanoidRootPart") then
		bodyless[player] = nil
	elseif bodyless[player] == character then
		settled[player] = character
		task.spawn(function() -- the load yields; the other players' checks must not wait
			local ok, problem = pcall(player.LoadCharacterAsync, player)
			if not ok and player.Parent then
				settled[player] = nil -- tried again at the next checks
				warn(`[Frontier] No new character for {player.Name} after a fall: {problem}`)
			end
		end)
	else
		bodyless[player] = character
	end
end

local function watchDeath(player: Player)
	local function onCharacter(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Once(function()
				if player.Parent then
					settled[player] = character
				end
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

-- True when progress may be credited at this spot: an open region, an admin who bypasses the seals, or the Studio
-- debug switch. Systems that credit by position ask this, so a character teleported into a sealed region earns
-- nothing in the second before check() sends it back.
function Frontier.allows(player: Player, position: Vector3): boolean
	return isBypass(player)
		or debugOpen()
		or position.Y >= Rules.SKY_Y
		or Rules.isOpen(Rules.regionAt(position.X, position.Z), Rules.CURRENT_WEEK)
end

function Frontier.start()
	workspace:SetAttribute("EraWeek", Rules.CURRENT_WEEK)
	workspace:SetAttribute("CyberisationRate", WorldEraConfig.rateFor(Rules.CURRENT_WEEK))
	Net.declare("Frontier.Blocked")
	PhysicsService:RegisterCollisionGroup(SEAL_GROUP)
	if not PhysicsService:IsCollisionGroupRegistered(DEV_GROUP) then -- PlayerCollision may have been first
		PhysicsService:RegisterCollisionGroup(DEV_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(SEAL_GROUP, DEV_GROUP, false)

	for _, seal in CollectionService:GetTagged("FrontierSeal") do
		updateSeal(seal)
	end
	CollectionService:GetInstanceAddedSignal("FrontierSeal"):Connect(updateSeal)
	workspace:GetAttributeChangedSignal("DebugFrontierOpen"):Connect(function()
		for _, seal in CollectionService:GetTagged("FrontierSeal") do
			updateSeal(seal)
		end
	end)

	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerAdded:Connect(watchDeath)
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
		watchDeath(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastGood[player] = nil
		lastBlockedAt[player] = nil
		atWall[player] = nil
		bodyless[player] = nil
		settled[player] = nil
	end)

	while true do
		task.wait(Rules.CHECK_PERIOD)
		for _, player in Players:GetPlayers() do
			rescue(player)
			if not isBypass(player) then
				check(player)
			end
		end
	end
end

return Frontier
