--!strict
-- The rune stag, server half: "Mount.Call" sets a called stag down beside its owner or sends a waiting one away, and
-- "Mount.Ride" (or the owner's prompt on it) gets on and off. A waiting stag is an invisible anchored part tagged
-- "Mount" (attribute Owner); a rider has the Player attribute "Riding". Clients draw both and the rider's own client
-- moves the character, as in surfing. Contract: docs/MVP-SPEC.md "Mount".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local Weapons = require(ReplicatedStorage.Shared.Weapons)

local TAG = "Mount"
local GROUND_UP = 4 -- studs above the root where the look for ground starts: a slope, not a roof or the floor above
local CALL_DOWN = 9 -- studs below the root: lower ground is out of the prompt's reach
local LEAVE_DOWN = 24 -- the same for a rider getting off, who may be in the middle of a jump
local TICK = 1 -- seconds between looks at the leash and the wait
local FOLLOW = 0.25 -- seconds between looks at where a rider is

type Stag = { part: Part, leavesAt: number }

local Mount = {}

local stags: { [Player]: Stag } = {} -- waiting ones only
local nextCall: { [Player]: number } = {} -- os.clock before which a call is ignored
local lastAt: { [Player]: Vector3 } = {} -- where a rider was last seen riding
local ridden: { [Player]: Stag } = {} -- the stag each rider got on, which tells one ride from the next
local charConns: { [Player]: { RBXScriptConnection } } = {}
local folder: Folder

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The player's root when they may call a stag or get on one: it is unlocked and they are free to ride.
local function ready(player: Player): BasePart?
	local char, root = player.Character, rootOf(player)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if
		not char
		or not hum
		or hum.Health <= 0
		or hum.Sit
		or hum:GetState() == Enum.HumanoidStateType.Swimming
		or char:GetAttribute("Ragdolled") ~= nil
		or player:GetAttribute("MountUnlocked") ~= true
		or player:GetAttribute("Surfing") ~= nil
		or player:GetAttribute("Riding") == true
	then
		return nil
	end
	return root
end

local function flatLook(root: BasePart): Vector3
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
end

local function solidParams(): RaycastParams
	local chars: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = chars
	params.RespectCanCollide = true
	params.IgnoreWater = true
	return params
end

-- Dry ground a stag can stand on under `at` (from GROUND_UP above it to `down` below it), or nil.
local function groundUnder(at: Vector3, down: number, params: RaycastParams): Vector3?
	local from = at + Vector3.new(0, GROUND_UP, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -(GROUND_UP + down), 0), params)
	if not hit or hit.Normal.Y < MountConfig.STEEP then
		return nil
	end
	local water = RaycastParams.new()
	water.FilterType = Enum.RaycastFilterType.Include
	water.FilterDescendantsInstances = { workspace.Terrain }
	local wet = workspace:Raycast(from, hit.Position - from, water)
	return if wet and wet.Material == Enum.Material.Water then nil else hit.Position
end

local function dismiss(player: Player)
	local stag = stags[player]
	if stag then
		stags[player] = nil
		stag.part:Destroy()
	end
end

-- True once something else than the stag took the rider off the way.
local function moved(player: Player, root: BasePart): boolean
	return (root.Position - (lastAt[player] or root.Position)).Magnitude > SurfConfig.TELEPORT_JUMP
end

local ride: (player: Player) -> ()

-- Sets a waiting stag down on `ground`. It leaves by itself after WAIT_TIME or once its owner is past the leash.
local function place(player: Player, ground: Vector3, look: Vector3)
	dismiss(player)
	local at = ground + Vector3.new(0, MountConfig.SEAT_HEIGHT, 0) -- where the rider's root will be
	local part = Instance.new("Part")
	part.Name = "WaitingStag"
	part.Size = Vector3.one
	part.CFrame = CFrame.lookAlong(at, look)
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part:SetAttribute("Owner", player.UserId)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ride"
	prompt.ObjectText = "Rune stag"
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonR1 -- the usual X would also start sword surfing, which refuses the ride
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = MountConfig.RIDE_RANGE
	prompt.Triggered:Connect(function(who)
		if who == player then
			ride(player)
		end
	end)
	prompt.Parent = part

	part:AddTag(TAG)
	part.Parent = folder
	local stag: Stag = { part = part, leavesAt = os.clock() + MountConfig.WAIT_TIME }
	stags[player] = stag
	task.spawn(function()
		while stags[player] == stag do
			local root = rootOf(player)
			local strayed = root ~= nil and (root.Position - at).Magnitude > MountConfig.LEASH
			if strayed or os.clock() >= stag.leavesAt then
				dismiss(player)
				return
			end
			task.wait(TICK)
		end
	end)
end

function ride(player: Player)
	local stag, root = stags[player], ready(player)
	if stag and root and (root.Position - stag.part.Position).Magnitude <= MountConfig.SERVER_RANGE then
		dismiss(player)
		player:SetAttribute("Riding", true)
		lastAt[player] = stag.part.Position
		ridden[player] = stag
		task.spawn(function()
			while
				ridden[player] == stag -- not an earlier ride's loop
				and player:GetAttribute("Riding") == true
				and root:IsDescendantOf(workspace)
				and not moved(player, root)
			do
				lastAt[player] = root.Position
				task.wait(FOLLOW)
			end
		end)
	end
end

-- Ends the ride. The stag waits where the rider got off, if it can stand there. It stays behind when the rider was
-- moved away (a waystone, a portal, the Watch): it would stand inside them.
local function getOff(player: Player)
	if player:GetAttribute("Riding") ~= true then
		return
	end
	player:SetAttribute("Riding", nil)
	local root = rootOf(player)
	if not root or moved(player, root) then
		return
	end
	local ground = groundUnder(root.Position, LEAVE_DOWN, solidParams())
	if ground then
		place(player, ground, flatLook(root))
	end
end

local function call(player: Player)
	local root = ready(player)
	local now = os.clock()
	if not root or now < (nextCall[player] or 0) then
		return
	end
	nextCall[player] = now + MountConfig.CALL_COOLDOWN
	local waiting = stags[player]
	if waiting and (root.Position - waiting.part.Position).Magnitude <= MountConfig.SERVER_RANGE then
		dismiss(player) -- one further off comes to the player's side instead
		return
	end
	local look, params = flatLook(root), solidParams()
	for _, side in { 1, -1 } do -- the right side first
		local aside = Vector3.new(-look.Z, 0, look.X) * side * MountConfig.CALL_AHEAD
		local wall = workspace:Raycast(root.Position, aside, params)
		if not wall or wall.Normal.Y >= MountConfig.STEEP then
			local ground = groundUnder(root.Position + aside, CALL_DOWN, params)
			if ground then
				place(player, ground, look)
				return
			end
		end
	end
end

local function disconnect(player: Player)
	local conns = charConns[player]
	if conns then
		charConns[player] = nil
		for _, c in conns do
			c:Disconnect()
		end
	end
end

local function bindCharacter(player: Player, char: Model)
	disconnect(player)
	player:SetAttribute("Riding", nil)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	charConns[player] = {
		hum.Died:Connect(function()
			player:SetAttribute("Riding", nil)
		end),
		char:GetAttributeChangedSignal("Ragdolled"):Connect(function()
			if char:GetAttribute("Ragdolled") ~= nil then
				getOff(player)
			end
		end),
		-- Combat writes "weapon|step|seq" at each blow and skill. A click with bare hands is not a drawn weapon's blow.
		char:GetAttributeChangedSignal("Attack"):Connect(function()
			local blow = char:GetAttribute("Attack")
			local weapon = if type(blow) == "string" then Weapons.DATA[string.split(blow, "|")[1]] else nil
			if weapon and not weapon.bare then
				getOff(player)
			end
		end),
	}
end

local function track(player: Player)
	player:GetAttributeChangedSignal("Surfing"):Connect(function() -- one ride at a time
		if player:GetAttribute("Surfing") ~= nil then
			getOff(player)
		end
	end)
	player.CharacterAdded:Connect(function(char)
		bindCharacter(player, char)
	end)
	if player.Character then
		bindCharacter(player, player.Character)
	end
end

function Mount.start()
	folder = Instance.new("Folder")
	folder.Name = "WaitingStags"
	folder.Parent = workspace

	Net.on("Mount.Call", {
		perSecond = 2,
		check = function(_, ...)
			return select("#", ...) == 0
		end,
	}, call)
	Net.on("Mount.Ride", {
		perSecond = 4,
		check = function(_, on)
			return type(on) == "boolean"
		end,
	}, function(player: Player, on: boolean)
		if on then
			ride(player)
		else
			getOff(player)
		end
	end)

	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		disconnect(player)
		ridden[player] = nil
		dismiss(player)
		nextCall[player] = nil
		lastAt[player] = nil
	end)
end

return Mount
