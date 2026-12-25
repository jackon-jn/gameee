--!strict
-- Headless spec for the words of the server's book (`lune run test`): every note becomes a line that fits, for its doer
-- and for everybody else.
local Chronicle = require(script.Parent.Chronicle)
local Words = require(script.Parent.ChronicleWords)
local WorldLayout = require(script.Parent.WorldLayout)

local DOER, HELPER, WATCHER, GONE = 1, 2, 3, 9
local NAMES = { [DOER] = "Aster", [HELPER] = "Bram", [WATCHER] = "Cleo" }

local function nameOf(userId: number): string?
	return NAMES[userId]
end

local FULL: { [string]: string | number } = {
	who = DOER,
	last = DOER,
	most = HELPER,
	["credit:1"] = 0.42,
	["credit:2"] = 0.58,
	boss = "Ashen Warden",
	place = "Hub",
	x = 0,
	z = 0,
	seconds = 200,
	name = "Old Tam",
	gold = 120,
	to = "Hero",
	title = "The Beginning",
	fish = "Moon Carp",
}

-- A note with only what its kind must carry.
local function plain(kind: string): Chronicle.Data
	local data: { [string]: string | number } = {}
	for key in Chronicle.KINDS[kind].needs do
		data[key] = FULL[key]
	end
	return data
end

local function line(
	kind: string,
	data: Chronicle.Data,
	reader: number,
	used: { [string]: number }?,
	now: number?
): string?
	local values = Words.values(data, reader, nameOf)
	return Words.compose(kind, Chronicle.isAbout(data, reader), "neutral", values, used or {}, now or 0, 0)
end

local function has(text: string?, part: string)
	assert(text and string.find(text, part, 1, true), `"{text}" should hold "{part}"`)
end

return function()
	for kind in Chronicle.KINDS do
		assert(Words.LINES[kind], `{kind} has lines`)
		local data = plain(kind)
		assert(Chronicle.problem(kind, data) == nil, `{kind}: {Chronicle.problem(kind, data)}`)
		local onlyDoer = Chronicle.KINDS[kind].range == 0
		assert(onlyDoer or line(kind, data, WATCHER), `{kind}: a watcher gets a line from the least a note can carry`)
		-- MemoryBook tells the reader of a chapter itself.
		assert(not data.who or kind == "chapterDone" or line(kind, data, DOER), `{kind}: the doer gets a line`)
	end
	for kind in Words.LINES do
		assert(Chronicle.KINDS[kind], `{kind} is a kind`)
	end

	-- Every text can be filled, fits with long names (20 letters is Roblox's limit) and leaves no brace behind.
	local values = Words.values(FULL, 0, function()
		return string.rep("W", 20)
	end)
	values.share, values.struckLast, values.didMost = "100%", "yes", "yes"
	values.place, values.at = "The Solarian Dominion", "near the Solarian Dominion"
	for kind, roles in Words.LINES do
		for _, tones in roles :: { [string]: { [string]: { Words.Entry } } } do
			for tone, entries in tones do
				for _, entry in entries do
					local only = { [kind] = { other = { neutral = { entry } } } }
					local before = Words.LINES
					Words.LINES = only
					local text = Words.compose(kind, false, "neutral", values, {}, 0, 0)
					Words.LINES = before
					assert(text, `{kind}/{tone} is too long or has an unknown brace: {entry.text}`)
					assert(not string.find(text, "[{}]"), `{kind}/{tone} keeps a brace: {text}`)
					assert(utf8.len(text) <= Chronicle.TOLD_MAX, `{kind}/{tone} is too long: {text}`)
				end
			end
		end
	end

	-- The doer, the helper and the watcher of one fight read different lines, and nobody reads their own name.
	local fell: any = table.clone(FULL)
	fell.who = nil
	local doer, helper, watcher =
		line("bossFell", fell, DOER), line("bossFell", fell, HELPER), line("bossFell", fell, WATCHER)
	has(doer, "42%")
	has(helper, "58%")
	has(watcher, "Aster")
	assert(not string.find(doer :: string, "Aster") and not string.find(helper :: string, "Bram"), "you are not a name")

	-- One player who did everything is not named twice, and a player who left is a traveller.
	local alone: Chronicle.Data =
		{ boss = "Thornmaw", place = "Hub", x = 0, z = 0, seconds = 30, last = GONE, most = GONE }
	local seen, used = {}, {}
	for turn = 1, 12 do
		local text = line("bossFell", alone, WATCHER, used, turn) :: string
		seen[text] = (seen[text] or 0) + 1
		assert(select(2, string.gsub(text, "traveller", "")) <= 1, `named twice: {text}`)
	end
	has(line("bossFell", alone, WATCHER), "A traveller struck last.")
	assert(next(seen, (next(seen))), "the lines take turns")
	for text, times in seen do
		assert(times <= 6, `the longest unread line comes first: {text}`)
	end

	-- "the" and the word before a place follow the sentence.
	has(line("bossSighted", FULL, WATCHER), "Aster has found the Ashen Warden at Aevrathos Spawn.")
	has(line("rally", FULL, WATCHER), "The Ashen Warden stands")
	has(line("chapterDone", FULL, WATCHER), "called The Beginning.")
	local open = table.clone(FULL)
	open.place, open.x, open.z = "Wilds", 700, 1900
	has(line("bossSighted", open, WATCHER), " near ")
	local names: { [string]: boolean } = { ["Shard of Oryndal"] = true, ["Ashen Warden"] = true }
	for _, zone in WorldLayout.ZONES do
		names[zone.name] = true
	end
	for _, stone in WorldLayout.WAYSTONES do
		names[stone.label] = true
	end
	for name in Words.THE do
		assert(names[name], `{name} is the name of a boss or a place`)
	end

	-- A footnote that does not fit is left out, the line stays.
	local before = Words.LINES
	Words.LINES = { quiet = { other = { neutral = { { text = string.rep("a", 130), foot = string.rep("b", 20) } } } } }
	assert(Words.compose("quiet", false, "chaos", {}, {}, 0, 0) == string.rep("a", 130), "the footnote is dropped")
	Words.LINES = before
	has(line("rallyFailed", FULL, WATCHER), "\n* It may come back there.")
end
