--!strict
-- The Week 1 chapters (docs/MVP-SPEC.md, "Chronicle: chapters, Memory Shards and ink-stains"). Each chapter is done when
-- the player's Memory Book holds enough entries of one kind; they are worked out from the saved entries, never saved.
local Bosses = require(script.Parent.Bosses)

export type Chapter = { title: string, goal: string, prefix: string, need: number, only: { string }? }

local Chapters = {}

-- The entry that counts for chapter 6, the unwritten edge before the prophecy. The id is in players' saves, so it stays
-- whatever happens to the east: the sealed border gives it (Frontier), and so does the spot at EDGE.
Chapters.SEALS = { "seal:cyber" }

-- Where the story stops, and where the G trail of chapter 6 leads. Server StoryTriggers makes this spot (x, z and
-- ground height) unless the map has its own part tagged StoryTriggerZone with Entry = SEALS[1]: whoever places that
-- part moves `at` too, or the trail leads to the old spot. `note` is the name the Memory Book writes.
Chapters.EDGE = { at = Vector3.new(1380, 79, -600), size = Vector3.new(60, 400, 60), note = "The Last Chapter" }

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
		goal = "Go east past the Crystal Mine Gate, to where the story stops",
		prefix = "seal:",
		need = 1,
		only = Chapters.SEALS,
	},
} :: { Chapter }

-- The prophecy page after chapter 6.
Chapters.PROPHECY = "The pages after this one are empty. East of the Crystal Mine Gate somebody left a pen standing in "
	.. "the sand, and it has not dried."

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
