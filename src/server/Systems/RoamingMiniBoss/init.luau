--!strict
-- Roaming ambush mini-bosses (docs/spec/WORLD.md): each WorldLayout.MINIBOSSES entry lurks invisible at its home. A
-- player within emergeRange wakes it; it rises over emergeTime, chases inside its roam radius and swipes after a
-- telegraphed windup. With no player within giveUpRange for giveUpTime, or beyond the roam leash, it walks home and
-- sinks away again. A `nightOnly` boss wakes only at night and walks home at dawn; while it lurks or walks home by day
-- its wounds close at once, so it cannot be worn down in daylight. On death it pays gold and a WardenSigil to everyone
-- who fought it (WorldEvent/Credit) and returns around `respawn` seconds later. The server-wide eclipse (WorldEvent/
-- Eclipse) brings the fallen ones back at once, lets a `nightOnly` one out by day and raises the gold.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local BreakRules = require(ReplicatedStorage.Shared.PartBreaks)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local WorldEventConfig = require(ReplicatedStorage.Shared.WorldEventConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local BossCredit = require(ReplicatedStorage.Shared.BossCredit)
local BossModel = require(script.BossModel)
local BodyGear = require(script.Parent.BodyGear)
local Credit = require(script.Parent.WorldEvent.Credit)
local Eclipse = require(script.Parent.WorldEvent.Eclipse)
local Told = require(script.Parent.WorldEvent.Told)
local Harm = require(script.Parent.Combat.Harm)
local Inventory = require(script.Parent.Inventory)
local JustDodge = require(script.Parent.JustDodge)
local Limbs = require(script.Parent.Limbs)
local MemoryBook = require(script.Parent.MemoryBook)
local Omen = require(script.Parent.Omen)
local PartBreaks = require(script.Parent.PartBreaks)

type Entry = { id: string, home: Vector2, roam: number }

local RAY_UP, RAY_DOWN = 400, 1200
local TURN_RATE = 6 -- radians per second
local HOME_RADIUS = 6
local UPHILL_STOP = 4 -- how near it comes to a player too far above or below to hit
local LURK_SINK = 1 -- transparency while hidden

local function groundY(x: number, z: number, fallback: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, RAY_UP, z), Vector3.new(0, -RAY_DOWN, 0), params)
	return if hit then hit.Position.Y else fallback
end

-- Same read as the WorldClock system; a missing CycleStart counts as day.
local function isNight(): boolean
	local start = workspace:GetAttribute("CycleStart")
	if type(start) ~= "number" then
		return false
	end
	local _, night = WorldClock.phaseAt(workspace:GetServerTimeNow() - start)
	return night
end

-- True at the hours a boss is about: a night-only one also comes out in the server-wide eclipse.
local function abroad(spec: Bosses.Mini): boolean
	return not spec.nightOnly or isNight() or Eclipse.wide()
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

-- Nearest living player root within `range` of `p`, with its distance.
local function nearest(p: Vector3, range: number): (BasePart?, number)
	local best, bestDist = nil, range
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			local d = (root.Position - p).Magnitude
			if d <= bestDist then
				best, bestDist = root, d
			end
		end
	end
	return best, bestDist
end

local function pay(id: string, ledger: BossCredit.Ledger, model: Model, position: Vector3, called: boolean)
	local spec = Bosses.MINI[id]
	local scale = Omen.bossScale(spec.name)
	local gold = spec.gold * scale.gold * (if Eclipse.wide() then WorldEventConfig.ECLIPSE.gold else 1)
	Credit.pay(ledger, position, spec.name, function(player, part)
		BodyGear.winGold(player, math.round(gold * part))
		Inventory.add(player, spec.item, spec.itemCount * scale.item)
		Limbs.bossFelled(player, "Warden", model)
		MemoryBook.record(player, "mini:" .. id, spec.name)
	end)
	Told.fell(spec.name, position, ledger, nil, called)
end

local function swipe(spec: Bosses.Mini, model: Model, humanoid: Humanoid)
	local root = model.PrimaryPart :: BasePart
	local origin = root.Position
	BossModel.setTransparency(model, 0.35) -- flash of the windup
	local function inside(p: Vector3): boolean
		return Bosses.inRing(origin, p, spec.swipeRadius, spec.height)
	end
	local judgeDodges = JustDodge.watch(spec.swipeWindup, inside)
	task.wait(spec.swipeWindup)
	BossModel.setTransparency(model, 0)
	if humanoid.Health <= 0 or not model.Parent or PartBreaks.sinceBreak(model) <= spec.swipeWindup then
		return -- dead, taken away, or a limb broke during the windup: the swipe is lost
	end
	local damage = spec.swipeDamage * BreakRules.swipeScale(BreakRules.count(model, "Arm"))
	for _, player in Players:GetPlayers() do
		local theirs = rootOf(player)
		local victim = player.Character
		if theirs and victim and inside(theirs.Position) then
			local done = Harm.deal(model, victim, damage, "weapon")
			if done > 0 then
				Limbs.hit(player, done, "Swipe", origin)
			end
		end
	end
	judgeDodges()
end

-- By boss id. `forced` (RoamingMiniBoss.force) ends a life without a reward, or the wait for the next one.
local standing: { [string]: boolean } = {}
local forced: { [string]: boolean } = {}

-- One life: lurk, ambush, chase, go home, repeat until it dies or is forced to end. Only a death pays. `called`: an admin
-- brought this one.
local function live(entry: Entry, spec: Bosses.Mini, model: Model, called: boolean)
	local homeY = groundY(entry.home.X, entry.home.Y, 0)
	local home = Vector3.new(entry.home.X, homeY, entry.home.Y) -- at ground height: the wake-up check is a 3D distance
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	-- PivotTo moves every part: a WeldConstraint only drags its parts once the model is in the workspace.
	model:PivotTo(CFrame.new(home.X, homeY + 0.5, home.Z))
	model:SetAttribute("BossId", entry.id)
	model:SetAttribute("Alive", true)
	model:SetAttribute("Awake", false) -- BossPresentation shows the nameplate only while it is true
	BossModel.setTransparency(model, LURK_SINK)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	pcall(function()
		model.LevelOfDetail = Enum.ModelLevelOfDetail.SLIM
	end)
	model:AddTag("MiniBoss")
	model:AddTag("Enemy")
	model.Parent = workspace
	local ledger = Credit.open(model)

	local died = false
	humanoid.Died:Connect(function()
		died = true
	end)

	local awake = false
	local sighted = false -- in this life
	local lastSeen = 0
	local lastSwipe = -math.huge
	local heading = 0
	local clock = 0
	while not died and humanoid.Health > 0 and not forced[entry.id] do -- anchored bodies never fire Died, so poll Health too
		local dt = if awake then RunService.Heartbeat:Wait() else task.wait(Bosses.SLEEP_POLL)
		clock += dt
		local pos = root.Position
		local out = abroad(spec)
		local health = Bosses.healthAfter(humanoid.Health, humanoid.MaxHealth, awake, out)
		if health <= 0 then
			break -- felled during the wait
		elseif health > humanoid.Health then
			humanoid.Health = health
		end
		if not awake then
			-- lurking: wake only for a player near the home point
			local near = if out then nearest(home, spec.emergeRange) else nil
			if near then
				local player = Players:GetPlayerFromCharacter(near.Parent)
				if player and not sighted then
					sighted = true
					Told.sighted(spec.name, pos, player)
				end
				awake = true
				model:SetAttribute("Awake", true)
				lastSeen = clock
				BossModel.setTransparency(model, 0)
				task.wait(spec.emergeTime) -- rising; it neither moves nor strikes meanwhile
			end
		else
			root.CFrame = CFrame.new(pos) * CFrame.Angles(0, heading, 0) * PartBreaks.posture(model)
			if PartBreaks.sinceBreak(model) < BreakRules.STUN_TIME then
				continue
			end
			local target = nearest(pos, spec.giveUpRange)
			if target and not Bosses.beyondLeash(home, target.Position, entry.roam) then
				lastSeen = clock
			end
			local goal: Vector3
			if
				target
				and out
				and clock - lastSeen < spec.giveUpTime
				and not Bosses.beyondLeash(home, pos, entry.roam)
			then
				goal = target.Position
			else
				goal = home
			end
			local to = Vector3.new(goal.X - pos.X, 0, goal.Z - pos.Z)
			local stopAt = if goal == home
				then HOME_RADIUS
				elseif math.abs(goal.Y - pos.Y) > spec.height then UPHILL_STOP
				else spec.swipeRange * 0.7
			if to.Magnitude > stopAt then
				local want = math.atan2(-to.X, -to.Z)
				local diff = (want - heading + math.pi) % (2 * math.pi) - math.pi
				heading += math.clamp(diff, -TURN_RATE * dt, TURN_RATE * dt)
				local dir = Vector3.new(-math.sin(heading), 0, -math.cos(heading))
				local share = MovementConfig.speedShare(humanoid:GetAttribute("SpeedShare"))
				local step = spec.speed * share * BreakRules.speedScale(BreakRules.count(model, "Leg")) * dt
				local nx, nz = pos.X + dir.X * step, pos.Z + dir.Z * step
				root.CFrame = CFrame.new(nx, groundY(nx, nz, pos.Y - 0.5) + 0.5, nz)
					* CFrame.Angles(0, heading, 0)
					* PartBreaks.posture(model)
			elseif goal == home then
				-- home again and nobody about: sink and sleep
				awake = false
				model:SetAttribute("Awake", false)
				humanoid.Health = humanoid.MaxHealth
				PartBreaks.reset(model)
				root.CFrame = CFrame.new(pos) * CFrame.Angles(0, heading, 0)
				BossModel.setTransparency(model, LURK_SINK)
			end
			if
				target
				and goal ~= home
				and Bosses.inRing(pos, target.Position, spec.swipeRange, spec.height) -- flat, so a slope is no safe spot
				and clock - lastSwipe >= spec.swipeCooldown
			then
				lastSwipe = clock
				task.spawn(swipe, spec, model, humanoid)
			end
		end
	end

	model:SetAttribute("Alive", false)
	if died or humanoid.Health <= 0 then
		pay(entry.id, ledger, model, root.Position, called)
	end
end

local RoamingMiniBoss = {}

function RoamingMiniBoss.start()
	for _, entry in WorldLayout.MINIBOSSES do
		local spec = Bosses.MINI[entry.id]
		assert(spec, `RoamingMiniBoss: no Bosses.MINI data for {entry.id}`)
		task.spawn(function()
			local called = false
			while true do
				local model = BossModel.build(entry.id)
				standing[entry.id] = true
				local ok, err: any = pcall(live, entry, spec, model, called)
				if not ok then
					warn(`[RoamingMiniBoss] {entry.id}: {err}`) -- it comes back after its usual wait
				end
				model:Destroy()
				standing[entry.id] = nil
				-- the server-wide eclipse brings back whoever fell before it began, once
				local fell = os.clock()
				local due = fell + Bosses.away(spec.respawn, math.random())
				while os.clock() < due and not forced[entry.id] and Eclipse.began() <= fell do
					task.wait(0.5)
				end
				called = forced[entry.id] == true
				forced[entry.id] = nil
			end
		end)
	end
end

-- For the admin command `boss`. "spawn" brings the boss back now, "reset" swaps the standing one for a fresh one and
-- pays nobody. False when there is nothing to do it to.
function RoamingMiniBoss.force(id: string, action: string): boolean
	if Bosses.MINI[id] == nil or (action == "reset") ~= (standing[id] == true) then
		return false
	end
	forced[id] = true
	return true
end

return RoamingMiniBoss
