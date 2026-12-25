--!strict
-- Runs the anvil forging minigame (strike or stop): prompts, server-timed strikes, banking, shatters, the altar offerings,
-- and tool upgrades (docs/MVP-SPEC.md "Gathering", "Rules: forging a tool").
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Forge = require(ReplicatedStorage.Shared.Forge)
local GatheringConfig = require(ReplicatedStorage.Shared.GatheringConfig)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local Gathering = require(script.Parent.Gathering)
local Inventory = require(script.Parent.Inventory)
local Journal = require(script.Parent.Journal)
local PlayerData = require(script.Parent.PlayerData)
local WorldClock = require(script.Parent.WorldClock)

local ANVIL_TAG = "ForgeAnvil"
local ALTAR_TAG = "ForgeAltar"
local STRIKES_PER_SECOND = 6
local WATCHDOG_INTERVAL = 0.5

type Session = {
	anvil: BasePart,
	character: Model?,
	base: string,
	keeps: boolean, -- false: over the hourly cap, the blade is shown but not kept
	blade: Forge.Blade,
	lastActive: number, -- clock time of Begin, then of each landed strike
	tool: string?, -- set on a tool job: no blade comes of it
	held: Instance?, -- the Tool being raised; it must stay in the hand
	tier: GatheringConfig.Tier?, -- what the job makes
}

type FinestEntry = Forge.Entry & { base: string, forger: string }

local STARFORGED = "Starforged" -- Mutations.LIST id; a Starfall shard forces it
local PLINTH_TAG = "FinestPlinth"
local FINEST_PLACES = 3
local finest: { FinestEntry } = {} -- this server's best forges, best first

local rng = Random.new()
local sessions: { [Player]: Session } = {}
local busy: { [BasePart]: Player } = {}
local prompts: { [BasePart]: ProximityPrompt } = {}
local altarPrompts: { [BasePart]: ProximityPrompt } = {}
local pity: { [Player]: number } = {} -- shattered blades in a row
local charges: { [Player]: { [string]: number } } = {} -- Forge.BOOSTS id -> charges left
local cooldownUntil: { [Player]: number } = {}
-- os.clock() of each blade kept in the last hour, by UserId: kept on leave, so rejoining this server keeps the count
local keptAt: { [number]: { number } } = {}

local function roll(): number
	return rng:NextNumber()
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function getCharges(player: Player, boost: Forge.Boost): number
	local held = charges[player]
	return if held then held[boost.id] or 0 else 0
end

local function setCharges(player: Player, boost: Forge.Boost, n: number)
	local held = charges[player]
	if not held then
		held = {}
		charges[player] = held
	end
	held[boost.id] = n
	player:SetAttribute(boost.attribute, n)
end

local function spendCharge(player: Player, id: string)
	local boost = Forge.boost(id)
	if boost then
		setCharges(player, boost, math.max(0, getCharges(player, boost) - 1))
	end
end

local function chargesOf(player: Player, id: string): number
	local boost = Forge.boost(id)
	return if boost then getCharges(player, boost) else 0
end

local function freeAnvil(anvil: BasePart)
	busy[anvil] = nil
	anvil:SetAttribute("Forger", "")
	local prompt = prompts[anvil]
	if prompt then
		prompt.Enabled = true
	end
end

-- Ends a session: spends the Steady / Long Heat charges of a forge that landed a strike, frees the anvil, starts the cooldown.
local function endSession(player: Player, session: Session)
	if sessions[player] ~= session then
		return
	end
	sessions[player] = nil
	if session.blade.landed > 0 then
		if session.blade.steady then
			spendCharge(player, "Steady")
		end
		if session.blade.longHeat then
			spendCharge(player, "LongHeat")
		end
	end
	cooldownUntil[player] = now() + Forge.COOLDOWN
	freeAnvil(session.anvil)
end

local function nearPart(player: Player, part: BasePart): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and humanoid.Health > 0 and root and root:IsA("BasePart")) then
		return false
	end
	return (root.Position - part.Position).Magnitude <= Forge.MAX_DISTANCE
end

-- Writes the top three onto the FinestPlinth parts by their Place attribute ("" for an empty place).
local function writeFinest()
	for _, plinth in CollectionService:GetTagged(PLINTH_TAG) do
		local place = plinth:GetAttribute("Place")
		local entry = if type(place) == "number" then finest[place] else nil
		plinth:SetAttribute("ItemName", if entry then entry.base else "")
		plinth:SetAttribute("Rarity", if entry then entry.rarity else "")
		plinth:SetAttribute("Mutation", if entry and entry.mutation then entry.mutation else "")
		plinth:SetAttribute("Forger", if entry then entry.forger else "")
	end
end

local function recordFinest(entry: FinestEntry)
	table.insert(finest, entry)
	table.sort(finest, Forge.better)
	while #finest > FINEST_PLACES do
		table.remove(finest)
	end
	writeFinest()
end

-- Banks the blade (Inventory item, mutation, announcement), or cancels when no strike landed.
local function bank(player: Player, session: Session)
	if sessions[player] ~= session then
		return
	end
	if session.blade.landed == 0 or session.tool then -- a tool job stopped early takes nothing
		endSession(player, session)
		if player.Parent == Players then
			Net.fire("Forge.Cancel", player, session.anvil)
		end
		return
	end
	Journal.count(player, "forge", 1)
	local rarity = Forge.rarityFor(session.blade.value)
	local mutation = Mutations.roll(roll, WorldClock.conditions())
	if session.keeps then -- over the hourly cap the shard and blessing wait for a blade that is kept
		if player:GetAttribute("StarShard") == true then -- Starfall: the shard makes this forge Starforged
			mutation = STARFORGED
			player:SetAttribute("StarShard", nil)
		else
			local blessing = player:GetAttribute("ForgeBlessing") -- FogPaths shrine (server-set): a mutation id
			if type(blessing) == "string" and Mutations.get(blessing) then
				mutation = blessing
				player:SetAttribute("ForgeBlessing", nil)
			end
		end
	end
	local kept = false
	if session.keeps then
		kept = Inventory.add(player, Forge.itemId(rarity.id), 1)
		if kept then
			table.insert(keptAt[player.UserId], os.clock())
		else
			-- shortcut: a full inventory loses the item but the forge is still announced; add a refund when bags can fill.
			warn(`[Forge] {player.DisplayName}'s {rarity.id} blade could not be added to the inventory`)
		end
	end
	if session.keeps then -- an over-cap forge leaves pity alone, so it can't be farmed while capped
		pity[player] = 0
	end
	Net.fireAll("Forge.Result", session.anvil, {
		name = player.DisplayName,
		userId = player.UserId,
		rarity = rarity.id,
		base = session.base,
		mutation = mutation,
	})
	if kept then
		recordFinest({
			rarity = rarity.id,
			mutation = mutation,
			at = now(),
			base = session.base,
			forger = player.DisplayName,
		})
	end
	print(
		`[Forge] {player.DisplayName} banked {mutation or ""} {rarity.id} {session.base} (value {session.blade.value})`
	)
	endSession(player, session)
end

local function shatter(player: Player, session: Session)
	if sessions[player] ~= session then
		return
	end
	if session.tool then
		Gathering.shatter(player, session.tool)
	elseif session.keeps then
		pity[player] = (pity[player] or 0) + 1
	end
	local rarity = Forge.rarityFor(session.blade.value)
	Net.fireAll("Forge.Shatter", session.anvil, {
		name = player.DisplayName,
		rarity = rarity.id,
		base = session.base,
	})
	print(`[Forge] {player.DisplayName} shattered {rarity.id} {session.base}`)
	endSession(player, session)
end

-- True while the forger is alive, in range, on the same character, and the anvil is in the world.
local function valid(player: Player, session: Session): boolean
	return sessions[player] == session
		and player.Parent == Players
		and player.Character == session.character
		and session.anvil:IsDescendantOf(workspace)
		and nearPart(player, session.anvil)
		and os.clock() - session.lastActive <= Forge.IDLE_SECONDS
		-- materials are asked for on every check, so putting them down cannot make a shatter free
		and (
			session.tool == nil
			or (
				session.held ~= nil
				and session.held.Parent == session.character
				and Gathering.canRaise(player, session.tool)
			)
		)
end

local function open(player: Player, session: Session, tempered: boolean, resetIn: number)
	sessions[player] = session
	busy[session.anvil] = player
	session.anvil:SetAttribute("Forger", player.DisplayName)
	prompts[session.anvil].Enabled = false
	Net.fire("Forge.Begin", player, session.anvil, {
		base = session.base,
		tempered = tempered,
		keeps = session.keeps,
		resetIn = resetIn,
		tool = session.tool,
	})
end

-- The pickaxe or axe in the player's hand, if any.
local function heldTool(player: Player): Tool?
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	return if tool and table.find(GatheringConfig.TOOLS, tool.Name) then tool else nil
end

-- A tool job: a plain blade whose value raises the tool's tier. No keep, pity, charge or mutation touches it.
local function beginTool(player: Player, anvil: BasePart, held: Tool)
	local tier = Gathering.nextTier(player, held.Name)
	if not tier or not Gathering.canRaise(player, held.Name) then
		return
	end
	open(player, {
		anvil = anvil,
		character = player.Character,
		base = `{tier.name} {held.Name}`,
		keeps = true,
		blade = Forge.newBlade(false, false, false),
		lastActive = os.clock(),
		tool = held.Name,
		held = held,
		tier = tier,
	}, false, 0)
end

local function begin(player: Player, anvil: BasePart)
	if sessions[player] or busy[anvil] or now() < (cooldownUntil[player] or 0) or not nearPart(player, anvil) then
		return
	end
	if not PlayerData.get(player) then -- the save is not loaded: a banked blade would be lost
		return
	end
	local held = heldTool(player)
	if held then
		beginTool(player, anvil, held)
		return
	end
	-- shortcut: the cap is per server (in memory), a server hop resets it; save the keep times if macros hop servers.
	local times = keptAt[player.UserId]
	if not times then
		times = {}
		keptAt[player.UserId] = times
	end
	local keeps, resetIn = Forge.canKeep(times, os.clock())
	local base = Forge.BASES[rng:NextInteger(1, #Forge.BASES)]
	-- over the cap nothing is spent: no Tempered forge, no charges, no shard or blessing (see bank)
	local tempered = keeps and (pity[player] or 0) >= Forge.PITY
	if tempered then
		pity[player] = 0
	end
	open(player, {
		anvil = anvil,
		character = player.Character,
		base = base,
		keeps = keeps,
		blade = Forge.newBlade(
			tempered,
			keeps and chargesOf(player, "Steady") > 0,
			keeps and chargesOf(player, "LongHeat") > 0
		),
		lastActive = os.clock(),
	}, tempered, resetIn)
end

local function setupAnvil(instance: Instance)
	if not instance:IsA("BasePart") or prompts[instance] or instance:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Forge"
	prompt.ObjectText = "Anvil"
	prompt.MaxActivationDistance = Forge.PROMPT_DISTANCE
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Enabled = not busy[instance]
	prompt.Parent = instance
	prompts[instance] = prompt
	instance:SetAttribute("Forger", "")
	prompt.Triggered:Connect(function(player)
		begin(player, instance)
	end)
end

local function removeAnvil(instance: Instance)
	local forger = if instance:IsA("BasePart") then busy[instance] else nil
	local session = if forger then sessions[forger] else nil
	if forger and session then
		bank(forger, session)
	end
	local prompt = prompts[instance :: BasePart]
	if prompt then
		prompt:Destroy()
		prompts[instance :: BasePart] = nil
	end
end

-- The altar panel opens on the client; the server only supplies the prompt.
local function setupAltar(instance: Instance)
	if not instance:IsA("BasePart") or altarPrompts[instance] then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Offer blades"
	prompt.ObjectText = "Forge Altar"
	prompt.MaxActivationDistance = Forge.PROMPT_DISTANCE
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = instance
	altarPrompts[instance] = prompt
end

local function removeAltar(instance: Instance)
	local prompt = altarPrompts[instance :: BasePart]
	if prompt then
		prompt:Destroy()
		altarPrompts[instance :: BasePart] = nil
	end
end

local function nearAltar(player: Player): boolean
	for _, altar in CollectionService:GetTagged(ALTAR_TAG) do
		if altar:IsA("BasePart") and nearPart(player, altar) then
			return true
		end
	end
	return false
end

local function onStrike(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	if not valid(player, session) then
		bank(player, session)
		return
	end
	local blade = session.blade
	local at = os.clock()
	local ward = session.tool == nil and session.keeps and chargesOf(player, "Ward") > 0
	local outcome = Forge.strike(blade, at, roll, ward)
	if outcome == "Ignored" then
		return
	end
	if outcome == "Shattered" then
		shatter(player, session)
		return
	end
	if outcome == "Warded" then
		spendCharge(player, "Ward")
	end
	session.lastActive = at
	Net.fireAll("Forge.Hit", session.anvil, {
		value = blade.value,
		rarity = Forge.rarityFor(blade.value).id,
		heat = blade.heat,
		hotFor = math.max(0, blade.hotUntil - at),
		risk = Forge.risk(blade, at),
		riskAfter = Forge.risk(blade, blade.hotUntil), -- the chance once White-hot ends
		warded = outcome == "Warded",
	})
	local tool, tier = session.tool, session.tier
	if tool and tier then
		if blade.value >= tier.value then
			local level = Gathering.raise(player, tool)
			if not level then
				bank(player, session) -- cancels: the materials are gone
				return
			end
			endSession(player, session)
			Net.fireAll("Forge.Tooled", session.anvil, {
				name = player.DisplayName,
				userId = player.UserId,
				tool = tool,
				tier = level,
			})
		end
	elseif blade.value >= Forge.MAX_VALUE then
		bank(player, session)
	end
end

local function onStop(player: Player)
	local session = sessions[player]
	if session then
		bank(player, session)
	end
end

local function onOffer(player: Player, boostId: string)
	local boost = Forge.boost(boostId)
	if not boost then
		return
	end
	local ok = false
	local message
	if not nearAltar(player) then
		message = "Stand at the Forge Altar to offer blades."
	elseif getCharges(player, boost) + boost.charges > boost.cap then
		message = `{boost.name} is full.`
	elseif not Inventory.remove(player, boost.cost, boost.count) then
		message = "You need more blades for that offering."
	else
		setCharges(player, boost, getCharges(player, boost) + boost.charges)
		ok = true
		message = `{boost.name}: {getCharges(player, boost)} charges`
	end
	Net.fire("Forge.Offered", player, ok, message)
end

local function resetCharges(player: Player)
	charges[player] = nil
	for _, boost in Forge.BOOSTS do
		player:SetAttribute(boost.attribute, 0)
	end
end

local ForgeSystem = {}

function ForgeSystem.start()
	for _, name in
		{ "Forge.Begin", "Forge.Hit", "Forge.Shatter", "Forge.Result", "Forge.Cancel", "Forge.Offered", "Forge.Tooled" }
	do
		Net.declare(name)
	end
	local noArgs = function(_player: Player, ...: any)
		return select("#", ...) == 0
	end
	Net.on("Forge.Strike", { check = noArgs, perSecond = STRIKES_PER_SECOND }, onStrike)
	Net.on("Forge.Stop", { check = noArgs, perSecond = 2 }, onStop)
	Net.on("Forge.Offer", {
		check = function(_player: Player, ...: any)
			local boostId = ...
			return select("#", ...) == 1 and type(boostId) == "string" and Forge.boost(boostId) ~= nil
		end,
		perSecond = 2,
	}, onOffer)

	Players.PlayerAdded:Connect(resetCharges)
	for _, player in Players:GetPlayers() do
		resetCharges(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		sessions[player] = nil -- the blade is lost; no bank
		for anvil, forger in busy do
			if forger == player then
				freeAnvil(anvil)
			end
		end
		pity[player] = nil
		charges[player] = nil
		cooldownUntil[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(WATCHDOG_INTERVAL)
			for player, session in sessions do
				if not valid(player, session) then
					bank(player, session)
				end
			end
		end
	end)

	writeFinest() -- plinths read "" not nil before the first forge
	CollectionService:GetInstanceAddedSignal(PLINTH_TAG):Connect(writeFinest)
	CollectionService:GetInstanceAddedSignal(ANVIL_TAG):Connect(setupAnvil)
	CollectionService:GetInstanceRemovedSignal(ANVIL_TAG):Connect(removeAnvil)
	CollectionService:GetInstanceAddedSignal(ALTAR_TAG):Connect(setupAltar)
	CollectionService:GetInstanceRemovedSignal(ALTAR_TAG):Connect(removeAltar)
	for _, instance in CollectionService:GetTagged(ANVIL_TAG) do
		setupAnvil(instance)
	end
	for _, instance in CollectionService:GetTagged(ALTAR_TAG) do
		setupAltar(instance)
	end
end

return ForgeSystem
