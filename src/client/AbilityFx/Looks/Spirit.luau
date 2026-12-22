--!strict
-- How each Spirit ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
-- The language: pale jade ghost-fire, drawn animals and people who walk beside you, slow wisps, paper lanterns.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Spirit: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromHex("0d3a44")
local PAPER = Color3.fromHex("fff0cf")
local LAMP = Color3.fromHex("ffc27a")
local CLAY = Color3.fromHex("b0683f")
local TAU = math.pi * 2

local function nothing() end

local function right(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.RightVector else Vector3.xAxis
end

local function facesLeft(dir: Vector3): boolean
	return dir:Dot(right()) < 0
end

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = i / amount * TAU + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- An unseen part led along a path, for pictures that walk. `path(age, k)`; no time: until the look ends.
local function walker(fx: Fx, path: (age: number, k: number) -> Vector3, time: number?): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency, part.Size = 1, Vector3.one * 0.2
	part.Position = path(0, 0)
	part.Parent = workspace
	fx:each(time, function(k, _, age)
		part.CFrame = CFrame.new(path(age, k))
		return nil
	end, function()
		task.delay(0.8, part.Destroy, part)
	end)
	return part
end

-- A tongue of ghost-fire that curls up and closes to nothing.
local function wisp(fx: Fx, at: Vector3, tall: number, lean: Vector3, width: number, time: number?)
	fx:ribbon(function(k)
		return at + UP * tall * k + lean * math.sin(k * math.pi * 1.5)
	end, { time = time or 0.45, width = width, life = 0.35, strip = "smoke", ease = true })
end

-- Where the companion (or its hand) shows itself.
local function appear(fx: Fx, at: Vector3, power: number)
	fx:puff(
		"flame",
		{ at = at, amount = 6 + 6 * power, scale = 0.7 + power * 0.4, area = 1 + power, color = fx.c.main }
	)
	fx:puff("mist", { at = at, amount = 3 + 3 * power, scale = 0.8, area = 1 + power, color = fx.c.deep })
	fx:puff("mote", { at = at, amount = 8, area = 1.5, dir = UP, spread = 30, color = fx.c.core })
end

-- A blow by a ghost: soft flash, jade flames, a ring.
local function knock(fx: Fx, at: Vector3, r: number, power: number)
	local floor = Paint.ground(at)
	fx:puff("glow", { at = at, amount = 1, scale = r * 0.4, color = fx.c.core })
	fx:flat("impactBurst", {
		at = at,
		face = true,
		size = r * 1.7,
		from = 0.5,
		time = 0.13,
		turn = math.random(360),
		color = fx.c.core,
		glow = 2.4,
	})
	fx:puff("flame", { at = at, amount = 8 + 8 * power, scale = 0.7 + r * 0.08, area = r * 0.35, color = fx.c.main })
	fx:puff("streak", { at = at, amount = 6 + 6 * power, scale = 0.6 + r * 0.05, color = fx.c.accent })
	fx:ring({ at = floor + UP * 0.4, from = r * 0.3, to = r * 1.1, time = 0.34, color = fx.c.main, thick = 0.3 })
	fx:puff("mist", { at = floor + UP, amount = 4, scale = 0.6 + r * 0.06, area = r * 0.5, color = fx.c.deep })
	fx:light({ at = at, range = 10 + r })
	fx:shake(0.1 + 0.2 * power, at)
end

local function call(fx: Fx)
	local hand = fx:hand()
	fx:puff("flame", { at = hand, amount = 4, scale = 0.5, color = fx.c.main })
	fx:puff("mote", { at = hand, amount = 5, color = fx.c.core })
	fx:voice("cast")
end

local function follow(fx: Fx, o: any)
	local part, last = fx.part, fx.part.Position
	o.time, o.life = o.time or math.min(math.max(fx.time, 0.5), 6), o.life or 0.3
	fx:ribbon(function()
		if part.Parent then
			last = part.Position
		end
		return last
	end, o)
end

-- 1 Paper Crane, and the companion itself ---------------------------------------------------------------------------------

local function friend(fx: Fx, part: BasePart, tall: number)
	fx:figure(
		"sprite",
		{ on = part, offset = UP * tall, size = 2.8, color = fx.c.main, glow = 1.8, alpha = 0.15, bob = 0.25 }
	)
	fx:flat(
		"glow",
		{ on = part, offset = UP * tall, face = true, size = 4, color = fx.c.main, glow = 0.7, alpha = 0.65 }
	)
	fx:stream("flame", { on = part, rate = 5, scale = 0.45, offset = CFrame.new(0, tall - 1, 0), color = fx.c.main })
	fx:stream("mote", { on = part, rate = 2, scale = 0.7, offset = CFrame.new(0, tall, 0), color = fx.c.core })
	fx:onEnd(function()
		fx:puff("mote", { at = part.Position + UP * tall, amount = 6, color = fx.c.main })
	end)
end

Spirit["Paper Crane"] = {
	cast = call,
	companion = function(fx)
		local body, at = fx.caster, (fx.caster:GetPivot() * CFrame.new(3.6, 0, 1.5)).Position
		-- drifts after you, a little late
		local part = walker(fx, function()
			if body.Parent then
				local goal = (body:GetPivot() * CFrame.new(3.6, 0, 1.5)).Position
				at = if (goal - at).Magnitude > 40 then goal else at:Lerp(goal, 0.09)
			end
			return at
		end)
		friend(fx, part, 0.8)
	end,
	waiting = function(fx)
		friend(fx, fx.part, 2.6)
		fx:flat(
			"ringBroken",
			{ at = Paint.ground(fx.at) + UP * 0.12, size = 4.5, spin = 25, color = fx.c.main, alpha = 0.3 }
		)
		appear(fx, fx.at + UP * 2, 0.3)
		fx:sound("summon", { volume = 0.4 })
	end,
	crane = function(fx)
		local left = facesLeft(fx.caster:GetPivot().LookVector)
		fx:figure("crane", { on = fx.part, size = 4.6, color = PAPER, glow = 1.7, bob = 0.3, mirror = left })
		fx:flat("glow", { on = fx.part, face = true, size = 4.4, color = fx.c.main, glow = 0.8, alpha = 0.55 })
		follow(fx, { width = 0.9, life = 0.5, color = fx.c.main, puff = "mote", rate = 14 })
		fx:sound("wing", { volume = 0.5, pitch = 1.2 })
		fx:onEnd(function(how)
			fx:flutter("page", { at = fx.part.Position, amount = 6, size = 0.7, color = PAPER, up = 4 })
			fx:sound(if how == "break" then "snap" else "paper", { volume = 0.5 })
		end)
	end,
	cut = function(fx)
		fx:slash({ dir = fx.dir, radius = 3, arc = 150, tilt = 50, width = 0.8, color = PAPER })
		fx:flutter("page", { amount = 4, size = 0.5, color = PAPER })
		fx:voice("hit")
	end,
	wisp = function(fx)
		fx:figure("ghost", { on = fx.part, size = 1.4, bob = 0.5, color = fx.c.core, glow = 2 })
		fx:stream("flame", { rate = 5, scale = 0.4, color = fx.c.main })
	end,
	reach = function(fx)
		local from = fx.data.from or fx.at
		fx:beam(from, fx.at, { width = 0.6, time = 0.25, color = fx.c.main, strip = "smoke", sag = -1 })
	end,
	touch = function(fx)
		fx:puff("flame", { amount = 4, scale = 0.5, color = fx.c.main })
		fx:sound("spirit_hit", { volume = 0.25, pitch = 1.2 })
	end,
	left = nothing,
}

-- 2 Borrowed Fist ---------------------------------------------------------------------------------------------------------

Spirit["Borrowed Fist"] = {
	punch = function(fx)
		fx:puff("streak", { at = fx.at + fx.dir * 3.5, amount = 7, dir = fx.dir, spread = 30, color = fx.c.core })
		fx:ring({ at = fx.at + fx.dir * 3.5, dir = fx.dir, from = 0.4, to = 2.4, time = 0.2, thick = 0.12 })
		fx:sound("clap", { volume = 0.4 })
	end,
	rear = function(fx)
		local at = fx.at - fx.dir * 3
		fx:figure("fist", {
			at = at,
			size = 5,
			time = fx.time,
			from = 0.4,
			color = fx.c.main,
			glow = 1.4,
			alpha = 0.35,
			mirror = facesLeft(fx.dir),
		})
		fx:puff("mist", { at = at, amount = 6, area = 2.5, inward = true, color = fx.c.deep })
		wisp(fx, at - UP * 2, 4, right(), 0.9)
		fx:sound("breath", { volume = 0.5 })
	end,
	arm = function(fx)
		local a, b = fx.data.from or fx.at, fx.data.to or fx.at
		local part = walker(fx, function(_, k)
			return a:Lerp(b, Paint.out(math.min(1, k * 2.2)))
		end, 0.5)
		fx:figure("fist", {
			on = part,
			size = 8,
			time = 0.5,
			from = 0.8,
			fadeIn = 0.03,
			color = fx.c.main,
			glow = 2.2,
			alpha = 0.1,
			mirror = facesLeft(b - a),
		})
		fx:beam(a, function()
			return part.Position
		end, { width = 3.6, time = 0.42, color = fx.c.main, strip = "smoke", taper = false, alpha = 0.2 })
		fx:beam(a, function()
			return part.Position
		end, { width = 1.2, time = 0.34, color = fx.c.core })
		fx:after(0.14, function()
			fx:ring({ at = b, dir = (b - a).Unit, from = 1, to = 6, time = 0.28, color = fx.c.core, thick = 0.2 })
			fx:puff("streak", { at = b, amount = 12, dir = (b - a).Unit, spread = 45, color = fx.c.accent })
		end)
		fx:shake(0.35, b)
		fx:voice("big")
	end,
}

-- 3 Offering Bowl ---------------------------------------------------------------------------------------------------------

Spirit["Offering Bowl"] = {
	cast = call,
	bowl = function(fx)
		local floor = Paint.ground(fx.at)
		fx:solid({
			at = floor,
			size = Vector3.new(1.4, 0.8, 1.4),
			column = true,
			color = DARK,
			material = Enum.Material.Marble,
		})
		fx:solid({
			at = floor + UP * 0.8,
			size = Vector3.new(2.6, 0.6, 2.6),
			column = true,
			color = PAPER,
			material = Enum.Material.Marble,
		})
		fx:flat("glow", { at = floor + UP * 1.5, size = 2.6, color = fx.c.main, glow = 2 })
		fx:flat("ringDouble", { at = floor + UP * 0.12, size = 9, spin = 10, color = fx.c.main, alpha = 0.3 })
		for i = 1, 3 do
			fx:every(1.2, nil, function(n)
				wisp(fx, floor + UP * 1.6 + round(i, 3, 0.5), 5, round(i + n * 0.4, 3, 0.7), 0.35, 1)
			end)
		end
		-- the guests: faded figures who hold a light
		for i = 1, 4 do
			local at = floor + round(i, 4, 4.4, 0.5) + UP * 2.6
			fx:figure(
				"man",
				{ at = at, size = 4.4, color = fx.c.deep, glow = 1.7, alpha = 0.5, bob = 0.15, fadeIn = 0.8 }
			)
			fx:flat("glow", { at = at + UP * 0.4, face = true, size = 1.3, color = LAMP, glow = 1.8, bob = 0.2 })
		end
		fx:sound("bell_low", { volume = 0.35, pitch = 1.4 })
		fx:onEnd(function(how)
			fx:puff("mist", { at = floor + UP, amount = 10, area = 4, color = fx.c.main })
			if how == "break" then
				fx:sound("glass_small", { volume = 0.6 })
			end
		end)
	end,
	share = function(fx)
		local from, on = fx.data.from or fx.at, fx.target or fx.caster
		local goal = from + UP * 2
		local part = walker(fx, function(_, k)
			goal = Paint.where(on) or goal
			return (from + UP * 2):Lerp(goal, k) + UP * math.sin(k * math.pi) * 3
		end, 0.6)
		fx:flat("glow", { on = part, face = true, size = 1.8, time = 0.6, color = LAMP, glow = 2.4 })
		fx:stream("mote", { on = part, rate = 24, time = 0.6, color = fx.c.main })
		fx:sound("chime_soft", { volume = 0.4 })
	end,
}

-- 4 Noisy Guest -----------------------------------------------------------------------------------------------------------

Spirit["Noisy Guest"] = {
	cast = call,
	rattle = function(fx)
		local floor = Paint.ground(fx.at)
		fx:flat("ringThin", { at = floor + UP * 0.15, size = fx.radius * 2, time = fx.time, color = fx.c.main })
		fx:puff("dust", { at = floor, amount = 10, area = fx.radius * 0.8, dir = UP, spread = 20, scale = 0.6 })
		fx:every(0.12, 4, function(i)
			fx:sound("tick", { volume = 0.5, pitch = 0.7 + i * 0.08 })
		end)
	end,
	racket = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:figure("ghost", { at = floor + UP * 4, size = 5, color = fx.c.main, glow = 1.6, alpha = 0.3, bob = 0.6 })
		-- pots, planks, kettles and stones fly round it
		local things = { "jar", "drum", "door", "lantern", "jar", "umbrella", "clock", "lute" }
		for i, name in things do
			local far, high, speed = r * (0.45 + 0.07 * i), 1.6 + (i * 1.7) % 4, 1.1 - 0.05 * i
			local part = walker(fx, function(age)
				return floor + round(i, #things, far, age * speed * TAU * 0.5) + UP * (high + math.sin(age * 4 + i))
			end)
			fx:figure(name, {
				on = part,
				size = 2.1,
				spin = if i % 2 == 0 then 260 else -300,
				color = if i % 3 == 0 then fx.c.accent else PAPER,
				glow = 1.3,
			})
			if i % 2 == 0 then
				local last = part.Position
				fx:ribbon(function()
					if part.Parent then
						last = part.Position
					end
					return last
				end, { time = math.max(fx.time, 1), width = 0.7, life = 0.4, color = fx.c.main, strip = "wind" })
			end
		end
		fx:stream("dust", { rate = 10, area = r, scale = 0.7, color = fx.c.deep })
		fx:every(0.5, nil, function(i)
			fx:sound(
				if i % 2 == 0 then "stomp" else "glass_small",
				{ volume = 0.28, pitch = 0.9 + math.random() * 0.3 }
			)
		end)
	end,
}

-- 5 Trade Places ----------------------------------------------------------------------------------------------------------

Spirit["Trade Places"] = {
	swap = function(fx)
		local a, b = fx.data.from, fx.data.to
		fx:beam(a, b, { width = 0.16, time = 0.3, color = fx.c.core, taper = false })
		local side = (b - a):Cross(UP)
		side = if side.Magnitude > 0.1 then side.Unit else right()
		fx:after(0.14, function()
			for _, s in { 1, -1 } do
				local p, q = if s == 1 then a else b, if s == 1 then b else a
				fx:ribbon(function(k)
					return p:Lerp(q, k) + side * math.sin(k * math.pi) * 3 * s
				end, {
					time = 0.2,
					width = 1.8,
					life = 0.35,
					color = if s == 1 then fx.c.main else fx.c.accent,
					strip = "smoke",
					puff = "mote",
				})
			end
		end)
		for i = 0, 1 do
			fx:after(i * 0.14, function()
				fx:puff("glow", { at = b, amount = 1, scale = 2, color = fx.c.core })
				fx:sound("tick", { at = b, volume = 0.5, pitch = 1.2 })
			end)
		end
	end,
	crossed = function(fx)
		fx:ghost({ time = 0.4, color = fx.c.main })
		fx:voice("cast")
	end,
	ringing = function(fx)
		knock(fx, fx.at + UP * 2, fx.radius, 0.5)
		fx:sound("bell_low", { volume = 0.35, pitch = 1.5 })
	end,
}

-- 6 Catching Hand ---------------------------------------------------------------------------------------------------------

Spirit["Catching Hand"] = {
	ready = function(fx)
		local on = fx.target or fx.caster
		fx:figure("hand", {
			on = on,
			offset = UP * 1 - on:GetPivot().LookVector * -2.6,
			size = 6,
			time = fx.time,
			color = fx.c.main,
			glow = 1.5,
			alpha = 0.4,
		})
		fx:aura({ target = on, time = fx.time, fill = 0.9 })
		fx:sound("guard_up", { volume = 0.5 })
	end,
	caught = function(fx)
		local on = fx.target or fx.caster
		local at = (Paint.where(on) or fx.at) + UP
		local from = fx.data.from
		local spot = if typeof(from) == "Vector3"
			then at:Lerp(from, math.min(1, 3 / math.max((from - at).Magnitude, 1)))
			else at
		fx:figure("reach", { at = spot, size = 7.5, time = 0.18, from = 1.4, color = fx.c.main, glow = 2 })
		fx:after(0.12, function()
			fx:figure("fist", { at = spot, size = 6, time = 0.6, from = 1.2, color = fx.c.main, glow = 2.2 })
			fx:puff("streak", { at = spot, amount = 12, color = fx.c.core })
			fx:puff("mist", { at = spot, amount = 6, area = 1, color = fx.c.deep })
			fx:ring({ at = spot, from = 3, to = 0.4, time = 0.2, thick = 0.2 })
			fx:sound("snap", { volume = 0.5, pitch = 0.8 })
		end)
		fx:sound("counter", { volume = 0.6 })
		fx:shake(0.2, spot)
	end,
	crumpled = function(fx)
		fx:puff("flame", { amount = 8, color = fx.c.main })
		fx:voice("hit")
	end,
}

-- 7 Painted Beast ---------------------------------------------------------------------------------------------------------

-- Antlers and wings and fish scales, drawn as one animal.
local function beast(fx: Fx, part: BasePart, offset: Vector3, size: number, left: boolean, time: number?)
	local s = right() * (if left then -1 else 1)
	fx:figure("deer", {
		on = part,
		offset = offset,
		size = size,
		time = time,
		color = fx.c.main,
		glow = 1.8,
		bob = 0.35,
		mirror = left,
	})
	fx:flat("feather", {
		on = part,
		offset = offset + UP * size * 0.3 - s * size * 0.12,
		face = true,
		size = size * 0.65,
		time = time,
		turn = if left then -50 else 50,
		color = fx.c.accent,
		glow = 1.6,
		bob = 0.6,
		mirror = left,
	})
	fx:figure("fish", {
		on = part,
		offset = offset - s * size * 0.5,
		size = size * 0.4,
		time = time,
		color = fx.c.accent,
		glow = 1.5,
		bob = 0.35,
		mirror = not left,
	})
	fx:stream("flame", {
		on = part,
		rate = 14,
		area = size * 0.25,
		scale = 0.6,
		time = time,
		offset = CFrame.new(0, -2, 0),
		color = fx.c.main,
	})
end

Spirit["Painted Beast"] = {
	cast = call,
	mount = function(fx)
		local on = fx.target or fx.caster
		local root = on:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			beast(fx, root, -UP * 1.4, 7.5, facesLeft(root.CFrame.LookVector), nil)
			appear(fx, root.Position - UP * 2, 1)
		end
		fx:sound("summon", { volume = 0.6 })
		fx:every(0.42, nil, function()
			fx:sound("land", { volume = 0.18, pitch = 1.3 })
		end)
	end,
	thrown = function(fx)
		fx:puff("mist", { amount = 8, area = 2, color = fx.c.main })
		fx:sound("vanish", { volume = 0.5 })
	end,
	stampede = function(fx)
		beast(fx, fx.part, UP * 0.6, 9, facesLeft(fx.dir), nil)
		follow(fx, { width = 3, life = 0.5, color = fx.c.main, strip = "smoke", core = false })
		fx:every(0.16, nil, function()
			local floor = Paint.ground(fx.part.Position)
			fx:puff("dust", { at = floor, amount = 4, dir = -fx.dir + UP, spread = 30, color = fx.c.deep })
		end)
		fx:voice("big")
	end,
	stampedeEnd = function(fx)
		appear(fx, fx.at, 1)
	end,
}

-- 8 Ferryman's Fare -------------------------------------------------------------------------------------------------------

Spirit["Ferryman's Fare"] = {
	cast = call,
	wisp = Spirit["Paper Crane"].wisp,
	drift = function(fx)
		local from = fx.data.from or fx.at
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k) + UP * math.sin(k * math.pi) * 2 + right() * math.sin(k * 9) * 0.6
		end, { time = 0.5, width = 0.9, life = 0.35, color = fx.c.main, strip = "smoke", puff = "mote" })
	end,
	coin = function(fx)
		local on = fx.target or fx.caster
		local goal = fx.at
		local part = walker(fx, function(_, k)
			goal = Paint.where(on) or goal
			local fall = math.clamp((k - 0.62) / 0.38, 0, 1)
			return (fx.at + UP * math.sin(math.min(1, k * 1.6) * math.pi) * 1.6):Lerp(goal, fall ^ 2)
		end, fx.time + 0.1)
		fx:flat(
			"coin",
			{ on = part, face = true, size = 1.7, time = fx.time + 0.1, spin = 700, color = WHITE, glow = 2.2 }
		)
		fx:flat(
			"glow",
			{ on = part, face = true, size = 3.4, time = fx.time + 0.1, color = fx.c.main, glow = 1.2, alpha = 0.4 }
		)
		fx:sound("glass_small", { volume = 0.5, pitch = 1.4 })
	end,
	paid = function(fx)
		local on = fx.target or fx.caster
		local at = Paint.where(on) or fx.at
		fx:ring({ at = at, from = 0.4, to = 3 + (fx.data.number or 0), time = 0.3, color = fx.c.core, thick = 0.2 })
		fx:puff("mote", { at = at, amount = 10, area = 1.4, dir = UP, spread = 25, color = fx.c.main })
		fx:aura({ target = on, time = 0.5, fill = 0.6 })
		fx:sound("buff", { volume = 0.5 })
	end,
}

-- 9 Lantern Mouth ---------------------------------------------------------------------------------------------------------

Spirit["Lantern Mouth"] = {
	cast = call,
	lantern = function(fx)
		fx:figure("lantern", { on = fx.part, size = 3.6, color = LAMP, glow = 1.7, bob = 0.25 })
		fx:flat("eye", { on = fx.part, offset = UP * 0.1, face = true, size = 1.2, color = DARK, glow = 1, bob = 0.25 })
		fx:flat("glow", { on = fx.part, face = true, size = 6, color = LAMP, glow = 0.7, alpha = 0.6, bob = 0.25 })
		fx:light({ on = fx.part, range = 14, color = LAMP })
		fx:flat(
			"ringBroken",
			{ at = Paint.ground(fx.at) + UP * 0.12, size = 8, spin = 12, color = fx.c.main, alpha = 0.55 }
		)
		fx:sound("trap_set", { volume = 0.4 })
		fx:onEnd(function(how)
			fx:flutter("page", { at = fx.part.Position, amount = 8, size = 0.7, color = LAMP })
			fx:sound(if how == "break" then "snap" else "vanish", { volume = 0.4 })
		end)
	end,
	lick = function(fx)
		local from, on = fx.data.from or fx.at, fx.target
		fx:beam(from - UP * 0.6, function()
			return Paint.where(on) or fx.at
		end, {
			width = 1.2,
			time = fx.time,
			color = Color3.fromHex("ff8fa8"),
			strip = "ribbon",
			sag = -2,
			wave = 0.5,
			taper = false,
		})
		if on then
			for i = 0, 1 do
				fx:spiral({
					on = on,
					from = 1.9,
					to = 1.7,
					up = 2.4,
					turns = 1.5,
					phase = i * 0.5,
					time = 0.3,
					life = 0.55,
					width = 0.7,
					color = Color3.fromHex("ff8fa8"),
				})
			end
		end
		fx:sound("trap_go", { volume = 0.5 })
	end,
}

-- 10 Drowned Hands --------------------------------------------------------------------------------------------------------

Spirit["Drowned Hands"] = {
	cast = call,
	ripples = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.15
		for i = 0, 2 do
			fx:after(i * 0.14, function()
				fx:flat(
					"ringThin",
					{ at = floor, size = fx.radius * (1 + i * 0.5), time = 0.5, from = 0.1, color = fx.c.main }
				)
			end)
		end
		fx:sound("splash_small", { volume = 0.4, pitch = 0.8 })
	end,
	water = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:flat(
			"markShadow",
			{ at = floor + UP * 0.1, size = r * 2.2, color = DARK, glow = 0.8, alpha = 0.1, fadeOut = 0.7 }
		)
		fx:flat(
			"markRipple",
			{ at = floor + UP * 0.16, size = r * 1.9, spin = 6, color = fx.c.main, glow = 1.2, alpha = 0.3 }
		)
		for i = 1, 10 do
			fx:after(i * 0.06, function()
				local far = r * (0.3 + (i * 0.37) % 0.62)
				fx:figure("reach", {
					at = floor + round(i, 10, far, i) + UP * 1.5,
					size = 2.6 + (i % 3) * 0.7,
					color = if i % 2 == 0 then fx.c.core else fx.c.main,
					glow = 1.5,
					alpha = 0.15,
					bob = 0.45,
					from = 0.1,
					fadeIn = 0.3,
					mirror = i % 2 == 0,
				})
			end)
		end
		fx:stream("mist", { rate = 6, area = r * 0.9, scale = 0.9, color = fx.c.deep })
		fx:hum(nil, 0.4)
	end,
	held = function(fx)
		for i = 0, 2 do
			fx:figure("reach", {
				at = fx.at + round(i, 3, 1.4) + UP * 2,
				size = 4,
				time = fx.time,
				from = 0.3,
				color = fx.c.core,
				glow = 1.8,
			})
		end
		fx:puff("drop", { at = fx.at + UP, amount = 10, area = 1.5, dir = UP, spread = 35, color = fx.c.main })
		fx:sound("splash_small", { volume = 0.5 })
	end,
}

-- 11 Clay Watchman --------------------------------------------------------------------------------------------------------

Spirit["Clay Watchman"] = {
	[""] = nothing,
	cast = call,
	heave = function(fx)
		fx:crater({ at = fx.at, radius = 4.5, amount = 9, time = 1.6 })
		fx:puff(
			"dust",
			{ at = Paint.ground(fx.at), amount = 14, area = 4, dir = UP, spread = 50, scale = 1.3, color = CLAY }
		)
		fx:shake(0.4, fx.at)
		fx:sound("rumble", { volume = 0.5 })
		fx:voice("big")
	end,
	watchman = function(fx)
		local base = CFrame.lookAlong(Paint.ground(fx.at), fx.dir)
		local function lump(at: CFrame, size: Vector3, round0: boolean?, tint: number?)
			fx:solid({
				cf = base * at,
				size = size,
				round = round0,
				column = not round0,
				color = CLAY:Lerp(DARK, tint or 0),
				material = Enum.Material.Sandstone,
				rise = 0.35,
				sink = 0.6,
			})
		end
		-- A grave figure of baked clay: a bell skirt, banded drum body, stub arms and a hollow-eyed pot of a head.
		lump(CFrame.new(0, 0.5, 0), Vector3.new(6, 1, 6), nil, 0.25)
		lump(CFrame.new(0, 1.9, 0), Vector3.new(5, 2.2, 5), nil, 0.05)
		lump(CFrame.new(0, 3.2, 0), Vector3.new(5.3, 0.5, 5.3), nil, 0.35)
		lump(CFrame.new(0, 5.2, 0), Vector3.new(4.2, 3.8, 4.2))
		lump(CFrame.new(0, 7, 0), Vector3.new(4.5, 0.4, 4.5), nil, 0.35)
		for _, side in { -1, 1 } do
			lump(
				CFrame.new(side * 2.6, 5.6, -0.7) * CFrame.Angles(0.5, 0, side * 0.45),
				Vector3.new(1.4, 3.2, 1.4),
				nil,
				0.1
			)
			lump(
				CFrame.new(side * 0.6, 9.1, -1.22) * CFrame.Angles(math.pi / 2, 0, 0),
				Vector3.new(0.7, 0.5, 0.45),
				nil,
				0.95
			)
		end
		lump(CFrame.new(0, 7.6, 0), Vector3.new(1.8, 1, 1.8), nil, 0.2)
		lump(CFrame.new(0, 9, 0), Vector3.new(2.8, 2.2, 2.8))
		lump(CFrame.new(0, 10, 0), Vector3.new(2.8, 2, 2.8), true)
		lump(CFrame.new(0, 10.9, 0), Vector3.new(3.4, 0.35, 3.4), nil, 0.3)
		lump(CFrame.new(0, 8.4, -1.25) * CFrame.Angles(math.pi / 2, 0, 0), Vector3.new(0.9, 0.4, 0.3), nil, 0.95)
		for _, side in { -1, 1 } do -- the word on its brow, front and back
			fx:flat("markRunes", {
				at = (base * CFrame.new(0, 5.4, side * 2.2)).Position,
				dir = base.LookVector * -side,
				double = true,
				size = 1.6,
				color = fx.c.main,
				glow = 3,
				fadeIn = 0.6,
			})
		end
		for _, s in { -0.6, 0.6 } do
			fx:flat("glow", {
				at = (base * CFrame.new(s, 9.1, -1.7)).Position,
				face = true,
				size = 0.9,
				color = fx.c.core,
				glow = 3,
			})
		end
		fx:stream("dust", { rate = 4, area = 3, scale = 0.7, color = CLAY })
	end,
	crumble = function(fx)
		fx:shatter({ at = fx.at + UP * 5, amount = 14, color = CLAY })
		fx:puff("dust", { at = fx.at + UP * 4, amount = 16, area = 3, scale = 1.4, color = CLAY })
		fx:puff("mote", { at = fx.at + UP * 9, amount = 12, color = fx.c.main })
		fx:sound("rumble", { volume = 0.6, pitch = 0.9 })
	end,
}

-- 12 Door Guards ----------------------------------------------------------------------------------------------------------

Spirit["Door Guards"] = {
	[""] = nothing,
	cast = call,
	gate = function(fx)
		local a, b = Paint.ground(fx.data.from or fx.at), Paint.ground(fx.data.to or fx.at)
		local middle = (a + b) / 2
		fx:figure(
			"gate",
			{ at = middle + UP * 6, size = 15, tall = 0.85, time = fx.time, color = fx.c.deep, glow = 1.7, alpha = 0.3 }
		)
		for i, at in { a, b } do
			local inward = middle - at
			local left = facesLeft(inward)
			fx:figure("knight", {
				at = at + UP * 5,
				size = 9.5,
				time = fx.time,
				from = 0.4,
				color = if i == 1 then fx.c.main else fx.c.accent,
				glow = 1.9,
				bob = 0.12,
				mirror = left,
			})
			fx:ribbon(function(k) -- the weapons cross
				return at + UP * (1.5 + 8 * k) + inward * 1.25 * k
			end, { time = 0.25, width = 0.9, life = 0.6, color = fx.c.core })
			fx:beam(
				at + UP * 1.5,
				middle + UP * 7.5 + inward * 0.2,
				{ width = 0.6, time = fx.time, color = if i == 1 then fx.c.main else fx.c.accent, grow = 0.25 }
			)
			fx:puff("flame", { at = at + UP, amount = 9, area = 1.6, color = fx.c.main })
		end
		fx:beam(
			a + UP * 0.3,
			b + UP * 0.3,
			{ width = 1.6, time = fx.time, color = fx.c.main, strip = "smoke", taper = false, flow = 0.6 }
		)
		fx:sound("guard_up", { volume = 0.5, pitch = 0.8 })
		fx:voice("big")
	end,
	cross = function(fx)
		for _, tilt in { 45, 135 } do
			fx:slash({
				dir = fx.dir,
				radius = 4,
				arc = 130,
				tilt = tilt,
				width = 1,
				color = if tilt == 45 then fx.c.main else fx.c.accent,
			})
		end
		fx:puff("streak", { amount = 9, dir = fx.dir, spread = 40 })
		fx:sound("guard_hit", { volume = 0.6 })
		fx:shake(0.2, fx.at)
	end,
	blessed = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = fx.c.main, edge = fx.c.accent, fill = 0.92, line = 0.25 })
		fx:puff("mote", { at = Paint.where(on), amount = 8, area = 1.5, dir = UP, spread = 25, color = fx.c.main })
		fx:sound("buff", { volume = 0.35 })
	end,
}

-- 13 Understudy -----------------------------------------------------------------------------------------------------------

Spirit["Understudy"] = {
	cast = call,
	study = function(fx)
		local floor = Paint.ground(fx.at)
		local turn = fx.caster:GetPivot().Rotation
		appear(fx, floor + UP * 2, 0.6)
		-- it holds your outline
		fx:every(0.5, nil, function()
			fx:ghost({
				at = CFrame.new(floor + UP * 3) * turn,
				time = 0.9,
				color = fx.c.main,
				alpha = 0.45,
				drift = UP * 0.25,
			})
		end)
		fx:flat("ringBroken", { at = floor + UP * 0.12, size = 5, spin = -25, color = fx.c.accent, glow = 1.8 })
		fx:flat("glow", { at = floor + UP * 3, face = true, size = 6, color = fx.c.main, glow = 0.7, alpha = 0.65 })
		fx:sound("appear", { volume = 0.5 })
		fx:onEnd(function(how)
			if how == "played" then
				fx:flat("ringThin", { at = floor + UP * 0.2, size = 9, time = 0.4, color = fx.c.accent })
				fx:sound("clap", { volume = 0.4 })
			end
		end)
	end,
}

-- 14 Unwanted Lodger ------------------------------------------------------------------------------------------------------

Spirit["Unwanted Lodger"] = {
	cast = call,
	miss = function(fx)
		fx:puff("mist", { amount = 5, color = fx.c.deep })
		fx:sound("denied", { volume = 0.4 })
	end,
	enter = function(fx)
		local from = fx.data.from or fx.at
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k) + UP * math.sin(k * math.pi) * 3
		end, { time = 0.25, width = 1.8, life = 0.35, color = fx.c.main, strip = "smoke", puff = "mote" })
		fx:after(0.22, function()
			fx:spiral({
				on = fx.target,
				from = 2.6,
				to = 0.4,
				up = 1,
				turns = 2,
				time = 0.35,
				width = 0.7,
				color = fx.c.main,
				strip = "smoke",
			})
			fx:sound("breath", { volume = 0.6 })
		end)
	end,
	eyes = function(fx)
		local on = fx.target or fx.caster
		fx:aura({
			target = on,
			time = fx.time,
			color = fx.c.deep,
			edge = fx.c.main,
			fill = 0.45,
			line = 0.05,
			pulse = 1,
		})
		for _, s in { -0.8, 0.8 } do
			fx:flat("eye", {
				on = on,
				offset = UP * 4.6 + right() * s,
				face = true,
				size = 1.5,
				time = fx.time,
				bob = 0.15,
				color = fx.c.core,
				glow = 2.6,
			})
		end
		fx:stream(
			"smoke",
			{ on = on, rate = 5, time = fx.time, offset = CFrame.new(0, 2.5, 0), scale = 0.5, color = fx.c.deep }
		)
	end,
	betray = function(fx)
		local from = fx.data.from or fx.at
		local way = fx.at - from
		fx:beam(from, fx.at, { width = 1, time = 0.22, color = fx.c.main, strip = "smoke" })
		fx:slash({
			dir = if way.Magnitude > 0.1 then way.Unit else fx.dir,
			radius = 3,
			arc = 140,
			tilt = 50,
			width = 0.9,
			color = fx.c.accent,
		})
	end,
}

-- 15 Follower at the Back -------------------------------------------------------------------------------------------------

Spirit["Follower at the Back"] = {
	cast = call,
	follower = function(fx)
		local on = fx.target or fx.caster
		local at = on:GetPivot().Position
		local part = walker(fx, function()
			if on.Parent then
				-- beside the shoulder, so it never hides the one it guards
				at = at:Lerp((on:GetPivot() * CFrame.new(-2.6, 1.8, 2.2)).Position, 0.2)
			end
			return at
		end)
		fx:figure("man", { on = part, size = 7, color = fx.c.main, glow = 1.6, alpha = 0.35, bob = 0.15, fadeIn = 0.4 })
		fx:figure("lionFace", {
			on = part,
			offset = UP * 2.9,
			size = 3,
			color = fx.c.accent,
			glow = 1.8,
			alpha = 0.1,
			bob = 0.15,
			fadeIn = 0.4,
		})
		fx:stream(
			"flame",
			{ on = part, rate = 6, area = 1, scale = 0.6, offset = CFrame.new(0, -3, 0), color = fx.c.main }
		)
		fx:sound("summon", { volume = 0.5 })
		fx:onEnd(function()
			appear(fx, part.Position, 0.5)
			fx:sound("vanish", { volume = 0.4 })
		end)
	end,
	warned = function(fx)
		local on = fx.target or fx.caster
		local at = Paint.where(on) or fx.at
		local from = fx.data.from or at
		local dir = (from - at) * FLAT
		local way = if dir.Magnitude > 0.1 then dir.Unit else fx.dir
		fx:figure("lionFace", {
			at = at + way * 2.6 + UP,
			size = 4,
			time = 0.35,
			from = 0.7,
			color = if fx.data.behind then fx.c.accent else fx.c.main,
			glow = 2.4,
		})
		fx:sound("guard_hit", { volume = if fx.data.behind then 0.7 else 0.45 })
	end,
}

-- 16 Masked Dancer --------------------------------------------------------------------------------------------------------

Spirit["Masked Dancer"] = {
	cast = call,
	dancer = function(fx)
		local on = fx.target or fx.caster
		-- the mask comes down in front, then rests above the shoulder
		fx:figure("mask", { on = on, offset = UP * 5, size = 6, time = 0.8, from = 1.3, color = PAPER, glow = 2 })
		fx:after(0.6, function()
			fx:figure(
				"mask",
				{ on = on, offset = UP * 4.4, size = 2.4, time = fx.time - 0.6, color = PAPER, glow = 1.7, bob = 0.15 }
			)
		end)
		for i, s in { -1, 1, -0.4, 0.4 } do
			fx:beam(function()
				return (on:GetPivot() * CFrame.new(s, 1.3, 0.5)).Position
			end, function()
				local sway = math.sin(os.clock() * 4 + i) * 0.7
				return (on:GetPivot() * CFrame.new(s * 2.4 + sway, 0.4 - i * 0.5, 4.2)).Position
			end, { width = 0.8, color = if i % 2 == 0 then fx.c.accent else fx.c.main, strip = "ribbon", wave = 0.6 })
		end
		fx:aura({ target = on, fill = 0.92, line = 0.3 })
		fx:sound("summon", { volume = 0.5 })
		fx:voice("big")
		fx:onEnd(function()
			fx:shatter({ at = (Paint.where(on) or fx.at) + UP * 4.4, amount = 8, color = PAPER })
			fx:sound("glass_small", { volume = 0.5 })
		end)
	end,
	step = function(fx)
		fx:rush({ time = fx.time, color = fx.c.main, ghosts = 3, width = 0.9, puff = "mote" })
		fx:sound("dash", { volume = 0.4, pitch = 1.2 })
	end,
	swing = function(fx)
		local part, dir = fx.part, fx.dir
		local side = dir:Cross(UP)
		local last = part.Position
		fx:every(0.09, nil, function(i)
			if part.Parent then
				last = part.Position
			end
			fx:slash({
				at = last - dir * 2,
				dir = dir,
				radius = 3.8,
				arc = 130,
				tilt = if i % 2 == 0 then 50 else 40,
				back = i % 2 == 0,
				width = 1.2,
				color = if i % 2 == 0 then fx.c.accent else fx.c.main,
			})
		end)
		fx:figure("mask", { on = part, size = 3, color = PAPER, glow = 1.8, alpha = 0.3 })
		fx:puff("mote", { at = fx.at + side, amount = 6 })
		fx:voice("cast")
	end,
	swingEnd = function(fx)
		fx:puff("mote", { amount = 8, color = fx.c.main })
	end,
	cut = function(fx)
		fx:slash({ dir = fx.dir, radius = 2.6, arc = 130, tilt = 50, width = 0.7, color = fx.c.main })
	end,
}

-- 17 Empty Seat -----------------------------------------------------------------------------------------------------------

Spirit["Empty Seat"] = {
	seat = function(fx)
		local floor = Paint.ground(fx.at)
		local turn = fx.caster:GetPivot().Rotation
		fx:every(0.8, nil, function()
			fx:ghost({ at = CFrame.new(floor + UP * 1.8) * turn, time = 1.4, real = true, alpha = 0.1 })
		end)
		fx:flat("ringThin", { at = floor + UP * 0.12, size = 6, color = fx.c.main, glow = 2.2 })
		fx:flat("ringBroken", { at = floor + UP * 0.14, size = 7.4, spin = 20, color = fx.c.accent })
		fx:stream("mote", { rate = 5, area = 2.4, dir = UP, spread = 10, color = fx.c.main })
	end,
	soul = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = fx.c.main, edge = fx.c.core, fill = 0.2, line = 0 })
		fx:stream(
			"flame",
			{ on = on, rate = 12, area = 0.8, scale = 0.6, offset = CFrame.new(0, -2.4, 0), color = fx.c.main }
		)
		fx:sound("appear", { volume = 0.5 })
		fx:hum(nil, 0.3)
	end,
	slip = function(fx)
		local from = fx.data.from or fx.at
		fx:beam(from, fx.at, { width = 2, time = 0.3, color = fx.c.main, strip = "smoke" })
		fx:puff("mist", { at = from, amount = 6, color = fx.c.main })
		fx:sound("dash", { volume = 0.4 })
	end,
	snap = function(fx)
		local from = fx.data.from or fx.at
		fx:beam(from, fx.at, { width = 1.2, time = 0.3, color = fx.c.core, strip = "smoke" })
		fx:ring({ at = fx.at, from = 5, to = 0.5, time = 0.25, color = fx.c.main, thick = 0.25 })
		appear(fx, fx.at, 0.5)
		fx:sound("vanish", { volume = 0.5 })
	end,
}

-- 18 Long Way Home --------------------------------------------------------------------------------------------------------

Spirit["Long Way Home"] = {
	cast = call,
	thread = function(fx)
		local from, on = fx.data.from or fx.at, fx.target or fx.caster
		fx:beam(
			from,
			on,
			{ width = 0.35, time = fx.time, color = fx.c.core, strip = "thread", taper = false, grow = 0.3 }
		)
		fx:gather({ at = from, radius = 4, time = fx.time, color = fx.c.main, puff = "flame" })
		fx:figure("fox", {
			at = from,
			size = 5,
			time = fx.time,
			from = 0.4,
			color = fx.c.main,
			glow = 2,
			mirror = facesLeft((Paint.where(on) or from) - from),
		})
		fx:sound("breath", { volume = 0.5, pitch = 0.8 })
	end,
	spear = function(fx)
		local a, b = fx.data.from or fx.at, fx.data.to or fx.at
		local way = (b - a).Unit
		local part = walker(fx, function(_, k)
			return a:Lerp(b, k)
		end, 0.22)
		fx:figure("fox", {
			on = part,
			size = 7,
			time = 0.35,
			from = 0.9,
			fadeIn = 0.02,
			color = fx.c.core,
			glow = 2.6,
			mirror = facesLeft(way),
		})
		for i = 1, 3 do
			local side = (way:Cross(UP)) * (i - 2) * 1.4
			fx:ribbon(function(k)
				return a:Lerp(b, k) + side * math.sin(k * math.pi) + UP * math.sin(k * 9 + i) * 0.4
			end, {
				time = 0.22,
				width = if i == 2 then 3.6 else 1.6,
				life = 0.55,
				color = if i == 2 then fx.c.core else fx.c.main,
				strip = if i == 2 then "ray" else "flame",
				puff = "flame",
				rate = 60,
			})
		end
		fx:after(0.22, function()
			fx:ring({ at = b, dir = way, from = 0.6, to = 5, time = 0.3, color = fx.c.main, thick = 0.2 })
			appear(fx, b, 0.6)
		end)
		fx:shake(0.4, b)
		fx:voice("big")
	end,
}

-- 19 Night Parade ---------------------------------------------------------------------------------------------------------

local MARCH = {
	"umbrella",
	"manyBeast",
	"drum",
	"lantern",
	"ghost",
	"jar",
	"mask",
	"frog",
	"lantern",
	"puppet",
	"cat",
	"umbrella",
	"lute",
	"ox",
}

Spirit["Night Parade"] = {
	[""] = nothing,
	cast = call,
	announce = function(fx)
		local a, b = Paint.ground(fx.data.from or fx.at), Paint.ground(fx.data.to or fx.at)
		local side = (b - a):Cross(UP).Unit * fx.radius
		for _, s in { -1, 1 } do
			fx:beam(
				a + side * s + UP * 0.4,
				b + side * s + UP * 0.4,
				{ width = 0.5, time = fx.time + 5, color = LAMP, taper = false, grow = fx.time }
			)
			for i = 0, 4 do
				fx:after(i * 0.14, function()
					local at = a:Lerp(b, i / 4) + side * s * 1.05 + UP * 4
					fx:figure(
						"lantern",
						{ at = at, size = 2, time = 5.4 - i * 0.14, bob = 0.25, color = LAMP, glow = 2 }
					)
				end)
			end
		end
		for i = 0, 2 do
			fx:after(i * 0.28, function()
				fx:sound("stomp", { volume = 0.5, pitch = 0.9 + i * 0.08 })
				fx:ring({ at = a + UP * 0.5, from = 1, to = 6, time = 0.25, color = LAMP, thick = 0.2 })
			end)
		end
	end,
	parade = function(fx)
		local a, b = Paint.ground(fx.data.from or fx.at), Paint.ground(fx.data.to or fx.at)
		local way = b - a
		local side = way:Cross(UP).Unit
		local left = facesLeft(way)
		for i = 1, 22 do
			fx:after((i - 1) * 0.17, function()
				local lane, big = ((i * 2) % 5 - 2) * 1.9, 4 + (i * 3) % 4
				local part = walker(fx, function(age, k)
					return a + way * k + side * lane + UP * (big * 0.45 + math.abs(math.sin(age * 8 + i)) * 1.1)
				end, 1.9)
				local name = MARCH[(i - 1) % #MARCH + 1]
				fx:figure(name, {
					on = part,
					size = big,
					time = 1.9,
					color = if i % 3 == 0 then LAMP elseif i % 3 == 1 then fx.c.main else fx.c.accent,
					glow = 1.7,
					mirror = left,
				})
				if i % 4 == 0 then
					fx:stream("flame", { on = part, rate = 14, time = 1.7, scale = 0.7, color = fx.c.main })
				end
				if i % 2 == 0 then
					fx:sound("stomp", { at = a, volume = 0.3, pitch = 0.95 + (i % 4) * 0.05 })
				end
			end)
		end
		fx:beam(a + UP * 0.3, b + UP * 0.3, {
			width = fx.radius * 1.8,
			time = fx.time,
			color = fx.c.deep,
			strip = "smoke",
			taper = false,
			alpha = 0.35,
			flow = 1.6,
		})
		fx:shake(0.3, a)
		fx:voice("big")
	end,
}

-- 20 Last Candle ----------------------------------------------------------------------------------------------------------

local function flame(fx: Fx, on: Model, offset: Vector3, size: number, time: number)
	fx:flat(
		"glow",
		{ on = on, offset = offset, face = true, size = size * 2, time = time, color = LAMP, glow = 1.2, alpha = 0.4 }
	)
	fx:flat(
		"ember",
		{ on = on, offset = offset, face = true, size = size, tall = 1.6, time = time, color = LAMP, glow = 2.8 }
	)
end

Spirit["Last Candle"] = {
	candle = function(fx)
		local on, n = fx.target or fx.caster, fx.data.number or 1
		flame(fx, on, round(n, 7, 2.8) + UP * 2, 0.7, 1.6)
		fx:sound("chime_soft", { volume = 0.22, pitch = 0.8 + n * 0.08 })
	end,
	few = function(fx)
		local on, n = fx.target or fx.caster, fx.data.number or 0
		for i = 1, n do
			flame(fx, on, round(i, 7, 2.8) + UP * 1.6, 0.7, 0.8)
		end
		fx:puff("smoke", { at = fx:hand(), amount = 3, scale = 0.4, color = fx.c.deep })
		fx:sound("denied", { volume = 0.4 })
	end,
	snuff = function(fx)
		local on = fx.target or fx.caster
		for i = 1, 7 do
			local time = 0.2 + i * 0.1
			flame(fx, on, round(i, 7, 3.4) + UP * 1.8, 1, time)
			fx:after(time, function()
				fx:puff("smoke", {
					at = (Paint.where(on) or fx.at) + round(i, 7, 3.4) + UP * 2,
					amount = 1,
					scale = 0.4,
					color = WHITE,
				})
				fx:sound("breath", { volume = 0.16, pitch = 0.8 + i * 0.05 })
			end)
		end
		fx:tint(DARK, 0.25)
	end,
	matron = function(fx)
		local floor = Paint.ground(fx.at)
		local at = floor + UP * 12
		fx:flat(
			"markShadow",
			{ at = floor + UP * 0.12, size = fx.radius * 2.1, time = fx.time, color = DARK, glow = 0.7, alpha = 0.15 }
		)
		fx:flat(
			"ringBroken",
			{ at = floor + UP * 0.2, size = fx.radius * 2, time = fx.time, spin = 40, color = fx.c.main, glow = 2 }
		)
		fx:figure("ghost", {
			at = at,
			size = 20,
			tall = 1.15,
			time = fx.time,
			from = 0.5,
			bob = 0.5,
			color = fx.c.main,
			glow = 1.8,
			alpha = 0.15,
			fadeOut = 0.6,
		})
		for i = 1, 4 do -- her long hair
			local s = (i - 2.5) * 2.4
			fx:beam(at + UP * 7 + right() * s * 0.5, function()
				return at - UP * 6 + right() * (s * 2 + math.sin(os.clock() * 2.4 + i) * 1.5)
			end, {
				width = 2.2,
				time = fx.time,
				color = DARK,
				strip = "smoke",
				taper = false,
				wave = 1,
				alpha = 0.15,
				grow = 0.4,
			})
		end
		fx:puff("mist", { at = floor + UP * 2, amount = 14, scale = 2, area = 9, color = fx.c.deep })
		fx:lens(10, 1.2, 0)
		fx:sound("bell_low", { volume = 0.5, pitch = 0.6 })
		fx:sound("breath", { volume = 0.6, pitch = 0.6 })
	end,
}

local function sweep(fx: Fx, back: boolean)
	local floor = Paint.ground(fx.at)
	local camera = workspace.CurrentCamera
	local dir = if camera then (camera.CFrame.LookVector * FLAT).Unit else fx.dir
	local s = if back then -1 else 1
	for i = 1, 3 do
		fx:slash({
			at = floor + UP * (1.6 + i * 1.3),
			dir = dir,
			radius = fx.radius * (0.5 + i * 0.16),
			arc = 230,
			tilt = 8,
			back = back,
			time = 0.24,
			life = 0.4,
			width = 4.5 - i * 0.8,
			color = if i == 2 then fx.c.core else fx.c.main,
			strip = if i == 2 then "ray" else "smoke",
			puff = if i == 3 then "flame" else nil,
		})
	end
	local part = walker(fx, function(_, k)
		local a = (k - 0.5) * 2.6 * s
		return floor + UP * 5 + (dir * math.cos(a) + dir:Cross(UP) * math.sin(a)) * fx.radius * 0.8
	end, 0.35)
	fx:figure(
		"hand",
		{ on = part, size = 10, time = 0.4, from = 0.8, fadeIn = 0.03, color = fx.c.core, glow = 2.2, mirror = back }
	)
	fx:puff("streak", { at = floor + UP * 2, amount = 16, area = 8, scale = 1.4, color = fx.c.accent })
	fx:ring({ at = floor + UP * 0.6, from = 4, to = fx.radius, time = 0.35, color = fx.c.main, thick = 0.5 })
	fx:light({ at = floor + UP * 5, range = 30 })
	fx:shake(0.6, fx.at)
	fx:voice("big")
end

Spirit["Last Candle"].sweepRight = function(fx)
	fx:impact()
	sweep(fx, false)
end
Spirit["Last Candle"].sweepLeft = function(fx)
	sweep(fx, true)
end

return Spirit
