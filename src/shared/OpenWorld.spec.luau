--!strict
-- Headless spec for the open-world pass tunables and rules (`lune run test`).
local OpenWorld = require(script.Parent.OpenWorld)
local Chronicle = require(script.Parent.Chronicle)
local WorldLayout = require(script.Parent.WorldLayout)

return function()
	local r = OpenWorld.RETURN
	assert(r.deepY < -100, "caves and pocket halls are well below the surface")
	assert(r.farFromStone > 300, "the button does not crowd the HUD near a stone")
	for _, used in { "Z", "B", "T", "M", "G", "R", "X", "F" } do
		assert(r.key ~= used, `Return key {r.key} is already taken`)
	end
	assert(OpenWorld.showReturn(-900, 0), "a pocket hall shows the button")
	assert(OpenWorld.showReturn(40, r.farFromStone + 1), "far from every stone shows the button")
	assert(not OpenWorld.showReturn(40, 20), "beside a stone on the surface it hides")

	local g = OpenWorld.GUIDE
	assert(g.range > 0 and g.motes >= 1 and g.motes <= 12 and g.length > g.range and g.period > 0, "guide sane")

	local d = OpenWorld.DELVE
	assert(d.gold > 0 and d.gold <= 500 and d.useRange > 0 and d.useRange <= 20 and d.cooldown > 0, "delve sane")
	for id, hall in OpenWorld.DELVES do
		assert(#id <= 30 and #hall.title > 0 and #hall.title <= 40, `{id}: id and title fit a Memory Book entry`)
		assert(math.abs(hall.x) < 4096 and math.abs(hall.z) < 4096, `{id} is inside the world`)
	end

	for _, line in { OpenWorld.NOTICES.night, OpenWorld.NOTICES.dawn } do
		assert(Chronicle.LINES[line] ~= nil, `notice line {line} exists`)
	end
	assert(OpenWorld.NOTICES.stirRange > 0, "stir range positive")
	assert(OpenWorld.CYBER_TEASE.x > 1500 and #OpenWorld.CYBER_TEASE.note > 0, "the tease sits east")

	local stones = {}
	for _, s in WorldLayout.WAYSTONES do
		if s.layer == "Overworld" then
			table.insert(stones, { id = s.id, x = s.at.X, z = s.at.Y })
		end
	end
	local all = function(_: string)
		return true
	end
	assert(OpenWorld.nearest(stones, 0, 0, all) == "Hub", "nearest to the spawn is the Hub")
	local id = OpenWorld.nearest(stones, 0, 0, function(s)
		return s ~= "Hub"
	end)
	assert(id == "Meadowgate", "after the Hub the guide points at Meadowgate")
	assert(OpenWorld.nearest(stones, 0, 0, function()
		return false
	end) == nil, "no stone passes: nil")
end
