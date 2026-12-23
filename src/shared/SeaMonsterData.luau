--!strict
-- Sea monsters: numbers, spawn points and the pure rules the server moves and strikes by (docs/MVP-SPEC.md "The Inkdeep
-- and sea monsters"). The server reads every number from here; the client reads only the look of a strike.
local SeaLayout = require(script.Parent.SeaLayout)

local Data = {}

export type Kind = {
	name: string,
	boss: boolean, -- tagged MiniBoss: heartbeat, kill entry in the Memory Book
	health: number,
	segments: number, -- body pieces behind the head
	girth: number, -- studs across the head
	speed: number, -- studs/s roaming
	chase: number, -- studs/s after a swimmer
	turn: number, -- how quickly it swings round, per second
	sense: number, -- a swimmer this close becomes the target
	giveUp: number,
	leash: number, -- flat studs from its home it will go
	roam: number, -- flat studs from its home it wanders
	minDepth: number, -- it never comes nearer the surface than this
	clear: number, -- studs it keeps over the ground
	strikeRange: number,
	windup: number, -- seconds the mark shows before the bite lands
	radius: number, -- of the bite's sphere
	damage: number,
	cooldown: number,
	gold: number,
	item: string?,
	lootRadius: number,
	respawn: number,
	body: Color3,
	accent: Color3,
}

local rgb = Color3.fromRGB

Data.KINDS = {
	Snapper = {
		name = "Reef Snapper",
		boss = false,
		health = 300,
		segments = 3,
		girth = 4,
		speed = 8,
		chase = 13,
		turn = 3,
		sense = 45,
		giveUp = 80,
		leash = 120,
		roam = 60,
		minDepth = 6,
		clear = 4,
		strikeRange = 10,
		windup = 0.9,
		radius = 7,
		damage = 12,
		cooldown = 2.4,
		gold = 10,
		lootRadius = 80,
		respawn = 90,
		body = rgb(196, 92, 74),
		accent = rgb(255, 214, 150),
	},
	Eel = {
		name = "Lantern Eel",
		boss = false,
		health = 900,
		segments = 9,
		girth = 5,
		speed = 10,
		chase = 15,
		turn = 2.4,
		sense = 60,
		giveUp = 110,
		leash = 170,
		roam = 50,
		minDepth = 60,
		clear = 8,
		strikeRange = 15,
		windup = 1.1,
		radius = 10,
		damage = 24,
		cooldown = 2.8,
		gold = 30,
		lootRadius = 100,
		respawn = 180,
		body = rgb(34, 58, 84),
		accent = rgb(120, 230, 220),
	},
	Blotwyrm = {
		name = "The Blotwyrm",
		boss = true,
		health = 6000,
		segments = 16,
		girth = 16,
		speed = 16,
		chase = 19,
		turn = 1.1,
		sense = 110,
		giveUp = 190,
		leash = 400,
		roam = 230,
		minDepth = 90,
		clear = 16,
		strikeRange = 34,
		windup = 2,
		radius = 22,
		damage = 45,
		cooldown = 4.5,
		gold = 300,
		item = "WardenSigil",
		lootRadius = 150,
		respawn = 600,
		body = rgb(24, 20, 34),
		accent = rgb(232, 220, 190),
	},
} :: { [string]: Kind }

export type Spawn = { kind: string, home: Vector3 }
local V3 = Vector3.new
Data.SPAWNS = {
	{ kind = "Snapper", home = V3(-1300, -30, 4700) },
	{ kind = "Snapper", home = V3(1180, -30, 4900) },
	{ kind = "Snapper", home = V3(1240, -30, 4960) },
	{ kind = "Snapper", home = V3(780, -30, 5480) },
	{ kind = "Eel", home = V3(2730, -95, 4910) }, -- the wreck
	{ kind = "Eel", home = V3(3200, -170, 5345) }, -- the cloister
	{ kind = "Eel", home = V3(3300, -170, 5000) },
	{ kind = "Blotwyrm", home = V3(3050, -220, 5080) },
} :: { Spawn }

Data.WAKE = 500 -- studs: with no player this close a monster stands still and costs nothing
Data.CALM = 8 -- seconds since its last strike, with no target left, before a hurt monster is whole again
Data.SWIM_TOP = 1.5 -- a root higher than this over the water is not swimming
Data.SWIM_SPEED = 14 -- studs/s of a slow swimmer: every mark can be left in time (the spec holds this)

-- Whether a root at `p` is in the sea's water, so a monster may hunt it: never a player on a shore, a boat or a board.
function Data.swims(p: Vector3): boolean
	return SeaLayout.inSea(p.X, p.Z) and p.Y < SeaLayout.SEA_Y + Data.SWIM_TOP
end

-- `p` moved up or down into the water this kind keeps to; nil where the water is too shallow for it.
function Data.keep(kind: Kind, p: Vector3): Vector3?
	local low = (SeaLayout.groundAt(p.X, p.Z)) + kind.clear
	local high = SeaLayout.SEA_Y - kind.minDepth
	if low > high then
		return nil
	end
	return Vector3.new(p.X, math.clamp(p.Y, low, high), p.Z)
end

-- Where a monster with no target heads at time `t`: a slow, never quite repeating loop round its home.
function Data.wander(kind: Kind, home: Vector3, seed: number, t: number): Vector3
	local w = kind.speed / kind.roam * 0.7
	return home
		+ Vector3.new(
			math.cos(t * w + seed) * kind.roam,
			math.sin(t * w * 0.7 + seed * 2) * kind.roam * 0.2,
			math.sin(t * w * 1.3 + seed) * kind.roam
		)
end

function Data.inLeash(kind: Kind, home: Vector3, p: Vector3): boolean
	local dx, dz = p.X - home.X, p.Z - home.Z
	return dx * dx + dz * dz <= kind.leash * kind.leash
end

-- Whether a monster of this home can bite a swimmer at `p`: inside its leash, with water it keeps to straight above or
-- below `p` and near enough. Only such a swimmer is hunted and paid, so nobody earns from the safe water over it, from a
-- shelf it cannot enter or from outside its leash.
function Data.reaches(kind: Kind, home: Vector3, p: Vector3): boolean
	if not (Data.swims(p) and Data.inLeash(kind, home, p)) then
		return false
	end
	local kept = Data.keep(kind, p)
	return kept ~= nil and math.abs(kept.Y - p.Y) <= kind.strikeRange
end

return Data
