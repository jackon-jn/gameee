--!strict
-- Headless spec for the Chronicler's lines (`lune run test`).
local Chronicle = require(script.Parent.Chronicle)

return function()
	local text, style = Chronicle.text("zone", "Millbrook")
	assert(text == "A new place drew breath on the page: Millbrook." and style == "prose", "zone line fills its arg")
	assert(Chronicle.text("nope") == nil, "unknown id gives nil")
	local long = Chronicle.text("zone", string.rep("x", 100)) :: string
	assert(#long < 100, "the argument is cut to ARG_MAX")
	assert(select(2, Chronicle.text("golemFell")) == "fable", "a boss defeat is a Fable banner")
	for id, line in Chronicle.LINES do
		assert(#line.text > 0 and (line.style == "prose" or line.style == "fable"), id .. " has text and a style")
	end
end
