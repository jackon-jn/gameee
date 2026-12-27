--!strict
-- What each admin command does (docs/spec/PHASE1.md, Admin commands). init.luau has asked Server.Admins and
-- Shared.AdminCommands before it calls one, so the arguments here have the right keys, types and ranges. A command acts
-- on its caller or on the world, never on another player. Each returns whether it worked and a line for the caller.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AdminCommands = require(ReplicatedStorage.Shared.AdminCommands)
local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local Items = require(ReplicatedStorage.Shared.Items)
local ManaConfig = require(ReplicatedStorage.Shared.Mana)
local Realms = require(ReplicatedStorage.Shared.Realms)
local Systems = script.Parent.Parent
local FallDamage = require(Systems.FallDamage)
local Inventory = require(Systems.Inventory)
local PlayerData = require(Systems.PlayerData)
local Reputation = require(Systems.Reputation)
local RoamingBoss = require(Systems.RoamingBoss)
local RoamingMiniBoss = require(Systems.RoamingMiniBoss)
local WeaponLab = require(Systems.WeaponLab)
local WorldClock = require(Systems.WorldClock)
local WorldEvent = require(Systems.WorldEvent)
local Eclipse = require(Systems.WorldEvent.Eclipse)

type Args = { [string]: any }
type Run = (player: Player, args: Args) -> (boolean, string)

local STREAM_TIMEOUT = 8 -- seconds a slow client gets to load the ground before it is let go
local RAY_LIFT = 60 -- studs above a waystone's landing the ground is looked for
local TERRAIN_TOP = 2000 -- studs, above every mountain
local LOW_ROOF = 12 -- studs above the terrain: a bridge counts as ground there, a tree top does not
local ANCHOR_LIFT = 3 -- studs above a realm's arrival mark, as LandmarkPortals
local ISLE_EDGE = 50 -- studs from the middle of the first isle, which is open there
local BESIDE = 4 -- studs from another player

local NO_DATA = "Your data is not loaded yet"
local DEAD = "You need a living character"
local ON_THE_WAY = "You are already on the way"
local SEATED = "Stand up first"

local moving: { [Player]: boolean } = {}

local function living(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return character, humanoid, root
	end
	return nil, nil, nil
end

-- What a player can stand on: no character, and nothing one walks through.
local function solid(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	for _, player in Players:GetPlayers() do
		if player.Character then
			params:AddToFilter(player.Character)
		end
	end
	return params
end

local function groundBelow(from: Vector3): Vector3?
	local hit = workspace:Raycast(from, Vector3.new(0, -200, 0), solid())
	return if hit then hit.Position else nil
end

local function tagged(tag: string, attribute: string, value: string): BasePart?
	for _, inst in CollectionService:GetTagged(tag) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) and inst:GetAttribute(attribute) == value then
			return inst
		end
	end
	return nil
end

-- The ground at one of AdminCommands.PLACES, or nil if this server has none there.
local function groundAt(id: string): Vector3?
	if id == "SkyRealm" then
		local isle = Realms.ISLES[1]
		return groundBelow(Vector3.new(isle.at.X + ISLE_EDGE, isle.y + RAY_LIFT, isle.at.Y))
	elseif id == "Underworld" then
		local mark = tagged("InteriorAnchor", "LandmarkId", Realms.UNDERWORLD.portal)
		return if mark then groundBelow(mark.Position + Vector3.new(0, ANCHOR_LIFT, 0)) else nil
	end
	local stone = tagged("Waystone", "WaystoneId", id)
	local landing = stone and stone:GetAttribute("Landing")
	if typeof(landing) == "Vector3" then
		return groundBelow(landing + Vector3.new(0, RAY_LIFT, 0))
	end
	for _, place in AdminCommands.PLACES do
		if place.id == id and place.at then
			local onlyTerrain = RaycastParams.new()
			onlyTerrain.FilterType = Enum.RaycastFilterType.Include
			onlyTerrain.FilterDescendantsInstances = { workspace.Terrain }
			local top = Vector3.new(place.at.X, TERRAIN_TOP, place.at.Y)
			local hit = workspace:Raycast(top, Vector3.new(0, -2 * TERRAIN_TOP, 0), onlyTerrain)
			return if hit then groundBelow(hit.Position + Vector3.new(0, LOW_ROOF, 0)) else nil
		end
	end
	return nil
end

-- Next to `root`, or right where it is when a wall or a drop is beside it.
local function beside(root: BasePart): Vector3
	local side = root.CFrame.RightVector * BESIDE
	local ground = groundBelow(root.Position + side)
	if
		not ground
		or root.Position.Y - ground.Y > BodyConfig.LARGE_DROP
		or workspace:Raycast(root.Position, side, solid())
	then
		return root.Position
	end
	return root.Position + side
end

local function travel(player: Player, args: Args): (boolean, string)
	local character, humanoid, root = living(player)
	if not (character and humanoid and root) then
		return false, DEAD
	elseif moving[player] or player:GetAttribute("Travelling") then
		return false, ON_THE_WAY
	elseif humanoid.SeatPart then
		return false, SEATED -- a seat is welded to its rider: the boat would come along, with whoever is on it
	end
	local legs = if humanoid.RigType == Enum.HumanoidRigType.R6 then 2 else humanoid.HipHeight
	local lift = Vector3.new(0, legs + root.Size.Y / 2, 0)
	local target: Vector3
	if args.player then
		local other = Players:GetPlayerByUserId(args.player)
		if not other or other == player then
			return false, "No such player in this server"
		end
		local _, _, otherRoot = living(other)
		if not otherRoot then
			return false, "That player is not alive"
		end
		target = beside(otherRoot)
		-- a cheater moves their own body anywhere, so where they stand is checked like typed numbers
		if not AdminCommands.valid("goto", { x = target.X, y = target.Y, z = target.Z }) then
			return false, "That player is outside the world"
		end
	elseif args.place then
		local ground = groundAt(args.place)
		if not ground then
			return false, `No ground found at {args.place}`
		end
		target = ground + lift
	else
		target = Vector3.new(args.x, args.y, args.z) + lift
	end

	player:SetAttribute("AdminFly", nil) -- no flight lives through a teleport
	player:SetAttribute("AdminNoclip", nil)
	moving[player] = true
	root.Anchored = true
	pcall(player.RequestStreamAroundAsync, player, target, STREAM_TIMEOUT)
	moving[player] = nil
	root.Anchored = false
	if player.Character ~= character or humanoid.Health <= 0 then
		return false, DEAD
	elseif humanoid.SeatPart then
		return false, SEATED
	end
	local _, facing = root.CFrame:ToOrientation()
	character:PivotTo(CFrame.new(target) * CFrame.Angles(0, facing, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	FallDamage.forget(player)
	return true, "You are there"
end

local function power(attribute: string, name: string): Run
	return function(player: Player, args: Args): (boolean, string)
		if args.on and not living(player) then
			return false, DEAD
		elseif args.on and moving[player] then
			return false, ON_THE_WAY
		end
		player:SetAttribute(attribute, if args.on then true else nil)
		if not args.on then
			FallDamage.forget(player)
		end
		return true, `{name} {if args.on then "on" else "off"}`
	end
end

local function give(player: Player, id: string, n: number): (boolean, string)
	if Inventory.add(player, id, n) then
		return true, `{n} x {Items[id].name}`
	end
	return false, if PlayerData.get(player) then `Full: you have {Inventory.count(player, id)}` else NO_DATA
end

local STATS: { [string]: (player: Player, value: number) -> (boolean, string) } = {
	Health = function(player: Player, value: number): (boolean, string)
		local _, humanoid = living(player)
		if not humanoid then
			return false, DEAD
		elseif value > humanoid.MaxHealth then
			return false, `Your health goes up to {math.floor(humanoid.MaxHealth)}`
		end
		humanoid.Health = value
		return true, `Health {value}`
	end,
	Mana = function(player: Player, value: number): (boolean, string)
		local fullIn = (ManaConfig.MAX - value) / ManaConfig.REGEN
		player:SetAttribute(ManaConfig.ATTRIBUTE, workspace:GetServerTimeNow() + fullIn)
		return true, `Mana {value}`
	end,
	Alignment = function(player: Player, value: number): (boolean, string)
		if Reputation.setScore(player, value) then
			return true, `Alignment {value}`
		end
		return false, NO_DATA
	end,
}

local function forceBoss(id: string, action: string): boolean
	return if id == AdminCommands.GOLEM then RoamingBoss.force(action) else RoamingMiniBoss.force(id, action)
end

local Commands: { [string]: Run } = {
	fly = power("AdminFly", "Fly"),
	noclip = power("AdminNoclip", "Noclip"),
	speed = function(player: Player, args: Args): (boolean, string)
		player:SetAttribute("AdminSpeed", if args.mult == 1 then nil else args.mult)
		return true, `Speed x{args.mult}`
	end,
	["goto"] = travel,
	weapon = function(player: Player, args: Args): (boolean, string)
		if not WeaponLab.pick(player, args.id) then
			return false, DEAD
		end
		return true, if args.id == "" then "Weapon put away" else "Weapon in hand"
	end,
	give = function(player: Player, args: Args): (boolean, string)
		return give(player, args.item, args.n)
	end,
	take = function(player: Player, args: Args): (boolean, string)
		if Inventory.remove(player, args.item, args.n) then
			return true, `{args.n} x {Items[args.item].name} gone`
		end
		return false, `You have {Inventory.count(player, args.item)}`
	end,
	gear = function(player: Player, args: Args): (boolean, string)
		return give(player, args.id, 1)
	end,
	gold = function(player: Player, args: Args): (boolean, string)
		local done = if args.n > 0
			then Inventory.addGold(player, args.n)
			else Inventory.spendGold(player, math.min(Inventory.gold(player), -args.n))
		return done, `You have {Inventory.gold(player)} gold`
	end,
	stat = function(player: Player, args: Args): (boolean, string)
		return STATS[args.stat](player, args.value)
	end,
	hour = function(_player: Player, args: Args): (boolean, string)
		WorldClock.forceHour(args.hour)
		return true, `Hour {args.hour}`
	end,
	weather = function(_player: Player, args: Args): (boolean, string)
		return WorldClock.forceWeather(args.id), `Weather {args.id}`
	end,
	eclipse = function(_player: Player, args: Args): (boolean, string)
		Eclipse.force(args.on)
		return true, `Eclipse {if args.on then "on" else "off"}`
	end,
	boss = function(_player: Player, args: Args): (boolean, string)
		local ids: { string } = if args.id == AdminCommands.RANDOM
			then table.clone(AdminCommands.BOSSES)
			else { args.id }
		Random.new():Shuffle(ids)
		for _, id in ids do
			if forceBoss(id, args.action) then
				return true, `{id}: {args.action}`
			end
		end
		return false, if args.action == "spawn" then "Already standing" else "None is standing"
	end,
	event = function(_player: Player, args: Args): (boolean, string)
		if WorldEvent.force(args.site, args.action) then
			return true, `{args.site}: {args.action}`
		end
		return false, if args.action == "start" then "An event is running" else "No event runs there"
	end,
}

return Commands
