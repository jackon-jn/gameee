--!strict
-- Waystone fast travel: a prompt on each stone, per-player unlocks, server-run trips (docs/MVP-SPEC.md, Waystones).
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Frontier = require(script.Parent.Frontier)
local Journal = require(script.Parent.Journal)
local PlayerData = require(script.Parent.PlayerData)
local Rules = require(ReplicatedStorage.Shared.Waystones)

PlayerData.register("Waystones", { Unlocked = {} }) -- Unlocked[id] = true; the stones a player has found

local PROMPT_DISTANCE = 12 -- the hub grimoire hovers ~6.6 studs over a standing root; still under Rules.USE_RANGE
local LANDING_AHEAD = 8 -- studs in front of the stone when it has no Landing attribute
local RAY_LIFT = 60
local RAY_LENGTH = 200
local STREAM_TIMEOUT = 8 -- seconds RequestStreamAroundAsync may take
local STREAM_GRACE = 3 -- extra seconds the character stays anchored after the camera lands, waiting for that request
local AUTO_PERIOD = 1 -- seconds between the "walked up to a stone" checks
local STAR_RANGE_NOTE = "A star has fallen near %s"
local ARRIVAL_SPREAD = 5 -- studs either side of the landing (and up to half that further out) a traveller may land
local PREWARM_LIMIT = 10 -- friend checks per join, so a full server does not make O(N^2) web calls
local OPEN_THROTTLE = 1 -- seconds between accepted prompt triggers per player
local ARRIVAL_STEP = 2 -- a spread spot is used only if its ground is within this many studs of the landing's ground

local spread = Random.new()

type Session = {
	unlocked: { [string]: boolean },
	lastTripAt: number,
	lastOpenAt: number,
	lastDamageAt: number,
	trip: number, -- id of the running trip, 0 when none
	damageConn: RBXScriptConnection?,
	diedAt: Vector3?, -- where the last character died; the next one rises at the nearest unlocked stone
	conns: { RBXScriptConnection }, -- the player's character signals, cut when they leave
}

local stones: { [string]: BasePart } = {}
local sessions: { [Player]: Session } = {}
local friendCache: { [string]: boolean } = {}
local friendPending: { [string]: boolean } = {}

local function landingOf(stone: BasePart): Vector3
	local landing = stone:GetAttribute("Landing")
	if typeof(landing) == "Vector3" then
		return landing
	end
	return stone.Position + stone.CFrame.LookVector * LANDING_AHEAD
end

local function rootOf(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function humanoidOf(player: Player): Humanoid?
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end

local function isUnlocked(session: Session, id: string): boolean
	local stone = stones[id] :: BasePart?
	return stone ~= nil and (session.unlocked[id] == true or stone:GetAttribute("Hub") == true)
end

-- Nearest stone the player has unlocked, and its distance.
local function nearestUnlocked(session: Session, position: Vector3): (string?, number)
	local bestId: string? = nil
	local bestDistance = math.huge
	for id, stone in stones do
		if isUnlocked(session, id) then
			local distance = (stone.Position - position).Magnitude
			if distance < bestDistance then
				bestId, bestDistance = id, distance
			end
		end
	end
	return bestId, bestDistance
end

local function nearestStoneLabel(position: Vector3): string
	local bestLabel = "the wilds"
	local bestDistance = math.huge
	for _, stone in stones do
		local distance = (stone.Position - position).Magnitude
		if distance < bestDistance then
			bestLabel, bestDistance = tostring(stone:GetAttribute("Label")), distance
		end
	end
	return bestLabel
end

local function friendKey(a: Player, b: Player): string
	return `{math.min(a.UserId, b.UserId)}:{math.max(a.UserId, b.UserId)}`
end

-- Yields on a web call; fills friendCache. Only one check per pair runs at a time; a web error is not cached.
local function checkFriends(a: Player, b: Player)
	local key = friendKey(a, b)
	if friendCache[key] ~= nil or friendPending[key] then
		return
	end
	friendPending[key] = true
	local ok, result = pcall(a.IsFriendsWithAsync, a, b.UserId)
	friendPending[key] = nil
	-- a player who left during the call already had their keys cleared: do not write the pair back
	if ok and a.Parent == Players and b.Parent == Players then
		friendCache[key] = result == true
	end
end

local function eventLines(): { string }
	local lines: { string } = {}
	local weather = workspace:GetAttribute("Weather")
	if type(weather) == "string" and weather ~= "Clear" then
		table.insert(lines, `Weather: {weather}`)
	end
	for _, shard in CollectionService:GetTagged("StarShard") do
		if shard:IsA("BasePart") then
			table.insert(lines, string.format(STAR_RANGE_NOTE, nearestStoneLabel(shard.Position)))
		end
	end
	return lines
end

local function friendLines(player: Player): { { name: string, nearId: string? } }
	local list = {}
	local myParty = player.PartyId -- "" outside a Roblox party; readable on the server only
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local sameParty = myParty ~= "" and other.PartyId == myParty
			local root = rootOf(other)
			local isFriend = friendCache[friendKey(player, other)]
			if isFriend == nil and not sameParty then
				task.spawn(checkFriends, player, other) -- never wait here: listed from a later open
			end
			if root and (sameParty or isFriend == true) then
				local nearId: string? = nil
				local bestDistance = math.huge
				for id, stone in stones do
					local distance = (stone.Position - root.Position).Magnitude
					if distance < bestDistance then
						nearId, bestDistance = id, distance
					end
				end
				table.insert(list, { name = other.DisplayName, nearId = nearId })
			end
		end
	end
	return list
end

-- Ends a running trip: unfreezes the character and clears the flags. Safe to call any time.
local function abortTrip(player: Player)
	local session = sessions[player]
	if session then
		session.trip = 0
	end
	local root = rootOf(player)
	if root then
		root.Anchored = false
	end
	player:SetAttribute("Travelling", nil)
end

local function groundAt(landing: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true -- ground is what a player can stand on, not the hovering Book over the hub dais
	local excluded: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(excluded, other.Character)
		end
	end
	params.FilterDescendantsInstances = excluded
	local hit = workspace:Raycast(landing + Vector3.new(0, RAY_LIFT, 0), Vector3.new(0, -RAY_LENGTH, 0), params)
	return if hit then hit.Position else nil
end

-- Studs from the ground to the root of a standing body. An R6 body has a HipHeight of 0: its legs are 2 studs.
local function rootHeight(humanoid: Humanoid, root: BasePart): number
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	return legs + root.Size.Y / 2
end

-- The landing, moved sideways and outward from the stone at random so a crowd arriving together does not stack on one
-- spot; the plain landing when the moved spot is not open ground at the same height (a wall, a lamp, a drop).
local function spreadLanding(stone: BasePart): Vector3
	local landing = landingOf(stone)
	local out = (landing - stone.Position) * Vector3.new(1, 0, 1)
	local base = groundAt(landing)
	if out.Magnitude < 0.1 or not base then
		return landing
	end
	out = out.Unit
	local side = out:Cross(Vector3.yAxis)
	local spot = landing
		+ side * spread:NextNumber(-ARRIVAL_SPREAD, ARRIVAL_SPREAD)
		+ out * spread:NextNumber(0, ARRIVAL_SPREAD / 2)
	local ground = groundAt(spot)
	if ground and math.abs(ground.Y - base.Y) <= ARRIVAL_STEP then
		return spot
	end
	return landing
end

local function startTrip(player: Player, session: Session, fromPos: Vector3, target: BasePart)
	local root = rootOf(player)
	local humanoid = humanoidOf(player)
	local character = player.Character
	if not root or not humanoid or not character then
		return
	end
	session.trip += 1
	local trip = session.trip
	local landing = spreadLanding(target)
	local startAt = workspace:GetServerTimeNow()
	session.lastTripAt = startAt -- a death mid-trip still costs the cooldown; arrival resets it

	player:SetAttribute("Travelling", true)
	root.Anchored = true
	local streamed = false
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, landing, STREAM_TIMEOUT)
		streamed = true
	end)
	Net.fire("Waystones.Go", player, target:GetAttribute("WaystoneId"), fromPos, landing, startAt)
	Net.fireAll("Waystones.Burst", fromPos, "Depart")

	local function alive(): boolean
		return sessions[player] == session and session.trip == trip and player.Character == character
	end

	task.delay(Rules.ASCENT + Rules.PAN / 2, function()
		if not alive() then
			return
		end
		local currentRoot = rootOf(player)
		if not currentRoot then
			abortTrip(player)
			return
		end
		local ground = groundAt(landing)
		if not ground then
			warn("[Waystones] no ground under landing", landing)
			abortTrip(player)
			return
		end
		local position = ground + Vector3.new(0, rootHeight(humanoid, currentRoot), 0)
		character:PivotTo(CFrame.lookAt(position, position + target.CFrame.LookVector))
		Net.fireAll("Waystones.Burst", ground, "Arrive")
	end)

	task.delay(Rules.ASCENT + Rules.PAN + Rules.DESCENT, function()
		-- A slow phone may not have the ground yet: stay anchored until the stream request returns.
		local deadline = os.clock() + STREAM_GRACE
		while not streamed and os.clock() < deadline do
			task.wait(0.1)
		end
		if not alive() then
			return
		end
		local now = workspace:GetServerTimeNow()
		local currentRoot = rootOf(player)
		if currentRoot then
			currentRoot.Anchored = false
		end
		local shield = Instance.new("ForceField")
		shield.Visible = true
		shield.Parent = character
		Debris:AddItem(shield, Rules.SHIELD)
		player:SetAttribute("SpawnShield", now + Rules.SHIELD)
		player:SetAttribute("Travelling", nil)
		session.lastTripAt = now
		session.trip = 0
	end)
end

local function onTravel(player: Player, targetId: string, fromMap: boolean?)
	local session = sessions[player]
	local target = stones[targetId] :: BasePart?
	if not session then
		return
	end
	local root = rootOf(player)
	local humanoid = humanoidOf(player)
	local atId: string? = nil
	local atDistance = math.huge
	if root then
		atId, atDistance = nearestUnlocked(session, root.Position)
	end
	local unlocked: { [string]: boolean } = {}
	for id in stones do
		unlocked[id] = isUnlocked(session, id)
	end
	local reason = Rules.refusal({
		targetId = targetId,
		targetExists = target ~= nil,
		unlocked = unlocked,
		atId = atId,
		atDistance = atDistance,
		now = workspace:GetServerTimeNow(),
		lastTripAt = session.lastTripAt,
		lastDamageAt = session.lastDamageAt,
		alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil and not root.Anchored, -- a trap or the Watch
		travelling = session.trip ~= 0,
		fromMap = fromMap == true,
	})
	if reason then
		Net.fire("Waystones.Refused", player, reason)
		return
	end
	local fromPos = if fromMap == true and root then root.Position else stones[atId :: string].Position
	Journal.count(player, "travel", 1)
	startTrip(player, session, fromPos, target :: BasePart)
end

-- Marks a stone found: saved with the player, mirrored in the WaystonesUnlocked attribute (comma list the map and
-- the beams read), and announced once. Returns false when it was already known, and for a player standing in a
-- sealed region.
local function unlock(player: Player, session: Session, stone: BasePart): boolean
	local id = stone:GetAttribute("WaystoneId")
	local root = rootOf(player)
	if type(id) ~= "string" or session.unlocked[id] or not root or not Frontier.allows(player, root.Position) then
		return false
	end
	session.unlocked[id] = true
	local data = PlayerData.get(player)
	if data then
		data.Waystones.Unlocked[id] = true
	end
	local ids = {}
	for found in session.unlocked do
		table.insert(ids, found)
	end
	table.sort(ids)
	player:SetAttribute("WaystonesUnlocked", table.concat(ids, ","))
	if stone:GetAttribute("Hub") ~= true then
		Net.fire("Waystones.Unlocked", player, tostring(stone:GetAttribute("Label")))
	end
	return true
end

local function onTriggered(stone: BasePart, player: Player)
	local session = sessions[player]
	local root = rootOf(player)
	local humanoid = humanoidOf(player)
	local id = stone:GetAttribute("WaystoneId")
	if not session or not root or not humanoid or humanoid.Health <= 0 or type(id) ~= "string" then
		return
	end
	local now = os.clock()
	if now - session.lastOpenAt < OPEN_THROTTLE then
		return
	end
	if session.trip ~= 0 or (root.Position - stone.Position).Magnitude > Rules.USE_RANGE then
		return
	end
	session.lastOpenAt = now
	unlock(player, session, stone)
	local list = {}
	for stoneId, other in stones do
		table.insert(list, {
			id = stoneId,
			label = tostring(other:GetAttribute("Label")),
			unlocked = isUnlocked(session, stoneId),
			position = other.Position,
		})
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	Net.fire("Waystones.Open", player, id, list, eventLines(), friendLines(player))
end

local function addStone(stone: Instance)
	local id = stone:GetAttribute("WaystoneId")
	if not stone:IsA("BasePart") or type(id) ~= "string" or stones[id] then
		return
	end
	stones[id] = stone
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "WaystonePrompt"
	prompt.ActionText = "Waystone"
	prompt.ObjectText = tostring(stone:GetAttribute("Label") or "")
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = stone
	prompt.Triggered:Connect(function(player)
		onTriggered(stone, player)
	end)
end

local function removeStone(stone: Instance)
	local id = stone:GetAttribute("WaystoneId")
	if type(id) == "string" and stones[id] == stone then
		stones[id] = nil
	end
	local prompt = stone:FindFirstChild("WaystonePrompt")
	if prompt then
		prompt:Destroy()
	end
end

local function watchCharacter(player: Player, character: Model)
	local session = sessions[player]
	if not session then
		return
	end
	if session.damageConn then
		session.damageConn:Disconnect()
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	-- The wait can outlast the player or the character: a connection made then would never be cut.
	if not humanoid or not humanoid:IsA("Humanoid") or sessions[player] ~= session or player.Character ~= character then
		return
	end
	-- The share, not the number: taking off a helm lowers health and its maximum together, and is no damage.
	local last = humanoid.Health / math.max(humanoid.MaxHealth, 1)
	session.damageConn = humanoid.HealthChanged:Connect(function()
		local share = humanoid.Health / math.max(humanoid.MaxHealth, 1)
		if share < last - 1e-4 then
			session.lastDamageAt = workspace:GetServerTimeNow()
		end
		last = share
	end)
	humanoid.Died:Once(function()
		local root = character:FindFirstChild("HumanoidRootPart")
		session.diedAt = if root and root:IsA("BasePart") then root.Position else nil
	end)
end

-- A new character rises at the unlocked stone nearest to where the last one died. The hub stone is the
-- spawn already, so only an outer stone moves the character.
local function respawnAtStone(player: Player, session: Session, character: Model)
	local diedAt = session.diedAt
	session.diedAt = nil
	local id = if diedAt then nearestUnlocked(session, diedAt) else nil
	local stone = if id then stones[id] else nil
	if not stone or stone:GetAttribute("Hub") == true then
		return
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or player.Character ~= character then
		return
	end
	local ground = groundAt(spreadLanding(stone))
	if not ground then
		return
	end
	local position = ground + Vector3.new(0, rootHeight(humanoid, root), 0)
	character:PivotTo(CFrame.lookAt(position, position + stone.CFrame.LookVector))
	-- held in place until a slow phone has the ground there, as on a trip
	root.Anchored = true
	pcall(player.RequestStreamAroundAsync, player, ground, STREAM_TIMEOUT)
	root.Anchored = false
	if player.Character ~= character or humanoid.Health <= 0 then
		return -- reset or left during the wait
	end
	local shield = Instance.new("ForceField")
	shield.Parent = character
	Debris:AddItem(shield, Rules.SHIELD)
	player:SetAttribute("SpawnShield", workspace:GetServerTimeNow() + Rules.SHIELD)
	Net.fireAll("Waystones.Burst", ground, "Arrive")
end

local function track(player: Player)
	local session: Session = {
		unlocked = {},
		lastTripAt = -math.huge,
		lastOpenAt = -math.huge,
		lastDamageAt = -math.huge,
		trip = 0,
		conns = {},
	}
	sessions[player] = session
	table.insert(
		session.conns,
		player.CharacterAdded:Connect(function(character)
			task.spawn(respawnAtStone, player, session, character)
			watchCharacter(player, character)
		end)
	)
	table.insert(
		session.conns,
		player.CharacterRemoving:Connect(function()
			abortTrip(player)
		end)
	)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
	-- Fill the friend cache now, so the first panel open does not wait on one web call per player.
	task.spawn(function()
		local calls = 0
		for _, other in Players:GetPlayers() do
			if calls >= PREWARM_LIMIT then
				break
			end
			if other ~= player and player.Parent and other.Parent then
				calls += 1
				checkFriends(player, other)
			end
		end
	end)
end

local Waystones = {}

-- Finds the stone `id` for `player` as if they had walked up to it: WorldEvent calls this for a player who reaches a
-- beacon arena from any side, so the stone there is theirs even if they never pass it.
function Waystones.unlockId(player: Player, id: string)
	local session = sessions[player]
	local stone = stones[id]
	if session and stone then
		unlock(player, session, stone)
	end
end

function Waystones.start()
	for _, name in { "Open", "Unlocked", "Refused", "Go", "Burst" } do
		Net.declare(`Waystones.{name}`)
	end
	Net.on("Waystones.Travel", {
		check = function(_player, targetId, fromMap)
			return type(targetId) == "string"
				and #targetId <= 40
				and (stones[targetId] :: BasePart?) ~= nil
				and (fromMap == nil or type(fromMap) == "boolean")
		end,
		perSecond = 2,
	}, onTravel)

	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
	-- Saved unlocks join the session once the data loads (stones found before that are saved with them).
	PlayerData.onLoaded(function(player, data)
		local session = sessions[player]
		if not session then
			return
		end
		for id in data.Waystones.Unlocked do
			session.unlocked[id] = true
		end
		local saved: { [string]: boolean } = {}
		local ids = {}
		for id in session.unlocked do
			saved[id] = true
			table.insert(ids, id)
		end
		data.Waystones.Unlocked = saved
		table.sort(ids)
		player:SetAttribute("WaystonesUnlocked", table.concat(ids, ","))
	end)

	Players.PlayerRemoving:Connect(function(player)
		abortTrip(player)
		local session = sessions[player]
		if session then
			if session.damageConn then
				session.damageConn:Disconnect()
			end
			for _, conn in session.conns do
				conn:Disconnect()
			end
		end
		sessions[player] = nil
		local prefix = tostring(player.UserId)
		for key in friendCache do
			local a, b = string.match(key, "^(%d+):(%d+)$")
			if a == prefix or b == prefix then
				friendCache[key] = nil
			end
		end
	end)

	for _, stone in CollectionService:GetTagged("Waystone") do
		addStone(stone)
	end
	CollectionService:GetInstanceAddedSignal("Waystone"):Connect(addStone)
	CollectionService:GetInstanceRemovedSignal("Waystone"):Connect(removeStone)

	-- Walking up to a stone finds it (server distance check, once a second).
	task.spawn(function()
		while true do
			task.wait(AUTO_PERIOD)
			for player, session in sessions do
				local root = rootOf(player)
				local humanoid = humanoidOf(player)
				if root and humanoid and humanoid.Health > 0 and session.trip == 0 then
					for id, stone in stones do
						if
							not session.unlocked[id]
							and (stone.Position - root.Position).Magnitude <= Rules.AUTO_RANGE
						then
							unlock(player, session, stone)
						end
					end
				end
			end
		end
	end)
end

return Waystones
