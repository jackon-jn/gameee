--!strict
-- Fishing, the fish merchant and cooking fish (docs/MVP-SPEC.md "Fishing"). The client sends where it casts and when its
-- reel button changed; the server finds the water, times the bite, rolls species and weight, replays the reel game and
-- owns every fish, coin and meal. Saved under "Fishing": each fish keeps its own weight.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local FishData = require(ReplicatedStorage.Shared.FishData)
local FishingConfig = require(ReplicatedStorage.Shared.FishingConfig)
local FishingSim = require(ReplicatedStorage.Shared.FishingSim)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Net = require(ReplicatedStorage.Shared.Net)
local BodyGear = require(script.Parent.BodyGear)
local Inventory = require(script.Parent.Inventory)
local MemoryBook = require(script.Parent.MemoryBook)
local PlayerData = require(script.Parent.PlayerData)
local Rod = require(script.Rod)
local Townsfolk = require(script.Parent.Townsfolk)
local WorldClock = require(script.Parent.WorldClock)

-- fish: {u = its own number, id = species, g = grams}; best: species id -> heaviest grams; landed: fish ever caught
PlayerData.register("Fishing", { fish = {}, nextId = 1, landed = 0, best = {} })

type Save = { fish: { FishingConfig.Caught }, nextId: number, landed: number, best: { [string]: number } }
type Session = {
	phase: string, -- "Floating", "Bite" or "Reel"
	tool: Tool,
	bobber: Part,
	water: string,
	untilAt: number, -- os.clock() at which the phase ends by itself
	startedAt: number, -- of the reel game
	seed: number,
	fish: FishData.Fish?,
	rating: string?, -- of the cast, read from its length; it only changes the wait
	shakes: number, -- in this wait
	shakeAt: number, -- os.clock() of the last one
}

local STEP = 0.2
local RAY_UP, RAY_DOWN, BED_DOWN = 15, 130, 600
local CAST_STEP = 4 -- studs between the spots a cast tries on its way back
local HOLD = 2 -- seconds a landed fish is held up
local KEEP_RANK = 5 -- "sell all" leaves Legendary and Mythic fish; they sell one at a time

-- Who keeps which stall: the one whose `at` is nearest to the FishMerchant post.
local FISHMONGERS = {
	{
		name = "Tobin",
		title = "the Fishmonger",
		skin = Color3.fromRGB(196, 148, 112),
		shirt = Color3.fromRGB(58, 92, 112),
		trousers = Color3.fromRGB(70, 56, 44),
		at = HubLayout.FISH_STALL,
	},
	{
		name = "Jory",
		title = "the Fish Peddler",
		skin = Color3.fromRGB(150, 106, 78),
		shirt = Color3.fromRGB(122, 74, 52),
		trousers = Color3.fromRGB(58, 62, 66),
		at = Vector2.new(-651, 932), -- the broken cart on the Forest Well road (tools/world/MapBuilder/RoadStops.luau, FishCart)
	},
}

local rng = Random.new() -- fish and weights
local openRng = Random.new() -- what the client sees or can ask for at will: bite waits and reel seeds
local sessions: { [Player]: Session } = {}

local function saved(player: Player): Save?
	local data = PlayerData.get(player)
	return if data then data.Fishing else nil
end

local function syncCreel(player: Player, save: Save)
	Net.fire("Fishing.Creel", player, { fish = save.fish, best = save.best })
end

local function aliveRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

local function heldRod(player: Player): Tool?
	local tool = player.Character and player.Character:FindFirstChild(FishingConfig.TOOL_NAME)
	return if tool and tool:IsA("Tool") then tool else nil
end

local function stop(player: Player, reason: string)
	local session = sessions[player]
	if session then
		sessions[player] = nil
		session.bobber:Destroy()
		Net.fire("Fishing.State", player, "Over", { reason = reason })
	end
end

-- The water under (x, z) near the player's height: its surface and its depth.
local function findWater(root: BasePart, target: Vector3): (Vector3?, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local from = Vector3.new(target.X, root.Position.Y + RAY_UP, target.Z)
	local surface = workspace:Raycast(from, Vector3.new(0, -RAY_DOWN, 0), params)
	if not surface or surface.Material ~= Enum.Material.Water then
		return nil, 0
	end
	params.IgnoreWater = true
	local bed = workspace:Raycast(surface.Position, Vector3.new(0, -BED_DOWN, 0), params)
	return surface.Position, if bed then bed.Distance else BED_DOWN
end

-- Where a cast lands: its target, or the first deep enough water on the way back to the player, so a cast that flies
-- over a small pond still drops into it.
local function landing(root: BasePart, flat: Vector3): (Vector3?, number)
	local length = flat.Magnitude
	for back = 0, math.max(0, length - FishingConfig.MIN_CAST), CAST_STEP do
		local along = if back == 0 then flat else flat * (1 - back / length)
		local surface, depth = findWater(root, root.Position + along)
		if surface and depth >= FishingConfig.MIN_DEPTH then
			return surface, depth
		end
	end
	return nil, 0
end

local function startWait(player: Player, session: Session, save: Save)
	session.phase = "Floating"
	session.shakes = 0
	session.untilAt = os.clock()
		+ (
			if save.landed == 0
				then FishingConfig.FIRST_BITE_WAIT
				else FishingConfig.biteWait(openRng:NextNumber(), session.rating)
		)
	Net.fire("Fishing.State", player, "Floating", { water = session.water })
end

-- Moves one session along until it ends or another takes its place.
local function watch(player: Player, session: Session)
	while sessions[player] == session do
		task.wait(STEP)
		if sessions[player] ~= session then
			return
		end
		local root, save = aliveRoot(player), saved(player)
		if not root or not save or session.tool.Parent ~= player.Character then
			return stop(player, "Away")
		elseif (root.Position - session.bobber.Position).Magnitude > FishingConfig.LEAVE_RANGE then
			return stop(player, "Snapped")
		end
		if os.clock() >= session.untilAt then
			if session.phase == "Floating" then
				session.phase = "Bite"
				session.untilAt = os.clock() + FishingConfig.BITE_WINDOW + FishingConfig.PING_GRACE
				Net.fire("Fishing.State", player, "Bite")
			elseif session.phase == "Bite" then
				startWait(player, session, save) -- missed it: the bobber stays out for the next one
			else
				return stop(player, "Escaped")
			end
		end
	end
end

local function cast(player: Player, target: Vector3)
	local root, tool, save = aliveRoot(player), heldRod(player), saved(player)
	if sessions[player] or not root or not tool or not save then
		return
	end
	local flat = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if flat.Magnitude > FishingConfig.MAX_CAST + FishingConfig.CAST_SLACK then
		return
	end
	if #save.fish >= FishingConfig.MAX_FISH then
		Net.fire("Fishing.State", player, "Over", { reason = "Full" })
		return
	end
	local surface, depth = landing(root, flat)
	if not surface then
		Net.fire("Fishing.State", player, "Over", { reason = "Dry" })
		return
	end
	local session: Session = {
		phase = "Floating",
		tool = tool,
		bobber = Rod.bobber(player, tool, surface),
		water = FishingConfig.waterAt(surface, depth),
		untilAt = 0,
		startedAt = 0,
		seed = 0,
		fish = nil,
		rating = FishingConfig.rate(FishingConfig.chargeOf(flat.Magnitude)).id,
		shakes = 0,
		shakeAt = 0,
	}
	sessions[player] = session
	startWait(player, session, save)
	task.spawn(watch, player, session)
end

-- Brings the bite sooner; never later, and never leaves less than the floor.
local function shake(player: Player)
	local session, now = sessions[player], os.clock()
	if
		not session
		or session.phase ~= "Floating"
		or session.shakes >= FishingConfig.SHAKE_MAX
		or now - session.shakeAt < FishingConfig.SHAKE_EVERY
	then
		return
	end
	session.shakes += 1
	session.shakeAt = now
	local least = math.min(session.untilAt, now + FishingConfig.SHAKE_FLOOR)
	session.untilAt = math.max(least, session.untilAt - FishingConfig.SHAKE_CUT)
end

local function hook(player: Player)
	local session, save = sessions[player], saved(player)
	if not session or not save or session.phase ~= "Bite" then
		return
	end
	local luck = player:GetAttribute("FishingLuck")
	local first = save.landed == 0 -- roll 0 is always a Common
	local fish = FishData.pick(
		session.water,
		WorldClock.conditions(),
		(if type(luck) == "number" then luck else 1) * BodyGear.luck(player),
		if first then 0 else rng:NextNumber()
	)
	if not fish then
		return stop(player, "Escaped")
	end
	session.phase = "Reel"
	session.fish = fish
	session.seed = openRng:NextInteger(1, 2147483646)
	session.startedAt = os.clock()
	session.untilAt = os.clock() + FishingSim.MAX_TICKS / FishingSim.TICKS_PER_SECOND + FishingConfig.REEL_GRACE
	Net.fire("Fishing.State", player, "Reel", { rarity = fish.rarity, seed = session.seed })
end

local function land(player: Player, save: Save, fish: FishData.Fish)
	local grams = FishData.weigh(fish, rng:NextNumber())
	local caught: FishingConfig.Caught = { u = save.nextId, id = fish.id, g = grams }
	local best = save.best[fish.id]
	save.nextId += 1
	save.landed += 1
	table.insert(save.fish, caught)
	if best == nil or grams > best then
		save.best[fish.id] = grams
	end
	Net.fire("Fishing.Landed", player, caught, best == nil, best ~= nil and grams > best)
	if save.landed == 1 then
		MemoryBook.record(player, "fish:first", `Landed a first fish: {fish.name}, {FishData.weightText(grams)}.`)
	elseif best == nil and FishData.RARITY[fish.rarity].rank >= KEEP_RANK then
		MemoryBook.record(
			player,
			`fish:{fish.id}`,
			`Landed the {fish.rarity} {fish.name}, {FishData.weightText(grams)}.`
		)
	end
end

-- Every client draws the fish in the angler's left hand while the character carries this attribute.
local function holdUp(player: Player, fish: FishData.Fish)
	local character = player.Character
	if character then
		character:SetAttribute("HeldFish", fish.id)
		task.delay(HOLD, function()
			if character:GetAttribute("HeldFish") == fish.id then
				character:SetAttribute("HeldFish", nil)
			end
		end)
	end
end

local function done(player: Player, flips: { number })
	local session, save = sessions[player], saved(player)
	local fish = session and session.fish
	if not session or not save or not fish or session.phase ~= "Reel" then
		return
	end
	local result, ticks = FishingSim.replay(FishingSim.PARAMS[fish.rarity], session.seed, flips)
	local played = os.clock() - session.startedAt -- latency only makes this longer
	if result ~= "Won" or ticks / FishingSim.TICKS_PER_SECOND > played then -- lost, or answered faster than it plays
		return stop(player, "Escaped")
	end
	if #save.fish >= FishingConfig.MAX_FISH then
		return stop(player, "Full")
	end
	stop(player, "Landed")
	land(player, save, fish)
	holdUp(player, fish)
end

local function near(player: Player, tag: string): boolean
	local root = aliveRoot(player)
	if root then
		for _, thing in CollectionService:GetTagged(tag) do
			if
				thing:IsA("PVInstance")
				and (thing:GetPivot().Position - root.Position).Magnitude <= FishingConfig.SERVER_RANGE
			then
				return true
			end
		end
	end
	return false
end

-- Keeps every fish `gone` does not name, in place: the save's own table is never swapped.
local function takeOut(save: Save, gone: { [number]: boolean })
	local kept = 0
	for i = 1, #save.fish do
		local caught = save.fish[i]
		save.fish[i] = nil :: any
		if not gone[caught.u] then
			kept += 1
			save.fish[kept] = caught
		end
	end
end

-- Pays first and takes the fish only when the gold went in; nothing between the two yields.
local function sell(player: Player, uid: number)
	local save = saved(player)
	if not save or not near(player, FishingConfig.MERCHANT_TAG) then
		return
	end
	local gold, count, gone = 0, 0, {}
	for _, caught in save.fish do
		local fish = FishData.BY_ID[caught.id]
		local keep = fish and FishData.RARITY[fish.rarity].rank >= KEEP_RANK
		if caught.u == uid or (uid == 0 and not keep) then
			gold += if fish then FishData.price(fish, caught.g) else 1 -- a species later taken out of the table
			count += 1
			gone[caught.u] = true
		end
	end
	if count == 0 or not Inventory.addGold(player, gold) then
		return
	end
	takeOut(save, gone)
	syncCreel(player, save)
	Net.fire("Fishing.Sold", player, count, gold)
end

local function cook(player: Player, recipeId: string)
	local save = saved(player)
	local recipe = FishingConfig.RECIPE[recipeId]
	if not save or not near(player, FishingConfig.COOK_TAG) then
		return
	end
	local used = FishingConfig.ingredients(recipe, save.fish)
	if not used or not Inventory.add(player, recipe.item, 1) then
		return
	end
	local gone = {}
	for _, caught in used do
		gone[caught.u] = true
	end
	takeOut(save, gone)
	syncCreel(player, save)
	Net.fire("Fishing.Cooked", player, recipe.item)
end

-- A prompt on each merchant and fire; the client opens its own screen when it fires.
local function addPrompt(thing: Instance, name: string, action: string, object: string)
	if thing:FindFirstChild(name) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.Name = name
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.MaxActivationDistance = FishingConfig.USE_RANGE
	prompt.RequiresLineOfSight = false
	prompt.Parent = thing
end

local function fishmonger(thing: Instance)
	local best, bestD = FISHMONGERS[1], math.huge
	if thing:IsA("PVInstance") then
		local p = thing:GetPivot().Position
		for _, person in FISHMONGERS do
			local d = (Vector2.new(p.X, p.Z) - person.at).Magnitude
			if d < bestD then
				best, bestD = person, d
			end
		end
	end
	return best
end

local function finite(v: any): boolean
	return typeof(v) == "Vector3" and v.Magnitude < 1e5 -- false for NaN and infinity too
end

local Fishing = {}

function Fishing.start()
	for _, name in { "Creel", "Landed", "State", "Sold", "Cooked" } do
		Net.declare(`Fishing.{name}`)
	end
	PlayerData.onLoaded(function(player)
		local save = saved(player)
		if save then
			syncCreel(player, save)
		end
	end)

	Net.on("Fishing.Cast", {
		perSecond = 3,
		check = function(_, target)
			return finite(target)
		end,
	}, cast)
	Net.on("Fishing.Shake", {
		perSecond = 3,
		check = function()
			return true
		end,
	}, shake)
	Net.on("Fishing.Hook", {
		perSecond = 5,
		check = function()
			return true
		end,
	}, hook)
	Net.on("Fishing.Done", {
		perSecond = 2,
		check = function(_, flips)
			return FishingSim.validFlips(flips)
		end,
	}, done)
	Net.on("Fishing.Cancel", {
		perSecond = 5,
		check = function()
			return true
		end,
	}, function(player)
		stop(player, "Cancelled")
	end)
	Net.on("Fishing.Sell", {
		perSecond = 5,
		check = function(_, uid)
			return type(uid) == "number" and uid >= 0 and uid % 1 == 0
		end,
	}, sell)
	Net.on("Fishing.Cook", {
		perSecond = 2,
		check = function(_, recipeId)
			return type(recipeId) == "string" and FishingConfig.RECIPE[recipeId] ~= nil
		end,
	}, cook)

	local function each(tag: string, name: string, action: string, object: (thing: Instance) -> string)
		local function bind(thing: Instance)
			addPrompt(thing, name, action, object(thing))
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(bind)
		for _, thing in CollectionService:GetTagged(tag) do
			bind(thing)
		end
	end
	each(FishingConfig.MERCHANT_TAG, "SellFish", "Sell fish", function(thing)
		local person = fishmonger(thing)
		return `{person.name} {person.title}`
	end)
	for _, post in CollectionService:GetTagged(FishingConfig.MERCHANT_TAG) do
		local figure = if post:IsA("BasePart") then Townsfolk.figure(post, fishmonger(post)) else nil
		if figure then
			figure.Parent = workspace
		end
	end
	each(FishingConfig.COOK_TAG, "CookFish", "Cook", function()
		return "Cooking fire"
	end)

	Players.PlayerRemoving:Connect(function(player)
		stop(player, "Away")
	end)

	-- StarterPack gives it on every later spawn; anyone already in gets theirs now.
	local tool = Rod.tool()
	tool.Parent = StarterPack
	for _, player in Players:GetPlayers() do
		local backpack = player:FindFirstChildOfClass("Backpack")
		if player.Character and backpack and not backpack:FindFirstChild(tool.Name) and not heldRod(player) then
			tool:Clone().Parent = backpack
		end
	end
end

return Fishing
