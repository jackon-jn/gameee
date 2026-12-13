--!strict
-- Runs the anvil forging minigame: prompts, server-timed strikes, the result roll and the announcements.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Forge = require(ReplicatedStorage.Shared.Forge)
local Mutations = require(ReplicatedStorage.Shared.Mutations)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldClock = require(script.Parent.WorldClock)

local ANVIL_TAG = "ForgeAnvil"
local MAX_PING_COMPENSATION = 0.3 -- seconds of latency the server will subtract from a strike
local STRIKES_PER_SECOND = 6

type Session = {
	anvil: BasePart,
	character: Model?,
	beats: { number },
	nextBeat: number,
	perfects: number,
	goods: number,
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
local pity: { [Player]: number } = {}
local cooldownUntil: { [Player]: number } = {}

local function roll(): number
	return rng:NextNumber()
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function freeAnvil(anvil: BasePart)
	busy[anvil] = nil
	anvil:SetAttribute("Forger", "")
	anvil:SetAttribute("ForgeUntil", 0)
	local prompt = prompts[anvil]
	if prompt then
		prompt.Enabled = true
	end
end

-- Ends a session (result or cancel): frees the anvil and starts the player's cooldown.
-- A session that ends without a result tells the player with Forge.Cancel.
local function endSession(player: Player, session: Session, cancelled: boolean)
	if sessions[player] ~= session then
		return
	end
	sessions[player] = nil
	cooldownUntil[player] = now() + Forge.COOLDOWN
	freeAnvil(session.anvil)
	if cancelled and player.Parent == Players then
		Net.fire("Forge.Cancel", player, session.anvil)
	end
end

local function nearAnvil(player: Player, anvil: BasePart): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and humanoid.Health > 0 and root and root:IsA("BasePart")) then
		return false
	end
	return (root.Position - anvil.Position).Magnitude <= Forge.MAX_DISTANCE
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

local function resolve(player: Player, session: Session)
	local valid = sessions[player] == session
		and player.Parent == Players
		and player.Character == session.character
		and session.anvil:IsDescendantOf(workspace)
		and nearAnvil(player, session.anvil)
	if not valid then
		endSession(player, session, true)
		return
	end
	local rarity, base = Forge.roll(roll, session.perfects, session.goods, pity[player] or 0)
	local mutation = Mutations.roll(roll, WorldClock.conditions())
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
	pity[player] = if rarity.rank >= Forge.ANNOUNCE_RANK then 0 else (pity[player] or 0) + 1
	Net.fireAll("Forge.Result", session.anvil, {
		name = player.DisplayName,
		userId = player.UserId,
		rarity = rarity.id,
		base = base,
		mutation = mutation,
	})
	recordFinest({ rarity = rarity.id, mutation = mutation, at = now(), base = base, forger = player.DisplayName })
	print(`[Forge] {player.DisplayName} forged {mutation or ""} {rarity.id} {base}`)
	endSession(player, session, false)
end

local function begin(player: Player, anvil: BasePart)
	if sessions[player] or busy[anvil] or now() < (cooldownUntil[player] or 0) or not nearAnvil(player, anvil) then
		return
	end
	local start = now()
	local beats = Forge.beats(roll)
	for i, offset in beats do
		beats[i] = start + offset
	end
	local session: Session = {
		anvil = anvil,
		character = player.Character,
		beats = beats,
		nextBeat = 1,
		perfects = 0,
		goods = 0,
	}
	local resolveAt = beats[#beats] + Forge.RESULT_DELAY
	sessions[player] = session
	busy[anvil] = player
	anvil:SetAttribute("Forger", player.DisplayName)
	anvil:SetAttribute("ForgeUntil", resolveAt)
	prompts[anvil].Enabled = false
	-- pityLeft: forges before the guaranteed one; 0 means this forge is guaranteed Epic or better.
	local pityLeft = math.max(0, Forge.PITY - 1 - (pity[player] or 0))
	Net.fire("Forge.Begin", player, anvil, beats, pityLeft)
	task.delay(resolveAt - now(), function()
		if sessions[player] == session then
			resolve(player, session)
		end
	end)
end

local function setupAnvil(instance: Instance)
	if not instance:IsA("BasePart") or prompts[instance] or instance:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Forge"
	prompt.ObjectText = "Anvil"
	prompt.MaxActivationDistance = Forge.PROMPT_DISTANCE
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Enabled = not busy[instance]
	prompt.Parent = instance
	prompts[instance] = prompt
	instance:SetAttribute("Forger", "")
	instance:SetAttribute("ForgeUntil", 0)
	prompt.Triggered:Connect(function(player)
		begin(player, instance)
	end)
end

local function removeAnvil(instance: Instance)
	local forger = if instance:IsA("BasePart") then busy[instance] else nil
	local session = if forger then sessions[forger] else nil
	if forger and session then
		endSession(forger, session, true)
	end
	local prompt = prompts[instance :: BasePart]
	if prompt then
		prompt:Destroy()
		prompts[instance :: BasePart] = nil
	end
end

local function onStrike(player: Player)
	local session = sessions[player]
	if not session or session.nextBeat > #session.beats then
		return
	end
	-- shortcut: assumes GetNetworkPing is a round trip (the docs do not say); halve it, cap the credit.
	local oneWay = math.clamp(player:GetNetworkPing() / 2, 0, MAX_PING_COMPENSATION)
	local at = now() - oneWay
	-- A beat whose window has fully passed is a Miss, so skipping one never shifts the later grades.
	while session.nextBeat <= #session.beats and at > session.beats[session.nextBeat] + Forge.GOOD do
		session.nextBeat += 1
		Net.fireAll("Forge.Spark", session.anvil, "Miss")
	end
	if session.nextBeat > #session.beats then
		return
	end
	local grade = Forge.grade(at - session.beats[session.nextBeat])
	session.nextBeat += 1
	if grade == "Perfect" then
		session.perfects += 1
	elseif grade == "Good" then
		session.goods += 1
	end
	Net.fireAll("Forge.Spark", session.anvil, grade)
end

local ForgeSystem = {}

function ForgeSystem.start()
	for _, name in { "Forge.Begin", "Forge.Spark", "Forge.Result", "Forge.Cancel" } do
		Net.declare(name)
	end
	Net.on("Forge.Strike", {
		check = function(_player, ...)
			return select("#", ...) == 0
		end,
		perSecond = STRIKES_PER_SECOND,
	}, onStrike)

	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			endSession(player, session, true)
		end
		pity[player] = nil
		cooldownUntil[player] = nil
	end)

	writeFinest() -- plinths read "" not nil before the first forge
	CollectionService:GetInstanceAddedSignal(PLINTH_TAG):Connect(writeFinest)
	CollectionService:GetInstanceAddedSignal(ANVIL_TAG):Connect(setupAnvil)
	CollectionService:GetInstanceRemovedSignal(ANVIL_TAG):Connect(removeAnvil)
	for _, instance in CollectionService:GetTagged(ANVIL_TAG) do
		setupAnvil(instance)
	end
end

return ForgeSystem
