--!strict
-- The Colossal Stone Golem (docs/MVP-SPEC.md "RoamingBoss"): one giant walks the WorldLayout.GOLEM circuit and runs
-- a fixed state machine in one Heartbeat loop: Patrol, Aggro (a seen player in range), Telegraph (a ground ring the
-- clients draw), Strike (damage to players still inside the ring) and Stagger (a vulnerable pause after a combo or
-- a burst of damage). The server never animates: it writes the state on the model and each client poses the body.
-- On death it pays gold and a GolemCore to everyone who fought it (WorldEvent/Credit) and returns around `respawn`
-- seconds later at a point of its circuit, likelier near what the server's book points at.
-- All numbers live in Bosses.GOLEM; workspace GolemPos and GolemAlive feed the map.
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local MovementConfig = require(ReplicatedStorage.Shared.MovementConfig)
local BreakRules = require(ReplicatedStorage.Shared.PartBreaks)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldEventConfig = require(ReplicatedStorage.Shared.WorldEventConfig)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local BossCredit = require(ReplicatedStorage.Shared.BossCredit)
local BodyGear = require(script.Parent.BodyGear)
local Chronicle = require(script.Parent.Chronicle)
local Credit = require(script.Parent.WorldEvent.Credit)
local Newcomers = require(script.Parent.WorldEvent.Newcomers)
local Told = require(script.Parent.WorldEvent.Told)
local Harm = require(script.Parent.Combat.Harm)
local GolemModel = require(script.GolemModel)
local Inventory = require(script.Parent.Inventory)
local Journal = require(script.Parent.Journal)
local JustDodge = require(script.Parent.JustDodge)
local Limbs = require(script.Parent.Limbs)
local MemoryBook = require(script.Parent.MemoryBook)

local RULES = Bosses.GOLEM
local RAY_UP, RAY_DOWN = 400, 1200
-- Pathfinding (server only): when the straight way is blocked the golem follows a computed route, and falls back to
-- the straight walk (with its detour probes) when none exists. Numbers are local: Bosses.luau belongs to both people.
local PATH = {
	agentRadius = 14, -- a giant: the navmesh keeps this far from walls
	agentHeight = 64,
	spacing = 40, -- studs between waypoints
	reach = 24, -- flat studs from a waypoint that counts as reached
	period = 2, -- seconds between route requests
	failCooldown = 6, -- seconds before asking again after no route
	maxAge = 12, -- seconds a route is followed before it is dropped
	moved = 80, -- the goal moving this far from the route's goal drops the route
}
local MEADOW_R = WorldLayout.DAWN_MEADOW_R
local KEEP_OUT = MEADOW_R + RULES.meadowMargin
-- players it could never reach from KEEP_OUT are not chased, so nobody can pin it at the meadow edge
local CHASE_R = KEEP_OUT - RULES.attackRange

local function circuit(): { Vector3 }
	local points = {}
	for _, p in WorldLayout.GOLEM.circuit do
		table.insert(points, Vector3.new(p.X, 0, p.Y))
	end
	return points
end

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }

local function groundY(x: number, z: number, fallback: number): number
	local hit = workspace:Raycast(Vector3.new(x, RAY_UP, z), Vector3.new(0, -RAY_DOWN, 0), terrainOnly)
	return if hit then hit.Position.Y else fallback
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

local function within(p: Vector3, radius: number): boolean
	return p.X * p.X + p.Z * p.Z < radius * radius
end

-- Whether anybody could be watching it, alive or not.
local function anyoneNear(p: Vector3): boolean
	for _, player in Players:GetPlayers() do
		local away = player:DistanceFromCharacter(p) -- 0 without a character
		if away > 0 and away <= RULES.restRange then
			return true
		end
	end
	return false
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

-- Heading (radians about +Y) that faces from `from` toward `to`; the body faces -Z at heading 0.
local function headingTo(from: Vector3, to: Vector3): number
	return math.atan2(-(to.X - from.X), -(to.Z - from.Z))
end

local function pay(ledger: BossCredit.Ledger, model: Model, position: Vector3, called: boolean)
	Credit.pay(ledger, position, RULES.name, function(player, part)
		BodyGear.winGold(player, math.round(RULES.gold * part))
		Inventory.add(player, RULES.item, RULES.itemCount)
		Limbs.bossFelled(player, "Golem", model)
		Journal.count(player, "golem", 1)
		MemoryBook.record(player, "boss:StoneGolem", RULES.name)
	end)
	Told.fell(RULES.name, position, ledger, nil, called)
end

local forced = false -- RoamingBoss.force: ends this life without a reward, or the wait for the next one

-- A point of its circuit it may stand up at: outside the villages, and not close to a new player unless an admin calls
-- it. The server's book draws it like an event. Nil while there is none.
local function startAt(points: { Vector3 }): number?
	local clear, spots = {}, {}
	for i, p in points do
		if WorldEventConfig.openAt(p) and (forced or not Newcomers.near(p, WorldEventConfig.NEW_CLEAR)) then
			table.insert(clear, i)
			table.insert(spots, Vector2.new(p.X, p.Z))
		end
	end
	if #clear == 0 then
		return nil
	end
	local picks = {}
	for n, weight in WorldEventConfig.drawn(spots, Chronicle.omens()) do
		picks[n] = { point = clear[n], weight = weight }
	end
	return WorldEventConfig.draw(picks, math.random()).point
end

-- Runs one life of the giant, from the point `waypoint` of its circuit; returns when it dies or is removed. `called`: an
-- admin brought this one.
local function live(points: { Vector3 }, waypoint: number, called: boolean)
	local model = GolemModel.build(RULES.height, RULES.health)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model.PrimaryPart :: BasePart
	local start = points[waypoint]
	-- PivotTo moves every part: the joints only drag their parts once the model is in the workspace.
	model:PivotTo(CFrame.new(start.X, groundY(start.X, start.Z, 0) + 0.5, start.Z))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute("BossId", "StoneGolem")
	model:AddTag("Enemy")
	model.Parent = workspace
	local ledger = Credit.open(model)
	workspace:SetAttribute("GolemAlive", true)
	workspace:SetAttribute("GolemPos", root.Position)

	-- sight and obstacle rays skip the golem, every character, non-collidable dressing and water
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true

	local now = os.clock()
	local state = ""
	local sighted = false -- in this life
	local stateUntil = 0
	local heading = 0
	local target: Player? = nil
	local lostSince: number? = nil
	local calmUntil, nextAttackAt, staggerReadyAt = 0, 0, 0
	local attack, lastAttack, comboHit = "Stomp", "", 0
	local strikeCenter, strikeRadius = Vector3.zero, 0
	local judgeDodges: (() -> ())? = nil
	local detour, detourUntil = 0, 0
	local groundAt = root.Position.Y
	local sink = 0 -- studs the body is lowered: on a knee after a leg breaks, for good once both are broken
	local legsBroken, kneelUntil = 0, 0
	local nextSense, nextProbe, nextGround, nextPos = 0, 0, 0, 0
	local hits: { { at: number, amount: number } } = {}
	local route: { Vector3 }? = nil
	local routeIdx, routeAt, routeGoal = 1, 0, Vector3.zero
	local computing, nextPathAt = false, 0
	local routeGen = 0 -- bumped by enter(): a route that finishes computing after a state change is dropped
	model:SetAttribute("PathWaypoints", 0)

	local function enter(newState: string, duration: number)
		route = nil
		routeGen += 1
		state = newState
		stateUntil = now + duration
		model:SetAttribute("StateAt", workspace:GetServerTimeNow())
		model:SetAttribute("GolemState", newState)
	end

	local lastLeft = 1 -- as a share: Credit changes how much health there is, and that is no hit
	-- read Health, not the event argument: with deferred events two hits in one frame arrive as one change
	humanoid.HealthChanged:Connect(function()
		local health, most = humanoid.Health, humanoid.MaxHealth
		local lost = (lastLeft - health / most) * most
		lastLeft = health / most
		if lost <= 0 or health <= 0 then
			return
		end
		if state == "Stagger" then
			humanoid.Health = math.max(health - lost * (RULES.staggerDamageScale - 1), 0)
			lastLeft = humanoid.Health / most
		end
		table.insert(hits, { at = os.clock(), amount = lost })
	end)

	local function canSee(eye: Vector3, p: Vector3): boolean
		return workspace:Raycast(eye, p - eye, params) == nil
	end

	local function findTarget(eye: Vector3): Player?
		local best, bestDistance = nil, RULES.aggroRange
		for _, player in Players:GetPlayers() do
			local theirs = rootOf(player)
			if theirs and not within(theirs.Position, CHASE_R) then
				local distance = (theirs.Position - root.Position).Magnitude
				if distance <= bestDistance and canSee(eye, theirs.Position) then
					best, bestDistance = player, distance
				end
			end
		end
		return best
	end

	local function targetRoot(): BasePart?
		local player = target
		if player == nil or player.Parent ~= Players then
			return nil
		end
		local theirs = rootOf(player)
		if theirs == nil or within(theirs.Position, CHASE_R) then
			return nil
		end
		if (theirs.Position - root.Position).Magnitude > RULES.giveUpRange then
			return nil
		end
		return theirs
	end

	local function toPatrol()
		target, lostSince = nil, nil
		waypoint = Bosses.closestLeg(points, root.Position) % #points + 1
		enter("Patrol", 0)
	end

	local function resume()
		nextAttackAt = now + RULES.attackCooldown
		if targetRoot() then
			enter("Aggro", 0)
		else
			toPatrol()
		end
	end

	local function blocked(pos: Vector3, angle: number): boolean
		local origin = pos + Vector3.new(0, RULES.height * RULES.probeShare + sink, 0)
		local way = Vector3.new(-math.sin(angle), 0, -math.cos(angle)) * RULES.probeDistance
		return workspace:Spherecast(origin, RULES.probeRadius, way, params) ~= nil
	end

	local function face(want: number, dt: number)
		local diff = (want - heading + math.pi) % (2 * math.pi) - math.pi
		heading += math.clamp(diff, -RULES.turnRate * dt, RULES.turnRate * dt)
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, heading, 0)
	end

	local function turnToward(p: Vector3, dt: number)
		if flatDistance(root.Position, p) > 1 then -- under its feet there is no direction to turn to
			face(headingTo(root.Position, p), dt)
		end
	end

	local function walk(goal: Vector3, speed: number, dt: number)
		local pos = root.Position
		local want = headingTo(pos, goal)
		if now >= nextProbe then
			nextProbe = now + RULES.probePeriod
			if now >= detourUntil then
				detour = 0
				if blocked(pos, want) then
					-- all blocked: no detour, it walks straight on
					for _, degrees in RULES.detourAngles do
						if not blocked(pos, want + math.rad(degrees)) then
							detour, detourUntil = math.rad(degrees), now + RULES.detourHold
							break
						end
					end
				end
			end
		end
		face(want + detour, dt)
		-- heavy step rhythm, phased on server time so the client legs land with the dips
		local phase = workspace:GetServerTimeNow() * 2 * math.pi / RULES.stepPeriod
		local step = speed
			* BreakRules.speedScale(legsBroken)
			* (1 - RULES.stepDip * (0.5 - 0.5 * math.cos(phase)))
			* dt
		local moved = pos + Vector3.new(-math.sin(heading), 0, -math.cos(heading)) * step
		moved = Bosses.outsideRadius(moved, KEEP_OUT)
		if now >= nextGround then
			nextGround = now + RULES.groundCheck
			groundAt = groundY(moved.X, moved.Z, groundAt - 0.5) + 0.5
		end
		local y = pos.Y + (groundAt - sink - pos.Y) * math.min(1, dt * 8)
		root.CFrame = CFrame.new(moved.X, y, moved.Z) * CFrame.Angles(0, heading, 0)
	end

	-- Asks the PathfindingService for a route off the main loop (ComputeAsync yields) and keeps its waypoints.
	local function requestRoute(goal: Vector3)
		computing = true
		nextPathAt = now + PATH.period
		local from = Vector3.new(root.Position.X, groundAt - 0.5, root.Position.Z)
		local gen = routeGen
		task.spawn(function()
			local ok, err = pcall(function()
				local path = PathfindingService:CreatePath({
					AgentRadius = PATH.agentRadius,
					AgentHeight = PATH.agentHeight,
					AgentCanJump = false,
					AgentCanClimb = false,
					WaypointSpacing = PATH.spacing,
				})
				path:ComputeAsync(from, goal)
				local count = 0
				if path.Status == Enum.PathStatus.Success then
					local waypoints = {}
					for _, wp in path:GetWaypoints() do
						table.insert(waypoints, wp.Position)
					end
					count = #waypoints
					if count > 1 and gen == routeGen then
						route, routeIdx, routeAt, routeGoal = waypoints, 2, os.clock(), goal
					end
				end
				model:SetAttribute("PathWaypoints", count)
				if count <= 1 then
					nextPathAt = os.clock() + PATH.failCooldown
				end
			end)
			if not ok then
				warn(`RoamingBoss path: {err}`)
				nextPathAt = os.clock() + PATH.failCooldown
			end
			computing = false
		end)
	end

	-- Walks toward `goal`: along a computed route when the straight way is blocked, else straight.
	local function steer(goal: Vector3, speed: number, dt: number)
		local pos = root.Position
		local current = route
		if current then
			if now - routeAt > PATH.maxAge or routeIdx > #current or flatDistance(goal, routeGoal) > PATH.moved then
				route, current = nil, nil
			else
				while routeIdx <= #current and flatDistance(pos, current[routeIdx]) < PATH.reach do
					routeIdx += 1
				end
				if routeIdx > #current then
					route, current = nil, nil
				else
					goal = current[routeIdx]
				end
			end
		end
		if current == nil and not computing and now >= nextPathAt and blocked(pos, headingTo(pos, goal)) then
			requestRoute(goal)
		end
		walk(goal, speed * MovementConfig.speedShare(humanoid:GetAttribute("SpeedShare")), dt)
	end

	-- In the ring of the blow being wound up, outside the meadow.
	local function struck(p: Vector3): boolean
		local maxDy = if attack == "Stomp" then RULES.stompMaxDy else RULES.comboMaxDy
		return not within(p, MEADOW_R) and Bosses.inRing(strikeCenter, p, strikeRadius, maxDy)
	end

	local function telegraph(at: Vector3)
		local pos = root.Position
		local windup
		if attack == "Stomp" then
			strikeCenter, strikeRadius = pos + Vector3.new(0, sink - 0.5, 0), RULES.stompRadius
			windup = RULES.stompWindup
		else
			local c = Bosses.comboCenter(pos, at, RULES.comboReach)
			-- the hammer lands on whatever the target stands on (a bridge, a roof), not on the terrain under it
			local hit = workspace:Raycast(Vector3.new(c.X, at.Y + 3, c.Z), Vector3.new(0, -RAY_DOWN, 0), params)
			strikeCenter = Vector3.new(c.X, if hit then hit.Position.Y else groundY(c.X, c.Z, pos.Y + sink - 0.5), c.Z)
			strikeRadius = RULES.comboRadius
			windup = if comboHit == 1 then RULES.comboWindup else RULES.comboNextWindup
		end
		model:SetAttribute("Attack", attack)
		model:SetAttribute("ComboHit", comboHit)
		model:SetAttribute("StrikeCenter", strikeCenter)
		model:SetAttribute("StrikeRadius", strikeRadius)
		model:SetAttribute("StrikeAt", workspace:GetServerTimeNow() + windup)
		judgeDodges = JustDodge.watch(windup, struck)
		enter("Telegraph", windup)
	end

	local function armBroken(side: "Left" | "Right"): boolean
		return BreakRules.broken(model, if side == "Left" then "LeftArm" else "RightArm")
	end

	local function impact()
		local comboScale = BreakRules.combo(armBroken("Left"), armBroken("Right"), RULES.comboHits)
		local damage = if attack == "Stomp" then RULES.stompDamage else RULES.comboDamage * comboScale
		for _, player in Players:GetPlayers() do
			local theirs = rootOf(player)
			local victim = player.Character
			if theirs and victim and struck(theirs.Position) then
				local done = Harm.deal(model, victim, damage, "weapon")
				if done > 0 then
					Limbs.hit(player, done, attack, strikeCenter)
				end
			end
		end
		if judgeDodges then
			judgeDodges()
		end
		Net.fireAll("RoamingBoss.Stomp", strikeCenter, strikeRadius)
	end

	local function sense()
		params.FilterDescendantsInstances = { model }
		for _, player in Players:GetPlayers() do
			if player.Character then
				params:AddToFilter(player.Character)
			end
		end
		local eye = root.Position + Vector3.new(0, RULES.height * RULES.eyeShare, 0)
		if state == "Patrol" then
			if now >= calmUntil then
				target = findTarget(eye)
				if target then
					if not sighted then
						sighted = true
						Told.sighted(RULES.name, root.Position, target)
					end
					lostSince = nil
					enter("Aggro", 0)
				end
			end
		elseif state == "Aggro" then
			local _, offCircuit = Bosses.closestLeg(points, root.Position)
			if offCircuit > RULES.leash then
				calmUntil = now + RULES.calmTime
				toPatrol()
				return
			end
			local theirs = targetRoot()
			if theirs and canSee(eye, theirs.Position) then
				lostSince = nil
			elseif theirs then
				lostSince = lostSince or now
				if now - (lostSince :: number) >= RULES.loseSightTime then
					theirs = nil
				end
			end
			if theirs == nil then
				target = findTarget(eye)
				if target then
					lostSince = nil
				else
					toPatrol()
				end
			end
		end
	end

	local watched = false
	enter("Patrol", 0)
	while humanoid.Health > 0 and model.Parent and not forced do
		-- alone and unhurt on patrol it takes the same way in fewer, longer steps
		local resting = state == "Patrol" and not watched and hits[1] == nil
		local dt = if resting then task.wait(RULES.restStep) else RunService.Heartbeat:Wait()
		now = os.clock()

		if now >= nextSense then
			nextSense = now + RULES.senseInterval
			watched = anyoneNear(root.Position)
			sense()
		end

		while hits[1] and now - hits[1].at > RULES.staggerWindow do
			table.remove(hits, 1)
		end
		if state ~= "Stagger" and now >= staggerReadyAt then
			local lost = 0
			for _, hit in hits do
				lost += hit.amount
			end
			if lost >= RULES.staggerDamage then
				table.clear(hits)
				staggerReadyAt = now + RULES.staggerCooldown
				enter("Stagger", RULES.staggerTime)
			end
		end

		-- a leg just broke: whatever it was doing stops and it drops to a knee, open to Stagger damage
		local legs = BreakRules.count(model, "Leg")
		if legs > legsBroken then
			table.clear(hits)
			staggerReadyAt = now + RULES.staggerCooldown
			kneelUntil = now + BreakRules.KNEEL_TIME
			enter("Stagger", BreakRules.KNEEL_TIME)
		end
		legsBroken = legs
		local wantSink = if legs >= 2 or now < kneelUntil then BreakRules.KNEEL_DROP else 0
		local change = math.clamp(wantSink - sink, -BreakRules.KNEEL_RATE * dt, BreakRules.KNEEL_RATE * dt)
		model:SetAttribute("Kneeling", wantSink > 0)
		if change ~= 0 then
			sink += change
			root.CFrame -= Vector3.new(0, change, 0)
		end

		if state == "Patrol" then
			local goal = points[waypoint]
			if flatDistance(root.Position, goal) < RULES.waypointRadius then
				waypoint = waypoint % #points + 1
			else
				steer(goal, WorldLayout.GOLEM.speed, dt)
			end
		elseif state == "Aggro" then
			local theirs = targetRoot()
			if theirs then
				local distance = flatDistance(root.Position, theirs.Position)
				if distance > RULES.attackRange then
					steer(theirs.Position, RULES.chaseSpeed, dt)
				else
					turnToward(theirs.Position, dt)
					if now >= nextAttackAt and lostSince == nil then
						attack = if distance <= RULES.stompRadius
								and lastAttack ~= "Stomp"
								and BreakRules.canStomp(legsBroken)
							then "Stomp"
							else "Combo"
						comboHit = if attack == "Combo" then 1 else 0
						telegraph(theirs.Position)
					end
				end
			end
		elseif state == "Telegraph" then
			if attack == "Combo" then
				turnToward(strikeCenter, dt)
			end
			if now >= stateUntil then
				impact()
				enter("Strike", RULES.strikeHold)
			end
		elseif state == "Strike" then
			if now >= stateUntil then
				lastAttack = attack
				local theirs = targetRoot()
				local _, blows, tired = BreakRules.combo(armBroken("Left"), armBroken("Right"), RULES.comboHits)
				if attack == "Combo" and comboHit < blows and theirs then
					comboHit += 1
					telegraph(theirs.Position)
				elseif attack == "Combo" and comboHit >= blows then -- a full combo tires it out
					enter("Stagger", RULES.recoverTime * tired)
				else
					resume()
				end
			end
		elseif state == "Stagger" then
			if now >= stateUntil then
				resume()
			end
		end

		if now >= nextPos then
			nextPos = now + RULES.posPeriod
			workspace:SetAttribute("GolemPos", root.Position)
		end
	end

	workspace:SetAttribute("GolemAlive", false)
	if humanoid.Health <= 0 then
		pay(ledger, model, root.Position, called)
	end
	model:Destroy()
end

local RoamingBoss = {}

function RoamingBoss.start()
	Net.declare("RoamingBoss.Stomp")
	workspace:SetAttribute("GolemAlive", false)
	local points = circuit()
	local due = 0
	while true do
		local from: number?
		repeat
			task.wait(0.5)
			from = if forced or os.clock() >= due then startAt(points) else nil
		until from
		local called = forced
		forced = false
		-- a broken life must not stop the boss for good: clear what is left of it, then respawn as usual
		local ok = xpcall(live, function(err)
			warn(`RoamingBoss: {err}`)
		end, points, from :: number, called)
		if not ok then
			workspace:SetAttribute("GolemAlive", false)
			for _, model in workspace:GetChildren() do
				if model:GetAttribute("BossId") == "StoneGolem" then
					model:Destroy()
				end
			end
		end
		due = os.clock() + Bosses.away(RULES.respawn, math.random())
	end
end

-- For the admin command `boss`. "spawn" brings the golem back now, "reset" swaps the standing one for a fresh one and
-- pays nobody. False when there is nothing to do it to.
function RoamingBoss.force(action: string): boolean
	if (action == "reset") ~= (workspace:GetAttribute("GolemAlive") == true) then
		return false
	end
	forced = true
	return true
end

return RoamingBoss
