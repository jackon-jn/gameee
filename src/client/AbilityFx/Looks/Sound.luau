--!strict
-- How each Sound ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Sound here is drawn as rings inside rings, strings that swing, and notes in five candy colours. Everything pulses once
-- a second, on the beat. Musical and never loud.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Sound: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local TAU = math.pi * 2
local M = Enum.Material
local WHITE = Color3.fromHex("fffafc")
local PINK = Color3.fromHex("ff6fb5")
local ORANGE = Color3.fromHex("ff9d5c")
local GOLD = Color3.fromHex("ffd76a")
local AQUA = Color3.fromHex("7fd8ff")
local VIOLET = Color3.fromHex("b69cff")
local BRONZE = Color3.fromHex("b9854a")
local WOOD = Color3.fromHex("7a4526")
local NIGHT = Color3.fromHex("3b4a8f")
local SCALE = { PINK, ORANGE, GOLD, AQUA, VIOLET }

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * TAU + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

local function flatOf(v: Vector3): Vector3
	local w = v * Vector3.new(1, 0, 1)
	return if w.Magnitude > 0.01 then w.Unit else Vector3.zAxis
end

local function floorOf(at: Vector3): Vector3
	return Paint.ground(at) + UP * 0.12
end

-- Rings inside rings, each a little later: the mark of this type.
local function rings(fx: Fx, at: Vector3, radius: number, amount: number, dir: Vector3?, color: Color3?)
	for i = 1, amount do
		fx:after((i - 1) * 0.08, function()
			fx:flat("ringThin", {
				at = at,
				dir = dir or UP,
				size = radius * 2 * (1 - (i - 1) * 0.22),
				from = 0.15,
				time = 0.5,
				fadeOut = 0.3,
				color = color or SCALE[(i - 1) % 5 + 1],
				glow = 2.2,
				double = true,
			})
		end)
	end
end

-- A circle that swings like a plucked string.
local function waveRing(fx: Fx, at: Vector3, radius: number, swing: number, waves: number, color: Color3, time: number?)
	fx:ribbon(function(k)
		local a = k * TAU
		local r = radius + swing * math.sin(a * waves)
		return at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	end, { time = time or 0.24, width = 0.95, life = 0.42, color = color, tail = color, strip = "ray", flat = UP })
end

-- A sound wave from one place to another: still at both ends, wild in the middle.
local function wave(fx: Fx, a: Vector3, b: Vector3, swing: number, waves: number, color: Color3, time: number?)
	local side = (b - a):Cross(UP)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	local up = (side + UP).Unit
	fx:ribbon(function(k)
		return a:Lerp(b, k) + up * math.sin(k * waves * TAU) * swing * math.sin(k * math.pi)
	end, { time = time or 0.16, width = 0.9, life = 0.32, color = color, tail = color, strip = "ray" })
end

local function notes(fx: Fx, at: Vector3, amount: number, color: Color3?, up: number?, speed: number?)
	for i = 1, math.min(amount, 5) do
		fx:flutter("note", {
			at = at,
			amount = math.ceil(amount / 5),
			size = 1.1,
			speed = speed or 7,
			up = up or 8,
			fall = 7,
			swirl = 0.3,
			time = 1.1,
			color = color or SCALE[i],
			glow = 2,
		})
	end
end

-- Small landing: a white pop, two rings facing the player, a few notes.
local function pop(fx: Fx, at: Vector3, size: number, color: Color3?)
	local tint = color or PINK
	fx:puff("glow", { at = at, amount = 1, scale = size * 0.55, color = WHITE })
	fx:flat("ringThin", { at = at, face = true, size = size * 3, from = 0.2, time = 0.3, color = tint, glow = 2.4 })
	fx:flat("ringThin", { at = at, face = true, size = size * 1.8, from = 0.1, time = 0.36, color = AQUA, glow = 2 })
	fx:puff("streak", { at = at, amount = 6 + size * 2, scale = 0.6 + size * 0.1, color = tint })
end

-- The big one: light first, then the rings, then the notes that were in it.
local function boom(fx: Fx, at: Vector3, radius: number, power: number, color: Color3)
	local floor = floorOf(at)
	fx:puff("glow", { at = at, amount = 1, scale = 1 + radius * 0.22, color = WHITE })
	fx:flat("impactBurst", { at = at, face = true, size = radius * 1.1, time = 0.1, color = GOLD, glow = 2.6 })
	fx:after(0.03, function()
		rings(fx, floor, radius, 3)
		waveRing(fx, floor + UP * 0.4, radius * 0.8, radius * 0.07, 12, color)
		fx:puff("streak", { at = at, amount = 8 + 8 * power, scale = 0.8 + radius * 0.04, color = color })
	end)
	fx:after(0.08, function()
		notes(fx, at + UP, 5 + math.floor(5 * power))
		fx:puff("mote", { at = at, amount = 8, area = radius * 0.6, color = GOLD })
	end)
	fx:light({ at = at, range = 10 + radius, color = color })
	fx:shake(0.1 + 0.2 * power, at)
end

local function bright(fx: Fx, target: Model, color: Color3, time: number?)
	fx:aura({ target = target, color = color, edge = WHITE, fill = 0.7, time = time })
end

-- A ring of notes that circles something for as long as it lasts.
local function circling(fx: Fx, amount: number, radius: number, high: number, color: Color3?, speed: number?)
	for i = 1, amount do
		fx:flat("note", {
			on = fx.part,
			face = true,
			size = 1.1,
			offset = round(i, amount, radius) + UP * high,
			color = color or SCALE[(i - 1) % 5 + 1],
			glow = 2,
			bob = 0.25,
		})
	end
	fx:ribbon(function(k)
		local a = k * TAU * fx.time * (speed or 0.7)
		local at = fx.part.Position
		return at + Vector3.new(math.cos(a) * radius, high + math.sin(a * 2) * 0.3, math.sin(a) * radius)
	end, { time = math.min(fx.time, 12), width = 0.35, life = 0.6, color = color or GOLD, strip = "ray" })
end

local function beatOf(fx: Fx, fn: (i: number) -> ())
	fx:every(1, nil, fn)
end

local function fromVoice(fx: Fx)
	rings(fx, floorOf(fx.at), 4, 2, nil, GOLD)
	notes(fx, fx.at + UP * 2, 3, GOLD)
end

-- The type itself -------------------------------------------------------------------------------------------------------------

Sound.Sound = {
	-- The ring that closes round your own feet; it touches them on the beat. Only you see it.
	beat = function(fx)
		if not fx.mine then
			return
		end
		local time = math.max(fx.time, 0.1)
		local caster = fx.caster
		for i = 0, 4 do
			fx:after(time * i / 5, function()
				local root = Paint.where(caster)
				if root then
					fx:flat("ringThin", {
						at = floorOf(root),
						size = 7.5 - i * 1.1,
						from = 1,
						time = 0.24,
						fadeIn = 0.04,
						color = if i == 4 then GOLD else PINK,
						alpha = 0.65 - i * 0.12,
						glow = 1.4,
					})
				end
			end)
		end
	end,
	onBeat = function(fx)
		local floor = floorOf(fx.at)
		fx:flat("ringDouble", { at = floor, size = 9, from = 0.3, time = 0.45, color = GOLD, glow = 2.4 })
		notes(fx, fx.at, 4, GOLD, 9, 5)
		fx:sound("chime_soft", { at = fx.at, volume = 0.5 })
	end,
	-- Seen from far: every cast sends a note up over the singer's head.
	heard = function(fx)
		fx:flat("note", { at = fx.at + UP * 5.5, face = true, size = 1.6, time = 0.8, color = PINK, glow = 2 })
	end,
	chime = function(fx)
		local at = fx.at
		for i = 1, 5 do
			fx:after(i * 0.045, function()
				fx:flat("ringThin", {
					at = at,
					face = true,
					size = 3 + i * 2.4,
					from = 0.2,
					time = 0.42,
					color = SCALE[i],
					glow = 2.6,
				})
			end)
		end
		fx:puff("glow", { at = at, amount = 1, scale = 2.2, color = WHITE })
		notes(fx, at, 10, nil, 12, 12)
		fx:sound("chime_soft", { at = at, volume = 0.9, pitch = 1.3 })
		fx:shake(0.15, at)
	end,
}

-- 1 Clap Ring -----------------------------------------------------------------------------------------------------------------

Sound["Clap Ring"] = {
	fromVoice = fromVoice,
	hoop = function(fx)
		fx:sound("clap", { at = fx.at })
		fx:voice("cast", { volume = 0.6 })
		pop(fx, fx.at, 1.2, GOLD)
		-- Two hands meet, and the ring leaves them.
		for i = -1, 1, 2 do
			fx:figure("hand", {
				at = fx.at + fx.dir:Cross(UP) * i * 1.5,
				size = 4,
				from = 1.5,
				time = 0.35,
				mirror = i < 0,
				color = PINK,
				glow = 2,
			})
		end
		local part, from = fx.part, fx.at
		local dir = fx.dir
		-- The hoop is drawn again and again as it opens, so it leaves a tunnel of thin rings behind it.
		fx:every(0.08, 12, function(i)
			local gone = (part.Position - from).Magnitude
			local r = 1.8 + gone * 0.1
			fx:flat("ringDouble", {
				at = part.Position,
				dir = dir,
				size = r * 2.9,
				from = 0.85,
				time = 0.42,
				fadeIn = 0.02,
				color = SCALE[i % 5 + 1],
				glow = 2.6 - i * 0.08,
				double = true,
			})
		end)
		for side = -1, 1, 2 do
			fx:ribbon(function()
				local at = part.Position
				local r = 1.8 + (at - from).Magnitude * 0.1
				return at + dir:Cross(UP) * side * r
			end, { time = math.min(fx.time, 1), width = 1.1, life = 0.3, color = PINK, strip = "ray" })
		end
		fx:hum(nil, 0.4)
	end,
}

-- 2 Humming Mark --------------------------------------------------------------------------------------------------------------

Sound["Humming Mark"] = {
	fromVoice = fromVoice,
	pluck = function(fx)
		fx:voice("cast", { volume = 0.6, pitch = 1.2 })
		fx:flat("glow", { on = fx.part, face = true, size = 3.4, color = PINK, glow = 1.8, alpha = 0.3 })
		fx:flat("note", { on = fx.part, face = true, size = 2, color = WHITE, glow = 2.6 })
		local part, last = fx.part, fx.at
		local side = fx.dir:Cross(UP)
		fx:ribbon(function(k)
			last = if part.Parent then part.Position else last
			return last + UP * math.sin(k * 60) * 0.7 + side * math.cos(k * 60) * 0.7
		end, { time = math.min(fx.time, 1.2), width = 0.5, life = 0.3, color = PINK, strip = "ray" })
	end,
	pluckEnd = function(fx)
		pop(fx, fx.at, 1, PINK)
	end,
	humming = function(fx)
		fx:flat("ringThin", { on = fx.part, face = true, size = 5, color = PINK, spin = 90, glow = 1.8, alpha = 0.25 })
		circling(fx, 2, 2.6, 1.6, PINK, 0.8)
		beatOf(fx, function()
			fx:flat("ringThin", { at = fx.part.Position, face = true, size = 6, from = 0.4, time = 0.5, color = AQUA })
		end)
	end,
	leap = function(fx)
		local a, b = fx.data.from, fx.data.target
		local from, to = Paint.where(a), Paint.where(b)
		if from and to then
			wave(fx, from, to, 1.6, 3, PINK, fx.time)
			fx:sound("chime_soft", { at = to, volume = 0.5, pitch = 1.3 })
		end
	end,
	rung = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pop(fx, at, 2.2, PINK)
		rings(fx, at, 5, 3, flatOf(at - fx.caster:GetPivot().Position))
		notes(fx, at, 5)
		fx:voice("hit", { at = at })
	end,
}

-- 3 Drum Skip -----------------------------------------------------------------------------------------------------------------

Sound["Drum Skip"] = {
	boom = function(fx)
		local floor = floorOf(fx.at)
		fx:sound("stomp", { at = floor, volume = 0.8 })
		fx:sound("bell_low", { at = floor, volume = 0.35, pitch = 1.5 })
		rings(fx, floor, fx.radius * 1.2, 3)
		waveRing(fx, floor + UP * 0.3, fx.radius, 0.6, 14, ORANGE)
		fx:flat(
			"pulse",
			{ at = floor + UP * 0.1, size = fx.radius * 3, from = 0.2, time = 0.45, color = PINK, glow = 1.8 }
		)
		fx:figure("drum", { at = floor + UP * 2.4, size = 5, from = 0.5, time = 0.45, color = ORANGE, glow = 2 })
		fx:puff("dust", { at = floor, amount = 6, area = 2, color = GOLD })
		fx:shake(0.15, floor)
	end,
	skin = function(fx)
		local floor, r = floorOf(fx.at), fx.radius
		fx:flat("ringDouble", { at = floor + UP * 0.1, size = r * 2.6, color = ORANGE, glow = 2, alpha = 0.1 })
		fx:flat("pulse", { at = floor, size = r * 1.9, color = PINK, glow = 1.2, alpha = 0.45, spin = 30 })
		fx:every(0.5, nil, function()
			fx:flat("ringThin", { at = floor + UP * 0.1, size = r * 2, from = 0.1, time = 0.5, color = GOLD })
		end)
	end,
	bounce = function(fx)
		local floor = floorOf(fx.at)
		rings(fx, floor, 5, 3, nil, GOLD)
		notes(fx, floor + UP, 5, nil, 18, 3)
		fx:sound("stomp", { at = floor, volume = 0.5, pitch = 1.3 })
	end,
	dash = function(fx)
		fx:rush({ time = 0.42, ghosts = 3, color = PINK, width = 1.8 })
		notes(fx, fx.at, 5, nil, 3, 6)
		fx:sound("leap", { volume = 0.6 })
	end,
}

-- 4 Tripwire String -----------------------------------------------------------------------------------------------------------

Sound["Tripwire String"] = {
	string = function(fx)
		local half = fx.dir:Cross(UP) * fx.radius
		local at = Paint.ground(fx.at) + UP * 1.7
		local a, b = at - half, at + half
		fx:beam(
			a,
			b,
			{ width = 1.1, color = ORANGE, strip = "ray", taper = false, grow = 0.25, wave = 0.05, alpha = 0.15 }
		)
		for _, peg in { a, b } do
			fx:solid({
				at = peg - UP * 1.7,
				size = Vector3.new(0.35, 2.2, 0.35),
				column = true,
				color = WOOD,
				material = M.Wood,
			})
			fx:flat("note", { at = peg + UP * 1.1, face = true, size = 2, color = PINK, glow = 2.2, bob = 0.15 })
		end
		wave(fx, a, b, 1.6, 5, PINK, 0.3)
		-- It hums to itself, so a careful eye can find it.
		fx:every(1, nil, function(i)
			if fx.alive then
				wave(fx, a, b, 1.2, 4, SCALE[i % 5 + 1], 0.3)
			end
		end)
		fx:sound("chime_soft", { at = at, volume = 0.5 })
		fx:onEnd(function(how)
			if how == "twang" then
				for i = 1, 3 do
					fx:after((i - 1) * 0.09, function()
						wave(fx, a, b, 3.6 / i, 4 + i, SCALE[i], 0.12)
					end)
				end
				pop(fx, at, 2, GOLD)
				notes(fx, at, 8)
				fx:voice("hit", { at = at, pitch = 1.2 })
			end
		end)
	end,
	outlined = function(fx)
		bright(fx, fx.target or fx.caster, GOLD)
	end,
}

-- 5 War Drum ------------------------------------------------------------------------------------------------------------------

Sound["War Drum"] = {
	wardrum = function(fx)
		fx:sound("summon", { volume = 0.6 })
		local part = fx.part
		local face = CFrame.Angles(math.rad(70), 0, 0)
		fx:solid({
			on = part,
			cf = face,
			size = Vector3.new(1.4, 0.9, 1.4),
			column = true,
			color = Color3.fromHex("a8263a"),
			material = M.Wood,
			rise = 0.3,
		})
		for _, high in { 0.45, -0.45 } do
			fx:solid({
				on = part,
				cf = face * CFrame.new(0, high, 0),
				size = Vector3.new(1.5, 0.14, 1.5),
				column = true,
				color = GOLD,
				material = M.Metal,
				rise = 0.3,
			})
			fx:solid({
				on = part,
				cf = face * CFrame.new(0, high * 1.14, 0),
				size = Vector3.new(1.3, 0.07, 1.3),
				column = true,
				color = Color3.fromHex("d98a4a"),
				material = M.Fabric,
				rise = 0.3,
			})
		end
		fx:stream("mote", { rate = 5, area = 2.5, color = GOLD })
		fx:light({ on = part, range = 10, color = ORANGE })
		fx:onEnd(function()
			notes(fx, fx.at, 8)
			fx:sound("vanish", { at = fx.at, volume = 0.5 })
		end)
	end,
	boomed = function(fx)
		local caster = Paint.where(fx.caster) or fx.at
		fx:flat("ringDouble", { at = fx.at, face = true, size = 9, from = 0.3, time = 0.4, color = ORANGE, glow = 2 })
		waveRing(fx, floorOf(caster), fx.radius * 0.6, 0.7, 16, ORANGE, 0.3)
		fx:ring({ at = floorOf(caster), from = 2, to = fx.radius, time = 0.5, color = PINK, thick = 0.2 })
		fx:sound("stomp", { at = fx.at, volume = 0.6, pitch = 0.8 })
	end,
	drummed = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:flat("ringThin", { at = floorOf(at), size = 6, from = 0.3, time = 0.45, color = GOLD, glow = 2.2 })
	end,
	onDrum = function(fx)
		pop(fx, Paint.where(fx.target) or fx.at, 1.6, ORANGE)
	end,
}

-- 6 Thrown Voice --------------------------------------------------------------------------------------------------------------

Sound["Thrown Voice"] = {
	wobble = function(fx)
		fx:voice("cast", { volume = 0.6, pitch = 0.9 })
		fx:flat("glow", { on = fx.part, face = true, size = 5, color = PINK, alpha = 0.3 })
		fx:flat("note", { on = fx.part, face = true, size = 4.2, color = ORANGE, glow = 2.4 })
		local part, last = fx.part, fx.at
		fx:ribbon(function(k)
			last = if part.Parent then part.Position else last
			return last + UP * math.sin(k * 34) * 1.1
		end, { time = math.min(fx.time, 1.4), width = 1.3, life = 0.45, color = PINK, strip = "ray" })
	end,
	shout = function(fx)
		boom(fx, fx.at + UP * 1.5, fx.radius, 0.4, PINK)
		-- A mask opens where the voice lands: someone seems to stand there.
		fx:figure(
			"mask",
			{ at = fx.at + UP * 4.5, size = 7, from = 0.3, time = 0.8, color = PINK, glow = 2.2, bob = 0.3 }
		)
		fx:voice("hit", { at = fx.at })
	end,
	-- Friends and foes alike see the little spinning note: that is the tell.
	voice = function(fx)
		local floor = floorOf(fx.at)
		fx:flat("note", { at = floor + UP * 1.2, face = true, size = 2.4, color = PINK, bob = 0.3, glow = 2.2 })
		fx:flat("ringThin", { at = floor, size = 3.4, spin = 200, color = GOLD, glow = 1.6 })
		fx:every(1, nil, function(i)
			for side = -1, 1, 2 do
				local way = round(i, 7, 6 * side)
				wave(fx, floor + UP * 1.4, floor + UP * 2.4 + way, 0.7, 3, SCALE[i % 5 + 1], 0.25)
			end
			fx:flat("ringThin", { at = floor, size = 14, from = 0.15, time = 0.8, color = VIOLET, alpha = 0.3 })
			fx:sound("breath", { at = floor, volume = 0.4 })
		end)
	end,
	armed = function(fx)
		fromVoice(fx)
		fx:sound("ready", { volume = 0.5 })
	end,
}

-- 7 Broken Chord --------------------------------------------------------------------------------------------------------------

local function snapped(i: number): (Fx) -> ()
	return function(fx)
		local at, dir = fx.at + UP * 0.3, flatOf(fx.dir)
		local side = dir:Cross(UP)
		for j = -1, 1 do
			local way = (dir + side * j * 0.42).Unit
			local color = SCALE[(i + j) % 5 + 1]
			local from, to = at + way * 1.5, at + way * fx.radius
			fx:after((j + 1) * 0.03, function()
				fx:beam(from, to, { width = 0.35, time = 0.14, color = color, strip = "ray", grow = 0.04 })
				wave(fx, from, to, 1.3, 4, color, 0.12)
				fx:puff("star", { at = to, amount = 3, color = color, scale = 0.8 })
			end)
		end
		notes(fx, at + dir * fx.radius * 0.7, 3, SCALE[i])
		fx:sound("chime_soft", { at = at, volume = 0.55, pitch = 0.8 + i * 0.22 })
		if i == 3 then
			fx:sound("snap", { at = at, volume = 0.6 })
			fx:shake(0.12, at)
		end
	end
end

Sound["Broken Chord"] = {
	fromVoice = fromVoice,
	string1 = snapped(1),
	string2 = snapped(2),
	string3 = snapped(3),
}

-- 8 Split Shout ---------------------------------------------------------------------------------------------------------------

Sound["Split Shout"] = {
	fromVoice = fromVoice,
	shout = function(fx)
		local dir = flatOf(fx.dir)
		local at = fx.at + UP * 1.4 + dir * 1.4
		fx:voice("hit", { at = at, pitch = 0.85 })
		fx:sound("clap", { at = at, volume = 0.6 })
		-- Three mouths of air, one behind the other, getting wider.
		for i = 1, 4 do
			fx:after((i - 1) * 0.035, function()
				fx:flat(if i % 2 == 0 then "ringDouble" else "ringThin", {
					at = at + dir * fx.radius * i * 0.23,
					dir = dir,
					size = 2 + i * 2.6,
					from = 0.5,
					time = 0.3,
					color = SCALE[i],
					glow = 2.6,
					double = true,
				})
			end)
		end
		local side = dir:Cross(UP)
		for j = -2, 2 do
			local way = (dir + side * j * 0.3 + UP * (j % 2) * 0.12).Unit
			wave(fx, at + way, at + way * fx.radius * 1.1, 0.5, 5, if j % 2 == 0 then WHITE else PINK, 0.1)
		end
		fx:puff("streak", { at = at, amount = 14, dir = dir, spread = 38, color = GOLD, scale = 1.2 })
		notes(fx, at + dir * fx.radius * 0.6, 8, nil, 5, 10)
		fx:shake(0.25, at)
	end,
}

-- 9 Whirling Roarer -----------------------------------------------------------------------------------------------------------

Sound["Whirling Roarer"] = {
	roarer = function(fx)
		local part, r = fx.part, fx.radius * 0.82
		local blade = fx:solid({
			cf = fx.part.CFrame,
			size = Vector3.new(0.7, 0.22, 3),
			color = WOOD,
			material = M.Wood,
		})
		local tip = fx.at
		-- The cord goes faster at first, then hums along; the blade spins round its own length.
		fx:each(nil, function(_, _, age)
			local a = age * 11
			local way = Vector3.new(math.cos(a), 0, math.sin(a))
			tip = part.Position + way * r + UP * (1.6 + math.sin(age * 5) * 0.5)
			if blade and blade.Parent then
				blade.CFrame = CFrame.lookAlong(tip, way) * CFrame.Angles(0, 0, age * 28)
			end
			return nil
		end)
		fx:beam(function()
			return fx:hand()
		end, function()
			return tip
		end, { width = 0.14, color = GOLD, strip = "rope", taper = false })
		for i = 0, 1 do
			fx:ribbon(function()
				return tip + UP * i * 0.5
			end, {
				time = math.min(fx.time, 6),
				width = 0.8 - i * 0.4,
				life = 0.42,
				color = if i == 0 then ORANGE else AQUA,
				strip = "wind",
			})
		end
		fx:every(0.5, nil, function(i)
			waveRing(fx, floorOf(part.Position), fx.radius, 0.45, 18, SCALE[i % 5 + 1], 0.2)
			fx:sound("breath", { at = part.Position, volume = 0.35, pitch = 1.4 })
		end)
		fx:hum(nil, 0.5)
	end,
	swat = function(fx)
		pop(fx, fx.at, 1.2, ORANGE)
		fx:sound("clap", { at = fx.at, volume = 0.5 })
	end,
}

-- 10 Paean --------------------------------------------------------------------------------------------------------------------

local function sung(fx: Fx)
	local at = Paint.where(fx.target) or fx.at
	fx:flat("ringThin", { at = floorOf(at), size = 6, from = 0.2, time = 0.6, color = GOLD, glow = 2 })
	notes(fx, at, 4, GOLD, 9, 3)
	fx:puff("mote", { at = at, amount = 5, area = 1.4, color = GOLD, dir = UP, spread = 20 })
	fx:sound("chime_soft", { at = at, volume = 0.45 })
end

Sound["Paean"] = {
	-- Five lines of a stave, sagging like a banner, with notes that walk along them.
	staff = function(fx)
		local a, b = fx.data.a, fx.data.b
		local function ends(high: number): (() -> Vector3?, () -> Vector3?)
			return function()
				local at = a()
				return if at then at + UP * high else nil
			end, function()
				local at = b()
				return if at then at + UP * high else nil
			end
		end
		for i = -2, 2 do
			local p, q = ends(0.4 + i * 0.36)
			fx:beam(p, q, {
				width = 0.13,
				color = if i == 0 then WHITE else GOLD,
				strip = "ray",
				taper = false,
				wave = 0.5,
				sag = -0.8,
				grow = 0.3,
			})
		end
		fx:every(0.3, nil, function(i)
			local from, to = a(), b()
			if from and to then
				local color = SCALE[i % 5 + 1]
				fx:flat("note", {
					at = from:Lerp(to, (i * 0.17) % 1) + UP * (0.7 + (i % 5) * 0.36),
					face = true,
					size = 1.3,
					time = 0.9,
					color = color,
					glow = 2.2,
				})
			end
		end)
		fx:voice("cast", { volume = 0.7 })
		fx:hum(nil, 0.4)
	end,
	sung = sung,
	alone = function(fx)
		sung(fx)
		fx:every(1, math.floor(fx.time), function()
			sung(fx)
		end)
	end,
	cut = function(fx)
		pop(fx, fx.at, 2, AQUA)
		notes(fx, fx.at, 10, nil, 3)
		fx:sound("snap", { at = fx.at, volume = 0.7 })
	end,
}

-- 11 Hush ---------------------------------------------------------------------------------------------------------------------

Sound["Hush"] = {
	hush = function(fx)
		local floor = floorOf(fx.at)
		-- The rings run backwards: sound goes in, none comes out.
		for i = 1, 4 do
			fx:after(i * 0.06, function()
				fx:ring({ at = floor + UP * i * 0.9, from = 13 - i, to = 2.6, time = 0.32, color = AQUA, thick = 0.12 })
			end)
		end
		fx:puff("mote", { at = fx.at, amount = 18, area = 11, inward = true, color = WHITE })
		fx:dome({ at = floor, from = 12, to = 13, time = math.max(fx.time, 0.5), color = AQUA, glass = true })
		fx:sound("breath", { volume = 0.6 })
		if fx.mine then
			fx:tint(Color3.fromHex("c9d4e2"), 0.35)
		end
	end,
	fallen = function(fx)
		fx:flutter("note", { at = fx.at, amount = 9, size = 1, speed = 3, up = 2, fall = 16, time = 1.2, color = AQUA })
		fx:flat("ringBroken", { at = fx.at, face = true, size = 5, time = 0.4, color = WHITE, glow = 2 })
		fx:sound("glass_small", { at = fx.at, volume = 0.5 })
	end,
	muted = function(fx)
		fx:every(0.25, 4, function()
			local at = Paint.where(fx.target)
			if at then
				fx:flutter(
					"note",
					{ at = at + UP * 1.5, amount = 2, size = 0.9, speed = 3, up = 1, fall = 14, color = AQUA }
				)
			end
		end)
	end,
}

-- 12 Lullaby ------------------------------------------------------------------------------------------------------------------

Sound["Lullaby"] = {
	lullaby = function(fx)
		local part, r = fx.part, fx.radius
		fx:voice("loop", { volume = 0.5 })
		fx:flat("ringSoft", { on = part, offset = UP * -2.7, size = r * 2, color = NIGHT, glow = 1.4, alpha = 0.35 })
		fx:flat("ringThin", { on = part, offset = UP * -2.6, size = r * 2, color = AQUA, spin = 12, glow = 1.6 })
		for i = 1, 3 do
			fx:flat("moon", {
				on = part,
				offset = round(i, 3, r * 0.62) + UP * 5,
				face = true,
				size = 2,
				color = Color3.fromHex("fff2c8"),
				bob = 0.6,
				glow = 1.8,
			})
		end
		-- Notes that fall like feathers.
		fx:every(0.22, nil, function(i)
			local at = part.Position + round(i * 5, 13, r * (0.3 + (i % 4) * 0.2)) + UP * 6
			fx:flutter("note", {
				at = at,
				amount = 1,
				size = 1.3,
				speed = 1.5,
				up = -1,
				fall = 1.5,
				swirl = 0.4,
				time = 2,
				color = if i % 2 == 0 then AQUA else VIOLET,
			})
		end)
		beatOf(fx, function()
			waveRing(fx, floorOf(part.Position), r * 0.6, 1.1, 5, AQUA, 0.7)
		end)
	end,
	nod = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:flat("moon", { at = at + UP * 3, face = true, size = 1.3, time = 0.7, color = AQUA })
	end,
	sleep = function(fx)
		fx:flat("moon", { on = fx.part, offset = UP * 4, face = true, size = 2.2, color = GOLD, bob = 0.4, glow = 2 })
		fx:flat("ringSoft", { on = fx.part, offset = UP * -2.7, size = 6, color = AQUA, alpha = 0.3 })
		fx:every(0.5, nil, function()
			fx:flutter(
				"note",
				{ at = fx.part.Position + UP * 2.4, amount = 1, size = 0.9, speed = 1, up = 3, fall = 0, color = AQUA }
			)
		end)
	end,
}

-- 13 Bronze Bell --------------------------------------------------------------------------------------------------------------

-- A temple bell made of rounds: crown, shoulder, body, lip. It is glass-thin at the front so the singer stays in sight.
local function bellOf(fx: Fx, on: BasePart)
	local shape = { { 4.6, 2.2, 0.5 }, { 4.1, 3.6, 0.7 }, { 1.2, 4.9, 3.6 }, { -1.4, 5.6, 1.8 }, { -2.5, 6.3, 0.5 } }
	for i, one in shape do
		fx:solid({
			on = on,
			cf = CFrame.new(0, one[1], 0),
			size = Vector3.new(one[2] * 1.12, one[3], one[2] * 1.12),
			column = true,
			color = if i == 1 or i == 5 then GOLD else BRONZE,
			material = if i == 1 or i == 5 then M.Metal else M.Glass,
			alpha = if i == 1 or i == 5 then 0.15 else 0.62,
			rise = 0.12,
			sink = 0.3,
		})
	end
end

local function toll(fx: Fx)
	local floor = floorOf(fx.at)
	rings(fx, floor, fx.radius, 4, nil, GOLD)
	waveRing(fx, floor + UP * 2, fx.radius * 0.7, 0.8, 10, ORANGE)
	fx:ring({ at = floor + UP * 2, from = 3, to = fx.radius, time = 0.4, color = GOLD, thick = 0.5 })
	notes(fx, fx.at + UP * 2, 5, GOLD, 8, 14)
	fx:sound("bell_low", { at = fx.at, volume = 0.8 })
	fx:shake(0.25, fx.at)
end

Sound["Bronze Bell"] = {
	drop = function(fx)
		local floor = floorOf(fx.at)
		fx:puff("dust", { at = floor, amount = 14, area = 4, color = GOLD, scale = 1.2 })
		rings(fx, floor, fx.radius * 1.2, 3, nil, GOLD)
		fx:mark("crack", { at = floor, size = 12, time = 2, color = BRONZE })
		fx:sound("bell_low", { at = floor, volume = 0.9, pitch = 0.85 })
		fx:shake(0.4, floor)
	end,
	bell = function(fx)
		bellOf(fx, fx.part)
		fx:flat("markRunes", { on = fx.part, offset = UP * -2.8, size = 10, color = GOLD, spin = 25, glow = 1.6 })
		fx:light({ on = fx.part, range = 14, color = GOLD })
		beatOf(fx, function()
			fx:flat("ringThin", { at = floorOf(fx.part.Position), size = 15, from = 0.4, time = 0.7, color = GOLD })
		end)
		fx:onEnd(function()
			fx:puff("star", { at = fx.at + UP * 2, amount = 12, color = GOLD })
		end)
	end,
	toll = toll,
}

-- 14 Watchman's Horn ----------------------------------------------------------------------------------------------------------

Sound["Watchman's Horn"] = {
	fromVoice = fromVoice,
	horn = function(fx)
		local floor = floorOf(fx.at)
		fx:voice("big", { at = fx.at, volume = 0.8, pitch = 0.8 })
		fx:every(0.16, 4, function(i)
			fx:ring({
				at = floor + UP * (0.4 + i * 0.5),
				from = 2,
				to = fx.radius * (1.1 - i * 0.1),
				time = 0.75,
				color = if i % 2 == 0 then ORANGE else GOLD,
				thick = 0.8,
			})
			waveRing(fx, floor + UP * 0.3, 3 + i * 5, 0.5 + i * 0.2, 14, GOLD, 0.2)
		end)
		fx:puff("mote", { at = floor, amount = 24, area = fx.radius * 0.7, color = GOLD, dir = UP, spread = 15 })
		local ahead = flatOf(fx.caster:GetPivot().LookVector)
		fx:flat("ringDouble", {
			at = fx.at + UP * 2.4 + ahead * 3,
			dir = ahead,
			size = 6,
			from = 0.2,
			time = 0.5,
			color = GOLD,
			double = true,
		})
		fx:light({ range = 26, color = GOLD })
		fx:shake(0.3, fx.at)
	end,
	firm = function(fx)
		local target = fx.target or fx.caster
		bright(fx, target, GOLD, 0.8)
		fx:flat("ringDouble", { on = fx.part, offset = UP * -2.7, size = 6, color = GOLD, glow = 1.8, spin = 20 })
		fx:flat("shard", { on = fx.part, offset = UP * 4.4, face = true, size = 1, color = GOLD, bob = 0.2 })
	end,
	called = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pop(fx, at, 1.4, GOLD)
	end,
	outlined = function(fx)
		bright(fx, fx.target or fx.caster, ORANGE)
	end,
}

-- 15 Little Orchestra ---------------------------------------------------------------------------------------------------------

local function player(picture: string, color: Color3): (Fx) -> ()
	return function(fx)
		local part = fx.part
		fx:figure(picture, { on = part, size = 3.4, color = color, bob = 0.3, glow = 1.9 })
		fx:flat("glow", { on = part, face = true, size = 4.6, color = color, glow = 1, alpha = 0.55 })
		fx:flat("ringThin", { on = part, offset = UP * -1.1, size = 3, color = color, spin = 60, glow = 1.6 })
		fx:every(1, nil, function(i)
			fx:flutter(
				"note",
				{ at = part.Position + UP, amount = 1, size = 1, speed = 2, up = 5, fall = 2, color = SCALE[i % 5 + 1] }
			)
		end)
		fx:puff("star", { at = fx.at, amount = 8, color = color })
		fx:sound("summon", { at = fx.at, volume = 0.35 })
		fx:onEnd(function()
			notes(fx, fx.at, 5, color)
		end)
	end
end

local function wings(fx: Fx)
	for side = -1, 1, 2 do
		fx:flat("feather", {
			on = fx.part,
			offset = Vector3.new(0, 0.9, 0) + fx.caster:GetPivot().RightVector * side * 1.4,
			face = true,
			size = 1.8,
			turn = side * 50,
			color = WHITE,
			bob = 0.5,
		})
	end
end

Sound["Little Orchestra"] = {
	lute = player("lute", GOLD),
	drum = player("drum", PINK),
	flute = function(fx)
		player("bird", AQUA)(fx)
		wings(fx)
		fx:solid({
			on = fx.part,
			cf = CFrame.new(0, -0.9, 0) * CFrame.Angles(0, 0, math.rad(75)),
			size = Vector3.new(0.28, 2.6, 0.28),
			column = true,
			color = GOLD,
			material = M.Metal,
		})
	end,
	play = function(fx)
		fx:flat("ringThin", { at = fx.at, face = true, size = 5, from = 0.3, time = 0.4, color = GOLD, glow = 2 })
	end,
	note = function(fx)
		fx:flat("note", { on = fx.part, face = true, size = 1.6, color = GOLD, glow = 2.4 })
		local part, last = fx.part, fx.at
		fx:ribbon(function(k)
			last = if part.Parent then part.Position else last
			return last + UP * math.sin(k * 40) * 0.4
		end, { time = math.min(fx.time, 1.5), width = 0.4, life = 0.25, color = GOLD, strip = "ray" })
		fx:sound("chime_soft", { volume = 0.35, pitch = 0.9 + (fx.id % 5) * 0.12 })
	end,
	noteEnd = function(fx)
		pop(fx, fx.at, 1, GOLD)
	end,
	beatShield = function(fx)
		fx:flat("ringDouble", { on = fx.part, offset = UP * -2.7, size = 6, color = PINK, glow = 1.7, spin = 30 })
	end,
	tune = function(fx)
		local to, from = Paint.where(fx.target), fx.data.from
		if to and from then
			wave(fx, from, to, 1.2, 3, AQUA, fx.time)
		end
	end,
	sung = sung,
}

-- 16 Seventh Blast ------------------------------------------------------------------------------------------------------------

Sound["Seventh Blast"] = {
	-- A walked ring: the wall that will fall is already drawn, faint and tall.
	march = function(fx)
		local part, r = fx.part, fx.radius
		fx:flat("ringDouble", { on = part, offset = UP * -2.7, size = r * 2.05, color = GOLD, glow = 1.7, spin = 14 })
		fx:flat(
			"markRunes",
			{ on = part, offset = UP * -2.75, size = r * 1.5, color = ORANGE, glow = 1.1, alpha = 0.35, spin = -10 }
		)
		fx:hum(nil, 0.4)
	end,
	blast = function(fx)
		local i, r = fx.data.amount or 1, fx.radius
		local floor = floorOf(fx.at)
		local spot = floor + round(i, 6, r)
		local color = SCALE[(i - 1) % 5 + 1]
		fx:pillar({ at = spot, tall = 9 + i, width = 1.3, time = 3.2 - i * 0.42, color = color, strip = "ray" })
		fx:flat(
			"note",
			{ at = spot + UP * 4, face = true, size = 2.4, time = 3.2 - i * 0.42, color = color, glow = 2.4 }
		)
		fx:flat("ringThin", { at = floor, size = r * 2, from = 0.75, time = 0.5, color = color, glow = 2 })
		fx:sound("chime_soft", { at = spot, volume = 0.5, pitch = 0.7 + i * 0.1 })
	end,
	seventh = function(fx)
		local r, floor = fx.radius, floorOf(fx.at)
		-- Walls of air lean in and break on the middle.
		for i = 1, 6 do
			local way = round(i, 6, 1, 0.5)
			local side = way:Cross(UP)
			local color = SCALE[(i - 1) % 5 + 1]
			fx:ribbon(function(k)
				local fall = k * k
				return floor + way * r * (1 - 0.75 * fall) + UP * (9 * (1 - fall) + 0.6) + side * math.sin(k * 9) * 1.4
			end, { time = 0.24, width = 3.4, life = 0.3, color = color, strip = "wind" })
		end
		fx:impact()
		fx:after(0.2, function()
			boom(fx, floor + UP * 2, r, 1, GOLD)
			fx:mark("crack", { at = floor, size = r * 1.6, time = 3, color = BRONZE })
			fx:shatter({
				at = floor + UP,
				amount = 9,
				size = 1.3,
				speed = 30,
				material = M.Slate,
				color = Color3.fromHex("8b7d74"),
			})
			fx:shake(0.55, floor)
		end)
		fx:voice("big", { at = floor })
		fx:sound("rumble", { at = floor, volume = 0.6 })
	end,
}

-- 17 Dance Fever --------------------------------------------------------------------------------------------------------------

-- Every second square of a board, the other half on the next beat.
local function squares(fx: Fx, at: Vector3, radius: number, odd: number, time: number)
	local size = radius / 2.6
	for x = -2, 2 do
		for z = -2, 2 do
			if (x + z) % 2 == odd and x * x + z * z <= 6 then
				local spot = at + Vector3.new(x, 0, z) * size
				fx:solid({
					cf = CFrame.new(spot),
					size = Vector3.new(size * 0.92, 0.06, size * 0.92),
					color = SCALE[(x * 2 + z + 10) % 5 + 1],
					material = M.Neon,
					alpha = 0.45,
					time = time,
					rise = 0.08,
					sink = 0.35,
				})
			end
		end
	end
end

Sound["Dance Fever"] = {
	fromVoice = fromVoice,
	floor = function(fx)
		local floor, r = floorOf(fx.at), fx.radius
		fx:flat("ringDouble", { at = floor, size = r * 2.1, color = PINK, glow = 2, spin = 25 })
		fx:every(0.5, nil, function(i)
			squares(fx, floor, r, i % 2, 0.42)
		end)
		-- Lights that swing over the floor.
		for i = 1, 4 do
			local from = floor + round(i, 4, r * 0.9) + UP * 13
			fx:beam(from, function()
				local a = os.clock() * 2 + i * 1.6
				return floor + Vector3.new(math.cos(a), 0, math.sin(a * 1.3)) * r * 0.7
			end, { width = 1.6, color = SCALE[i], strip = "ray", alpha = 0.45, taper = false })
		end
		fx:stream("mote", { rate = 14, area = r * 0.8, color = GOLD, height = 6 })
		fx:light({ on = fx.part, range = r + 8, color = PINK })
		fx:voice("cast", { volume = 0.7 })
		fx:hum(nil, 0.5)
	end,
	dancing = function(fx)
		circling(fx, 2, 2.6, 2.6, nil, 1)
	end,
	step = function(fx)
		local floor = floorOf(fx.at)
		rings(fx, floor, fx.radius, 2)
		notes(fx, floor + UP * 2, 5, nil, 10, 12)
		fx:sound("clap", { at = floor, volume = 0.6 })
	end,
	stung = function(fx)
		pop(fx, Paint.where(fx.target) or fx.at, 1.4, PINK)
	end,
}

-- 18 Fighting Rhythm ----------------------------------------------------------------------------------------------------------

Sound["Fighting Rhythm"] = {
	-- A ring of musicians made of light, small and low, out of the way of the fight.
	rhythm = function(fx)
		local part = fx.part
		local crowd = { "man", "drum", "man", "lute", "man", "drum" }
		for i, picture in crowd do
			fx:figure(picture, {
				on = part,
				offset = round(i, #crowd, 8) + UP * -1.3,
				size = 2.6,
				color = SCALE[i % 5 + 1],
				alpha = 0.4,
				bob = 0.35,
				glow = 1.6,
			})
		end
		fx:flat("ringThin", { on = part, offset = UP * -2.75, size = 16, color = GOLD, spin = 20, glow = 1.5 })
		beatOf(fx, function()
			fx:flat("ringThin", { at = floorOf(part.Position), size = 16, from = 0.3, time = 0.5, color = PINK })
			fx:sound("clap", { at = part.Position, volume = 0.3 })
		end)
	end,
	sweep = function(fx)
		local at = floorOf(fx.caster:GetPivot().Position)
		fx:slash({
			at = at + UP * 0.8,
			radius = fx.radius,
			arc = 300,
			tilt = 8,
			width = 1.5,
			color = ORANGE,
			strip = "ribbon",
		})
		waveRing(fx, at, fx.radius, 0.5, 9, GOLD, 0.2)
		fx:sound("dash", { volume = 0.5 })
	end,
	flip = function(fx)
		local pivot = fx.caster:GetPivot()
		fx:slash({
			at = pivot.Position,
			dir = pivot.LookVector,
			radius = 6,
			arc = 200,
			tilt = 82,
			width = 1.5,
			color = AQUA,
			strip = "ribbon",
		})
		notes(fx, fx.at + UP, 5, AQUA, 14)
		fx:sound("clap", { at = fx.at, volume = 0.6 })
	end,
	kick = function(fx)
		local pivot = fx.caster:GetPivot()
		for i = 0, 1 do
			fx:slash({
				at = pivot.Position + UP * (0.4 + i * 0.7),
				dir = pivot.LookVector,
				radius = fx.radius - i * 1.5,
				arc = 260,
				tilt = 28,
				back = i == 1,
				width = 1.9 - i * 0.6,
				color = if i == 0 then PINK else GOLD,
				strip = "ribbon",
			})
		end
		boom(fx, fx.at, fx.radius, 0.5, PINK)
		fx:voice("hit", { at = fx.at })
	end,
}

-- 19 Sung Into the Marsh ------------------------------------------------------------------------------------------------------

local MOSS = Color3.fromHex("4fae8f")

Sound["Sung Into the Marsh"] = {
	marsh = function(fx)
		local floor, r = floorOf(fx.at), fx.radius
		fx:flat(
			"ringSoft",
			{ at = floor, size = r * 2.1, color = Color3.fromHex("1f5a58"), glow = 0.8, alpha = 0.15, fadeIn = 0.8 }
		)
		fx:flat(
			"markRipple",
			{ at = floor + UP * 0.05, size = r * 1.8, color = MOSS, glow = 1.6, spin = 8, fadeIn = 0.6 }
		)
		fx:flat("markRunes", { on = fx.caster, offset = UP * -2.7, size = 8, color = GOLD, glow = 2, spin = 40 })
		fx:every(0.18, nil, function(i)
			local spot = floor + round(i * 5, 17, r * (0.25 + (i % 5) * 0.16))
			fx:flat("ringThin", { at = spot + UP * 0.05, size = 4, from = 0.1, time = 0.9, color = AQUA, alpha = 0.2 })
			if i % 2 == 0 then
				fx:flutter(
					"bubble",
					{ at = spot, amount = 2, size = 0.7, speed = 1, up = 4, fall = 1, time = 1.2, color = MOSS }
				)
			else
				fx:flutter(
					"note",
					{ at = spot, amount = 1, size = 1.1, speed = 1, up = 4, fall = 1, time = 1.6, color = GOLD }
				)
			end
		end)
		-- The song itself runs out from the singer in slow waves.
		beatOf(fx, function(i)
			waveRing(fx, floor + UP * 0.3, r * 0.4, 0.9, 6, GOLD, 0.5)
			waveRing(fx, floor + UP * 0.3, r * 0.8, 1.3, 9, SCALE[i % 5 + 1], 0.7)
		end)
		fx:stream("mist", { rate = 8, area = r * 0.8, color = MOSS, scale = 1.2 })
		fx:voice("loop", { volume = 0.5 })
	end,
	choked = function(fx)
		notes(fx, fx.at + UP * 2, 6, NIGHT, 2, 4)
		fx:sound("denied", { at = fx.at, volume = 0.5 })
	end,
	lift = function(fx)
		local floor, r = floorOf(fx.at), fx.radius
		for i = 1, 6 do
			local spot = floor + round(i, 6, r * 0.55)
			fx:ribbon(function(k)
				return spot + UP * k * 11 + round(k * 3, 3, 1.2, i)
			end, { time = 0.35, width = 1.8, life = 0.35, color = MOSS, strip = "water", ease = true })
		end
		boom(fx, floor + UP * 1.5, r, 0.8, GOLD)
		fx:puff("drop", { at = floor, amount = 24, area = r * 0.7, color = AQUA, dir = UP, spread = 25, scale = 1.3 })
		fx:voice("big", { at = floor, pitch = 1.1 })
		fx:sound("splash_small", { at = floor, volume = 0.7 })
	end,
}

-- 20 The Conductor ------------------------------------------------------------------------------------------------------------

Sound["The Conductor"] = {
	podium = function(fx)
		local part = fx.part
		fx:flat("ringDouble", { on = part, offset = UP * -2.7, size = 9, color = GOLD, glow = 2, spin = -18 })
		-- The baton draws the four strokes of the bar in the air.
		fx:ribbon(function(k)
			local a = k * TAU * fx.time * 0.5
			local pivot = fx.caster:GetPivot()
			return (pivot * CFrame.new(math.sin(a) * 2.6 + 1, 2.4 + math.sin(a * 2) * 1.2, -2.6)).Position
		end, { time = math.min(fx.time, 9), width = 0.4, life = 0.7, color = WHITE, tail = GOLD, strip = "ray" })
		for i = 1, 5 do
			fx:flat("note", {
				on = part,
				offset = round(i, 5, 5.5) + UP * 3.4,
				face = true,
				size = 1.4,
				color = SCALE[i],
				bob = 0.5,
				glow = 2,
			})
		end
		if fx.mine then
			fx:tint(Color3.fromHex("8f86c4"), 0.4)
		end
		fx:voice("big", { volume = 0.7 })
		fx:hum(nil, 0.4)
	end,
	spot = function(fx)
		local floor, color = floorOf(fx.at), SCALE[((fx.data.amount or 1) - 1) % 5 + 1]
		fx:beam(
			floor + UP * 26,
			floor,
			{ width = 6, time = 1.7, color = color, strip = "ray", alpha = 0.45, taper = false }
		)
		fx:flat("glow", { at = floor, size = 11, time = 1.6, color = color, glow = 1.6, alpha = 0.3 })
		fx:flat("ringDouble", { at = floor, size = 9, from = 1.3, time = 1.1, color = WHITE, glow = 2 })
		fx:flat("note", { at = floor + UP * 4, face = true, size = 3, time = 1.2, color = color, glow = 2.4 })
		fx:sound("tick", { at = floor, volume = 0.6 })
	end,
	replay = function(fx)
		boom(fx, fx.at + UP * 2, 7, 0.3, GOLD)
	end,
}

-- What all of them share ------------------------------------------------------------------------------------------------------

for name, looks in Sound do
	looks.none = function() end
	if name ~= "Sound" and not looks.hit then
		looks.hit = function(fx)
			pop(fx, Paint.where(fx.target) or fx.at, 1.3)
			fx:voice("hit", { at = fx.at, volume = 0.6 })
		end
	end
end

return Sound
