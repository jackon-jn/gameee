--!strict
-- The Chronicler's lines (docs/MVP-SPEC.md, "Chronicle"): the voice of the origin tome, shown as ink prose or as a
-- Fable banner. The server sends a line id and one argument; the client reads the text here. No book follows the player.
local ReputationConfig = require(script.Parent.ReputationConfig)
local WorldLayout = require(script.Parent.WorldLayout)

export type Line = { style: "prose" | "fable", text: string }

local Chronicle = {}

Chronicle.ARG_MAX = 40 -- characters of the argument a line may carry
local TOLD_BYTES = 560 -- a told line is measured by the server, in characters of up to 4 bytes

Chronicle.LINES = {
	firstSteps = {
		style = "prose",
		text = "The page was blank until you looked east, and found a city waiting on it.",
	},
	meadowEdge = {
		style = "prose",
		text = "The terrace ends, and the Meadows lie open below, a page of green waiting for its first line.",
	},
	meadowgate = {
		style = "prose",
		text = "The stone woke, and three roads showed: the cathedral ahead, a walking colossus, a glimmer in the falls.",
	},
	zone = { style = "prose", text = "A new place drew breath on the page: {arg}." },
	way = { style = "prose", text = "The stone woke under your hand, and the road to {arg} was written in." },
	seal = {
		style = "prose",
		text = "Here the ink stops. {arg} is sealed, its pages bound shut until the story is ready.",
	},
	golemSeen = {
		style = "prose",
		text = "[Footnote: the birds left the trees before it stepped.]",
	},
	golemFell = { style = "fable", text = "[Fable, 'One Who Surpassed the Dawn Giant,' has begun its first line.]" },
	wardenFell = { style = "fable", text = "[Fable, 'Breaker of {arg},' has begun its first line.]" },
	inkDropped = {
		style = "prose",
		text = "Your ink spilled where you fell. Some of what you remembered stayed there.",
	},
	inkRecovered = {
		style = "prose",
		text = "You gathered the spilled ink, and {arg} lost lines found their way home.",
	},
	inkLost = { style = "prose", text = "The old stain dried before you came back for it. Those lines are gone." },
	chapter = { style = "fable", text = "[Chapter written: {arg}.]" },
	-- open-world pass (2026-12-21): short system notices in the Fable style
	trapFell = {
		style = "fable",
		text = "[Scenario: escape {arg}. The way out glows ahead, or touch Return to go home.]",
	},
	nightFalls = { style = "fable", text = "[Night falls. Something wakes in the southern reeds.]" },
	dawnBreaks = { style = "fable", text = "[Dawn breaks. What hunted in the dark sinks back into the mire.]" },
	bossPhase = { style = "fable", text = "[{arg} turns the page. Its next act begins.]" },
	delve = { style = "fable", text = "[Hidden scenario cleared: {arg}.]" },
	-- a line the server's book wrote itself (ChronicleWords), names already in it
	told = { style = "prose", text = "{arg}" },
} :: { [string]: Line }

-- What entering a place writes: the region under its name on the card and the sentence that follows it (the line id is
-- "arrive_" and the place's id), for every row of WorldLayout.ZONES and PLACES. `title` replaces the row's own name.
export type Arrival = { title: string?, sub: string?, line: string }
Chronicle.ARRIVALS = {
	-- the hub and the villages: the card comes at once and has no region under the name
	Hub = { title = "Aevrathos", line = "All roads end here. Most stories begin here by mistake." },
	Millbrook = { line = "The wheel turns, the bread rises. Some mornings are worth writing twice." },
	Riverbend = { line = "Every house faces the water, in case it has something to say." },
	Pinehollow = { line = "The elves here count rings, not years." },
	Ashford = { line = "Their hearths were lit long ago and never fully allowed to sleep." },
	-- the open country and the realms
	Wilds = { sub = "No realm's land", line = "Nobody agreed on a name for this stretch, so the grass kept it." },
	DawnMeadow = { sub = "Around the capital", line = "Morning comes here first and is in no hurry to go." },
	RealmSolarian = { sub = "Realm of the sun", line = "Here even the shadows stand up straight." },
	RealmSylvana = {
		sub = "Realm of the grove",
		line = "The forest remembers your footsteps. It has not decided about you.",
	},
	RealmNoctis = {
		sub = "Realm of the dusk",
		line = "The light goes violet at the border, as if evening kept a gate.",
	},
	RealmDraconic = { sub = "Realm of the flame", line = "The ground is warm enough to dry your boots on." },
	HalcyonIsles = {
		sub = "Above the clouds",
		line = "Grass, then an edge, then cloud. Kick a pebble and hear nothing.",
	},
	Embermaw = { sub = "Under the Ashlands", line = "The mountain swallowed a kingdom and has not finished chewing." },
	StarlightAbyss = { sub = "Under the world", line = "Far below the sun, something learned to shine by itself." },
	-- landmarks
	Castle = { sub = "Solarian Dominion", line = "The banners are clean. Someone still expects a king." },
	Solarian = { sub = "Solarian Dominion", line = "Light was kept here the way others keep grain." },
	Cinderhold = { sub = "Draconic Ashlands", line = "A house that burned and refused to fall down." },
	Noctis = { sub = "Noctis Reach", line = "The bells still ring for a congregation of fog." },
	WorldTree = { sub = "Sylvana Wildwood", line = "Its oldest leaf is older than the word for leaf." },
	WellHouse = { sub = "The south forest", line = "Drop a stone. Wait. Keep waiting." },
	HilltopShrine = { sub = "Dawn Meadow", line = "Small shrine, long view. The offering is the climb." },
	TempleRuins = { sub = "Dawn Meadow", line = "The roots got here first to pray." },
	Catacombs = { sub = "The Golden Vale", line = "Sealed from outside. That is the detail worth noticing." },
	CrystalMineGate = { sub = "The Wildlands", line = "Past this gate, every pick has an echo." },
	AmethystMine = { sub = "Under the hills", line = "The stone grew violet listening to the dark." },
	CrimsonMire = { sub = "Under the hills", line = "Step where the reeds are old." },
	MistfallHollow = { sub = "Behind the water", line = "Sound arrives late here, when it arrives at all." },
	SeedkeeperLedge = { sub = "On the World Tree", line = "Someone saved seeds for a spring they would not see." },
	WhisperdeepCave = { sub = "Under the hills", line = "Speak softly. The cave repeats only what it likes." },
	SableveinMine = { sub = "Under the hills", line = "Count the lamps on the way in. The timber creaks between them." },
	-- the coast and the sea
	MossmouthStrand = { sub = "The coast", line = "The tide reads the sand and erases the draft." },
	LanternSands = { sub = "The coast", line = "Fishers leave a light here for boats long overdue." },
	SylvanStrand = { sub = "The coast", line = "The trees walk down to the sea and stop, politely." },
	StormwatchLight = { sub = "The coast", line = "One lamp, many storms, no complaints on record." },
	Gullstone = { sub = "The open sea", line = "The gulls hold the deed and will discuss nothing." },
	QuillStacks = { sub = "The open sea", line = "Stone pens, standing in the sea, waiting for a hand." },
	Driftwood = { sub = "The open sea", line = "Everything here was part of something else." },
	Inkwell = { sub = "The open sea", line = "The water in the middle is darker than it should be." },
	Farshore = { sub = "Beyond the sea", line = "From here the old country is only a sentence." },
	Inkdeep = { sub = "Under the sea", line = "Under this water lie the pages that were thrown away." },
	-- sites in the wilds
	SunkenNave = { sub = "The Wildlands", line = "The choir drowned. The acoustics survived." },
	WyvernRoost = { sub = "The Wildlands", line = "Old bones below, fresh claw marks above." },
	Sunwatch = { sub = "The Wildlands", line = "Half a tower, a long view, and wind coming up out of the gorge." },
	FrontierWatch = { sub = "The Wildlands", line = "The last fire before the map gets vague." },
	SilverrunBridge = {
		sub = "Solarian Dominion",
		line = "Built by two villages that still disagree about who built it.",
	},
	LanternCaps = { sub = "The Wildlands", line = "Mushrooms, glowing, entirely pleased with themselves." },
	BarrowCamp = { sub = "The Wildlands", line = "Campers sleep soundly here. The barrow sleeps lighter." },
	PilgrimsRest = { sub = "The Wildlands", line = "Many sat here meaning to go on tomorrow." },
	MosswaterBridge = { sub = "The Wildlands", line = "The stones are green and soft underfoot. Cross slowly." },
	AshenOssuary = { sub = "The Wildlands", line = "Ash keeps no names, so the bones are stacked with care." },
	CinderScar = { sub = "Draconic Ashlands", line = "The land has healed badly and knows it." },
	HollowrootGate = { sub = "The Wildlands", line = "A tree died above. Its memory is still down here." },
	-- places without a zone (WorldLayout.PLACES)
	BookTower = { sub = "Aevrathos", line = "No one has read the top floor. The clouds keep the place." },
	GoldenVale = { sub = "West of the capital", line = "Long grass, an old windmill, and a wind that does the rounds." },
	SunscarPlateau = { sub = "The Wildlands", line = "The stone here is gold and holds the noon heat well past dark." },
	SnowHeights = { sub = "The Wildlands", line = "Snow keeps every footprint until it decides otherwise." },
	GreatWaterfall = { sub = "Solarian Dominion", line = "Stand close and you stop hearing your own boots." },
	SnowCamp = {
		sub = "Under the Snow Heights",
		line = "Poles with red bands mark the path for days it cannot be seen.",
	},
	EmberLanding = {
		sub = "Draconic Ashlands",
		line = "Two fires for the boats, and black stone the rest of the way up.",
	},
	HarbourReach = { sub = "The Wildlands", line = "The sea went out one year. The ship is still waiting for it." },
	TwinEnclave = { sub = "The Wildlands", line = "Half the ring is pale and half is black. They do not quite touch." },
	SkyArchipelago = { sub = "Over the eastern sea", line = "Grass, old stone, and a long way down on every side." },
	EmbermawGate = { sub = "Draconic Ashlands", line = "The path goes down, and the warm air comes up to meet it." },
	MirrorTarn = { sub = "The Wildlands", line = "On still days the lake has the better copy of the sky." },
	LotusShore = { sub = "The Wildlands", line = "The water keeps still here, so the flowers can listen." },
	GreatRibs = { sub = "The Wildlands", line = "Something lay down here once, and the moss was kind to it." },
	ChainedCrystal = { sub = "The Wildlands", line = "Four chains hold it. It turns all the same." },
	SilverMouth = { sub = "Solarian Dominion", line = "The river slows down here and lets go of its silver." },
	MossHead = {
		sub = "The Wildlands",
		line = "Green water, cold to the wrist. The river starts here without a sound.",
	},
	SunderGorge = { sub = "The Solarian border", line = "Shout across and your voice comes back lower than it left." },
	MistfallRavine = { sub = "The Sylvana border", line = "The mist lies level here. The ground does not." },
	Hollowmere = { sub = "The Noctis border", line = "The falls keep talking to whoever climbed down and stayed." },
	TrapRuinsWest = { sub = "Dawn Meadow", line = "The roof is gone. It is the floor that wants watching." },
	TrapRuinsEast = { sub = "Dawn Meadow", line = "The doorway outlived the house. Mind what it opens on." },
	RootHollow = {
		sub = "Under the World Tree",
		line = "The beams in this hall are roots. Some of them are still growing.",
	},
	NoctisCrypt = {
		sub = "Under the cathedrals",
		line = "The light is violet down here, and every step comes back twice.",
	},
	SunVault = { sub = "Under the Dominion", line = "They buried a little daylight here and locked the door on it." },
	DragonForge = {
		sub = "Under the Ashlands",
		line = "Black glass walls, and a seam of fire in the floor between them.",
	},
} :: { [string]: Arrival }

-- The line written during a boss's entrance (client BossPresentation), by BossId; a world event's boss has `eventSeen`.
Chronicle.SEEN = {
	StoneGolem = "golemSeen",
	Thornmaw = "thornmawSeen",
	["Ashen Warden"] = "wardenSeen",
	Mirefang = "mirefangSeen",
} :: { [string]: string }

-- Lines only a client says, kept out of LINES, which CombatAndStoryContract lists: the arrivals and the boss entrances.
local shown: { [string]: Line } = {
	thornmawSeen = { style = "prose", text = "[Footnote: the hedge was shorter yesterday.]" },
	wardenSeen = { style = "prose", text = "[Footnote: the earlier maps leave a gap here.]" },
	mirefangSeen = { style = "prose", text = "[Footnote: the frogs stopped first.]" },
	eventSeen = { style = "prose", text = "[Footnote: nobody wrote this one in. It came anyway.]" },
}
for id, arrival in Chronicle.ARRIVALS do
	shown["arrive_" .. id] = { style = "prose", text = arrival.line }
end

-- The text of a line with its argument filled in, or nil for an unknown id.
function Chronicle.text(id: string, arg: string?): (string?, ("prose" | "fable")?)
	local line = Chronicle.LINES[id] or shown[id]
	if not line then
		return nil, nil
	end
	local filled = string.gsub(line.text, "{arg}", function()
		return string.sub(arg or "", 1, if id == "told" then TOLD_BYTES else Chronicle.ARG_MAX)
	end)
	return filled, line.style
end

-- One book per server: what happened here (server Chronicle.note), who hears of it, and where the pages point.
export type Data = { [string]: string | number }
export type Tone = "order" | "neutral" | "chaos"
type Keys = { [string]: "string" | "number" }
export type Kind = {
	needs: Keys, -- the keys a note must carry
	may: Keys?, -- the keys it can carry too
	same: { string }, -- notes alike in these keys are one event ...
	again: number, -- ... for this many seconds
	range: number?, -- studs within which others hear of it (nil: the whole server, 0: only the player it is about)
	soft: ("others" | "all")?, -- who hears it only after SOFT_GAP seconds without a line
	omen: number?, -- how strongly the page points at its place
}

Chronicle.PAGES = 30 -- the notes the book keeps in mind for its omens
Chronicle.TOLD_MAX = 140 -- characters of a told line, names filled in
Chronicle.SOFT_GAP = 200 -- seconds
Chronicle.QUIET_AFTER = 240 -- seconds without a page before the book remarks on it
Chronicle.OMEN_HALF = 600 -- seconds after which a page points half as strongly

local BOSS_AT: Keys = { boss = "string", place = "string", x = "number", z = "number" }

-- who, last and most are UserIds; place is an id from WorldLayout; ["credit:<UserId>"] is that player's share, 0 to 1.
local kinds: { [string]: Kind } = {
	bossSighted = {
		needs = BOSS_AT,
		may = { who = "number" } :: Keys,
		same = { "boss", "place" },
		again = 120,
		range = 1200,
		soft = "others",
		omen = 2,
	},
	rally = { needs = BOSS_AT, may = { who = "number" } :: Keys, same = { "boss", "place" }, again = 30, omen = 1 },
	bossFell = {
		needs = { boss = "string", place = "string", x = "number", z = "number", seconds = "number" },
		may = { last = "number", most = "number", forced = "string" } :: Keys, -- forced = "yes": an admin brought it
		same = { "boss", "place" },
		again = 30,
	},
	rallyFailed = { needs = BOSS_AT, same = { "boss", "place" }, again = 30, range = 2500, omen = 3 },
	eclipseBegins = { needs = {}, same = {}, again = 60 },
	eclipseEnds = { needs = {}, same = {}, again = 60 },
	stormBreaks = { needs = {}, same = {}, again = 60, soft = "all" },
	travellerHome = {
		needs = { who = "number", name = "string", place = "string" },
		same = { "who", "name" },
		again = 10,
		range = 300,
		soft = "others",
		omen = 1,
	},
	guardDowned = {
		needs = { who = "number", place = "string" },
		same = { "who" },
		again = 10,
		range = 300,
		soft = "others",
	},
	-- The hunt (Journal/Hunt), for the hunter alone: a sign found, with the way on from it; an empty lair when they passed
	-- every sign; and an empty lair they have to wait at.
	huntSign = {
		needs = { who = "number", hint = "string" },
		may = { tracks = "string", cart = "string" } :: Keys,
		same = { "who", "hint" },
		again = 10,
		range = 0,
	},
	huntLost = { needs = { who = "number", place = "string" }, same = { "who", "place" }, again = 120, range = 0 },
	huntEarly = { needs = { who = "number", place = "string" }, same = { "who", "place" }, again = 120, range = 0 },
	debtPaid = { needs = { who = "number", gold = "number" }, same = { "who" }, again = 10, range = 0 },
	standing = { needs = { who = "number", to = "string" }, same = { "who", "to" }, again = 10, range = 0 },
	chapterDone = { needs = { who = "number", title = "string" }, same = { "who", "title" }, again = 10, soft = "all" },
	rareFish = {
		needs = { who = "number", fish = "string" },
		may = { place = "string" } :: Keys, -- none out at sea, past every named place
		same = { "who", "fish" },
		again = 10,
		range = 300,
		soft = "others",
		omen = 1,
	},
	firstVisit = {
		needs = { who = "number", place = "string" },
		same = { "place" },
		again = math.huge,
		soft = "all",
		omen = 1,
	},
	quiet = { needs = {}, may = { place = "string" } :: Keys, same = {}, again = 60, soft = "all" },
}
Chronicle.KINDS = kinds

export type Place = { id: string, name: string, at: Vector2, wide: boolean } -- wide: a region you are in, not at

local OPEN_COUNTRY = "Wilds" -- the zone of everywhere that has no name of its own
local WIDE = 1200 -- studs across
local SPOT = 100 -- studs across; anything smaller is a secret, so the book does not name it as a landmark
local SKY = 1000 -- a zone that starts above this height is no landmark on the ground

-- Every named place by its id in small letters: the callers write "hub", "Hub" and "villageMillbrook" for the same ones.
local places: { [string]: Place } = {}
local landmarks: { Place } = {}
for _, stone in WorldLayout.WAYSTONES do
	places[string.lower(stone.id)] = { id = stone.id, name = stone.label, at = stone.at, wide = false }
end
for _, zone in WorldLayout.ZONES do
	local middle, across = (zone.min + zone.max) / 2, zone.max.X - zone.min.X
	local place = { id = zone.id, name = zone.name, at = Vector2.new(middle.X, middle.Z), wide = across >= WIDE }
	places[string.lower(zone.id)] = place
	if zone.layer == "Overworld" and across > SPOT and across < WIDE and zone.min.Y < SKY then
		table.insert(landmarks, place)
	end
end

function Chronicle.place(id: string): Place?
	local key = string.lower(id)
	return places[key] or places[(string.gsub(key, "^village", ""))]
end

-- The place a note names, and whether it only happened near there: out in the open it is the nearest landmark.
function Chronicle.where(data: Data): (Place?, boolean)
	local place = if type(data.place) == "string" then Chronicle.place(data.place) else nil
	if not place or place.id ~= OPEN_COUNTRY or type(data.x) ~= "number" or type(data.z) ~= "number" then
		return place, false
	end
	local at = Vector2.new(data.x, data.z)
	local nearest, best = place, math.huge
	for _, landmark in landmarks do
		local distance = (landmark.at - at).Magnitude
		if distance < best then
			nearest, best = landmark, distance
		end
	end
	return nearest, true
end

-- What is wrong with a note, or nil. The callers are fights and guards, so a bad note is told apart, never an error.
function Chronicle.problem(kind: unknown, data: unknown): string?
	local rule = if type(kind) == "string" then Chronicle.KINDS[kind] else nil
	if not rule then
		return `no such kind: {tostring(kind)}`
	elseif type(data) ~= "table" then
		return `{kind}: no data`
	end
	local values = data :: { [unknown]: unknown }
	for key in rule.needs do
		if values[key] == nil then
			return `{kind}: {key} is missing`
		end
	end
	for key, value in values do
		local want: string? = rule.needs[key :: any] or (rule.may and rule.may[key :: any])
		local credit = type(key) == "string" and string.match(key, "^credit:%-?%d+$") ~= nil
		if want and type(value) ~= want then
			return `{kind}: {key} must be a {want}`
		elseif type(value) == "number" and (value ~= value or math.abs(value) == math.huge) then
			return `{kind}: {key} is not a real number`
		elseif credit and (type(value) ~= "number" or value < 0 or value > 1) then
			return `{kind}: {key} must be between 0 and 1`
		elseif key == "place" and want and not Chronicle.place(tostring(value)) then
			return `{kind}: no such place: {value}`
		end
	end
	return nil
end

-- Two notes with the same key are the same event.
function Chronicle.key(kind: string, data: Data): string
	local parts = { kind }
	for _, name in Chronicle.KINDS[kind].same do
		table.insert(parts, tostring(data[name]))
	end
	return table.concat(parts, "|")
end

-- Whether a note is about this player: named in it, or paid for the fight (a share of 0 is somebody who only helped).
function Chronicle.isAbout(data: Data, userId: number): boolean
	return data.who == userId or data.last == userId or data.most == userId or data["credit:" .. userId] ~= nil
end

-- `distance` is nil for a reader without a character; `silence` is the seconds since the reader's last line.
function Chronicle.hears(rule: Kind, about: boolean, distance: number?, silence: number): boolean
	if not about and rule.range and (not distance or distance > rule.range) then
		return false
	end
	local soft = rule.soft == "all" or (rule.soft == "others" and not about)
	return not soft or silence >= Chronicle.SOFT_GAP
end

-- The tone follows the reader's standing in the towns.
function Chronicle.tone(score: unknown, bounty: unknown): Tone
	local standing = ReputationConfig.standing(
		if type(score) == "number" then score else 0,
		if type(bounty) == "number" then bounty else 0
	)
	return if standing == "Hero" then "order" elseif standing == "Neutral" then "neutral" else "chaos"
end

export type Page = { kind: string, data: Data, at: number }

-- The places the pages point at, oldest page first: { [place id]: weight }. When a boss falls, the earlier pages about it
-- and about the place where it fell stop counting.
function Chronicle.omens(pages: { Page }, now: number): { [string]: number }
	local weights: { [string]: number } = {}
	local closed: { [string | number]: boolean } = {}
	for i = #pages, 1, -1 do
		local page = pages[i]
		local place = Chronicle.where(page.data)
		local boss, weight = page.data.boss, Chronicle.KINDS[page.kind].omen
		if place and page.kind == "bossFell" then
			closed[place.id], closed[boss] = true, true
		elseif place and weight and not closed[place.id] and not (boss and closed[boss]) then
			local faded = weight * 0.5 ^ ((now - page.at) / Chronicle.OMEN_HALF)
			weights[place.id] = (weights[place.id] or 0) + faded
		end
	end
	return weights
end

return Chronicle
