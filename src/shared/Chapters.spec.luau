--!strict
-- Headless spec for the Week 1 chapters (`lune run test`).
local Chapters = require(script.Parent.Chapters)

return function()
	assert(#Chapters.LIST == 6, "six chapters")
	local none = Chapters.tally({})
	assert(Chapters.current(none) == 1, "a new player starts at chapter 1")
	local entries = {}
	for _, id in { "story:Bloodline", "story:WindSlash", "story:Dummies", "story:Mount" } do
		table.insert(entries, { id = id })
	end
	assert(Chapters.current(Chapters.tally(entries)) == 2, "the four story steps finish chapter 1")
	for _, id in { "seal:solarian", "seal:astral", "seal:cyber", "seal:harbour" } do
		table.insert(entries, { id = id })
	end
	assert(Chapters.tally(entries)[6] == 1, "only the cyber seal counts")
	for _, id in { "way:A", "way:B", "way:C", "way:D", "way:E" } do
		table.insert(entries, { id = id })
	end
	assert(Chapters.tally(entries)[2] == 4, "a count is capped at the chapter's need")
	assert(Chapters.current(Chapters.tally(entries)) == 3, "chapter 3 is next")
	table.insert(entries, { id = "mini:The Blotwyrm" })
	assert(Chapters.tally(entries)[5] == 0, "a sea boss is no warden")
	assert(#Chapters.WARDENS == Chapters.LIST[5].need, "one warden for each mini-boss the chapter asks for")
	local all = {}
	for _, chapter in Chapters.LIST do
		local ids = chapter.only or {}
		for n = 1, chapter.need do
			table.insert(all, { id = ids[n] or (chapter.prefix .. n) })
		end
	end
	assert(Chapters.current(Chapters.tally(all)) == 7, "all six done points past the list (the prophecy)")
end
