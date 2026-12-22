--!strict
-- How each Metal ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Metal here is made, not grown: polished plates, thin bands and clean arcs of filings, with a warm glint where it is
-- worked. It moves in straight snaps and wide loops. Sounds stay short and dry: nothing rings on.
local Debris = game:GetService("Debris")
local Paint = require(script.Parent.Parent.Paint)
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)

type Fx = Paint.Fx

local Metal: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local M = Enum.Material
local STEEL = Color3.fromHex("939eac")
local BLUE = Color3.fromHex("6b7f98")
local DARK = Color3.fromHex("3b444f")
local BRASS = Color3.fromHex("bd8c3c")
local BRONZE = Color3.fromHex("76604e")
local GILT = Color3.fromHex("a38f6c") -- edges of the bronze: brass turns orange over a whole body
local MAGNET = Color3.fromHex("4f8dff") -- the pull itself, and what a fast edge leaves behind
local WARM = Color3.fromHex("ffb45c")
local PALE = Color3.fromHex("a9c2ea")
local GLINT = Color3.fromHex("ffd694")
local WOOD = Color3.fromHex("8a5f3f")
local TONES = { STEEL, BLUE, DARK, STEEL, BRASS }

-- Shared pieces -----------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

local function flatDir(dir: Vector3): Vector3
	local way = dir * FLAT
	return if way.Magnitude > 0.05 then way.Unit else Vector3.zAxis
end

local function limb(target: Model?, name: string): BasePart?
	local part = target and (target:FindFirstChild(name) or target.PrimaryPart)
	return if part and part:IsA("BasePart") then part else nil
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

type Look = { time: number?, rise: number?, sink: number? }

local function plate(fx: Fx, on: BasePart, cf: CFrame, size: Vector3, color: Color3?, o: Look?)
	local look: Look = o or {}
	fx:solid({
		on = on,
		cf = cf,
		size = size,
		color = color or STEEL,
		material = M.Metal,
		time = look.time,
		rise = look.rise or 0.08,
		sink = look.sink or 0.12,
	})
end

-- A blade that points along -Z of `cf`: flat body, a point from a turned square, guard and grip.
local function blade(fx: Fx, on: BasePart, cf: CFrame, long: number, color: Color3?, time: number?)
	local o: Look = { time = time, rise = 0.05, sink = 0.08 }
	local wide = 0.2 + long * 0.075
	local tip = wide / math.sqrt(2)
	plate(fx, on, cf * CFrame.new(0, 0, -long * 0.12), Vector3.new(wide, 0.12, long * 0.76), color, o)
	plate(
		fx,
		on,
		cf * CFrame.new(0, 0, -long * 0.5) * CFrame.Angles(0, math.pi / 4, 0),
		Vector3.new(tip, 0.11, tip),
		color,
		o
	)
	plate(fx, on, cf * CFrame.new(0, 0, long * 0.28), Vector3.new(wide * 2.6, 0.2, 0.2), BRASS, o)
	plate(fx, on, cf * CFrame.new(0, 0, long * 0.4), Vector3.new(0.18, 0.18, long * 0.24), DARK, o)
end

-- A short bright line where the light catches an edge.
local function glint(fx: Fx, at: Vector3, size: number, time: number?)
	fx:flat("glint", {
		at = at,
		face = true,
		size = size,
		time = time or 0.22,
		color = GLINT,
		glow = 2.4,
		fadeIn = 0.04,
		spin = 60,
	})
end

-- Filings hang in thin arcs round a point, like iron over a magnet.
local function arcs(fx: Fx, at: Vector3, size: number, dir: Vector3, amount: number, time: number?)
	local basis = CFrame.lookAlong(at, dir)
	for i = 1, amount do
		local roll = CFrame.Angles(0, 0, i / amount * math.pi * 2)
		fx:ribbon(function(k)
			local a = k * math.pi
			return basis * (roll * Vector3.new(math.sin(a) * size, 0, math.cos(a) * size))
		end, { time = time or 0.2, width = 0.6, life = 0.26, color = MAGNET, tail = DARK, core = false })
	end
end

local function sparks(fx: Fx, at: Vector3, amount: number, dir: Vector3?)
	fx:puff(
		"streak",
		{ at = at, amount = amount, scale = 0.75, dir = dir, spread = if dir then 40 else nil, color = WARM }
	)
end

-- A blow with metal: glint, a thin crossing pair of arcs, sparks, a few chips. Clean, no smoke.
local function clash(fx: Fx, size: number, dir: Vector3?)
	local at, way = fx.at, dir or fx.dir
	fx:flat("impactBurst", { at = at, face = true, size = size * 3, from = 0.3, time = 0.2, color = WARM, glow = 1.5 })
	glint(fx, at, size * 2.2, 0.16)
	sparks(fx, at, math.floor(5 + size * 2), way)
	fx:after(0.03, function()
		fx:ring({ at = at, dir = way, from = size * 0.3, to = size * 1.8, time = 0.24, color = MAGNET, thick = 0.2 })
		fx:shatter({
			at = at,
			amount = math.floor(2 + size),
			size = 0.21,
			speed = 14,
			color = STEEL,
			material = M.Metal,
		})
	end)
end

-- A heavy landing: two flat rings, a scored floor, plates that spring up and fall.
local function landing(fx: Fx, power: number)
	local r, floor = fx.radius, Paint.ground(fx.at)
	glint(fx, floor + UP, r * 1.2, 0.16)
	fx:ring({ at = floor + UP * 0.3, from = r * 0.2, to = r * 1.1, time = 0.24, color = WARM, thick = 0.18 })
	fx:after(0.05, function()
		fx:ring({
			at = floor + UP * 0.5,
			from = r * 0.3,
			to = r * 1.4,
			time = 0.34,
			color = MAGNET,
			thick = 0.4,
			alpha = { 0.4, 0.65, 1 },
		})
	end)
	sparks(fx, floor + UP * 0.6, math.floor(8 + 10 * power), UP)
	fx:shatter({
		at = floor + UP,
		amount = math.floor(4 + 8 * power),
		size = 0.36,
		speed = 18,
		color = STEEL,
		material = M.Metal,
	})
	fx:puff("smoke", { at = floor + UP * 0.4, amount = 4, scale = 0.6 + r * 0.05, area = r * 0.4, color = DARK })
	fx:mark("crack", { at = floor, size = r * 1.5, time = 1.2, color = DARK })
	fx:shake(0.1 + 0.3 * power, floor)
end

-- What a cast does at the hand: filings close on it in clean arcs.
local function draw(fx: Fx, size: number, pitch: number?)
	local hand = fx:hand()
	arcs(fx, hand, size, fx.dir, 4, 0.2)
	glint(fx, hand, size * 1.3)
	fx:voice("cast", { pitch = pitch or 1, volume = 0.8 })
end

-- A thin clean line behind something that flies.
local function streakOf(fx: Fx, width: number, color: Color3?)
	local part, last = fx.part, fx.part.Position
	fx:ribbon(
		function()
			last = if part.Parent then part.Position else last
			return last
		end,
		{ time = math.min(fx.time, 6), width = width, life = 0.26, color = color or MAGNET, tail = DARK, core = false }
	)
end

-- Bits of everything locked into a ball.
local function bundle(fx: Fx, on: BasePart, size: number, time: number?)
	local amount = math.clamp(math.floor(3 + size * 3), 3, 8)
	for i = 1, amount do
		local turn = CFrame.Angles(i * 1.7, i * 2.3, i * 0.9)
		plate(
			fx,
			on,
			turn * CFrame.new(0, 0, size * 0.42),
			Vector3.new(size * 1.1, size * (0.35 + i % 3 * 0.25), 0.16 + size * 0.12),
			TONES[i % 5 + 1],
			{ time = time, rise = 0.03, sink = 0.05 }
		)
	end
end

-- Tells that several abilities share ----------------------------------------------------------------------------------------

-- A small piece lying on the ground: a plate, a nail or a buckle, with a glint now and then.
local function scrap(fx: Fx)
	local floor, kind = Paint.ground(fx.at), math.random(1, 3)
	local size = if kind == 1
		then Vector3.new(1.2, 0.14, 0.85)
		elseif kind == 2 then Vector3.new(0.2, 0.2, 1.7)
		else Vector3.new(0.8, 0.22, 0.8)
	fx:solid({
		cf = CFrame.new(floor + UP * 0.2)
			* CFrame.Angles(math.random() * 0.4 - 0.2, math.random() * 6, math.random() * 0.5 - 0.25),
		size = size,
		color = TONES[math.random(1, 5)],
		material = M.Metal,
		sink = 0.15,
	})
	fx:every(2.4 + math.random(), nil, function()
		if fx.alive then
			glint(fx, floor + UP * 0.5, 1.1, 0.4)
		end
	end)
end

-- A piece leaves the ground and snaps on to a body.
local function fetch(fx: Fx)
	local from: Vector3 = fx.data.from
	local part = pivot(fx, from, fx.time + 0.05)
	plate(
		fx,
		part,
		CFrame.new(),
		Vector3.new(1.1, 0.16, 0.8),
		TONES[math.random(1, 5)],
		{ time = fx.time + 0.05, rise = 0.02 }
	)
	local bend = Vector3.new(math.random() - 0.5, 0.7, math.random() - 0.5) * 5
	local function path(k: number): Vector3
		local to = Paint.where(fx.target) or fx.to
		return from:Lerp(to, k * k) + bend * math.sin(k * math.pi)
	end
	fx:ribbon(path, { time = fx.time, width = 0.4, life = 0.14, color = STEEL })
	fx:each(fx.time, function(k)
		part.CFrame = CFrame.new(path(k)) * CFrame.Angles(k * 9, k * 7, 0)
		return nil
	end, function()
		local to = Paint.where(fx.target) or fx.to
		sparks(fx, to, 3)
		fx:sound("snap", { at = to, volume = 0.25, pitch = 1.2 + math.random() * 0.2 })
	end)
end

-- Plates worn over chest and shoulders.
local function wear(fx: Fx, target: Model, color: Color3, bulk: number?)
	local fat = bulk or 0
	local torso = limb(target, "Torso")
	if torso then
		for side = -1, 1, 2 do
			plate(
				fx,
				torso,
				CFrame.new(0, 0.3, side * (0.6 + fat)) * CFrame.Angles(side * 0.08, 0, 0),
				Vector3.new(1.9 + fat, 1.2 + fat, 0.2 + fat),
				color
			)
			plate(fx, torso, CFrame.new(0, -0.55, side * (0.56 + fat)), Vector3.new(1.6 + fat, 0.5, 0.18 + fat), DARK)
		end
		plate(fx, torso, CFrame.new(0, 0.3, -0.72 - fat * 1.5), Vector3.new(0.3, 1, 0.1), BRASS)
	end
	for side = -1, 1, 2 do
		local arm = limb(target, if side < 0 then "Left Arm" else "Right Arm")
		if arm then
			plate(
				fx,
				arm,
				CFrame.new(side * 0.12, 0.75, 0) * CFrame.Angles(0, 0, side * -0.25),
				Vector3.new(1.35 + fat, 0.6 + fat, 1.35 + fat),
				color
			)
		end
	end
end

local function plated(fx: Fx)
	local on = fx.target or fx.caster
	wear(fx, on, STEEL)
	glint(fx, fx.at, 3)
	arcs(fx, fx.at, 2.6, UP, 3)
	fx:sound("guard_up", { volume = 0.45, pitch = 1.15 })
	fx:onEnd(function(how)
		if how == "break" then
			fx:shatter({ amount = 8, size = 0.33, color = STEEL, material = M.Metal })
			fx:sound("guard_break", { volume = 0.45 })
		end
	end)
end

local function fizzle(fx: Fx)
	sparks(fx, fx.at, 4)
	fx:sound("denied", { volume = 0.45 })
end

-- 1 Scrap Shot --------------------------------------------------------------------------------------------------------------

Metal["Scrap Shot"] = {
	cast = function(fx)
		draw(fx, 2.2, 1.05)
		fx:gather({ at = fx:hand(), radius = 5, time = 0.18, color = STEEL, puff = "streak" })
	end,
	ball = function(fx)
		local size = math.max(1.5, (fx.data.size or 0.5) * 1.9)
		bundle(fx, fx.part, size)
		streakOf(fx, size * 1.3)
		fx:each(nil, function(_, _, age)
			fx.part.CFrame = CFrame.new(fx.part.Position) * CFrame.Angles(age * 17, age * 6, 0)
			return nil
		end)
		fx:stream("ember", { rate = 24, color = WARM, scale = 0.9 })
		-- Two turning bands of force hold the bundle together.
		for i = 0, 1 do
			fx:flat("ringBroken", {
				on = fx.part,
				face = true,
				size = size * (2.6 + i),
				spin = if i == 0 then 500 else -380,
				color = if i == 0 then MAGNET else WARM,
				glow = 1.6,
			})
		end
		fx:ring({ dir = fx.dir, from = 0.4, to = 1 + size, time = 0.18, color = PALE, thick = 0.1 })
		fx:sound("dash", { volume = 0.35, pitch = 1.3 })
	end,
	ballEnd = function() end,
	-- The bundle bursts open; every piece of it falls.
	scatter = function(fx)
		local amount = fx.data.amount or 1
		clash(fx, 2 + amount * 0.45, UP)
		fx:shatter({ amount = 3 + amount * 2, size = 0.39, speed = 17, color = STEEL, material = M.Metal, time = 1 })
		fx:shake(0.08 + amount * 0.04, fx.at)
		fx:voice("hit", { volume = 0.7 })
	end,
}

-- 2 Hilt Hop -----------------------------------------------------------------------------------------------------------------

Metal["Hilt Hop"] = {
	cast = function(fx)
		draw(fx, 1.6, 1.1)
	end,
	-- The blade flies ahead, trailing the line that will haul the body.
	hurl = function(fx)
		local from: Vector3, to = fx.data.from, fx.to
		local way = to - from
		local dir = if way.Magnitude > 0.1 then way.Unit else fx.dir
		local part = pivot(fx, from, fx.time + 0.5)
		blade(fx, part, CFrame.new(), 5, STEEL, fx.time + 0.42)
		fx:each(fx.time + 0.5, function(_, _, age)
			local k = math.min(1, age / fx.time)
			local shiver = if k >= 1 then math.sin(age * 90) * 0.06 * math.max(0, 1 - (age - fx.time) * 3) else 0
			part.CFrame = CFrame.lookAlong(from:Lerp(to, k), dir) * CFrame.Angles(shiver, 0, 0)
			return nil
		end)
		fx:beam(
			fx.caster,
			part,
			{ width = 0.28, time = fx.time + 0.35, color = BLUE, strip = "chain", taper = false, grow = 0 }
		)
		fx:ribbon(function(k)
			return from:Lerp(to, k)
		end, { time = fx.time, width = 1.1, life = 0.16, color = PALE })
		fx:sound("dash", { at = from, volume = 0.45, pitch = 1.35 })
	end,
	caught = function(fx)
		clash(fx, 1.6)
		arcs(fx, fx.at, 2.4, fx.dir, 5, 0.16)
		fx:sound("snap", { volume = 0.6, pitch = 0.9 })
	end,
	-- Sparks skip from the heels.
	fly = function(fx)
		fx:rush({ color = STEEL, ghosts = 0, width = 0.7, puff = "ember", time = fx.time })
		fx:every(0.05, 4, function()
			sparks(fx, Paint.ground(fx.at) + UP * 0.4, 4, -fx.dir + UP * 0.5)
		end)
	end,
	grab = function(fx)
		fx:slash({ at = fx.at, radius = 4.5, arc = 200, tilt = 40, width = 1.7, color = MAGNET, core = false })
		clash(fx, 1.8)
		fx:freeze(0.05)
		fx:shake(0.16, fx.at)
		fx:voice("hit", { volume = 0.7 })
	end,
}

-- 3 Plate Fist -----------------------------------------------------------------------------------------------------------------

Metal["Plate Fist"] = {
	-- Plates run down the arm one after the other and stack over the hand.
	cast = function(fx)
		local arm = limb(fx.caster, "Right Arm")
		if arm then
			local time = math.max(fx.time, 0.32) + 0.4
			for i = 1, 6 do
				local options: any = {
					on = arm,
					cf = CFrame.new(0, 1, 0),
					size = Vector3.new(1.35 + i * 0.13, 0.42, 1.35 + i * 0.13),
					color = TONES[i % 3 + 1],
					material = M.Metal,
					time = time,
					rise = 0.05,
				}
				fx:solid(options)
				fx:each(time, function(_, _, age)
					local k = math.clamp((age - i * 0.025) / 0.14, 0, 1)
					options.cf = CFrame.new(0, 1 - (1.1 + (7 - i) * 0.36) * k * k, 0)
						* CFrame.Angles(0, (1 - k) * 0.8, 0)
					return nil
				end)
			end
			for i = -1, 1 do
				plate(
					fx,
					arm,
					CFrame.new(i * 0.6, -1.95, 0),
					Vector3.new(0.5, 0.5, 1.7),
					PALE,
					{ time = time, rise = 0.28 }
				)
			end
		end
		fx:every(0.05, 4, function(i)
			fx:sound("snap", { at = fx:hand(), volume = 0.22, pitch = 0.9 + i * 0.08 })
		end)
		fx:voice("cast", { volume = 0.6, pitch = 0.9 })
	end,
	lunge = function(fx)
		fx:rush({ color = STEEL, ghosts = 0, width = 0.8, time = fx.time })
	end,
	-- A square front of force, drawn as two frames that grow.
	punch = function(fx)
		local r = fx.radius
		for i = 0, 1 do
			fx:after(i * 0.04, function()
				fx:ring({
					at = fx.at + fx.dir * (2.5 + i * 2),
					dir = fx.dir,
					from = 0.6,
					to = 1.6 + i * 1.2,
					time = 0.22,
					color = if i == 1 then STEEL else BLUE,
					thick = 0.12,
				})
			end)
		end
		local front = fx.at + fx.dir * math.min(5, r * 0.5)
		glint(fx, front, 5, 0.16)
		sparks(fx, front, 14, fx.dir)
		fx:shatter({
			at = front,
			amount = 6,
			size = 0.29,
			dir = fx.dir * 1.5,
			speed = 18,
			color = STEEL,
			material = M.Metal,
		})
		fx:lines(0.14)
		fx:freeze(0.07)
		fx:shake(0.35, front)
		fx:voice("big", { volume = 0.7 })
	end,
	-- Body without armour: a dull outline while it is weak.
	bare = function(fx)
		fx:aura({ target = fx.target, time = fx.time, color = DARK, edge = BLUE, fill = 0.85, line = 0.5 })
	end,
}

-- 4 Caltrop Scatter --------------------------------------------------------------------------------------------------------------

Metal["Caltrop Scatter"] = {
	cast = function(fx)
		local hand = fx:hand(-1)
		fx:ribbon(function(k)
			return hand - fx.dir * 7 * k + UP * math.sin(k * math.pi) * 2
		end, { time = 0.16, width = 1.3, color = MAGNET, core = false, puff = "streak", rate = 60 })
		fx:voice("cast", { pitch = 1.25, volume = 0.65 })
	end,
	-- Each jack is two crossed bars that skip once and settle.
	jacks = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		local from = (Paint.where(fx.caster) or floor) - UP
		for i = 1, 14 do
			local out = round(i * 5 % 14, 14, r * (0.28 + 0.66 * ((i * 0.618) % 1)), 0.2)
			local spot = Paint.ground(floor + out) + UP * 0.55
			local base = CFrame.Angles(i, i * 2, i * 0.7)
			local options: { any } = {}
			for bar = 0, 1 do
				local bit: any = {
					cf = CFrame.new(floor),
					on = fx.part,
					size = Vector3.new(0.28, 2, 0.28),
					color = if bar == 0 then WARM else STEEL,
					material = M.Metal,
					rise = 0.02,
				}
				fx:solid(bit)
				table.insert(options, bit)
			end
			local land = 0.28 + i * 0.012
			fx:each(land, function(k)
				local hop = math.abs(math.cos(k * math.pi * 1.5)) * (1 - k) * 2
				local at = CFrame.new(from:Lerp(spot, k) + UP * hop) * base * CFrame.Angles((1 - k) * 9, 0, 0)
				for bar, bit in options do
					bit.cf = fx.part.CFrame:ToObjectSpace(at * CFrame.Angles(0, 0, (bar - 1) * math.pi / 2))
				end
				return nil
			end)
		end
		fx:flat("ringThin", { at = floor + UP * 0.12, size = r * 2, color = MAGNET, glow = 1.6, alpha = 0.2 })
		-- They land in one wave, and the wave shows.
		fx:after(0.28, function()
			fx:ring({ at = floor + UP * 0.4, from = 1, to = r, time = 0.3, color = WARM, thick = 0.2 })
			sparks(fx, floor + UP * 0.6, 14, UP)
		end)
		fx:every(0.35, nil, function(i)
			if fx.alive then
				glint(
					fx,
					floor + round(i * 5 % 14, 14, r * (0.28 + 0.66 * ((i * 0.618) % 1)), 0.2) + UP * 0.8,
					1.6,
					0.35
				)
			end
		end)
		fx:sound("trap_set", { volume = 0.45, pitch = 1.2 })
	end,
	prick = function(fx)
		sparks(fx, Paint.ground(fx.at) + UP * 0.5, 6, UP)
		glint(fx, Paint.ground(fx.at) + UP * 0.6, 4, 0.2)
		fx:sound("snap", { volume = 0.4, pitch = 1.25 })
	end,
}

-- 5 Iron Ox ------------------------------------------------------------------------------------------------------------------------

-- A squat casting: barrel, hump, low head with a ring, horns as curved bars, four posts.
local function ox(fx: Fx, on: BasePart, s: number, time: number?)
	local o: Look = { time = time, rise = 0.04, sink = 0.1 }
	local function part(x: number, y: number, z: number, size: Vector3, color: Color3, turn: CFrame?)
		plate(fx, on, CFrame.new(x * s, y * s, z * s) * (turn or CFrame.new()), size * s, color, o)
	end
	part(0, 0, 0.1, Vector3.new(1.3, 1.05, 2), DARK)
	part(0, 0.5, -0.45, Vector3.new(1.15, 0.6, 0.9), BLUE)
	part(0, 0.05, -1.25, Vector3.new(0.8, 0.75, 0.7), DARK)
	part(0, -0.15, -1.65, Vector3.new(0.6, 0.35, 0.25), BRASS)
	for side = -1, 1, 2 do
		part(side * 0.6, 0.35, -1.3, Vector3.new(0.6, 0.2, 0.2), PALE, CFrame.Angles(0, 0, side * 0.25))
		part(side * 0.92, 0.6, -1.4, Vector3.new(0.17, 0.5, 0.17), PALE, CFrame.Angles(-0.2, 0, side * -0.2))
		part(side * 0.45, -0.75, -0.55, Vector3.new(0.4, 0.6, 0.45), DARK)
		part(side * 0.45, -0.75, 0.75, Vector3.new(0.4, 0.6, 0.45), DARK)
	end
end

Metal["Iron Ox"] = {
	cast = function(fx)
		draw(fx, 2.4, 0.8)
	end,
	ox = function(fx)
		ox(fx, fx.part, 1.4)
		-- The charge it makes, for a moment, in light.
		fx:figure("ox", {
			on = fx.part,
			size = 9,
			time = 0.6,
			from = 0.4,
			color = WARM,
			glow = 1.4,
			mirror = fx.dir:Dot(workspace.CurrentCamera.CFrame.RightVector) < 0,
		})
		streakOf(fx, 2)
		fx:beam(fx.caster, fx.part, { width = 1, color = WARM, strip = "chain", taper = false, sag = 1.5, grow = 0 })
		fx:sound("dash", { volume = 0.4, pitch = 0.8 })
	end,
	oxEnd = function() end,
	land = function(fx)
		landing(fx, 0.8)
		fx:crater({ radius = 3, amount = 6, time = 2 })
		fx:sound("stomp", { volume = 0.8, pitch = 0.75 })
		fx:voice("hit", { volume = 0.5, pitch = 0.8 })
	end,
	anchored = function(fx)
		ox(fx, fx.part, 1.5)
		fx:mark("ripple", { size = 8, color = DARK, glow = 0.8, alpha = 0.3 })
		fx:onEnd(function()
			fx:shatter({ amount = 9, size = 0.52, color = DARK, material = M.Metal, speed = 11 })
		end)
	end,
	-- A chain close to the ground, with a line of filings under it that says: jump here.
	chain = function(fx)
		local a, b = fx.data.a, fx.data.b
		local function low(place: any): Vector3?
			local at = Paint.where(place)
			return if at then Paint.ground(at) + UP * 1.3 else nil
		end
		fx:beam(function()
			return low(a)
		end, function()
			return low(b)
		end, { width = 1, color = STEEL, strip = "chain", taper = false, wave = 0.12, flow = 0 })
		fx:beam(function()
			local at = low(a)
			return if at then at - UP * 1.05 else nil
		end, function()
			local at = low(b)
			return if at then at - UP * 1.05 else nil
		end, { width = 1.3, color = WARM, alpha = 0.45, strip = "smoke", flow = 0.4 })
		fx:every(0.18, nil, function()
			local p, q = low(a), low(b)
			if fx.alive and p and q then
				sparks(fx, p:Lerp(q, 0.3 + math.random() * 0.7) - UP * 0.9, 2, UP)
			end
		end)
	end,
	trip = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.8
		fx:ring({ at = floor, from = 0.5, to = 2.6, time = 0.2, color = STEEL, thick = 0.2 })
		sparks(fx, floor, 9)
		fx:puff("dust", { at = floor, amount = 5, color = BLUE })
		fx:sound("snap", { volume = 0.5, pitch = 0.75 })
		fx:sound("stomp", { volume = 0.4 })
	end,
}

-- 6 Magnet Thief ---------------------------------------------------------------------------------------------------------------------

Metal["Magnet Thief"] = {
	cast = function(fx)
		draw(fx, 2, 1.15)
	end,
	-- Field lines: they leave the hand spread, and meet at the target.
	pull = function(fx)
		local target = fx.target
		local hand = fx:hand()
		for i = 1, 6 do
			local roll = round(i, 6, 1)
			fx:ribbon(function(k)
				local to = (if target then Paint.where(target) else nil) or fx.to
				local dir = (to - hand).Unit
				local side = dir:Cross(UP).Unit
				local bow = (side * roll.X + side:Cross(dir) * roll.Z) * 3.4 * math.sin(k * math.pi)
				return to:Lerp(hand, k) + bow
			end, {
				time = fx.time * 0.85,
				width = 0.4,
				life = 0.26,
				color = if i % 2 == 0 then BLUE else STEEL,
				tail = DARK,
				core = i % 2 == 0,
			})
		end
		if target then
			fx:every(0.09, 3, function()
				fx:puff(
					"streak",
					{ at = Paint.where(target), amount = 3, dir = hand - fx.to, spread = 20, color = STEEL }
				)
			end)
		end
		fx:sound("breath", { at = hand, volume = 0.5, pitch = 0.8 })
	end,
	yank = function(fx)
		clash(fx, 1.7)
		local to = Paint.where(fx.caster) or fx.to
		fx:ribbon(function(k)
			return fx.at:Lerp(to, k * 0.7) + UP * math.sin(k * math.pi)
		end, { time = 0.14, width = 1, color = PALE })
		fx:voice("hit", { volume = 0.7 })
	end,
	-- The hand is empty: a grip shows and turns over the arm for the second it is gone.
	disarmed = function(fx)
		local target = fx.target
		local arm = limb(target, "Right Arm")
		if arm then
			local part = pivot(fx, arm.Position, fx.time)
			blade(fx, part, CFrame.new(), 3.4, BLUE, fx.time)
			local me = fx.caster
			fx:each(fx.time, function(_, _, age)
				local to = Paint.where(me)
				if arm.Parent and to then
					local way = flatDir(to - arm.Position)
					part.CFrame = CFrame.lookAlong(
						arm.Position + way * (1.7 + math.sin(age * 40) * 0.12) + UP * 0.6,
						way
					) * CFrame.Angles(0, 0, math.sin(age * 26) * 0.25)
				end
				return nil
			end)
			fx:beam(arm, part, { width = 0.4, time = fx.time, color = BLUE, wave = 0.2 })
		end
	end,
	borrowed = function(fx)
		local arm = limb(fx.caster, "Right Arm")
		if arm then
			for i = 1, 4 do
				plate(
					fx,
					arm,
					CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, -0.45 - i % 2 * 0.25, -0.62),
					Vector3.new(0.7, 0.6, 0.12),
					TONES[i]
				)
			end
			fx:stream("ember", { on = arm, rate = 6, color = WARM, scale = 0.5 })
		end
		fx:every(0.8, nil, function(i)
			if fx.alive then
				fx:spiral({
					on = arm,
					from = 1.3,
					to = 1.3,
					turns = 1,
					phase = i * 0.3,
					time = 0.35,
					width = 0.22,
					color = BLUE,
				})
			end
		end)
		fx:sound("buff", { volume = 0.45, pitch = 1.1 })
	end,
}

-- 7 Borrowed Armour --------------------------------------------------------------------------------------------------------------------

Metal["Borrowed Armour"] = {
	cast = function(fx)
		arcs(fx, fx.at, 2.6, UP, 4)
		glint(fx, fx.at + UP, 2.4)
		fx:voice("cast", { volume = 0.7, pitch = 0.95 })
	end,
	-- Plates leave one body open, cross the gap in a line and close on the other.
	harness = function(fx)
		local from: Vector3 = fx.data.from
		local amount = 2 + 2 * (fx.data.amount or 3)
		for i = 1, amount do
			local part = pivot(fx, from, fx.time + 0.1)
			local size = if i % 2 == 0 then Vector3.new(1.8, 1.1, 0.2) else Vector3.new(1.2, 0.6, 0.3)
			plate(fx, part, CFrame.new(), size, TONES[i % 4 + 1], { time = fx.time + 0.1, rise = 0.03 })
			local bow = round(i, amount, 2.6)
			local function path(k: number): Vector3
				local to = Paint.where(fx.target) or fx.to
				return from:Lerp(to, k) + (UP * 2.5 + bow) * math.sin(k * math.pi)
			end
			local late = (i - 1) / amount * 0.4
			fx:each(fx.time + 0.1, function(_, _, age)
				local k = math.clamp((age / fx.time - late) / 0.6, 0, 1)
				local at = path(k)
				local ahead = path(math.min(1, k + 0.05)) - at
				part.CFrame = CFrame.lookAlong(at, if ahead.Magnitude > 0.05 then ahead.Unit else fx.dir)
					* CFrame.Angles(0, 0, (1 - k) * 3)
				return nil
			end)
			fx:after(fx.time * (late + 0.6), function()
				local to = Paint.where(fx.target) or fx.to
				glint(fx, to + bow * 0.3, 1.8, 0.14)
				fx:sound("snap", { at = to, volume = 0.3, pitch = 0.85 + i * 0.06 })
			end)
		end
		fx:ribbon(function(k)
			return from:Lerp(Paint.where(fx.target) or fx.to, k) + UP * 2.5 * math.sin(k * math.pi)
		end, { time = fx.time, width = 1, life = 0.25, color = STEEL, tail = BLUE })
	end,
	lent = function(fx)
		local on = fx.target or fx.caster
		wear(fx, on, STEEL, 0.12)
		for side = -1, 1, 2 do
			local leg = limb(on, if side < 0 then "Left Leg" else "Right Leg")
			if leg then
				plate(fx, leg, CFrame.new(0, -0.1, -0.56), Vector3.new(0.9, 1.2, 0.16), BLUE)
			end
		end
		fx:ring({ from = 3.2, to = 1, time = 0.22, color = PALE, thick = 0.2 })
		fx:sound("guard_up", { volume = 0.6 })
		fx:onEnd(function(how)
			fx:shatter({
				amount = if how == "break" then 12 else 6,
				size = 0.39,
				speed = 10,
				color = STEEL,
				material = M.Metal,
			})
			if how == "break" then
				fx:sound("guard_break", { volume = 0.5 })
			end
		end)
	end,
}

-- 8 Shield Roof -----------------------------------------------------------------------------------------------------------------------------

Metal["Shield Roof"] = {
	cast = function(fx)
		draw(fx, 2.2, 0.9)
	end,
	-- Three rows of lids climb from the front rim to over the head; the back stays open, so does the view.
	roof = function(fx)
		local r = fx.radius
		local on = fx.part
		local root = limb(fx.target or fx.caster, "HumanoidRootPart")
		local parts: { { cf: CFrame, options: any, late: number } } = {}
		for row = 0, 2 do
			local rise = 0.3 + row * 0.42 -- angle above the ground
			local amount = 7 - row * 2
			for i = 1, amount do
				local turn = (i - (amount + 1) / 2) / amount * (2.5 - row * 0.2)
				local cf = CFrame.new(0, -2.6, 0)
					* CFrame.Angles(0, turn, 0)
					* CFrame.Angles(rise, 0, 0)
					* CFrame.new(0, 0, -r * 0.92)
				local options: any = {
					on = root or on,
					cf = cf,
					size = Vector3.new(r * (0.37 - row * 0.02), r * 0.4, 0.22),
					color = TONES[(i + row) % 4 + 1],
					material = M.Metal,
					alpha = 0.06 + row * 0.17,
					rise = 0.05,
					sink = 0.2,
				}
				fx:solid(options)
				table.insert(
					parts,
					{ cf = cf, options = options, late = row * 0.08 + math.abs(i - (amount + 1) / 2) * 0.03 }
				)
			end
		end
		fx:each(0.6, function(_, _, age)
			for i, p in parts do
				local k = math.clamp((age - p.late) / 0.16, 0, 1)
				p.options.cf = p.cf
					* CFrame.new(0, 0, -(1 - k) * 9)
					* CFrame.Angles(0, 0, (1 - k) * (if i % 2 == 0 then 2 else -2))
			end
			return nil
		end)
		fx:every(0.08, 4, function(i)
			fx:sound("snap", { volume = 0.26, pitch = 0.8 + i * 0.07 })
		end)
		fx:flat("ringThin", { on = on, offset = UP * -2.7, size = r * 2, color = BLUE, glow = 1, alpha = 0.6 })
		fx:sound("guard_up", { volume = 0.6, pitch = 0.9 })
		fx:onEnd(function()
			fx:shatter({
				amount = 14,
				size = 0.59,
				area = r * 0.6,
				speed = 9,
				color = STEEL,
				material = M.Metal,
				time = 1,
			})
			fx:sound("vanish", { volume = 0.35 })
		end)
	end,
	tink = function(fx)
		glint(fx, fx.at, 2.6, 0.14)
		sparks(fx, fx.at, 6, fx.dir)
		fx:ring({ dir = fx.dir, from = 0.2, to = 1.8, time = 0.18, color = PALE, thick = 0.1 })
		fx:sound("guard_hit", { volume = 0.4, pitch = 1.1 })
	end,
}

-- 9 Blade Catcher ------------------------------------------------------------------------------------------------------------------------------

Metal["Blade Catcher"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.6, pitch = 1.2 })
	end,
	-- Toothed bars snap out of both forearms and cross.
	scissors = function(fx)
		for side = -1, 1, 2 do
			local arm = limb(fx.caster, if side < 0 then "Left Arm" else "Right Arm")
			if arm then
				plate(fx, arm, CFrame.new(0, -0.55, -0.62), Vector3.new(0.5, 2.6, 0.18), STEEL, { rise = 0.05 })
				for i = 0, 3 do
					plate(
						fx,
						arm,
						CFrame.new(-side * 0.38, -1.5 + i * 0.55, -0.64) * CFrame.Angles(0, 0, math.pi / 4),
						Vector3.new(0.3, 0.3, 0.14),
						PALE,
						{ rise = 0.07 }
					)
				end
			end
		end
		local front = fx.at + fx.dir * 2 + UP * 0.6
		for side = -1, 1, 2 do
			fx:slash({
				at = fx.at + UP * 0.6,
				radius = 2.6,
				arc = 110,
				tilt = 50 * side,
				back = side < 0,
				width = 0.6,
				color = STEEL,
			})
		end
		glint(fx, front, 2.6)
		fx:sound("snap", { volume = 0.5, pitch = 1.1 })
	end,
	blocked = function(fx)
		clash(fx, 1.5)
		fx:sound("guard_hit", { volume = 0.5 })
	end,
	-- Their blade breaks in the teeth: long bright shards, one still picture, silence.
	snapped = function(fx)
		local from: Vector3 = fx.data.from
		local at = from:Lerp(fx.at, 0.5) + UP * 0.6
		local side = flatDir(fx.at - from):Cross(UP)
		glint(fx, at, 7, 0.2)
		fx:ring({ at = at, dir = (fx.at - from).Unit, from = 0.4, to = 4, time = 0.22, color = PALE, thick = 0.12 })
		for i = 1, 5 do
			local way = side * (i - 3) * 0.7 + UP * (1.1 - math.abs(i - 3) * 0.2)
			local part = pivot(fx, at, 0.75)
			plate(fx, part, CFrame.new(), Vector3.new(0.4, 0.1, 1.1), PALE, { time = 0.75, rise = 0.02, sink = 0.2 })
			fx:each(0.75, function(_, _, age)
				part.CFrame = CFrame.new(at + way * 11 * age - UP * 20 * age * age)
					* CFrame.Angles(age * 14, i, age * 9)
				return nil
			end)
		end
		sparks(fx, at, 16)
		fx:freeze(0.08)
		fx:impact()
		fx:shake(0.3, at)
		fx:sound("counter", { at = at, volume = 0.6, pitch = 0.9 })
		fx:voice("hit", { at = at, volume = 0.7 })
	end,
	chipped = function(fx)
		local arm = limb(fx.target, "Right Arm")
		if arm then
			fx:stream("ember", { on = arm, rate = 9, color = WARM, scale = 0.6 })
			fx:flat("ringBroken", {
				on = arm,
				offset = UP * -1,
				face = true,
				size = 2.2,
				spin = 70,
				color = BLUE,
				glow = 1.4,
				alpha = 0.3,
			})
		end
	end,
}

-- 10 Iron Filings ---------------------------------------------------------------------------------------------------------------------------------

Metal["Iron Filings"] = {
	cast = function(fx)
		draw(fx, 1.8, 1.2)
		fx:puff("dust", { at = fx:hand(), dir = fx.dir, spread = 25, speed = { 14, 26 }, amount = 10, color = DARK })
	end,
	-- Field lines lie combed on the floor, dark glitter sinks through the air.
	dust = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:stream(
			"dust",
			{ rate = 16, area = r, height = 6, offset = CFrame.new(0, 3, 0), scale = 1, color = DARK, dir = -UP }
		)
		fx:stream("star", {
			rate = 38,
			area = r,
			offset = CFrame.new(0, 6, 0),
			dir = -UP,
			spread = 8,
			speed = { 2, 5 },
			scale = 0.55,
			color = STEEL,
		})
		fx:flat("ringThin", { at = floor + UP * 0.15, size = r * 2, color = BLUE, glow = 1.4, alpha = 0.2 })
		fx:every(0.32, nil, function(i)
			if not fx.alive then
				return
			end
			-- Lines run from pole to pole, bowed out, as filings on paper do.
			local axis = Vector3.xAxis
			local bow = ((i * 3) % 7 - 3) / 3
			fx:ribbon(function(k)
				local x = -math.cos(k * math.pi) * r * (0.35 + 0.6 * math.abs(bow))
				return floor
					+ UP * (0.4 + 1.6 * math.sin(k * math.pi))
					+ axis * x
					+ Vector3.zAxis * bow * r * 0.9 * math.sin(k * math.pi)
			end, { time = 0.4, width = 0.4, life = 0.55, color = BLUE, tail = DARK, core = false })
		end)
		fx:hum(nil, 0.3)
	end,
	-- Filings stand up on the body in combed lines.
	cling = function(fx)
		local on = fx.target
		if on then
			fx:aura({ target = on, time = 1.6, color = DARK, edge = PALE, fill = 0.45, line = 0.05 })
			for i = 0, 2 do
				fx:spiral({
					on = on,
					at = fx.at + UP * (i * 1.3 - 1.5),
					from = 1.7,
					to = 1.5,
					up = 0.4,
					turns = 0.7,
					phase = i * 0.33,
					time = 0.3,
					width = 0.35,
					color = STEEL,
					tail = DARK,
				})
			end
		end
		sparks(fx, fx.at, 4)
		fx:sound("snap", { volume = 0.2, pitch = 1.4 })
	end,
}

-- 11 Sword Hunt ----------------------------------------------------------------------------------------------------------------------------------------

Metal["Sword Hunt"] = {
	cast = function(fx)
		draw(fx, 2.6, 0.9)
		fx:sound("breath", { volume = 0.4 })
	end,
	-- A blade leaves the ground, takes its place in the fan over the caster and turns to the target.
	hang = function(fx)
		local from: Vector3 = fx.data.from
		local root = limb(fx.target or fx.caster, "HumanoidRootPart")
		local part = pivot(fx, from, fx.time)
		if not root then
			return
		end
		local a = (fx.data.i - 1) / fx.data.amount * math.pi - math.pi / 2
		blade(fx, part, CFrame.new(), 3.2, if fx.data.i % 3 == 0 then BLUE else STEEL, fx.time)
		fx:ribbon(function()
			return part.Position
		end, { time = 0.45, width = 0.5, life = 0.2, color = STEEL })
		fx:each(fx.time, function(_, _, age)
			local look = flatDir(root.CFrame.LookVector)
			local seat = root.Position + UP * (4.5 + 2.4 * math.cos(a)) + look:Cross(UP) * math.sin(a) * 6
			local k = 1 - (1 - math.min(1, age / 0.45)) ^ 3
			local turn = math.clamp((age - 0.4) / 0.25, 0, 1)
			local at = from:Lerp(seat, k) + UP * math.sin(age * 5 + a) * 0.15
			part.CFrame = CFrame.lookAlong(at, (UP * (1 - turn) + look * (turn + 0.01)).Unit, look:Cross(UP))
				* CFrame.Angles(0, 0, (1 - k) * 6)
			return nil
		end)
		fx:after(0.62, function()
			glint(fx, part.Position, 1.6, 0.2)
			if fx.data.i <= 4 then
				fx:sound("snap", { volume = 0.2, pitch = 1 + fx.data.i * 0.05 })
			end
		end)
	end,
	blade = function(fx)
		blade(fx, fx.part, CFrame.new(), 3.2, STEEL)
		streakOf(fx, 0.9, PALE)
		fx:sound("dash", { volume = 0.22, pitch = 1.5 + math.random() * 0.2 })
	end,
	bladeEnd = function(fx)
		clash(fx, 1)
		fx:slash({ radius = 1.8, arc = 120, tilt = math.random(-70, 70), width = 1, color = MAGNET, core = false })
	end,
}

-- 12 Ribbon Blade ------------------------------------------------------------------------------------------------------------------------------------------

Metal["Ribbon Blade"] = {
	cast = function(fx)
		draw(fx, 2, 1.1)
	end,
	-- Two long bands: they run low past the wielder and wide on the far side, never through the view.
	bands = function(fx)
		local r = fx.radius
		local function loop(phase: number, high: number, tilt: number, color: Color3)
			local turns = fx.time / 0.84
			fx:ribbon(function(k)
				local a = (k * turns + phase) * math.pi * 2
				local far = r * (0.62 + 0.33 * math.sin(a * 0.5 + phase * 7))
				local lean = math.sin(a + tilt) * 1.3
				return fx.part.Position + Vector3.new(math.cos(a) * far, high + lean, math.sin(a) * far)
			end, { time = fx.time, width = 1.05, life = 0.36, color = color, tail = DARK, flat = UP, core = false })
		end
		loop(0, -0.9, 0, MAGNET)
		loop(0.5, 0, 1.6, WARM)
		fx:every(0.42, math.floor(fx.time / 0.42), function(i)
			fx:slash({
				at = fx.part.Position - UP * 0.5,
				dir = round(i * 3, 7, 1),
				radius = r * 0.82,
				arc = 160,
				tilt = if i % 2 == 0 then 12 else -12,
				back = i % 2 == 0,
				width = 1.5,
				color = MAGNET,
				core = false,
			})
			fx:sound("dash", { volume = 0.3, pitch = 1.25 + i % 3 * 0.1 })
		end)
		fx:flat(
			"ringBroken",
			{ on = fx.part, offset = UP * -2.75, size = r * 2, spin = 160, color = BLUE, glow = 1, alpha = 0.6 }
		)
	end,
	hit = function(fx)
		glint(fx, fx.at, 2.4, 0.14)
		fx:slash({ radius = 2, arc = 130, tilt = math.random(-60, 60), width = 0.9, color = MAGNET, core = false })
		sparks(fx, fx.at, 5)
		fx:voice("hit", { volume = 0.35, pitch = 1.2 })
	end,
}

-- 13 Shed Plate ----------------------------------------------------------------------------------------------------------------------------------------------

Metal["Shed Plate"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.6, pitch = 1.05 })
	end,
	-- One loose plate stands a hand away from the chest and trembles.
	ready = function(fx)
		local torso = limb(fx.caster, "Torso")
		if torso then
			local options: any = {
				on = torso,
				cf = CFrame.new(0, 0, -1),
				size = Vector3.new(2.8, 2.9, 0.26),
				color = STEEL,
				material = M.Metal,
				rise = 0.06,
				sink = 0.08,
			}
			fx:solid(options)
			plate(fx, torso, CFrame.new(0, 0, -0.78), Vector3.new(1.2, 1.3, 0.12), WARM)
			fx:each(nil, function(_, _, age)
				options.cf = CFrame.new(0, 0, -1.6 + math.sin(age * 60) * 0.04)
					* CFrame.Angles(0, 0, math.sin(age * 47) * 0.03)
				return nil
			end)
		end
		-- Two shoulder plates lift with it: they are what the caster sees from behind.
		for side = -1, 1, 2 do
			if torso then
				plate(
					fx,
					torso,
					CFrame.new(side * 1.95, 0.9, -0.5) * CFrame.Angles(0, side * 0.5, side * -0.35),
					Vector3.new(1.2, 1.5, 0.2),
					BLUE
				)
			end
		end
		arcs(fx, fx.at + fx.dir, 3, fx.dir, 5, 0.2)
		fx:sound("ready", { volume = 0.4 })
	end,
	blocked = function(fx)
		clash(fx, 2)
		fx:ring({ from = 0.6, to = 4.5, time = 0.24, dir = fx.dir, color = PALE, thick = 0.2 })
		fx:freeze(0.05)
		fx:shake(0.25, fx.at)
		fx:sound("counter", { volume = 0.55 })
	end,
	plate = function(fx)
		plate(fx, fx.part, CFrame.new(), Vector3.new(2.3, 2.4, 0.28), STEEL, { rise = 0.02 })
		plate(fx, fx.part, CFrame.new(0, 0, -0.16), Vector3.new(1.4, 0.3, 0.12), BRASS, { rise = 0.02 })
		streakOf(fx, 2)
		fx:puff("smoke", { amount = 4, dir = -fx.dir, spread = 30, scale = 0.7, color = BLUE })
		fx:sound("dash", { volume = 0.5, pitch = 1.1 })
	end,
	plateEnd = function(fx)
		clash(fx, 2.4)
		fx:shake(0.25, fx.at)
		fx:voice("hit", { volume = 0.8, pitch = 0.9 })
	end,
}

-- 14 Karakuri Smith -------------------------------------------------------------------------------------------------------------------------------------------------

Metal["Karakuri Smith"] = {
	cast = function(fx)
		draw(fx, 1.5, 1.2)
		fx:every(0.09, 4, function(i)
			fx:sound("tick", { volume = 0.35, pitch = 0.9 + i * 0.06 })
		end)
	end,
	-- Robe, painted face, a key that turns in its back, a hammer. It toddles from foot to foot.
	doll = function(fx)
		local base = fx.part
		local on = pivot(fx, base.Position)
		local function wood(cf: CFrame, size: Vector3, color: Color3, material: Enum.Material?)
			fx:solid({ on = on, cf = cf, size = size, color = color, material = material or M.Wood, rise = 0.25 })
		end
		wood(CFrame.new(0, -0.65, 0), Vector3.new(1.7, 1.2, 1.4), Color3.fromHex("8c3b36"), M.Fabric)
		wood(CFrame.new(0, 0.2, 0), Vector3.new(1.3, 0.9, 1.05), Color3.fromHex("a4483f"), M.Fabric)
		wood(CFrame.new(0, 0.15, -0.5), Vector3.new(0.5, 1, 0.12), BRASS, M.Metal)
		wood(CFrame.new(0, 1.1, 0), Vector3.new(1.05, 1, 0.95), Color3.fromHex("f0e2c8"), M.SmoothPlastic)
		wood(CFrame.new(0, 1.65, 0.05), Vector3.new(1.15, 0.35, 1.1), Color3.fromHex("2b211d"), M.SmoothPlastic)
		for side = -1, 1, 2 do
			wood(
				CFrame.new(side * 0.23, 1.12, -0.49),
				Vector3.new(0.13, 0.2, 0.05),
				Color3.fromHex("231a17"),
				M.SmoothPlastic
			)
			wood(
				CFrame.new(side * 0.36, 0.92, -0.49),
				Vector3.new(0.18, 0.1, 0.05),
				Color3.fromHex("e0806c"),
				M.SmoothPlastic
			)
			wood(CFrame.new(side * 0.85, 0.15, -0.2) * CFrame.Angles(0.7, 0, 0), Vector3.new(0.32, 0.9, 0.35), WOOD)
		end
		wood(CFrame.new(0.85, 0.35, -0.95) * CFrame.Angles(0.5, 0, 0), Vector3.new(0.14, 1.3, 0.14), WOOD)
		wood(CFrame.new(0.85, 0.95, -0.7) * CFrame.Angles(0.5, 0, 0), Vector3.new(0.45, 0.45, 0.85), DARK, M.Metal)
		local key: any = {
			on = on,
			size = Vector3.new(1, 0.5, 0.12),
			color = BRASS,
			material = M.Metal,
			rise = 0.3,
			cf = CFrame.new(),
		}
		fx:solid(key)
		local last, step = base.Position, 0
		fx:each(nil, function(_, _, age)
			local moved = ((base.Position - last) * FLAT).Magnitude
			last = base.Position
			step += moved
			local rock = math.sin(step * 2.6)
			on.CFrame = base.CFrame * CFrame.new(0, 0.12 * math.abs(rock), 0) * CFrame.Angles(0, 0, rock * 0.16)
			key.cf = CFrame.new(0, 0.25, 0.85) * CFrame.Angles(0, 0, age * 5)
			return nil
		end)
		fx:every(0.5, nil, function(i)
			if fx.alive then
				fx:sound("tick", { volume = 0.2, pitch = if i % 2 == 0 then 1 else 0.85 })
			end
		end)
		fx:puff("smoke", { amount = 6, scale = 0.7, color = PALE })
		fx:sound("summon", { volume = 0.4, pitch = 1.2 })
		fx:onEnd(function()
			fx:shatter({ amount = 9, size = 0.33, speed = 11, color = WOOD, material = M.Wood })
			fx:puff("smoke", { amount = 5, scale = 0.7, color = PALE })
			fx:sound("vanish", { volume = 0.35 })
		end)
	end,
	hammer = function(fx)
		fx:every(0.13, 3, function(i)
			local at = Paint.ground(fx.at) + UP * 0.8
			sparks(fx, at, 7, UP)
			glint(fx, at, 1.8, 0.12)
			fx:ring({ at = at, from = 0.2, to = 1.8, time = 0.16, color = WARM, thick = 0.1 })
			fx:sound("tick", { at = at, volume = 0.5, pitch = 0.6 + i * 0.05 })
		end)
	end,
}

-- 15 Hollow Suit ------------------------------------------------------------------------------------------------------------------------------------------------------------

Metal["Hollow Suit"] = {
	cast = function(fx)
		draw(fx, 2.2, 0.95)
		fx:puff("smoke", { amount = 6, scale = 0.8, color = BLUE })
	end,
	-- Nobody inside: plates with gaps between them, a dark visor, a warm slit.
	suit = function(fx)
		local on = fx.part
		local function part(cf: CFrame, size: Vector3, color: Color3): any
			local options: any = { on = on, cf = cf, size = size, color = color, material = M.Metal, rise = 0.12 }
			fx:solid(options)
			return options
		end
		part(CFrame.new(0, 1, 0), Vector3.new(1.9, 1.2, 1.1), STEEL)
		part(CFrame.new(0, 1, -0.6), Vector3.new(0.3, 1.1, 0.12), BRASS)
		part(CFrame.new(0, 0.05, 0), Vector3.new(1.5, 0.5, 0.9), BLUE)
		part(CFrame.new(0, 2.25, 0), Vector3.new(1, 1, 1), STEEL)
		part(CFrame.new(0, 2.2, -0.52), Vector3.new(0.8, 0.5, 0.08), DARK)
		part(CFrame.new(0, 2.85, 0.1), Vector3.new(0.18, 0.5, 1.1), BLUE)
		fx:solid({
			on = on,
			cf = CFrame.new(0, 2.25, -0.57),
			size = Vector3.new(0.6, 0.09, 0.05),
			color = WARM,
			material = M.Neon,
		})
		local arms, legs = {}, {}
		for side = -1, 1, 2 do
			part(CFrame.new(side * 1.3, 1.55, 0) * CFrame.Angles(0, 0, side * -0.3), Vector3.new(0.95, 0.5, 1.2), STEEL)
			arms[side] = part(CFrame.new(), Vector3.new(0.65, 1.3, 0.7), BLUE)
			legs[side] = part(CFrame.new(), Vector3.new(0.75, 1.75, 0.8), BLUE)
		end
		local last, walk, moved = on.Position, 0, 0
		fx:each(nil, function(_, dt)
			local speed = ((on.Position - last) * FLAT).Magnitude / math.max(dt, 0.001)
			last = on.Position
			moved += (math.clamp(speed / 9, 0, 1) - moved) * math.min(1, dt * 6)
			walk += dt * 8
			for side = -1, 1, 2 do
				local swing = math.sin(walk) * 0.65 * moved * side
				arms[side].cf = CFrame.new(side * 1.35, 1.3, 0) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -0.8, 0)
				legs[side].cf = CFrame.new(side * 0.5, -0.4, 0) * CFrame.Angles(-swing, 0, 0) * CFrame.new(0, -0.95, 0)
			end
			return nil
		end)
		fx:every(0.4, nil, function()
			if fx.alive and moved > 0.4 then
				fx:sound("stomp", { volume = 0.22, pitch = 1.3 })
			end
		end)
		glint(fx, on.Position + UP * 2, 3)
		fx:sound("appear", { volume = 0.4, pitch = 0.9 })
		fx:onEnd(function(how)
			if how ~= "go" then
				fx:shatter({
					amount = 14,
					size = 0.59,
					area = 1.4,
					speed = 10,
					color = STEEL,
					material = M.Metal,
					time = 1.1,
				})
				fx:sound("guard_break", { volume = 0.45 })
			end
		end)
	end,
	light = function(fx)
		fx:stream("streak", { rate = 12, color = PALE, scale = 0.5, offset = CFrame.new(0, -1, 0) })
	end,
	recall = function(fx)
		local from: Vector3 = fx.data.from
		for i = 1, 7 do
			local part = pivot(fx, from, fx.time + 0.05)
			plate(
				fx,
				part,
				CFrame.new(),
				Vector3.new(1.3, 0.8, 0.2),
				TONES[i % 4 + 1],
				{ time = fx.time + 0.05, rise = 0.02 }
			)
			local start = from + round(i, 7, 1.2) + UP * (i % 3 - 0.5)
			local function path(k: number): Vector3
				return start:Lerp(Paint.where(fx.target) or fx.to, k * k) + round(i, 7, 2.5) * math.sin(k * math.pi)
			end
			fx:each(fx.time + 0.05, function(k)
				part.CFrame = CFrame.new(path(k)) * CFrame.Angles(k * 6 + i, i, 0)
				return nil
			end)
			if i <= 4 then
				fx:ribbon(path, { time = fx.time, width = 0.5, life = 0.16, color = STEEL })
			end
		end
		fx:sound("dash", { at = from, volume = 0.45 })
	end,
}

-- 16 Walking Bronze --------------------------------------------------------------------------------------------------------------------------------------------------------------

Metal["Walking Bronze"] = {
	cast = function(fx)
		draw(fx, 3, 0.7)
		fx:gather({ radius = 9, time = 0.4, color = BRONZE, puff = "streak" })
	end,
	-- Every limb gets its casting, wider than the body; one seam glows down the right leg to the heel.
	shell = function(fx)
		local body = fx.target
		if not body then
			return
		end
		local fat = 0.35 + 0.35 * (fx.data.amount or 0)
		local time = fx.time
		local function cast(
			name: string,
			cf: CFrame,
			size: Vector3,
			color: Color3,
			late: number,
			material: Enum.Material?
		)
			fx:after(late, function()
				local on = limb(body, name)
				if on then
					fx:solid({
						on = on,
						cf = cf,
						size = size,
						color = color,
						material = material or M.Metal,
						time = time - late,
						rise = 0.12,
					})
					sparks(fx, on.Position, 4)
				end
			end)
		end
		cast("Torso", CFrame.new(0, 0.25, 0), Vector3.new(2.3 + fat, 1.7, 1.5 + fat), BRONZE, 0.1)
		cast("Torso", CFrame.new(0, -0.75, 0), Vector3.new(2.1 + fat, 0.5, 1.35 + fat), GILT, 0.14)
		cast("Torso", CFrame.new(0, 0.45, -0.8 - fat / 2), Vector3.new(1.5, 0.9, 0.2), GILT, 0.18)
		cast("Head", CFrame.new(0, 0.1, 0.12), Vector3.new(1.5, 1.45, 1.4), BRONZE, 0.26)
		cast("Head", CFrame.new(0, 0.95, 0.12), Vector3.new(0.3, 0.5, 1.7), GILT, 0.3)
		for side = -1, 1, 2 do
			local arm = if side < 0 then "Left Arm" else "Right Arm"
			local leg = if side < 0 then "Left Leg" else "Right Leg"
			cast(arm, CFrame.new(side * 0.15, 0.6, 0), Vector3.new(1.5 + fat, 0.9, 1.5 + fat), GILT, 0.16)
			cast(arm, CFrame.new(side * 0.05, -0.5, 0), Vector3.new(1.25 + fat, 1.2, 1.25 + fat), BRONZE, 0.2)
			cast(leg, CFrame.new(0, -0.15, 0), Vector3.new(1.15, 1.5, 1.2 + fat), BRONZE, 0.06)
			cast(leg, CFrame.new(0, -0.8, -0.1), Vector3.new(1.25, 0.45, 1.5 + fat), GILT, 0.1)
		end
		cast(
			"Right Leg",
			CFrame.new(0, -0.1, 0.65 + fat / 2),
			Vector3.new(0.16, 1.7, 0.1),
			Color3.fromHex("ff8a3c"),
			0.3,
			M.Neon
		)
		fx:after(0.34, function()
			glint(fx, fx.at + UP, 6, 0.25)
			fx:ring({ from = 4, to = 1.2, time = 0.2, color = BRASS, thick = 0.3 })
			fx:sound("guard_up", { volume = 0.7, pitch = 0.7 })
		end)
	end,
	stomp = function(fx)
		landing(fx, 1)
		fx:ring({
			at = Paint.ground(fx.at) + UP,
			from = 1,
			to = fx.radius * 1.9,
			time = 0.4,
			color = BRASS,
			thick = 0.5,
			alpha = { 0.3, 0.6, 1 },
		})
		fx:sound("stomp", { volume = 0.9, pitch = 0.7 })
		fx:voice("big", { volume = 0.6 })
	end,
	bronze = function(fx)
		fx:stream("ember", { rate = 6, color = WARM, scale = 0.6, area = 1.5 })
		fx:onEnd(function()
			fx:shatter({
				amount = 16,
				size = 0.59,
				area = 1.4,
				speed = 13,
				color = BRONZE,
				material = M.Metal,
				time = 1.1,
			})
			fx:sound("guard_break", { volume = 0.5, pitch = 0.8 })
		end)
	end,
	leak = function(fx)
		local leg = limb(fx.target, "Right Leg")
		local at = if leg then leg.Position else fx.at
		fx:puff("ember", { at = at, amount = 12, dir = -fx.dir + UP, spread = 40, color = Color3.fromHex("ff8a3c") })
		glint(fx, at, 3)
		fx:voice("hit", { at = at, volume = 0.5, pitch = 1.2 })
	end,
	tread = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:ring({ at = floor + UP * 0.3, from = r * 0.2, to = r, time = 0.28, color = BRASS, thick = 0.25 })
		fx:puff("dust", { at = floor + UP * 0.3, amount = 6, area = 1.5, color = BLUE })
		fx:mark("crack", { at = floor, size = r, time = 1, color = DARK })
		fx:shake(0.12, floor)
		fx:sound("stomp", { volume = 0.5, pitch = 0.8 })
	end,
}

-- 17 Field of Swords -----------------------------------------------------------------------------------------------------------------------------------------------------------------

local STANDING = 16

local function bed(i: number, radius: number): Vector3
	return round(i * 0.618 % 1, 1, radius * 0.95 * math.sqrt((i - 0.3) / STANDING))
end

-- The blades of each caster's field, so that one can be pulled out.
local fields: { [Model]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any

Metal["Field of Swords"] = {
	cast = function(fx)
		draw(fx, 2.6, 0.85)
	end,
	-- Points of light come on high up, over a closing ring on the ground.
	sky = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:flat("ringDouble", {
			at = floor + UP * 0.2,
			size = r * 2,
			from = 1.3,
			time = fx.time + 0.1,
			color = PALE,
			glow = 1.6,
			spin = 30,
		})
		fx:sigil({ at = floor, size = r * 1.3, time = fx.time + 0.1, alpha = 0.35 })
		for i = 1, STANDING do
			local out = bed(i, r)
			fx:after(i * 0.02, function()
				glint(fx, floor + out + UP * (24 + i % 4), 2.4, 0.4)
			end)
			fx:after(fx.time - 0.2 + i % 5 * 0.03, function()
				local part = pivot(fx, floor + out + UP * 26, 0.3)
				blade(fx, part, CFrame.Angles(-math.pi / 2, 0, 0), 6, TONES[i % 4 + 1], 0.24)
				fx:each(0.22, function(k)
					part.CFrame = CFrame.new(floor + out + UP * (2 + 24 * (1 - k)))
					return nil
				end)
				if i % 2 == 0 then
					fx:ribbon(function(k)
						return floor + out + UP * (2 + 24 * (1 - k))
					end, { time = 0.2, width = 0.8, life = 0.16, color = PALE })
				end
			end)
		end
		fx:sound("breath", { at = floor, volume = 0.5, pitch = 0.7 })
	end,
	rain = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:ring({ at = floor + UP * 0.4, from = 2, to = r * 1.3, time = 0.3, color = PALE, thick = 0.3 })
		for i = 1, STANDING, 2 do
			sparks(fx, floor + bed(i, r) + UP * 0.5, 4, UP)
		end
		fx:puff("dust", { at = floor + UP * 0.4, amount = 10, area = r * 0.8, color = BLUE })
		fx:shake(0.4, floor)
		fx:every(0.05, 3, function(i)
			fx:sound("snap", { at = floor, volume = 0.35, pitch = 0.7 + i * 0.1 })
		end)
		fx:voice("big", { volume = 0.55 })
	end,
	-- Worn blades stand in the ground, each at its own lean.
	field = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		local standing: { BasePart } = {}
		for i = 1, STANDING do
			local foot = Paint.ground(floor + bed(i, r))
			local part = pivot(fx, foot)
			local lean = CFrame.new(foot + UP * 2.1)
				* CFrame.Angles(math.sin(i * 7) * 0.28, i * 2.4, math.cos(i * 5) * 0.28)
			blade(fx, part, CFrame.Angles(-math.pi / 2, 0, 0), 6, TONES[i % 4 + 1])
			standing[i] = part
			fx:each(nil, function(_, _, age)
				if part:GetAttribute("Gone") then
					part.CFrame = CFrame.new(foot - UP * 50)
					return nil
				end
				part.CFrame = lean * CFrame.Angles(math.sin(age * 50) * 0.05 * math.max(0, 1 - age * 2), 0, 0)
				return nil
			end)
		end
		fields[fx.caster] = standing
		fx:flat("ringThin", { at = floor + UP * 0.12, size = r * 2, color = BLUE, glow = 1, alpha = 0.6 })
		fx:every(0.6, nil, function(i)
			if fx.alive then
				glint(fx, floor + bed(i % STANDING + 1, r) + UP * 2.6, 1.8, 0.4)
			end
		end)
	end,
	-- A swing takes one of them: it flies to the blow.
	grab = function(fx)
		local standing: { BasePart } = fields[fx.caster] or {}
		local taken: BasePart? = nil
		for _, part in standing do
			if part.Parent and not part:GetAttribute("Gone") then
				taken = part
				break
			end
		end
		if taken then
			local from = taken.Position
			taken:SetAttribute("Gone", true)
			fx:ribbon(function(k)
				return from:Lerp(fx.at, k) + UP * math.sin(k * math.pi) * 2
			end, { time = 0.12, width = 0.9, color = PALE })
		end
		fx:slash({ radius = 3.4, arc = 170, tilt = 35, width = 1.6, color = MAGNET, core = false })
	end,
	nick = function(fx)
		glint(fx, fx.at - UP * 1.5, 1.8, 0.14)
		sparks(fx, fx.at - UP * 1.5, 4)
	end,
	["break"] = function(fx)
		clash(fx, 2)
		fx:shatter({ amount = 6, size = 0.33, speed = 18, color = PALE, material = M.Metal })
		fx:freeze(0.04)
		fx:voice("hit", { volume = 0.7 })
	end,
}

-- 18 Forged Wings --------------------------------------------------------------------------------------------------------------------------------------------------------------------------

local FEATHERS = 6

Metal["Forged Wings"] = {
	charge = function(fx)
		draw(fx, 2.4, 1.1)
	end,
	release = function() end,
	-- Long thin plates fan out from the shoulder blades and beat; they fold to the sides, out of the view.
	wings = function(fx)
		local torso = limb(fx.caster, "Torso")
		if not torso then
			return
		end
		local feathers: { { side: number, i: number, options: any } } = {}
		for side = -1, 1, 2 do
			for i = 1, FEATHERS do
				local options: any = {
					on = torso,
					cf = CFrame.new(),
					size = Vector3.new(3.3 + i * 0.5, 0.1, 0.62),
					color = if i % 2 == 0 then STEEL else BLUE,
					material = M.Metal,
					rise = 0.1 + i * 0.03,
				}
				fx:solid(options)
				table.insert(feathers, { side = side, i = i, options = options })
			end
			plate(
				fx,
				torso,
				CFrame.new(side * 1.2, 0.75, 0.75) * CFrame.Angles(0, side * 0.25, side * 0.2),
				Vector3.new(2, 0.34, 0.4),
				BRASS
			)
		end
		fx:each(nil, function(_, _, age)
			local open = 1 - (1 - math.min(1, age / 0.3)) ^ 3
			local beat = math.sin(age * 7) * 0.22
			for _, f in feathers do
				local fan = (f.i - 1) / (FEATHERS - 1)
				local long = f.options.size.X
				f.options.cf = CFrame.new(f.side * 0.6, 0.6, 0.75)
					* CFrame.Angles(0, 0, f.side * (beat + 0.35 - fan * 0.75 * open))
					* CFrame.Angles(0, -f.side * (0.1 + fan * 0.5), 0)
					* CFrame.new(f.side * (0.4 + long / 2) * (0.35 + 0.65 * open), -fan * 0.1, fan * 0.35)
					* CFrame.Angles(f.side * 0.1, 0, 0)
			end
			return nil
		end)
		for side = -1, 1, 2 do
			fx:ribbon(function()
				return if torso.Parent then torso.CFrame * Vector3.new(side * 5.6, 0.6, 1.6) else fx.at
			end, { time = 5.4, width = 0.35, life = 0.35, color = PALE })
		end
		fx:every(0.9, nil, function()
			if fx.alive then
				fx:sound("wing", { volume = 0.35, pitch = 1.1 })
			end
		end)
		fx:onEnd(function()
			fx:shatter({ amount = 10, size = 0.33, area = 2, speed = 8, color = STEEL, material = M.Metal })
			fx:sound("vanish", { volume = 0.3 })
		end)
	end,
	gust = function(fx)
		local floor = Paint.ground(fx.at)
		for i = 1, 4 do
			fx:spiral({
				at = floor + UP * 0.4,
				from = 1.5,
				to = fx.radius * 1.3,
				up = 0.8,
				turns = 0.6,
				phase = i / 4,
				time = 0.28,
				width = 0.7,
				color = STEEL,
			})
		end
		fx:puff("dust", { at = floor + UP * 0.4, amount = 10, area = 2, color = BLUE })
		fx:sound("wing", { volume = 0.7, pitch = 0.9 })
	end,
	spring = function(fx)
		fx:rush({ color = STEEL, ghosts = 0, width = 0.6, time = fx.time })
	end,
	feather = function(fx)
		plate(fx, fx.part, CFrame.Angles(0, 0, 0.3), Vector3.new(0.55, 0.1, 2.6), PALE, { rise = 0.03 })
		plate(
			fx,
			fx.part,
			CFrame.new(0, 0, 0.2) * CFrame.Angles(0, 0, 0.3),
			Vector3.new(0.12, 0.16, 2.8),
			BLUE,
			{ rise = 0.03 }
		)
		streakOf(fx, 0.6, PALE)
		fx:sound("dash", { volume = 0.18, pitch = 1.6 })
	end,
	featherEnd = function(fx)
		clash(fx, 0.9, UP)
		fx:sound("snap", { volume = 0.3, pitch = 1.1 })
	end,
}

-- 19 Twin Swords ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

-- Where each caster's two swords float now: the server moves the zones, "send" tells the client.
type Pair = { [number]: Vector3 }
local pairsOf: { [Model]: Pair } = setmetatable({}, { __mode = "k" }) :: any

local function twin(fx: Fx, i: number, color: Color3)
	local both = pairsOf[fx.caster] or {}
	pairsOf[fx.caster] = both
	both[i] = both[i] or fx.at
	local part = pivot(fx, both[i])
	blade(fx, part, CFrame.new(), 8.5, color)
	fx:flat(
		"ringSoft",
		{ on = part, face = true, size = 3.4, color = if i == 1 then WARM else MAGNET, glow = 1.6, alpha = 0.3 }
	)
	fx:ribbon(function()
		return if part.Parent then part.Position else both[i]
	end, { time = 8, width = 1, life = 0.35, color = if i == 1 then WARM else MAGNET, tail = DARK, core = false })
	fx:flat("ringThin", {
		on = part,
		offset = UP * -2.8,
		size = 8,
		color = if i == 1 then WARM else MAGNET,
		glow = 1.6,
		alpha = 0.2,
		spin = 40,
	})
	fx:each(nil, function(_, dt, age)
		-- Glides to its place, and always turns its point to the other one.
		local at = part.Position:Lerp(both[i], 1 - math.exp(-dt * 13))
		local other = both[3 - i] or both[i] + fx.dir
		local way = flatDir(other - at)
		part.CFrame = CFrame.lookAlong(at + UP * math.sin(age * 3 + i * 1.5) * 0.012, way)
			* CFrame.Angles(0, 0, age * 2.2)
		fx.part.CFrame = CFrame.new(at)
		return nil
	end)
end

Metal["Twin Swords"] = {
	cast = function(fx)
		pairsOf[fx.caster] = {}
		draw(fx, 2.2, 1)
	end,
	send = function(fx)
		local both = pairsOf[fx.caster] or {}
		pairsOf[fx.caster] = both
		both[fx.data.i] = fx.to
		local from: Vector3 = fx.data.from
		local color = if fx.data.i == 1 then WARM else MAGNET
		fx:ribbon(function(k)
			return from:Lerp(fx.to, k) + UP * math.sin(k * math.pi) * 1.5
		end, { time = fx.time * 0.8, width = 1.8, life = 0.32, color = color, tail = DARK, ease = true, core = false })
		fx:sound("dash", { at = from, volume = 0.35, pitch = if fx.data.i == 1 then 1.35 else 1.1 })
	end,
	pale = function(fx)
		twin(fx, 1, PALE)
	end,
	dark = function(fx)
		twin(fx, 2, DARK)
	end,
	-- A thin line between the two: get off it.
	line = function(fx)
		local from: Vector3 = fx.data.from
		fx:beam(from, fx.to, { width = 0.35, time = fx.time, color = WARM, grow = 0.2 })
		fx:beam(
			Paint.ground(from) + UP * 0.2,
			Paint.ground(fx.to) + UP * 0.2,
			{ width = 2.6, time = fx.time, color = BLUE, alpha = 0.5, strip = "smoke" }
		)
		arcs(fx, from, 2, fx.to - from, 4, 0.4)
		arcs(fx, fx.to, 2, from - fx.to, 4, 0.4)
		fx:sound("ready", { at = from, volume = 0.5 })
	end,
	-- The swords pass each other: two long cuts that cross in the middle.
	reunion = function(fx)
		local from: Vector3, to = fx.data.from, fx.to
		local way = to - from
		local side = flatDir(way):Cross(UP)
		for i = -1, 1, 2 do
			fx:ribbon(function(k)
				local t = if i > 0 then k else 1 - k
				return from + way * t + (side + UP * 0.6) * i * math.sin(k * math.pi * 2) * 1.6
			end, {
				time = 0.13,
				width = 2.2,
				life = 0.32,
				color = if i > 0 then WARM else MAGNET,
				tail = DARK,
				core = false,
			})
		end
		local middle = from + way / 2
		glint(fx, middle, 9, 0.2)
		fx:ring({ at = middle, dir = way, from = 0.5, to = 6, time = 0.26, color = WARM, thick = 0.2 })
		sparks(fx, middle, 18)
		fx:freeze(0.05)
		fx:impact()
		fx:shake(0.4, middle)
		fx:voice("big", { at = middle, volume = 0.65 })
	end,
}

-- 20 Endless Mill ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

local LID = { "d8615a", "e2a545", "e8d873", "68b58a", "5f9fd0", "8d74c4" }

Metal["Endless Mill"] = {
	cast = function(fx)
		draw(fx, 2.8, 0.75)
		fx:mark("ripple", { size = 8, time = 0.8, color = STEEL })
	end,
	-- Two round stones of steel and a lid of six colours that turns against them. A crank, a spout.
	mill = function(fx)
		local base = Paint.ground(fx.at)
		local function drum(y: number, wide: number, tall: number, color: Color3)
			fx:solid({
				cf = CFrame.new(base + UP * y),
				size = Vector3.new(wide, tall, wide),
				column = true,
				color = color,
				material = M.Metal,
				rise = 0.35,
			})
		end
		drum(0.5, 6.4, 1, DARK)
		drum(1.7, 5.2, 1.6, STEEL)
		drum(2.7, 5.6, 0.35, BRASS)
		drum(4, 0.7, 0.5, DARK)
		local turning = pivot(fx, base + UP * 3.3)
		if turning then
			for i = 1, 6 do
				fx:solid({
					on = turning,
					cf = CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0, -1.45) * CFrame.Angles(-0.2, 0, 0),
					size = Vector3.new(2.5, 0.6, 2.6),
					color = Color3.fromHex(LID[i]),
					material = M.Metal,
					rise = 0.4,
				})
			end
			plate(fx, turning, CFrame.new(3.6, 0, 0), Vector3.new(2.6, 0.28, 0.28), BRASS)
			plate(fx, turning, CFrame.new(4.7, 0.6, 0), Vector3.new(0.3, 1.2, 0.3), WOOD)
			fx:each(nil, function(_, _, age)
				-- It works in strokes: a push, a rest.
				local beat = age / 0.8
				local stroke = math.floor(beat) + math.min(1, (beat % 1) * 1.6) ^ 2
				turning.CFrame = CFrame.new(base + UP * 3.3) * CFrame.Angles(0, stroke * math.pi / 2, 0)
				return nil
			end)
		end
		fx:flat("cog", { at = base + UP * 0.15, size = 11, spin = 40, color = BLUE, glow = 1, alpha = 0.35 })
		fx:stream("ember", { rate = 14, color = WARM, area = 2.5, offset = CFrame.new(0, 0.6, 0), scale = 0.7 })
		fx:onEnd(function()
			fx:shatter({
				at = base + UP * 2,
				amount = 18,
				size = 0.72,
				area = 2,
				speed = 14,
				color = STEEL,
				material = M.Metal,
				time = 1.1,
			})
			fx:sound("guard_break", { volume = 0.5 })
		end)
	end,
	spill = function(fx)
		local top = Paint.ground(fx.at) + UP * 3
		for i = 1, 3 do
			local out = round(i, 3, fx.radius, os.clock() * 2)
			fx:ribbon(function(k)
				return top + out * k + UP * (math.sin(k * math.pi) * 2 - 2.6 * k)
			end, { time = 0.28, width = 0.5, color = STEEL })
		end
		fx:shatter({ at = top, amount = 4, size = 0.26, speed = 15, color = STEEL, material = M.Metal })
		sparks(fx, top, 6, UP)
		fx:sound("stomp", { volume = 0.3, pitch = 1.2 })
	end,
	set = function(fx)
		landing(fx, 0.8)
		fx:crater({ radius = 4.5, amount = 7, time = 1.6 })
		fx:sound("stomp", { volume = 0.8, pitch = 0.8 })
		fx:voice("big", { volume = 0.45, pitch = 0.9 })
	end,
}

-- Pieces lie about, fly in and are buckled on in every one of them.
for _, looks in Metal do
	looks.scrap = scrap
	looks.fetch = fetch
	looks.plated = looks.plated or plated
	looks.fizzle = fizzle
end

return Metal
