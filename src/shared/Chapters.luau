--!strict
-- The Week 1 chapters (docs/MVP-SPEC.md, "Chronicle: chapters, Memory Shards and ink-stains"). Each chapter is done when
-- the player's Memory Book holds enough entries of one kind; they are worked out from the saved entries, never saved.
local Bosses = require(script.Parent.Bosses)

export type Chapter = { title: string, goal: string, prefix: string, need: number, only: { string }? }

local Chapters = {}

-- The seals that count for chapter 6 (Frontier region ids): in Week 1 every mythic realm is open and only the
-- cyber east is sealed, so the last chapter walks the player to the unwritten edge before the prophecy.
Chapters.SEALS = { "seal:cyber" }

-- The wardens that count for chapter 5: the sea's Blotwyrm is a mini-boss too, but no warden.
Chapters.WARDENS = {} :: { string }
for id in Bosses.MINI do
	table.insert(Chapters.WARDENS, "mini:" .. id)
end

Chapters.LIST = {
	-- the first four story steps: the gathering ones came later, and must not reopen a chapter a reader has finished
	{ title = "The Beginning", goal = "Finish the tale of the Sanctuary", prefix = "story:", need = 4 },
	{ title = "Waking Stones", goal = "Wake 4 waystones", prefix = "way:", need = 4 },
	{ title = "Living Meadow", goal = "Discover 6 places", prefix = "zone:", need = 6 },
	{ title = "Shard of Oryndal", goal = "Fell the Dawn Giant", prefix = "boss:", need = 1 },
	{ title = "Wardens", goal = "Fell the 3 wardens", prefix = "mini:", need = 3, only = Chapters.WARDENS },
	{
		title = "The Unwritten Edge",
		goal = "Find where the story stops, in the east",
		prefix = "seal:",
		need = 1,
		only = Chapters.SEALS,
	},
} :: { Chapter }

-- The prophecy page after chapter 6: Week 2 opens the Cyber Zone in the east.
Chapters.PROPHECY = "In the east the ink runs cold and bright. A city of wire is learning to dream, and its chapter "
	.. "opens with the next page."

-- How many entries count toward each chapter, capped at its need.
function Chapters.tally(entries: { { id: string } }): { number }
	local counts = table.create(#Chapters.LIST, 0)
	for i, chapter in Chapters.LIST do
		local n = 0
		for _, entry in entries do
			if string.sub(entry.id, 1, #chapter.prefix) == chapter.prefix then
				if not chapter.only or table.find(chapter.only, entry.id) then
					n += 1
				end
			end
		end
		counts[i] = math.min(n, chapter.need)
	end
	return counts
end

-- The first chapter not yet done (#LIST + 1 when all are done).
function Chapters.current(counts: { number }): number
	for i, chapter in Chapters.LIST do
		if counts[i] < chapter.need then
			return i
		end
	end
	return #Chapters.LIST + 1
end

return Chapters
