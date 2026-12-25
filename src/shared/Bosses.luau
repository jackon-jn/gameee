--!strict
-- Roaming boss numbers and the pure rules around them: the Colossal Stone Golem and the three ambush mini-bosses
-- (docs/spec/WORLD.md). The server reads every number from here; the client reads only what it shows (shake, step).
local Bosses = {}

-- The golem's states and every rule below are in docs/MVP-SPEC.md, "RoamingBoss".
Bosses.GOLEM = {
	name = "Shard of Oryndal",
	health = 24000,
	height = 64, -- studs, feet to crown
	stepPeriod = 2.4, -- seconds per heavy step; the walk speed dips between steps
	stepDip = 0.45, -- share the speed drops at the bottom of a step
	chaseSpeed = 18, -- studs/s in Aggro (the patrol speed is WorldLayout.GOLEM.speed)
	turnRate = 1.2, -- radians per second
	waypointRadius = 30,
	groundCheck = 0.25, -- seconds between terrain raycasts
	posPeriod = 1, -- seconds between workspace GolemPos updates
	meadowMargin = 110, -- studs it keeps outside WorldLayout.DAWN_MEADOW_R

	senseInterval = 0.5, -- seconds between target checks
	eyeShare = 0.85, -- line of sight starts at this share of the height
	aggroRange = 150, -- a seen player this close becomes the target
	giveUpRange = 260,
	loseSightTime = 3, -- seconds out of sight before it gives up
	leash = 500, -- studs from the circuit before it turns back
	calmTime = 8, -- seconds without aggro after a leash break
	restRange = 700, -- with nobody this close it patrols in long steps; past StreamingTargetRadius, so none are seen
	restStep = 0.25, -- seconds one of those steps covers

	probePeriod = 0.25, -- seconds between obstacle probes
	probeShare = 0.5, -- probe height as a share of the height
	probeRadius = 12,
	probeDistance = 45,
	detourHold = 1.5, -- seconds a chosen detour is kept
	detourAngles = { 30, -30, 60, -60, 90, -90 }, -- degrees off the way, tried in this order when it is blocked

	attackRange = 55, -- flat studs to the target to start an attack
	attackCooldown = 4, -- seconds after a stomp or a stagger before the next attack
	stompRadius = 24, -- with stompWindup: a player at its feet walks out of the ring in time (Bosses.spec)
	stompWindup = 2, -- seconds the ring shows before the damage lands
	stompDamage = 55,
	stompMaxDy = 40, -- a player more than this above or below the ring is not hit
	comboHits = 3,
	comboWindup = 1.3, -- first hit
	comboNextWindup = 1.3, -- each later hit
	comboRadius = 12,
	comboMaxDy = 10, -- the hammer hits only near the surface it lands on
	comboReach = 45, -- the ring centre is at most this far in front of the golem
	comboDamage = 30,
	strikeHold = 0.7, -- seconds the impact pose holds

	recoverTime = 3.5, -- stagger after a full combo
	staggerDamage = 2400, -- health lost within staggerWindow that staggers it
	staggerWindow = 6,
	staggerTime = 4,
	staggerCooldown = 25,
	staggerDamageScale = 1.5, -- damage taken while staggered

	shakeRange = 400, -- studs; farther clients feel nothing
	gold = 800,
	item = "GolemCore",
	itemCount = 1,
	respawn = 900, -- seconds after death, the middle of what Bosses.away draws
	danger = 3, -- skulls on the nameplate and the map; the Golem is optional: roads go round its loop
}

export type Mini = {
	name: string,
	health: number,
	height: number,
	speed: number,
	emergeRange: number, -- a player this close wakes it
	giveUpRange: number, -- no player this close for `giveUpTime` seconds: it goes home
	giveUpTime: number,
	swipeRange: number,
	swipeWindup: number,
	swipeCooldown: number,
	swipeRadius: number,
	swipeDamage: number,
	emergeTime: number,
	gold: number,
	item: string,
	itemCount: number,
	respawn: number,
	body: Color3,
	accent: Color3,
	danger: number, -- 1..3 skulls on the nameplate and the map: how hard it hits, never a gate
	nightOnly: boolean?, -- true: it wakes only at night (WorldClock) and goes home at dawn
}

Bosses.SLEEP_POLL = 0.5 -- seconds between a sleeping mini-boss's looks for a player

Bosses.MINI = {
	Thornmaw = {
		name = "Thornmaw",
		health = 3200,
		height = 20,
		speed = 22,
		emergeRange = 60,
		giveUpRange = 150,
		giveUpTime = 8,
		swipeRange = 15,
		swipeWindup = 1,
		swipeCooldown = 2.6,
		swipeRadius = 14,
		swipeDamage = 28,
		emergeTime = 1.6,
		gold = 220,
		item = "WardenSigil",
		itemCount = 1,
		respawn = 420,
		body = Color3.fromRGB(78, 62, 40),
		accent = Color3.fromRGB(120, 200, 70),
		danger = 2,
	},
	["Ashen Warden"] = {
		name = "Ashen Warden",
		health = 4200,
		height = 24,
		speed = 18,
		emergeRange = 60,
		giveUpRange = 150,
		giveUpTime = 8,
		swipeRange = 17,
		swipeWindup = 1.2,
		swipeCooldown = 3,
		swipeRadius = 16,
		swipeDamage = 36,
		emergeTime = 1.8,
		gold = 300,
		item = "WardenSigil",
		itemCount = 1,
		respawn = 480,
		body = Color3.fromRGB(70, 70, 76),
		accent = Color3.fromRGB(255, 150, 60),
		danger = 2,
	},
	Mirefang = {
		name = "Mirefang",
		health = 3600,
		height = 18,
		speed = 26,
		emergeRange = 60,
		giveUpRange = 150,
		giveUpTime = 8,
		swipeRange = 14,
		swipeWindup = 0.9,
		swipeCooldown = 2.4,
		swipeRadius = 13,
		swipeDamage = 30,
		emergeTime = 1.4,
		gold = 260,
		item = "WardenSigil",
		itemCount = 1,
		respawn = 450,
		body = Color3.fromRGB(60, 84, 66),
		accent = Color3.fromRGB(190, 40, 60),
		danger = 3,
		nightOnly = true,
	},
} :: { [string]: Mini }

-- The forest well elevator (WellElevator system): the platform rides between the surface and the Starlight Abyss.
Bosses.ELEVATOR = {
	speed = 80, -- studs per second along the shaft
	callRange = 24, -- a player this close to a station prompt can call the platform
	boardRange = 14, -- a rider must be this close to the platform to start the ride
	settle = 0.8, -- seconds the gates stay open after the platform arrives
	timeoutScale = 3, -- a ride that takes this many times its expected time snaps to the end
}

-- Trap chests and pocket exits (TrapTeleporter system).
Bosses.TRAP = {
	useRange = 14, -- distance from the chest or portal to the player, checked on the server
	cooldown = 6, -- seconds between two teleports of one player
	flash = 0.7, -- seconds the white flash lasts
	streamTimeout = 6, -- seconds to wait for the destination to stream in
}

-- The health a mini-boss goes on with after a wait; 0: it fell. Its wounds close while it sleeps, and out of its hours
-- (not `out`) whatever it does. In its hours nothing closes the wound that felled it.
function Bosses.healthAfter(health: number, most: number, awake: boolean, out: boolean): number
	return if out and (awake or health <= 0) then health else most
end

-- Seconds until a fallen boss returns: around its `respawn`, never the same twice, for a roll `r` in [0, 1).
function Bosses.away(respawn: number, r: number): number
	return respawn * (0.6 + 0.8 * r)
end

-- Camera shake strength 0..1 for a client `distance` studs from the stomp; 0 at and beyond `range`.
function Bosses.shakeScale(distance: number, range: number): number
	if distance >= range or range <= 0 then
		return 0
	end
	local t = 1 - math.max(distance, 0) / range
	return t * t
end

-- Whether `target` stands inside the flat ring of `radius` around `center`, within `maxDy` studs of its height.
function Bosses.inRing(center: Vector3, target: Vector3, radius: number, maxDy: number): boolean
	local dx, dz = target.X - center.X, target.Z - center.Z
	return dx * dx + dz * dz <= radius * radius and math.abs(target.Y - center.Y) <= maxDy
end

-- Whether a point lies farther than `leash` studs from `home` (flat distance): the boss turns back.
function Bosses.beyondLeash(home: Vector3, p: Vector3, leash: number): boolean
	local dx, dz = p.X - home.X, p.Z - home.Z
	return dx * dx + dz * dz > leash * leash
end

-- The leg of a closed loop of `points` nearest to `p` (flat): its first point's index and the distance to it.
function Bosses.closestLeg(points: { Vector3 }, p: Vector3): (number, number)
	local best, bestDistance = 1, math.huge
	for i, a in points do
		local b = points[i % #points + 1]
		local ax, az = b.X - a.X, b.Z - a.Z
		local length2 = ax * ax + az * az
		local t = if length2 > 0 then math.clamp(((p.X - a.X) * ax + (p.Z - a.Z) * az) / length2, 0, 1) else 0
		local dx, dz = p.X - (a.X + ax * t), p.Z - (a.Z + az * t)
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < bestDistance then
			best, bestDistance = i, distance
		end
	end
	return best, bestDistance
end

-- Where a combo ring lands: toward `target`, at most `reach` flat studs from `from` (height of `from`).
function Bosses.comboCenter(from: Vector3, target: Vector3, reach: number): Vector3
	local dx, dz = target.X - from.X, target.Z - from.Z
	local distance = math.sqrt(dx * dx + dz * dz)
	local scale = if distance > reach then reach / distance else 1
	return Vector3.new(from.X + dx * scale, from.Y, from.Z + dz * scale)
end

-- `p` pushed straight out from the world origin to at least `minRadius` flat studs (the meadow the golem avoids).
function Bosses.outsideRadius(p: Vector3, minRadius: number): Vector3
	local distance = math.sqrt(p.X * p.X + p.Z * p.Z)
	if distance >= minRadius then
		return p
	end
	if distance == 0 then
		return Vector3.new(minRadius, p.Y, 0)
	end
	return Vector3.new(p.X / distance * minRadius, p.Y, p.Z / distance * minRadius)
end

return Bosses
