--!strict
-- Stellar Collapse, the summon of the Dark Star. The hole leaves the head and hangs over the caught; it eats the light,
-- the stones and the ground round it and grows at three beats; then it falls in on itself, a breath of nothing, and bursts.
-- Seconds are those of `burst.storm` in WeaponPacks.DarkStar; the server and StormLift move the bodies.
local Client = script.Parent.Parent.Parent
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local Cinema = require(Client.WeaponFx.Cinema)

local Gravity = require(script.Parent.Gravity)
local Sounds = require(script.Parent.Sounds)

local GOLD, PALE, VIOLET, MAGENTA, DEEP = Gravity.GOLD, Gravity.PALE, Gravity.VIOLET, Gravity.MAGENTA, Gravity.DEEP
local BEATS, BURST = { 0.35, 0.7, 1.05 }, 1.45
local SHRINK, QUIET = 1.2, 1.35 -- it begins to fall in, it is gone
local SIZES = { 4, 5.2, 6.4, 7.6 } -- of the hole, before and after each beat
local STONES = 16

local function burst(char: Model, heart: Vector3, ground: Vector3, size: number, scale: number)
	local up = CFrame.new(heart)
	Gravity.star(heart, PALE, 7 * size)
	Gravity.rays(heart, 16, 17 * size, 2.6, 0.5)
	Kit.shape("ball", {
		cframe = up,
		from = Vector3.one * 2,
		to = Vector3.one * 15 * size,
		color = VIOLET,
		life = 0.34,
		alpha = { 0.35, 0.75, 1 },
	})
	Kit.shape("ball", {
		cframe = up,
		from = Vector3.one,
		to = Vector3.one * 7 * size,
		color = PALE,
		life = 0.2,
		alpha = { 0, 0.4, 1 },
	})
	Gravity.wave(CFrame.new(ground + Vector3.new(0, 0.6, 0)), 15 * size, 3, 0.55, GOLD, MAGENTA)
	task.delay(0.07, Gravity.wave, up * CFrame.Angles(0.5, 0, 0.35), 12 * size, 2, 0.6, MAGENTA, VIOLET)
	Gravity.splinters(heart, Vector3.yAxis, 1.45, 14, 34, 1.1 * size)
	Kit.burst(Gravity.NEBULA, up, VIOLET, 2.2 * size, 14)
	Kit.burst(Gravity.NEBULA, up, MAGENTA, 1.7 * size, 9)
	Kit.burst(Gravity.TWINKLE, up, GOLD, 1.5 * size, math.ceil(22 * scale))
	task.delay(0.35, Kit.burst, Gravity.TWINKLE, up, PALE, 1.7 * size, math.ceil(16 * scale))
	Kit.flash(heart, VIOLET, 40)
	Cinema.flash(char, VIOLET, 0.22)
	Feel.shake(1.1, heart, 70)
	local floor = Kit.floor(ground + Vector3.new(0, 2, 0))
	if floor then
		Kit.crater(floor, 8 * size, 14, 4, true)
		Kit.mark(floor, Kit.T.crack, 20 * size, 4, MAGENTA, 0.15)
		Kit.fling(floor, 12, 38, 0.9)
	end
	Sounds.play("star_burst", heart, 1)
	Sounds.play("star_sub", heart, 0.9)
	Sounds.play("star_glitter", heart, 0.6)
end

-- `from` is the head of the hammer, `at` the ground in the middle, `size` how much larger than a person the caught are.
return function(char: Model, from: Vector3, at: Vector3, size: number, scale: number)
	local high = at + Vector3.new(0, 6.4 * size, 0)
	local low = at + Vector3.new(0, 2.8 * size, 0)
	local floor = Kit.floor(at + Vector3.new(0, 2, 0))
	local hole = Gravity.hole()
	local swirl = Gravity.ring(6, MAGENTA, VIOLET, 0.85)
	local belt = Gravity.ring(4, GOLD, MAGENTA, 0.8)
	local fall = Gravity.fall(11 * size, 0.5, VIOLET)

	type Stone = { part: Part, angle: number, far: number, late: number, rise: number }
	local stones: { Stone } = {}
	for i = 1, STONES do
		local part = Kit.part("Stone")
		local wide = (0.5 + math.random()) * 0.8 * size
		part.Size = Vector3.new(wide, wide * 0.7, wide * 1.2)
		part.Color = if floor then floor.color else DEEP
		part.Material = if floor then floor.material else Enum.Material.Slate
		part.Parent = Kit.folder()
		table.insert(stones, {
			part = part,
			angle = i * 2.4,
			far = (6 + 7 * math.random()) * size,
			late = (i % 4) * 0.22 + 0.1 * math.random(),
			rise = 1 + 2 * math.random(),
		})
	end

	local angle, beat, now = 0, 0, 1
	Sounds.play("star_open", from, 1)
	if floor then
		Kit.crater(floor, 5 * size, 8, 3, false)
		Kit.mark(floor, Kit.T.crack, 13 * size, 3, VIOLET, 0.2)
	end
	Gravity.star(from, PALE, 2)
	Cinema.lens(char, 7, BURST, 9)

	Gravity.run(BURST, function(dt, _, t)
		if beat < #BEATS and t >= BEATS[beat + 1] then
			beat += 1
			Gravity.gulp(high, 9 * size, 0.2, if beat % 2 == 0 then MAGENTA else GOLD, 26)
			Sounds.play("star_beat", high, 0.7 + 0.1 * beat, 1 - 0.08 * beat)
			Feel.shake(0.25 + 0.1 * beat, high, 50)
			if floor then
				Kit.fling(floor, 4, 18, 0.6)
			end
		end
		local gone = math.clamp((t - SHRINK) / (QUIET - SHRINK), 0, 1)
		local since = if beat > 0 then t - BEATS[math.min(beat, #BEATS)] else 9
		local want = SIZES[math.min(beat + 1, #SIZES)] * size * (1 + 0.22 * math.exp(-since * 11))
		now += (want - now) * (1 - math.exp(-dt * 14))
		local there = from:Lerp(high, Gravity.ease(t / 0.32)):Lerp(low, gone ^ 2)
		local wide = now * (1 - gone ^ 2)
		angle += dt * (5 + 7 * t + 30 * gone)
		hole.place(there, math.max(wide, 0.05), angle, if gone < 1 then 1 else 0)
		belt.place(
			CFrame.new(there) * CFrame.Angles(0.42, 0, 0.3),
			wide * 1.25,
			angle * 0.6,
			0.9 * (1 - gone),
			0.24 * wide,
			0.25
		)

		local grown = Gravity.ease(t / 0.3)
		local pull = 1 - 0.25 * (t / BURST) - 0.75 * gone
		swirl.place(
			CFrame.new(at + Vector3.new(0, 0.5 + 0.6 * gone, 0)),
			9.5 * size * grown * math.max(pull, 0.02),
			angle * 0.35,
			0.85 * grown * (1 - gone ^ 3),
			2.1 * size * math.max(pull, 0.1),
			0.45
		)
		fall.part.CFrame = CFrame.new(there)
		local on = if t < SHRINK - 0.25 then 1 else 0
		fall.lines.Rate, fall.dust.Rate = on * (50 + 60 * t) * math.max(scale, 0.5), on * (60 + 90 * t)

		for _, stone in stones do
			local k = math.clamp((t - stone.late) / 0.62, 0, 1)
			stone.part.Transparency = if k > 0 and k < 1 then 0 else 1
			if k > 0 and k < 1 then
				local turn = stone.angle + 4.2 * k * k
				local r = stone.far * (1 - k ^ 2.2)
				local y = stone.rise * math.sqrt(k)
				local spot = at + Vector3.new(math.cos(turn) * r, y, math.sin(turn) * r)
				stone.part.CFrame = CFrame.new(spot:Lerp(there, k ^ 3)) * CFrame.Angles(9 * k + stone.angle, 7 * k, 0)
			end
		end
		if gone >= 1 and beat == #BEATS then -- the last breath: all that is left is one small star
			beat += 1
			Gravity.star(low, PALE, 1.6)
		end
	end, function()
		hole.drop()
		swirl.drop()
		belt.drop()
		fall.part:Destroy()
		for _, stone in stones do
			stone.part:Destroy()
		end
		burst(char, low, at, size, scale)
	end)
	task.delay(SHRINK - 0.1, Sounds.play, "star_implode", high, 0.9)
end
