--!strict
-- The words of the server's book (docs/MVP-SPEC.md, "One book per server"): lines per kind of note, per reader (`self`:
-- it is about them, `other`) and per tone. Only the server reads this and sends the finished line.
-- {braces} are filled from the note; a line whose braces the note cannot fill is passed over. {at} is {place} with its
-- "at", "in" or "near". `foot` is a footnote; `when` names something only this reader did (struckLast, didMost).
-- A line says who, where and what it cost. Refused in review: moods, lists of three, riddles, lines for any game.
local Chronicle = require(script.Parent.Chronicle)

export type Entry = { text: string, foot: string?, when: string? }
type ByTone = { neutral: { Entry }, order: { Entry }?, chaos: { Entry }? }

local ChronicleWords = {}

ChronicleWords.NOBODY = "a traveller" -- a player who has left

-- Bosses and places that read wrong without "the".
ChronicleWords.THE = {
	["Shard of Oryndal"] = true,
	["Ashen Warden"] = true,
	["Starlight Abyss"] = true,
	["Crimson Mire"] = true,
	["Hilltop Shrine"] = true,
	["White Royal Castle"] = true,
	["Solarian Sanctum"] = true,
	["Noctis Cathedrals"] = true,
	["Whisperdeep Cave"] = true,
	["Sablevein Mine"] = true,
	["Golden World Tree"] = true,
	["Forest Well"] = true,
	["Overgrown Temple"] = true,
	["Sealed Catacombs"] = true,
	["Crystal Mine Gate"] = true,
	["Stormwatch Light"] = true,
	["Solarian Dominion"] = true,
	["Sylvana Wildwood"] = true,
	["Noctis Reach"] = true,
	["Draconic Ashlands"] = true,
	["Wyvern Roost"] = true,
	["Sunwatch Tower"] = true,
	["Silverrun Bridge"] = true,
	["Mosswater Bridge"] = true,
	["Barrow Camp"] = true,
	["Dawn Meadow Camp"] = true,
} :: { [string]: boolean }

ChronicleWords.LINES = {
	bossSighted = {
		self = {
			neutral = {
				{ text = "You found {boss} {at}. Nobody had written it down before you." },
				{ text = "{boss}, {at}. Yours is the first name beside it." },
			},
		},
		other = {
			neutral = {
				{ text = "{who} has found {boss} {at}." },
				{ text = "{boss} is {at}. Somebody saw it and lived to say so." },
			},
		},
	},
	rally = {
		other = {
			neutral = {
				{ text = "{boss} stands {at}. The mark over it burns for one minute." },
				{ text = "One minute to reach {place}. {boss} is already there." },
			},
		},
	},
	bossFell = {
		self = {
			neutral = {
				{ text = "{boss} fell {at} after {time}. {share} of the wounds were yours." },
				{ text = "{last} struck last {at}. {share} of the work on {boss} was yours." },
				{ text = "The last blow on {boss} was yours. It took {time}, {at}.", when = "struckLast" },
				{ text = "Nobody did more to {boss} than you. {place} has been quiet since.", when = "didMost" },
				{ text = "{boss} fell {at} after {time}, and you were in it." },
			},
		},
		other = {
			neutral = {
				{ text = "{boss} fell {at} after {time}. {last} struck last." },
				{ text = "{most} did most of the work on {boss} {at}. {last} ended it." },
				{ text = "{boss} fell {at}. It took {time}." },
			},
		},
	},
	rallyFailed = {
		other = {
			neutral = {
				{ text = "{boss} left {place} undefeated. The mark has burnt out.", foot = "It may come back there." },
				{ text = "{boss} walked away from {place}. Nobody stopped it." },
			},
		},
	},
	eclipseBegins = {
		other = {
			neutral = {
				{ text = "The moon has covered the sun. This page was written by candle." },
			},
		},
	},
	eclipseEnds = {
		other = {
			neutral = {
				{ text = "The sun is back over Aevrathos. The candle burnt down two fingers." },
			},
		},
	},
	stormBreaks = {
		other = {
			neutral = {
				{ text = "A storm has broken over Aevrathos. The ink runs, so this line is short." },
			},
		},
	},
	travellerHome = {
		self = { neutral = { { text = "{name} is back in {place} because you went along." } } },
		other = { neutral = { { text = "{who} brought {name} home to {place}." } } },
	},
	guardDowned = {
		self = {
			neutral = { { text = "The guards at {place} put you down. Their report is shorter than this line." } },
		},
		other = { neutral = { { text = "{who} argued with the guards at {place} and lost." } } },
	},
	debtPaid = {
		self = { neutral = { { text = "{gold} gold, worked off. The ledger has struck out your line." } } },
	},
	standing = {
		self = { neutral = { { text = "The towns have a new word for you: {to}." } } },
	},
	chapterDone = {
		other = { neutral = { { text = "{who} has closed the chapter called {title}." } } },
	},
	rareFish = {
		self = {
			neutral = {
				{ text = "{fish}, landed {at}. The book does not print most fish." },
				{ text = "{fish}, and it was you who landed it. The book does not print most fish." },
			},
		},
		other = {
			neutral = {
				{ text = "{fish}, landed {at} by {who}." },
				{ text = "{who} has landed a fish worth a line: {fish}." },
			},
		},
	},
	firstVisit = {
		self = { neutral = { { text = "You are the first to reach {place} since this book was opened." } } },
		other = { neutral = { { text = "{who} is the first to reach {place} since this book was opened." } } },
	},
	quiet = {
		other = {
			neutral = {
				{ text = "Four minutes without a line. The last pages still point at {place}." },
				{ text = "Four minutes without a line. The pen is still wet." },
				{ text = "Nobody in Aevrathos has done anything worth ink for four minutes." },
			},
		},
	},
} :: { [string]: { self: ByTone?, other: ByTone? } }

local function withThe(name: string): string
	return if ChronicleWords.THE[name] then "The " .. name else name
end

local function inSentence(name: string): string
	return if string.sub(name, 1, 4) == "The " then "the" .. string.sub(name, 4) else name
end

local function timeText(seconds: number): string
	if seconds < 90 then
		return `{math.max(2, math.floor(seconds))} seconds`
	end
	return `{math.floor(seconds / 60 + 0.5)} minutes`
end

-- What each {brace} reads for one reader. `nameOf` gives the name Roblox shows for a UserId, nil when they have left.
function ChronicleWords.values(data: Chronicle.Data, reader: number, nameOf: (number) -> string?): { [string]: string? }
	local values: { [string]: string? } = {}
	for key, value in data do
		if type(value) == "string" then
			values[key] = value
		end
	end
	for _, key in { "who", "last", "most" } do
		local userId = data[key]
		if type(userId) == "number" then
			values[key] = nameOf(userId) or ChronicleWords.NOBODY
		end
	end
	if data.most == data.last then
		values.most = nil -- a line that names both would name one player twice
	end
	if data.last == reader then
		values.last = nil -- the reader is "you", never a name
		values.struckLast = "yes"
	end
	if data.most == reader then
		values.most = nil
		values.didMost = "yes"
	end
	if type(data.boss) == "string" then
		values.boss = withThe(data.boss)
	end
	local place, near = Chronicle.where(data)
	if place then
		local name = withThe(place.name)
		values.place = name
		values.at = `{if near then "near" elseif place.wide then "in" else "at"} {inSentence(name)}`
	end
	if type(data.seconds) == "number" then
		values.time = timeText(data.seconds)
	end
	if type(data.gold) == "number" then
		values.gold = tostring(math.floor(data.gold))
	end
	local share = data["credit:" .. reader]
	if type(share) == "number" and share > 0 then
		values.share = `{math.max(1, math.floor(share * 100 + 0.5))}%`
	end
	return values
end

-- The text with its braces filled, or nil when a value is missing. The "the" of a boss or a place and "a traveller" follow
-- their spot in the sentence; other names (a chapter, a player) stay as they are.
local function fill(text: string, values: { [string]: string? }): string?
	local complete = true
	local filled = string.gsub(text, ".?.?{%a+}", function(part: string): string
		local before = string.match(part, "^[^{]*") :: string
		local key = string.match(part, "{(%a+)}") :: string
		local found = values[key]
		if not found then
			complete = false
			return part
		end
		local value: string = found
		local opens = before == "" or string.match(before, "^[%.%?!] $") ~= nil
		if opens and value == ChronicleWords.NOBODY then
			value = "A" .. string.sub(value, 2)
		elseif not opens and (key == "boss" or key == "place") then
			value = inSentence(value)
		end
		return before .. value
	end)
	return if complete then filled else nil
end

local function length(text: string): number
	return utf8.len(text) or #text
end

-- The finished line for one reader, or nil when no line fits or the kind has none for this role (a chapter's reader hears
-- of it from MemoryBook). `used` is the reader's memory of the lines they have had: the one they have waited longest for
-- comes next, and `roll` (0 to 1) decides between lines they never had.
function ChronicleWords.compose(
	kind: string,
	about: boolean,
	tone: Chronicle.Tone,
	values: { [string]: string? },
	used: { [string]: number },
	now: number,
	roll: number
): string?
	local byRole = ChronicleWords.LINES[kind]
	local byTone = if about then byRole.self else byRole.other
	if not byTone then
		return nil
	end
	local entries = byTone[tone] or byTone.neutral
	local start = math.floor(roll * #entries)
	local best: Entry?, bestLine = nil, ""
	for i = 0, #entries - 1 do
		local entry = entries[(start + i) % #entries + 1]
		local line = if entry.when and not values[entry.when] then nil else fill(entry.text, values)
		local older = not best or (used[entry.text] or -math.huge) < (used[best.text] or -math.huge)
		if line and older and length(line) <= Chronicle.TOLD_MAX then
			best, bestLine = entry, line
		end
	end
	if not best then
		return nil
	end
	used[best.text] = now
	local foot = if best.foot then fill(best.foot, values) else nil
	local full = if foot then `{bestLine}\n* {foot}` else bestLine
	return if length(full) <= Chronicle.TOLD_MAX then full else bestLine
end

return ChronicleWords
