--!strict
-- Headless spec for MapPinData (`lune run test`).
local MapPinData = require(script.Parent.MapPinData)

return function()
	local list = MapPinData.decode(MapPinData.encode({
		{ x = -12, z = 340, c = 2, i = 4, n = "Ore, deep vein" },
		{ x = 5, z = -6, c = 1 },
	}))
	assert(#list == 2, "both pins come back")
	assert(list[1].x == -12 and list[1].z == 340 and list[1].c == 2 and list[1].i == 4, "numbers survive")
	assert(list[1].n == "Ore, deep vein", "a note may hold commas")
	assert(list[2].i == 1 and list[2].n == "", "an old saved pin is a cross without a note")

	local old = MapPinData.decode("1,2,3;-4,5,6")
	assert(#old == 2 and old[2].x == -4 and old[2].c == 6 and old[2].i == 1, "the old text form still reads")
	assert(#MapPinData.decode("") == 0 and #MapPinData.decode(nil) == 0, "nothing is no pins")

	assert(MapPinData.cleanNote("  a;b\nc ") == "a b c", "separators and line breaks become spaces")
	local long = MapPinData.cleanNote(string.rep("광", 40))
	assert(utf8.len(long) == MapPinData.MAX_NOTE, "a long note is cut by character, not by byte")
	assert(MapPinData.cleanNote("\255\254") == "", "broken text is dropped")
end
