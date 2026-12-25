--!strict
-- How each Lightning ability looks and sounds (see ../Paint). Lightning is there and gone: hard white lines with corners,
-- a violet afterimage where they were, and nothing moving in between. Big flashes come at most three times a second.
local Cinema = require(script.Parent.Parent.Parent.WeaponFx.Cinema)
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Lightning: { [string]: { [string]: (Fx) -> () } } = {}

local M = Enum.Material
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.fromHex("a98aff") -- tinted: pure white vanishes in daylight
local VIOLET = Color3.fromHex("8f6bff")
local PALE = Color3.fromHex("b99cff")
local DEEP = Color3.fromHex("4a34b8")
local STEEL = Color3.fromHex("c9d2e6")
local rng = Random.new()

local function silent() end

local function round(i: number, n: number, r: number, phase: number?): Vector3
	local a = ((i / n) + (phase or 0)) * math.pi * 2
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local function near(r: number): Vector3
	return Vector3.new(rng:NextNumber(-r, r), rng:NextNumber(-r, r), rng:NextNumber(-r, r))
end

-- One stroke of lightning: bright, then a thin violet line that stays in the eye.
local function zap(fx: Fx, a: Paint.Place, b: Paint.Place, width: number, forks: number?)
	fx:bolt(a, b, { width = width, color = WHITE, time = 0.13, forks = forks or 0, flicker = false })
	fx:after(0.07, function()
		fx:bolt(a, b, { width = width * 0.8, color = VIOLET, time = 0.4, forks = 0, flicker = false })
	end)
end

-- A line that was travelled: straight and bright for a blink, violet a little longer.
local function streak(fx: Fx, a: Vector3, b: Vector3, width: number)
	fx:beam(a, b, { width = width, color = WHITE, time = 0.08, strip = "ray", grow = 0.02 })
	fx:beam(a, b, { width = width * 0.8, color = VIOLET, time = 0.45, strip = "energy", grow = 0.02, alpha = 0.1 })
end

-- Down from the sky. The top leans, so no two look the same.
local function sky(fx: Fx, at: Vector3, width: number, forks: number?)
	local top = at + Vector3.new(rng:NextNumber(-7, 7), 48, rng:NextNumber(-7, 7))
	zap(fx, top, at, width, forks or 2)
end

-- Keeps a look on the body the server moves. The message can come before the body does, so it is looked up by its number.
local function follow(fx: Fx)
	local root: BasePart? = fx.data.part
	fx:each(nil, function()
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
		end
		return nil
	end)
end

-- Tiny sparks that crawl over a thing.
local function crawl(fx: Fx, place: Paint.Place, size: number, gap: number, width: number?)
	fx:every(gap, nil, function()
		local at = Paint.where(place)
		if fx.alive and at then
			local a = at + near(size)
			fx:bolt(a, at + near(size), { width = width or 0.14, color = PALE, time = 0.1, forks = 0, flicker = false })
		end
	end)
end

local function star(fx: Fx, at: Vector3, size: number, time: number?)
	fx:flat("glint", {
		at = at,
		face = true,
		size = size,
		from = 1,
		time = time or 0.12,
		fadeIn = 0.01,
		fadeOut = 0.08,
		glow = 3,
		color = WHITE,
		turn = rng:NextNumber(0, 90),
	})
end

-- The start of a cast: a pinprick at the hand.
local function spark(fx: Fx, side: number?, pitch: number?)
	local hand = fx:hand(side)
	star(fx, hand, 1.6, 0.1)
	for _ = 1, 2 do
		fx:bolt(hand, hand + near(1.3), { width = 0.13, color = PALE, time = 0.1, forks = 0 })
	end
	fx:voice("cast", { pitch = pitch or 1, volume = 0.7 })
end

-- Where it lands: a hard star, a broken ring, a few sparks that fall away.
local function burstAt(fx: Fx, at: Vector3, size: number)
	star(fx, at, 3.2 * size)
	fx:flat("impactBurst", {
		at = at,
		face = true,
		size = 3.6 * size,
		from = 0.7,
		time = 0.09,
		fadeIn = 0.01,
		fadeOut = 0.06,
		color = PALE,
		glow = 2.4,
	})
	fx:after(0.05, function()
		fx:flat("ringBroken", {
			at = at,
			face = true,
			size = 4.4 * size,
			from = 0.5,
			time = 0.24,
			color = VIOLET,
			glow = 2,
			turn = rng:NextNumber(0, 360),
		})
	end)
	fx:puff("streak", { at = at, amount = math.floor(6 * size), scale = 0.7, color = WHITE, speed = { 18, 34 } })
	for i = 1, 2 do
		local out = near(1).Unit
		fx:bolt(at, at + out * (1.6 + i * 0.6) * size, { width = 0.2 * size, color = PALE, time = 0.12, forks = 0 })
	end
end

-- Burnt into the ground: a branching scar, violet at first.
local function scar(fx: Fx, at: Vector3, size: number, time: number?)
	fx:mark("scorch", { at = at, size = size * 0.8, time = time or 2.5, color = Color3.fromHex("1b1430"), glow = 0.2 })
	fx:mark("crack", { at = at, size = size, time = (time or 2.5) * 0.6, color = VIOLET, glow = 2.2 })
end

local function hit(fx: Fx)
	local at = Paint.where(fx.target) or fx.at
	burstAt(fx, at, math.clamp((fx.data.damage or 12) / 16, 0.6, 1.3))
	fx:voice("hit", { at = at, volume = 0.6 })
end

-- The jump from mark to mark.
local function arc(fx: Fx)
	local from = Paint.where(fx.data.from) or fx.at
	local to = Paint.where(fx.target) or fx.at
	zap(fx, from, to, 0.45, 1)
	burstAt(fx, to, 0.6)
	fx:voice("hit", { at = to, volume = 0.4, pitch = 1.25 })
end

-- Sky Axe -------------------------------------------------------------------------------------------------------------------------------------------

-- Two round bits on a dark haft. The haft is returned; everything rides it.
local function hatchet(fx: Fx, at: Vector3, size: number): BasePart?
	local haft = fx:solid({
		cf = CFrame.new(at),
		size = Vector3.new(0.26, 3.8, 0.26) * size,
		color = Color3.fromHex("3b2a24"),
		material = M.Wood,
		rise = 0.01,
	})
	if haft then
		for _, side in { -1, 1 } do
			fx:solid({
				on = haft,
				cf = CFrame.new(side * 0.62 * size, 1.35 * size, 0) * CFrame.Angles(math.pi / 2, 0, 0),
				size = Vector3.new(1.5, 0.2, 1.5) * size,
				column = true,
				color = STEEL,
				material = M.Metal,
				rise = 0.01,
			})
			fx:solid({
				on = haft,
				cf = CFrame.new(side * 0.78 * size, 1.35 * size, 0) * CFrame.Angles(math.pi / 2, 0, 0),
				size = Vector3.new(1.62, 0.09, 1.62) * size,
				column = true,
				color = WHITE,
				material = M.Neon,
				alpha = 0.25,
				rise = 0.01,
			})
		end
	end
	return haft
end

Lightning["Sky Axe"] = {
	cast = function(fx)
		spark(fx, nil, 0.8)
		fx:after(math.max(fx.time - 0.12, 0), function()
			zap(fx, fx:hand() + UP * 14 + near(2), fx:hand() + UP * 2, 0.4)
		end)
	end,
	axe = function(fx)
		local axe = hatchet(fx, fx.at, 1.5)
		local way = CFrame.lookAlong(Vector3.zero, (fx.dir * FLAT).Unit)
		fx:each(nil, function(_, _, age)
			if axe and axe.Parent then
				axe.CFrame = CFrame.new(fx.part.Position)
					* way
					* CFrame.Angles(-age * 17, 0, 0)
					* CFrame.Angles(0, math.pi / 2, 0)
			end
			return nil
		end)
		fx:ribbon(function()
			return fx.part.Position
		end, { time = 1.2, width = 0.8, life = 0.16, color = PALE, tail = VIOLET, strip = "energy" })
		fx:sound("dash", { volume = 0.5 })
	end,
	axeEnd = silent,
	bite = function(fx)
		local at = Paint.ground(fx.at)
		sky(fx, at + UP, 1, 2)
		burstAt(fx, at + UP, 1.2)
		scar(fx, at, 11, 5)
		fx:shatter({ at = at, amount = 6, size = 0.55, speed = 22, material = M.Slate })
		fx:shake(0.3, at)
		fx:voice("big", { at = at, volume = 0.6, pitch = 1.1 })
	end,
	planted = function(fx)
		local at = Paint.ground(fx.at)
		local axe = hatchet(fx, at + UP * 1.9, 2.1)
		if axe then
			-- Head down in the ground, haft leaning.
			axe.CFrame = CFrame.new(at + UP * 2) * CFrame.Angles(0, 0.6, 0) * CFrame.Angles(math.rad(156), 0, 0)
		end
		local top = at + UP * 4.4
		-- Sparks climb the haft, one at a time.
		fx:every(0.36, nil, function(i)
			if not fx.alive then
				return
			end
			local step = i % 3
			local low = at + UP * (0.8 + step * 1.4)
			fx:bolt(
				low + near(0.4),
				low + UP * 1.7 + near(0.6),
				{ width = 0.34, color = WHITE, time = 0.14, forks = 1 }
			)
			if step == 2 then
				star(fx, top, 2.6, 0.12)
			end
		end)
		-- How far it reaches.
		fx:flat(
			"ringBroken",
			{ at = at + UP * 0.12, size = 11, from = 0.6, color = VIOLET, alpha = 0.4, spin = 5, glow = 1.4 }
		)
		fx:hum(nil, 0.7)
		fx:onEnd(function(how)
			burstAt(fx, top, if how == "break" then 1 else 0.6)
			if how == "break" then
				fx:shatter({ at = top, amount = 5, size = 0.4, speed = 16, color = STEEL, material = M.Metal })
				fx:sound("guard_break", { at = top, volume = 0.4 })
			end
		end)
	end,
}

-- Bolts and strikes ------------------------------------------------------------------------------------------------------------------------------------

Lightning["Forked Finger"] = {
	cast = function(fx)
		star(fx, fx:hand(), 2.4, 0.08)
	end,
	bolt = function(fx)
		local from = Paint.where(fx.data.from) or fx:hand()
		local tip = fx:hand() + fx.dir * 0.8
		zap(fx, if (tip - from).Magnitude < 6 then tip else from, fx.at, 1.7, 2)
		-- The fork: two short prongs that miss.
		local start = if (tip - from).Magnitude < 6 then tip else from
		local way = fx.at - start
		local side = way:Cross(UP)
		if side.Magnitude > 0.1 then
			for i = -1, 1, 2 do
				local root = start:Lerp(fx.at, 0.4 + i * 0.12)
				zap(fx, root, root + way * 0.35 + side.Unit * i * way.Magnitude * 0.16 + UP * 0.5, 0.6)
			end
		end
		star(fx, tip, 4, 0.09)
		burstAt(fx, fx.at, 1.3)
		fx:voice("cast", { pitch = 1.3, volume = 0.9 })
	end,
}

Lightning["Straight Line"] = {
	cast = function(fx)
		local feet = Paint.ground(fx.at)
		star(fx, feet + UP * 0.4, 2, 0.1)
		fx:mark("crack", { at = feet, size = 5, time = 1, color = VIOLET, glow = 2 })
	end,
	line = function(fx)
		local from, to = Paint.where(fx.data.from) or fx.at, fx.at
		local way = (to - from) * FLAT
		way = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis -- blocked at once: no way at all
		-- The body is still there for a moment: the light has not left yet.
		fx:ghost({
			of = fx.caster,
			at = CFrame.lookAlong(from, way),
			time = 0.7,
			color = WHITE,
			alpha = 0.1,
			material = M.Neon,
		})
		zap(fx, from, to, 0.9, 1)
		zap(fx, from - UP * 1.6, to - UP * 1.6, 0.35)
		streak(fx, from + UP * 0.6, to + UP * 0.6, 0.5)
		for i = 1, 3 do
			fx:after(0.08 + i * 0.03, function()
				fx:mark("crack", { at = from:Lerp(to, i / 4), size = 3.4, time = 0.9, color = VIOLET, glow = 1.8 })
			end)
		end
		fx:voice("cast", { pitch = 0.85 })
		fx:sound("dash", { volume = 0.4 })
	end,
	arrive = function(fx)
		local at = Paint.where(fx.caster) or fx.at
		fx:flat("ringBroken", { at = at - UP * 2.7, size = 9, from = 0.3, time = 0.25, color = PALE, glow = 2 })
		star(fx, at - UP * 2.4, 3, 0.1)
		fx:aura({ target = fx.caster, time = 0.25, color = VIOLET, edge = WHITE, fill = 0.5 })
		fx:lens(6, 0.05)
	end,
}

-- The beads sit on the punching arm; the fifth one lets them all go.
Lightning["Fifth Spark"] = {
	cast = function(fx)
		fx:sound("dash", { volume = 0.3, pitch = 1.4 })
	end,
	punch = function(fx)
		local at = fx:hand(0) + fx.dir * 1.6
		fx:flat(
			"speedLines",
			{ at = at, dir = fx.dir, size = 2.6, time = 0.1, color = PALE, glow = 1.6, double = true }
		)
	end,
	bead = function(fx)
		local n = fx.data.amount or 1
		burstAt(fx, fx.at, 0.4 + n * 0.08)
		fx:voice("hit", { at = fx.at, volume = 0.35, pitch = 0.9 + n * 0.12 })
		fx:sound("tick", { volume = 0.3, pitch = 1 + n * 0.15 })
		local arm = fx.caster:FindFirstChild("Right Arm")
		if arm and arm:IsA("BasePart") then
			for i = 1, n do
				local offset = Vector3.new(0, 0.9 - i * 0.42, 0)
				local bead = fx:flat("star", {
					on = arm,
					offset = offset,
					face = true,
					size = 1.5,
					from = 1.6,
					time = 0.3,
					color = WHITE,
					glow = 3,
				})
				if bead and i > 1 then
					fx:bolt(bead, arm.Position, { width = 0.1, color = PALE, time = 0.1, forks = 0 })
				end
			end
		end
		fx:freeze(0.025)
	end,
	leap = function(fx)
		star(fx, fx.at, 5, 0.12)
		fx:ring({ at = fx.at, dir = fx.dir, from = 0.6, to = 5, time = 0.2, color = PALE, thick = 0.25 })
		fx:voice("big", { volume = 0.6, pitch = 1.3 })
		fx:shake(0.3)
		fx:freeze(0.05)
	end,
}

-- Lightning Rod ------------------------------------------------------------------------------------------------------------------------------------------

Lightning["Lightning Rod"] = {
	cast = function(fx)
		fx:mark("crack", { at = fx.at, size = 6, time = 0.9, color = VIOLET, glow = 1.6 })
		fx:sound("stomp", { volume = 0.4 })
	end,
	rod = function(fx)
		local function fist(): Vector3
			return fx:hand() + UP * 0.6
		end
		-- Thin feelers reach up from the fist and find nothing yet.
		fx:beam(fist, function()
			return fist() + UP * 11
		end, { width = 1.3, color = VIOLET, strip = "lightning", flow = 3, alpha = 0.1, time = fx.time })
		fx:every(0.12, 8, function(i)
			if fx.alive then
				fx:bolt(fist, fist() + round(i, 5, 4) + UP * 6, { width = 0.45, color = PALE, time = 0.16, forks = 0 })
			end
		end)
		fx:flat("ringThin", {
			on = fx.caster,
			offset = UP * -2.7,
			size = 36,
			from = 1.05,
			color = VIOLET,
			alpha = 0.55,
			spin = -30,
		})
		fx:voice("cast", { pitch = 0.75, volume = 0.6 })
	end,
	drawn = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		zap(fx, from, function()
			return fx:hand() + UP * 0.6
		end, 1.3, 1)
		star(fx, fx:hand() + UP * 0.6, 7)
		fx:sound("guard_hit", { volume = 0.4 })
	end,
	stored = function(fx)
		-- Down the arm and into the chest.
		local arm = fx.caster:FindFirstChild("Right Arm")
		if arm and arm:IsA("BasePart") then
			for i = 1, 3 do
				fx:after(i * 0.05, function()
					fx:bolt(
						fx:hand(),
						fx.caster:GetPivot().Position + near(0.6),
						{ width = 0.6, color = WHITE, time = 0.2, forks = 1 }
					)
				end)
			end
		end
		fx:aura({ target = fx.caster, time = 0.4, color = VIOLET, edge = WHITE, fill = 0.4 })
		fx:voice("big", { volume = 0.5, pitch = 1.3 })
		fx:sound("ready", { volume = 0.4 })
	end,
	loaded = function(fx)
		crawl(fx, function()
			return fx:hand()
		end, 0.8, 0.22, 0.2)
	end,
}

-- Traps and wanderers ------------------------------------------------------------------------------------------------------------------------------------

local function pin(fx: Fx, at: Vector3)
	fx:solid({
		cf = CFrame.new(at + UP * 0.7),
		size = Vector3.new(0.14, 1.6, 0.14),
		column = true,
		color = STEEL,
		material = M.Metal,
	})
	fx:flat("star", { at = at + UP * 1.6, face = true, size = 0.8, color = PALE, glow = 2, bob = 0.05 })
end

Lightning["Humming Line"] = {
	cast = function(fx)
		spark(fx, nil, 1.3)
	end,
	wire = function(fx)
		local a, b = fx.at + UP * 1.5, fx.to + UP * 1.5
		pin(fx, fx.at)
		pin(fx, fx.to)
		streak(fx, a, b, 0.3)
		fx:after(0.4, function()
			if fx.alive then
				-- Hard to see, on purpose.
				fx:beam(a, b, { width = 0.07, color = PALE, strip = "thread", alpha = 0.55, sag = 0.12, taper = false })
			end
		end)
		fx:every(1.3, nil, function()
			if fx.alive then
				local at = a:Lerp(b, rng:NextNumber(0.1, 0.9))
				star(fx, at, 0.7, 0.1)
			end
		end)
		fx:sound("trap_set", { at = a, volume = 0.4, pitch = 1.3 })
		fx:hum(nil, 0.5)
		fx:onEnd(function(how)
			if how == "go" then
				zap(fx, a, b, 1.1, 2)
				zap(fx, a + UP * 0.8, b - UP * 0.8, 0.5, 1)
				star(fx, a, 3)
				star(fx, b, 3)
				fx:voice("big", { at = (a + b) / 2, volume = 0.7, pitch = 1.2 })
				fx:sound("trap_go", { at = a, volume = 0.4 })
			else
				fx:sound("snap", { at = a, volume = 0.3 })
			end
		end)
	end,
}

Lightning["Wandering Lamp"] = {
	cast = function(fx)
		-- The hands wind the light up like thread on a spool.
		fx:each(fx.time, function(k)
			if rng:NextNumber() < 0.35 then
				local mid = fx:hand(0) + fx.dir * 0.8
				fx:bolt(
					mid + near(0.9),
					mid + near(0.9),
					{ width = 0.12 + 0.14 * k, color = PALE, time = 0.09, forks = 0 }
				)
			end
			return nil
		end)
		fx:voice("cast", { pitch = 0.7, volume = 0.5 })
	end,
	lamp = function(fx)
		follow(fx)
		local part: BasePart = fx.part
		local heart =
			fx:flat("glow", { on = part, face = true, size = 5.6, color = VIOLET, glow = 1.8, bob = 0.5, alpha = 0.05 })
		if heart then
			fx:flat(
				"cloud",
				{ on = heart, face = true, size = 4.8, color = DEEP, spin = 160, glow = 1.8, alpha = 0.25 }
			)
			fx:flat(
				"ringBroken",
				{ on = heart, face = true, size = 5.4, color = WHITE, spin = -260, glow = 2.4, alpha = 0.15 }
			)
			crawl(fx, heart, 2.8, 0.13, 0.28)
			fx:light({ on = heart, range = 8, color = VIOLET, power = 0.6 })
		end
		fx:stream("mote", { on = part, rate = 7, area = 1, color = PALE, scale = 0.6 })
		fx:hum(nil, 0.8)
	end,
	burst = function(fx)
		for i = 1, 6 do
			zap(fx, fx.at, fx.at + round(i, 6, fx.radius * 0.8, 0.1) + UP * rng:NextNumber(-2, 4), 0.6)
		end
		burstAt(fx, fx.at, 2)
		fx:ring({
			at = Paint.ground(fx.at) + UP * 0.3,
			from = 1,
			to = fx.radius,
			time = 0.25,
			color = PALE,
			thick = 0.2,
		})
		scar(fx, fx.at, 12)
		fx:light({ at = fx.at, range = 24, time = 0.3, color = PALE })
		fx:voice("big", { volume = 0.9 })
		fx:shake(0.35, fx.at)
	end,
}

Lightning["Late Hand"] = {
	cast = function(fx)
		star(fx, fx:hand(), 1.6, 0.1)
		fx:sound("snap", { volume = 0.5 })
	end,
	stutter = function(fx)
		local target = fx.target
		if not target then
			return
		end
		local at = Paint.where(target) or fx.at
		zap(fx, fx:hand(), at + UP, 0.8)
		-- A clock face that ticks forward and falls back.
		local ticks = math.floor(fx.time / 0.18)
		fx:every(0.18, ticks, function(i)
			local now = Paint.where(target)
			if now then
				local turn = if i % 3 == 0 then -30 else i * 30
				local a = math.rad(turn)
				local side = Vector3.new(math.cos(a), math.sin(a), 0)
				local cf = CFrame.lookAt(now, now + (now - fx.caster:GetPivot().Position) * FLAT)
				local tip = cf:PointToWorldSpace(side * 3.6)
				fx:bolt(
					cf.Position,
					tip,
					{ width = 0.6, color = WHITE, time = 0.17, forks = 0, flicker = false, sway = 0.15 }
				)
				star(fx, tip, 2.4, 0.12)
				fx:sound("tick", { at = now, volume = 0.35, pitch = if i % 3 == 0 then 0.8 else 1.2 })
				if i % 3 == 0 then
					fx:ghost({ of = target, time = 0.3, color = VIOLET, alpha = 0.45, drift = near(3) * FLAT })
				end
			end
		end)
		fx:flat(
			"ringThin",
			{ on = target, face = true, size = 8.6, from = 1.3, time = fx.time, color = VIOLET, glow = 1.8 }
		)
		fx:figure("clock", {
			on = target,
			offset = UP * 6.4,
			face = true,
			size = 4.6,
			time = fx.time,
			color = VIOLET,
			glow = 2,
		})
	end,
}

Lightning["Lodestone Call"] = {
	cast = function(fx)
		local a, b = function()
			return fx:hand(nil)
		end, function()
			return fx:hand(-1)
		end
		fx:bolt(a, b, { width = 0.6, color = WHITE, time = fx.time, forks = 0, sway = 0.7 })
		fx:after(fx.time, function()
			star(fx, fx:hand(0), 7, 0.12)
			fx:sound("clap", { volume = 0.5 })
			fx:voice("cast", { pitch = 0.7 })
		end)
	end,
	thread = function(fx)
		local from: Paint.Place = fx.target or fx.data.from or fx.at
		local to = fx.at
		-- Taut like a wire: hums first, then goes white.
		fx:beam(
			from,
			to,
			{ width = 1.1, color = VIOLET, strip = "thread", time = 0.8, wave = 0.5, taper = false, grow = 0.12 }
		)
		fx:every(0.11, 4, function(i)
			fx:bolt(from, to, { width = 0.26 * i, color = PALE, time = 0.1, forks = 0, sway = 1.6 - i * 0.35 })
		end)
	end,
	clash = function(fx)
		fx:gather({ at = fx.at, radius = 7, time = 0.28, color = PALE })
		fx:after(0.3, function()
			burstAt(fx, fx.at, 2)
			fx:flat(
				"ringDouble",
				{ at = Paint.ground(fx.at) + UP * 0.2, size = 17, time = 0.3, color = VIOLET, glow = 2 }
			)
			scar(fx, fx.at, 10)
			fx:sound("clap", { at = fx.at, volume = 0.7, pitch = 0.7 })
			fx:voice("big", { at = fx.at, volume = 0.6 })
			fx:shake(0.35, fx.at)
		end)
	end,
}

-- Summons --------------------------------------------------------------------------------------------------------------------------------------------------

-- Three hooked lines, the way a cat leaves them.
local function clawed(fx: Fx, at: Vector3, normal: Vector3, size: number, time: number)
	fx:flat(
		"markCrack",
		{ at = at, dir = normal, size = size * 1.5, from = 0.9, time = time, color = DEEP, glow = 1.4, double = true }
	)
	local across = if math.abs(normal.Y) > 0.7 then Vector3.xAxis else normal:Cross(UP).Unit
	local down = normal:Cross(across).Unit
	for i = -1, 1 do
		local top = at + across * i * 0.75 * size * 0.5 + down * size * 0.7 + normal * 0.15
		local low = at + across * (i * 0.75 + 0.35) * size * 0.5 - down * size * 0.7 + normal * 0.15
		fx:beam(top, low, { width = 0.8, color = VIOLET, strip = "ray", time = time, grow = 0.05 })
	end
end

Lightning["Clawed Visitor"] = {
	cast = function(fx)
		spark(fx, -1, 0.7)
	end,
	wake = function(fx)
		fx:mark("crack", { at = fx.at, size = 9, time = 1.6, color = VIOLET, glow = 2.4 })
		fx:shatter({ at = fx.at, amount = 5, size = 0.4, speed = 16 })
		fx:sound("stomp", { volume = 0.5 })
		fx:voice("big", { volume = 0.5, pitch = 1.4 })
	end,
	pounce = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		local to = fx.at
		local time = math.max(fx.time, 0.1)
		local way = to - from
		-- Up and over, never a straight line: the beast jumps.
		local function path(k: number): Vector3
			return from:Lerp(to, k) + UP * math.sin(k * math.pi) * math.min(way.Magnitude * 0.12, 3)
		end
		local right = way:Dot(workspace.CurrentCamera.CFrame.RightVector) > 0
		local body =
			fx:solid({ cf = CFrame.new(from), size = Vector3.one * 0.1, alpha = 1, time = time + 0.1, rise = 0.01 })
		if body then
			fx:figure("manyBeast", {
				on = body,
				face = true,
				size = 9.5,
				from = 0.8,
				time = time + 0.05,
				fadeIn = 0.02,
				fadeOut = 0.08,
				color = VIOLET,
				glow = 2.2,
				mirror = not right,
			})
			fx:each(time, function(k)
				body.CFrame = CFrame.new(path(k))
				return nil
			end)
			crawl(fx, body, 1.8, 0.05, 0.25)
		end
		fx:ribbon(path, { time = time, width = 1.7, life = 0.22, strip = "lightning", color = VIOLET, tail = DEEP })
		fx:after(time, function()
			fx:figure("manyBeast", {
				at = to,
				face = true,
				size = 6,
				from = 1,
				time = 0.26,
				fadeIn = 0.01,
				color = VIOLET,
				glow = 1.6,
				alpha = 0.4,
				mirror = not right,
			})
			fx:puff("streak", { at = to, amount = 6, color = WHITE, scale = 0.6 })
		end)
		fx:voice("hit", { at = to, volume = 0.4, pitch = rng:NextNumber(0.8, 1.1) })
	end,
	claws = function(fx)
		local wall: Vector3 = UP
		for i = 1, 8 do
			local way = round(i, 8, 1)
			if workspace:Raycast(fx.at, way * 2.4) then
				wall = -way
				break
			end
		end
		clawed(fx, fx.at - wall * 1.1, wall, 2.6, 7.5)
	end,
	gone = function(fx)
		zap(fx, fx.at, fx.at + UP * 40, 0.8, 1)
		fx:sound("vanish", { volume = 0.5 })
	end,
}

Lightning["Three of Me"] = {
	cast = function(fx)
		fx:sound("dash", { volume = 0.4 })
	end,
	split = function(fx)
		local cf = fx.caster:GetPivot()
		for i, side in { -6, 0, 6 } do
			fx:after(0.09 * (i - 1), function()
				local at = cf * CFrame.new(side, 0, 0)
				fx:ghost({ of = fx.caster, at = at, time = 0.26, color = PALE, alpha = 0.45, material = M.Neon })
				star(fx, at.Position + UP, 3, 0.09)
				fx:voice("cast", { pitch = 0.9 + i * 0.2, volume = 0.5 })
			end)
		end
		zap(fx, (cf * CFrame.new(-6, 0, 0)).Position, (cf * CFrame.new(6, 0, 0)).Position, 0.5)
	end,
	copy = function(fx)
		follow(fx)
		-- Drawn again and again from the living body, so it moves as you move; it flickers and has no shadow.
		fx:every(0.09, nil, function(i)
			if fx.alive then
				local _, turn = fx.caster:GetPivot():ToOrientation()
				fx:ghost({
					of = fx.caster,
					at = CFrame.new(Paint.ground(fx.part.Position) + UP * 3) * CFrame.Angles(0, turn, 0),
					time = 0.17,
					real = true,
					alpha = if i % 9 == 0 then 0.6 else 0.12,
				})
			end
		end)
		crawl(fx, fx.part, 2, 0.5)
		fx:onEnd(function(how)
			burstAt(fx, fx.part.Position, if how == "break" then 1.4 else 0.7)
			fx:sound("vanish", { at = fx.part.Position, volume = 0.4 })
		end)
	end,
}

-- Defence --------------------------------------------------------------------------------------------------------------------------------------------------

Lightning["Quick Skin"] = {
	cast = function(fx)
		fx:puff("streak", { at = fx.at, amount = 10, color = PALE, scale = 0.5, speed = { 12, 22 } })
		fx:voice("cast", { pitch = 1.4, volume = 0.5 })
	end,
	bristle = function(fx)
		-- Hair and edges stand on end: short hard lines straight out of the body.
		fx:every(0.14, nil, function()
			local root = fx.caster.PrimaryPart
			if fx.alive and root then
				for _ = 1, 3 do
					local out = near(1).Unit
					local a = root.Position + out * Vector3.new(1, 2, 0.8)
					fx:beam(
						a,
						a + out * 2.8,
						{ width = 0.9, color = VIOLET, time = 0.24, strip = "lightning", grow = 0.02 }
					)
				end
			end
		end)
		fx:aura({ target = fx.caster, time = 0.4, color = VIOLET, edge = WHITE, fill = 0.5 })
		-- Two cords of charge run up the body, so the skin reads as live from afar.
		for i = 0, 1 do
			fx:spiral({
				on = fx.caster,
				from = 2.6,
				to = 1.8,
				up = 6,
				turns = 2,
				phase = i / 2,
				time = 0.5,
				width = 1.1,
				color = if i == 0 then VIOLET else PALE,
				strip = "lightning",
			})
		end
	end,
	jerk = function(fx)
		for i = 0, 2 do
			fx:ghost({
				of = fx.caster,
				at = fx.caster:GetPivot() + fx.dir * i * 2,
				time = 0.3 + i * 0.12,
				color = VIOLET,
				alpha = 0.55 - i * 0.18,
				material = M.Neon,
			})
		end
		zap(fx, fx.at, fx.at + fx.dir * 6, 1.1)
		fx:sound("dash", { volume = 0.5, pitch = 1.4 })
		fx:sound("counter", { volume = 0.3 })
	end,
}

Lightning["Iron Birdcage"] = {
	cast = function(fx)
		fx:mark("runes", { at = fx.at, size = 12, time = 0.9, color = VIOLET, glow = 1.6 })
		spark(fx, 0, 0.7)
	end,
	cage = function(fx)
		local r = fx.radius
		local bars = 6
		local function top(): Vector3
			return Paint.ground(fx.part.Position) + UP * 10.5
		end
		for i = 1, bars do
			local out = round(i, bars, r)
			fx:after(i * 0.035, function()
				if fx.alive then
					fx:beam(top, function()
						return Paint.ground(fx.part.Position) + out
					end, {
						width = 0.24,
						color = VIOLET,
						strip = "energy",
						sag = -3.4,
						taper = false,
						grow = 0.12,
						flow = 1.5,
					})
				end
			end)
		end
		fx:flat("ringBroken", {
			on = fx.part,
			offset = UP * (0.2 - (fx.part.Position.Y - Paint.ground(fx.part.Position).Y)),
			size = r * 2.1,
			color = VIOLET,
			alpha = 0.55,
			spin = 14,
		})
		fx:every(0.5, nil, function(i)
			if fx.alive then
				local base = Paint.ground(fx.part.Position)
				fx:bolt(
					base + round(i, bars, r) + UP * 5,
					base + round(i, bars, r),
					{ width = 0.2, color = WHITE, time = 0.1, forks = 0 }
				)
			end
		end)
		fx:sound("guard_up", { volume = 0.6 })
		fx:hum(nil, 0.6)
		fx:onEnd(function()
			fx:sound("vanish", { volume = 0.4 })
		end)
	end,
	earthed = function(fx)
		local middle = Paint.where(fx.data.from) or fx.at
		local out = (fx.at - middle) * FLAT
		local foot = Paint.ground(middle + (if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis) * 9)
		zap(fx, fx.at, foot, 0.6, 1)
		burstAt(fx, fx.at, 0.8)
		fx:mark("crack", { at = foot, size = 4, time = 1, color = VIOLET, glow = 2 })
		fx:sound("guard_hit", { at = fx.at, volume = 0.5 })
	end,
}

-- Zones ------------------------------------------------------------------------------------------------------------------------------------------------------

local function beat(fx: Fx, size: number)
	local at = Paint.ground(fx.at) + UP * 0.35
	for i = 0, 1 do
		fx:after(i * 0.07, function()
			fx:ring({
				at = at + UP * i,
				from = 2,
				to = fx.radius * (1 - 0.25 * i),
				time = 0.28,
				color = if i == 0 then WHITE else VIOLET,
				thick = 0.22,
			})
		end)
	end
	for i = 1, 5 do
		local out = round(i, 5, 1, size * 0.13)
		zap(fx, at + out * 3, at + out * fx.radius * 0.85, 0.32 * size)
	end
	fx:puff("dust", { at = at, amount = 8, area = 3, speed = { 14, 24 }, spread = 180 })
	fx:sound("stomp", { volume = 0.6, pitch = 0.75 })
	fx:voice(if size > 1.2 then "big" else "hit", { volume = 0.7, pitch = 0.7 })
	fx:shake(0.18 * size, fx.at)
end

Lightning["Back Drums"] = {
	cast = function(fx)
		-- A ring of small drums hangs behind the shoulders for three beats.
		local cf = fx.caster:GetPivot()
		for i = 1, 5 do
			local a = math.pi * (i - 0.5) / 5
			local place = cf:VectorToWorldSpace(Vector3.new(math.cos(a) * 3.2, 0.8 + math.sin(a) * 2.8, 1.7))
			fx:figure("drum", {
				on = fx.caster,
				offset = place,
				face = true,
				size = 1.7,
				from = 0.6,
				time = 1.35,
				color = PALE,
				glow = 1.8,
			})
			if i < 5 then
				local b = math.pi * (i + 0.5) / 5
				local next_ = cf:VectorToWorldSpace(Vector3.new(math.cos(b) * 3.2, 0.8 + math.sin(b) * 2.8, 1.7))
				fx:after(0.05 * i, function()
					local middle = Paint.where(fx.caster) or fx.at
					fx:bolt(middle + place, middle + next_, { width = 0.2, color = VIOLET, time = 0.3, forks = 0 })
				end)
			end
		end
	end,
	beat = function(fx)
		beat(fx, 1)
	end,
	lastbeat = function(fx)
		beat(fx, 1.6)
		sky(fx, Paint.ground(fx.at + fx.caster:GetPivot().LookVector * 9), 0.7)
		fx:crater({ radius = 6, amount = 7, time = 2 })
	end,
}

Lightning["Appointed Hour"] = {
	cast = function(fx)
		zap(fx, fx:hand() + UP * 0.4, fx:hand() + UP * 22, 0.25)
		fx:voice("cast", { pitch = 0.6, volume = 0.5 })
	end,
	hour = function(fx)
		local at = Paint.ground(fx.at) + UP * 0.2
		-- A clock on the ground: the outer ring closes in, and the hand makes one round.
		fx:flat(
			"ringThin",
			{ at = at, size = fx.radius * 2, from = 1, time = 2, color = VIOLET, glow = 2, fadeOut = 0.05 }
		)
		local dot = fx:solid({ cf = CFrame.new(at), size = Vector3.one * 0.1, alpha = 1, time = 2, rise = 0.01 })
		fx:flat("glow", { at = at + UP * 0.1, size = 3, from = 0.4, time = 2, color = WHITE, glow = 2 })
		if dot then
			fx:beam(at, dot, { width = 0.5, color = PALE, strip = "ray", time = 1.95, taper = false })
			fx:each(1.95, function(k)
				local a = k * math.pi * 2 - math.pi / 2
				dot.CFrame = CFrame.new(at + Vector3.new(math.cos(a), 0, math.sin(a)) * fx.radius * 0.94)
				return nil
			end)
		end
		for i = 0, 3 do
			fx:after(i * 0.48, function()
				fx:ring({
					at = at,
					from = fx.radius * 1.05,
					to = 1.2,
					time = 0.45,
					color = PALE,
					thick = 0.12,
					alpha = { 0.3, 0.5, 1 },
				})
				fx:sound("tick", { at = at, volume = 0.5, pitch = 0.8 + i * 0.12 })
			end)
		end
		fx:sound("rumble", { at = at + UP * 30, volume = 0.5 })
	end,
	strike = function(fx)
		local at = Paint.ground(fx.at)
		-- The pillar is silent; the thunder follows.
		fx:pillar({ at = at, tall = 60, width = 7, time = 0.3, color = WHITE, strip = "energy" })
		sky(fx, at, 2.6, 3)
		sky(fx, at + round(1, 3, 3), 1.2, 1)
		star(fx, at + UP * 1.5, 12, 0.14)
		fx:light({ at = at + UP * 4, range = 40, time = 0.4, color = PALE, power = 3 })
		fx:impact()
		fx:after(0.1, function()
			fx:ring({ at = at + UP * 0.4, from = 2, to = 20, time = 0.35, color = PALE, thick = 0.3 })
			for i = 1, 6 do
				zap(fx, at + UP * 0.4, at + round(i, 6, fx.radius * 1.1, 0.07) + UP * 0.4, 0.55)
			end
			scar(fx, at, 21, 4)
			fx:crater({ at = at, radius = 6, amount = 10, time = 3 })
			fx:puff("smoke", { at = at + UP, amount = 9, area = 4, color = Color3.fromHex("4b4560") })
			fx:puff("streak", { at = at + UP, amount = 18, color = WHITE, speed = { 30, 55 }, dir = UP, spread = 75 })
			fx:voice("big", { at = at, volume = 1, pitch = 0.8 })
			fx:shake(0.6, at)
		end)
	end,
}

-- Support --------------------------------------------------------------------------------------------------------------------------------------------------

Lightning["Heart Restart"] = {
	cast = function(fx)
		fx:every(0.07, 4, function()
			fx:bolt(fx:hand(nil), fx:hand(-1), { width = 0.18, color = PALE, time = 0.07, forks = 0, sway = 0.4 })
		end)
		fx:voice("cast", { pitch = 1.5, volume = 0.4 })
	end,
	restart = function(fx)
		local target = fx.target or fx.caster
		local function chest(): Vector3
			return (Paint.where(target) or fx.at) + UP * 0.6
		end
		-- One thump, a pause, and the line starts again.
		local function thump(size: number)
			fx:figure("heart", {
				on = target,
				offset = UP * 5.6,
				face = true,
				size = 5.6 * size,
				from = 1.5,
				time = 0.6,
				fadeIn = 0.02,
				color = VIOLET,
				glow = 2.4,
			})
			fx:ring({ at = chest(), dir = fx.dir, from = 0.8, to = 7 * size, time = 0.24, color = PALE, thick = 0.4 })
			fx:aura({ target = target, time = 0.22, color = PALE, edge = WHITE, fill = 0.35 })
			fx:sound("heartbeat", { at = chest(), volume = 0.7 })
		end
		thump(1.1)
		zap(fx, chest() - fx.dir * 1.6, chest(), 0.4, 1)
		fx:after(0.34, function()
			thump(0.8)
			fx:sound("heal", { at = chest(), volume = 0.4 })
			local across = workspace.CurrentCamera.CFrame.RightVector
			local base = chest() + UP * 5
			local points = { 0, 0, 0.35, 0, -0.5, 1.7, -0.9, 0.2, 0, 0 }
			fx:ribbon(function(k)
				local spot = math.clamp(k * 9, 0, 8.999)
				local i = math.floor(spot)
				local y = points[i + 1] + (points[i + 2] - points[i + 1]) * (spot - i)
				return base + across * (k - 0.5) * 9 + UP * y * 1.4
			end, { time = 0.35, width = 0.8, life = 0.6, color = WHITE, tail = VIOLET })
		end)
		fx:puff("mote", { at = chest(), amount = 12, area = 1.6, color = PALE, dir = UP })
	end,
}

Lightning["Jumper Cord"] = {
	cast = function(fx)
		fx:sound("dash", { volume = 0.5 })
	end,
	cord = function(fx)
		local a, b = fx.data.a, fx.data.b
		fx:beam(
			a,
			b,
			{ width = 0.8, color = Color3.fromHex("2c2350"), strip = "rope", sag = 2.4, taper = false, grow = 0.2 }
		)
		fx:beam(a, b, {
			width = 0.9,
			color = VIOLET,
			strip = "energy",
			sag = 2.4,
			wave = 0.4,
			taper = false,
			grow = 0.2,
			flow = 2,
		})
		-- The harder both run, the wilder it crackles.
		fx:every(0.2, nil, function(i)
			local from, to = Paint.where(a), Paint.where(b)
			if not (fx.alive and from and to) then
				return
			end
			local root = fx.caster.PrimaryPart
			local speed = if root then (root.AssemblyLinearVelocity * FLAT).Magnitude else 0
			if i % 3 == 0 or speed > 8 then
				local k = (i * 0.17) % 1
				local at = from:Lerp(to, k) - UP * 2.4 * math.sin(k * math.pi)
				fx:bolt(at, at + near(0.8 + speed * 0.07), { width = 0.45, color = WHITE, time = 0.14, forks = 0 })
			end
		end)
		fx:voice("cast", { pitch = 0.8 })
		fx:sound("buff", { volume = 0.4 })
		fx:onEnd(function(how)
			local from, to = Paint.where(a), Paint.where(b)
			if how == "break" and from and to then
				burstAt(fx, from:Lerp(to, 0.5), 0.9)
				fx:sound("snap", { at = from, volume = 0.5 })
			end
		end)
	end,
	loop = function(fx)
		-- Nobody to tie to: the cord goes round yourself.
		fx:every(0.45, nil, function(i)
			if fx.alive then
				fx:spiral({
					on = fx.caster,
					from = 2.9,
					to = 2.9,
					up = 1.4,
					turns = 0.8,
					phase = i * 0.3,
					time = 0.3,
					width = 0.9,
					strip = "energy",
					color = VIOLET,
					tail = DEEP,
				})
			end
		end)
		fx:sound("buff", { volume = 0.4 })
	end,
}

Lightning["Prickling Air"] = {
	cast = function(fx)
		fx:after(fx.time * 0.8, function()
			star(fx, fx:hand() + UP * 0.6, 5, 0.14)
			fx:sound("chime_soft", { volume = 0.3, pitch = 1.4 })
		end)
	end,
	ripple = function(fx)
		local at = Paint.ground(fx.at) + UP * 0.4
		fx:ring({ at = at, from = 1, to = fx.radius, time = 0.5, color = VIOLET, thick = 0.6 })
		fx:after(0.06, function()
			fx:ring({ at = at + UP * 2.4, from = 1, to = fx.radius * 0.95, time = 0.5, color = DEEP, thick = 0.35 })
		end)
		-- The grass stands up where it passes.
		for i = 1, 10 do
			local out = round(i, 10, 1)
			fx:after(0.08 + (i % 3) * 0.08, function()
				local spot = Paint.ground(at + out * (8 + (i % 3) * 8))
				fx:bolt(spot, spot + UP * 4.5, { width = 0.5, color = WHITE, time = 0.24, forks = 0, sway = 0.3 })
			end)
		end
		fx:voice("cast", { pitch = 1.2 })
	end,
	outline = function(fx)
		local target = fx.target
		if not target then
			return
		end
		-- Drawn through walls for the one who asked; that is the whole point of it.
		local line = Instance.new("Highlight")
		line.Adornee = target
		line.FillColor, line.OutlineColor = VIOLET, WHITE
		line.FillTransparency = 0.6
		line.DepthMode = if fx.mine then Enum.HighlightDepthMode.AlwaysOnTop else Enum.HighlightDepthMode.Occluded
		line.Parent = target
		fx:each(fx.time, function(k, _, age)
			line.OutlineTransparency = (if (age * 9) % 1 < 0.2 then 0.6 else 0.05) + k * k * 0.4
			return nil
		end, function()
			line:Destroy()
		end)
		star(fx, (Paint.where(target) or fx.at) + UP * 3, 5, 0.16)
		fx:sound("tick", { at = Paint.where(target), volume = 0.3, pitch = 1.5 })
	end,
}

-- The two great ones ---------------------------------------------------------------------------------------------------------------------------------------

Lightning["Thunderbird's Mantle"] = {
	cast = function(fx)
		fx:flat("cloud", {
			at = fx.at + UP * 26,
			size = 42,
			from = 0.5,
			time = 2.4,
			color = Color3.fromHex("39335c"),
			glow = 0.5,
			alpha = 0.35,
			spin = 14,
			double = true,
			fadeIn = 0.3,
			fadeOut = 1,
		})
		fx:gather({ at = fx.at + UP, radius = 6, time = fx.time, color = PALE })
		fx:sound("wing", { volume = 0.6, pitch = 0.8 })
	end,
	unfold = function(fx)
		local root = Paint.where(fx.caster) or fx.at
		sky(fx, root + UP * 5, 1.6, 2)
		fx:ring({
			at = Paint.ground(root) + UP * 0.3,
			from = 2,
			to = fx.radius * 1.4,
			time = 0.3,
			color = PALE,
			thick = 0.24,
		})
		fx:flutter("feather", {
			at = root + UP * 2,
			amount = 12,
			size = 0.9,
			speed = 16,
			up = 8,
			fall = 9,
			color = PALE,
			glow = 2,
			time = 1.1,
		})
		scar(fx, root, 13)
		fx:voice("big", { volume = 0.9 })
		fx:shake(0.4, root)
		fx:lens(8, 0.12)
	end,
	wings = function(fx)
		local function feather(side: number, i: number): () -> Vector3?
			return function()
				local pivot = fx.caster:GetPivot()
				local flap = math.sin(os.clock() * 5) * (0.5 + i * 0.5)
				return (pivot * CFrame.new(side * (3.4 + i * 1.5), 5.4 - i * 2.3 + flap, 2.2 + i * 0.5)).Position
			end
		end
		for _, side in { -1, 1 } do
			local function shoulder(): Vector3?
				return (fx.caster:GetPivot() * CFrame.new(side * 0.5, 0.9, 0.7)).Position
			end
			for i = 0, 2 do
				fx:beam(shoulder, feather(side, i), {
					width = 1.5 - i * 0.25,
					color = if i == 1 then WHITE else VIOLET,
					strip = "lightning",
					sag = -1.1,
					flow = 3,
					grow = 0.2,
					alpha = 0.1,
				})
			end
			fx:every(0.36, nil, function(i)
				if fx.alive then
					fx:bolt(shoulder, feather(side, i % 3), { width = 0.3, color = WHITE, time = 0.12, forks = 1 })
				end
			end)
		end
		fx:light({ on = fx.caster, range = 9, color = VIOLET })
		fx:hum(nil, 0.7)
		fx:onEnd(function()
			fx:flutter(
				"feather",
				{ at = Paint.where(fx.caster) or fx.at, amount = 9, size = 0.8, speed = 9, color = VIOLET, glow = 1.6 }
			)
			fx:sound("wing", { volume = 0.4 })
		end)
	end,
	hop = function(fx)
		local to = fx.at + fx.dir * fx.radius
		zap(fx, fx.at, to, 0.8, 1)
		fx:ghost({ of = fx.caster, time = 0.4, color = WHITE, alpha = 0.25, material = M.Neon })
		fx:sound("dash", { volume = 0.4, pitch = 1.2 })
	end,
	clap = function(fx)
		fx:ring({
			at = Paint.ground(fx.at) + UP * 0.3,
			from = 1,
			to = fx.radius * 1.3,
			time = 0.22,
			color = PALE,
			thick = 0.2,
		})
		burstAt(fx, Paint.ground(fx.at) + UP, 1)
		fx:voice("hit", { volume = 0.7, pitch = 0.8 })
		fx:shake(0.15, fx.at)
	end,
	again = silent,
}

Lightning["Judge of Thunder"] = {
	cast = function(fx)
		-- The world goes quiet, and each pump of the fist is one heavy knock.
		Cinema.hush(fx.caster, 2.6)
		fx:sigil({ on = fx.caster, offset = UP * -2.7, size = 13, time = 2.2, color = VIOLET, spin = 12 })
		for i = 0, 2 do
			fx:after(0.4 + 0.4 * i, function()
				local fist = fx:hand() + UP * 0.6
				star(fx, fist, 2 + i, 0.12)
				fx:ring({ at = fist, from = 0.5, to = 4 + i * 1.5, time = 0.3, color = PALE, thick = 0.12 })
				fx:sound("bell_low", { volume = 0.35, pitch = 0.8 + i * 0.1 })
			end)
		end
	end,
	visit = function(fx)
		local target = fx.target
		if not target then
			return
		end
		-- A thin line of light stands over the accused.
		fx:beam(function()
			local at = Paint.where(target)
			return at and at + UP * 60
		end, target, { width = 1.8, color = VIOLET, strip = "ray", time = fx.time, taper = false, grow = 0.05 })
		fx:flat("markRunes", {
			on = target,
			offset = UP * -2.7,
			size = 11,
			from = 1.4,
			time = fx.time,
			color = VIOLET,
			glow = 2.2,
			spin = 40,
		})
		fx:sound("bell_low", { at = Paint.where(target), volume = 0.4, pitch = 1.3 })
	end,
	sentence = function(fx)
		local at = Paint.ground(Paint.where(fx.target) or fx.at)
		sky(fx, at + UP, 1.9, 2)
		burstAt(fx, at + UP * 2, 2)
		fx:pillar({ at = at, tall = 40, width = 3.4, time = 0.6, color = VIOLET })
		scar(fx, at, 13, 3.5)
		fx:puff("streak", { at = at + UP, amount = 9, color = WHITE, speed = { 24, 44 }, dir = UP, spread = 70 })
	end,
	thunder = function(fx)
		fx:impact()
		fx:voice("big", { volume = 1, pitch = 0.7 })
		fx:sound("rumble", { volume = 0.6 })
		fx:shake(0.55)
	end,
}

for _, looks in Lightning do
	looks.hit = looks.hit or hit
	looks.arc = looks.arc or arc
	looks[""] = looks[""] or silent -- what the server does without a drawing; else the default of its shape shows
end

return Lightning
