--!strict
-- Headless spec (`lune run test`): every weapon can call every ability, its differences stay small, and the dive goes where it says.
local WeaponStyles = require(script.Parent.Parent.WeaponStyles)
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
		for _, phase in { "draw", "low", "throw", "lob", "raise" } do
			local clip = Casting.clip(weapon, phase) :: Casting.Clip
			check(`{weapon} {phase}`, clip)
			assert(
				(clip.hold ~= nil) == (phase == "draw" or phase == "low" or phase == "raise"),
				`{weapon} {phase}: hold`
			)
		end
		for _, number in { style.speed, style.size, style.range } do
			assert(math.abs(number - 1) <= Casting.LIMIT + 1e-6, `{weapon} is too different: {number}`)
		end
	end
	for name, clip in Casting.DIVE do
		check(name, clip)
	end
	for id, made in WeaponStyles.DATA do
		assert(Casting.style(id) ~= Casting.STYLES.Fists, `{id} ({made.kind}) casts like its kind, not like bare hands`)
	end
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
	assert(time > 0.2 and time < 0.4, `took {time} s`)
	local body, last = top, 0
	local speed = (to - top).Magnitude / time
	for _ = 1, math.ceil(time * 60) do
		assert(last == 0 or math.abs(last - speed) < 0.01, `slowed down to {last}`)
		local move = Casting.diveStep(to - body, speed, 1 / 60)
		body, last = body + move / 60, move.Magnitude
	end
	assert((body - to).Magnitude < 0.01, "it lands on the place")
	assert(Casting.diveTime(top, Vector3.new(500, 0, 0)) <= 0.9, "a far place is still a fast dive")
	local over = Casting.diveOver(top, Vector3.new(500, -20, 0), 60)
	assert((over - Vector3.new(60, 60, 0)).Magnitude < 0.01, "the place is clamped to the reach")
	assert(Casting.diveOver(top, top - Vector3.new(0, 60, 0), 60) == top, "straight down is allowed")

	-- the place on a flat floor at 0 with a wall at x = 30, 40 studs high
	local function ray(from: Vector3, move: Vector3): (Vector3?, Vector3?)
		local at, normal, best = nil :: Vector3?, nil :: Vector3?, 1
		if move.Y < 0 and from.Y >= 0 and -from.Y / move.Y < best then
			best = -from.Y / move.Y
			at, normal = from + move * best, Vector3.yAxis
		end
		local k = if move.X > 0 then (30 - from.X) / move.X else -1
		if k > 0 and k < best and from.Y + move.Y * k < 40 then
			at, normal = from + move * k, -Vector3.xAxis
		end
		return at, normal
	end
	local start = Vector3.new(0, 3, 0)
	local function place(aim: Vector3, reach: number): Vector3
		return Casting.divePlace(top, start, aim, reach, ray)
	end
	assert((place(Vector3.new(-200, 5, 0), 500) - Vector3.new(-200, 0, 0)).Magnitude < 0.01, "under an enemy far away")
	assert((place(Vector3.new(-900, 0, 0), 500) - Vector3.new(-500, 0, 0)).Magnitude < 0.01, "no further than it may")
	assert(
		(place(Vector3.new(60, 0, 0), 500) - Vector3.new(28, 0, 0)).Magnitude < 0.01,
		"in front of a wall in the way"
	)

	-- a thrown ball goes to the aim, a lobbed one comes down on it
	local bolt = Casting.FLIGHTS["Ember Bolt"]
	local hand, aim = Vector3.new(1, 4, 0), Vector3.new(30, 0, 10)
	local thrown = bolt(Casting.STYLES.Fists, false, 1, hand, aim)
	assert(thrown.velocity.Unit:Dot((aim - hand).Unit) > 0.9999 and thrown.burst, "thrown at the aim")
	local lobbed = bolt(Casting.STYLES.Fists, true, 1, hand, aim)
	local t = (aim - hand).X / lobbed.velocity.X
	local ends = hand + lobbed.velocity * t - Vector3.yAxis * (lobbed.gravity * t * t / 2)
	assert((ends - aim).Magnitude < 0.01, "lobbed onto the aim")
	assert(lobbed.range / lobbed.velocity.Magnitude > t, "it lives until it lands")
end
