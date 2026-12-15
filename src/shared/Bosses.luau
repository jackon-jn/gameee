--!strict
-- Roaming boss numbers and the pure rules around them: the Colossal Stone Golem and the three ambush mini-bosses
-- (docs/spec/WORLD.md). The server reads every number from here; the client only reads shakeScale.
local Bosses = {}

Bosses.GOLEM = {
	name = "Colossal Stone Golem",
	health = 24000,
	height = 64, -- studs, feet to crown
	stepPeriod = 2.4, -- seconds per heavy step; the walk speed dips between steps
	stompTriggerRange = 150, -- a player this close starts a stomp
	stompRadius = 70,
	stompWindup = 1.5, -- seconds the glowing ring shows before the damage lands
	stompCooldown = 9,
	stompDamage = 55,
	stompMaxDy = 40, -- a player more than this above or below the ring is not hit
	shakeRange = 400, -- studs; farther clients feel nothing
	lootRadius = 300,
	gold = 800,
	item = "GolemCore",
	itemCount = 1,
	respawn = 900, -- seconds after death
	groundCheck = 0.25, -- seconds between terrain raycasts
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
}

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

return Bosses
