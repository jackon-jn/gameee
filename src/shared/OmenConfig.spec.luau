--!strict
-- Headless spec for OmenConfig (`lune run test`).
local Bosses = require(script.Parent.Bosses)
local OmenConfig = require(script.Parent.OmenConfig)

return function()
	local O = OmenConfig
	local seen: { [string]: boolean } = {}
	for _, omen in O.OMENS do
		assert(not seen[omen.id], `duplicate omen {omen.id}`)
		seen[omen.id] = true
		assert(O.byId(omen.id) == omen, "byId finds it")
		if omen.boss then
			assert(Bosses.MINI[omen.boss], `omen boss {omen.boss} is a Bosses.MINI key`)
		end
	end
	assert(O.byId("nope") == nil, "unknown id")
	-- the omen holds for a whole UTC day and changes at midnight
	local day = 20000 * O.DAY
	assert(O.today(day) == O.today(day + O.DAY - 1), "same all day")
	assert(O.today(day) ~= O.today(day + O.DAY), "next day differs")
	assert(O.untilNext(day) == O.DAY and O.untilNext(day + 100) == O.DAY - 100, "seconds to midnight")
	assert(O.GOLD_SCALE >= 1 and O.ITEM_SCALE >= 1, "an omen never pays less")
	assert(O.STAR_GAP_SCALE > 0 and O.STAR_GAP_SCALE <= 1, "stars come no slower")
end
