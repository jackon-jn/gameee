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
	for _, id in Readables.SITE_PAGES do
		assert(Readables.PAGES[id], `the special places use the page {id}`)
	end
	assert(#Readables.SITE_PAGES == 13, "thirteen pages stand in the special places")
	-- the map kiosk names a region once a zone of it is found, never before
	local REGIONS = require(script.Parent.Frontier).REGIONS
	local function names(found: { [string]: boolean }): { [string]: boolean }
		local lines = Readables.worldMapLines(found)
		assert(#lines >= 1 and #lines <= 8, "the World Map fits its page")
		local map, set = table.concat(lines, " "), {}
		for _, region in REGIONS do
			set[region.id] = string.find(map, region.name, 1, true) ~= nil
		end
		return set
	end
	local none, all, everything = names({}), {} :: { [string]: boolean }, {} :: { [string]: boolean }
	for _, zone in require(script.Parent.WorldLayout).ZONES do
		everything[zone.id] = true
		for id, shown in names({ [zone.id] = true }) do
			all[id] = all[id] or shown
		end
	end
	local whole = names(everything)
	for _, region in REGIONS do
		assert(none[region.id] == (region.id == "cyber"), `{region.name} is hidden until it is found`)
		assert(all[region.id] and whole[region.id], `a zone of {region.name} shows its name`)
	end
	assert(string.find(table.concat(Readables.worldMapLines({}), " "), "blank", 1, true), "says the rest is blank")
	assert(not string.find(table.concat(Readables.worldMapLines(everything), " "), "blank", 1, true), "nothing left")
	assert(Readables.PAGES.WindShrine.grant == "ShrineWindSlash", "the Wind Shrine grants ShrineWindSlash")
	-- the bulletin's hint stays true: a night-only boss really does lurk in the south (+Z)
	local hint = table.concat(Readables.PAGES.Bulletin.lines, " ")
	assert(string.find(hint, "southern marsh only after dark", 1, true), "the bulletin names the night hunter's ground")
	assert(require(script.Parent.Bosses).MINI.Mirefang.nightOnly, "Mirefang hunts only at night")
	for _, lair in require(script.Parent.WorldLayout).MINIBOSSES do
		assert(lair.id ~= "Mirefang" or lair.home.Y > 0, "Mirefang's lair is in the south")
	end
end
