--!strict
-- How each Poison ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
local Paint = require(script.Parent.Parent.Paint)

local Poison: { [string]: { [string]: (Paint.Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local CORE = Color3.fromHex("dcff7a")
local ACID = Color3.fromHex("a6e03a")
local OLIVE = Color3.fromHex("7c8f34")
local SWAMP = Color3.fromHex("2f4a1f")
local VIOLET = Color3.fromHex("6b35a3")
local NIGHT = Color3.fromHex("2a1440")
local ORCHID = Color3.fromHex("d66bff")
local FOG = Color3.fromHex("b3a24a")
local AMBER = Color3.fromHex("ffb02e")
local YELLOW = Color3.fromHex("ffd91f")
local BLUE = Color3.fromHex("2a5bff")
local GOLD = Color3.fromHex("ffd97a")
local HORN = Color3.fromHex("c79a5b")
local CLAY = Color3.fromHex("a4552f")
local BLACK = Color3.fromHex("120d16")
local WHITE = Color3.fromHex("ffffff")

-- What a tell said about a caster that a lasting look needs later.
local drifts: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
local prints: { [Model]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
local necks: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Point `i` of `amount` on a level circle.
local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
end

-- The same look with its white heart painted over, for things that are matter and not light.
local function plain(fx: Paint.Fx, color: Color3): Paint.Fx
	local palette = setmetatable({ core = color }, { __index = fx.c })
	return setmetatable({ c = palette }, { __index = fx }) :: any
end

-- Slow drops, and bubbles that climb out of them.
local function seep(fx: Paint.Fx, at: Vector3, amount: number, color: Color3?)
	fx:puff("drop", { at = at, amount = amount, color = color or ACID, speed = { 2, 7 }, area = 0.8 })
	fx:puff("mote", { at = at, amount = math.ceil(amount / 2), color = ORCHID, speed = { 0.5, 2 }, area = 1 })
end

local function bubbles(fx: Paint.Fx, at: Vector3, amount: number, color: Color3?)
	fx:flutter("bubble", {
		at = at,
		amount = amount,
		speed = 2,
		up = 4,
		fall = -3,
		size = 0.7,
		swirl = 0.3,
		time = 1.3,
		color = color or ACID,
	})
end

-- What follows a thrown thing.
local function trail(fx: Paint.Fx, width: number, color: Color3, strip: string, life: number)
	local part, last = fx.part, fx.part.Position
	fx:ribbon(function()
		if part.Parent then
			last = part.Position
		end
		return last
	end, { time = math.min(fx.time, 6), width = width, life = life, color = color, strip = strip, core = false })
end

-- An unseen part that follows a path, for pictures to ride on.
local function rider(fx: Paint.Fx, time: number, path: (age: number) -> Vector3): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency, part.Size = 1, Vector3.one * 0.2
	part.Position = path(0)
	part.Parent = workspace.CurrentCamera
	fx:each(time, function(_, _, age): boolean?
		part.Position = path(age)
		return fx.lasting and not fx.alive
	end, function()
		part:Destroy()
	end)
	return part
end

local function where(place: Paint.Place, other: Vector3): Vector3
	return Paint.where(place) or other
end

-- Poison going in: no bang, a dark ring that sinks and a drop.
local function soak(fx: Paint.Fx)
	fx:puff("mist", { amount = 2, color = VIOLET, scale = 0.6 })
	fx:puff("mote", { amount = 4, color = ACID, speed = { 1, 4 } })
	fx:sound("splash_small", { volume = 0.12, pitch = 0.7 })
end

-- A held breath of green in the hand.
local function palm(volume: number, pitch: number): (Paint.Fx) -> ()
	return function(fx)
		fx:voice("cast", { volume = volume, pitch = pitch })
		fx:puff("mist", { at = fx:hand(1), amount = 3, color = VIOLET, scale = 0.5 })
		fx:puff("mote", { at = fx:hand(1), amount = 6, color = ACID, speed = { 0.5, 3 } })
	end
end

-- A sting of light where someone touched the wrong skin.
local function sting(fx: Paint.Fx)
	if fx.target then
		fx:aura({ target = fx.target, time = 0.5, color = YELLOW, fill = 0.5 })
	end
	fx:puff("ember", { amount = 7, color = YELLOW })
	seep(fx, fx.at, 6)
	fx:sound("snap", { volume = 0.35, pitch = 1.3 })
	fx:voice("hit", { volume = 0.5 })
end

Poison["Reed Dart"] = {
	-- Almost nothing: a breath through a reed.
	cast = function(fx)
		fx:sound("breath", { volume = 0.35, pitch = 1.8 })
		fx:gather({ at = fx:hand(), radius = 2.4, time = 0.16, color = ORCHID, puff = "mote" })
		-- The reed itself, for a blink.
		fx:beam(
			fx:hand(),
			fx:hand() + fx.dir * 4.5,
			{ width = 0.5, time = 0.3, color = HORN, taper = false, grow = 0.02 }
		)
		fx:puff("mist", {
			at = fx.caster:GetPivot().Position + fx.dir * 3 + UP * 1.5,
			amount = 2,
			color = CORE,
			scale = 0.4,
			dir = fx.dir,
		})
	end,
	dart = function(fx)
		trail(fx, 1.1, VIOLET, "smoke", 0.5)
		trail(fx, 0.55, ACID, "thread", 0.45)
		fx:solid({
			on = fx.part,
			size = Vector3.one * 0.6,
			round = true,
			color = ACID,
			material = M.Glass,
			rise = 0.02,
		})
		fx:flat("feather", { on = fx.part, face = true, size = 2.2, turn = 60, color = ORCHID, glow = 1.2 })
		fx:stream("drop", { on = fx.part, rate = 18, color = ACID, scale = 0.6, speed = { 0, 1 } })
	end,
	dartEnd = function(fx)
		-- The bead opens under the skin: a violet flower with a green heart.
		fx:flat("impactInk", { face = true, size = 6, from = 0.2, time = 0.45, color = VIOLET, glow = 1.4 })
		fx:flat("glow", { face = true, size = 3, time = 0.35, color = ACID, glow = 1.6 })
		fx:ring({ from = 0.2, to = 3.2, time = 0.45, color = ORCHID, thick = 0.2 })
		seep(fx, fx.at, 6)
		fx:sound("tick", { volume = 0.5, pitch = 0.7 })
	end,
}

-- A sweep of rough leaves; the marks it leaves keep glowing.
local function slapSweep(back: boolean): (Paint.Fx) -> ()
	return function(fx)
		fx:sound("clap", { volume = 0.6, pitch = if back then 1.15 else 0.95 })
		fx:voice("cast", { volume = 0.5 })
		fx:slash({
			radius = 7,
			arc = 150,
			tilt = 30,
			back = back,
			time = 0.12,
			width = 1.7,
			life = 0.22,
			strip = "vine",
			color = OLIVE:Lerp(ACID, 0.5),
		})
		fx:slash({
			at = fx.at + UP * 0.4,
			radius = 6.2,
			arc = 140,
			tilt = 30,
			back = back,
			time = 0.12,
			width = 0.5,
			life = 0.34,
			color = ACID,
		})
		fx:flutter("leaf", { at = fx.at + fx.dir * 5, amount = 4, speed = 10, up = 5, size = 0.7, color = OLIVE })
	end
end

Poison["Nettle Slap"] = {
	cast = function(fx)
		fx:spiral({
			at = fx:hand(1),
			from = 0.5,
			to = 0.8,
			up = 1.6,
			turns = 2,
			axis = fx.dir,
			time = 0.16,
			width = 0.3,
			life = 0.2,
			strip = "vine",
			color = OLIVE,
		})
	end,
	slap = slapSweep(false),
	slapback = slapSweep(true),
	hit = function(fx)
		fx:strike({ size = 1.8, puff = "mote" })
		if fx.target then
			for i = 1, 5 do
				local off = round(i, 5, 1.1) + UP * (0.5 * (i % 3) - 0.3)
				fx:flat("glow", {
					on = fx.target,
					offset = off,
					face = true,
					size = 0.55,
					time = 1.4,
					color = if i % 2 == 0 then ORCHID else ACID,
					glow = 2,
				})
			end
		end
	end,
	awake = function(fx)
		if fx.target then
			fx:aura({ target = fx.target, time = 0.6, color = ACID })
			fx:flat(
				"star",
				{ on = fx.target, offset = UP * 3.4, face = true, size = 1.8, time = 0.5, color = CORE, spin = 200 }
			)
			fx:sound("buff", { volume = 0.5, pitch = 1.3 })
		end
	end,
}

Poison["Puffball Patch"] = {
	cast = palm(0.4, 0.9),
	puffball = function(fx)
		local at = fx.at
		fx:sound("trap_set", { volume = 0.35 })
		fx:mark("poison", { at = at, size = 5, color = OLIVE, alpha = 0.35 })
		for i = 1, 3 do
			local wide = 1 + 0.55 * i
			fx:solid({
				cf = CFrame.new(at + round(i, 3, 1.2, at.X) + UP * wide * 0.4),
				size = Vector3.one * wide,
				round = true,
				color = CORE:Lerp(HORN, 0.15 * i),
				material = M.Sand,
				rise = 0.4,
			})
		end
		fx:every(1.8, nil, function()
			bubbles(fx, at + UP * 1.6, 1, OLIVE)
		end)
	end,
	spores = function(fx)
		fx:sound("breath", { volume = 0.6, pitch = 0.7 })
		fx:sound("trap_go", { volume = 0.35 })
		fx:puff("mist", { at = fx.at + UP, amount = 14, color = OLIVE, scale = 1.8, speed = { 6, 14 } })
		fx:puff("mote", { at = fx.at + UP, amount = 14, color = ACID, speed = { 5, 14 } })
		fx:stream("mist", {
			at = fx.at + UP * 1.5,
			rate = 9,
			area = fx.radius * 0.7,
			color = OLIVE,
			scale = 1.5,
			speed = { 0.4, 1.5 },
		})
		fx:flat("ringSoft", { size = fx.radius * 2.2, at = fx.at + UP * 0.2, color = VIOLET, alpha = 0.3, glow = 1.2 })
	end,
}

Poison["Frog Leap"] = {
	skin = function(fx)
		fx:aura({ target = fx.caster, color = YELLOW, edge = BLUE, fill = 0.75, line = 0, pulse = 6 })
		fx:stream("drop", { on = fx.part, rate = 14, area = 1, color = BLUE, scale = 0.8 })
	end,
	leap = function(fx)
		local body = fx.caster
		local foot = Paint.ground(fx.at)
		fx:voice("cast", { pitch = 1.2 })
		fx:sound("leap")
		fx:puff("drop", { at = foot, amount = 12, color = ACID, speed = { 6, 14 } })
		fx:ring({ at = foot, from = 1, to = 5, time = 0.35, color = BLUE, thick = 0.2 })
		fx:rush({ of = body, time = fx.time, color = YELLOW, width = 0.8, ghosts = 0 })
		-- Wet prints where the leap began and where it ends.
		local function print(at: Vector3)
			for side = -1, 1, 2 do
				fx:flat("figureFrog", {
					at = at + round(side, 2, 0.9) + UP * 0.12,
					size = 1.7,
					time = 2.2,
					color = if side > 0 then YELLOW else BLUE,
					glow = 1.6,
				})
			end
		end
		print(foot)
		fx:after(fx.time + 0.15, function()
			local at = Paint.ground(where(body, fx.to))
			print(at)
			fx:puff("drop", { at = at, amount = 8, color = ACID, speed = { 5, 12 } })
			fx:sound("splash_small", { at = at, volume = 0.5 })
		end)
	end,
	sting = sting,
}

Poison["Warning Colours"] = {
	cast = function(fx)
		fx:voice("cast", { pitch = 1.3 })
	end,
	-- Loud on purpose: bands that climb the body and blink.
	bands = function(fx)
		fx:sound("guard_up", { volume = 0.5 })
		fx:aura({ target = fx.caster, color = YELLOW, edge = BLACK, fill = 0.72, line = 0, pulse = 4 })
		for i = 1, 3 do
			fx:flat("ringThin", {
				on = fx.part,
				offset = UP * (1.7 * i - 3.6),
				size = 4,
				color = YELLOW,
				alpha = 0.25,
				glow = 1.2,
				double = true,
				bob = 0.35,
				spin = 90 * (if i % 2 == 0 then 1 else -1),
			})
			fx:flat("ringBroken", {
				on = fx.part,
				offset = UP * (1.7 * i - 3.2),
				size = 3.8,
				color = BLACK,
				glow = 1,
				double = true,
				bob = 0.35,
				spin = 90 * (if i % 2 == 0 then -1 else 1),
			})
		end
		fx:every(1.6, nil, function()
			fx:ring({ at = fx.part.Position, from = 2, to = 4.5, time = 0.35, color = YELLOW, thick = 0.12 })
			fx:sound("tick", { at = fx.part.Position, volume = 0.2, pitch = 1.4 })
		end)
	end,
	sting = sting,
}

Poison["Spitting Hood"] = {
	-- The hood opens to both sides of the back and leaves the middle clear.
	cast = function(fx)
		local body = fx.caster
		local across = fx.dir:Cross(UP)
		fx:voice("cast", { pitch = 0.8 })
		fx:sound("breath", { volume = 0.5, pitch = 0.8 })
		-- A serpent of mist rears up ahead and strikes with the spit.
		fx:figure("serpent", {
			at = fx.at + fx.dir * 7 + UP * 2.2,
			size = 9,
			time = 0.7,
			from = 0.5,
			color = VIOLET,
			glow = 1.4,
			mirror = fx.dir:Dot(workspace.CurrentCamera.CFrame.RightVector) < 0,
		})
		for side = -1, 1, 2 do
			for ring = 1, 2 do
				fx:ribbon(function(k)
					local a = k * math.pi * 0.95
					local wide = (2.2 + ring) * math.sin(a)
					return where(body, fx.at)
						- fx.dir * 0.8
						+ across * side * wide
						+ UP * (4.6 - 6 * (1 - math.cos(a)) / 2)
				end, {
					time = 0.22,
					width = 2.6 - 0.5 * ring,
					core = false,
					life = 0.35,
					color = if ring == 1 then ACID else VIOLET,
					strip = "smoke",
				})
			end
			fx:flat("eye", {
				on = body,
				offset = across * side * 2.1 + UP * 2.6,
				face = true,
				size = 1.6,
				time = 0.6,
				color = AMBER,
				glow = 2,
			})
		end
	end,
	jet = function(fx)
		trail(fx, 1.5, ACID, "water", 0.32)
		trail(fx, 0.8, VIOLET, "smoke", 0.4)
		fx:stream("drop", { on = fx.part, rate = 30, color = ACID, speed = { 0, 3 } })
	end,
	jetEnd = function(fx)
		fx:flat("impactInk", { face = true, size = 7, from = 0.2, time = 0.4, color = VIOLET, glow = 1.4 })
		plain(fx, ACID):strike({ size = 2.2, dir = fx.dir, puff = "drop" })
		fx:mark("poison", { at = Paint.ground(fx.at), size = 4, color = ACID, time = 1.5 })
		bubbles(fx, fx.at, 3)
	end,
	blur = function(fx)
		if fx.target then
			fx:flat("cloud", {
				on = fx.target,
				offset = UP * 1.6,
				face = true,
				size = 2.6,
				time = 0.9,
				color = ACID,
				alpha = 0.3,
				spin = 60,
			})
			if fx.target == game:GetService("Players").LocalPlayer.Character then
				fx:tint(ACID, 0.45)
			end
		end
	end,
}

Poison["Healing Serpent"] = {
	cast = palm(0.35, 1.2),
	-- Leaves the arm, swims to the friend, winds round and flicks its tongue.
	serpent = function(fx)
		local target = fx.target
		if not target then
			return
		end
		local from = (fx.data.from :: Vector3) + UP
		local pale = CORE:Lerp(ACID, 0.55)
		local travel, last = 0.35, fx.at
		local function path(k: number): Vector3
			last = where(target, last)
			local age = k * 1.35
			if age < travel then
				local go = age / travel
				return from:Lerp(last + Vector3.new(2, -2, 0), go) + UP * math.sin(go * math.pi * 3) * 0.8
			end
			local wind = (age - travel) / (1.35 - travel)
			local a = wind * math.pi * 4
			return last + Vector3.new(math.cos(a) * 2, -2 + 5 * wind, math.sin(a) * 2)
		end
		fx:sound("breath", { volume = 0.4, pitch = 1.4 })
		fx:ribbon(path, { time = 1.35, width = 0.95, life = 0.65, strip = "chain", color = pale, core = false })
		fx:ribbon(path, { time = 1.35, width = 0.4, life = 0.6, color = ACID })
		local head = rider(fx, 1.6, function(age)
			return path(math.min(age / 1.35, 1))
		end)
		fx:solid({
			on = head,
			size = Vector3.one * 0.85,
			round = true,
			color = pale,
			material = M.SmoothPlastic,
			time = 1.55,
			rise = 0.05,
		})
		fx:flat("glow", { on = head, face = true, size = 2.4, time = 1.5, color = ACID, glow = 1.4, alpha = 0.3 })
		fx:after(1.35, function()
			fx:flat(
				"spark",
				{ on = head, offset = Vector3.new(0, -0.3, 0), face = true, size = 1.3, time = 0.2, color = ORCHID }
			)
			fx:sound("heal", { at = last })
			fx:aura({ target = target, time = 0.7, color = GOLD })
			-- Drunk poison leaves as violet drops.
			seep(fx, last + UP, 4 + 3 * (fx.data.scale or 0), VIOLET)
			fx:ring({ at = last, from = 1, to = 5, time = 0.4, color = CORE, thick = 0.15 })
		end)
	end,
}

-- One bead for each dose, turning over the head.
local function beads(amount: number): (Paint.Fx) -> ()
	return function(fx)
		fx:voice("cast", { volume = 0.5, pitch = 0.9 + 0.1 * amount })
		fx:aura({
			target = fx.caster,
			color = SWAMP:Lerp(ACID, 0.25 * amount),
			fill = 0.92 - 0.05 * amount,
			line = 0.55,
			pulse = 1 + 0.5 * amount,
		})
		fx:flat(
			"ringThin",
			{ on = fx.part, offset = UP * 3.2, size = 2.8, color = VIOLET, glow = 1.4, double = true, spin = 60 }
		)
		for i = 1, amount do
			local bead = rider(fx, fx.time + 1, function(age)
				return fx.part.Position + UP * 3.2 + round(i, amount, 1.25, age * 1.4)
			end)
			fx:solid({
				on = bead,
				size = Vector3.one * 0.55,
				round = true,
				color = ACID,
				material = M.Glass,
				rise = 0.2,
			})
			fx:flat("glow", { on = bead, face = true, size = 1.3, color = ACID, glow = 2, alpha = 0.2 })
		end
	end
end

Poison["Little Doses"] = {
	cast = function(fx)
		fx:puff("drop", { at = fx:hand(1), amount = 5, color = ACID, speed = { 0, 2 } })
		fx:sound("splash_small", { volume = 0.25, pitch = 1.4 })
	end,
	beads1 = beads(1),
	beads2 = beads(2),
	beads3 = beads(3),
	beads4 = beads(4),
	toomuch = function(fx)
		if fx.target then
			fx:aura({ target = fx.target, time = 1, color = VIOLET, fill = 0.35 })
		end
		seep(fx, fx.at + UP, 14)
		fx:sound("denied")
		fx:sound("heartbeat")
		fx:shake(0.3)
	end,
}

Poison["Creeping Miasma"] = {
	cast = palm(0.5, 0.6),
	drift = function(fx)
		drifts[fx.caster] = fx.data.dir
	end,
	-- Low and slow: it slides over the grass and never rises past the knee.
	miasma = function(fx)
		local drift = drifts[fx.caster] or Vector3.zero
		local start, radius = fx.at, fx.radius
		local fog = rider(fx, fx.time + 1, function(age)
			return start + drift * age + UP * 0.8
		end)
		fx:hum(nil, 0.35)
		-- It comes out of the ground with a face, which sinks into the fog.
		fx:figure("ghost", {
			at = start + UP * 4,
			size = 8,
			time = 1,
			from = 0.4,
			color = VIOLET,
			glow = 1.5,
		})
		for i = 0, 2 do
			fx:spiral({
				at = start + UP * 0.6,
				from = 1.5,
				to = radius,
				up = 0.8,
				turns = 0.9,
				phase = i / 3,
				time = 0.8,
				width = 2.2,
				life = 0.7,
				color = if i == 0 then ACID else VIOLET,
				strip = "smoke",
				core = false,
			})
		end
		fx:stream("mist", {
			on = fog,
			rate = 22,
			area = radius * 0.8,
			color = FOG,
			scale = 2.2,
			speed = { 0.3, 1.6 },
			life = { 1.4, 2.4 },
		})
		fx:stream(
			"smoke",
			{ on = fog, rate = 7, area = radius * 0.7, color = NIGHT:Lerp(OLIVE, 0.5), scale = 1.6, speed = { 0.2, 1 } }
		)
		fx:flat(
			"cloud",
			{ on = fog, offset = UP * -0.6, size = radius * 2.3, spin = 9, color = ACID, glow = 1, alpha = 0.35 }
		)
		fx:flat(
			"cloud",
			{ on = fog, offset = UP * -0.4, size = radius * 1.7, spin = -14, color = VIOLET, glow = 1.4, alpha = 0.3 }
		)
		fx:every(0.9, nil, function(i)
			bubbles(fx, fog.Position + round(i * 3 % 7, 7, radius * 0.6), 2, FOG)
			fx:mark("poison", { at = Paint.ground(fog.Position), size = 7, color = OLIVE, time = 2.5, alpha = 0.4 })
		end)
		fx:onEnd(function(how)
			if how == "blown" then
				fx:puff("mist", { at = fog.Position, amount = 14, color = FOG, speed = { 12, 24 }, scale = 1.6 })
			end
		end)
	end,
	seep = soak,
}

Poison["Venom Bowl"] = {
	cast = palm(0.4, 0.8),
	-- Halahala is caught before it can touch the world.
	bowl = function(fx)
		local part = fx.part
		local stone = Color3.fromHex("6a4a8c") -- violet basalt with a gilt rim
		local high = CFrame.new(0, 5, 0)
		fx:sound("guard_up", { volume = 0.6, pitch = 0.7 })
		fx:solid({
			on = part,
			cf = high,
			size = Vector3.new(5, 0.5, 5),
			column = true,
			color = stone,
			material = M.Slate,
			rise = 0.25,
		})
		fx:solid({
			on = part,
			cf = high * CFrame.new(0, -0.5, 0),
			size = Vector3.new(3.6, 0.6, 3.6),
			column = true,
			color = stone:Lerp(BLACK, 0.2),
			material = M.Slate,
			rise = 0.25,
		})
		fx:solid({
			on = part,
			cf = high * CFrame.new(0, -0.95, 0),
			size = Vector3.new(2, 0.5, 2),
			column = true,
			color = stone:Lerp(BLACK, 0.35),
			material = M.Slate,
			rise = 0.25,
		})
		for i = 1, 12 do
			local a = i / 12 * math.pi * 2
			fx:solid({
				on = part,
				cf = high * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.45, 2.5),
				size = Vector3.new(1.4, 0.5, 0.35),
				color = GOLD:Lerp(HORN, 0.4),
				material = M.Metal,
				rise = 0.25,
			})
		end
		fx:flat(
			"markRipple",
			{ on = part, offset = UP * 5.65, size = 5, spin = 20, color = ACID, glow = 1.6, double = true }
		)
		-- Green runs over the lip on four sides and never lands.
		for i = 1, 4 do
			local out = round(i, 4, 2.7, 0.4)
			fx:beam(function()
				return part.Position + out + UP * 5.4
			end, function()
				return part.Position + out * 1.1 + UP * (3 + math.sin(os.clock() * 3 + i) * 0.5)
			end, { width = 0.6, color = ACID, strip = "water", flow = 1.5, grow = 0.4, taper = false })
		end
		fx:stream("mote", { on = part, offset = high * CFrame.new(0, 0.8, 0), rate = 6, area = 2, color = ACID })
	end,
	drip = function(fx)
		if fx.target then
			local at = where(fx.target, fx.at) + UP * 5.5
			fx:flat("markRipple", { at = at, size = 5, from = 0.2, time = 0.5, color = CORE, double = true })
			fx:beam(at + UP * 7, at, { width = 0.5, time = 0.3, color = ACID, strip = "water" })
			fx:puff("drop", { at = at, amount = 8, color = ACID, speed = { 4, 9 } })
			fx:sound("splash_small", { at = at, volume = 0.6, pitch = 1 - 0.05 * (fx.data.scale or 0) })
		end
	end,
	-- The whole bowl tips over in one wave.
	spill = function(fx)
		local across = fx.dir:Cross(UP)
		fx:voice("big")
		fx:sound("water_hit", { volume = 0.4, pitch = 0.7 })
		for i = -2, 2 do
			fx:ribbon(function(k)
				return fx.at:Lerp(fx.to, k)
					+ across * i * 1.6
					+ UP * (3.4 * (1 - k) * (1 - k) + math.sin(k * 9 + i) * 0.4)
			end, { time = 0.35, width = 2.4, life = 0.5, strip = "water", color = if i % 2 == 0 then ACID else OLIVE })
		end
		for i = 1, 4 do
			fx:after(0.08 * i, function()
				local at = Paint.ground(fx.at:Lerp(fx.to, i / 4))
				fx:mark("poison", { at = at, size = 8, color = ACID, time = 2.5 })
				seep(fx, at + UP, 7)
				bubbles(fx, at, 3)
			end)
		end
		fx:shake(0.3)
	end,
}

Poison["Stinging Guard"] = {
	-- A jointed tail arches over the shoulder and waits.
	tail = function(fx)
		local part = fx.part
		local side = fx.dir:Cross(UP)
		fx:voice("cast", { pitch = 1.1 })
		fx:sound("guard_up", { volume = 0.5 })
		for i = 0, 6 do
			local a = i / 6 * math.pi * 0.85
			local at = -fx.dir * (2.4 * math.sin(a) + 0.4 - 0.5 * i) + UP * (3 - 3.4 * math.cos(a)) + side * 2.1
			fx:solid({
				on = part,
				cf = part.CFrame.Rotation:Inverse() * CFrame.new(at),
				size = Vector3.one * (1.05 - 0.08 * i),
				round = true,
				color = if i == 6 then AMBER else NIGHT:Lerp(AMBER, 0.12 * i),
				material = M.SmoothPlastic,
				rise = 0.04 + 0.015 * i,
				sink = 0.12,
			})
		end
		fx:flat(
			"glow",
			{ on = part, offset = fx.dir * 2 + UP * 5.8 + side * 2.1, face = true, size = 1.8, color = AMBER, glow = 2 }
		)
	end,
	jab = function(fx)
		local target = fx.target
		if not target then
			return
		end
		local from = (fx.data.from :: Vector3) + UP * 5
		local at = where(target, fx.at)
		fx:sound("counter")
		fx:voice("big", { volume = 0.7 })
		fx:beam(
			from,
			at,
			{ width = 0.9, time = 0.22, color = NIGHT:Lerp(AMBER, 0.35), strip = "chain", sag = -2, grow = 0.05 }
		)
		fx:flat("stabStreak", { at = at, face = true, size = 6, time = 0.18, color = AMBER, turn = -50 })
		fx:strike({ at = at, size = 2.4, dir = at - from, puff = "drop" })
		fx:freeze(0.07)
		fx:after(0.12, function()
			fx:aura({ target = target, time = 0.6, color = AMBER })
			seep(fx, at, 8, AMBER)
		end)
	end,
}

local function suck(fx: Paint.Fx)
	fx:flat("ringThin", { face = true, size = 1.8, from = 1, time = 0.3, color = ORCHID })
	fx:puff("drop", { amount = 3, color = Color3.fromHex("c2275a"), scale = 0.8 })
	fx:sound("splash_small", { volume = 0.12, pitch = 1.5 })
end

Poison["Leech Jar"] = {
	cast = function(fx)
		fx:sound("glass_small", { volume = 0.3, pitch = 0.6 })
		fx:voice("cast", { volume = 0.4 })
	end,
	-- Fat, wet and in no hurry.
	leech = function(fx)
		local part: BasePart = fx.part
		local skin = Color3.fromHex("3a1a35")
		fx:sound("splash_small", { volume = 0.35, pitch = 0.6 })
		for i = 0, 3 do
			local lump = rider(fx, fx.time + 1, function(age)
				local pulse = math.sin(age * 5 - i * 0.9)
				return part.Position
					- part.CFrame.LookVector * (i * 0.75 - 1 + pulse * 0.12)
					+ UP * (0.15 + pulse * 0.18)
			end)
			fx:solid({
				on = lump,
				size = Vector3.one * (1.7 - 0.22 * math.abs(i - 1)),
				round = true,
				color = skin:Lerp(ORCHID, 0.08 * i),
				material = M.Glass,
				rise = 0.2,
			})
		end
		fx:flat(
			"glint",
			{ on = part, offset = UP * 0.9, face = true, size = 0.8, color = CORE, glow = 1.6, bob = 0.15 }
		)
		fx:every(0.6, nil, function()
			fx:mark("poison", { at = part.Position, size = 2, time = 1.4, color = VIOLET, alpha = 0.3 })
		end)
		fx:onEnd(function()
			seep(fx, part.Position, 6, ORCHID)
		end)
	end,
	suck = function(fx)
		if fx.data.at and fx.target then
			fx:beam(fx.target, fx.data.at, { width = 0.35, time = 0.4, color = ACID, strip = "water", sag = 0.6 })
		end
		suck(fx)
	end,
}

-- The robe of Nessus: loot first, a stain second.
Poison["Tainted Gift"] = {
	cast = palm(0.35, 1.1),
	gift = function(fx)
		local at = fx.at
		local red = Color3.fromHex("b8284f")
		fx:sound("chime_soft", { volume = 0.35 })
		fx:solid({ at = at, size = Vector3.new(3, 0.5, 2.2), color = red, material = M.Fabric, rise = 0.2 })
		fx:solid({
			at = at + UP * 0.5,
			size = Vector3.new(2.6, 0.45, 1.9),
			color = red:Lerp(WHITE, 0.12),
			material = M.Fabric,
			rise = 0.25,
		})
		for side = -1, 1, 2 do
			fx:solid({
				at = at + Vector3.new(0, 0.94, side * 0.72),
				size = Vector3.new(2.62, 0.08, 0.22),
				color = GOLD,
				material = M.Foil,
				rise = 0.3,
			})
		end
		fx:solid({
			at = at + UP * 0.95,
			size = Vector3.new(0.8, 0.25, 0.8),
			column = true,
			color = GOLD,
			material = M.Foil,
			rise = 0.3,
		})
		fx:solid({
			at = at + Vector3.new(1, 0.96, 0.6),
			size = Vector3.new(0.7, 0.06, 0.75),
			color = NIGHT,
			material = M.Fabric,
			rise = 0.3,
		})
		fx:beam(at + UP * 0.5, at + UP * 9, { width = 1.8, color = GOLD, strip = "ray", alpha = 0.4 })
		fx:flat("star", { at = at + UP * 2.4, face = true, size = 1.6, color = GOLD, spin = 50, bob = 0.3 })
		fx:stream("mote", { at = at + UP, rate = 5, area = 1.4, color = GOLD })
		fx:every(1.4, nil, function()
			fx:puff("smoke", { at = at + Vector3.new(1, 1.2, 0.6), amount = 1, color = VIOLET, scale = 0.35 })
		end)
	end,
	cloak = function(fx)
		local target = fx.target
		if not target then
			return
		end
		fx:sound("trap_go")
		fx:voice("big", { volume = 0.6 })
		fx:aura({ target = target, color = Color3.fromHex("8a1f5c"), edge = GOLD, fill = 0.4, line = 0.2, pulse = 2 })
		for i = 1, 2 do
			fx:spiral({
				on = target,
				from = 3.6,
				to = 1.5,
				up = 3,
				phase = i / 2,
				turns = 1.4,
				time = 0.4,
				width = 1.6,
				life = 0.4,
				strip = "ribbon",
				color = if i == 1 then GOLD else ORCHID,
			})
		end
		fx:stream("smoke", { on = target, rate = 7, area = 1, color = VIOLET, scale = 0.7 })
		fx:every(0.7, nil, function()
			seep(fx, where(target, fx.at), 3, VIOLET)
		end)
	end,
	seep = soak,
}

Poison["Bezoar Stone"] = {
	cast = palm(0.4, 1.2),
	bezoar = function(fx)
		local part = fx.part
		fx:sound("buff")
		local stone = rider(fx, fx.time + 1, function(age)
			return part.Position + round(0, 1, 2.6, age * 2.6) + UP * (math.sin(age * 2) * 0.3)
		end)
		-- Layers of horn, dark to light, like a cut agate.
		for i = 1, 3 do
			fx:solid({
				on = stone,
				cf = CFrame.new(0, 0.18 * (i - 2), 0),
				size = Vector3.one * (1.25 - 0.16 * i),
				round = true,
				color = HORN:Lerp(if i % 2 == 0 then CORE else BLACK, 0.3),
				material = M.Marble,
				spin = 90,
				rise = 0.2,
			})
		end
		fx:flat("glow", { on = stone, face = true, size = 2.6, color = GOLD, glow = 1.4, alpha = 0.3 })
		fx:flat(
			"ringThin",
			{ on = part, size = 5.4, spin = 150, color = HORN, glow = 1.2, double = true, alpha = 0.35 }
		)
		fx:stream("mote", { on = stone, rate = 9, color = GOLD })
	end,
	absorb = function(fx)
		if fx.target then
			for i = 1, 3 do
				fx:spiral({
					on = fx.target,
					from = 4,
					to = 1,
					phase = i / 3,
					turns = 0.8,
					time = 0.35,
					width = 0.6,
					strip = "smoke",
					color = VIOLET,
				})
			end
			fx:sound("heal", { volume = 0.6 })
			fx:puff("star", { amount = 6, color = GOLD })
		end
	end,
}

Poison["Blue Throat"] = {
	cast = function(fx)
		fx:sound("breath", { pitch = 0.6 })
		fx:gather({
			at = fx.caster:GetPivot().Position + UP * 1.5,
			radius = 9,
			time = 0.45,
			color = VIOLET,
			puff = "mist",
		})
	end,
	swallow = function(fx)
		local body, from = fx.caster, fx.data.from :: Vector3
		local bend = Vector3.new(math.random() - 0.5, 0.6, math.random() - 0.5) * 9
		local mouth = where(body, fx.at) + UP * 1.6
		fx:ribbon(function(k)
			mouth = where(body, mouth - UP * 1.6) + UP * 1.6
			return from:Lerp(mouth, k * k) + bend * math.sin(k * math.pi)
		end, { time = 0.45, width = 1.5, life = 0.3, strip = "smoke", color = ACID:Lerp(VIOLET, math.random()) })
		fx:puff("mist", { at = from, amount = 4, color = OLIVE, inward = true })
	end,
	-- He holds it where it can neither kill him nor the world.
	throat = function(fx)
		local part = fx.part
		fx:hum(nil, 0.3)
		fx:aura({
			target = fx.caster,
			color = BLUE,
			edge = Color3.fromHex("8fd0ff"),
			fill = 0.72,
			line = 0.25,
			pulse = 2,
		})
		fx:flat(
			"glow",
			{ on = part, offset = UP * 1.3, face = true, size = 3.4, color = BLUE, glow = 2.4, alpha = 0.15 }
		)
		fx:flat("ringThin", {
			on = part,
			offset = UP * 1.35,
			size = 2.7,
			spin = 120,
			color = Color3.fromHex("8fd0ff"),
			glow = 2,
			double = true,
		})
		fx:light({ on = part, range = 14, color = BLUE, power = 1.4 })
		fx:every(0.9, nil, function()
			fx:sound("heartbeat", { at = part.Position, volume = 0.35 })
		end)
	end,
	exhale = function(fx)
		local mouth = fx.at + UP * 1.5
		fx:voice("big", { pitch = 0.8 })
		fx:sound("wind_hit", { volume = 0.4, pitch = 0.7 })
		fx:flat("impactBurst", { at = mouth + fx.dir * 3, face = true, size = 5, time = 0.12, color = BLUE })
		for i = -2, 2 do
			local way = CFrame.Angles(0, math.rad(i * 15), 0):VectorToWorldSpace(fx.dir)
			local side = way:Cross(UP)
			fx:ribbon(function(k)
				return mouth + way * (2 + k * (fx.radius - 2)) + side * math.sin(k * 7 + i) * (1.5 * k) - UP * k * 1.2
			end, {
				time = 0.4,
				width = 3.4,
				life = 0.55,
				strip = if i % 2 == 0 then "smoke" else "energy",
				color = if i % 2 == 0 then BLUE else ORCHID,
			})
			fx:puff(
				"mist",
				{ at = mouth + way * 9, amount = 4, color = VIOLET, scale = 1.8, dir = way, speed = { 14, 26 } }
			)
		end
		fx:shake(0.5)
		fx:lens(6, 0.15, 4)
	end,
}

Poison["Jar of Many"] = {
	cast = palm(0.5, 0.6),
	feed = function(fx)
		local from, to = fx.data.from :: Vector3, fx.at + UP * 2
		fx:ribbon(function(k)
			return from:Lerp(to, k) + UP * math.sin(k * math.pi) * 6
		end, { time = 0.5, width = 0.9, life = 0.35, strip = "water", color = ACID })
	end,
	jar = function(fx)
		local at = Paint.ground(fx.at)
		fx:sound("land", { at = at, volume = 0.5 })
		fx:mark("poison", { at = at, size = 8, color = VIOLET })
		local body = rider(fx, fx.time + 1, function(age)
			local shaking = age * age * 0.07
			return at + UP * 1.9 + Vector3.new(math.sin(age * 45), 0, math.cos(age * 38)) * shaking
		end)
		fx:solid({
			on = body,
			size = Vector3.one * 3.4,
			round = true,
			color = CLAY,
			material = M.Sandstone,
			rise = 0.15,
		})
		fx:solid({
			on = body,
			cf = CFrame.new(0, 1.7, 0),
			size = Vector3.new(1.8, 0.8, 1.8),
			column = true,
			color = CLAY:Lerp(BLACK, 0.2),
			material = M.Sandstone,
			rise = 0.15,
		})
		fx:solid({
			on = body,
			cf = CFrame.new(0, 2.2, 0),
			size = Vector3.new(2.4, 0.35, 2.4),
			column = true,
			color = CLAY:Lerp(BLACK, 0.35),
			material = M.Sandstone,
			rise = 0.15,
		})
		fx:solid({
			on = body,
			cf = CFrame.new(0, 0.5, 0),
			size = Vector3.new(3.42, 0.3, 3.42),
			column = true,
			color = NIGHT,
			material = M.Fabric,
			rise = 0.15,
		})
		fx:every(0.28, 7, function(i)
			fx:sound("snap", { at = at, volume = 0.15 + 0.05 * i, pitch = 0.7 + 0.06 * i })
			fx:puff("smoke", { at = at + UP * 4.3, amount = 1, color = VIOLET, scale = 0.5 })
		end)
		fx:onEnd(function()
			fx:shatter({ at = at + UP * 2, amount = 14, size = 1, speed = 26, color = CLAY, material = M.Sandstone })
			plain(fx, VIOLET):strike({ at = at + UP * 2, size = 2.4, puff = "drop" })
			fx:sound("guard_break", { at = at, volume = 0.6 })
			fx:shake(0.4, at)
		end)
	end,
	maul = function(fx)
		fx:flat("slashFull", { face = true, size = 6, time = 0.18, turn = math.random(-60, 60), color = ORCHID })
		fx:strike({ size = 2, puff = "drop" })
		fx:shake(0.25)
	end,
}

-- The last one left in the jar has eaten all the others.
local function beastLook(big: boolean): (Paint.Fx) -> ()
	return function(fx)
		local part = fx.part
		local size = if big then 10.5 else 8
		fx:sound("summon", { pitch = 0.6 })
		fx:hum(nil, 0.3)
		fx:figure("manyBeast", {
			on = part,
			offset = UP * (if big then 2.2 else 1.4),
			size = size,
			color = VIOLET:Lerp(ORCHID, 0.35),
			glow = 1.8,
			bob = 0.25,
			from = 0.4,
		})
		fx:flat("cloud", {
			on = part,
			offset = UP * 1.2,
			face = true,
			size = size,
			spin = 15,
			color = NIGHT,
			glow = 0.8,
			alpha = 0.35,
		})
		for side = -1, 1, 2 do
			fx:flat("glow", {
				on = part,
				offset = UP * (if big then 3 else 2) + Vector3.new(side * 0.6, 0, 0),
				face = true,
				size = 0.9,
				color = ACID,
				glow = 3,
				bob = 0.25,
			})
		end
		fx:stream("drop", { on = part, rate = 12, area = 1.6, color = ACID, speed = { 0, 2 } })
		fx:stream("smoke", { on = part, rate = 8, area = 1.4, color = NIGHT, scale = 1 })
		fx:light({ on = part, range = 13, color = ORCHID })
		fx:every(0.7, nil, function()
			fx:mark("poison", { at = part.Position, size = 4.5, time = 2, color = VIOLET, alpha = 0.25 })
		end)
		fx:onEnd(function()
			fx:puff("smoke", { at = part.Position + UP, amount = 10, color = NIGHT, scale = 1.4 })
			seep(fx, part.Position + UP, 12)
		end)
	end
end
Poison["Jar of Many"].beast = beastLook(false)
Poison["Jar of Many"].beastbig = beastLook(true)

Poison["Many Necks"] = {
	cast = function(fx)
		fx:voice("cast", { pitch = 0.6 })
		fx:gather({ at = fx.caster:GetPivot().Position, radius = 7, time = 0.4, color = VIOLET, puff = "smoke" })
	end,
	roar = function(fx)
		fx:voice("big", { pitch = 0.7 })
		plain(fx, VIOLET):strike({ size = 3, puff = "drop" })
		fx:ring({ from = 2, to = fx.radius * 1.5, time = 0.35, color = ACID, thick = 0.08 })
		fx:puff("smoke", { amount = 9, area = 4, color = VIOLET, scale = 1.4, speed = { 8, 18 } })
		fx:mark("poison", { size = fx.radius * 2, color = VIOLET, time = 3, alpha = 0.4 })
		fx:shake(0.6)
		fx:lens(6, 0.12, 4)
	end,
	heads = function(fx)
		necks[fx.caster] = fx.data.scale or 3
		fx:sound("splash_small", { pitch = 0.5 })
		seep(fx, fx.at + UP * 2, 8)
	end,
	-- Necks fan out over the shoulders, away from the middle, each with its own mind.
	necks = function(fx)
		local part, body = fx.part, fx.caster
		local grown = 0
		fx:hum(nil, 0.35)
		fx:aura({ target = body, color = SWAMP, edge = ACID, fill = 0.7, line = 0.3 })
		local function grow(i: number)
			local side = if i % 2 == 0 then 1 else -1
			local rank = i // 2
			local head = rider(fx, fx.time + 1, function(age)
				local out = math.min(1, age * 3)
				local frame = part.CFrame
				local wide = side * (if i == 1 then 0.9 else 2.2 + 1.3 * rank) + math.sin(age * 1.7 + i) * 0.5
				return frame.Position
					+ (
							frame.RightVector * wide
							+ frame.LookVector * (1.2 + math.sin(age * 2.3 + i * 2) * 0.7)
							+ UP * (5.6 - 0.75 * rank + math.sin(age * 2 + i) * 0.4)
						)
						* out
			end)
			-- Flesh, not light: a beam always glows, so the neck is a string of solid coils.
			for ring = 1, 8 do
				local k = ring / 9
				local coil = rider(fx, fx.time + 1, function(age)
					local frame = part.CFrame
					local root = frame.Position + frame.RightVector * side * 0.9 + UP
					local bow = math.sin(k * math.pi)
					return root:Lerp(head.Position, k)
						+ frame.RightVector * side * bow * (0.9 + 0.3 * math.sin(age * 1.7 + i))
						- frame.LookVector * bow * 0.4
				end)
				fx:solid({
					on = coil,
					size = Vector3.one * (1.35 - 0.4 * k),
					round = true,
					color = SWAMP:Lerp(OLIVE, 0.4 * k),
					material = M.SmoothPlastic,
					rise = 0.3,
				})
			end
			fx:solid({
				on = head,
				size = Vector3.one * 1.25,
				round = true,
				color = SWAMP:Lerp(OLIVE, 0.6),
				material = M.SmoothPlastic,
				rise = 0.3,
			})
			fx:solid({
				on = head,
				cf = CFrame.new(fx.dir * 0.7 - UP * 0.15),
				size = Vector3.one * 0.85,
				round = true,
				color = OLIVE,
				material = M.SmoothPlastic,
				rise = 0.3,
			})
			fx:flat("eye", { on = head, offset = UP * 0.45, face = true, size = 0.8, color = ORCHID, glow = 2.6 })
		end
		fx:every(0.1, nil, function()
			local want = math.min(necks[body] or 3, 7)
			if fx.alive and grown < want then
				grown += 1
				grow(grown)
			end
		end)
	end,
	bite = function(fx)
		local target = fx.target
		if not target then
			return
		end
		local from = (fx.data.from :: Vector3) + UP * 5
		local at = where(target, fx.at)
		local heads: number = fx.data.scale or 3
		for i = 1, math.min(heads, 4) do
			fx:after(0.03 * i, function()
				local side = round(i, 4, 2.4)
				fx:beam(
					from + side,
					at,
					{ width = 0.9, time = 0.2, color = ACID, strip = "chain", sag = -1.5, grow = 0.06 }
				)
			end)
		end
		fx:flat("impactInk", { at = at, face = true, size = 4, time = 0.14, color = ORCHID })
		fx:puff("drop", { at = at, amount = 7, color = ACID })
		fx:voice("hit", { at = at, volume = 0.45 })
		fx:shake(0.12, at)
	end,
	seep = soak,
}

Poison["Ninth Step"] = {
	cast = palm(0.6, 0.5),
	-- A ring of nine prints goes with the condemned one; each step puts one out.
	sentence = function(fx)
		local target = fx.target
		if not target then
			return
		end
		fx:sound("bell_low")
		fx:sigil({ on = target, offset = UP * -2.8, size = 9, spin = 12, color = VIOLET, glow = 1.2, alpha = 0.35 })
		fx:aura({ target = target, color = NIGHT, edge = ACID, fill = 0.75, line = 0.35 })
		fx:every(1.2, nil, function()
			fx:sound("heartbeat", { at = fx.part.Position, volume = 0.3 })
			bubbles(fx, fx.part.Position - UP, 1)
		end)
		local ring: { BasePart } = {}
		prints[target] = ring
		for i = 1, 9 do
			local print = fx:flat("petal", {
				on = target,
				offset = UP * -2.7 + round(i, 9, 3.6),
				size = 1,
				tall = 1.9,
				turn = 90 - i * 40,
				color = ACID,
				glow = 2,
				alpha = 0,
			})
			if print then
				table.insert(ring, print)
			end
		end
		fx:onEnd(function(how)
			if how ~= "fall" then
				fx:puff("mist", { at = fx.part.Position, amount = 6, color = VIOLET })
			end
		end)
	end,
	step = function(fx)
		local count: number = fx.data.scale or 1
		local ring = fx.target and prints[fx.target]
		local gone = ring and table.remove(ring)
		if gone then
			gone:Destroy()
		end
		fx:flat(
			"petal",
			{ at = fx.at + UP * 0.12, size = 1.6, tall = 1.9, turn = 40 * count, time = 3, color = ACID, glow = 1.8 }
		)
		fx:ring({
			from = 0.5,
			to = 3 + count * 0.4,
			time = 0.4,
			color = if count >= 7 then ORCHID else ACID,
			thick = 0.15,
		})
		fx:puff("drop", { amount = 5, color = ACID })
		fx:sound("stomp", { volume = 0.12 + 0.05 * count, pitch = 1.3 - 0.07 * count })
		fx:sound("tick", { volume = 0.3, pitch = 0.6 + 0.08 * count })
	end,
	fall = function(fx)
		fx:voice("big", { pitch = 0.55 })
		fx:strike({ at = fx.at + UP * 2, size = 3.2, puff = "drop", sound = "bell_low" })
		fx:pillar({ tall = 22, width = 4, time = 0.6, color = VIOLET })
		fx:mark("poison", { size = 16, color = VIOLET, time = 3 })
		for i = 1, 9 do
			local out = round(i, 9, 6)
			fx:flat("petal", {
				at = fx.at + out + UP * 0.14,
				size = 1.6,
				tall = 1.9,
				turn = 90 - i * 40,
				time = 1.6,
				color = ACID,
				glow = 2,
			})
		end
		if fx.target then
			fx:ghost({ of = fx.target, time = 0.9, color = VIOLET, drift = UP * 5, grow = 1.2 })
		end
		fx:lens(8, 0.2, 4)
		fx:shake(0.6)
	end,
	seep = soak,
}

Poison["Cure for All"] = {
	cast = function(fx)
		fx:sound("chime_soft")
		fx:voice("cast", { volume = 0.5, pitch = 1.3 })
		fx:gather({ at = fx.caster:GetPivot().Position + UP * 4, radius = 8, time = 0.5, color = GOLD, puff = "mote" })
	end,
	rise = function(fx)
		local from = fx.data.from :: Vector3
		fx:ribbon(function(k)
			return from + UP * k * 24 + round(0, 1, 1.2 * (1 - k), k * 9)
		end, { time = 0.6, width = 1, life = 0.45, strip = "water", color = VIOLET:Lerp(ACID, 0.5) })
		fx:puff("mist", { at = from, amount = 4, color = VIOLET })
	end,
	-- Poison goes up violet and comes down gold.
	rain = function(fx)
		local at, radius, total = fx.at, fx.radius, fx.data.scale or 0
		local sky = at + UP * 22
		fx:sound("heal")
		fx:voice("big", { volume = 0.4, pitch = 1.4 })
		for i = 1, 5 do
			fx:flat("cloud", {
				at = sky + round(i, 5, radius * 0.5),
				size = radius * 0.9,
				time = fx.time,
				spin = 6,
				color = if i % 2 == 0 then GOLD else ACID,
				glow = 1.2,
				alpha = 0.35,
				double = true,
				fadeIn = 0.4,
			})
		end
		fx:flat(
			"ringSoft",
			{ at = at + UP * 0.2, size = radius * 2, from = 0.1, time = fx.time, color = GOLD, glow = 1.3, alpha = 0.3 }
		)
		fx:every(0.09, math.floor(fx.time / 0.09), function(i)
			local p = at + round(math.random(24), 24, radius * math.sqrt(math.random()))
			fx:beam(
				p + UP * 20,
				p + UP * 0.2,
				{ width = 0.35, time = 0.24, color = if i % 2 == 0 then GOLD else ACID, strip = "thread", grow = 0.18 }
			)
			fx:flat("markRipple", { at = p + UP * 0.15, size = 3, from = 0.2, time = 0.6, color = GOLD, glow = 1.4 })
			fx:puff("drop", { at = p + UP * 0.4, amount = if total >= 8 then 5 else 3, color = GOLD, speed = { 3, 7 } })
			if i % 5 == 0 then
				fx:sound("splash_small", { at = p, volume = 0.2, pitch = 1.5 })
			end
		end)
	end,
}

Poison["Bitter Cup"] = {
	-- The cup tips: one dark thread runs down from the hand.
	cast = function(fx)
		local body = fx.caster
		fx:voice("cast", { volume = 0.6, pitch = 0.7 })
		fx:beam(
			function(): Vector3
				return Paint.hand(body, 1)
			end,
			fx.caster:GetPivot().Position - UP * 2.8 + fx.dir * 3,
			{ width = 0.4, time = 0.45, color = SWAMP:Lerp(ACID, 0.4), strip = "water" }
		)
		fx:puff("drop", { at = fx:hand(1), amount = 6, color = OLIVE, speed = { 0, 3 } })
	end,
	hemlock = function(fx)
		local at, radius = fx.at, fx.radius
		fx:hum(nil, 0.3)
		fx:sound("splash_small", { pitch = 0.6 })
		fx:flat("markPoison", {
			at = at + UP * 0.12,
			size = radius * 2,
			from = 0.1,
			color = SWAMP:Lerp(ACID, 0.3),
			glow = 1.1,
			alpha = 0.1,
			spin = 4,
		})
		fx:flat(
			"markRipple",
			{ at = at + UP * 0.18, size = radius * 1.9, from = 0.1, color = VIOLET, glow = 1.4, alpha = 0.2, spin = -8 }
		)
		-- White umbels all round the rim.
		for i = 1, 9 do
			fx:after(0.05 * i, function()
				if not fx.alive then
					return
				end
				local p = Paint.ground(at + round(i, 9, radius * 0.95))
				local tall = 2.6 + 0.6 * (i % 3)
				fx:solid({
					at = p,
					size = Vector3.new(0.16, tall, 0.16),
					column = true,
					color = OLIVE,
					material = M.Grass,
					rise = 0.4,
				})
				fx:solid({
					cf = CFrame.new(p + UP * tall),
					size = Vector3.new(1.7, 0.16, 1.7),
					column = true,
					color = WHITE,
					material = M.SmoothPlastic,
					rise = 0.5,
				})
				fx:flat(
					"markFlowers",
					{ at = p + UP * (tall + 0.2), size = 2.5, color = CORE, glow = 1.3, double = true }
				)
			end)
		end
		fx:stream(
			"mist",
			{ at = at + UP * 0.6, rate = 10, area = radius * 0.8, color = VIOLET, scale = 1.4, speed = { 0.2, 1 } }
		)
		fx:every(0.5, nil, function(i)
			local p = at + round(i * 5 % 11, 11, radius * 0.6)
			bubbles(fx, p, 2)
			fx:flat("markRipple", { at = p + UP * 0.2, size = 4, from = 0.1, time = 0.9, color = ACID })
		end)
	end,
	seep = soak,
}

-- Every tenth drop, whoever's ability it was.
Poison["Poison"] = {
	poisoned = function(fx)
		local target = fx.target or fx.caster
		fx:aura({ target = target, time = fx.time, color = VIOLET, edge = ACID, fill = 0.68, line = 0.35, pulse = 1.2 })
		fx:sigil({ at = Paint.ground(fx.at) + UP * 0.15, size = 8, time = 1.2, spin = 40, color = ACID })
		fx:stream("drop", { on = target, rate = 8, time = fx.time, area = 1, color = ACID, speed = { 0, 1 } })
		fx:every(0.7, math.floor(fx.time / 0.7), function()
			bubbles(fx, where(target, fx.at) + UP, 2)
		end)
		fx:voice("big", { volume = 0.6, pitch = 0.8 })
	end,
}

return Poison
