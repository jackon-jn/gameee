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
		text = "The final page of this world remains blank. Your first step shall be the opening sentence of this era.",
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
		text = "The ground spoke first. Then the Shard of Oryndal rose from it, a mountain that had learned to walk.",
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

-- The text of a line with its argument filled in, or nil for an unknown id.
function Chronicle.text(id: string, arg: string?): (string?, ("prose" | "fable")?)
	local line = Chronicle.LINES[id]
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
