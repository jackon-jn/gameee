--!strict
-- Headless spec for Readables (`lune run test`).
local Readables = require(script.Parent.Readables)

return function()
	for id, page in Readables.PAGES do
		assert(#page.action >= 1 and #page.action <= 24, `{id} action is 1 to 24 characters`)
		assert(#page.title > 0, `{id} has a title`)
		assert(#page.lines >= 1 and #page.lines <= 8, `{id} has 1 to 8 lines`)
		for _, line in page.lines do
			assert(#line > 0, `{id} has no empty line`)
		end
		assert(page.grant == nil or Readables.GRANTS[page.grant], `{id} grant is a known grant`)
	end
	local map = table.concat(Readables.PAGES.WorldMap.lines, " ")
	for _, region in require(script.Parent.Frontier).REGIONS do
		assert(string.find(map, region.name, 1, true), `the World Map names {region.name}`)
	end
	assert(Readables.PAGES.WindShrine.grant == "ShrineWindSlash", "the Wind Shrine grants ShrineWindSlash")
end
