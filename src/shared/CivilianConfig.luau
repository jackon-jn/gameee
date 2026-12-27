--!strict
-- The people of the hub: who they are, the paths they walk, the guards' posts, where lost travellers wait, and what
-- everyone says (docs/MVP-SPEC.md "Civilians and guards"). Pure: the server decides where they go, each client draws
-- them. Path points were measured clear of buildings in Gameeee on 2026-12-24.
local CapitalLayout = require(script.Parent.CapitalLayout)
local Villages = require(script.Parent.Villages)

local CivilianConfig = {}

local V3 = Vector3.new

CivilianConfig.TAG = "Civilian" -- the Model the server makes for each person
CivilianConfig.COUNT = 10 -- townspeople walking the hub
CivilianConfig.TICK = 0.25 -- seconds between server decisions
CivilianConfig.WALK = 7 -- studs a second
CivilianConfig.FLEE = 18
CivilianConfig.CHASE = 27 -- a little over a player's hub walk (24): sprint, ride or leave town to get away
CivilianConfig.FOLLOW = 25
CivilianConfig.PAUSE = { min = 3, max = 10 } -- seconds a townsperson stands at a corner
CivilianConfig.FLEE_TIME = 8 -- seconds a struck townsperson keeps running
CivilianConfig.TALK_RANGE = 10 -- studs: the Talk prompt's reach
CivilianConfig.SERVER_RANGE = 16 -- what the server accepts (prompt reach + slack)

CivilianConfig.SIGHT = 80 -- studs at which a guard sees a wanted player
CivilianConfig.GIVE_UP = 130 -- studs from the guard's post at which it turns back
CivilianConfig.ARREST_RANGE = 6
CivilianConfig.REPATH = 1 -- the least seconds between two path searches by one guard
CivilianConfig.CALM_AFTER_ARREST = 5 -- seconds in which the player cannot be arrested again

CivilianConfig.FOLLOW_GAP = 6 -- studs behind the player
CivilianConfig.LOSE_RANGE = 70 -- studs at which a follower loses the player and stops
CivilianConfig.LOST_RETURN = 90 -- seconds a left traveller waits before going back to where they were found
CivilianConfig.LOST_RESPAWN = 300 -- seconds after a rescue before another traveller waits there

CivilianConfig.DRAW = 180 -- studs from the camera within which a figure is drawn
CivilianConfig.ANIMATE = 90 -- and within which it moves its arms and legs
CivilianConfig.CHATTER = { every = 14, range = 45, shown = 4 } -- seconds, studs, seconds (client only)

-- Corners of the walk and the straight, clear stretches between them. y is the paving.
CivilianConfig.NODES = {
	P0 = V3(78, 40.5, 30),
	P1 = V3(36, 40.5, 95),
	P2 = V3(-30, 40.5, 92),
	P3 = V3(-76, 40.5, 30),
	P4 = V3(-76, 40.5, -28),
	P5 = V3(-40, 40.5, -95),
	P6 = V3(40, 40.5, -95),
	P7 = V3(78, 40.5, -36),
	G = V3(-126, 40.5, -12), -- in front of the market arch
	W1 = V3(-176, 40.5, -9),
	W2 = V3(-246, 40.5, -3),
	W3 = V3(-297, 40.4, -11), -- under the bridge house
	W4 = V3(-357, 40.4, -5),
	W5 = V3(-412, 40.1, 0),
	E1 = V3(170, 40.5, -14),
	E2 = V3(225, 39.8, -14),
	E3 = V3(280, 35.3, -14),
	E4 = V3(340, 33.8, -14),
	S0 = V3(0, 40.5, 126), -- the gatehouse: its mouth, the end of its floor, the foot of its ramp
	S1 = V3(4.5, 40.6, 178),
	S1b = V3(6, 35.5, 200),
	S2 = V3(14, 33.3, 225),
	S3 = V3(14, 27.8, 280),
	S4 = V3(14, 21.8, 340),
	S5 = V3(14, 14.6, 410),
	S6 = V3(14, 7.9, 480),
} :: { [string]: Vector3 }
CivilianConfig.LINKS = {
	{ "P0", "P1" },
	{ "P1", "P2" },
	{ "P2", "P3" },
	{ "P3", "P4" },
	{ "P4", "P5" },
	{ "P5", "P6" },
	{ "P6", "P7" },
	{ "P7", "P0" },
	{ "P4", "G" },
	{ "G", "W1" },
	{ "W1", "W2" },
	{ "W2", "W3" },
	{ "W3", "W4" },
	{ "W4", "W5" },
	{ "P7", "E1" },
	{ "E1", "E2" },
	{ "E2", "E3" },
	{ "E3", "E4" },
	{ "P1", "S0" },
	{ "P2", "S0" },
	{ "S0", "S1" },
	{ "S1", "S1b" },
	{ "S1b", "S2" },
	{ "S2", "S3" },
	{ "S3", "S4" },
	{ "S4", "S5" },
	{ "S5", "S6" },
} :: { { string } }

-- The townspeople's day runs on the same `plan` as a village's. They sleep and shelter behind the doors of the west
-- street's houses: a corner just outside each door, one straight stretch from the street.
CivilianConfig.HOURS = { wake = 6, work = 8, sleep = 22 }
CivilianConfig.HOMES = {} :: { string }
local DOORS = { -- house (CapitalLayout block id), the street corner its door is walked to from
	{ "Bookbinder", "W1" },
	{ "Candlemaker", "W2" },
	{ "Tailor", "W3" },
	{ "Bakery", "W4" },
	{ "Mapmaker", "W5" },
}
for _, door in DOORS do
	for _, block in CapitalLayout.BLOCKS do
		if block.id == door[1] then
			local out = if block.door == "S" then 1 else -1
			local id = `Door{block.id}`
			local z = block.c.Y + out * (block.size.Y / 2 + 4)
			CivilianConfig.NODES[id] = V3(CapitalLayout.doorX(block), CivilianConfig.NODES[door[2]].Y, z)
			table.insert(CivilianConfig.LINKS, { door[2], id })
			table.insert(CivilianConfig.HOMES, id)
		end
	end
end
local WORK = { "W1", "W2", "W4", "E1", "E2", "P0", "P3", "S0", "S2", "W5" }
local STALLS = { "P2", "P1", "P0", "W4" } -- corners beside the plaza's and the street's stalls

-- Where guards stand, and the way they face (a flat direction).
export type Post = { at: Vector3, face: Vector3 }
CivilianConfig.POSTS = {
	{ at = V3(-30, 8, 470), face = V3(0, 0, 1) },
	{ at = V3(30, 8, 470), face = V3(0, 0, 1) },
	{ at = V3(-120, 40, 70), face = V3(1, 0, 0) },
	{ at = V3(120, 41, -70), face = V3(-1, 0, 0) },
} :: { Post }
CivilianConfig.VILLAGE_LIVE = 350 -- studs from a village's centre: its people move only while a player is this near
-- Weather ids: under WET the meeting places empty, under FOUL everyone goes home.
CivilianConfig.WET = { Rain = true, Snow = true } :: { [string]: boolean }
CivilianConfig.FOUL = { Storm = true, Blizzard = true } :: { [string]: boolean }
CivilianConfig.VILLAGE_BOSS = 400 -- studs from the centre at which a boss sends everyone home
CivilianConfig.MIDDAY = { from = 11.5, to = 13.5 } -- clock hours at the meeting place
CivilianConfig.EVENING = 17 -- from this hour, the meeting place or a stall

-- Six people to a village, by their people's own names.
CivilianConfig.NAMES = {
	humans = { "Hobb", "Dela", "Perrin", "Ansa", "Cole", "Mirren" },
	["elves and fairies"] = { "Ilvane", "Serith", "Aelwen", "Thessaly", "Pim", "Luz" },
	dwarves = { "Borin", "Hedda", "Durm", "Sigga", "Orrik", "Brannoch" },
	beastfolk = { "Tavi", "Rook", "Nim", "Burrow", "Sorrel", "Kesh" },
} :: { [string]: { string } }

-- The keeper at each village's first stall.
CivilianConfig.KEEPERS = {
	humans = "Wenna",
	["elves and fairies"] = "Caelith",
	dwarves = "Thrain",
	beastfolk = "Juniper",
} :: { [string]: string }

export type Place = "Home" | "Door" | "Work" | "Meet" | "Stall"

-- Where villager `i` wants to be at this clock hour. Hours may run past midnight. In rain only the stalls stay out.
function CivilianConfig.plan(
	hour: number,
	hours: { wake: number, work: number, sleep: number },
	i: number,
	wet: boolean
): Place
	local since = (hour - hours.wake) % 24
	if since >= (hours.sleep - hours.wake) % 24 then
		return "Home"
	end
	local place: Place = "Work"
	if since < (hours.work - hours.wake) % 24 then
		place = "Door"
	elseif hour >= CivilianConfig.MIDDAY.from and hour < CivilianConfig.MIDDAY.to then
		place = "Meet"
	elseif hour >= CivilianConfig.EVENING or hour < hours.wake then
		place = if i % 2 == 0 then "Meet" else "Stall"
	end
	return if wet and place ~= "Stall" then "Home" else place
end

-- The corner townsperson `i` is bound for when `plan` says `place`.
function CivilianConfig.anchor(place: Place, i: number): string
	local function nth(list: { string }): string
		return list[(i - 1) % #list + 1]
	end
	if place == "Home" or place == "Door" then
		return nth(CivilianConfig.HOMES)
	elseif place == "Meet" then
		return `P{(i - 1) % 8}` -- the ring round the gazebo
	end
	return nth(if place == "Work" then WORK else STALLS)
end

-- Whether `at` stands inside one of the four villages.
function CivilianConfig.inVillage(at: Vector3): boolean
	for _, village in Villages do
		if (Vector2.new(at.X, at.Z) - village.centre).Magnitude <= village.radius then
			return true
		end
	end
	return false
end

CivilianConfig.KNEEL = 2.5 -- seconds someone taken down is held before they are led to the nearest post
CivilianConfig.GRAB_SPEED = 16 -- studs a second: a faster rider cannot be pulled down
CivilianConfig.BOSS_NEAR = 150 -- studs to a boss inside which the Watch takes nobody
CivilianConfig.STUCK = 2 -- seconds a guard stands still on a chase before trying another way
CivilianConfig.DEBT_WATCH = { sees = 30, leash = 25, keep = 14 } -- studs: a debtor noticed, followed, kept at
CivilianConfig.WITNESS = 35 -- studs from a blow at which people see it
CivilianConfig.WARY = 600 -- seconds they remember who struck it

-- Where a lost traveller waits, off the roads outside town. Bring them inside the hub.
CivilianConfig.LOST = {
	V3(-900, 34.2, 180),
	V3(820, 16.3, 50),
	V3(-60, 20.3, 820),
} :: { Vector3 }

export type Look = {
	name: string,
	skin: Color3,
	shirt: Color3,
	trousers: Color3,
	hair: Color3?, -- none: a hood in the shirt's colour
	long: boolean?, -- hair down to the shoulders
}
local function look(name: string, skin: Color3, shirt: Color3, trousers: Color3, hair: Color3?, long: boolean?): Look
	return { name = name, skin = skin, shirt = shirt, trousers = trousers, hair = hair, long = long }
end
local rgb = Color3.fromRGB
CivilianConfig.PEOPLE = {
	look("Aldous", rgb(222, 178, 142), rgb(94, 78, 58), rgb(58, 48, 40), rgb(120, 112, 104)),
	look("Maren", rgb(196, 148, 112), rgb(112, 52, 46), rgb(72, 60, 50), rgb(92, 48, 28), true),
	look("Pell", rgb(236, 200, 168), rgb(70, 84, 70), rgb(60, 52, 44), rgb(150, 112, 64)),
	look("Isolde", rgb(148, 104, 74), rgb(78, 70, 104), rgb(54, 46, 50), rgb(34, 28, 28), true),
	look("Garrick", rgb(208, 164, 126), rgb(86, 88, 92), rgb(50, 46, 44), rgb(70, 48, 32)),
	look("Wyn", rgb(118, 82, 58), rgb(140, 110, 66), rgb(70, 58, 46)),
	look("Odette", rgb(230, 190, 156), rgb(124, 100, 82), rgb(82, 66, 56), rgb(128, 88, 50), true),
	look("Bram", rgb(180, 132, 98), rgb(58, 74, 92), rgb(52, 44, 40), rgb(44, 34, 28)),
	look("Sela", rgb(134, 94, 66), rgb(118, 86, 92), rgb(62, 52, 52), rgb(30, 24, 24), true),
	look("Corvin", rgb(214, 172, 138), rgb(60, 58, 56), rgb(44, 40, 38)),
} :: { Look }
CivilianConfig.GUARD_LOOK = look("Town Guard", rgb(206, 164, 128), rgb(70, 72, 78), rgb(46, 46, 50))
CivilianConfig.LOST_LOOK = look("Lost Traveller", rgb(200, 156, 120), rgb(92, 82, 70), rgb(66, 56, 48))

CivilianConfig.LINES = {
	Chatter = {
		"The bells were late again this morning.",
		"They say the ink runs thicker past the gate.",
		"Fresh bread at the tavern, if you hurry.",
		"I heard the golem again last night.",
		"My cousin went west. He writes less every month.",
		"Mind the mist after dark.",
		"Somebody ought to finish that tower.",
		"The smith pays fair for iron, so I hear.",
	},
	Greet = {
		"Good day to you. The roads are long, so rest while you can.",
		"New here? The altar at the plaza is where everyone starts.",
		"There is iron along the Pilgrim Road, for anyone with a pick.",
		"If you see a traveller in trouble out there, bring them home.",
	},
	Hero = {
		"It is you! Half the town owes you a drink.",
		"Hero, the children play at being you. The loud one always wins.",
	},
	Shady = { "I have nothing for you. Please keep walking.", "The guards know your face, you know." },
	Hurt = { "Guards! Guards!", "What did I do to you?", "Help! Somebody!" },
	GuardIdle = { "Keep your blade low in town.", "All quiet. I would like it to stay that way." },
	GuardHero = { "An honour. Pass freely.", "The Watch salutes you." },
	GuardWarn = { "That was your one warning. Strike again and you come with me." },
	GuardWanted = { "There is a price on you: {gold} gold. Pay it now, or I take you in." },
	GuardChase = { "Halt!", "Halt! Stand where you are!", "Stop, in the name of the Watch!" },
	GuardDebt = { "You owe the Watch {gold} gold." },
	Witness = { "Guard! Over here!", "Somebody fetch the Watch!", "I saw that. Guard!" },
	Wary = { "I saw what you did. Not today.", "Keep your hands where I can see them.", "No. Off you go." },
	Owes = { "Pay the Watch what you owe first.", "I hear you owe the Watch. Sort that out." },
	LostAsk = { "Please, I lost the road and I dare not walk it alone. Can you see me back to town?" },
	LostFollow = { "Slow down a little, would you?", "Are those the town walls?", "I owe you for this." },
	LostSafe = { "The town! I will not forget this." },
} :: { [string]: { string } }

-- The corners one straight stretch away from this one.
function CivilianConfig.neighbours(id: string): { string }
	local found = {}
	for _, link in CivilianConfig.LINKS do
		if link[1] == id then
			table.insert(found, link[2])
		elseif link[2] == id then
			table.insert(found, link[1])
		end
	end
	return found
end

--- The next corner on the shortest way (fewest stretches) from `from` to `to`; `to` itself when already there.
function CivilianConfig.step(from: string, to: string): string
	-- searched backwards, so the corner that finds `from` is the next one to walk to
	local seen: { [string]: boolean } = { [to] = true }
	local queue = { to }
	local head = 1
	while queue[head] do
		for _, id in CivilianConfig.neighbours(queue[head]) do
			if id == from then
				return queue[head]
			elseif not seen[id] then
				seen[id] = true
				table.insert(queue, id)
			end
		end
		head += 1
	end
	return to
end

-- The way someone who faces `facing` turns to a player at `to`: towards them, but no farther than GLANCE.turn from
-- their work, and not at all to one too far off or behind their back.
CivilianConfig.GLANCE = { range = 14, turn = math.rad(60), sees = math.rad(110) }
function CivilianConfig.glance(facing: number, from: Vector3, to: Vector3): number
	local G = CivilianConfig.GLANCE
	local dx, dz = to.X - from.X, to.Z - from.Z
	local off = (math.atan2(-dx, -dz) - facing + math.pi) % (2 * math.pi) - math.pi
	if (to - from).Magnitude > G.range or math.abs(off) > G.sees then
		return facing
	end
	return facing + math.clamp(off, -G.turn, G.turn)
end

-- Where someone is at `now`, having left `from` for `to` at `t0`, and whether they are still walking. The server
-- decides with it and every client draws with it, so all agree without a message a step.
function CivilianConfig.positionAt(
	from: Vector3,
	to: Vector3,
	t0: number,
	speed: number,
	now: number
): (Vector3, boolean)
	local distance = (to - from).Magnitude
	if speed <= 0 or distance < 0.01 then
		return to, false
	end
	local share = math.clamp((now - t0) * speed / distance, 0, 1)
	return from:Lerp(to, share), share < 1
end

-- The opening scene keeps a player out of arrests, until they have struck someone and so are clearly playing.
function CivilianConfig.sheltered(introDone: unknown, hasStruck: boolean): boolean
	return introDone ~= true and not hasStruck
end

return CivilianConfig
