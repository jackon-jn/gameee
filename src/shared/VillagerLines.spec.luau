--!strict
-- Checks the villagers' lines: enough per people, short, none said twice, and what the picker puts first.
local VillagerLines = require(script.Parent.VillagerLines)

return function()
	local seen: { [string]: boolean } = {}
	for race, lines in VillagerLines.LINES do
		assert(#lines >= 40, race .. " has too few lines")
		for _, line in lines do
			local text = line[2]
			assert(#text:gsub("{name}", "Perrin") <= 90, "too long: " .. text)
			assert(not seen[text], "said twice: " .. text)
			seen[text] = true
		end
		-- fifty greetings in a row at one time of day never repeat while anything fresh is left
		local said, heard = {}, {}
		for i = 1, 50 do
			local text = VillagerLines.pick(race, { morning = true, rain = true }, said, i, (i * 0.37) % 1)
			if text then
				assert(not heard[text], "repeated: " .. text)
				heard[text] = true
			end
		end
		local deed = VillagerLines.pick(race, { led = true }, {}, 0, 0)
		assert(deed and deed:find("{name}"), "a deed comes first")
		local welcome = VillagerLines.pick(race, { hero = true, morning = true }, {}, 0, 0)
		local isWelcome = false
		for _, line in lines do
			isWelcome = isWelcome or (line[1] == "hero" and line[2] == welcome)
		end
		assert(isWelcome, "a hero is welcomed first")
		assert(VillagerLines.pick(race, { shady = true }, {}, 0, 0.99), "bad names get an answer")
	end
end
