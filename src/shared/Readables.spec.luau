--!strict
-- Headless spec for Readables (`lune run test`).
local Readables = require(script.Parent.Readables)
local MemoryBook = require(script.Parent.MemoryBook)

return function()
	for id, page in Readables.PAGES do
		assert(#page.action >= 1 and #page.action <= 24, `{id} action is 1 to 24 characters`)
		assert(#page.title > 0, `{id} has a title`)
		assert(#page.lines >= 1 and #page.lines <= 8, `{id} has 1 to 8 lines`)
		for _, line in page.lines do
			assert(#line > 0, `{id} has no empty line`)
		end
		assert(page.grant == nil or Readables.GRANTS[page.grant], `{id} grant is a known grant`)
		assert(page.lore == nil or type(page.lore) == "boolean", `{id} lore is a boolean`)
		assert(not page.lore or #("lore:" .. id) <= MemoryBook.ID_MAX, `{id} lore id fits MemoryBook.ID_MAX`)
	end
	local map = table.concat(Readables.PAGES.WorldMap.lines, " ")
	for _, region in require(script.Parent.Frontier).REGIONS do
		assert(string.find(map, region.name, 1, true), `the World Map names {region.name}`)
	end
	assert(Readables.PAGES.WindShrine.grant == "ShrineWindSlash", "the Wind Shrine grants ShrineWindSlash")
	-- the bulletin's hint stays true: a night-only boss really does lurk in the south (+Z)
	local hint = table.concat(Readables.PAGES.Bulletin.lines, " ")
	assert(string.find(hint, "southern marsh only after dark", 1, true), "the bulletin names the night hunter's ground")
	assert(require(script.Parent.Bosses).MINI.Mirefang.nightOnly, "Mirefang hunts only at night")
	for _, lair in require(script.Parent.WorldLayout).MINIBOSSES do
		assert(lair.id ~= "Mirefang" or lair.home.Y > 0, "Mirefang's lair is in the south")
	end
end
