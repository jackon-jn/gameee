--!strict
-- CardsAside: clearing one reason leaves the attribute while another holds.
local CardsAside = require(script.Parent.CardsAside)

return function()
	local value: true? = nil
	local holder = {
		SetAttribute = function(_: any, _: string, v: true?)
			value = v
		end,
	}
	CardsAside.set(holder, "reel", true)
	CardsAside.set(holder, "chapter", true)
	CardsAside.set(holder, "reel", false)
	assert(value == true, "one reason left")
	CardsAside.set(holder, "chapter", false)
	assert(value == nil, "none left")
	CardsAside.set(holder, "reel", false)
	assert(value == nil, "clearing an absent reason changes nothing")
end
