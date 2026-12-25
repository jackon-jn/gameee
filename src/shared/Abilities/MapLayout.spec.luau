--!strict
-- Headless spec for MapLayout (`lune run test`).
local MapLayout = require(script.Parent.MapLayout)

return function()
	local function is(list: { string }, want: string)
		local got = table.concat(list, " ")
		assert(got == want, `got {got}, want {want}`)
	end
	local keys = { "a", "b", "c", "d" }
	is(MapLayout.assign(keys, 1, "x"), "x b c d")
	is(MapLayout.assign(keys, 1, "c"), "c b a d")
	is(MapLayout.assign(keys, 2, "b"), "a b c d")
	is(keys, "a b c d")
	local pool = {
		{ name = "m1", style = "Mage" },
		{ name = "t1", style = "Tank" },
		{ name = "m2", style = "Mage" },
		{ name = "t2", style = "Tank" },
		{ name = "s1", style = "Support" },
	}
	is(MapLayout.styleSet(pool, "Tank", 4), "t1 t2 m1 m2")
	is(MapLayout.styleSet(pool, "Mage", 2), "m1 m2")
end
