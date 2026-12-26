--!strict
-- Stellar Collapse, the summon of the Dark Star. The hole leaves the head and hangs over the caught; it eats the light,
-- the stones and the ground round it and grows at three beats; then it falls in on itself, a breath of nothing, and bursts.
-- Seconds are those of `burst.storm` in WeaponPacks.DarkStar; the server and StormLift move the bodies.
local Client = script.Parent.Parent.Parent
local Feel = require(Client.Feel)
local Kit = require(Client.FireballFx.Kit)
local Cinema = require(Client.WeaponFx.Cinema)
local ViewAngle = require(Client.ViewAngle)

local Gravity = require(script.Parent.Gravity)
local Sounds = require(script.Parent.Sounds)

local GOLD, PALE, VIOLET, MAGENTA = Gravity.GOLD, Gravity.PALE, Gravity.VIOLET, Gravity.MAGENTA
local BEATS, BURST = { 0.35, 0.7, 1.05 }, 1.45
local SHRINK, QUIET = 1.2, 1.35 -- it begins to fall in, it is gone
local SIZES = { 4, 5.2, 6.4, 7.6 } -- of the hole, before and after each beat
local LARGEST = 1.35 -- how much larger the hole gets on a giant: a larger one does not fit in the picture
local STONES = 16

local CLOUD: Kit.Spec = table.clone(Gravity.NEBULA)
CLOUD.size, CLOUD.life, CLOUD.spread, CLOUD.drag = { 3, 7, 9 }, { 0.6, 1.1 }, 25, 4.5
local DRIFT: Kit.Spec = table.clone(Gravity.NEBULA) -- dust on the ground that runs in on a spiral
DRIFT.size, DRIFT.life, DRIFT.spread, DRIFT.speed = { 0.8, 2, 0.8 }, { 0.45, 0.7 }, 10, { 1, 1 }
DRIFT.drag, DRIFT.emission, DRIFT.alpha = 0, 0.35, { 0.9, 0.35, 0.9 }

local function burst(char: Model, heart: Vector3, ground: Vector3, size: number, scale: number)
	local up = CFrame.new(heart)
	local thin = if ViewAngle.first() then 0.45 else 1 -- the wearer stands in the middle of this cloud
	Gravity.star(heart, GOLD, 4 * size)
	Gravity.rays(heart, 20, 24 * size, 3.2, 0.55)
	-- a torn shell of crystal and gas, wider than the hole ever was
	for i = 1, 6 do
		local way = CFrame.Angles(0, i * math.pi / 3, 0) * Vector3.new(0, 0.35 + 0.5 * (i % 2), -1).Unit
		Gravity.splinters(heart + way * 2.5 * size, way, 0.35, 4, 40, 1.25 * size)
		Kit.shoot(
			CLOUD,
			Kit.facing(heart + way * 3 * size, way),
			if i % 2 == 0 then VIOLET else MAGENTA,
			math.ceil(3 * thin),
			18,
			34
		)
	end
	Gravity.star(heart, MAGENTA, 5 * size)
	for i = 1, 12 do -- the ground round it is blown clean
		local way = CFrame.Angles(0, i * math.pi / 6, 0).LookVector
		local from = Kit.facing(ground + way * 4 * size + Vector3.new(0, 0.8, 0), way)
		Kit.shoot(Gravity.NEBULA, from, if i % 2 == 0 then VIOLET else MAGENTA, math.ceil(2 * thin), 26, 40)
	end
	Kit.burst(Gravity.NEBULA, up, VIOLET, 2.2 * size, math.ceil(14 * thin))
	Kit.burst(Gravity.NEBULA, up, MAGENTA, 1.7 * size, math.ceil(9 * thin))
	Kit.burst(Gravity.TWINKLE, up, GOLD, 1.5 * size, math.ceil(22 * scale))
	task.delay(0.35, Kit.burst, Gravity.TWINKLE, up, PALE, 1.7 * size, math.ceil(16 * scale))
	Kit.flash(heart, VIOLET, 18)
	Cinema.flash(char, VIOLET, 0.22)
	Feel.shake(1.1, heart, 70)
	local floor = Kit.floor(ground + Vector3.new(0, 2, 0))
	if floor then
		Kit.crater(floor, 8 * size, 14, 2, true)
		Kit.mark(floor, Kit.T.crack, 22 * size, 1.1, MAGENTA, 0.1)
		Gravity.fling(floor, 18, 38, 0.8)
	end
	Sounds.play("star_burst", heart, 1)
	Sounds.play("star_sub", heart, 0.9)
	Sounds.play("star_glitter", heart, 0.6)
end

-- How far a ball at `at` has to come down so that it is whole in the picture of this client.
local function overEdge(at: Vector3, radius: number): number
	local camera = workspace.CurrentCamera
	local view = camera.CFrame
	local spot = view:PointToObjectSpace(at)
	local edge = 0.92 * math.tan(math.rad(camera.FieldOfView / 2))
	return (spot.Y + radius * 1.15 + spot.Z * edge) / math.max(view.UpVector.Y - edge * view.LookVector.Y, 0.3)
end

-- `from` is the head of the hammer, `at` the ground in the middle, `size` how much larger than a person the caught are,
-- `lift` how much higher the hole hangs so that it clears a giant.
return function(char: Model, from: Vector3, at: Vector3, size: number, lift: number, scale: number, caught: { Model })
	-- a wearer who looks out of their own head stands under the rings: there the hole hangs behind the target, in view
	local near = ViewAngle.first()
	local camera = workspace.CurrentCamera
	local beyond = if camera then (at - camera.CFrame.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	local ball = math.min(size, LARGEST)
	-- on a giant it hangs a little further off, so that a low one does not swallow the wearer
	beyond = if beyond.Magnitude > 0.1 then beyond.Unit * (if near then 13 * size else 4 * (size - 1)) else Vector3.zero
	local high = at + beyond + Vector3.new(0, if near then 8 * size else 8.5 * size + lift, 0)
	local low = at + Vector3.new(0, 5 * ball, 0)
	local floor = Kit.floor(at + Vector3.new(0, 2, 0))
	local hole = Gravity.hole()
	local fall = Gravity.fall(11 * size, 0.5, VIOLET)

	type Stone = { part: BasePart, angle: number, far: number, late: number, rise: number }
	local stones: { Stone } = {}
	for i = 1, STONES do
		table.insert(stones, {
			part = Gravity.stone(floor, (0.35 + math.random()) * 0.7 * size),
			angle = i * 2.4,
			far = (6 + 7 * math.random()) * size,
			late = (i % 4) * 0.22 + 0.1 * math.random(),
			rise = 1 + 2 * math.random(),
		})
	end

	local function sink(wide: number): number
		return math.clamp(overEdge(high, 0.6 * wide), 0, high.Y - low.Y)
	end
	local angle, beat, now, due, arm, sunk = 0, 0, 1, 0, 0, sink(SIZES[2] * ball)
	Sounds.play("star_open", from, 1)
	if floor then
		Kit.crater(floor, 5 * size, 8, 1.4, false)
		Kit.mark(floor, Kit.T.crack, 13 * size, 1.2, VIOLET, 0.15)
	end
	Gravity.star(from, GOLD, 0.8)
	Cinema.lens(char, 7, BURST, 9)

	Gravity.run(BURST, function(dt, _, t)
		if beat < #BEATS and t >= BEATS[beat + 1] then
			beat += 1
			Gravity.gulp(high, 9 * size, 0.2, if beat % 2 == 0 then MAGENTA else GOLD, 26)
			Sounds.play("star_beat", high, 0.7 + 0.1 * beat, 1 - 0.08 * beat)
			Feel.shake(0.25 + 0.1 * beat, high, 50)
			if floor then
				Gravity.fling(floor, 5, 18, 0.6)
			end
		end
		local gone = math.clamp((t - SHRINK) / (QUIET - SHRINK), 0, 1)
		local since = if beat > 0 then t - BEATS[math.min(beat, #BEATS)] else 9
		local want = SIZES[math.min(beat + 1, #SIZES)]
			* (if near then 0.75 else 0.85)
			* ball
			* (1 + 0.22 * math.exp(-since * 11))
		now += (want - now) * (1 - math.exp(-dt * 14))
		-- it grows in the picture, never out of its top edge
		sunk += (sink(math.max(now, want)) - sunk) * (1 - math.exp(-dt * 14))
		local hang = high - Vector3.new(0, sunk, 0)
		local there = from:Lerp(hang, Gravity.ease(t / 0.32)):Lerp(low, gone ^ 2)
		local wide = now * (1 - gone ^ 2)
		angle += dt * (5 + 7 * t + 30 * gone)
		hole.place(there, math.max(wide, 0.05), angle, if gone < 1 then 1 else 0)

		-- dust runs in over the ground on one spiral, and streams rise from everyone who is held
		due += dt * 26 * math.max(scale, 0.4)
		while due >= 1 and t < SHRINK - 0.3 do
			due -= 1
			arm += 1
			local turn = t * 4.5 + (arm % 2) * math.pi
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local far = (10 - 3.5 * t / SHRINK) * size
			local way = (-out + Vector3.new(-out.Z, 0, out.X) * 0.9).Unit
			local spot = Kit.facing(at + out * far + Vector3.new(0, 0.8, 0), way)
			local tone = if arm % 3 == 0 and floor then floor.color elseif arm % 2 == 0 then VIOLET else MAGENTA
			Kit.shoot(DRIFT, spot, tone, 1, 13 * size, 17 * size)
			if arm % 3 == 0 then
				for _, body in caught do
					if body.Parent then
						Gravity.stream(body:GetPivot().Position, there, if arm % 2 == 0 then GOLD else PALE, 4)
					end
				end
			end
		end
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
				stone.part.CFrame = CFrame.new(spot:Lerp(there, k ^ 2.2)) * CFrame.Angles(9 * k + stone.angle, 7 * k, 0)
				Gravity.clear(stone.part)
			end
		end
		if gone >= 1 and beat == #BEATS then -- the last breath: all that is left is one small star
			beat += 1
			Gravity.star(low, PALE, 1)
		end
	end, function()
		hole.drop()
		fall.part:Destroy()
		for _, stone in stones do
			stone.part:Destroy()
		end
		burst(char, low, at, size, scale)
	end)
	task.delay(SHRINK - 0.1, Sounds.play, "star_implode", high, 0.9)
end
