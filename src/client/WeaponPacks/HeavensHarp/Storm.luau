--!strict
-- The last chord. Pegs rise round the target and harp strings strike from them to a ring over its head: it stands inside a
-- harp. Three notes are plucked on it, then a wall of sound rolls up from the player, through the target and on.
-- Times are those of `storm` in Shared.WeaponPacks.HeavensHarp.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)

local Rings = require(script.Parent.Rings)
local Stage = require(script.Parent.Stage)
local Voice = require(script.Parent.Voice)

local Storm = {}

local BEATS = { 0.4, 0.65, 0.9 }
local ARRIVE = 1.35 -- the wall is in the middle of the target
local ROLL = 0.42 -- seconds it needs to get there
local BEYOND = 0.75 -- seconds it goes on behind it
local PEGS = 8
local CROWN = 1.16 -- the ring above is this much of the ring of pegs
local FRONTS = { { back = 0, size = 1 }, { back = 3.2, size = 0.86 }, { back = 6, size = 0.7 } }

local rng = Random.new()

type String = {
	bellies: { { bright: Stage.Piece, dark: Stage.Piece } },
	line: Part,
	post: Stage.Piece,
	foot: Vector3,
	top: Vector3,
	when: number,
}

local MOTES: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.2, 0.5, 0 },
	life = { 0.4, 0.9 },
	speed = { 2, 8 },
	accel = Vector3.new(0, 8, 0),
	emission = 1,
	brightness = 2.4,
	shades = { 0.6, 0 },
	alpha = { 0, 0, 1 },
}

local function line(): Part
	local part = Kit.part("Chord")
	part.Material, part.Color, part.CastShadow = Enum.Material.Neon, Stage.GLOW:Lerp(Stage.PALE, 0.4), false
	part.Parent = Kit.folder()
	return part
end

-- The harp round the target: `radius` studs wide, `high` studs tall.
local function harp(middle: Vector3, radius: number, high: number, scale: number)
	local strings: { String } = {}
	local turn = rng:NextNumber(0, 6.28)
	for i = 1, PEGS do
		local angle = turn + i / PEGS * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local floor = Kit.floor(middle + out * radius + Vector3.new(0, 2, 0))
		local post = Stage.take("Post")
		if not post then
			return
		end
		local bellies = {}
		for _ = 1, #BEATS do
			local bright, dark = Stage.take("Belly"), Stage.take("Belly", Stage.DEEP)
			if bright and dark then
				bright.part.Transparency, dark.part.Transparency = 1, 1
				table.insert(bellies, { bright = bright, dark = dark })
			end
		end
		local foot = if floor then floor.position else middle + out * radius
		post.part.Transparency = 1
		table.insert(strings, {
			bellies = bellies,
			post = post,
			line = line(),
			foot = foot,
			top = Vector3.new(middle.X, middle.Y + high, middle.Z) + out * radius * CROWN,
			when = 0.02 + ((i * 3) % PEGS) * 0.028,
		})
		task.delay(0.02 + ((i * 3) % PEGS) * 0.028, function()
			Rings.dashes(foot + Vector3.yAxis * 0.4, Vector3.yAxis, math.ceil(5 * scale), 0.8)
			if floor and i % 2 == 0 then
				Kit.fling(floor, math.ceil(2 * scale), 18, 0.45)
			end
		end)
	end
	-- one ring holds the strings at the top, the other slides down on them to the target
	local ring, band = Stage.take("Crown4"), Stage.take("Crown3")
	local function hoop(piece: Stage.Piece?, share: number, spin: number, sound: number, on: number)
		if piece then
			local size = radius * (1 - (1 - CROWN) * share) * 1.04 + 0.3 * sound
			local at = CFrame.new(middle.X, middle.Y + high * share, middle.Z) * CFrame.Angles(0, spin, 0)
			local by = Vector3.new(size, size * 0.7, size) * math.max(on, 0.01)
			piece.part.CFrame = Stage.stretch(piece, at, by)
			piece.part.Transparency = 1 - on
		end
	end
	Stage.run(ARRIVE + 0.06, function(t)
		local sound, note = 0, 1 -- how strongly the strings swing now, and in how many bellies: every note adds one
		for i, beat in BEATS do
			if t >= beat then
				note = i
				sound = math.max(sound, math.exp(-(t - beat) * 7))
			end
		end
		local tense = Stage.ease(t, 0.95, ARRIVE) -- they shiver before the wall
		for i, one in strings do
			local up = Stage.ease(t, one.when, one.when + 0.13)
			local way = one.top - one.foot
			local top = one.foot + way * up
			local lie = CFrame.lookAt(one.foot, one.foot + way) -- Z along the string
			one.post.part.Transparency = if up > 0 then 0 else 1
			local tilt = CFrame.lookAt(one.foot, Vector3.new(middle.X, one.foot.Y, middle.Z))
				* CFrame.Angles(0, math.pi / 2, 0)
			one.post.part.CFrame = Stage.at(one.post, tilt * CFrame.new(0, up - 1, 0), 0.95)
			local far = (top - one.foot).Magnitude
			local wide = 0.045 + 0.035 * sound
			one.line.Size = Vector3.new(wide, wide, math.max(far, 0.05))
			one.line.CFrame = lie * CFrame.new(0, 0, -far / 2)
			one.line.Transparency = if up > 0 then 0.1 else 1
			local swing = math.max(sound, 0.35 * tense)
			local open = swing * (0.35 + 0.65 * math.abs(math.cos(t * 40 + i)))
			for k, belly in one.bellies do
				if swing > 0.06 and up >= 1 and k <= note then
					local long = far / note
					local at = lie * CFrame.new(0, 0, -long * (k - 0.5)) * CFrame.Angles(0, 0, t * 6 + k * math.pi / 2)
					local by = Vector3.new(open + 0.05, 0.8 * open + 0.05, long)
					belly.bright.part.CFrame = Stage.stretch(belly.bright, at, by)
					belly.dark.part.CFrame = Stage.stretch(belly.dark, at, by * Vector3.new(1.3, 1.3, 1))
					belly.bright.part.Transparency, belly.dark.part.Transparency = 0.1, 0.45
				else
					belly.bright.part.Transparency, belly.dark.part.Transparency = 1, 1
				end
			end
		end
		local on = Stage.ease(t, 0.16, 0.34)
		hoop(ring, 1, t * 2.4, sound, on)
		hoop(band, 1 - 0.72 * Stage.ease(t, 0.3, 1.1), -t * 3, sound, on)
	end, function()
		-- the wall tears the harp apart
		for _, one in strings do
			for k = 1, 3 do
				local at = one.foot:Lerp(one.top, k / 4)
				Rings.dashes(at, (at - middle).Unit, math.ceil(4 * scale), 1)
			end
			for _, belly in one.bellies do
				Stage.give(belly.bright)
				Stage.give(belly.dark)
			end
			one.line:Destroy()
			local floor = one.foot
			local post = one.post
			local at = post.part.CFrame
			local out = Vector3.new(floor.X - middle.X, 0, floor.Z - middle.Z).Unit
			local spin = rng:NextNumber(-9, 9)
			Stage.run(0.6, function(t)
				post.part.CFrame = (at + out * 16 * t + Vector3.new(0, 15 * t - 38 * t * t, 0))
					* CFrame.Angles(spin * t, 0, spin * t)
				post.part.Transparency = Stage.ease(t, 0.35, 0.6)
			end, function()
				Stage.give(post)
			end)
		end
		if ring then
			Stage.give(ring)
		end
		if band then
			Stage.give(band)
		end
	end)
end

-- The wall of sound: three fronts one behind the other, from `from` through `to` and on.
local function wall(from: Vector3, to: Vector3, wide: number, high: number, scale: number)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local far = flat.Magnitude
	local way = if far > 0.1 then flat / far else Vector3.zAxis
	local side = way:Cross(Vector3.yAxis)
	local shown = {}
	for _, front in FRONTS do
		local sheet, chords, shade = Stage.take("Wall"), Stage.take("Chords"), Stage.take("Chords", Stage.DEEP)
		if sheet and chords and shade then
			table.insert(shown, { sheet = sheet, chords = chords, shade = shade, front = front })
		end
	end
	local step = 0
	local life = ROLL + BEYOND
	Stage.run(life, function(t)
		local x = t / life
		local rise = Stage.ease(t, 0, 0.16)
		local gone = Stage.ease(x, 0.6, 1)
		-- it gathers itself, breaks over the target at full speed and runs on
		local gone_by = if t < ROLL then far * (t / ROLL) ^ 1.7 else far + 27 * (t - ROLL)
		local head = from + way * gone_by
		local ground = Vector3.new(head.X, from.Y + (to.Y - from.Y) * math.min(t / ROLL, 1), head.Z)
		for i, one in shown do
			local front = one.front
			-- the fronts behind come out of the one before, and none of them hangs across the eye
			local eye = workspace.CurrentCamera.CFrame.Position
			local out = math.clamp((gone_by - front.back) / 1.5, if front.back == 0 then 1 else 0, 1)
			local seen = out * math.clamp(((ground - way * front.back) - eye).Magnitude - 5, 0, 7) / 7
			local wave = 1 + 0.07 * math.sin(t * 46 + i * 2)
			local at = CFrame.lookAt(ground - way * front.back, ground - way * front.back + way)
			-- it breaks from the top: what is left gets lower and wider and runs out along the floor
			local by = Vector3.new(
				wide / 2 * front.size * (0.55 + 0.45 * rise + 0.25 * gone),
				high * front.size * rise * wave * (1 - 0.8 * gone),
				high * 0.8 * (1 + gone)
			)
			one.sheet.part.CFrame = Stage.stretch(one.sheet, at, by)
			one.chords.part.CFrame = Stage.stretch(one.chords, at, by * Vector3.new(1, 1.04, 1))
			one.shade.part.CFrame = Stage.stretch(one.shade, at * CFrame.new(0.12, 0, 0.35), by)
			one.sheet.part.Transparency = 1 - 0.68 * (1 - gone) * seen
			one.chords.part.Transparency = 1 - (1 - gone) * seen
			one.shade.part.Transparency = 1 - 0.6 * (1 - gone) * seen
		end
		-- the floor it runs over
		if gone_by > step * 3.2 then
			step += 1
			for _, hand in { -1, 1 } do
				local at = ground + side * hand * wide * rng:NextNumber(0.12, 0.46)
				local floor = Kit.floor(at + Vector3.new(0, 2, 0))
				if floor then
					Kit.fling(floor, math.ceil(2 * scale), 26, 0.6)
				end
				Kit.burst(SoulKit.PUFF, CFrame.new(at + Vector3.yAxis), Stage.DEEP, 0.9, 1)
				Kit.burst(MOTES, CFrame.new(at + Vector3.yAxis * 2), Stage.GLOW, 1, math.ceil(5 * scale))
			end
		end
	end, function()
		for _, one in shown do
			local middle = one.sheet.part.Position
			for k = -2, 2 do
				Rings.dashes(middle + side * k * wide * 0.17, way + Vector3.yAxis * 0.4, math.ceil(4 * scale), 1.1)
			end
			Stage.give(one.sheet)
			Stage.give(one.chords)
			Stage.give(one.shade)
		end
	end)
end

-- The summon at the floor point `at` with the bodies it caught.
function Storm.call(char: Model, at: Vector3, caught: { Model }, scale: number)
	local radius, high = 5.2, 10
	for _, target in caught do
		local _, size = Rings.box(target)
		radius = math.max(radius, math.max(size.X, size.Z) * 0.5 + 3.2)
		high = math.max(high, size.Y * 1.35 + 3)
	end
	radius, high = math.min(radius, 13), math.min(high, 26)
	local foot = Kit.ground(at + Vector3.yAxis * 2)
	Voice.storm(foot)
	harp(foot, radius, high, scale)
	Rings.open(CFrame.new(foot), 1, 0.5, radius, 0.4)
	for i, beat in BEATS do
		task.delay(beat, function()
			-- a note: the ring runs up the harp, the plate under the target shows its figure, every body rings
			Rings.open(
				CFrame.new(foot + Vector3.yAxis * 0.4),
				i + 1,
				radius * 0.35,
				radius * (0.75 + 0.08 * i),
				0.34,
				2.2
			)
			local plate = Kit.floor(foot + Vector3.yAxis)
			if plate then
				Kit.mark(plate, Rings.FIGURES[i], radius * 1.7, 0.2, Stage.GLOW, 0.2)
			end
			for _, target in caught do
				if target.Parent then
					Rings.body(target, false)
				end
			end
		end)
	end
	task.delay(ARRIVE - ROLL, function()
		local root = char.PrimaryPart
		local begin = if root then root.Position else foot
		local way = Vector3.new(foot.X - begin.X, 0, foot.Z - begin.Z)
		-- from the player when they are near, from a little before the harp when they are far away
		local far = math.clamp(way.Magnitude - 2.5, 2, 26)
		way = if way.Magnitude > 0.5 then way.Unit else (if root then root.CFrame.LookVector else Vector3.zAxis)
		wall(foot - way * far, foot, radius * 2.7, high * 0.95, scale)
	end)
	task.delay(ARRIVE, function()
		local chest = foot + Vector3.yAxis * math.min(high * 0.35, 5)
		Rings.figure(chest, 4, radius * 1.1, 0.26)
		Rings.open(CFrame.new(foot + Vector3.yAxis * 0.4), 4, radius * 0.6, radius * 1.5, 0.5, 1)
		Rings.open(CFrame.new(chest), 3, radius * 0.3, radius, 0.4, 3)
		Rings.dashes(chest, nil, math.ceil(34 * scale), 1.5)
		Kit.flash(chest, Stage.GLOW, 24)
		local floor = Kit.floor(foot + Vector3.yAxis)
		if floor then
			Kit.crater(floor, radius * 0.95, 9, 2.6, true)
			Kit.fling(floor, math.ceil(12 * scale), 44, 1)
			Kit.mark(floor, Kit.T.crack, radius * 2.4, 2.6, Stage.DEEP, 0.25)
		end
		for _, target in caught do
			if target.Parent then
				Rings.body(target, true)
			end
		end
	end)
end

return Storm
