--!strict
-- Headless spec for the words of the server's book (`lune run test`): every note becomes a line that fits, for its doer
-- and for everybody else.
local Chronicle = require(script.Parent.Chronicle)
local Words = require(script.Parent.ChronicleWords)
local WorldLayout = require(script.Parent.WorldLayout)

local DOER, HELPER, WATCHER, GONE = 1, 2, 3, 9
local NAMES = { [DOER] = "Aster", [HELPER] = "Bram", [WATCHER] = "Cleo" }

local TONES: { Chronicle.Tone } = { "neutral", "order", "chaos" }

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
	hint = "It went on due east, where the road turns south.",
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
	now: number?,
	tone: Chronicle.Tone?
): string?
	local values = Words.values(data, reader, nameOf)
	return Words.compose(kind, Chronicle.isAbout(data, reader), tone or "neutral", values, used or {}, now or 0, 0)
end

local function has(text: string?, part: string)
	assert(text and string.find(text, part, 1, true), `"{text}" should hold "{part}"`)
end

-- A list of lines that holds one entry, in every tone.
local function only(kind: string, entry: Words.Entry): typeof(Words.LINES)
	return { [kind] = { other = { neutral = { entry }, order = { entry }, chaos = { entry } } } }
end

return function()
	for kind in Chronicle.KINDS do
		assert(Words.LINES[kind], `{kind} has lines`)
		local data = plain(kind)
		assert(Chronicle.problem(kind, data) == nil, `{kind}: {Chronicle.problem(kind, data)}`)
		local onlyDoer = Chronicle.KINDS[kind].range == 0
		for _, tone: Chronicle.Tone in TONES do
			local watched, done = line(kind, data, WATCHER, nil, nil, tone), line(kind, data, DOER, nil, nil, tone)
			assert(onlyDoer or watched, `{kind}/{tone}: a watcher gets a line from the least a note can carry`)
			-- MemoryBook tells the reader of a chapter itself.
			assert(not data.who or kind == "chapterDone" or done, `{kind}/{tone}: the doer gets a line`)
		end
	end
	for kind in Words.LINES do
		assert(Chronicle.KINDS[kind], `{kind} is a kind`)
	end

	-- Every text can be filled, fits with long names (20 letters is Roblox's limit) and leaves no brace behind. No text is
	-- there twice (a reader's memory goes by the text), and its footnote fits when the names are of ordinary length.
	local function filledWith(name: string, place: string): { [string]: string? }
		local values = Words.values(FULL, 0, function()
			return name
		end)
		values.tracks, values.cart = "yes", "yes"
		values.share, values.struckLast, values.didMost, values.helped = "100%", "yes", "yes", "yes"
		values.boss, values.fish, values.title = "The Shard of Oryndal", "Fallen Star Koi", "Shard of Oryndal"
		values.place, values.at = place, `near {place}`
		return values
	end
	local values = filledWith(string.rep("W", 20), "The Solarian Dominion")
	local ordinary = filledWith("Marigold", "Frontier Watch")
	local total, feet, texts = 0, 0, {} :: { [string]: boolean }
	for kind, roles in Words.LINES do
		for role, tones in roles :: { [string]: { [string]: { Words.Entry } } } do
			for _, tone: Chronicle.Tone in TONES do
				assert(tones[tone], `{kind}/{role} has lines in the tone {tone}`)
			end
			for tone, entries in tones do
				for _, entry in entries do
					local written = entry.text .. (entry.foot or "")
					assert(
						not string.find(written, "[\128-\255]"),
						`{kind}/{tone} has a sign outside plain text: {written}`
					)
					assert(not texts[entry.text], `{kind}/{tone} is there twice: {entry.text}`)
					texts[entry.text] = true
					total += 1
					feet += if entry.foot then 1 else 0
					local before = Words.LINES
					Words.LINES = only(kind, entry)
					local text = Words.compose(kind, false, "neutral", values, {}, 0, 0)
					local usual = Words.compose(kind, false, "neutral", ordinary, {}, 0, 0) or ""
					Words.LINES = before
					assert(
						not entry.foot or string.find(usual, "\n* ", 1, true),
						`{kind}/{tone} loses its footnote: {usual}`
					)
					assert(text, `{kind}/{tone} is too long or has an unknown brace: {entry.text}`)
					assert(not string.find(text, "[{}]"), `{kind}/{tone} keeps a brace: {text}`)
					assert(utf8.len(text) <= Chronicle.TOLD_MAX, `{kind}/{tone} is too long: {text}`)
				end
			end
		end
	end
	assert(total >= 120, `at least 120 lines, there are {total}`)
	assert(feet / total > 0.15 and feet / total < 0.25, `a footnote on about one line in five: {feet} of {total}`)

	-- Half an hour on a server where nothing happens: no reader gets a line twice, with or without a place to name.
	for _, tone: Chronicle.Tone in TONES do
		for _, quiet in { {}, { place = "villageMillbrook" } } :: { Chronicle.Data } do
			local had, memory = {} :: { [string]: boolean }, {}
			for now = 0, 30 * 60, Chronicle.QUIET_AFTER do
				local text = line("quiet", quiet, WATCHER, memory, now, tone) :: string
				assert(not had[text], `{tone}: twice in half an hour: {text}`)
				had[text] = true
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

	-- A share of 0 is somebody who only helped: a line for them, in every tone, that never speaks of their wounds.
	fell["credit:" .. WATCHER] = 0
	local thanksIn: { [Chronicle.Tone]: string } =
		{ neutral = "You helped", order = "You looked out", chaos = "the useful part" }
	for _, tone: Chronicle.Tone in TONES do
		local thanks = thanksIn[tone]
		local memory, thanked = {}, false
		for turn = 1, 12 do
			local text = line("bossFell", fell, WATCHER, memory, turn, tone) :: string
			assert(not string.find(text, "%", 1, true), `{tone}: a helper has no share: {text}`)
			assert(
				not string.find(line("bossFell", FULL, DOER, memory, turn, tone) :: string, thanks),
				"not for a fighter"
			)
			thanked = thanked or string.find(text, thanks) ~= nil
		end
		assert(thanked, `{tone}: the helper reads that they helped`)
	end

	-- The hunter who called the event reads that they did; the others read who it was, or nothing about it when nobody did.
	has(line("rally", FULL, DOER), "because of you")
	local calledIn, nobodyIn = {}, {}
	local callerNamed = false
	for turn = 1, 12 do
		callerNamed = callerNamed or string.find(line("rally", FULL, WATCHER, calledIn, turn) :: string, "Aster") ~= nil
		local text = line("rally", plain("rally"), WATCHER, nobodyIn, turn) :: string
		assert(not string.find(text, Words.NOBODY), `nobody called it: {text}`)
	end
	assert(callerNamed, "the others read who called")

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
	has(line("rally", FULL, WATCHER), "lit at Aevrathos Spawn. The Ashen Warden is on its way")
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
	Words.LINES = only("quiet", { text = string.rep("a", 130), foot = string.rep("b", 20) })
	assert(Words.compose("quiet", false, "chaos", {}, {}, 0, 0) == string.rep("a", 130), "the footnote is dropped")
	Words.LINES = before
	has(line("rallyFailed", FULL, WATCHER), "\n* It may come back there.")
end
