--!strict
-- Headless spec for the Memory Book rules (`lune run test`).
local MemoryBook = require(script.Parent.MemoryBook)

return function()
	local entries: { MemoryBook.Entry } = {}
	assert(MemoryBook.add(entries, "zone:Hub", 1, "Spawn"), "first entry is added")
	assert(MemoryBook.add(entries, "zone:Hub", 2, "Spawn") == nil, "a repeat id is ignored")
	assert(MemoryBook.add(entries, "bogus:Hub", 2, "x") == nil, "unknown kind refused")
	assert(MemoryBook.add(entries, 5, 2, "x") == nil, "non-string id refused")
	assert(MemoryBook.add(entries, string.rep("a", 50) .. ":x", 2, "x") == nil, "overlong id refused")
	local long = MemoryBook.add(entries, "way:A", 3, string.rep("n", 200))
	assert(long and #long.note == MemoryBook.NOTE_MAX, "note is cut to the limit")

	for i = 1, MemoryBook.CAP + 20 do
		MemoryBook.add(entries, "zone:Z" .. i, i, "z")
	end
	assert(#entries == MemoryBook.CAP, "the list stays at the cap")
	assert(entries[1].id == "zone:Hub", "the first entry is never dropped")
	assert(entries[2].id ~= "way:A", "the oldest later entries drop first")

	local chapter, line = MemoryBook.page({ id = "boss:StoneGolem", at = 1, note = "Stone Golem" })
	assert(chapter == "Great Deeds" and line == "A great foe fell: Stone Golem.", "boss page reads right")
	assert(MemoryBook.page({ id = "zz", at = 1, note = "plain" }) == "Notes", "unknown kind is a note")
	assert(
		#MemoryBook.inChapter(
				{ { id = "zone:A", at = 1, note = "A" }, { id = "way:B", at = 2, note = "B" } },
				"Places"
			) == 1,
		"chapter filter"
	)
	for _, kindInfo in MemoryBook.KINDS do
		assert(table.find(MemoryBook.CHAPTERS, kindInfo.chapter), "every kind's chapter is listed")
	end
end
