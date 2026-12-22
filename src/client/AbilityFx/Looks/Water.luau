--!strict
-- How each Water ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
-- Water here is drawn with long curling strokes: it rises, turns over and falls. Nothing bursts, nothing is sharp.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Water: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local TAU = math.pi * 2
local M = Enum.Material
local FOAM = Color3.fromHex("eefcff")
local SKY = Color3.fromHex("9fdcff")
local HAZE = Color3.fromHex("a9bdd8")
local MURK = Color3.fromHex("6b5a7a")
local ABYSS = Color3.fromHex("0b2a66")
local GOURD = Color3.fromHex("d99a3e")
local CORD = Color3.fromHex("8c3b2e")

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function round(a: number, radius: number): Vector3
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- A piece of clear water that the look moves itself. It goes when the look ends.
local function piece(fx: Fx, size: Vector3, color: Color3, alpha: number, shape: Enum.PartType?): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	part.Material = M.Glass
	part.Shape = shape or Enum.PartType.Block
	part.Size, part.Color, part.Transparency = size, color, alpha
	part.CFrame = fx.part.CFrame
	part.Parent = fx.part
	return part
end

-- A stroke that goes on as long as the look does: `path(age)`.
local function flowing(fx: Fx, time: number, path: (age: number) -> Vector3, o: Paint.RibbonOptions)
	local born = os.clock()
	local last = path(0)
	local options = table.clone(o)
	options.time = time
	options.strip = o.strip or "water"
	fx:ribbon(function()
		if fx.alive or not fx.lasting then
			last = path(os.clock() - born)
		end
		return last
	end, options)
end

local function orbit(fx: Fx, radius: number, height: number, speed: number, phase: number, o: Paint.RibbonOptions)
	local part = fx.part
	flowing(fx, math.max(fx.time, 0.5), function(age)
		return part.Position + round(phase + age * speed, radius) + UP * (height + math.sin(age * 2.3 + phase) * 0.25)
	end, o)
end

-- Keeps a look on the body the server moves. The message can come before the body does, so it is looked up by its number.
local function follow(fx: Fx, fn: ((root: BasePart, dt: number, age: number) -> ())?, done: (() -> ())?)
	local root: BasePart? = fx.data.part
	fx:each(nil, function(_, dt, age)
		if not root then
			local all = workspace:FindFirstChild("AbilityThings")
			for _, model in if all then all:GetChildren() else {} do
				if model:IsA("Model") and model:GetAttribute("Thing") == fx.id then
					root = model.PrimaryPart
				end
			end
		end
		local found = root
		if found and found.Parent then
			fx.part.CFrame = found.CFrame
			if fn then
				fn(found, dt, age)
			end
		end
		return nil
	end, done)
end

local function ripples(fx: Fx, at: Vector3, radius: number, amount: number)
	local floor = Paint.ground(at) + UP * 0.15
	fx:every(0.16, amount, function(i)
		fx:ring({
			at = floor,
			from = radius * 0.2,
			to = radius * (0.6 + 0.4 * i / amount),
			time = 0.75,
			thick = 0.12,
			color = fx.c.accent,
		})
		return nil
	end)
	fx:mark("ripple", { at = floor, size = radius * 2, time = 1.1, color = fx.c.main, glow = 1.2, alpha = 0.3 })
end

-- Strokes that rise in a round, bend outward and come down again.
local function crown(fx: Fx, at: Vector3, radius: number, tall: number, amount: number, width: number, time: number?)
	local turn = math.random() * TAU
	for i = 1, amount do
		local out = round(turn + i / amount * TAU, 1)
		local side = out:Cross(UP)
		local high = tall * (0.75 + math.random() * 0.4)
		fx:ribbon(function(k)
			return at
				+ out * radius * (0.3 + 0.7 * k)
				+ side * radius * 0.35 * math.sin(k * math.pi)
				+ UP * high * math.sin(math.pi * k ^ 0.75)
		end, { time = time or 0.42, width = width, life = 0.3, strip = "water", ease = false })
	end
end

local function drops(fx: Fx, at: Vector3, amount: number, power: number)
	fx:puff("drop", { at = at, amount = amount, dir = UP, spread = 55, speed = { 5 * power, 13 * power } })
end

-- One full, soft splash: ripples on the ground, a crown over it, drops that fall back.
local function splash(fx: Fx, at: Vector3, size: number)
	ripples(fx, at, size * 1.3, 2)
	crown(fx, at, size, size * 0.8, math.clamp(math.floor(size), 3, 7), 0.5 + size * 0.12)
	drops(fx, at + UP * 0.5, 8 + math.floor(size * 2), 0.7 + size * 0.09)
	fx:puff("mist", { at = at + UP * 0.6, amount = 4, scale = 0.5 + size * 0.1, area = size * 0.5, color = FOAM })
end

-- A stroke that winds round a body.
local function wind(fx: Fx, body: Model?, radius: number, up: number, turns: number, phase: number, width: number)
	fx:spiral({
		on = body,
		at = fx.at,
		from = radius,
		to = radius * 0.7,
		up = up,
		turns = turns,
		phase = phase,
		time = 0.45,
		width = width,
		life = 0.3,
		strip = "water",
	})
end

local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }

-- A body of clear water that moves as `of` moves. `root`: where it stands; left and right swap when it is a reflection.
local function likeness(fx: Fx, of: Model, color: Color3, alpha: number, grow: number, root: (() -> CFrame)?)
	local source = of:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not source then
		return
	end
	local copies: { { limb: BasePart, copy: BasePart } } = {}
	for _, name in LIMBS do
		local limb = of:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local head = name == "Head"
			local size = if head then Vector3.one * 1.35 * grow else limb.Size * grow
			local copy = piece(fx, size, color, alpha, if head then Enum.PartType.Ball else nil)
			table.insert(copies, { limb = limb, copy = copy })
		end
	end
	fx:each(nil, function()
		for _, pair in copies do
			if pair.limb.Parent and pair.copy.Parent then
				if root then
					local x, y, z, a, b, c, d, e, f, g, h, i =
						source.CFrame:ToObjectSpace(pair.limb.CFrame):GetComponents()
					pair.copy.CFrame = root() * CFrame.new(-x, y, z, a, -b, -c, -d, e, f, -g, h, i)
				else
					pair.copy.CFrame = pair.limb.CFrame
				end
			end
		end
		return nil
	end, function()
		for _, pair in copies do
			pair.copy:Destroy()
		end
	end)
end

-- Looks every Water ability shares; an ability may write its own.
local SHARED: { [string]: (Fx) -> () } = {
	cast = function(fx)
		local arm = fx:hand()
		local ahead = fx.dir
		for i = 0, 1 do
			fx:spiral({
				at = arm - ahead * 1.6,
				axis = ahead,
				from = 1.3,
				to = 0.35,
				up = 2.4,
				turns = 1.2,
				phase = i / 2,
				time = 0.24,
				width = 0.45,
				life = 0.22,
				strip = "water",
			})
		end
		fx:puff("drop", { at = arm, amount = 5, scale = 0.7 })
		fx:voice("cast", { volume = 0.7 })
	end,
	hit = function(fx)
		-- The blow goes round the body and runs off it.
		wind(fx, fx.target, 1.9, 2.2, 0.9, math.random(), 0.9)
		wind(fx, fx.target, 2.2, -1.6, 0.8, math.random(), 0.6)
		drops(fx, fx.at, 9, 0.8)
		fx:ring({ from = 0.6, to = 3.2, time = 0.3, thick = 0.15, dir = fx.dir, color = fx.c.accent })
		fx:voice("hit", { volume = 0.7 })
	end,
	wet = function(fx)
		drops(fx, fx.at, 6, 0.6)
		wind(fx, fx.target, 1.8, 1.5, 0.7, math.random(), 0.4)
	end,
	slack = function(fx)
		drops(fx, fx:hand(), 5, 0.4)
		fx:sound("denied", { volume = 0.4 })
	end,
	-- Rings of Flow: the radius is how many.
	flow = function(fx)
		for i = 1, math.floor(fx.radius) do
			orbit(fx, 2.3 + 0.25 * i, -1.7 + 0.75 * i, 4.2 - 0.5 * i, i * 2.1, {
				width = 0.32,
				life = 0.55,
				core = i == 1,
				color = fx.c.accent,
			})
		end
	end,
	puddle = function(fx)
		local floor = Paint.ground(fx.at)
		local r = fx.radius
		fx:solid({
			cf = CFrame.new(floor + UP * 0.05),
			column = true,
			size = Vector3.new(r * 2, 0.12, r * 2),
			color = fx.c.main,
			material = M.Glass,
			alpha = 0.45,
			rise = 0.3,
		})
		fx:flat("ringSoft", { at = floor + UP * 0.14, size = r * 2.1, color = fx.c.accent, glow = 1, alpha = 0.45 })
		fx:flat("markRipple", { at = floor + UP * 0.16, size = r * 1.6, color = SKY, glow = 1, alpha = 0.5, spin = 8 })
		fx:every(1.7, 5, function()
			if not fx.alive then
				return false
			end
			fx:ring({ at = floor + UP * 0.16, from = 0.3, to = r * 0.9, time = 1.2, thick = 0.06, color = FOAM })
			return nil
		end)
	end,
}

-- 1 River Skipper -------------------------------------------------------------------------------------------------------------

Water["River Skipper"] = {
	disc = function(fx)
		local part = fx.part
		local plate = piece(fx, Vector3.new(0.3, 3.4, 3.4), fx.c.main, 0.2, Enum.PartType.Cylinder)
		local size, last, falling = 3.4, part.Position, true
		fx:flat("ringDouble", { on = part, size = 4.6, spin = 700, color = FOAM, glow = 2, double = true })
		fx:each(nil, function(_, dt, age)
			local at = part.Position
			local down = at.Y < last.Y - 0.001
			if falling and at.Y > last.Y + 0.001 then
				size += 1.3 -- one skip: a wider plate, one more ring in it
				fx:flat(
					"ringThin",
					{ on = part, size = size * 1.3, spin = -500, color = fx.c.accent, glow = 2, double = true }
				)
			end
			falling, last = if down then true elseif at.Y > last.Y then false else falling, at
			local wide = plate.Size.Y + (size - plate.Size.Y) * math.min(1, dt * 12)
			plate.Size = Vector3.new(0.28, wide, wide)
			plate.CFrame = CFrame.new(at) * CFrame.Angles(0.08, age * 16, math.pi / 2 + 0.08)
			return nil
		end, function()
			plate:Destroy()
		end)
		for i = 0, 1 do
			flowing(fx, fx.time, function(age)
				return part.Position + round(age * 16 + i * math.pi, size * 0.5)
			end, { width = 0.9, life = 0.34 })
		end
		fx:voice("cast", { volume = 0.5 })
	end,
	skip = function(fx)
		ripples(fx, fx.at, fx.radius * 1.6, 2)
		crown(fx, Paint.ground(fx.at), fx.radius, fx.radius * 1.1, 6, 0.9, 0.4)
		drops(fx, fx.at, 6, 0.7)
		fx:sound("splash_small", { volume = 0.5, pitch = 0.85 + fx.radius * 0.1 })
	end,
	discEnd = function(fx)
		splash(fx, Paint.ground(fx.at), 3.5)
		fx:sound("splash_small", { volume = 0.6 })
	end,
}

-- 2 Puddle Step ---------------------------------------------------------------------------------------------------------------

Water["Puddle Step"] = {
	dive = function(fx)
		local floor = Paint.ground(fx.at)
		-- One neat ring and hardly a drop, like a good diver.
		fx:ghost({ time = 0.28, drift = UP * -14, color = fx.c.main, material = M.Glass, alpha = 0.3 })
		fx:ring({ at = floor + UP * 0.2, from = 0.5, to = 5, time = 0.6, thick = 0.25, color = FOAM })
		fx:spiral({
			at = floor + UP * 4,
			from = 2.4,
			to = 0.3,
			up = -4,
			turns = 1.6,
			time = 0.3,
			width = 0.8,
			strip = "water",
		})
		drops(fx, floor, 7, 1)
		fx:sound("splash_small", { volume = 0.7, pitch = 0.9 })
	end,
	bubbles = function(fx)
		-- The other puddle bulges: somebody is coming up.
		local floor = Paint.ground(fx.at)
		fx:dome({ at = floor, from = 0.6, to = 2.6, time = 0.5, glass = true, color = fx.c.main })
		fx:flutter("bubble", {
			at = floor + UP * 0.3,
			amount = 9,
			size = 0.5,
			area = 1.4,
			speed = 1,
			up = 5,
			fall = 1,
			time = 0.7,
			color = FOAM,
		})
		fx:ring({ at = floor + UP * 0.2, from = 3, to = 0.6, time = 0.5, thick = 0.12, color = fx.c.accent })
	end,
	rise = function(fx)
		local floor = Paint.ground(fx.at)
		splash(fx, floor, math.max(fx.radius, 4))
		for i = 0, 1 do
			fx:spiral({
				at = floor,
				from = 0.8,
				to = 2.6,
				up = 6,
				turns = 1.3,
				phase = i / 2,
				time = 0.36,
				width = 1,
				strip = "water",
			})
		end
		fx:voice("hit")
	end,
}

-- 3 Undertow ------------------------------------------------------------------------------------------------------------------

Water["Undertow"] = {
	pull = function(fx)
		local from = Paint.ground(Paint.where(fx.target or fx.at) or fx.at) + UP * 0.8
		local to = Paint.ground(fx.caster:GetPivot().Position) + UP * 0.8
		local way = to - from
		local side = (if way.Magnitude > 0.1 then way.Unit else fx.dir):Cross(UP)
		-- Stripes of water run out from under the enemy, toward the hands that pull.
		for i = -1, 1 do
			fx:after(0.04 * (i + 1), function()
				fx:ribbon(function(k)
					return from + way * k + side * (i * 2.2 * (1 - k * 0.6) + math.sin(k * 9 + i) * 0.6)
				end, {
					time = 0.36,
					width = 1.7 - 0.4 * math.abs(i),
					life = 0.8,
					strip = "water",
				})
			end)
		end
		fx:beam(function()
			return fx:hand()
		end, function()
			return (Paint.where(fx.target or from) or from) - UP * 2.2
		end, { width = 0.5, time = 0.34, strip = "water", sag = 1.2, flow = -4 })
		wind(fx, fx.target, 2.2, 0.8, 1.1, math.random(), 0.8)
		ripples(fx, from, 3.4, 2)
		drops(fx, from, 8, 0.7)
		fx:sound("splash_small", { at = from, volume = 0.7, pitch = 0.8 })
	end,
}

-- 4 Whirling Moat -------------------------------------------------------------------------------------------------------------

Water["Whirling Moat"] = {
	moat = function(fx)
		local r = fx.radius
		for i = 0, 2 do
			orbit(
				fx,
				r + 0.25 * i,
				-0.5 + i * 0.55,
				6.6,
				i * TAU / 3,
				{ width = 1.5 - 0.35 * i, life = 0.62, core = i == 0 }
			)
		end
		fx:flat(
			"circleWater",
			{ on = fx.part, offset = UP * -2.7, size = r * 1.9, spin = 90, alpha = 0.55, color = fx.c.accent }
		)
		fx:stream("mist", { rate = 7, area = r, scale = 0.6, color = FOAM })
		fx:stream("drop", { rate = 14, area = r, scale = 0.7 })
		fx:hum(nil, 0.7)
		fx:onEnd(function()
			local at = Paint.where(fx.caster) or fx.at
			fx:spiral({ at = at, from = r, to = 2, up = -2.4, turns = 1, time = 0.4, width = 1.1, strip = "water" })
			ripples(fx, at, r, 3)
			drops(fx, at, 14, 0.8)
			fx:sound("splash_small", { at = at, volume = 0.7 })
		end)
	end,
	caught = function(fx)
		-- What was shot goes round as one bright bead until the ring falls.
		local body, from = fx.caster, fx.at
		local first = from - (Paint.where(body) or from)
		local turn = math.atan2(first.Z, first.X)
		local r = fx.radius * 0.86
		flowing(fx, 1.6, function(age)
			return (Paint.where(body) or from) + round(turn + age * 6.6, r) + UP * 0.3
		end, { width = 0.7, life = 0.22, color = fx.c.accent, puff = "star", rate = 14 })
		drops(fx, from, 8, 0.8)
		fx:ring({ at = from, dir = first, from = 0.4, to = 2.4, time = 0.3, thick = 0.15, color = FOAM })
		fx:sound("guard_hit", { volume = 0.4, pitch = 1.3 })
	end,
}

-- 5 Slack Water ---------------------------------------------------------------------------------------------------------------

Water["Slack Water"] = {
	loose = function(fx)
		local body = fx.caster
		for i = -1, 1, 2 do
			flowing(fx, 0.45, function(age)
				local cf = body:GetPivot()
				return (cf * CFrame.new(math.sin(age * 9) * 1.4 * i, 2.8 - age * 12, 0.9)).Position
			end, { width = 0.6, life = 0.3 })
		end
		fx:aura({ target = body, time = 0.45, color = fx.c.main, fill = 0.8 })
	end,
	fold = function(fx)
		-- The body lies down like a wave and runs past the attacker's feet.
		local a, b = Paint.ground(fx.at) + UP * 0.5, Paint.ground(fx.to) + UP * 0.5
		local way = b - a
		local side = (if way.Magnitude > 0.1 then way.Unit else fx.dir):Cross(UP)
		fx:ghost({ time = 0.3, color = fx.c.main, material = M.Glass, alpha = 0.3, drift = UP * -9 })
		for i = -1, 1, 2 do
			fx:ribbon(function(k)
				return a + way * 1.4 * k + side * i * 3 * math.sin(k * math.pi) + UP * 0.7 * math.sin(k * TAU)
			end, { time = 0.2, width = 1.4, life = 0.35, strip = "water" })
		end
		ripples(fx, a, 4, 2)
		fx:sound("counter", { volume = 0.5 })
	end,
	form = function(fx)
		for i = 0, 2 do
			wind(fx, fx.caster, 2, 4.6, 1.1, i / 3, 0.8)
		end
		drops(fx, fx.at - UP * 2, 10, 1)
		fx:sound("splash_small", { volume = 0.6, pitch = 1.1 })
	end,
}

-- 6 Sky Mirror ----------------------------------------------------------------------------------------------------------------

Water["Sky Mirror"] = {
	mirror = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:solid({
			cf = CFrame.new(floor + UP * 0.05),
			column = true,
			size = Vector3.new(r * 2, 0.1, r * 2),
			color = fx.c.main,
			material = M.Glass,
			alpha = 0.1,
			rise = 0.5,
		})
		-- Clouds that are not above it.
		for i = 1, 3 do
			fx:flat("cloud", {
				at = floor + UP * 0.13 + round(i * 2.1, r * 0.42),
				size = r * 0.75,
				turn = i * 70,
				spin = 3,
				color = SKY,
				glow = 1.4,
				alpha = 0.1,
				fadeIn = 0.8,
			})
		end
		fx:flat("ringThin", { at = floor + UP * 0.15, size = r * 2.05, color = fx.c.accent, glow = 1.8, alpha = 0.05 })
		-- The sky comes down to be caught: drops fall up out of the pool as it sets.
		fx:spiral({ at = floor, from = r, to = r * 0.3, up = 5, turns = 1.2, time = 0.5, width = 1, core = false })
		fx:spiral({
			at = floor,
			from = r,
			to = r * 0.3,
			up = 5,
			turns = 1.2,
			phase = 0.5,
			time = 0.5,
			width = 1,
			core = false,
		})
		fx:sound("trap_set", { volume = 0.4 })
	end,
	hands = function(fx)
		local floor = Paint.ground(fx.at)
		local body = fx.target
		local feet = Paint.ground(Paint.where(body or floor) or floor)
		for i = 1, 4 do
			local out = round(i / 4 * TAU + 0.5, 1.7)
			fx:figure("hand", {
				at = feet + out * 1.6 + UP * 2.6,
				size = 6,
				time = 1.15,
				color = fx.c.main,
				glow = 1.5,
				bob = 0.25,
				mirror = i % 2 == 0,
			})
			fx:ribbon(function(k)
				return feet + out * (1.5 - 0.7 * k) + round(k * 4 + i, 0.4) + UP * 2.4 * k
			end, { time = 0.5, width = 1.3, life = 0.55, strip = "water", core = false })
		end
		splash(fx, floor, fx.radius)
		-- A tall jet, to be seen from far away.
		fx:pillar({ at = floor, tall = 24, width = 3, time = 0.7, color = fx.c.main, strip = "water" })
		crown(fx, floor, fx.radius * 0.8, 10, 5, 1.6, 0.6)
		fx:sound("trap_go", { volume = 0.5 })
		fx:voice("hit")
	end,
}

-- 7 Tide Horse ----------------------------------------------------------------------------------------------------------------

Water["Tide Horse"] = {
	horse = function(fx)
		local rider = fx.target or fx.caster
		local root = rider:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local seat: BasePart = root
		local ball, roll = Enum.PartType.Ball, Enum.PartType.Cylinder
		local along = CFrame.Angles(0, math.pi / 2, 0)
		local upright = CFrame.Angles(0, 0, math.pi / 2)
		-- Every part of the horse, where it sits under the rider.
		local parts: { { body: BasePart, place: CFrame } } = {}
		local function add(size: Vector3, shape: Enum.PartType, place: CFrame, color: Color3?)
			table.insert(parts, { body = piece(fx, size, color or fx.c.main, 0.25, shape), place = place })
		end
		-- Slim and low under the rider; what tells it is a horse, the neck and the head, stands up in front.
		add(Vector3.new(2.8, 1.7, 1.7), roll, CFrame.new(0, -3.5, -1.4) * along)
		add(Vector3.one * 2.1, ball, CFrame.new(0, -3.2, -2.8))
		-- The neck is a bent line of drops that get smaller toward the head.
		for i = 0, 5 do
			local k = i / 5
			add(
				Vector3.one * (1.9 - 0.8 * k),
				ball,
				CFrame.new(0, -2.6 + 3.9 * k, -3.1 - 1.7 * math.sin(k * 1.5)),
				fx.c.deep:Lerp(fx.c.main, 0.3 + 0.7 * k)
			)
		end
		add(Vector3.one * 1.25, ball, CFrame.new(0, 1.5, -5.1))
		add(Vector3.new(1.7, 0.8, 0.8), roll, CFrame.new(0, 1.1, -5.9) * CFrame.Angles(-0.5, 0, 0) * along)
		add(Vector3.one * 0.85, ball, CFrame.new(0, 0.7, -6.6), SKY)
		for side = -1, 1, 2 do
			add(
				Vector3.new(0.7, 0.45, 0.45),
				roll,
				CFrame.new(side * 0.35, 2.25, -4.9) * CFrame.Angles(0, 0, side * -0.3) * upright
			)
		end
		local legs: { { body: BasePart, hip: CFrame, phase: number } } = {}
		for i = 0, 3 do
			table.insert(legs, {
				body = piece(fx, Vector3.new(2.3, 0.45, 0.45), fx.c.main, 0.3, roll),
				hip = CFrame.new(if i % 2 == 0 then 0.65 else -0.65, -4, if i < 2 then -2.7 else -0.2),
				phase = i * 1.7,
			})
		end
		local stride = 0
		fx:each(nil, function(_, dt, age)
			if not seat.Parent then
				return true
			end
			local speed = (seat.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
			stride += dt * (2 + speed * 0.5)
			local base = seat.CFrame * CFrame.new(0, math.sin(stride * 2) * 0.12, 0)
			for _, one in parts do
				one.body.CFrame = base * one.place
			end
			local swing = math.min(speed / 26, 1) * 0.75 + 0.05
			for _, one in legs do
				local turn = CFrame.Angles(math.sin(stride + one.phase) * swing, 0, 0)
				one.body.CFrame = base * one.hip * turn * CFrame.new(0, -1, 0) * upright
			end
			return age > 12
		end)
		local function mane(place: Vector3, sway: number, phase: number, width: number)
			flowing(fx, 10, function(age)
				return (seat.CFrame * CFrame.new(
					place + Vector3.new(math.sin(age * 7 + phase) * sway, math.cos(age * 9 + phase) * sway * 0.6, 0)
				)).Position
			end, { width = width, life = 0.4, color = SKY, tail = fx.c.main, core = false })
		end
		mane(Vector3.new(0, 2.3, -4.3), 0.7, 0, 1.4)
		mane(Vector3.new(0.3, 1, -3.9), 0.8, 2, 1.4)
		mane(Vector3.new(-0.3, -0.6, -3.2), 0.8, 3.4, 1.3)
		mane(Vector3.new(0, -3.2, 0.6), 0.8, 4, 0.9)
		fx:stream(
			"mist",
			{ on = seat, rate = 14, area = 1.8, scale = 0.7, color = FOAM, offset = CFrame.new(0, -5.2, 0.8) }
		)
		fx:stream("drop", { on = seat, rate = 16, area = 1.6, scale = 0.8, offset = CFrame.new(0, -4.6, 0.5) })
		fx:hum(nil, 0.6)
		-- For a moment the whole wave is a rearing horse.
		fx:figure("horse", {
			at = seat.Position + seat.CFrame.LookVector * 7 + UP * 3.5,
			size = 13,
			time = 0.8,
			from = 0.4,
			color = fx.c.main,
			glow = 1.6,
		})
		splash(fx, Paint.ground(seat.Position), 6)
		fx:sound("summon", { volume = 0.6 })
		fx:onEnd(function()
			splash(fx, Paint.ground(seat.Position), 5)
			fx:sound("splash_small", { at = seat.Position, volume = 0.8, pitch = 0.8 })
		end)
	end,
}

-- 8 High Water ----------------------------------------------------------------------------------------------------------------

Water["High Water"] = {
	well = function(fx)
		local floor = Paint.ground(fx.at)
		fx:ring({
			at = floor + UP * 0.2,
			from = fx.radius * 0.9,
			to = fx.radius,
			time = 0.7,
			thick = 0.4,
			color = fx.c.accent,
		})
		fx:mark("ripple", { at = floor, size = fx.radius * 2, time = 0.8, color = fx.c.main, glow = 1.6 })
		fx:flutter("bubble", {
			at = floor,
			amount = 16,
			size = 0.6,
			area = fx.radius * 0.8,
			speed = 1,
			up = 5,
			fall = 2,
			time = 0.8,
			color = FOAM,
		})
		fx:sound("rumble", { volume = 0.35, pitch = 1.3 })
	end,
	flood = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		local top = floor + UP * 1.7
		fx:solid({
			cf = CFrame.new(floor + UP * 0.8),
			column = true,
			size = Vector3.new(r * 2, 1.7, r * 2),
			color = fx.c.main,
			material = M.Glass,
			alpha = 0.55,
			rise = 0.7,
			sink = 0.8,
		})
		fx:flat(
			"markRipple",
			{ at = top + UP * 0.05, size = r * 1.9, color = SKY, glow = 1, alpha = 0.55, spin = 14, fadeIn = 0.6 }
		)
		fx:flat(
			"ringBroken",
			{ at = top + UP * 0.1, size = r * 2.05, color = FOAM, glow = 1.2, alpha = 0.35, spin = -18, fadeIn = 0.6 }
		)
		-- Long slow currents that go round in it.
		for i = 1, 4 do
			local far = r * (0.25 + 0.17 * i)
			flowing(fx, fx.time, function(age)
				return top + UP * 0.2 + round(age * (2.6 - i * 0.35) + i * 1.9, far)
			end, { width = 1.7, life = 0.9, flat = UP, core = i % 2 == 0, color = fx.c.accent })
		end
		crown(fx, floor, r * 0.5, 5, 7, 1.6, 0.6)
		fx:stream("mist", { rate = 9, area = r * 0.9, color = FOAM, offset = CFrame.new(0, 1.8, 0) })
		fx:hum(nil, 0.9)
		fx:voice("big", { volume = 0.8 })
		fx:shake(0.2, fx.at)
	end,
}

-- 9 Washday -------------------------------------------------------------------------------------------------------------------

Water["Washday"] = {
	wash = function(fx)
		local body = fx.target or fx.caster
		local part = fx.part
		-- A sheet from the head to the feet, clear above and dirty below.
		for i = 1, 8 do
			local out = round(i / 8 * TAU, 1)
			fx:after(0.03 * (i % 3), function()
				fx:ribbon(function(k)
					local wide = 0.5 + 1.5 * math.sin(math.min(k * 1.6, 1) * math.pi / 2) + math.max(0, k - 0.8) * 9
					return part.Position + out * wide + UP * math.max(4.2 - 8 * k * k, -2.8)
				end, {
					time = 0.55,
					width = 1.4,
					life = 0.4,
					strip = "water",
					color = FOAM,
					tail = if i % 2 == 0 then MURK else fx.c.main,
				})
			end)
		end
		fx:flat("ringSoft", { on = part, offset = UP * 3.9, size = 4.5, time = 0.5, color = FOAM, glow = 2 })
		fx:after(0.45, function()
			local floor = Paint.ground(part.Position)
			fx:mark("ink", { at = floor, size = 9, time = 1.4, color = MURK, glow = 0.7, alpha = 0.4 })
			ripples(fx, floor, 6, 2)
		end)
		fx:aura({ target = body, color = fx.c.accent, fill = 0.8 })
		orbit(fx, 2.1, 1, 4, 0, { width = 0.4, life = 0.5, color = FOAM })
		orbit(fx, 2.1, -1, 4, math.pi, { width = 0.4, life = 0.5, color = FOAM })
		fx:stream("star", { rate = 5, area = 1.6, height = 5, scale = 0.6, color = FOAM })
		fx:sound("splash_small", { volume = 0.7 })
		fx:sound("chime_soft", { volume = 0.35 })
	end,
}

-- 10 Gourd of Springs ---------------------------------------------------------------------------------------------------------

Water["Gourd of Springs"] = {
	pour = function(fx)
		local full = math.clamp(fx.radius / 10, 0.1, 1)
		local caster, friend = fx.caster, fx.target or fx.caster
		local gourd = fx:hand() + UP * 0.8
		-- A double gourd, tipped over: a round belly, a waist with a cord, a small upper half, a neck and a stopper of leaf.
		local tip = CFrame.new(gourd) * CFrame.Angles(0, 0, 0.9)
		local grow = 0.85 + 0.4 * full
		local function bit(up: number, size: Vector3, color: Color3, column: boolean?)
			fx:solid({
				cf = tip * CFrame.new(0, up * grow, 0),
				round = not column,
				column = column,
				size = size * grow,
				color = color,
				material = M.SmoothPlastic,
				time = 1.1,
			})
		end
		bit(0, Vector3.one * 1.9, GOURD)
		bit(0.95, Vector3.new(0.85, 0.28, 0.85), CORD, true)
		bit(1.55, Vector3.one * 1.15, GOURD)
		bit(2.25, Vector3.new(0.38, 0.6, 0.38), CORD, true)
		local own = caster == friend
		for i = 0, 1 + math.floor(full * 2) do
			fx:after(0.14 * i, function()
				fx:ribbon(function(k)
					local a = fx:hand() + UP * 1.4
					local b = (Paint.where(friend) or a) + UP * (if own then 4 else 1)
					-- The stream turns one loop in the air before it lands.
					local loop = math.clamp((k - 0.3) / 0.4, 0, 1) * TAU
					local turn = Vector3.new(math.sin(loop), 1 - math.cos(loop), 0) * (if own then 1.2 else 2.2)
					return a:Lerp(b, k) + turn + UP * 3 * math.sin(k * math.pi)
				end, { time = 0.6, width = 0.8 + 0.7 * full, life = 0.4, strip = "water" })
			end)
		end
		fx:after(0.55, function()
			local at = Paint.where(friend) or fx.at
			for i = 0, 2 do
				fx:spiral({
					on = friend,
					at = at,
					from = 2,
					to = 1.3,
					up = 3.5,
					turns = 1.2,
					phase = i / 3,
					time = 0.7,
					width = 0.7,
					strip = "water",
					color = fx.c.accent,
				})
			end
			fx:flutter("bubble", {
				at = at - UP * 2,
				amount = 6 + math.floor(10 * full),
				size = 0.5,
				area = 1.8,
				speed = 1,
				up = 5,
				fall = 0,
				time = 1.6,
				color = FOAM,
			})
			ripples(fx, at, 4 + 3 * full, 3)
			fx:sound("heal", { at = at, volume = 0.4 + 0.3 * full })
		end)
		fx:sound("splash_small", { volume = 0.6, pitch = 1.2 })
	end,
	empty = function(fx)
		-- One last drop hangs from the neck, and falls.
		local hand = fx:hand()
		fx:puff("drop", { at = hand, amount = 2, dir = -UP, spread = 5, speed = { 1, 2 } })
		fx:ring({ at = Paint.ground(hand) + UP * 0.1, from = 0.2, to = 1.4, time = 0.6, thick = 0.06, color = FOAM })
		fx:sound("denied", { volume = 0.4 })
	end,
}

-- 11 River Arms ---------------------------------------------------------------------------------------------------------------

-- An arm that has become a long rope of water; `side` 1: from the right.
local function lash(fx: Fx, side: number, tilt: number, width: number)
	local body = fx.caster
	local reach = fx.data.range or fx.radius
	if reach < 4 then
		reach = 15
	end
	local dir = fx.dir * Vector3.new(1, 0, 1)
	local facing = CFrame.lookAlong(Vector3.zero, if dir.Magnitude > 0.1 then dir.Unit else body:GetPivot().LookVector)
	local basis = facing * CFrame.Angles(0, 0, math.rad(tilt) * side)
	local born = os.clock()
	local function tip(late: number, share: number): Vector3
		local k = math.clamp((os.clock() - born - late) / 0.22, 0, 1)
		local a = (k * 1.25 - 0.62) * 2.1 * -side
		local way = basis:VectorToWorldSpace(Vector3.new(math.sin(a), 0, -math.cos(a)))
		return body:GetPivot().Position + UP * 0.6 + way * reach * share * (0.75 + 0.25 * math.sin(k * math.pi))
	end
	fx:beam(function()
		return fx:hand(side)
	end, function()
		return tip(0.04, 0.62)
	end, { width = width, time = 0.3, strip = "water", wave = 0.5, flow = 5, taper = false })
	for i, late in { 0, 0.03 } do
		fx:ribbon(function()
			return tip(late, 1.05 - 0.22 * i)
		end, {
			time = 0.28,
			width = width * (1.5 - 0.4 * i),
			life = 0.24,
			strip = "water",
			puff = if i == 1 then "drop" else nil,
			rate = 50,
		})
	end
end

Water["River Arms"] = {
	right = function(fx)
		lash(fx, 1, 14, 1.3)
		fx:voice("cast", { volume = 0.8 })
	end,
	left = function(fx)
		lash(fx, -1, 14, 1.3)
		fx:voice("cast", { volume = 0.8, pitch = 1.1 })
	end,
	both = function(fx)
		lash(fx, 1, 40, 1.7)
		lash(fx, -1, 40, 1.7)
		local ahead = fx.caster:GetPivot().Position + fx.dir * 9
		fx:after(0.14, function()
			splash(fx, Paint.ground(ahead), 4.5)
		end)
		fx:voice("hit")
	end,
}

-- 12 Bubble Cradle ------------------------------------------------------------------------------------------------------------

-- A clear bubble with light running round its skin, never quite a ball.
local function bubble(fx: Fx, on: BasePart, size: number)
	local skin = piece(fx, Vector3.one * size, SKY, 0.78, Enum.PartType.Ball)
	fx:flat("bubble", { on = on, face = true, size = size * 1.12, color = FOAM, glow = 1.5, alpha = 0.15, bob = 0.15 })
	fx:each(nil, function(_, _, age)
		local grown = math.min(1, age / 0.3)
		skin.Size = Vector3.one * size * grown * (1 + 0.05 * math.sin(age * 7))
		skin.CFrame = on.CFrame
		return nil
	end, function()
		skin:Destroy()
	end)
	for i = 0, 1 do
		flowing(fx, math.max(fx.time, 0.5), function(age)
			local a = age * 3.4 + i * math.pi
			return on.Position
				+ Vector3.new(math.cos(a), math.sin(a * 0.7 + i) * 0.6, math.sin(a)).Unit
					* size
					* 0.5
					* math.min(1, age / 0.3)
		end, { width = 0.4, life = 0.4, core = false, color = if i == 0 then fx.c.accent else FOAM })
	end
end

local function pop(fx: Fx, at: Vector3, size: number)
	fx:ring({ at = at, dir = UP, from = size * 0.5, to = size * 0.7, time = 0.25, thick = 0.2, color = FOAM })
	fx:flutter(
		"bubble",
		{ at = at, amount = 9, size = 0.5, area = size * 0.4, speed = 5, up = 3, fall = 3, time = 0.9, color = FOAM }
	)
	drops(fx, at, 12, 0.7)
	fx:sound("splash_small", { at = at, volume = 0.6, pitch = 1.35 })
end

Water["Bubble Cradle"] = {
	bubble = function(fx)
		bubble(fx, fx.part, 4.6 * (fx.data.size or 1))
		fx:stream("mist", { rate = 5, scale = 0.4, color = FOAM })
		fx:sound("breath", { volume = 0.4 })
	end,
	bubbleEnd = function(fx)
		if not fx.target then
			pop(fx, fx.at, 4.6)
		end
	end,
	cradle = function(fx)
		bubble(fx, fx.part, 8)
		fx:stream("mote", { rate = 8, area = 2, height = 4, color = FOAM })
		fx:sound("appear", { volume = 0.35 })
		fx:onEnd(function()
			pop(fx, Paint.where(fx.target or fx.at) or fx.at, 8)
		end)
	end,
	wrap = function(fx)
		bubble(fx, fx.part, 7.5)
		fx:sound("guard_up", { volume = 0.4 })
		fx:onEnd(function()
			pop(fx, Paint.where(fx.target or fx.at) or fx.at, 7.5)
		end)
	end,
}

-- 13 Private Raincloud --------------------------------------------------------------------------------------------------------

Water["Private Raincloud"] = {
	cloud = function(fx)
		local part, r = fx.part, fx.radius
		for i = 1, 6 do
			fx:flat("cloud", {
				on = part,
				offset = UP * (6.8 + (i % 3) * 0.45) + round(i * 1.05, 1.6),
				face = true,
				size = 4.8 - (i % 3) * 0.6,
				tall = 0.6,
				color = if i % 2 == 0 then FOAM else HAZE,
				glow = 1.5,
				alpha = 0.12,
				bob = 0.2,
			})
		end
		-- Rain as fine threads, a few at a time.
		fx:every(0.11, 90, function(i)
			if not fx.alive then
				return false
			end
			local out = round(i * 2.4, 0.4 + (i % 5) * 0.45)
			fx:ribbon(function(k)
				return part.Position + out + UP * (6.2 - 8.8 * k)
			end, { time = 0.32, width = 0.3, life = 0.25, strip = "ray", color = SKY, core = false })
			return nil
		end)
		fx:stream("drop", {
			rate = 14,
			area = 2,
			dir = -UP,
			spread = 3,
			speed = { 16, 22 },
			life = { 0.4, 0.5 },
			offset = CFrame.new(0, 6.2, 0),
		})
		fx:every(0.55, 15, function()
			if not fx.alive then
				return false
			end
			local at = Paint.ground(part.Position + round(math.random() * TAU, 1.5)) + UP * 0.12
			fx:ring({ at = at, from = 0.2, to = r * 0.5, time = 0.7, thick = 0.06, color = FOAM })
			return nil
		end)
		fx:hum(nil, 0.45)
		fx:sound("summon", { volume = 0.35 })
	end,
}

-- 14 Looking Glass Twin -------------------------------------------------------------------------------------------------------

Water["Looking Glass Twin"] = {
	twin = function(fx)
		local part, body = fx.part, fx.caster
		follow(fx)
		likeness(fx, body, SKY, 0.4, 1.08, function()
			return part.CFrame
		end)
		-- It climbs out of the ground it was reflected in.
		local floor = Paint.ground(fx.at)
		ripples(fx, floor, 4.5, 3)
		for i = 0, 1 do
			fx:spiral({
				at = floor,
				from = 2.2,
				to = 1.2,
				up = 5.6,
				turns = 1.4,
				phase = i / 2,
				time = 0.5,
				width = 0.9,
				strip = "water",
			})
		end
		fx:stream("drop", { rate = 10, area = 0.9, height = 4, scale = 0.7 })
		fx:flat("markRipple", { on = part, offset = UP * -2.85, size = 5, color = fx.c.accent, alpha = 0.4, spin = 10 })
		fx:sound("summon", { volume = 0.5 })
	end,
	lap = function(fx)
		fx:slash({ at = fx.at, radius = 4.5, arc = 240, tilt = 12, strip = "water", width = 1.1, time = 0.24 })
	end,
	spill = function(fx)
		splash(fx, Paint.ground(fx.at), fx.radius * 0.8)
		fx:voice("hit")
	end,
}

-- 15 Borrowed Aqueduct --------------------------------------------------------------------------------------------------------

Water["Borrowed Aqueduct"] = {
	river = function(fx)
		local a, b = fx.at, fx.to
		local bend = fx.data.bend or Vector3.zero
		local function river(k: number): Vector3
			return a:Lerp(b, k) + (UP * 7 + bend * math.cos(k * math.pi)) * math.sin(k * math.pi)
		end
		-- Strokes chase each other along the same bed, so the river is never seen to start or stop.
		fx:every(0.3, 15, function(i)
			local lift = (i % 3 - 1) * 0.55
			fx:ribbon(function(k)
				local way = (river(math.min(k + 0.02, 1)) - river(math.max(k - 0.02, 0))).Unit
				return river(k) + way:Cross(UP) * math.sin(k * 14 + i) * 0.5 + UP * lift
			end, { time = 0.95, width = 3 - math.abs(lift), life = 0.75, strip = "water", core = i % 3 == 0 })
			return nil
		end)
		fx:every(0.5, 9, function()
			local k = 0.15 + math.random() * 0.7
			fx:puff("drop", { at = river(k) - UP, amount = 5, dir = -UP, spread = 30, speed = { 1, 4 } })
			ripples(fx, b, 4, 1)
			return nil
		end)
		splash(fx, Paint.ground(a), 3.5)
		fx:light({ at = river(0.5), range = 14, time = 5, power = 0.6 })
		fx:voice("big", { volume = 0.6 })
	end,
}

-- 16 Glass Body ---------------------------------------------------------------------------------------------------------------

Water["Glass Body"] = {
	glass = function(fx)
		local body = fx.target or fx.caster
		likeness(fx, body, SKY, 0.62, 1.16)
		fx:aura({ target = body, color = fx.c.main, edge = FOAM, fill = 0.85 })
		-- Slow currents inside the glass.
		orbit(fx, 1.5, 0.8, 3, 0, { width = 0.5, life = 0.6, color = FOAM })
		orbit(fx, 1.5, -0.7, -2.6, 2, { width = 0.5, life = 0.6, color = fx.c.accent })
		fx:stream("drop", { rate = 11, area = 1.1, height = 4, scale = 0.7, dir = -UP, speed = { 0.5, 2 } })
		ripples(fx, fx.at, 5, 3)
		wind(fx, body, 2.2, 5, 1.5, 0, 1)
		fx:hum(nil, 0.4)
		fx:sound("buff", { volume = 0.5 })
		fx:onEnd(function()
			splash(fx, Paint.ground(Paint.where(body) or fx.at), 3)
		end)
	end,
	through = function(fx)
		-- The blade comes out on the other side with some water, and that is all.
		local at = Paint.where(fx.caster) or fx.at
		local from = Paint.where(fx.data.from) or at + fx.dir
		local way = at - from
		way = if way.Magnitude > 0.1 then way.Unit else fx.dir
		fx:ring({ at = at, dir = way, from = 0.4, to = 2.6, time = 0.4, thick = 0.15, color = FOAM })
		fx:puff("drop", { at = at + way, amount = 12, dir = way, spread = 30, speed = { 8, 16 } })
		fx:sound("splash_small", { volume = 0.5, pitch = 1.2 })
	end,
}

-- 17 Patient Drop -------------------------------------------------------------------------------------------------------------

Water["Patient Drop"] = {
	cast = function(fx)
		fx:ring({ at = fx:hand(), dir = fx.dir, from = 0.1, to = 0.9, time = 0.18, thick = 0.08, color = FOAM })
	end,
	drop = function(fx)
		local part = fx.part
		fx:flat("drop", { on = part, face = true, size = 1.9, color = FOAM, glow = 2.6 })
		flowing(fx, fx.time, function()
			return part.Position
		end, { width = 0.7, life = 0.25, color = fx.c.accent })
		fx:sound("splash_small", { volume = 0.25, pitch = 1.7 })
	end,
	dropEnd = function(fx)
		fx:ring({ at = fx.at, dir = -fx.dir, from = 0.1, to = 1.2, time = 0.3, thick = 0.06, color = FOAM })
		fx:puff("drop", { amount = 4, scale = 0.6 })
	end,
	hit = function(fx)
		fx:puff("drop", { amount = 4, scale = 0.6 })
	end,
	worn = function(fx)
		-- The same spot, every time a little deeper. The radius is how often it was hit.
		local steps = fx.radius
		local body = fx.target
		local at = Paint.where(body or fx.at) or fx.at
		local to = fx.caster:GetPivot().Position - at
		local way = if to.Magnitude > 0.1 then to.Unit else fx.dir
		fx:flat("markCrack", {
			on = body,
			offset = way * 1.1,
			face = true,
			size = 1.6 + 0.7 * steps,
			turn = 40,
			time = 1.8,
			from = 0.7,
			color = FOAM,
			glow = 2 + steps * 0.4,
		})
		for i = 1, 2 do
			fx:ring({
				at = at + way * 1.1,
				dir = way,
				from = 0.2 * i,
				to = (1 + 0.4 * steps) * i,
				time = 0.4,
				thick = 0.06,
				color = fx.c.accent,
			})
		end
		fx:sound("tick", { at = at, volume = 0.4, pitch = 0.9 + 0.12 * steps })
	end,
}

-- 18 Held Dam -----------------------------------------------------------------------------------------------------------------

Water["Held Dam"] = {
	dam = function(fx)
		local size: Vector3 = fx.data.size or Vector3.new(14, 9, 2)
		local floor = fx.at
		local frame = CFrame.lookAlong(floor, fx.dir)
		-- One clear sheet of standing water, a little darker at the foot where it is heavy.
		-- Not glass: that hides the strokes behind it.
		fx:solid({
			cf = frame * CFrame.new(0, size.Y * 0.45, 0),
			size = Vector3.new(size.X, size.Y * 0.9, size.Z * 0.6),
			color = fx.c.main,
			material = M.SmoothPlastic,
			alpha = 0.45,
			rise = 0.35,
		})
		fx:solid({
			cf = frame * CFrame.new(0, size.Y * 0.12, 0),
			size = Vector3.new(size.X + 0.2, size.Y * 0.24, size.Z),
			color = fx.c.deep,
			material = M.SmoothPlastic,
			alpha = 0.55,
			rise = 0.3,
		})
		-- Slow whirls turn in its face.
		for i = -1, 1 do
			fx:flat("markRipple", {
				at = (frame * CFrame.new(i * size.X * 0.31, size.Y * (0.45 + 0.12 * (i % 2)), size.Z / 2 + 0.3)).Position,
				dir = fx.dir,
				double = true,
				size = size.Y * 0.75,
				spin = if i == 0 then -30 else 30,
				color = fx.c.accent,
				glow = 1.3,
				alpha = 0.15,
			})
		end
		-- Water goes on climbing in it.
		for i = 1, 5 do
			local x = (i - 3) * size.X / 5.2
			flowing(fx, fx.time, function(age)
				local k = (age * 0.55 + i * 0.37) % 1
				return (frame * CFrame.new(x + math.sin(k * 5 + i) * 0.9, size.Y * 0.9 * k, size.Z / 2 + 0.15)).Position
			end, { width = 1.7, life = 0.6, core = false, color = if i % 2 == 1 then SKY else fx.c.main })
		end
		for i = 0, 1 do
			flowing(fx, fx.time, function(age)
				local x = math.sin(age * 1.7 + i * math.pi) * size.X * 0.48
				return (frame * CFrame.new(x, size.Y * 0.9 + math.sin(age * 6 + i) * 0.25, 0)).Position
			end, { width = 2, life = 0.9, color = SKY, tail = fx.c.main, core = false })
		end
		fx:stream(
			"mist",
			{ rate = 16, area = size.X * 0.4, color = FOAM, offset = CFrame.new(0, size.Y / 2, 0), scale = 0.6 }
		)
		fx:hum(nil, 0.7)
		fx:sound("guard_up", { volume = 0.6 })
		fx:onEnd(function(how)
			if how ~= "go" then
				for i = -1, 1 do
					splash(fx, (frame * CFrame.new(i * size.X * 0.3, 0.3, 0)).Position, 3)
				end
				fx:sound("splash_small", { at = floor, volume = 0.8, pitch = 0.8 })
			end
		end)
	end,
	-- Every blow makes it fuller: dark water shows how full for a moment, and a ring runs out where it was struck. The radius counts blows.
	fill = function(fx)
		local size: Vector3 = fx.data.size or Vector3.new(14, 9, 2)
		local frame = CFrame.lookAlong(fx.at, fx.dir)
		local fill = size.Y / 6
		fx:solid({
			cf = frame * CFrame.new(0, fill * (fx.radius - 0.5), 0),
			size = Vector3.new(size.X + 0.1, fill, size.Z + 0.1),
			color = fx.c.deep,
			material = M.Glass,
			alpha = 0.5,
			rise = 0.3,
			time = 1.2,
		})
		local face = (frame * CFrame.new(math.random(-4, 4), size.Y * 0.45, -size.Z / 2 - 0.2)).Position
		fx:flat("ringThin", { at = face, dir = fx.dir, double = true, size = 7, from = 0.1, time = 0.6, color = FOAM })
		drops(fx, face, 8, 0.7)
		fx:sound("guard_hit", { at = face, volume = 0.5, pitch = 0.75 + fx.radius * 0.06 })
	end,
	wave = function(fx)
		local a, b, half = fx.at, fx.to, fx.radius
		local way = b - a
		local dir = way.Unit
		local side = dir:Cross(UP)
		local time = math.max(fx.time, 0.2)
		-- The standing water leans, curls over its own top and runs.
		for i = -2, 2 do
			local off = side * i * half / 2.2
			for layer = 0, 1 do
				fx:ribbon(function(k)
					local curl = k * way.Magnitude * 0.55 + layer * 2 + i * 0.3
					return a
						+ way * k
						+ off
						+ dir * math.cos(curl) * 2.2
						+ UP * ((5 - 2 * layer) * (1 - 0.5 * k) + math.sin(curl) * 1.8)
				end, {
					time = time,
					width = 3.2,
					life = 0.3,
					strip = "water",
					color = if layer == 0 then SKY else fx.c.main,
					core = layer == 0,
				})
			end
		end
		local crest = piece(fx, Vector3.new(half * 2, 4.4, 2.4), fx.c.main, 0.45)
		fx:each(time, function(k)
			crest.CFrame = CFrame.lookAlong(a + way * k + UP * (2 - 1.4 * k), dir)
				* CFrame.Angles(-0.45 - 0.5 * k, 0, 0)
			crest.Transparency = 0.45 + 0.55 * k * k
			return nil
		end, function()
			crest:Destroy()
		end)
		fx:every(0.08, math.ceil(time / 0.08), function(i)
			local at = a + way * math.min(i * 0.08 / time, 1)
			fx:puff("mist", { at = at + UP, amount = 5, area = half, color = FOAM })
			fx:puff("drop", { at = at + UP * 4, amount = 7, area = half, dir = dir, spread = 50 })
			return nil
		end)
		fx:after(time, function()
			splash(fx, b, half * 0.7)
		end)
		fx:voice("big")
		fx:shake(0.4, a)
	end,
}

-- 19 Breaching Whale ----------------------------------------------------------------------------------------------------------

Water["Breaching Whale"] = {
	deep = function(fx)
		local part, r = fx.part, fx.radius
		local low = UP * -2.8
		-- The floor is suddenly very deep, and something goes round in it.
		fx:flat(
			"markShadow",
			{ on = part, offset = low, size = r * 2.3, color = ABYSS, glow = 0.8, alpha = 0.05, from = 0.2 }
		)
		fx:flat(
			"markRipple",
			{ on = part, offset = low + UP * 0.05, size = r * 1.9, color = fx.c.main, glow = 1.4, spin = 40 }
		)
		fx:flat("figureWhale", {
			on = part,
			offset = low + UP * 0.1,
			size = r * 1.5,
			color = fx.c.deep,
			glow = 1.6,
			spin = -200,
			from = 0.15,
			fadeIn = 0.4,
		})
		orbit(fx, r * 0.85, -2.5, 7, 0, { width = 1, life = 0.5 })
		orbit(fx, r * 0.85, -2.5, 7, math.pi, { width = 1, life = 0.5 })
		fx:flutter("bubble", {
			at = fx.at + low,
			amount = 12,
			size = 0.7,
			area = r * 0.7,
			speed = 1,
			up = 5,
			fall = 1,
			time = 1,
			color = FOAM,
		})
		fx:sound("rumble", { volume = 0.5 })
	end,
	breach = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		local rider = piece(fx, Vector3.one, FOAM, 1)
		-- It comes up just past the swimmer, so it is seen whole and hides nobody.
		local flat = fx.dir * Vector3.new(1, 0, 1)
		local out = floor + (if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis) * r * 0.55
		rider.CFrame = CFrame.new(out)
		fx:figure("whale", {
			on = rider,
			size = r * 2,
			time = 1.35,
			color = fx.c.main,
			glow = 2.3,
			turn = 38,
			from = 0.7,
			fadeIn = 0.05,
			fadeOut = 0.4,
		})
		fx:each(1.4, function(k)
			rider.CFrame = CFrame.new(out + UP * (8.5 * math.sin(math.pi * math.min(k * 1.05, 1)) - 1))
			return nil
		end, function()
			rider:Destroy()
			splash(fx, floor, r * 0.6)
		end)
		crown(fx, floor, r, 12, 9, 2.2, 0.75)
		crown(fx, floor, r * 0.5, 17, 5, 1.6, 0.6)
		ripples(fx, floor, r * 1.4, 4)
		drops(fx, floor + UP, 40, 1.8)
		fx:puff("mist", { at = floor + UP * 2, amount = 14, scale = 1.6, area = r * 0.6, color = FOAM })
		fx:mark("ripple", { at = floor, size = r * 2.6, time = 1.8, color = fx.c.deep, glow = 1.2 })
		fx:light({ at = floor + UP * 5, range = 24, time = 0.6 })
		fx:voice("big")
		fx:shake(0.55, floor)
		fx:lens(2, 0.1, 8)
	end,
}

-- 20 Jewels of Ebb and Flood --------------------------------------------------------------------------------------------------

local EBB = Color3.fromHex("f4f7ff")
local FLOOD = Color3.fromHex("ffd9a0")

-- A tide jewel: a small clear stone with a ring round it.
local function jewel(fx: Fx, color: Color3, time: number, side: number)
	local stone = piece(fx, Vector3.one * 1.1, color, 0.1, Enum.PartType.Ball)
	fx:flat("glint", { on = stone, face = true, size = 4.5, time = time, color = color, glow = 2.4, spin = 40 })
	fx:flat("ringThin", { on = stone, face = true, size = 3, time = time, color = color, glow = 2 })
	fx:each(time, function()
		stone.CFrame = CFrame.new(fx:hand(side) + UP * 0.9)
		return nil
	end, function()
		stone:Destroy()
	end)
end

Water["Jewels of Ebb and Flood"] = {
	drain = function(fx)
		local r = fx.radius
		local floor = Paint.ground(fx.at)
		jewel(fx, EBB, 1.1, 1)
		-- The water leaves: every line on the ground runs toward the stone.
		for i = 1, 7 do
			fx:after((i % 3) * 0.12, function()
				fx:spiral({
					at = floor + UP * 0.35,
					from = r,
					to = 2,
					up = 0.4,
					turns = 0.55,
					phase = i / 7,
					time = 0.75,
					width = 2,
					life = 0.45,
					strip = "water",
					flat = UP,
				})
			end)
		end
		fx:every(0.3, 3, function()
			fx:ring({ at = floor + UP * 0.2, from = r, to = 3, time = 0.7, thick = 0.25, color = fx.c.accent })
			return nil
		end)
		fx:mark("ripple", { at = floor, size = r * 2, time = 1.2, color = fx.c.main, glow = 1.3, alpha = 0.35 })
		fx:sound("breath", { volume = 0.6, pitch = 0.8 })
	end,
	ebb = function(fx)
		local r = fx.radius
		local floor = Paint.ground(fx.at)
		for i = 1, 8 do
			fx:spiral({
				at = floor + UP * 1.2,
				from = r * 0.9,
				to = 2.5,
				up = 1.5,
				turns = 0.35,
				phase = i / 8 + 0.06,
				time = 0.35,
				width = 2.4,
				life = 0.35,
				strip = "water",
			})
		end
		fx:puff("mist", { at = floor + UP, amount = 12, area = r * 0.6, inward = true, color = FOAM })
		fx:voice("cast")
		fx:shake(0.2, floor)
	end,
	again = function(fx)
		jewel(fx, FLOOD, 0.9, -1)
	end,
	swell = function(fx)
		local r = fx.radius
		local floor = Paint.ground(fx.at)
		-- One wide swell that lifts and lies down again, far out.
		for i = 1, 10 do
			local out = round(i / 10 * TAU, 1)
			fx:ribbon(
				function(k)
					return floor
						+ out * (2 + r * k)
						+ out:Cross(UP) * 5 * k
						+ UP * (0.6 + 5.5 * math.sin(math.pi * k ^ 0.8))
				end,
				{ time = 0.55, width = 3, life = 0.35, strip = "water", color = if i % 2 == 0 then FOAM else fx.c.main }
			)
		end
		for i = 0, 2 do
			fx:after(i * 0.1, function()
				fx:ring({
					at = floor + UP * (0.4 + i * 0.4),
					from = 3,
					to = r * (1 - i * 0.12),
					time = 0.6,
					thick = 1.4 - i * 0.4,
					color = if i == 0 then fx.c.main else fx.c.accent,
				})
			end)
		end
		drops(fx, floor + UP, 30, 1.5)
		ripples(fx, floor, r, 3)
		fx:puff("mist", { at = floor + UP * 2, amount = 12, scale = 1.4, area = r * 0.4, color = FOAM })
		fx:light({ at = floor + UP * 4, range = 26, time = 0.5, color = FLOOD })
		fx:voice("big")
		fx:shake(0.5, floor)
		fx:lens(-1.5, 0.05, 6)
	end,
}

for _, looks in Water do
	for name, look in SHARED do
		looks[name] = looks[name] or look
	end
end

return Water
