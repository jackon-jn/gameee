--!strict
-- Headless spec (`lune run test`): every weapon can call every ability, its differences stay small, and the dive goes where it says.
local Casting = require(script.Parent.Casting)

return function()
	local REST = { 0, 5, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0 }
	local function check(name: string, clip: Casting.Clip)
		local keys = clip.keys
		for i, row in keys do
			assert(#row == 15, `{name}: row {i} has {#row} numbers`)
			assert(i == 1 or row[1] > keys[i - 1][1], `{name}: row {i} is out of order`)
		end
		for channel, rest in REST do
			assert(keys[1][channel + 1] == rest, `{name}: starts away from rest`)
			local ended = keys[#keys][channel + 1]
			assert(ended == rest or (math.abs(ended) == 360 and channel >= 12), `{name}: ends away from rest`)
		end
		assert(clip.hit > 0 and clip.hit <= 0.4, `{name}: hits at {clip.hit}`)
		assert((clip.hold or 0) < keys[#keys][1], `{name}: waits past its end`)
	end
	for _, weapon in { "Fists", "Sword", "Greatsword", "Spear", "Staff", "Book" } do
		local style = Casting.STYLES[weapon]
		assert(style, `{weapon} has no way to cast`)
		for _, phase in { "draw", "throw", "lob", "raise" } do
			local clip = Casting.clip(weapon, phase) :: Casting.Clip
			check(`{weapon} {phase}`, clip)
			assert((clip.hold ~= nil) == (phase == "draw" or phase == "raise"), `{weapon} {phase}: hold`)
		end
		for _, number in { style.speed, style.size, style.range, style.walk } do
			assert(math.abs(number - 1) <= Casting.LIMIT + 1e-6, `{weapon} is too different: {number}`)
		end
	end
	for name, clip in Casting.DIVE do
		check(name, clip)
	end
	assert(Casting.style("pike") == Casting.STYLES.Spear, "a recipe-tree weapon casts like its kind")
	assert(Casting.style("tengu") == Casting.STYLES.Sword, "a katana casts like a sword")
	assert(Casting.style("Gauntlets of nobody") == Casting.STYLES.Fists, "an unknown weapon casts like bare hands")

	-- up by HEIGHT, down again within the time a dive has, never steered faster than allowed
	local y, top, x, age = 0, 0, 0, 0
	while age < Casting.DIVE_TIME and (y >= 0 or age < 1) do
		local v = Casting.diveSpeed(age, Casting.HEIGHT, false, Vector3.new(5, 0, 0))
		assert(math.abs(v.X) <= 46.01, "steers too fast")
		x += v.X / 240
		y += v.Y / 240
		top = math.max(top, y)
		age += 1 / 240
	end
	assert(math.abs(top - Casting.HEIGHT) < 1, `rose {top}`)
	assert(y < 0 and age > 1.8 and age < 3.5, `took {age} s`)
	assert(x > 55, `steered only {x} studs`)
end
