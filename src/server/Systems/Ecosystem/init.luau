--!strict
-- The living world's animals (docs/MVP-SPEC.md, Ecosystem). None starts a fight; a struck wolf (with its pack) or
-- knight fights back until it dies, or nobody it can reach is near, then heals and goes back to its day. Spirit stag
-- herds graze and flee wolves, wolf packs prowl and chase stags (a caught stag fades and reappears at its herd),
-- warhorses graze near villages, Sentinel Knights walk the WorldLayout roads, drakes circle over the Draconic realm,
-- and knight pairs of two factions trade blows at fixed anchors. The server only decides: a creature is a Model with a
-- hidden anchored Root and attributes (EcoSpecies, EcoState, EcoFrom, EcoTo, EcoT0, EcoSpeed, EcoYaw; a drake has
-- EcoCenter, EcoRadius, EcoOmega, EcoPhase, EcoAlt). Clients move and animate a local visual from them (the client
-- half); the server computes the same position from the same numbers for its flee and catch checks, and moves the
-- Root coarsely so streaming and the future Combat see where the animal is. Wolves and knights carry the `Enemy` tag
-- and a Humanoid so Combat can target them. Workspace attribute EcoTickMs is the smoothed cost of one decision tick.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Eco = require(ReplicatedStorage.Shared.Ecosystem)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local PartRules = require(ReplicatedStorage.Shared.PartBreaks)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Harm = require(script.Parent.Combat.Harm)
local LimbGear = require(script.Parent.LimbGear)
local Limbs = require(script.Parent.Limbs)
local PartBreaks = require(script.Parent.PartBreaks)

local RAY_UP, RAY_DOWN = 1800, 2600
local HUB_MARGIN = 40
local PLAY_LIMIT = WorldLayout.PLAY_HALF - 100
local WEIGHT = 0.9 -- smoothing of the tick cost average

type Species = Eco.Species
type Group = {
	home: Vector3,
	driftAt: number,
	alarmAt: number,
	alarmFrom: Vector3,
	zone: WorldLayout.Zone?,
	follow: Group?, -- a stalking pack's herd
	stalk: number?,
}
type Road = { points: { Vector2 }, cum: { number }, len: number, width: number, start: number }
type Entity = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid?,
	species: Species,
	kind: string, -- grazer, wolf, patrol, static, circle
	state: string,
	group: Group?,
	from: Vector3,
	to: Vector3,
	t0: number,
	dur: number,
	speed: number,
	nextAt: number,
	reaimAt: number,
	chaseUntil: number,
	target: Entity?,
	revive: string,
	-- fighting back (Enemy species)
	health: number, -- at the last tick: less now means it was struck
	angryUntil: number, -- 0 = calm
	anchor: Vector3?, -- where it was struck first; it walks back here
	anchorYaw: number,
	strikeAt: number, -- when the blow being wound up lands, 0 = none
	readyAt: number, -- the next windup starts no sooner
	-- patrol
	road: Road?,
	s: number,
	dir: number,
	lateral: number,
	-- circle
	center: Vector3,
	radius: number,
	omega: number,
	phase: number,
	alt: number,
	-- last Root write
	writtenAt: number,
}

local rng = Random.new()
local entities: { Entity } = {}
local stags: { Entity } = {}
local herds: { Group } = {}
local wolves: { Entity } = {}
local folder: Folder

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }

local function inHub(x: number, z: number): boolean
	local hill = HubLayout.HILL -- the first-arrival hill counts as hub ground
	return (math.abs(x) < HubLayout.HALF + HUB_MARGIN and math.abs(z) < HubLayout.HALF + HUB_MARGIN)
		or (Vector2.new(x, z) - hill.at).Magnitude < hill.radius + HUB_MARGIN
end

-- A standable point on the terrain: dry, not steep, outside the hub square and inside the play square.
local function groundAt(x: number, z: number): Vector3?
	if inHub(x, z) or math.abs(x) > PLAY_LIMIT or math.abs(z) > PLAY_LIMIT then
		return nil
	end
	local hit = workspace:Raycast(Vector3.new(x, RAY_UP, z), Vector3.new(0, -RAY_DOWN, 0), terrainOnly)
	if hit == nil or hit.Material == Enum.Material.Water or hit.Normal.Y < Eco.MAX_SLOPE_Y then
		return nil
	end
	return hit.Position
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function yawTo(from: Vector3, to: Vector3): number
	return math.atan2(-(to.X - from.X), -(to.Z - from.Z))
end

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

local function zoneById(ids: { string }): WorldLayout.Zone?
	for _, id in ids do
		for _, zone in WorldLayout.ZONES do
			if zone.id == id then
				return zone
			end
		end
	end
	return nil
end

-- The zone group `gi` lives in: the species' zones in turn, a missing id falling back to the first that exists.
local function zoneFor(species: Species, gi: number): WorldLayout.Zone?
	local ids = species.zones
	if #ids == 0 then
		return nil
	end
	return zoneById({ ids[(gi - 1) % #ids + 1] }) or zoneById(ids)
end

-- A random ground point in the zone's box (x, z), at least `minOrigin` from the world origin.
local function pickInZone(zone: WorldLayout.Zone, minOrigin: number): Vector3?
	for _ = 1, 40 do
		local x = rng:NextNumber(zone.min.X, zone.max.X)
		local z = rng:NextNumber(zone.min.Z, zone.max.Z)
		if x * x + z * z >= minOrigin * minOrigin then
			local ground = groundAt(x, z)
			if ground then
				return ground
			end
		end
	end
	return nil
end

-- A random ground point within `radius` of `centre`.
local function pickNear(centre: Vector3, radius: number): Vector3?
	for _ = 1, 12 do
		local angle, dist = rng:NextNumber(0, math.pi * 2), radius * math.sqrt(rng:NextNumber())
		local ground = groundAt(centre.X + math.cos(angle) * dist, centre.Z + math.sin(angle) * dist)
		if ground then
			return ground
		end
	end
	return nil
end

-- The creature's position now, from the same numbers the clients animate.
local function posOf(e: Entity, now: number): Vector3
	if e.kind == "circle" then
		local a = e.phase + e.omega * now
		return e.center + Vector3.new(math.cos(a) * e.radius, e.alt, math.sin(a) * e.radius)
	end
	local a = if e.dur > 0 then math.min(1, (now - e.t0) / e.dur) else 0
	return e.from:Lerp(e.to, a)
end

local function setState(e: Entity, state: string)
	if e.state ~= state then
		e.state = state
		e.model:SetAttribute("EcoState", state)
	end
end

local function writeLeg(e: Entity)
	local m = e.model
	m:SetAttribute("EcoFrom", e.from)
	m:SetAttribute("EcoTo", e.to)
	m:SetAttribute("EcoT0", e.t0)
	m:SetAttribute("EcoSpeed", e.speed)
end

-- Starts a straight leg from where the creature is now.
local function go(e: Entity, to: Vector3, pace: number, state: string, now: number)
	local lame = PartRules.count(e.model, "Leg")
	if e.kind == "wolf" then -- its front legs are its arms
		lame += PartRules.count(e.model, "Arm")
	end
	local speed = pace * PartRules.speedScale(lame)
	local from = posOf(e, now)
	e.from, e.to, e.t0, e.speed = from, to, now, speed
	e.dur = (to - from).Magnitude / speed
	writeLeg(e)
	e.model:SetAttribute("EcoYaw", yawTo(from, to))
	setState(e, state)
end

-- Stands still where it is until `nextAt`.
local function stand(e: Entity, state: string, now: number, nextAt: number)
	local p = posOf(e, now)
	e.from, e.to, e.t0, e.speed, e.dur = p, p, now, 0, 0
	writeLeg(e)
	e.nextAt = nextAt
	setState(e, state)
end

-- Puts the creature at `p` (a respawn or the first placement).
local function place(e: Entity, p: Vector3, now: number)
	e.from, e.to, e.t0, e.speed, e.dur = p, p, now, 0, 0
	writeLeg(e)
	e.root.CFrame = CFrame.new(p + Vector3.new(0, e.species.height / 2, 0))
end

local function newEntity(species: Species, kind: string, name: string, p: Vector3, group: Group?, now: number): Entity
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(4, species.height, 6)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = species.enemy
	root.CastShadow = false
	root.Parent = model
	model.PrimaryPart = root
	local humanoid: Humanoid? = nil
	if species.enemy then
		local h = Instance.new("Humanoid")
		h.MaxHealth, h.Health = 200, 200
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		h.BreakJointsOnDeath = false
		h.RequiresNeck = false
		h.Parent = model
		humanoid = h
		model:AddTag(Eco.TAGS.enemy)
	end
	model:AddTag(Eco.TAGS.creature)
	model:SetAttribute("EcoSpecies", species.id)
	model:SetAttribute("EcoState", "")
	local e: Entity = {
		model = model,
		root = root,
		humanoid = humanoid,
		species = species,
		kind = kind,
		state = "",
		group = group,
		from = p,
		to = p,
		t0 = now,
		dur = 0,
		speed = 0,
		nextAt = now,
		reaimAt = 0,
		chaseUntil = 0,
		target = nil,
		revive = "Graze",
		health = if humanoid then humanoid.Health else 0,
		angryUntil = 0,
		anchor = nil,
		anchorYaw = 0,
		strikeAt = 0,
		readyAt = 0,
		road = nil,
		s = 0,
		dir = 1,
		lateral = 0,
		center = p,
		radius = 0,
		omega = 0,
		phase = 0,
		alt = 0,
		writtenAt = 0,
	}
	place(e, p, now)
	model.Parent = folder
	table.insert(entities, e)
	return e
end

local function newGroup(home: Vector3, zone: WorldLayout.Zone?, now: number): Group
	return { home = home, driftAt = now + rng:NextNumber(60, 120), alarmAt = -1e9, alarmFrom = home, zone = zone }
end

-- Moves the group's home a little now and then, so herds and packs range over their zone; a stalking pack keeps
-- near its herd.
local function drift(g: Group, radius: number, now: number)
	if now >= g.driftAt then
		g.driftAt = now + rng:NextNumber(60, 120)
		local p = if g.follow then pickNear(g.follow.home, g.stalk or radius) else pickNear(g.home, radius * 2)
		local z = g.zone
		if
			p and (g.follow or z == nil or (p.X >= z.min.X and p.X <= z.max.X and p.Z >= z.min.Z and p.Z <= z.max.Z))
		then
			g.home = p
		end
	end
end

-- A short leg toward `goal`, its end on valid ground; nil when that ground is not standable.
local function legToward(from: Vector3, goal: Vector3): Vector3?
	local d = flat(goal - from)
	if d.Magnitude < 1 then
		return nil
	end
	local step = d.Unit * math.min(d.Magnitude, Eco.LEG)
	return groundAt(from.X + step.X, from.Z + step.Z)
end

-- ---- grazers (stags and warhorses) ----

local function nearest(list: { Entity }, p: Vector3, now: number, skip: Entity?): (Entity?, number)
	local best, bestD = nil, math.huge
	for _, other in list do
		if other ~= skip and other.state ~= "Caught" and other.state ~= "Dead" then
			local d = flatDist(posOf(other, now), p)
			if d < bestD then
				best, bestD = other, d
			end
		end
	end
	return best, bestD
end

local function fleeFrom(e: Entity, p: Vector3, threat: Vector3, now: number)
	local away = flat(p - threat)
	away = if away.Magnitude < 1 then Vector3.new(1, 0, 0) else away.Unit
	for _, degrees in { 0, 40, -40, 80, -80, 120, -120 } do
		local c, s = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
		local dir = Vector3.new(away.X * c - away.Z * s, 0, away.X * s + away.Z * c)
		local to = legToward(p, p + dir * Eco.LEG)
		if to then
			go(e, to, e.species.run, "Flee", now)
			return
		end
	end
	stand(e, "Graze", now, now + 1)
end

local function updateGrazer(e: Entity, now: number)
	local sp, g = e.species, e.group :: Group
	local p = posOf(e, now)
	if e.state == "Caught" then
		if now >= e.nextAt then
			local back = pickNear(g.home, sp.radius) or g.home
			place(e, back, now)
			stand(e, "Graze", now, now + between(sp.graze))
		end
		return
	end
	if sp.fleeRadius then
		local wolf, d = nearest(wolves, p, now, nil)
		local threat: Vector3? = nil
		if wolf and d < sp.fleeRadius then
			local at = posOf(wolf, now)
			threat = at
			g.alarmAt, g.alarmFrom = now, at
		elseif now - g.alarmAt < 3 and flatDist(p, g.alarmFrom) < (sp.herdRun or 0) then
			threat = g.alarmFrom
		end
		if threat then
			if e.state ~= "Flee" or now >= e.reaimAt then
				e.reaimAt = now + 0.4
				fleeFrom(e, p, threat, now)
			end
			return
		end
		if e.state == "Flee" then
			stand(e, "Graze", now, now + rng:NextNumber(2, 5))
			return
		end
	end
	if now < e.nextAt or (e.speed > 0 and now < e.t0 + e.dur) then
		return
	end
	if e.speed > 0 or rng:NextNumber() < 0.5 then
		stand(e, "Graze", now, now + between(sp.graze))
		return
	end
	drift(g, sp.radius, now)
	local goal = pickNear(g.home, sp.radius)
	local to = if goal then legToward(p, goal) else nil
	if to then
		go(e, to, sp.walk, "Wander", now)
	else
		stand(e, "Graze", now, now + between(sp.graze))
	end
end

-- ---- wolves ----

local function catch(stag: Entity, now: number)
	stand(stag, "Caught", now, now + Eco.CAUGHT_FADE + 0.5)
end

local function updateWolf(e: Entity, now: number)
	local sp, g = e.species, e.group :: Group
	local p = posOf(e, now)
	if e.state == "Chase" then
		local prey = e.target
		if prey == nil or prey.state == "Caught" or prey.state == "Dead" or now >= e.chaseUntil then
			e.target = nil
			stand(e, "Rest", now, now + between(sp.rest :: { number }))
			return
		end
		local at = posOf(prey, now)
		if flatDist(p, at) <= (sp.catchRadius :: number) then
			catch(prey, now)
			e.target = nil
			stand(e, "Rest", now, now + between(sp.rest :: { number }))
			return
		end
		if now >= e.reaimAt then
			e.reaimAt = now + 0.3
			local to = legToward(p, at)
			if to then
				go(e, to, sp.run, "Chase", now)
			else
				e.target = nil
				stand(e, "Rest", now, now + 3)
			end
		end
		return
	end
	if e.state ~= "Rest" then
		local prey, d = nearest(stags, p, now, nil)
		if prey and d < (sp.sight :: number) then
			e.target = prey
			e.chaseUntil = now + (sp.chaseMax :: number)
			e.reaimAt = 0
			setState(e, "Chase")
			return
		end
	end
	if now < e.nextAt or (e.speed > 0 and now < e.t0 + e.dur) then
		return
	end
	if e.state == "Rest" then
		e.state = "Prowl"
		e.model:SetAttribute("EcoState", "Prowl")
	end
	drift(g, sp.radius, now)
	local goal = pickNear(g.home, sp.radius)
	local to = if goal then legToward(p, goal) else nil
	if to and rng:NextNumber() < 0.8 then
		go(e, to, sp.walk, "Prowl", now)
	else
		stand(e, "Prowl", now, now + between(sp.graze))
	end
end

-- ---- patrol knights ----

local function roadPoint(road: Road, s: number): (Vector2, Vector2)
	local i = 1
	while i < #road.points - 1 and road.cum[i + 1] < s do
		i += 1
	end
	local a, b = road.points[i], road.points[i + 1]
	local seg = road.cum[i + 1] - road.cum[i]
	local t = if seg > 0 then math.clamp((s - road.cum[i]) / seg, 0, 1) else 0
	local tangent = (b - a)
	return a:Lerp(b, t), if tangent.Magnitude > 0 then tangent.Unit else Vector2.new(1, 0)
end

local function roadGround(e: Entity, s: number): Vector3?
	local road = e.road :: Road
	local at, tangent = roadPoint(road, s)
	local perp = Vector2.new(-tangent.Y, tangent.X) * e.lateral
	return groundAt(at.X + perp.X, at.Y + perp.Y)
end

local function updatePatrol(e: Entity, now: number)
	if now < e.nextAt or (e.speed > 0 and now < e.t0 + e.dur) then
		return
	end
	local road, step = e.road :: Road, e.species.step :: number
	local p = posOf(e, now)
	local nextS = e.s + e.dir * step
	if nextS >= road.len then
		nextS, e.dir = road.len, -1
	elseif nextS <= road.start then
		nextS, e.dir = road.start, 1
	end
	local to = roadGround(e, nextS)
	if to == nil then -- water or a steep bank on the road: turn round
		e.dir = -e.dir
		stand(e, "Patrol", now, now + 2)
		return
	end
	e.s = nextS
	go(e, to, e.species.walk, "Patrol", now)
	-- a leg ends where it starts the next one: a bounded step of at most Eco.LEG
	if flatDist(p, to) > Eco.LEG * 2 then
		place(e, to, now)
	end
end

-- ---- fighting back ----

local function anger(e: Entity, now: number)
	if e.anchor == nil then
		local yaw = e.model:GetAttribute("EcoYaw")
		e.anchor, e.anchorYaw = posOf(e, now), if type(yaw) == "number" then yaw else 0
	end
	e.target = nil
	if e.angryUntil == 0 then -- more hits do not hold off calm(): only a player it can reach does (updateAngry)
		e.angryUntil = now + Eco.CALM
	end
end

-- A struck creature gets angry, a wolf with the pack around it.
local function struck(e: Entity, now: number)
	anger(e, now)
	if e.kind ~= "wolf" then
		return
	end
	local p = posOf(e, now)
	for _, mate in wolves do
		if
			mate ~= e
			and mate.group == e.group
			and mate.state ~= "Dead"
			and flatDist(posOf(mate, now), p) < Eco.PACK
		then
			anger(mate, now)
		end
	end
end

-- A living player it may chase and hit: not held still or travelling by waystone, not inside a spawn shield (as
-- WorldEvent's Boss.target).
local function fightable(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local h = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and h and h.Health > 0 and root and root:IsA("BasePart")) then
		return nil, nil
	end
	if root.Anchored or player:GetAttribute("Travelling") or character:FindFirstChildOfClass("ForceField") then
		return nil, nil
	end
	return root, h
end

-- The player it fights: the nearest one alive within the leash and outside the hub.
-- ponytail: a health drop does not say who struck, so a closer bystander is picked; pass the attacker if that annoys.
local function opponent(e: Entity, p: Vector3): (Vector3?, number)
	local best: Vector3?, bestD = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = fightable(player)
		if root then
			local at = root.Position
			local d = flatDist(at, p)
			if d < bestD and flatDist(at, e.anchor :: Vector3) < Eco.LEASH and not inHub(at.X, at.Z) then
				best, bestD = at, d
			end
		end
	end
	return best, bestD
end

local function strike(e: Entity, a: Eco.Attack, p: Vector3)
	local yaw = e.model:GetAttribute("EcoYaw") :: number
	-- a knight's broken arms weaken its blade; a wolf bites with its head
	local arms = if e.kind == "wolf" then 0 else PartRules.count(e.model, "Arm")
	local damage = a.damage * PartRules.swipeScale(arms)
	for _, player in Players:GetPlayers() do
		local root, h = fightable(player)
		if root and h and Eco.strikes(p, yaw, root.Position, a.range, e.species.height + 4) then
			local done = Harm.deal(e.model, h.Parent :: Model, damage, "weapon")
			if done > 0 then
				Limbs.hit(player, done, a.source, p)
			end
		end
	end
end

local function calm(e: Entity, now: number)
	local h = e.humanoid :: Humanoid
	h.Health = h.MaxHealth
	e.health = h.MaxHealth
	PartBreaks.reset(e.model)
	e.angryUntil, e.strikeAt = 0, 0
	stand(e, "Return", now, now)
end

local function updateAngry(e: Entity, a: Eco.Attack, now: number)
	local p = posOf(e, now)
	if e.strikeAt > 0 then
		if now >= e.strikeAt then
			e.strikeAt = 0
			e.nextAt, e.readyAt = now + Eco.FOLLOW, now + a.cooldown
			strike(e, a, p)
		end
		return
	elseif e.state == "Attack" and now < e.nextAt then
		return
	end
	local at, d = opponent(e, p)
	if at == nil or now >= e.angryUntil then
		calm(e, now)
		return
	end
	local tall = e.species.height + 4
	-- ground rises at most as far as it is away; a player higher than that is out of reach
	local reach = math.abs(at.Y - p.Y) <= tall + d
	if d <= a.range * Eco.START and reach then
		local hittable = math.abs(at.Y - p.Y) <= tall
		if hittable then
			e.angryUntil = now + Eco.CALM
		end
		if hittable and now >= e.readyAt then
			e.model:SetAttribute("EcoYaw", yawTo(p, at))
			stand(e, "Attack", now, now + a.windup)
			e.strikeAt = now + a.windup
		elseif e.state ~= "Alert" then
			stand(e, "Alert", now, now)
		end
		return
	end
	if e.state == "Charge" and now < e.reaimAt then
		return
	end
	local to = if reach then legToward(p, at) else nil
	if to then
		e.angryUntil = now + Eco.CALM
		e.reaimAt = now + 0.3
		go(e, to, a.run, "Charge", now)
	elseif e.state ~= "Alert" then
		stand(e, "Alert", now, now)
	end
end

-- A creature that calmed down goes back to where it was struck first.
local function updateReturn(e: Entity, home: Vector3, now: number)
	if e.speed > 0 and now < e.t0 + e.dur then
		return
	end
	local p = posOf(e, now)
	if flatDist(p, home) > 1.5 then
		local to = legToward(p, home)
		if to then
			go(e, to, e.species.run, "Return", now)
			return
		end
		place(e, home, now)
	end
	e.anchor = nil
	e.model:SetAttribute("EcoYaw", e.anchorYaw)
	stand(e, e.revive, now, now)
end

-- ---- spawning ----

local function spawnGrazers(species: Species, now: number)
	local names: { [string]: string } = { Stag = "SpiritStag", Warhorse = "Warhorse" }
	for gi = 1, species.groups do
		local zone: WorldLayout.Zone? = nil
		local home: Vector3? = nil
		if species.villages then
			local id = species.villages[(gi - 1) % #species.villages + 1]
			local poi = (WorldLayout.POI :: { [string]: Vector2 })[id]
			local angle = rng:NextNumber(0, math.pi * 2)
			home = groundAt(
				poi.X + math.cos(angle) * (species.offset :: number),
				poi.Y + math.sin(angle) * (species.offset :: number)
			)
		else
			zone = zoneFor(species, gi)
			home = if zone then pickInZone(zone, species.minOrigin) else nil
		end
		if home then
			local group = newGroup(home, zone, now)
			if species.id == "Stag" then
				table.insert(herds, group)
			end
			for i = 1, species.size do
				local p = pickNear(home, 25) or home
				local e = newEntity(species, "grazer", `{names[species.id]}_{gi}_{i}`, p, group, now)
				stand(e, "Graze", now, now + rng:NextNumber(0, 6))
				e.model:SetAttribute("EcoYaw", rng:NextNumber(-math.pi, math.pi))
				if species.id == "Stag" then
					table.insert(stags, e)
				end
			end
		else
			warn(`Ecosystem: no ground for {species.id} group {gi}`)
		end
	end
end

local function spawnWolves(species: Species, now: number)
	for gi = 1, species.groups do
		local zone = zoneFor(species, gi)
		local herd: Group? = nil
		for _, h in herds do
			if zone and h.zone == zone then
				herd = h
				break
			end
		end
		local home = if herd
			then pickNear(herd.home, species.stalk :: number)
			elseif zone then pickInZone(zone, species.minOrigin)
			else nil
		if home then
			local group = newGroup(home, zone, now)
			group.follow, group.stalk = herd, species.stalk
			for i = 1, species.size do
				local e = newEntity(species, "wolf", `Wolf_{gi}_{i}`, pickNear(home, 15) or home, group, now)
				e.revive = "Prowl"
				stand(e, "Prowl", now, now + rng:NextNumber(0, 5))
				table.insert(wolves, e)
			end
		else
			warn(`Ecosystem: no ground for wolf pack {gi}`)
		end
	end
end

local function buildRoad(index: number): Road?
	local def = WorldLayout.ROADS[index]
	if def == nil then
		return nil
	end
	local cum, len = { 0 }, 0
	for i = 2, #def.points do
		len += (def.points[i] - def.points[i - 1]).Magnitude
		cum[i] = len
	end
	local road: Road = { points = def.points, cum = cum, len = len, width = def.width, start = 0 }
	-- patrols begin where the road leaves the hub square
	while road.start < len do
		local at = roadPoint(road, road.start)
		if not inHub(at.X, at.Y) then
			break
		end
		road.start += 10
	end
	return road
end

local function spawnPatrols(species: Species, now: number)
	for gi, index in Eco.PATROL_ROADS do
		local road = buildRoad(index)
		if road and road.len - road.start > species.step :: number * 2 then
			local s, p = 0, nil
			for _ = 1, 5 do -- a road point over a hole or a ravine has no ground: try another
				s = rng:NextNumber(road.start, road.len)
				local at, _ = roadPoint(road, s)
				p = groundAt(at.X, at.Y)
				if p then
					break
				end
			end
			if p == nil then
				continue
			end
			local lateral = rng:NextNumber(-1, 1) * (species.lateral :: number) * road.width / 2
			local e = newEntity(species, "patrol", `SentinelKnight_{gi}`, p, nil, now)
			e.road, e.s, e.lateral, e.dir = road, s, lateral, if rng:NextNumber() < 0.5 then 1 else -1
			e.revive = "Patrol"
			e.model:SetAttribute("EcoFaction", "")
			stand(e, "Patrol", now, now)
		end
	end
end

local function spawnSkirmishes(species: Species, now: number)
	for si, sk in Eco.SKIRMISH do
		for pi = 1, sk.pairs do
			local centre = sk.at + Vector2.new(0, 1) * (pi - (sk.pairs + 1) / 2) * sk.spread
			local pa = groundAt(centre.X - sk.gap / 2, centre.Y)
			local pb = groundAt(centre.X + sk.gap / 2, centre.Y)
			if pa and pb then
				for side = 1, 2 do
					local mine, theirs = if side == 1 then pa else pb, if side == 1 then pb else pa
					local e = newEntity(species, "static", `SkirmishKnight_{si}_{pi}_{side}`, mine, nil, now)
					e.revive = "Fight"
					e.model:SetAttribute("EcoFaction", if side == 1 then sk.a else sk.b)
					e.model:SetAttribute("EcoPhase", rng:NextNumber(0, math.pi * 2) + side * math.pi)
					e.model:SetAttribute("EcoYaw", yawTo(mine, theirs))
					stand(e, "Fight", now, math.huge)
				end
			end
		end
	end
end

local function spawnDrakes(species: Species, now: number)
	for gi = 1, species.groups do
		local zone = zoneFor(species, gi)
		local centre = if zone then pickInZone(zone, species.minOrigin) else nil
		if centre then
			local e = newEntity(species, "circle", `ObsidianDrake_{gi}`, centre, nil, now)
			e.center, e.radius = centre, species.radius
			e.omega = between(species.omega :: { number }) * (if gi % 2 == 0 then -1 else 1)
			e.phase, e.alt = rng:NextNumber(0, math.pi * 2), between(species.altitude :: { number })
			local m = e.model
			m:SetAttribute("EcoCenter", e.center)
			m:SetAttribute("EcoRadius", e.radius)
			m:SetAttribute("EcoOmega", e.omega)
			m:SetAttribute("EcoPhase", e.phase)
			m:SetAttribute("EcoAlt", e.alt)
			setState(e, "Circle")
		else
			warn(`Ecosystem: no ground for drake {gi}`)
		end
	end
end

-- ---- the decision tick ----

local function revive(e: Entity, now: number)
	if e.humanoid then
		e.humanoid.Health = e.humanoid.MaxHealth
		e.health = e.humanoid.MaxHealth
		PartBreaks.reset(e.model)
	end
	local g = e.group
	if g then
		place(e, pickNear(g.home, e.species.radius) or g.home, now)
	elseif e.anchor then -- a knight that fell in a fight away from its post
		place(e, e.anchor, now)
		e.model:SetAttribute("EcoYaw", e.anchorYaw)
	end
	e.angryUntil, e.anchor, e.strikeAt = 0, nil, 0
	e.state = ""
	stand(e, e.revive, now, now)
end

local function update(e: Entity, now: number)
	local h = e.humanoid
	if e.state == "Dead" then
		if now >= e.nextAt then
			revive(e, now)
		end
		return
	elseif h and h.Health <= 0 then
		LimbGear.lootNear(e.model, "Leather")
		stand(e, "Dead", now, now + Eco.DEAD_RESPAWN)
		return
	end
	if h then
		if h.Health < e.health then
			struck(e, now)
		end
		e.health = h.Health
	end
	if h and PartBreaks.sinceBreak(e.model) < PartRules.STUN_TIME then
		if e.state ~= "Hurt" then -- a limb just broke: it loses its prey and staggers
			e.target = nil
			e.strikeAt = 0 -- and the blow it was winding up
			stand(e, "Hurt", now, math.huge)
		end
		return
	elseif e.state == "Hurt" then
		stand(e, e.revive, now, now)
	end
	local attack, anchor = e.species.attack, e.anchor
	if e.kind ~= "circle" and e.model:GetAttribute("Stunned") then -- held by a weapon (Systems/Combat)
		e.strikeAt = 0 -- the blow it was winding up is lost
		if e.speed > 0 or e.state ~= e.revive then
			stand(e, e.revive, now, now + 0.1)
		end
		local thrown = e.model:GetAttribute("Thrown") -- by a storm, to this place on the floor
		if typeof(thrown) == "Vector3" then
			e.model:SetAttribute("Thrown", nil)
			place(e, thrown, now)
		end
	elseif attack and e.angryUntil > 0 then
		updateAngry(e, attack, now)
	elseif anchor then
		updateReturn(e, anchor, now)
	elseif e.kind == "grazer" then
		updateGrazer(e, now)
	elseif e.kind == "wolf" then
		updateWolf(e, now)
	elseif e.kind == "patrol" then
		updatePatrol(e, now)
	end
	-- the Root follows the animal: every tick while it moves, once a second for a drake
	if e.kind == "circle" then
		if now - e.writtenAt >= 1 then
			e.writtenAt = now
			e.root.CFrame = CFrame.new(posOf(e, now))
		end
	elseif e.speed > 0 or e.writtenAt < e.t0 then
		e.writtenAt = now
		e.root.CFrame = CFrame.new(posOf(e, now) + Vector3.new(0, e.species.height / 2, 0))
	end
end

local function tick()
	local started = os.clock()
	local now = workspace:GetServerTimeNow()
	for _, e in entities do
		xpcall(update, function(err)
			warn(`Ecosystem {e.model.Name}: {err}`)
		end, e, now)
	end
	local ms = (os.clock() - started) * 1000
	local old = workspace:GetAttribute("EcoTickMs")
	workspace:SetAttribute("EcoTickMs", if type(old) == "number" then old * WEIGHT + ms * (1 - WEIGHT) else ms)
end

local Ecosystem = {}

function Ecosystem.start()
	folder = Instance.new("Folder")
	folder.Name = "Ecosystem"
	folder.Parent = workspace
	-- clients build the visuals from the Blender kit when the place has it (tools/world/MapBuilder/EcoKit.luau)
	local kit = ServerStorage:FindFirstChild("EcoKit")
	if kit and not ReplicatedStorage:FindFirstChild("EcoKit") then
		kit:Clone().Parent = ReplicatedStorage
	end
	local now = workspace:GetServerTimeNow()
	spawnGrazers(Eco.SPECIES.Stag, now)
	spawnGrazers(Eco.SPECIES.Warhorse, now)
	spawnWolves(Eco.SPECIES.Wolf, now)
	spawnPatrols(Eco.SPECIES.Knight, now)
	spawnSkirmishes(Eco.SPECIES.Knight, now)
	spawnDrakes(Eco.SPECIES.Drake, now)
	workspace:SetAttribute("EcoCount", #entities)
	workspace:SetAttribute("EcoTickMs", 0)
	while true do
		task.wait(Eco.TICK)
		tick()
	end
end

return Ecosystem
