--!strict
-- Same-server private sky islands (docs/spec/SYSTEMS.md "PlayerIsland"): one island per player, built from parts on
-- join, a grid building mode the server validates, and a hub portal menu to visit islands. Saved key "PlayerIsland"
-- {pieces = {{id, x, z, level, rot}}, shop = {{item=, price=, amount=}}} (shop rows are keyed). Shops and NPC customers are in Shop.luau.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.IslandCatalog)
local Net = require(ReplicatedStorage.Shared.Net)
local Inventory = require(script.Parent.Inventory)
local PlayerData = require(script.Parent.PlayerData)
local Reputation = require(script.Parent.Reputation)
local Shop = require(script.Shop)

local TELEPORT_GAP = 2 -- seconds between two teleports per player
local PROMPT_RANGE = 30 -- studs from the hub portal / return portal part the server accepts a prompt use
local STREAM_TIMEOUT = 4
local SKY_LANDING_OUT = 18 -- studs in front of the SkyGate part where sky archipelago arrivals stand

local PlayerIsland = {}

PlayerData.register("PlayerIsland", { pieces = {}, shop = {} })
Net.declare("PlayerIsland.Menu")
Net.declare("PlayerIsland.Result")

local isles: { [number]: any } = {} -- by owner UserId; see newIsle for the fields
local lastTeleport: { [Player]: number } = {}
local islandsFolder: Folder

local function say(player: Player, ok: boolean, text: string)
	Net.fire("PlayerIsland.Result", player, ok, text)
end

local function aliveRoot(player: Player): BasePart?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function onIsland(player: Player, isle: any): boolean
	local root = aliveRoot(player)
	return root ~= nil
		and flat(root.Position, isle.origin) <= C.NEAR_ISLAND
		and math.abs(root.Position.Y - isle.origin.Y) <= 60
end

local function partOf(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	return if inst:IsA("Model") then inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true) else nil
end

local function characterFilter(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(list, player.Character)
		end
	end
	params.FilterDescendantsInstances = list
	return params
end

-- Where a returning player lands: in front of the hub IslandPortal, on the plaza side.
local function hubLanding(): Vector3
	local portal: BasePart? = nil
	for _, inst in CollectionService:GetTagged("IslandPortal") do
		portal = partOf(inst)
		if portal then
			break
		end
	end
	if not portal then
		return Vector3.new(0, 6, 40)
	end
	local p = portal.Position
	-- out of the portal's face (either side of its plane) that looks toward the hub centre; the ray starts under the lintel
	local face = portal.CFrame.LookVector * Vector3.new(1, 0, 1)
	if face:Dot(Vector3.new(-p.X, 0, -p.Z)) < 0 then
		face = -face
	end
	local spot = p + (if face.Magnitude > 0.1 then face.Unit * 14 else Vector3.new(0, 0, 14))
	local hit = workspace:Raycast(Vector3.new(spot.X, p.Y, spot.Z), Vector3.new(0, -200, 0), characterFilter())
	return Vector3.new(spot.X, (if hit then hit.Position.Y else p.Y) + 3.5, spot.Z)
end

-- Where a sky archipelago arrival lands: in front of the SkyGate part (its LookVector side), on the floor below.
local function skyLanding(): Vector3?
	for _, inst in CollectionService:GetTagged("SkyGate") do
		local part = partOf(inst)
		if part then
			local spot = part.Position + part.CFrame.LookVector * SKY_LANDING_OUT
			local hit = workspace:Raycast(spot + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), characterFilter())
			if hit then
				return hit.Position + Vector3.new(0, 3.5, 0)
			end
		end
	end
	return nil
end

local function teleport(player: Player, pos: Vector3, force: boolean?): boolean
	local now = os.clock()
	if not force and now - (lastTeleport[player] or -math.huge) < TELEPORT_GAP then
		return false
	end
	lastTeleport[player] = now
	pcall(function()
		player:RequestStreamAroundAsync(pos, STREAM_TIMEOUT)
	end)
	local character = player.Character
	if not character or not aliveRoot(player) then
		return false
	end
	character:PivotTo(CFrame.new(pos))
	return true
end

local function landingOf(isle: any): Vector3
	return isle.origin + Vector3.new(C.LANDING[1], C.LANDING[2], C.LANDING[3])
end

----------------------------------------------------------------------------------------------------------------------
-- Building the island

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	color: Color3,
	material: Enum.Material
)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = pos
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- The tones of the Halcyon isles. Limestone, because the map darkens Slate and Rock to near black.
local IVORY, IVORY_SHADE = Color3.fromRGB(212, 203, 184), Color3.fromRGB(170, 160, 150)
local ROCK, ROCK_SHADE = Color3.fromRGB(158, 148, 144), Color3.fromRGB(118, 112, 128)

local function buildBase(isle: any)
	local origin: Vector3 = isle.origin
	local base = Instance.new("Model")
	base.Name = "Base"
	local w = C.PLATFORM
	block(
		base,
		"Grass",
		Vector3.new(w, 2, w),
		origin - Vector3.new(0, 1, 0),
		Color3.fromRGB(150, 186, 92),
		Enum.Material.Grass
	)
	-- a course of cut stone that stands out a stud under the grass, then rock that narrows in three turned blocks
	block(
		base,
		"Course",
		Vector3.new(w + 2, 3, w + 2),
		origin - Vector3.new(0, 3.5, 0),
		IVORY_SHADE,
		Enum.Material.Limestone
	)
	block(base, "Rock", Vector3.new(w - 8, 14, w - 8), origin - Vector3.new(0, 9, 0), ROCK, Enum.Material.Limestone)
	local tip = block(
		base,
		"Tip",
		Vector3.new(w - 40, 16, w - 40),
		origin - Vector3.new(0, 24, 0),
		ROCK_SHADE,
		Enum.Material.Limestone
	)
	tip.Orientation = Vector3.new(0, 14, 0)
	local foot = block(
		base,
		"Root",
		Vector3.new(w - 72, 14, w - 72),
		origin - Vector3.new(0, 39, 0),
		ROCK_SHADE,
		Enum.Material.Limestone
	)
	foot.Orientation = Vector3.new(0, 33, 0)
	local half = w / 2 - 2
	block(base, "RimN", Vector3.new(w, 2, 4), origin + Vector3.new(0, 1, -half), IVORY, Enum.Material.Limestone)
	block(base, "RimS", Vector3.new(w, 2, 4), origin + Vector3.new(0, 1, half), IVORY, Enum.Material.Limestone)
	block(base, "RimW", Vector3.new(4, 2, w - 8), origin + Vector3.new(-half, 1, 0), IVORY, Enum.Material.Limestone)
	block(base, "RimE", Vector3.new(4, 2, w - 8), origin + Vector3.new(half, 1, 0), IVORY, Enum.Material.Limestone)

	-- Return portal on the north rim: two gold pillars, a lintel and a glowing plane carrying the prompt.
	local at = origin + Vector3.new(C.PORTAL[1], 0, C.PORTAL[3])
	local gold = Color3.fromRGB(222, 180, 96)
	block(base, "PillarL", Vector3.new(3, 16, 3), at + Vector3.new(-7, 8, 0), gold, Enum.Material.Metal)
	block(base, "PillarR", Vector3.new(3, 16, 3), at + Vector3.new(7, 8, 0), gold, Enum.Material.Metal)
	block(base, "Lintel", Vector3.new(17, 3, 3), at + Vector3.new(0, 17.5, 0), gold, Enum.Material.Metal)
	local plane = block(
		base,
		"ReturnPortal",
		Vector3.new(11, 15, 0.5),
		at + Vector3.new(0, 7.5, 0),
		Color3.fromRGB(255, 222, 150),
		Enum.Material.Neon
	)
	plane.CanCollide = false
	plane.Transparency = 0.35
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Return to Aevrathos"
	prompt.ObjectText = "Island portal"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = plane
	prompt.Triggered:Connect(function(player)
		local root = aliveRoot(player)
		if root and (root.Position - plane.Position).Magnitude <= PROMPT_RANGE then
			teleport(player, hubLanding())
		end
	end)
	base.Parent = isle.folder
end

local function supported(isle: any, cells: { { number } }, level: number): boolean
	if level == 0 then
		return true
	end
	for _, cell in cells do
		if
			not isle.occ[C.key(level - 1, cell[1], cell[2], "floor")]
			and not isle.occ[C.key(level - 1, cell[1], cell[2], "stand")]
		then
			return false
		end
	end
	return true
end

local function freeKeys(isle: any, cells: { { number } }, level: number, slot: string): { string }?
	local keys: { string } = {}
	for _, cell in cells do
		local key = C.key(level, cell[1], cell[2], slot)
		if isle.occ[key] then
			return nil
		end
		table.insert(keys, key)
	end
	return keys
end

-- Builds one piece, registers its cells and returns it. `entry` is the saved row it belongs to.
local function place(isle: any, entry: { any }, keys: { string }): any
	local id, x, z, level, rot = entry[1], entry[2], entry[3], entry[4], entry[5]
	local model = C.build(id, x, z, level, rot, isle.origin)
	model:SetAttribute("IslandPiece", true)
	model:SetAttribute("Owner", isle.owner.UserId)
	model:SetAttribute("Id", id)
	model:SetAttribute("X", x)
	model:SetAttribute("Z", z)
	model:SetAttribute("Level", level)
	model:SetAttribute("Slot", C.PIECES[id].slot)
	model.Parent = isle.pieces
	local piece = { id = id, entry = entry, model = model, keys = keys }
	for _, key in keys do
		isle.occ[key] = piece
	end
	if id == C.SHOP.id then
		isle.counter = piece
		Shop.attach(isle)
	end
	return piece
end

local function newIsle(player: Player, data: any, slot: number): any
	local x, y, z = C.slotOrigin(slot)
	local folder = Instance.new("Folder")
	folder.Name = tostring(player.UserId)
	local pieces = Instance.new("Folder")
	pieces.Name = "Pieces"
	pieces.Parent = folder
	local isle = {
		owner = player,
		slot = slot,
		origin = Vector3.new(x, y, z),
		folder = folder,
		pieces = pieces,
		occ = {},
		state = data.PlayerIsland,
		counter = nil,
	}
	buildBase(isle)
	folder.Parent = islandsFolder

	-- Rebuild the saved pieces in order, keeping only rows the catalog still accepts.
	local kept: { any } = {}
	for _, entry in isle.state.pieces do
		if
			type(entry) == "table"
			and C.valid(entry[1], entry[2], entry[3], entry[4], entry[5])
			and #kept < C.MAX_PIECES
		then
			local def = C.PIECES[entry[1]]
			local cells = C.cells(def, entry[2], entry[3], entry[5])
			local keys = freeKeys(isle, cells, entry[4], def.slot)
			if keys and supported(isle, cells, entry[4]) and (entry[1] ~= C.SHOP.id or isle.counter == nil) then
				place(isle, entry, keys)
				table.insert(kept, entry)
			end
		end
	end
	isle.state.pieces = kept
	Shop.settle(isle)
	return isle
end

local function closeIsle(userId: number)
	local isle = isles[userId]
	if not isle then
		return
	end
	isles[userId] = nil
	for _, other in Players:GetPlayers() do
		if other.UserId ~= userId and onIsland(other, isle) then
			teleport(other, hubLanding(), true)
		end
	end
	isle.folder:Destroy()
end

----------------------------------------------------------------------------------------------------------------------
-- Remotes

local function onPlace(player: Player, id: string, x: number, z: number, level: number, rot: number)
	local isle = isles[player.UserId]
	if not isle or not onIsland(player, isle) then
		return say(player, false, "You can only build on your own island")
	end
	local def = C.PIECES[id]
	if #isle.state.pieces >= C.MAX_PIECES then
		return say(player, false, `Piece limit reached ({C.MAX_PIECES})`)
	end
	if id == C.SHOP.id and isle.counter then
		return say(player, false, "You already have a shop counter")
	end
	local cells = C.cells(def, x, z, rot)
	local keys = freeKeys(isle, cells, level, def.slot)
	if not keys then
		return say(player, false, "That spot is taken")
	end
	if not supported(isle, cells, level) then
		return say(player, false, "Nothing underneath to build on")
	end
	local price = Reputation.price(player, def.cost)
	if not price then
		return say(player, false, "Nobody sells you timber while the Watch wants you")
	end
	if not Inventory.spendGold(player, price) then
		return say(player, false, "Not enough gold")
	end
	local entry: { any } = { id, x, z, level, rot }
	local ok = pcall(place, isle, entry, keys)
	if not ok then
		Inventory.addGold(player, price)
		return say(player, false, "Could not place that")
	end
	table.insert(isle.state.pieces, entry)
	say(player, true, `Placed {def.name}`)
end

local function onRemove(player: Player, x: number, z: number, level: number, slot: string)
	-- After the session ends the saved table may still be written once more: no refundless removal then.
	if PlayerData.get(player) == nil then
		return
	end
	local isle = isles[player.UserId]
	if not isle or not onIsland(player, isle) then
		return say(player, false, "You can only build on your own island")
	end
	local piece = isle.occ[C.key(level, x, z, slot)]
	if not piece then
		return say(player, false, "Nothing there")
	end
	local def = C.PIECES[piece.id]
	local entry = piece.entry
	for _, cell in C.cells(def, entry[2], entry[3], entry[5]) do
		for _, above in { "floor", "stand" } do
			if isle.occ[C.key(entry[4] + 1, cell[1], cell[2], above)] then
				return say(player, false, "Remove what is on top first")
			end
		end
	end
	if piece.id == C.SHOP.id and not Shop.release(isle) then
		return say(player, false, "Your inventory cannot take the shop stock back")
	end
	for _, key in piece.keys do
		isle.occ[key] = nil
	end
	if isle.counter == piece then
		isle.counter = nil
	end
	piece.model:Destroy()
	local index = table.find(isle.state.pieces, entry)
	if index then
		table.remove(isle.state.pieces, index)
	end
	Inventory.addGold(player, C.refund(def))
	say(player, true, `Removed {def.name} (+{C.refund(def)} gold)`)
end

local function menuList(player: Player): { { any } }
	local list: { { any } } = {}
	local mine = isles[player.UserId]
	if mine then
		local row: { any } = { player.UserId, player.DisplayName, true }
		table.insert(list, row)
	end
	for userId, isle in isles do
		if userId ~= player.UserId then
			local row: { any } = { userId, isle.owner.DisplayName, false }
			table.insert(list, row)
		end
	end
	return list
end

local function nearHubPortal(player: Player): boolean
	local root = aliveRoot(player)
	if not root then
		return false
	end
	for _, inst in CollectionService:GetTagged("IslandPortal") do
		local part = partOf(inst)
		if part and (root.Position - part.Position).Magnitude <= C.NEAR_PORTAL then
			return true
		end
	end
	return false
end

local function setupHubPortal(inst: Instance)
	local part = partOf(inst)
	if not part or part:FindFirstChild("IslandPromptSpot") then
		return
	end
	-- near the portal's foot: at the centre of a tall portal the prompt is off screen from standing height
	local spot = Instance.new("Attachment")
	spot.Name = "IslandPromptSpot"
	spot.Position = Vector3.new(0, 4 - part.Size.Y / 2, 0)
	spot.Parent = part
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "IslandPrompt"
	prompt.ActionText = "Sky islands"
	prompt.ObjectText = "Island portal"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = spot
	prompt.Triggered:Connect(function(player)
		local root = aliveRoot(player)
		if root and (root.Position - part.Position).Magnitude <= PROMPT_RANGE then
			Net.fire("PlayerIsland.Menu", player, menuList(player))
		end
	end)
end

local function setupSkyGate(inst: Instance)
	local part = partOf(inst)
	if not part or part:FindFirstChild("SkyGatePrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = "SkyGatePrompt"
	prompt.ActionText = "Return to Aevrathos"
	prompt.ObjectText = "Sky gate"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		local root = aliveRoot(player)
		if root and (root.Position - part.Position).Magnitude <= PROMPT_RANGE then
			teleport(player, hubLanding())
		end
	end)
end

function PlayerIsland.start()
	islandsFolder = Instance.new("Folder")
	islandsFolder.Name = "PlayerIslands"
	islandsFolder.Parent = workspace

	Net.on("PlayerIsland.Visit", {
		check = function(_, userId: any)
			return type(userId) == "number" and userId == userId and userId % 1 == 0
		end,
		perSecond = 2,
	}, function(player: Player, userId: number)
		local isle = isles[userId]
		if not isle or not nearHubPortal(player) then
			return say(player, false, "That island is not available")
		end
		-- The owner may leave while the visitor streams in: never strand them in empty sky.
		if teleport(player, landingOf(isle)) and isles[userId] ~= isle then
			teleport(player, hubLanding(), true)
		end
	end)

	Net.on("PlayerIsland.Archipelago", {
		check = function()
			return true
		end,
		perSecond = 2,
	}, function(player: Player)
		local spot = skyLanding()
		if not spot or not nearHubPortal(player) then
			return say(player, false, "The sky archipelago is not available")
		end
		teleport(player, spot)
	end)

	Net.on("PlayerIsland.Place", {
		check = function(_, id: any, x: any, z: any, level: any, rot: any)
			return C.valid(id, x, z, level, rot)
		end,
		perSecond = 10,
	}, onPlace)

	Net.on("PlayerIsland.Remove", {
		check = function(_, x: any, z: any, level: any, slot: any)
			return type(x) == "number"
				and type(z) == "number"
				and type(level) == "number"
				and x % 1 == 0
				and z % 1 == 0
				and level % 1 == 0
				and math.abs(x) <= C.GRID_HALF
				and math.abs(z) <= C.GRID_HALF
				and level >= 0
				and level <= C.MAX_LEVEL
				and (slot == "floor" or slot == "stand")
		end,
		perSecond = 10,
	}, onRemove)

	Shop.start({
		isleOf = function(userId: number): any
			return isles[userId]
		end,
		all = function(): { [number]: any }
			return isles
		end,
		say = say,
		aliveRoot = aliveRoot,
	})

	PlayerData.onLoaded(function(player, data)
		if isles[player.UserId] or player.Parent ~= Players then
			return
		end
		local used: { [number]: boolean } = {}
		for _, isle in isles do
			used[isle.slot] = true
		end
		for slot = 1, C.SLOTS do
			if not used[slot] then
				local isle = newIsle(player, data, slot)
				isles[player.UserId] = isle
				player:SetAttribute("IslandOrigin", isle.origin)
				return
			end
		end
		warn(`[PlayerIsland] no free island slot for {player.Name}`)
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastTeleport[player] = nil
		closeIsle(player.UserId)
	end)

	CollectionService:GetInstanceAddedSignal("IslandPortal"):Connect(setupHubPortal)
	for _, inst in CollectionService:GetTagged("IslandPortal") do
		setupHubPortal(inst)
	end
	CollectionService:GetInstanceAddedSignal("SkyGate"):Connect(setupSkyGate)
	for _, inst in CollectionService:GetTagged("SkyGate") do
		setupSkyGate(inst)
	end
end

return PlayerIsland
