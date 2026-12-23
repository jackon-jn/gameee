--!strict
-- Pure rules for the Memory Book: the saved entry list {id, at, note}, its cap, and how an id reads on a page.
-- Ids look like "kind:detail" (zone:Hub, way:Castle, boss:StoneGolem). The first entry ever is never dropped.
export type Entry = { id: string, at: number, note: string }

local MemoryBook = {}

-- shortcut: past CAP the oldest entry drops and its id could be granted again (shards); about 96 ids exist today,
-- so keep a separate granted-id set before the id count nears 200.
MemoryBook.CAP = 200
MemoryBook.NOTE_MAX = 60
MemoryBook.ID_MAX = 40
MemoryBook.CREDIT_RANGE = 120 -- studs: players this close to a boss when it falls all get the entry
MemoryBook.ERROR_RANGE = 14 -- studs from an UnwrittenError that counts as finding it

-- One chapter per kind: page title, and the sentence on the page ({note} is replaced by the entry's note).
MemoryBook.KINDS = {
	zone = { chapter = "Places", line = "You first set foot in {note}." },
	way = { chapter = "Waystones", line = "A waystone woke at your touch: {note}." },
	blood = { chapter = "Blood", line = "Your line was named: {note}." },
	story = { chapter = "The Story", line = "A page of the tale was finished: {note}." },
	island = { chapter = "Your Island", line = "{note}" },
	shop = { chapter = "Your Island", line = "{note}" },
	fish = { chapter = "Great Deeds", line = "{note}" },
	boss = { chapter = "Great Deeds", line = "A great foe fell: {note}." },
	mini = { chapter = "Great Deeds", line = "A warden fell: {note}." },
	error = { chapter = "The Unwritten", line = "You found a place the story forgot: {note}." },
	seal = { chapter = "The Borders", line = "You reached the seal of {note}." },
	delve = { chapter = "Great Deeds", line = "You opened the hidden hoard of {note}." },
	lore = { chapter = "Lore", line = "You read {note}." },
} :: { [string]: { chapter: string, line: string } }

MemoryBook.CHAPTERS = {
	"Places",
	"Waystones",
	"Blood",
	"The Story",
	"Your Island",
	"Great Deeds",
	"The Unwritten",
	"The Borders",
	"Lore",
}

function MemoryBook.kindOf(id: string): string?
	local kind = string.match(id, "^(%a+):")
	return if kind and MemoryBook.KINDS[kind] then kind else nil
end

function MemoryBook.validId(id: any): boolean
	return type(id) == "string" and #id <= MemoryBook.ID_MAX and MemoryBook.kindOf(id) ~= nil
end

function MemoryBook.has(entries: { Entry }, id: string): boolean
	for _, entry in entries do
		if entry.id == id then
			return true
		end
	end
	return false
end

-- Appends one entry unless the id is already there; past the cap the oldest entry after the first one drops.
-- Returns the new entry, or nil when it was a repeat or invalid.
function MemoryBook.add(entries: { Entry }, id: any, at: number, note: any): Entry?
	if not MemoryBook.validId(id) or MemoryBook.has(entries, id :: string) then
		return nil
	end
	local text = if type(note) == "string" then string.sub(note, 1, MemoryBook.NOTE_MAX) else ""
	local entry: Entry = { id = id :: string, at = at, note = text }
	table.insert(entries, entry)
	while #entries > MemoryBook.CAP do
		table.remove(entries, 2)
	end
	return entry
end

-- The chapter name and the page line for one entry; unknown kinds read as a plain note.
function MemoryBook.page(entry: Entry): (string, string)
	local kind = MemoryBook.kindOf(entry.id)
	local info = if kind then MemoryBook.KINDS[kind] else nil
	if not info then
		return "Notes", entry.note
	end
	local line = string.gsub(info.line, "{note}", function()
		return entry.note
	end)
	return info.chapter, line
end

-- The entries of one chapter, oldest first.
function MemoryBook.inChapter(entries: { Entry }, chapter: string): { Entry }
	local out: { Entry } = {}
	for _, entry in entries do
		if (MemoryBook.page(entry)) == chapter then
			table.insert(out, entry)
		end
	end
	return out
end

return MemoryBook
