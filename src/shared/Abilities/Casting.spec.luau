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
		for _, number in { style.speed, style.size, style.range } do
			assert(math.abs(number - 1) <= Casting.LIMIT + 1e-6, `{weapon} is too different: {number}`)
		end
	end
	for name, clip in Casting.DIVE do
		check(name, clip)
	end
	assert(Casting.style("pike") == Casting.STYLES.Spear, "a recipe-tree weapon casts like its kind")
	assert(Casting.style("tengu") == Casting.STYLES.Sword, "a katana casts like a sword")
	assert(Casting.style("Gauntlets of nobody") == Casting.STYLES.Fists, "an unknown weapon casts like bare hands")

	-- a dive rises by HEIGHT and stops there, then goes straight to the chosen place and no further than it may
	local y, age = 0, 0
	while age < Casting.RISE do
		y += Casting.riseSpeed(age, Casting.HEIGHT).Y / 240
		age += 1 / 240
	end
	assert(math.abs(y - Casting.HEIGHT) < 1, `rose {y}`)
	assert(Casting.riseSpeed(Casting.RISE + 1, Casting.HEIGHT).Y == 0, "it hangs still at the top")
	local top, to = Vector3.new(0, 60, 0), Vector3.new(50, 0, 0)
	local time = Casting.diveTime(top, to)
	assert(time > 0.3 and time <= 0.7, `took {time} s`)
	assert((top + Casting.diveSpeed(top, to) * time - to).Magnitude < 0.01, "it lands on the place")
	local over = Casting.diveOver(top, Vector3.new(500, -20, 0), 60)
	assert((over - Vector3.new(60, 60, 0)).Magnitude < 0.01, "the place is clamped to the reach")
	assert(Casting.diveOver(top, top - Vector3.new(0, 60, 0), 60) == top, "straight down is allowed")
end
