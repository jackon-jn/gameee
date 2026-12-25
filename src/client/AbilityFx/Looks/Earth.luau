--!strict
-- How each Earth ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Earth here is weight: slabs and blocks come up from below, amber light sits in the seams, dust hangs low and falls.
local Debris = game:GetService("Debris")
local Paint = require(script.Parent.Parent.Paint)
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

type Fx = Paint.Fx

local Earth: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local M = Enum.Material
local ROCK = M.Concrete -- the map darkens Slate, Rock, Sandstone and Mud to near black
local STONE = Color3.fromHex("d0a272")
local DARK = Color3.fromHex("9c7450")
local PALE = Color3.fromHex("ecd0a4")
local AMBER = Color3.fromHex("ffb13d")
local EMBER = Color3.fromHex("e8741a") -- glowing seams: a lighter amber turns to flat yellow on a solid
local DUST = Color3.fromHex("c9a77c")
local SHADE = Color3.fromHex("1d1510")
local MOSS = Color3.fromHex("8b9a58")
local TONES = { STONE, DARK, PALE, STONE }

-- Shared pieces -----------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- The turn that makes a picture on the ground point along `dir`.
local function heading(dir: Vector3): number
	return math.deg(math.atan2(-dir.X, dir.Z))
end

local function flatDir(dir: Vector3): Vector3
	local way = dir * FLAT
	return if way.Magnitude > 0.05 then way.Unit else Vector3.zAxis
end

local function limb(target: Model?, name: string): BasePart?
	local part = target and (target:FindFirstChild(name) or target.PrimaryPart)
	return if part and part:IsA("BasePart") then part else nil
end

local function solid(fx: Fx, options: any): BasePart?
	options.material = options.material or ROCK
	return fx:solid(options)
end

local function shatter(fx: Fx, options: any)
	options.material = options.material or ROCK
	fx:shatter(options)
end

-- Where a wall stands. fx.at moves to the middle of its body.
local function footOf(fx: Fx): Vector3
	return if typeof(fx.data.at) == "Vector3" then fx.data.at else Paint.ground(fx.at)
end

-- An invisible part to hang pieces on; fx:each moves it. It goes with the look, or after `time` seconds.
local function pivot(fx: Fx, at: Vector3, time: number?): BasePart
	local part = Kit.part("Pivot")
	part.Size, part.Transparency = Vector3.one * 0.05, 1
	part.CFrame = CFrame.new(at)
	if time then
		Debris:AddItem(part, time + 0.3)
	else
		fx:onEnd(function()
			Debris:AddItem(part, 0.8)
		end)
	end
	return part
end

-- A rock: three blocks grown into each other, never a plain cube.
local function rock(fx: Fx, on: BasePart, size: number, cf: CFrame?, time: number?)
	local base = cf or CFrame.new()
	for i = 1, 3 do
		solid(fx, {
			on = on,
			cf = base * CFrame.Angles(i * 0.7, i * 1.1, i * 0.5),
			size = Vector3.new(1.15, 0.9, 0.8) * size * (1.08 - i * 0.06),
			color = TONES[i],
			time = time,
			rise = 0.03,
			sink = 0.05,
		})
	end
end

-- The rock rolls over its own front while it flies.
local function tumble(fx: Fx, speed: number)
	fx:each(nil, function(_, _, age)
		local way = flatDir(fx.dir)
		fx.part.CFrame = CFrame.lookAlong(fx.part.Position, way) * CFrame.Angles(-age * speed, 0, 0)
		return nil
	end)
end

local function wake(fx: Fx, width: number)
	local part, last = fx.part, fx.part.Position
	fx:ribbon(function()
		last = if part.Parent then part.Position else last
		return last
	end, {
		time = math.min(fx.time, 6),
		width = width,
		life = 0.28,
		strip = "smoke",
		color = DUST,
		tail = DARK,
		core = false,
		bright = 1.2,
	})
end

-- Low dust that rolls outward over the ground.
local function skirt(fx: Fx, at: Vector3, r: number, amount: number)
	fx:puff("dust", {
		at = Paint.ground(at) + UP * 0.5,
		amount = amount,
		scale = 0.8 + r * 0.07,
		area = r * 0.5,
		color = DUST,
	})
end

-- Light in the broken ground, gone before the stones are.
local function seams(fx: Fx, at: Vector3, size: number, time: number?)
	fx:mark("crack", { at = at, size = size, time = time or 1.6, color = AMBER, glow = 2.4, fadeOut = 0.8 })
end

-- A blow into the ground, drawn in order: flash, seams, slabs that tip up, stones, dust.
local function thump(fx: Fx, power: number)
	local r, floor = fx.radius, Paint.ground(fx.at)
	fx:puff("glow", { at = floor + UP, amount = 1, scale = r * 0.35 })
	fx:puff("streak", {
		at = floor + UP,
		amount = 6 + 9 * power,
		scale = 0.7 + r * 0.05,
		dir = UP,
		spread = 70,
		color = AMBER,
	})
	seams(fx, floor, r * 2)
	fx:after(0.03, function()
		fx:crater({ at = floor, radius = r * 0.6, amount = 5 + 5 * power, time = 1.4 + power })
		fx:ring({
			at = floor + UP * 0.4,
			from = r * 0.3,
			to = r * 1.25,
			time = 0.32,
			color = DUST,
			thick = 0.35,
			alpha = { 0.35, 0.6, 1 },
		})
		skirt(fx, floor, r, 6 + 8 * power)
	end)
	shatter(fx, {
		at = floor + UP,
		amount = 5 + 7 * power,
		size = 0.5 + r * 0.05,
		color = STONE,
		speed = 14 + 10 * power,
	})
	fx:shake(0.12 + 0.25 * power, floor)
end

-- What a cast does at the feet: the ground answers before the hand does.
local function stamp(fx: Fx, size: number, pitch: number?)
	local feet = Paint.ground(fx.caster:GetPivot().Position)
	seams(fx, feet, size, 0.7)
	fx:puff("dust", { at = feet + UP * 0.3, amount = 5, scale = 0.7, area = 1.6, color = DUST })
	for i = 1, 3 do
		local out = round(i, 3, 1.9, size)
		solid(fx, { at = feet + out, size = Vector3.new(0.7, 0.8, 0.6), color = TONES[i], time = 0.5, rise = 0.1 })
	end
	fx:voice("cast", { pitch = pitch or 1 })
end

-- A slab that tips out of the ground, leaning along `lean`.
local function slab(fx: Fx, at: Vector3, lean: Vector3, size: Vector3, time: number, angle: number?)
	local foot = Paint.ground(at)
	solid(fx, {
		cf = CFrame.lookAlong(foot + UP * size.Y * 0.35, flatDir(lean)) * CFrame.Angles(-(angle or 0.45), 0, 0),
		size = size,
		color = TONES[math.random(1, 4)],
		time = time,
		rise = 0.09,
		sink = 0.4,
	})
end

-- A clay weight that lands on somebody (Heavy made visible).
local function burden(fx: Fx, target: Model?, amount: number)
	local on = target or fx.target
	if on then
		fx:stream("dust", { on = on, rate = 8 * amount, time = 0.7, area = 1.4, color = DUST, scale = 0.6 })
	end
end

local function fizzle(fx: Fx)
	fx:puff("dust", { at = Paint.ground(fx.at) + UP * 0.4, amount = 6, color = DUST })
	fx:sound("denied", { volume = 0.5 })
end

-- 1 Lofted Boulder --------------------------------------------------------------------------------------------------------

Earth["Lofted Boulder"] = {
	cast = function(fx)
		stamp(fx, 5)
	end,
	-- It pops out of the ground and hangs for a blink, turning.
	rise = function(fx)
		local foot, r = fx.at, fx.radius
		local stone = pivot(fx, foot, fx.time)
		fx:crater({ at = foot, radius = r * 1.1, amount = 6, time = 1.2 })
		seams(fx, foot, r * 4, 0.9)
		skirt(fx, foot, r * 2, 8)
		rock(fx, stone, r * 1.6, nil, fx.time + 0.03)
		fx:each(fx.time + 0.05, function(k, _, age)
			local lift = 1 - (1 - math.min(1, k * 1.6)) ^ 3
			stone.CFrame = CFrame.new(foot + UP * (3.4 * lift)) * CFrame.Angles(-age * 5, age * 2, 0)
			return nil
		end)
	end,
	boulder = function(fx)
		local size = fx.data.size or 1.7
		tumble(fx, 9)
		rock(fx, fx.part, size * 1.6)
		fx:flat("markCrack", { on = fx.part, face = true, size = size * 1.7, color = AMBER, glow = 2.6, spin = 200 })
		wake(fx, size * 1.7)
		fx:stream("dust", { rate = 24, scale = 0.7, color = DUST })
		-- The punch that sends it.
		local hand = fx.at - fx.dir * size
		fx:ring({ at = hand, dir = fx.dir, from = 0.5, to = size * 2.4, time = 0.2, color = fx.c.core, thick = 0.2 })
		fx:puff("streak", { at = hand, dir = fx.dir, spread = 40, amount = 10, color = AMBER })
		fx:shake(0.12, fx.at)
		fx:sound("stomp", { at = fx.at, volume = 0.7, pitch = 1.1 })
	end,
	boulderEnd = function() end,
	["break"] = function(fx)
		thump(fx, 0.7)
		shatter(fx, { amount = 10, size = 1.1, speed = 22, color = PALE })
		fx:voice("big", { volume = 0.8 })
	end,
	chunk = function(fx)
		tumble(fx, 14)
		rock(fx, fx.part, 0.95)
		wake(fx, 0.7)
	end,
	chunkEnd = function(fx)
		shatter(fx, { amount = 4, size = 0.4, speed = 9 })
		fx:puff("dust", { amount = 4, color = DUST })
	end,
}

-- 2 Slab Rider --------------------------------------------------------------------------------------------------------------

Earth["Slab Rider"] = {
	cast = function(fx)
		stamp(fx, 6, 0.95)
	end,
	-- The slab under the feet, its broken nose ploughing, and the furrow it leaves.
	ride = function(fx)
		local on = fx.part
		local root = limb(fx.caster, "HumanoidRootPart")
		if root then
			solid(fx, { on = root, cf = CFrame.new(0, -3.15, 0.2), size = Vector3.new(4.6, 0.7, 6.4), color = STONE })
			solid(fx, {
				on = root,
				cf = CFrame.new(0, -2.85, -3.5) * CFrame.Angles(0.5, 0, 0),
				size = Vector3.new(4.2, 0.6, 2.2),
				color = PALE,
			})
			for side = -1, 1, 2 do
				solid(fx, {
					on = root,
					cf = CFrame.new(side * 2.3, -2.9, -1.4) * CFrame.Angles(0.1, side * 0.25, side * 0.35),
					size = Vector3.new(0.7, 0.8, 4),
					color = DARK,
				})
			end
		end
		fx:stream("dust", { on = on, rate = 34, scale = 1.1, area = 2, offset = CFrame.new(0, -2.6, 0), color = DUST })
		local last = fx.at
		fx:every(0.09, nil, function(i)
			if not fx.alive then
				return
			end
			local way = (fx.at - last) * FLAT
			last = fx.at
			if way.Magnitude < 1 then
				return
			end
			local dir = way.Unit
			local side = dir:Cross(UP) * (if i % 2 == 0 then 1 else -1)
			slab(fx, fx.at - dir * 4 + side * 2.7, side, Vector3.new(2.6, 1.5, 0.7), 0.8, 0.7)
			if i % 3 == 0 then
				fx:mark("crack", { at = fx.at - dir * 5, size = 7, time = 1.4, color = SHADE })
			end
		end)
		fx:hum(nil, 0.8)
		fx:onEnd(function()
			shatter(fx, { at = fx.at - UP * 2, amount = 10, size = 1, speed = 15 })
			skirt(fx, fx.at, 4, 8)
			fx:sound("stomp", { volume = 0.7 })
		end)
	end,
	crash = function(fx)
		thump(fx, 0.8)
		fx:voice("big", { volume = 0.8 })
	end,
}

-- 3 Kickstone Wall ------------------------------------------------------------------------------------------------------------

Earth["Kickstone Wall"] = {
	cast = function(fx)
		stamp(fx, 5, 0.92)
	end,
	-- Three rows of dressed stone, each row stepping over the seam below it.
	wall = function(fx)
		local size: Vector3 = fx.data.size
		local frame = CFrame.lookAlong(footOf(fx), fx.dir)
		local high = size.Y / 3
		for row = 0, 2 do
			local blocks = if row % 2 == 0 then 4 else 5
			local wide = size.X / 4
			fx:after(row * 0.05, function()
				for i = 1, blocks do
					local x = (i - (blocks + 1) / 2) * wide
					local half = blocks == 5 and (i == 1 or i == 5)
					if half then
						x -= math.sign(x) * wide / 4
					end
					solid(fx, {
						cf = frame * CFrame.new(x, high * (row + 0.5), ((i + row) % 3 - 1) * 0.16),
						size = Vector3.new((if half then wide / 2 else wide) - 0.14, high - 0.12, size.Z),
						color = TONES[(i + row * 2) % 4 + 1],
						rise = 0.14 + row * 0.03,
					})
				end
			end)
		end
		-- Light behind the joints, brightest while it stacks.
		for side = -1, 1, 2 do
			fx:flat("markCrack", {
				at = frame * Vector3.new(0, size.Y * 0.5, side * (size.Z / 2 + 0.1)),
				dir = fx.dir * -side,
				size = size.X * 0.8,
				tall = 0.6,
				color = AMBER,
				glow = 1.8,
				alpha = 0.35,
			})
		end
		skirt(fx, fx.at, size.X * 0.6, 14)
		fx:shake(0.2, fx.at)
		fx:sound("stomp", { at = fx.at })
		fx:onEnd(function(how)
			if how == "break" then
				shatter(fx, { at = frame * Vector3.new(0, 4, 0), amount = 18, size = 1.4, area = 5, speed = 16 })
				fx:sound("guard_break", { volume = 0.7 })
			end
			skirt(fx, fx.at, size.X * 0.6, 8)
		end)
	end,
	kick = function(fx)
		fx:slash({
			at = fx.at + UP * 2,
			dir = fx.dir,
			radius = 5,
			arc = 130,
			tilt = 40,
			width = 1.2,
			color = AMBER,
		})
		fx:puff("dust", { at = fx.at + UP * 2, amount = 16, dir = fx.dir, spread = 40, scale = 1.4, color = DUST })
		fx:shake(0.3, fx.at)
		fx:sound("stomp", { at = fx.at, volume = 0.9 })
		fx:voice("hit", { volume = 0.8 })
	end,
	block = function(fx)
		tumble(fx, 6)
		solid(fx, { on = fx.part, size = Vector3.new(2.8, 2.5, 2), color = TONES[math.random(1, 4)], rise = 0.02 })
		wake(fx, 1.7)
	end,
	blockEnd = function(fx)
		shatter(fx, { amount = 6, size = 0.9, speed = 16 })
		fx:puff("dust", { amount = 6, scale = 1.1, color = DUST })
	end,
}

-- 4 Through the Soles --------------------------------------------------------------------------------------------------------

Earth["Through the Soles"] = {
	cast = function(fx)
		fx:voice("cast", { pitch = 0.9 })
	end,
	-- Two stone boots and rings pressed into the ground: the stance, not a shell.
	rooted = function(fx)
		local feet = Paint.ground(fx.at)
		for side = -1, 1, 2 do
			local leg = limb(fx.caster, if side < 0 then "Left Leg" else "Right Leg")
			if leg then
				solid(fx, { on = leg, cf = CFrame.new(0, -0.7, 0), size = Vector3.new(1.3, 0.8, 1.4), color = STONE })
				solid(fx, { on = leg, cf = CFrame.new(0, -0.15, 0), size = Vector3.new(1.15, 0.3, 1.2), color = DARK })
			end
		end
		fx:sigil({ at = feet, size = 11, spin = 0, alpha = 0.05 })
		for i = 1, 6 do
			local out = round(i, 6, 1)
			slab(fx, feet + out * 3, -out, Vector3.new(2.2, 1.7, 0.7), math.min(fx.time, 6), 0.5)
		end
		fx:sound("guard_up", { volume = 0.7, pitch = 0.8 })
		fx:onEnd(function(how)
			if how == "break" then
				shatter(fx, { at = feet + UP, amount = 10 })
				fx:sound("guard_break", { volume = 0.7 })
			end
		end)
	end,
	blocked = function(fx)
		fx:puff("dust", { at = Paint.ground(fx.at) + UP * 0.3, amount = 8, color = DUST })
		fx:puff("streak", { amount = 5, dir = -UP, spread = 25, color = AMBER })
		fx:sound("guard_hit", { volume = 0.7, pitch = 0.8 })
	end,
	-- The blow travels under the floor: humps that run from one to the other.
	ripple = function(fx)
		local from: Vector3, to = fx.data.from, fx.to
		for i = 1, 6 do
			fx:after(fx.time * i / 7, function()
				local at = from:Lerp(to, i / 6)
				slab(fx, at, to - from, Vector3.new(2.4, 0.9, 1), 0.35, 0.3)
				seams(fx, at, 3.4, 0.6)
			end)
		end
		fx:sound("rumble", { at = from, volume = 0.5 })
	end,
	erupt = function(fx)
		thump(fx, 0.8)
		local floor = Paint.ground(fx.at)
		for i = 1, 5 do
			local out = round(i, 5, 1, 0.3)
			slab(fx, floor + out * 1.6, out, Vector3.new(1.8, 4.6, 0.9), 0.8, 0.35)
		end
		fx:puff("dust", { at = floor, amount = 12, dir = UP, spread = 20, speed = { 14, 30 }, color = DUST })
		fx:voice("big", { volume = 0.8 })
	end,
}

-- 5 Soft Ground ---------------------------------------------------------------------------------------------------------------

Earth["Soft Ground"] = {
	cast = function(fx)
		fx:puff("dust", { at = Paint.ground(fx:hand(0)) + UP * 0.4, amount = 8, color = DUST })
		fx:voice("cast", { pitch = 1.1, volume = 0.8 })
	end,
	-- A shallow dish of sand that keeps trickling inward. Readable, but quiet.
	soft = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		solid(fx, {
			at = floor - UP * 0.1,
			size = Vector3.new(r * 2, 0.35, r * 2),
			column = true,
			color = PALE,
			material = ROCK,
			sink = 0.8,
		})
		fx:flat(
			"markRipple",
			{ at = floor + UP * 0.32, size = r * 2, color = SHADE, glow = 0.8, spin = -14, alpha = 0.1 }
		)
		fx:flat(
			"ringBroken",
			{ at = floor + UP * 0.36, size = r * 2.05, color = AMBER, glow = 2, spin = 9, alpha = 0.1 }
		)
		fx:stream(
			"dust",
			{ rate = 9, area = r, inward = true, scale = 0.45, color = PALE, offset = CFrame.new(0, 0.4, 0) }
		)
		fx:every(1.1, nil, function(i)
			if fx.alive then
				local out = round(i, 5, r * 0.95, i)
				fx:ribbon(function(k)
					return floor + UP * 0.25 + CFrame.Angles(0, k * 2.2, 0):VectorToWorldSpace(out) * (1 - k * 0.85)
				end, { time = 0.9, width = 0.35, life = 0.35, color = PALE, core = false, flat = UP, bright = 1 })
			end
		end)
		fx:sound("trap_set", { volume = 0.5, pitch = 0.8 })
	end,
	sink = function(fx)
		local on = fx.target or fx.caster
		local floor = Paint.ground(fx.at)
		for i = 1, 7 do
			local out = round(i, 7, 1)
			slab(fx, floor + out * 1.9, -out, Vector3.new(1.9, 1.7, 0.6), 1.1, 0.25)
		end
		fx:gather({ at = floor + UP * 0.4, radius = 5, time = 0.3, color = PALE, puff = "dust" })
		skirt(fx, floor, 3.5, 10)
		fx:flat("markRipple", { at = floor + UP * 0.2, size = 9, time = 1, color = AMBER, glow = 1.6 })
		burden(fx, on, 2)
		fx:sound("trap_go", { volume = 0.7, pitch = 0.7 })
		fx:voice("hit", { volume = 0.8 })
	end,
}

-- 6 One Word Giant --------------------------------------------------------------------------------------------------------------

Earth["One Word Giant"] = {
	cast = function(fx)
		stamp(fx, 7, 0.85)
		fx:flat(
			"circleEarth",
			{ at = fx:hand() + fx.dir, dir = fx.dir, double = true, size = 2, time = 0.5, color = AMBER }
		)
	end,
	-- Clay body, block head, the word burning on its brow. Arms and legs swing while it walks.
	golem = function(fx)
		local on, s = fx.part, fx.radius / 5
		local function part(cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?): any
			local options: any =
				{ on = on, cf = cf, size = size * s, color = color, material = material or ROCK, rise = 0.5 }
			solid(fx, options)
			return options
		end
		part(CFrame.new(0, 0.9 * s, 0), Vector3.new(3.8, 2.6, 2.3), STONE)
		part(CFrame.new(0, -0.7 * s, 0), Vector3.new(2.5, 1, 1.8), DARK)
		part(CFrame.new(0, 2.8 * s, -0.4 * s), Vector3.new(1.7, 1.5, 1.6), PALE)
		part(CFrame.new(-1.3 * s, 2.3 * s, 0.2) * CFrame.Angles(0, 0, 0.3), Vector3.new(1.8, 0.7, 2), MOSS, M.Grass)
		local arms, legs = {}, {}
		for side = -1, 1, 2 do
			arms[side] = part(CFrame.new(), Vector3.new(1.2, 3.6, 1.3), DARK)
			legs[side] = part(CFrame.new(), Vector3.new(1.2, 1.9, 1.4), STONE)
		end
		local brow = CFrame.new(0, 3 * s, -1.24 * s)
		for i = -1, 1 do
			solid(fx, {
				on = on,
				cf = brow * CFrame.new(i * 0.38 * s, 0, 0) * CFrame.Angles(0, 0, i * 0.5),
				size = Vector3.new(0.12, 0.7 - math.abs(i) * 0.2, 0.1) * s,
				color = EMBER,
				material = M.Neon,
			})
		end
		fx:light({ on = on, range = 9, color = AMBER, power = 0.6 })
		local last, walk, moved = on.Position, 0, 0
		fx:each(nil, function(_, dt)
			local step = ((on.Position - last) * FLAT).Magnitude
			last = on.Position
			moved += (math.clamp(step / math.max(dt, 0.001) / 10, 0, 1) - moved) * math.min(1, dt * 6)
			walk += dt * 7
			for side = -1, 1, 2 do
				local swing = math.sin(walk) * 0.6 * moved * side
				arms[side].cf = CFrame.new(side * 2.5 * s, 1.9 * s, 0)
					* CFrame.Angles(swing, 0, side * 0.12)
					* CFrame.new(0, -1.5 * s, 0)
				legs[side].cf = CFrame.new(side * 0.95 * s, -0.9 * s, 0)
					* CFrame.Angles(-swing, 0, 0)
					* CFrame.new(0, -0.7 * s, 0)
			end
			return nil
		end)
		fx:every(0.45, nil, function()
			if fx.alive and moved > 0.4 then
				fx:puff("dust", { at = Paint.ground(fx.at) + UP * 0.3, amount = 4, color = DUST })
				fx:sound("stomp", { volume = 0.25, pitch = 0.8 })
			end
		end)
		fx:crater({ radius = 3.5, amount = 8, time = 1.6 })
		skirt(fx, fx.at, 5, 12)
		fx:sound("summon", { volume = 0.7, pitch = 0.7 })
		fx:shake(0.2, fx.at)
		fx:onEnd(function()
			shatter(fx, { amount = 18, size = 1.5, area = 1.6, speed = 10, time = 1.2 })
			skirt(fx, fx.at, 5, 12)
			fx:sound("guard_break", { volume = 0.6, pitch = 0.8 })
		end)
	end,
	-- The word lights up over its brow: a ring for guard, a cross for break, a bar for carry.
	order = function(fx)
		local top = fx.at + UP * 5
		fx:flat("circleEarth", { at = top, face = true, size = 3.4, time = 0.7, color = AMBER, glow = 2.4, from = 1.6 })
		fx:ring({ at = top, from = 0.5, to = 3, time = 0.25, color = AMBER, thick = 0.15 })
		fx:sound("ready", { at = top, volume = 0.6, pitch = 0.8 })
	end,
	fist = function(fx)
		local from: Vector3 = fx.data.from
		local side = flatDir(fx.at - from):Cross(UP)
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k) + UP * (3 + 4 * math.sin(k * math.pi)) * (1 - k * 0.7) + side * 1.5 * (1 - k)
		end, { time = fx.time, width = 1.8, life = 0.2, strip = "smoke", color = DUST, core = false, bright = 1.2 })
	end,
	pound = function(fx)
		thump(fx, 0.6)
		fx:voice("hit")
	end,
}

-- 7 Rising Seat -------------------------------------------------------------------------------------------------------------------

Earth["Rising Seat"] = {
	cast = function(fx)
		stamp(fx, 4, 1.05)
	end,
	-- Four seams close to a square: get off it.
	square = function(fx)
		local floor, r = Paint.ground(fx.at) + UP * 0.25, fx.radius
		for i = 0, 3 do
			local a, b = CFrame.Angles(0, i * math.pi / 2, 0), CFrame.Angles(0, (i + 1) * math.pi / 2, 0)
			local corner = Vector3.new(r, 0, r)
			fx:beam(floor + a * corner, floor + b * corner, {
				width = 0.55,
				time = fx.time + 0.05,
				color = AMBER,
				taper = false,
				grow = fx.time * 0.8,
			})
		end
		fx:stream("mote", { rate = 24, area = r, color = AMBER, speed = { 3, 7 }, dir = UP, spread = 5 })
		fx:stream("dust", { rate = 14, area = r, color = DUST, scale = 0.7 })
		fx:sound("rumble", { volume = 0.5 })
	end,
	-- The pillar itself, a little ahead of the solid one the server puts there.
	lift = function(fx)
		local floor = Paint.ground(fx.at)
		solid(fx, {
			cf = CFrame.new(floor + UP * 7.4),
			size = Vector3.new(6, 14.8, 6),
			color = STONE,
			time = fx.time + 0.12,
			rise = fx.time,
			sink = 0.02,
		})
		fx:crater({ at = floor, radius = 4.5, amount = 9, time = 2.5 })
		skirt(fx, floor, 5, 14)
		fx:puff("streak", { at = floor, amount = 12, dir = UP, spread = 25, color = AMBER })
		fx:shake(0.3, floor)
		fx:voice("big", { volume = 0.7 })
	end,
	seat = function(fx)
		local size: Vector3 = fx.data.size
		local frame = CFrame.lookAlong(footOf(fx), fx.dir)
		for i = 0, 3 do
			local high = size.Y / 4
			solid(fx, {
				cf = frame * CFrame.new(0, high * (i + 0.5), 0) * CFrame.Angles(0, (i % 2) * 0.09 - 0.045, 0),
				size = Vector3.new(size.X - i * 0.25, high - 0.1, size.Z - i * 0.25),
				color = TONES[i + 1],
				rise = 0.01,
			})
		end
		for side = -1, 1, 2 do
			fx:flat("markCrack", {
				at = frame * Vector3.new(0, 7, side * (size.Z / 2 + 0.08)),
				dir = fx.dir * -side,
				size = 5,
				tall = 2,
				color = AMBER,
				glow = 2,
			})
		end
		fx:stream("dust", { rate = 6, area = 3, scale = 0.5, color = DUST, offset = CFrame.new(0, 5, 0) })
		fx:onEnd(function()
			shatter(
				fx,
				{ at = frame * Vector3.new(0, 8, 0), amount = 22, size = 1.9, area = 3, speed = 13, time = 1.1 }
			)
			skirt(fx, fx.at, 6, 16)
			fx:sound("guard_break", { volume = 0.8, pitch = 0.8 })
			fx:shake(0.3, fx.at)
		end)
	end,
	thud = function(fx)
		fx.radius = 5
		thump(fx, 0.8)
		fx:freeze(0.05)
		fx:voice("hit")
	end,
}

-- 8 Gathered Knuckles ---------------------------------------------------------------------------------------------------------------

Earth["Gathered Knuckles"] = {
	-- Pebbles leave the ground and run up the arms.
	cast = function(fx)
		local feet = Paint.ground(fx.caster:GetPivot().Position)
		for i = 1, 8 do
			local out = round(i, 8, 3.4, 0.3)
			local side = if i % 2 == 0 then 1 else -1
			local pebble = pivot(fx, feet + out, 0.45)
			solid(fx, {
				on = pebble,
				cf = CFrame.new(),
				size = Vector3.new(0.6, 0.5, 0.5),
				color = TONES[i % 4 + 1],
				time = 0.4,
				sink = 0.05,
			})
			fx:each(0.4, function(k)
				local from = feet + out + UP * 0.4
				local to = Paint.hand(fx.caster, if side > 0 then nil else -1)
				pebble.CFrame = CFrame.new(from:Lerp(to, k * k) + UP * math.sin(k * math.pi))
					* CFrame.Angles(k * 6, k * 4, 0)
				return nil
			end)
		end
		fx:puff("dust", { at = feet + UP * 0.3, amount = 8, area = 3, color = DUST })
		fx:voice("cast", { pitch = 0.9 })
	end,
	-- Gauntlets that ride both arms.
	fists = function(fx)
		for side = -1, 1, 2 do
			local arm = limb(fx.caster, if side < 0 then "Left Arm" else "Right Arm")
			if arm then
				solid(fx, {
					on = arm,
					cf = CFrame.new(0, -0.95, 0),
					size = Vector3.new(1.7, 1.3, 1.7),
					color = STONE,
					material = ROCK,
				})
				solid(fx, {
					on = arm,
					cf = CFrame.new(0, -0.1, 0) * CFrame.Angles(0, 0.5, 0.08),
					size = Vector3.new(1.4, 0.6, 1.4),
					color = DARK,
				})
				for i = -1, 1 do
					solid(fx, {
						on = arm,
						cf = CFrame.new(i * 0.5, -1.55, -0.45) * CFrame.Angles(0.4, 0, 0),
						size = Vector3.new(0.42, 0.42, 0.5),
						color = PALE,
					})
				end
				solid(fx, {
					on = arm,
					cf = CFrame.new(0, -0.35, 0),
					size = Vector3.new(1.3, 0.12, 1.3),
					color = EMBER,
					material = M.Neon,
				})
				fx:stream("dust", { on = arm, rate = 5, scale = 0.35, color = DUST })
			end
		end
		fx:sound("buff", { volume = 0.6, pitch = 0.75 })
		fx:onEnd(function()
			shatter(fx, { at = fx:hand(0), amount = 10, size = 0.5, speed = 8 })
			fx:sound("stomp", { volume = 0.4 })
		end)
	end,
	knuckle = function(fx)
		thump(fx, 0.35)
		shatter(fx, { amount = 8, size = 0.6, speed = 20 })
		fx:freeze(0.04)
		fx:voice("hit", { pitch = 0.9 })
	end,
	shed = function(fx)
		shatter(fx, { at = fx:hand(0), amount = 3, size = 0.45, speed = 9 })
	end,
}

-- 9 Ear to the Ground ------------------------------------------------------------------------------------------------------------------

Earth["Ear to the Ground"] = {
	cast = function(fx)
		local feet = Paint.ground(fx:hand(0))
		fx:ring({ at = feet + UP * 0.3, from = 5, to = 0.4, time = 0.28, color = AMBER, thick = 0.15 })
		fx:puff("dust", { at = feet + UP * 0.3, amount = 6, color = DUST })
		fx:voice("cast", { pitch = 0.8, volume = 0.8 })
	end,
	-- Slow rings leave the palm and run a long way, like a drum that only the floor hears.
	listen = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.35
		for i = 0, 3 do
			fx:after(i * 1.5, function()
				fx:ring({
					at = floor,
					from = 2,
					to = fx.radius,
					time = 1.3,
					color = DUST,
					thick = 0.5,
					alpha = { 0.55, 0.75, 1 },
				})
				fx:ring({ at = floor, from = 1, to = fx.radius * 0.5, time = 1, color = AMBER, thick = 0.3 })
				seams(fx, floor, 11, 1.4)
				fx:sound("heartbeat", { at = floor, volume = 0.5, pitch = 0.8 })
			end)
		end
		fx:mark("ripple", { at = floor, size = 14, time = fx.time, color = AMBER, glow = 2.2, alpha = 0.1 })
	end,
	-- Under each enemy that walks: a ring and an arrow of stones the way they go. Only the caster's group sees it.
	step = function(fx)
		local group = fx.data.group
		local me = game:GetService("Players").LocalPlayer.Character
		if type(group) == "table" and me and not table.find(group, me) then
			return
		end
		local floor = Paint.ground(fx.at) + UP * 0.3
		fx:ring({ at = floor, from = 0.6, to = 4, time = 0.7, color = AMBER, thick = 0.3 })
		fx:flat("ringDouble", { at = floor, size = 6, time = 0.75, color = AMBER, glow = 2 })
		fx:pillar({ at = floor, tall = 9, width = 0.35, time = 0.6, color = AMBER })
		if fx.data.dir then
			for i = 1, 3 do
				fx:after(i * 0.08, function()
					fx:flat("markRipple", {
						at = floor + fx.dir * (2.5 + i * 2),
						size = 2.4 - i * 0.45,
						time = 0.5,
						color = AMBER,
						glow = 2,
					})
				end)
			end
		end
	end,
}

-- 10 Gate Lions -------------------------------------------------------------------------------------------------------------------------

-- A sitting temple dog out of blocks: haunch, chest, mane, muzzle, paws.
local function lion(fx: Fx, on: BasePart, x: number)
	local seat = CFrame.new(x, -1.9, -0.6)
	local list = {
		{ 0, -0.1, 0.55, 1.3, 1.5, 1.3, 1 },
		{ 0, 0.25, -0.15, 1.15, 2, 0.9, 3 },
		{ 0, 1.55, -0.3, 1.7, 1.5, 0.9, 2 },
		{ 0, 1.5, -0.8, 1, 1, 0.8, 3 },
		{ 0, 1.25, -1.25, 0.65, 0.5, 0.45, 1 },
		{ 0, -0.8, -0.75, 1.2, 0.45, 0.8, 2 },
	}
	for i, p in list do
		solid(fx, {
			on = on,
			cf = seat * CFrame.new(p[1], p[2], p[3]) * CFrame.Angles(0, 0, if i == 3 then math.pi / 4 else 0),
			size = Vector3.new(p[4], p[5], p[6]),
			color = TONES[p[7]],
			material = ROCK,
			rise = 0.25,
		})
	end
	for side = -1, 1, 2 do
		solid(fx, {
			on = on,
			cf = seat * CFrame.new(side * 0.25, 1.75, -1.22),
			size = Vector3.new(0.18, 0.14, 0.08),
			color = AMBER,
			material = M.Neon,
		})
	end
end

-- The two dogs beside each guarded body, so that one can fall before the other.
local lions: { [Model]: { [number]: Fx } } = setmetatable({}, { __mode = "k" }) :: any

Earth["Gate Lions"] = {
	cast = function(fx)
		stamp(fx, 4.5, 0.95)
	end,
	lions = function(fx)
		local on = limb(fx.target or fx.caster, "HumanoidRootPart")
		local dogs: { [number]: Fx } = {}
		if on then
			-- Each dog has its own small Fx life, so one can go before the other.
			for i = 0, 1 do
				local dog: Fx = setmetatable(table.clone(fx :: any), getmetatable(fx :: any)) :: any
				dog.ends = {}
				dogs[i] = dog
				lion(dog, on, if i == 0 then -2.9 else 2.9)
			end
		end
		local floor = Paint.ground(fx.at)
		fx:sigil({ on = fx.target or fx.caster, size = 8, spin = 12, alpha = 0.4 })
		skirt(fx, floor, 4, 10)
		fx:sound("guard_up", { volume = 0.8, pitch = 0.75 })
		lions[fx.target or fx.caster] = dogs
		fx:onEnd(function(how)
			for _, dog in dogs do
				if dog.alive then
					dog.how = how
					dog.alive = false
					skirt(fx, fx.at, 3, 6)
				end
			end
		end)
	end,
	crumble = function(fx)
		local dogs = fx.target and lions[fx.target]
		local dog = dogs and dogs[fx.data.side]
		if dog then
			dog.how = "break"
			dog.alive = false
		end
		local on = limb(fx.target, "HumanoidRootPart")
		local x = if fx.data.side == 0 then -2.9 else 2.9
		local at = if on then on.CFrame * Vector3.new(x, -1, -1) else fx.at
		shatter(fx, { at = at, amount = 14, size = 0.9, speed = 17, color = PALE, material = ROCK })
		fx:puff("streak", { at = at, amount = 8, color = AMBER })
		fx:ring({ at = at, from = 0.5, to = 4, time = 0.25, color = AMBER, thick = 0.2 })
		skirt(fx, at, 3, 8)
		fx:sound("guard_break", { at = at, volume = 0.8, pitch = 0.85 })
	end,
}

-- 11 Weeping Statue ---------------------------------------------------------------------------------------------------------------------

Earth["Weeping Statue"] = {
	-- Stone climbs the body from the feet; two thin streams run from the eyes.
	statue = function(fx)
		local body = fx.caster
		fx:aura({ target = body, color = Color3.fromHex("7d6a57"), edge = AMBER, fill = 0.12, line = 0.55 })
		local plates: { { any } } = {
			{ "Torso", 0, 0.1, -0.52, 1.8, 1.7, 0.25 },
			{ "Torso", 0, 0.1, 0.52, 1.8, 1.7, 0.25 },
			{ "Left Arm", -0.1, 0.4, 0, 1.25, 1.1, 1.2 },
			{ "Right Arm", 0.1, 0.4, 0, 1.25, 1.1, 1.2 },
			{ "Left Leg", 0, -0.55, 0, 1.2, 0.95, 1.25 },
			{ "Right Leg", 0, -0.55, 0, 1.2, 0.95, 1.25 },
		}
		for i, p in plates do
			local on = limb(body, p[1])
			if on then
				solid(fx, {
					on = on,
					cf = CFrame.new(p[2], p[3], p[4]),
					size = Vector3.new(p[5], p[6], p[7]),
					color = TONES[i % 4 + 1],
					material = ROCK,
					rise = 0.35 - i * 0.04,
				})
			end
		end
		local head = limb(body, "Head")
		if head then
			for side = -1, 1, 2 do
				fx:beam(function()
					return if head.Parent then head.CFrame * Vector3.new(side * 0.22, 0.1, -0.62) else nil
				end, function()
					return if head.Parent then head.CFrame * Vector3.new(side * 0.28, -1.7, -0.75) else nil
				end, { width = 0.16, strip = "water", color = Color3.fromHex("cfe6f5"), flow = 2, taper = false })
			end
			fx:stream("drop", {
				on = head,
				rate = 7,
				scale = 0.5,
				speed = { 0, 1 },
				color = Color3.fromHex("cfe6f5"),
				offset = CFrame.new(0, -0.5, -0.6),
			})
		end
		local floor = Paint.ground(fx.at)
		for i = 1, 7 do
			local out = round(i, 7, 1, 0.2)
			solid(fx, {
				cf = CFrame.lookAlong(floor + out * 2.2 + UP * 0.2, out) * CFrame.Angles(-0.5, 0, 0),
				size = Vector3.new(1.6, 1.1, 0.6),
				color = TONES[i % 4 + 1],
			})
		end
		fx:mark("ripple", { at = floor, size = 9, color = Color3.fromHex("a9c3d2"), glow = 0.9, spin = 8, alpha = 0.4 })
		skirt(fx, floor, 3, 8)
		fx:sound("guard_up", { volume = 0.8, pitch = 0.65 })
		fx:onEnd(function()
			shatter(fx, { amount = 14, size = 0.6, area = 1.2, speed = 10 })
			skirt(fx, fx.at, 3, 8)
			fx:sound("stomp", { volume = 0.5 })
		end)
	end,
	charge = function(fx)
		fx:voice("cast", { pitch = 0.75 })
	end,
	release = function() end,
	blocked = function(fx)
		local from = Paint.where(fx.data.from) or fx.at + fx.dir * 3
		local way = flatDir(from - fx.at)
		shatter(fx, { at = fx.at + way * 1.2, amount = 4, size = 0.35, speed = 10, dir = way })
		fx:puff("dust", { at = fx.at + way * 1.2, amount = 5, dir = way, spread = 40, color = DUST })
		fx:sound("guard_hit", { volume = 0.7, pitch = 0.7 })
	end,
	-- The weight goes back along the arm that struck.
	sorrow = function(fx)
		local from = Paint.where(fx.caster) or fx.at
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k) + UP * math.sin(k * math.pi)
		end, { time = 0.16, width = 0.8, strip = "smoke", color = DUST, core = false, bright = 1.4 })
		burden(fx, fx.target, 2)
		fx:puff("dust", { amount = 5, color = DUST })
	end,
}

-- 12 Shrug of the Catfish ---------------------------------------------------------------------------------------------------------------

Earth["Shrug of the Catfish"] = {
	cast = function(fx)
		stamp(fx, 8, 0.75)
	end,
	-- A back moves along under the floor and two long whiskers feel their way out.
	under = function(fx)
		local r, floor, dir = fx.radius, Paint.ground(fx.at), flatDir(fx.dir)
		local side = dir:Cross(UP)
		for i = 1, 9 do
			fx:after(i * 0.085, function()
				local k = i / 9
				local at = floor + dir * r * (0.9 - 1.7 * k) + side * math.sin(k * 5) * 4
				local wide = 2 + 5 * math.sin(k * math.pi)
				slab(fx, at + side * wide * 0.4, side, Vector3.new(3.6, 1 + wide * 0.2, 1), 0.7, 0.7)
				slab(fx, at - side * wide * 0.4, -side, Vector3.new(3.6, 1 + wide * 0.2, 1), 0.7, 0.7)
				skirt(fx, at, 3, 4)
			end)
		end
		for way = -1, 1, 2 do
			fx:ribbon(function(k)
				return floor
					+ UP * (0.4 + math.sin(k * 7) * 0.3 + 2.4 * k * k)
					- dir * (r * 0.75 + 4 * k)
					+ side * way * (1.5 + r * 0.55 * k + math.sin(k * 6) * 1.6)
			end, { time = 0.85, width = 1.1, life = 0.9, color = AMBER, tail = DARK, strip = "ink", ease = true })
		end
		fx:flat(
			"markCrack",
			{ at = floor + UP * 0.1, size = r * 1.9, time = 1, color = AMBER, glow = 1.4, fadeIn = 0.8 }
		)
		fx:sound("rumble", { at = floor, volume = 0.9, pitch = 0.85 })
		fx:shake(0.2, floor)
	end,
	-- The floor is a tipped plate now: raised at the back, everything runs to the front.
	tilt = function(fx)
		local r, floor, dir = fx.radius, Paint.ground(fx.at), flatDir(fx.dir)
		local side = dir:Cross(UP)
		for i = -4, 4 do
			local bend = math.cos(i / 4 * 1.25)
			local at = floor - dir * r * bend * 0.95 + side * math.sin(i / 4 * 1.25) * r * 0.95
			solid(fx, {
				cf = CFrame.lookAlong(at + UP * 0.9, flatDir(floor - at)) * CFrame.Angles(0.55, i * 0.05, 0),
				size = Vector3.new(r * 0.29, 3.2 + 1.6 * bend, 1.4),
				color = TONES[(i + 4) % 4 + 1],
				time = fx.time,
				rise = 0.12,
				sink = 0.5,
			})
		end
		fx:mark("crack", { at = floor, size = r * 2, time = fx.time, color = DARK })
		-- Streaks of gravel show which way is down.
		fx:every(0.14, math.floor(fx.time / 0.14), function()
			local x = (math.random() * 1.6 - 0.8) * r
			local start = floor + side * x - dir * (r * 0.8 * math.sqrt(1 - (x / r) ^ 2)) + UP * 0.4
			fx:ribbon(function(k)
				return start + dir * r * 1.5 * k * k
			end, {
				time = 0.6,
				width = 0.8,
				life = 0.3,
				color = DUST,
				strip = "smoke",
				core = false,
				flat = UP,
				bright = 1.3,
				puff = "dust",
				rate = 9,
			})
		end)
		fx:crater({ at = floor, radius = 5, amount = 8, time = fx.time * 0.6 })
		skirt(fx, floor, r, 18)
		fx:shake(0.55, floor)
		fx:every(1, 3, function()
			fx:shake(0.14, floor)
			fx:sound("rumble", { at = floor, volume = 0.5 })
		end)
		fx:voice("big")
	end,
	slide = function(fx)
		fx:puff("dust", { at = Paint.ground(fx.at) + UP * 0.4, amount = 7, color = DUST })
		fx:puff("streak", { amount = 4, color = AMBER, scale = 0.7 })
	end,
}

-- 13 Mother's Clay ------------------------------------------------------------------------------------------------------------------------

Earth["Mother's Clay"] = {
	cast = function(fx)
		local hand, to = fx:hand(0), Paint.where(fx.target) or fx.to
		fx:ribbon(
			function(k)
				return hand:Lerp(to, k) + UP * math.sin(k * math.pi) * 3
			end,
			{ time = 0.3, width = 1, color = PALE, tail = STONE, strip = "ink", puff = "mote", rate = 40, ease = true }
		)
		fx:puff("dust", { at = hand, amount = 5, color = PALE })
		fx:voice("cast", { pitch = 1.15, volume = 0.7 })
	end,
	-- Wet clay with a palm print of light; warmth climbs out of the ground through the feet.
	clay = function(fx)
		local on = fx.target or fx.caster
		local torso = limb(on, "Torso")
		if torso then
			solid(fx, {
				on = torso,
				cf = CFrame.new(0.25, 0.25, -0.5) * CFrame.Angles(0, 0, 0.4),
				size = Vector3.new(1.3, 1, 0.24),
				color = STONE,
				material = ROCK,
			})
			solid(fx, {
				on = torso,
				cf = CFrame.new(0.25, 0.25, -0.62) * CFrame.Angles(0, 0, 0.4),
				size = Vector3.new(0.75, 0.12, 0.06),
				color = EMBER,
				material = M.Neon,
			})
		end
		fx:sigil({ on = on, size = 7, spin = 20, alpha = 0.3 })
		fx:stream("mote", {
			on = on,
			rate = 16,
			area = 2.4,
			offset = CFrame.new(0, -2.6, 0),
			speed = { 3, 6 },
			dir = UP,
			spread = 8,
			color = AMBER,
		})
		fx:every(0.5, nil, function(i)
			if fx.alive then
				fx:spiral({
					on = on,
					at = fx.at,
					from = 2.4,
					to = 0.7,
					up = 4,
					turns = 0.8,
					phase = i * 0.37,
					time = 0.45,
					width = 0.4,
					color = PALE,
					strip = "vine",
				})
				fx:ring({
					at = Paint.ground(fx.at) + UP * 0.2,
					from = 3.4,
					to = 0.6,
					time = 0.4,
					color = AMBER,
					thick = 0.1,
				})
			end
		end)
		fx:sound("heal", { volume = 0.8, pitch = 0.85 })
		fx:onEnd(function()
			shatter(fx, { amount = 5, size = 0.35, speed = 6, material = ROCK })
			fx:puff("mote", { amount = 8, area = 2, color = AMBER })
		end)
	end,
}

-- 14 Mole Road ------------------------------------------------------------------------------------------------------------------------------

-- A run of broken ground humps; every ridge, true or empty, looks the same.
local function hump(fx: Fx, at: Vector3, dir: Vector3, i: number)
	local side = dir:Cross(UP) * (if i % 2 == 0 then 1 else -1)
	slab(fx, at + side * 0.9, side, Vector3.new(2.4, 1.9, 1.1), 0.9, 0.75)
	slab(fx, at - side * 0.7, -side, Vector3.new(2, 1.5, 1), 0.9, 0.8)
	fx:puff("dust", { at = Paint.ground(at) + UP * 0.5, amount = 3, color = DUST })
	if i % 3 == 0 then
		seams(fx, at, 4, 0.8)
	end
end

Earth["Mole Road"] = {
	charge = function(fx)
		local floor = Paint.ground(fx.at)
		fx:crater({ at = floor, radius = 3.4, amount = 9, time = 1.6 })
		skirt(fx, floor, 4, 14)
		shatter(fx, { at = floor + UP, amount = 10, size = 0.7, speed = 15 })
		fx:sound("dash", { pitch = 0.7 })
		fx:voice("cast", { pitch = 0.8 })
	end,
	release = function() end,
	ridge = function(fx)
		local last, i = fx.at, 0
		fx:each(nil, function()
			local way = (fx.at - last) * FLAT
			if way.Magnitude > 1.9 then
				i += 1
				last = fx.at
				hump(fx, fx.at - UP * 2, way.Unit, i)
			end
			return nil
		end)
		fx:hum("rumble", 0.5)
	end,
	empty = function(fx)
		local from: Vector3, to = fx.data.from, fx.to
		local steps = math.floor((to - from).Magnitude / 2.6)
		fx:every(fx.time / steps, steps, function(i)
			hump(fx, from:Lerp(to, i / steps), flatDir(to - from), i)
		end)
	end,
	blocked = function(fx)
		fx:puff("dust", { at = Paint.ground(fx.at) + UP * 0.4, amount = 8, color = DUST })
		fx:sound("guard_hit", { volume = 0.6, pitch = 0.7 })
	end,
	burstout = function(fx)
		thump(fx, 1)
		local floor = Paint.ground(fx.at)
		for i = 1, 8 do
			local out = round(i, 8, 1)
			slab(fx, floor + out * 3.6, out, Vector3.new(2.6, 3.4, 0.9), 1, 0.6)
		end
		fx:puff(
			"dust",
			{ at = floor, amount = 14, dir = UP, spread = 25, speed = { 16, 34 }, scale = 1.2, color = DUST }
		)
		fx:voice("big")
	end,
	fizzle = fizzle,
}

-- 15 Chattering Pebbles ------------------------------------------------------------------------------------------------------------------------

Earth["Chattering Pebbles"] = {
	cast = function(fx)
		local hand = fx:hand()
		fx:puff("dust", { at = hand, amount = 6, dir = fx.dir, spread = 30, color = DUST })
		shatter(fx, { at = hand, amount = 4, size = 0.25, speed = 8 })
		fx:voice("cast", { pitch = 1.25, volume = 0.7 })
	end,
	-- Each lands like a small foot: a print, a puff, a patter.
	pebble = function(fx)
		tumble(fx, 18)
		for i = 1, 2 do
			solid(fx, {
				on = fx.part,
				cf = CFrame.Angles(i, i * 0.6, 0),
				size = Vector3.new(0.95, 0.75, 0.7),
				color = TONES[i + 1],
				rise = 0.02,
				sink = 0.05,
			})
		end
		wake(fx, 0.6)
		local falling = false
		fx:each(nil, function()
			local down = fx.data.velocity.Y < -4
			if falling and not down then
				local floor = Paint.ground(fx.at)
				fx:flat("markCrack", { at = floor + UP * 0.1, size = 2, time = 0.8, color = AMBER, glow = 1.8 })
				fx:puff("dust", { at = floor + UP * 0.2, amount = 3, scale = 0.7, color = DUST })
				fx:sound("stomp", { at = floor, volume = 0.18, pitch = 1.7 })
			end
			falling = down
			return nil
		end)
	end,
	turn = function() end,
	pebbleEnd = function(fx)
		shatter(fx, { amount = 3, size = 0.25, speed = 8 })
		fx:puff("dust", { amount = 4, color = DUST })
		fx:puff("streak", { amount = 3, scale = 0.6, color = AMBER })
	end,
}

-- 16 Splitting Heel ------------------------------------------------------------------------------------------------------------------------------

Earth["Splitting Heel"] = {
	cast = function(fx)
		stamp(fx, 6, 0.85)
		fx:shake(0.14, fx.at)
	end,
	-- Lips of stone open along a black seam with a warm light at the bottom.
	crack = function(fx)
		local from, to = Paint.ground(fx.at), fx.to
		local dir, long = flatDir(to - from), (to - from).Magnitude
		local side = dir:Cross(UP)
		local steps = math.clamp(math.floor(long / 3.6), 4, 11)
		for i = 0, steps do
			fx:after(i * 0.03, function()
				local bend = math.sin(i * 1.9) * 0.7
				local at = Paint.ground(from + dir * long * i / steps + side * bend)
				local gap = 1.7 * math.sin((i + 0.6) / (steps + 1.2) * math.pi) + 0.5
				for way = -1, 1, 2 do
					solid(fx, {
						cf = CFrame.lookAlong(at + side * way * (gap + 0.7) + UP * 0.35, side * way)
							* CFrame.Angles(0.5, 0, 0.1 * math.sin(i * 3)),
						size = Vector3.new(3.9, 0.9, 1.9),
						color = TONES[(i + way) % 4 + 1],
						rise = 0.1,
						sink = 0.12,
					})
				end
				solid(fx, {
					cf = CFrame.lookAlong(at + UP * 0.05, dir),
					size = Vector3.new(gap * 2.2, 0.12, 4.2),
					color = SHADE,
					material = M.SmoothPlastic,
					sink = 0.1,
				})
				fx:puff("dust", { at = at + UP * 0.6, amount = 3, color = DUST })
			end)
		end
		fx:beam(
			from + UP * 0.25,
			to + UP * 0.25,
			{ width = 1.1, color = AMBER, strip = "energy", grow = 0.3, alpha = 0.25 }
		)
		fx:sound("rumble", { at = from:Lerp(to, 0.4), volume = 0.8 })
		fx:shake(0.25, from)
	end,
	shut = function(fx)
		local from: Vector3, to = fx.data.from, fx.to
		local dir, long = flatDir(to - from), (to - from).Magnitude
		local side = dir:Cross(UP)
		for i = 0, 6 do
			local at = Paint.ground(from + dir * long * i / 6)
			for way = -1, 1, 2 do
				slab(fx, at + side * way * 1.1, side * way, Vector3.new(long / 6.5, 3.4, 1), 0.75, 0.28)
			end
			fx:puff("streak", { at = at + UP, amount = 4, dir = UP, spread = 35, color = AMBER, scale = 1.1 })
			fx:puff(
				"dust",
				{ at = at + UP, amount = 4, dir = UP, spread = 50, speed = { 6, 16 }, scale = 1.1, color = DUST }
			)
		end
		fx:beam(from + UP, to + UP, { width = 2.6, time = 0.18, color = AMBER, grow = 0.02 })
		fx:shake(0.45, from:Lerp(to, 0.5))
		fx:voice("big", { at = from:Lerp(to, 0.5) })
		fx:sound("clap", { at = from:Lerp(to, 0.5), volume = 0.5, pitch = 0.6 })
	end,
}

-- 17 Quarry Maul ------------------------------------------------------------------------------------------------------------------------------------

Earth["Quarry Maul"] = {
	-- The head is raw stone that comes up out of the ground on to a long haft; it rides the right hand.
	cast = function(fx)
		stamp(fx, 7, 0.75)
		local arm = limb(fx.caster, "Right Arm")
		if arm then
			local grip = CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
			local time = math.max(fx.time, 0.62) + 0.45
			solid(fx, {
				on = arm,
				cf = grip * CFrame.new(0, 1.8, 0),
				size = Vector3.new(0.35, 6, 0.35),
				color = DARK,
				material = M.Wood,
				time = time,
			})
			solid(fx, {
				on = arm,
				cf = grip * CFrame.new(0, 5.2, 0),
				size = Vector3.new(2.3, 2.4, 3.9),
				color = STONE,
				time = time,
				rise = 0.3,
			})
			for way = -1, 1, 2 do
				solid(fx, {
					on = arm,
					cf = grip * CFrame.new(0, 5.2, way * 1.8),
					size = Vector3.new(2.6, 2.7, 0.7),
					color = PALE,
					time = time,
					rise = 0.35,
				})
			end
			solid(fx, {
				on = arm,
				cf = grip * CFrame.new(0, 5.2, 0),
				size = Vector3.new(2.4, 0.1, 3),
				color = EMBER,
				material = M.Neon,
				time = time,
			})
			fx:after(0.3, function()
				fx:ribbon(function()
					return if arm.Parent then arm.CFrame * (grip * Vector3.new(0, 5.4, 0)) else fx.at
				end, {
					time = 0.45,
					width = 3,
					life = 0.25,
					strip = "smoke",
					color = DUST,
					tail = DARK,
					bright = 1.4,
					core = false,
				})
			end)
		end
	end,
	maul = function(fx)
		thump(fx, 1)
		local floor, r = Paint.ground(fx.at), fx.radius
		for i = 1, 9 do
			local out = round(i, 9, 1, 0.2)
			slab(fx, floor + out * r * 0.62, out, Vector3.new(3, 3.6, 1.1), 1.3, 0.6)
		end
		fx:after(0.06, function()
			fx:ring({
				at = floor + UP * 0.5,
				from = r * 0.5,
				to = r * 2,
				time = 0.4,
				color = DUST,
				thick = 0.8,
				alpha = { 0.4, 0.65, 1 },
			})
			fx:puff(
				"dust",
				{ at = floor, amount = 14, dir = UP, spread = 35, speed = { 10, 26 }, scale = 1.5, color = DUST }
			)
		end)
		fx:light({ at = floor + UP * 3, range = 22, color = AMBER })
		fx:freeze(0.09)
		fx:impact()
		fx:shake(0.6, floor)
		fx:voice("big")
	end,
}

-- 18 Standing Stones ----------------------------------------------------------------------------------------------------------------------------------

Earth["Standing Stones"] = {
	cast = function(fx)
		stamp(fx, 6, 0.8)
	end,
	-- Low rings turn between the stones; light runs from one to the next.
	circle = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:sigil({ at = floor, size = r, spin = 10, alpha = 0.55 })
		fx:flat(
			"ringDouble",
			{ at = floor + UP * 0.15, size = r * 2, color = AMBER, glow = 1.4, spin = -8, alpha = 0.2 }
		)
		fx:stream(
			"mote",
			{ rate = 18, area = r * 0.9, color = AMBER, speed = { 1, 4 }, offset = CFrame.new(0, 0.3, 0) }
		)
		fx:every(1, nil, function(i)
			if fx.alive then
				fx:ring({
					at = floor + UP * 0.3,
					from = r,
					to = r * 0.15,
					time = 0.7,
					color = DUST,
					thick = 0.2,
					alpha = { 1, 0.5, 1 },
				})
				if i % 2 == 0 then
					fx:sound("bell_low", { volume = 0.25, pitch = 0.6 })
				end
			end
		end)
		fx:hum(nil, 0.4)
		fx:shake(0.25, floor)
		fx:voice("big", { volume = 0.6 })
	end,
	-- One weathered stone that leans in, moss on its shoulder, a carved line of light.
	stone = function(fx)
		local size: Vector3 = fx.data.size
		local frame = CFrame.lookAlong(footOf(fx), fx.dir) * CFrame.Angles(0.1, 0, 0)
		local y = size.Y
		local low = solid(fx, {
			cf = frame * CFrame.new(0, y * 0.33, 0),
			size = Vector3.new(size.X, y * 0.7, size.Z),
			color = STONE,
			rise = 0.25,
		})
		local top = solid(fx, {
			cf = frame * CFrame.new(0.15, y * 0.8, 0) * CFrame.Angles(0, 0, 0.12),
			size = Vector3.new(size.X * 0.86, y * 0.4, size.Z * 0.9),
			color = PALE,
			rise = 0.3,
		})
		solid(fx, {
			cf = frame * CFrame.new(-0.5, y * 0.98, 0) * CFrame.Angles(0, 0, 0.2),
			size = Vector3.new(size.X * 0.5, 0.35, size.Z),
			color = MOSS,
			material = M.Grass,
			rise = 0.35,
		})
		for side = -1, 1, 2 do
			fx:flat("circleEarth", {
				at = frame * Vector3.new(0, y * 0.58, side * (size.Z / 2 + 0.1)),
				dir = fx.dir * -side,
				size = 2.1,
				color = AMBER,
				glow = 2.2,
			})
		end
		-- A stone between the camera and the fight turns to glass.
		fx:each(nil, function()
			local camera = workspace.CurrentCamera
			local near = camera and (camera.CFrame.Position - fx.at).Magnitude < 15
			for _, part in { low, top } do
				if part then
					part.Transparency = if near then 0.75 else 0
				end
			end
			return nil
		end)
		fx:crater({ radius = 2.4, amount = 6, time = 2 })
		skirt(fx, fx.at, 3, 7)
		fx:onEnd(function(how)
			shatter(fx, {
				at = frame * Vector3.new(0, 4, 0),
				amount = if how == "break" then 14 else 7,
				size = 1.3,
				area = 1,
				speed = 12,
			})
			fx:sound(if how == "break" then "guard_break" else "stomp", { volume = 0.5 })
		end)
	end,
	hum = function(fx)
		fx:puff("dust", { at = Paint.ground(fx.at) + UP * 0.4, amount = 5, color = DUST })
		fx:ring({ at = fx.at, from = 2.6, to = 0.5, time = 0.25, color = AMBER, thick = 0.12 })
	end,
}

-- 19 Borrowed Mountain ----------------------------------------------------------------------------------------------------------------------------------

local peaks: { [Model]: { size: number } } = setmetatable({}, { __mode = "k" }) :: any

Earth["Borrowed Mountain"] = {
	cast = function(fx)
		stamp(fx, 4, 0.9)
		local hand, to = fx:hand(), Paint.where(fx.target) or fx.to
		fx:ribbon(function(k)
			return hand:Lerp(to + UP * 5, k) + UP * math.sin(k * math.pi) * 5
		end, {
			time = 0.28,
			width = 1.1,
			strip = "smoke",
			color = DUST,
			tail = STONE,
			puff = "dust",
			rate = 40,
			ease = true,
		})
	end,
	-- A small mountain strapped on: broad foot, shoulder, snow cap. It grows when told to.
	mountain = function(fx)
		local target = fx.target
		local torso = limb(target, "Torso")
		if not target or not torso then
			return
		end
		local grown = { size = 0.3 }
		peaks[target] = grown
		local shapes: { { any } } = {
			{ 0, 0, 0, 3.4, 1.1, 2.6, STONE },
			{ 0.2, 0.85, 0.1, 2.5, 1, 2, DARK },
			{ -0.1, 1.6, 0, 1.6, 0.9, 1.4, STONE },
			{ 0, 2.2, 0, 0.9, 0.7, 0.8, Color3.fromHex("efe8dc") },
			{ -1.1, 0.7, 0.3, 1, 1.1, 1.1, PALE },
		}
		local parts = {}
		for i, p in shapes do
			local options: any =
				{ on = torso, size = Vector3.new(p[4], p[5], p[6]), color = p[7], material = ROCK, rise = 0.2 }
			solid(fx, options)
			parts[i] = options
		end
		local shown = 0.1
		local solids: { any } = parts
		fx:each(nil, function(_, dt, age)
			shown += (grown.size - shown) * math.min(1, dt * 7)
			local s = 0.85 + 0.4 * shown
			for i, p in shapes do
				local at = Vector3.new(p[1], p[2], p[3]) * s
				solids[i].cf = CFrame.new(0, 1.2, 1.1 + 0.6 * s)
					* CFrame.Angles(0.35, 0, math.sin(age * 5) * 0.03)
					* CFrame.new(at)
					* CFrame.Angles(0, i * 0.5, 0)
			end
			return nil
		end)
		-- The blocks keep one size; larger ones slide out from under them as it grows.
		for step = 1, 3 do
			fx:each(nil, function()
				if grown.size * 3.2 >= step then
					local s = 0.6 + step * 0.42
					for i = 1, 3 do
						local out = round(i, 3, 0.9 * s, step)
						solid(fx, {
							on = torso,
							cf = CFrame.new(out.X, 0.8 - step * 0.25 + i * 0.2, 1.5 + 0.4 * s + out.Z * 0.6)
								* CFrame.Angles(0.3 * i, i + step, 0.2),
							size = Vector3.new(1.7, 1.5, 1.5) * s,
							color = TONES[(i + step) % 4 + 1],
							material = ROCK,
							rise = 0.25,
						})
					end
					return false
				end
				return nil
			end)
		end
		fx:stream("dust", { rate = 9, color = DUST, scale = 0.6 })
		fx:voice("hit")
		fx:onEnd(function()
			shatter(fx, { at = fx.at + UP * 2, amount = 14, size = 1.2, area = 1.5, speed = 13 })
			skirt(fx, fx.at, 4, 10)
			fx:sound("guard_break", { volume = 0.6, pitch = 0.8 })
		end)
	end,
	heavier = function(fx)
		local grown = fx.target and peaks[fx.target]
		if grown then
			grown.size = fx.data.amount
		end
		local floor = Paint.ground(fx.at)
		fx:puff("dust", { at = floor + UP * 0.4, amount = 8, scale = 0.8 + fx.data.amount, color = DUST })
		seams(fx, floor, 4 + 5 * fx.data.amount, 0.8)
		fx:sound("stomp", { volume = 0.3 + 0.3 * fx.data.amount, pitch = 1.1 - 0.4 * fx.data.amount })
	end,
	thud = function(fx)
		fx.radius = 5
		thump(fx, 0.7)
		fx:voice("hit", { pitch = 0.8 })
	end,
	fizzle = fizzle,
}

-- 20 Five Finger Mountain --------------------------------------------------------------------------------------------------------------------------------

-- thumb, index, middle, ring, little finger: right, forward, height (as the server places them)
local FINGERS = { { -11, -9, 11 }, { -6.6, -0.5, 15 }, { 0, 1.5, 15 }, { 6.6, 0, 15 }, { 12.4, -4.5, 15 } }

-- One finger, tip down: three stone joints and a nail, thinner toward the tip.
local function finger(fx: Fx, frame: CFrame, tall: number, time: number?, on: BasePart?)
	local joint = tall / 3
	for i = 0, 2 do
		local wide = 4.3 + i * 0.45
		solid(fx, {
			cf = frame * CFrame.new(0, joint * (i + 0.5), 0),
			on = on,
			size = Vector3.new(wide, joint - 0.24, wide),
			color = if i % 2 == 0 then PALE else STONE,
			material = ROCK,
			time = time,
			rise = 0.01,
		})
		if i > 0 then
			solid(fx, {
				cf = frame * CFrame.new(0, joint * i, 0),
				on = on,
				size = Vector3.new(wide * 0.84, 0.4, wide * 0.84),
				color = EMBER,
				material = M.Neon,
				time = time,
				rise = 0.01,
			})
		end
	end
	solid(fx, {
		cf = frame * CFrame.new(0, joint * 0.42, -2.1),
		on = on,
		size = Vector3.new(2.4, joint * 0.6, 0.5),
		color = Color3.fromHex("e6d3b4"),
		material = ROCK,
		time = time,
		rise = 0.01,
	})
end

Earth["Five Finger Mountain"] = {
	cast = function(fx)
		stamp(fx, 8, 0.65)
		fx:puff("mote", { at = fx:hand(0), amount = 12, dir = UP, spread = 20, speed = { 8, 16 }, color = AMBER })
	end,
	-- The shadow of a hand spreads and darkens on the ground while clouds draw together above.
	shadow = function(fx)
		local floor, r, dir = Paint.ground(fx.at), fx.radius, flatDir(fx.dir)
		fx:flat("figureHand", {
			at = floor + UP * 0.2,
			size = r * 2.3,
			from = 0.35,
			time = fx.time + 0.2,
			fadeIn = fx.time * 0.8,
			fadeOut = 0.1,
			color = SHADE,
			glow = 0.3,
			alpha = 0.12,
			turn = heading(dir),
		})
		fx:flat("ringBroken", {
			at = floor + UP * 0.3,
			size = r * 2.2,
			from = 0.9,
			time = fx.time + 0.1,
			spin = 14,
			color = AMBER,
			glow = 1.8,
		})
		for i = 1, 6 do
			local out = round(i, 6, 11)
			fx:flat("cloud", {
				at = floor + UP * (38 + i % 3 * 2) + out,
				dir = -UP,
				size = 26,
				time = fx.time + 1,
				fadeIn = 0.8,
				spin = if i % 2 == 0 then 12 else -12,
				color = DARK,
				glow = 1.1,
				alpha = 0.2,
				double = true,
			})
		end
		fx:stream("dust", { rate = 22, area = r, color = DUST, scale = 0.8, time = fx.time })
		fx:light({ at = floor + UP * 26, range = 40, time = fx.time, color = AMBER, power = 0.5 })
		fx:sound("rumble", { at = floor, volume = 0.9, pitch = 0.7 })
		fx:after(1, function()
			fx:sound("rumble", { at = floor, volume = 1, pitch = 0.6 })
			fx:shake(0.15, floor)
		end)
	end,
	fingers = function(fx)
		local dir = flatDir(fx.dir)
		local side = dir:Cross(UP)
		for _, f in FINGERS do
			local foot = Paint.ground(fx.at + side * f[1] + dir * f[2])
			local tip = pivot(fx, foot + UP * 44, fx.time)
			finger(fx, CFrame.new(), f[3], fx.time + 0.24, tip)
			fx:each(fx.time + 0.25, function(_, _, age)
				local k = math.min(1, age / fx.time)
				tip.CFrame = CFrame.lookAlong(foot + UP * 44 * (1 - k * k), dir)
				return nil
			end)
			fx:ribbon(
				function(k)
					return foot + UP * (44 * (1 - k * k) + f[3])
				end,
				{ time = fx.time, width = 4.5, life = 0.35, strip = "smoke", color = DUST, core = false, bright = 1.2 }
			)
		end
	end,
	slam = function(fx)
		local floor, dir = Paint.ground(fx.at), flatDir(fx.dir)
		local side = dir:Cross(UP)
		for _, f in FINGERS do
			local foot = Paint.ground(floor + side * f[1] + dir * f[2])
			fx:crater({ at = foot, radius = 4.6, amount = 7, time = 2.6 })
			seams(fx, foot, 13, 2.2)
			fx:puff("streak", { at = foot + UP, amount = 6, dir = UP, spread = 75, scale = 1.3, color = AMBER })
			skirt(fx, foot, 6, 7)
		end
		fx:ring({
			at = floor + UP * 0.6,
			from = 8,
			to = 34,
			time = 0.5,
			color = DUST,
			thick = 1.2,
			alpha = { 0.3, 0.6, 1 },
		})
		fx:light({ at = floor + UP * 5, range = 34, color = AMBER })
		fx:shake(0.7, floor)
		fx:impact()
		fx:freeze(0.08)
		if fx.mine then
			fx:lens(-6, 0.1)
		end
		fx:voice("big", { at = floor })
		fx:sound("stomp", { at = floor, volume = 1, pitch = 0.6 })
	end,
	finger = function(fx)
		local size: Vector3 = fx.data.size
		finger(fx, CFrame.lookAlong(footOf(fx), fx.dir), size.Y)
		fx:stream("dust", { rate = 4, area = 2.5, scale = 0.6, color = DUST })
		fx:onEnd(function()
			shatter(fx, { at = fx.at, amount = 10, size = 1.7, area = 2, speed = 11, time = 1.1 })
			skirt(fx, fx.at, 5, 8)
			fx:sound("guard_break", { volume = 0.5, pitch = 0.75 })
		end)
	end,
}

return Earth
