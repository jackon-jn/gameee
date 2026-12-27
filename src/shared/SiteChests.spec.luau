--!strict
-- Headless spec for the special places' chests (`lune run test`): fair gold in whole coins, and the six ids, which no
-- other chest uses: every chest is saved under its id in one list, so a renamed one would pay a second time.
local PlateauLayout = require(script.Parent.PlateauLayout)
local Realms = require(script.Parent.Realms)
local SeaLayout = require(script.Parent.SeaLayout)
local SiteChests = require(script.Parent.SiteChests)
local WorldEventConfig = require(script.Parent.WorldEventConfig)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local ids: { [string]: boolean } = {}
	for _, list in { SeaLayout.CHESTS, Realms.CHESTS, PlateauLayout.CHESTS } :: { { any } } do
		for _, chest in list do
			ids[chest.id] = true
		end
	end
	for _, site in WorldLayout.WILD_SITES do
		ids[WorldEventConfig.chestId(site.id)] = true
	end
	local saved = { "ShrineChest", "CartChest", "TempleChest", "LandingChest", "AshChest", "TombChest" }
	assert(#SiteChests == #saved, "six chests")
	for _, chest in SiteChests do
		assert(table.find(saved, chest.id), `chest id {chest.id} is one of the saved six`)
		assert(not ids[chest.id], `chest id {chest.id} is unique`)
		ids[chest.id] = true
		assert(
			chest.gold >= 60 and chest.gold <= 150 and chest.gold % 1 == 0,
			`{chest.id} pays {chest.gold} gold, like the other chests on land`
		)
	end
end
