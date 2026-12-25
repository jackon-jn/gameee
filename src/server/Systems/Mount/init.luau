--!strict
-- Mounts, server half: "Mount.Call" sets the player's mount down beside them or sends a waiting one away, and
-- "Mount.Ride" (or the owner's prompt on it) gets on and off. A waiting mount is an invisible anchored part tagged
-- "Mount" (attributes Owner, MountId, MountSkin); a rider has the Player attribute "Riding", and "MountId" and
-- "MountSkin" say on what, or what a call would bring. "Mount.Rear" stamps the attribute "MountRear" for the other
-- clients. In deep water a call brings the sea mount ("SeaMount" names it), elsewhere the chosen land mount. Buying and
-- choosing: Stable.
-- Clients draw both and the rider's own client moves the character, as in surfing, while MountGuard judges where that
-- goes. Contract: docs/MVP-SPEC.md "Mount".
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MountConfig = require(ReplicatedStorage.Shared.MountConfig)
local MountGuard = require(ReplicatedStorage.Shared.MountGuard)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Realms = require(ReplicatedStorage.Shared.Realms)
local Stable = require(script.Stable)
local SurfConfig = require(ReplicatedStorage.Shared.SurfConfig)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local depthAt = require(ReplicatedStorage.Shared.WaterDepth)

local TAG = "Mount"
local GROUND_UP = 4 -- studs above the root where the look for ground starts: a slope, not a roof or the floor above
local CALL_DOWN = 9 -- studs below the root: lower ground is out of the prompt's reach
local LEAVE_DOWN = 24 -- the same for a rider getting off, who may be in the middle of a jump
local TICK = 1 -- seconds between looks at the leash and the wait
local SETTLE = 1 -- seconds until the next look at a rider who was put back: their client hears of it a moment later
local SWELL = 2 -- studs a sea mount's water line may be over the water and still count as in it
local ASTERN = { 0, -8, -16 } -- studs along its way where a sea mount looks for deep water once its rider is off
local HOP = 4 -- studs a mount's hooves may be off the steepest ground and still count as on it

type Waiting = { part: Part, leavesAt: number }

local Mount = {}

local waiting: { [Player]: Waiting } = {} -- called mounts nobody sits on
local nextCall: { [Player]: number } = {} -- os.clock before which a call is ignored
local nextRear: { [Player]: number } = {} -- the same for rearing
local rides: { [Player]: MountGuard.Track } = {} -- each rider's latest ride, which also tells one ride from the next
local charConns: { [Player]: { RBXScriptConnection } } = {}
local folder: Folder
local water = RaycastParams.new()
water.FilterType = Enum.RaycastFilterType.Include
water.FilterDescendantsInstances = { workspace.Terrain }

PlayerData.register("Mounts", { owned = {}, selected = MountConfig.DEFAULT, skins = {} })

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The mount and skin a call brings, at sea or elsewhere, or nil: none unlocked, or the save is not loaded yet.
local function mountOf(player: Player, sea: boolean): (string?, string?)
	local data = PlayerData.get(player)
	if not data then
		return nil, nil
	end
	return MountConfig.chosen(data.Mounts, Stable.granted(player), sea)
end

-- Tells the clients what a call brings now. A rider keeps what they ride.
local function publish(player: Player)
	if player:GetAttribute("Riding") ~= true then
		local id, skin = mountOf(player, false)
		player:SetAttribute("SeaMount", (mountOf(player, true)))
		player:SetAttribute("MountId", id)
		player:SetAttribute("MountSkin", skin)
	end
end

-- The player's root when they are free to call a mount, or a sea mount, or to get on it.
local function ready(player: Player, sea: boolean): BasePart?
	local char, root = player.Character, rootOf(player)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if
		not char
		or not hum
		or hum.Health <= 0
		or hum.Sit
		or (not sea and hum:GetState() == Enum.HumanoidStateType.Swimming)
		or char:GetAttribute("Ragdolled") ~= nil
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

-- Dry ground a mount can stand on under `at` (from GROUND_UP above it to `down` below it), or nil.
local function groundUnder(at: Vector3, down: number, params: RaycastParams): Vector3?
	local from = at + Vector3.new(0, GROUND_UP, 0)
	local hit = workspace:Raycast(from, Vector3.new(0, -(GROUND_UP + down), 0), params)
	if not hit or hit.Normal.Y < MountConfig.STEEP then
		return nil
	end
	local wet = workspace:Raycast(from, hit.Position - from, water)
	return if wet and wet.Material == Enum.Material.Water then nil else hit.Position
end

-- Where the water line of a sea mount goes at `at`: there if that is under water, or on the surface close below. Nil
-- without WATER_DEPTH of water under it.
local function swimsAt(at: Vector3, params: RaycastParams): Vector3?
	local down = Vector3.new(0, -MountConfig.WATER_DEPTH, 0)
	local over = depthAt(at + down)
	if not over then
		return nil
	end
	local line = at + down + Vector3.new(0, math.min(over, MountConfig.WATER_DEPTH), 0)
	return if workspace:Raycast(line, down, params) or workspace:Raycast(at, line - at, params) then nil else line
end

local function inUpdraft(at: Vector3): boolean
	for _, part in CollectionService:GetTagged("Updraft") do
		if part:IsA("BasePart") then
			local offset, half = part.CFrame:PointToObjectSpace(at):Abs(), part.Size / 2
			if offset.X <= half.X and offset.Y <= half.Y and offset.Z <= half.Z then
				return true
			end
		end
	end
	return false
end

-- True where something carries the mount: water, or for a land mount ground under its hooves, a realm's lift or a wind
-- column.
local function footed(at: Vector3, row: MountConfig.Mount, params: RaycastParams): boolean
	if row.kind == "Water" then -- over a sea floor the lower point is in the ground
		return depthAt(at) ~= nil or depthAt(at - Vector3.new(0, row.seat + SWELL, 0)) ~= nil
	end
	return workspace:Raycast(at, Vector3.new(0, -(row.seat / MountConfig.STEEP + HOP), 0), params) ~= nil
		or Realms.liftAt(at) ~= nil
		or inUpdraft(at)
end

local function dismiss(player: Player)
	local mount = waiting[player]
	if mount then
		waiting[player] = nil
		mount.part:Destroy()
	end
end

-- True once something else than the mount took the rider off the way.
local function moved(player: Player, root: BasePart): boolean
	local track = rides[player]
	return track ~= nil and (root.Position - track.at).Magnitude > SurfConfig.TELEPORT_JUMP
end

local ride: (player: Player) -> ()

-- Sets a waiting mount down on `ground`, or at that water line. It leaves by itself after WAIT_TIME or once its owner is past the leash.
local function place(player: Player, id: string, skin: string, ground: Vector3, look: Vector3)
	dismiss(player)
	local row = MountConfig.MOUNTS[id]
	local at = ground + Vector3.new(0, row.seat, 0) -- where the rider's root will be
	local part = Instance.new("Part")
	part.Name = "WaitingMount"
	part.Size = Vector3.one
	part.CFrame = CFrame.lookAlong(at, look)
	part.Anchored = true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part:SetAttribute("Owner", player.UserId)
	part:SetAttribute("MountId", id)
	part:SetAttribute("MountSkin", skin)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ride"
	prompt.ObjectText = row.name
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
	local mount: Waiting = { part = part, leavesAt = os.clock() + MountConfig.WAIT_TIME }
	waiting[player] = mount
	task.spawn(function()
		while waiting[player] == mount do
			local root = rootOf(player)
			local strayed = root ~= nil and (root.Position - at).Magnitude > MountConfig.LEASH
			if strayed or os.clock() >= mount.leavesAt then
				dismiss(player)
				return
			end
			task.wait(TICK)
		end
	end)
end

-- Watches one ride to its end: a rider out of order is put back, and too often loses the mount.
local function watch(player: Player, root: BasePart, row: MountConfig.Mount, track: MountGuard.Track)
	local last = os.clock()
	while
		rides[player] == track -- not an earlier ride's loop
		and player:GetAttribute("Riding") == true
		and root:IsDescendantOf(workspace)
	do
		local now, at = os.clock(), root.Position
		local verdict = MountGuard.judge(track, row, at, footed(at, row, solidParams()), now - last)
		last = now
		if verdict == "back" or verdict == "off" then
			root.CFrame = root.CFrame.Rotation + track.at
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if verdict == "moved" or verdict == "off" then
			player:SetAttribute("Riding", nil)
			if track.strikes > 0 then -- a jump right after being put back is no waystone
				nextCall[player] = now + MountConfig.AWAY
			end
			return
		end
		task.wait(if verdict == "ok" then MountGuard.LOOK else SETTLE)
	end
end

function ride(player: Player)
	local mount = waiting[player]
	if not mount then
		return
	end
	local id = mount.part:GetAttribute("MountId") :: string
	local row = MountConfig.MOUNTS[id]
	local root = ready(player, row.kind == "Water")
	if root and (root.Position - mount.part.Position).Magnitude <= MountConfig.SERVER_RANGE then
		local track = MountGuard.begin(row, mount.part.Position, rides[player])
		rides[player] = track
		player:SetAttribute("MountId", id)
		player:SetAttribute("MountSkin", mount.part:GetAttribute("MountSkin"))
		dismiss(player)
		player:SetAttribute("Riding", true)
		task.spawn(watch, player, root, row, track)
	end
end

-- Ends the ride. The mount waits where the rider got off, if it can stand there. It stays behind when the rider was
-- moved far away (a waystone, a portal, the Watch): it would stand inside them. A short blink counts as ridden.
local function getOff(player: Player)
	if player:GetAttribute("Riding") ~= true then
		return
	end
	local id, skin = player:GetAttribute("MountId") :: string, player:GetAttribute("MountSkin") :: string
	player:SetAttribute("Riding", nil)
	local root = rootOf(player)
	if not root or moved(player, root) then
		return
	end
	local row, look, params = MountConfig.MOUNTS[id], flatLook(root), solidParams()
	local ground: Vector3?
	if row.kind == "Water" then
		local line = root.Position - Vector3.new(0, row.seat, 0)
		local below = workspace:Raycast(line, Vector3.new(0, -LEAVE_DOWN, 0), water)
		if below and below.Material == Enum.Material.Water then -- in the middle of a leap
			line = below.Position
		end
		for _, along in ASTERN do
			ground = ground or swimsAt(line + look * along, params)
		end
	else
		ground = groundUnder(root.Position, LEAVE_DOWN, params)
	end
	if ground then
		place(player, id, skin, ground, look)
	end
end

local function call(player: Player)
	local now = os.clock()
	if now < (nextCall[player] or 0) then
		return
	end
	local at, params = rootOf(player), solidParams()
	local sea = at ~= nil and swimsAt(at.Position, params) ~= nil
	local root = ready(player, sea)
	local id, skin = mountOf(player, sea)
	if not root or not id or not skin then
		return
	end
	nextCall[player] = now + MountConfig.CALL_COOLDOWN
	local mount = waiting[player]
	if
		mount
		and mount.part:GetAttribute("MountId") == id
		and (root.Position - mount.part.Position).Magnitude <= MountConfig.SERVER_RANGE
	then
		dismiss(player) -- one further off comes to the player's side instead, and another mount takes its place
		return
	end
	local look = flatLook(root)
	for _, side in { 1, -1 } do -- the right side first
		local aside = Vector3.new(-look.Z, 0, look.X) * side * MountConfig.CALL_AHEAD
		local wall = workspace:Raycast(root.Position, aside, params)
		if not wall or wall.Normal.Y >= MountConfig.STEEP then
			local beside = root.Position + aside
			local ground = if sea then swimsAt(beside, params) else groundUnder(beside, CALL_DOWN, params)
			if ground then
				place(player, id, skin, ground, look)
				return
			end
		end
	end
end

-- The rider's own client rears at once; the others see it by the attribute, which only marks the moment.
local function rear(player: Player)
	local now = os.clock()
	if MountConfig.ridden(player) == "Land" and now >= (nextRear[player] or 0) then
		nextRear[player] = now + MountConfig.REAR_COOLDOWN * 0.9 -- two calls may arrive closer than they were sent
		player:SetAttribute("MountRear", workspace:GetServerTimeNow())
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
	for _, row in MountConfig.MOUNTS do
		if row.unlock then
			player:GetAttributeChangedSignal(row.unlock):Connect(function()
				publish(player)
			end)
		end
	end
	player:GetAttributeChangedSignal("Riding"):Connect(function() -- MountId was the ridden one's
		publish(player)
	end)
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
	folder.Name = "WaitingMounts"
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

	Net.on("Mount.Rear", {
		perSecond = 2,
		check = function(_, ...)
			return select("#", ...) == 0
		end,
	}, rear)
	Stable.start(function(player)
		dismiss(player) -- the one that waits is not the one chosen now
		publish(player)
	end)

	PlayerData.onLoaded(publish)
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		disconnect(player)
		rides[player] = nil
		dismiss(player)
		nextCall[player] = nil
		nextRear[player] = nil
	end)
end

return Mount
