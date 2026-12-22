--!strict
-- How each Blood ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Blood here is life as light: broad crimson ribbons of silk that drift, are drunk and given, in the time of a heartbeat.
-- Never wounds, never splatter.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx
type Look = (Fx) -> ()

local Blood: { [string]: { [string]: Look } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = math.pi * 2
local M = Enum.Material
local PALE = Color3.fromHex("ffb0a8")
local ROSE = Color3.fromHex("ff6b7d")
local WINE = Color3.fromHex("4a0a22")
local GOLD = Color3.fromHex("ffce6a")
local BRONZE = Color3.fromHex("b5763c")
local BEAT = 0.9 -- seconds of one heartbeat

-- Shared pieces -------------------------------------------------------------------------------------------------------------

-- How full the heart is at this moment, 0..1: two strokes, the second softer.
local function pump(age: number): number
	local k = (age % BEAT) / BEAT
	return math.max(math.exp(-((k - 0.1) / 0.07) ^ 2), 0.6 * math.exp(-((k - 0.33) / 0.08) ^ 2))
end

-- A silk ribbon that follows a path for as long as the look lives. path(age) -> place.
local function track(fx: Fx, path: (age: number) -> Vector3, width: number, life: number, o: { [string]: any }?)
	local born, last = os.clock(), path(0)
	local options: any = o or {}
	options.time = options.time or if fx.time > 0 then math.min(fx.time, 20) else 12
	options.width, options.life = width, life
	options.tail = options.tail or options.color or fx.c.main -- silk keeps its colour to the end
	options.strip = options.strip or "ribbon"
	options.core = false
	fx:ribbon(function()
		if fx.alive or not fx.lasting then
			last = path(os.clock() - born)
		end
		return last
	end, options)
end

-- Ribbons that burst out of a place and curl back over themselves.
local function unfurl(fx: Fx, at: Vector3, amount: number, reach: number, o: { [string]: any }?)
	local options: any = o or {}
	local turn = math.random() * TAU
	for i = 1, amount do
		local angle = turn + i / amount * TAU
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		-- Never out towards the camera: a ribbon there covers the view.
		if way:Dot(workspace.CurrentCamera.CFrame.LookVector) < -0.35 then
			way = -way
		end
		local side = way:Cross(UP)
		local high = reach * (0.3 + 0.4 * math.random())
		fx:ribbon(function(k)
			return at
				+ way * reach * math.sin(k * 2.1)
				+ side * reach * 0.45 * k * k
				+ UP * high * math.sin(k * math.pi * 0.9)
		end, {
			time = options.time or 0.34,
			width = options.width or 0.7 + reach * 0.08,
			life = options.life or 0.32,
			color = options.color,
			strip = "ribbon",
			ease = true,
			core = false,
		})
	end
end

-- One ribbon that swims from a place into a body.
local function drunk(fx: Fx, from: Vector3, into: Paint.Place, width: number, time: number, color: Color3?)
	local side = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 7
	local last = from
	fx:ribbon(function(k)
		last = Paint.where(into) or last
		local ease = k * k * (3 - 2 * k)
		return from:Lerp(last, ease) + (side + UP * 3) * math.sin(k * math.pi) + side * 0.4 * math.sin(k * TAU)
	end, {
		time = time,
		width = width,
		life = 0.35,
		strip = "ribbon",
		color = color,
		tail = color or fx.c.main,
		core = false,
	})
end

-- A heartbeat drawn: a soft double ring.
local function thump(fx: Fx, at: Vector3, radius: number, color: Color3?)
	fx:ring({ at = at, from = 0.6, to = radius, time = 0.4, thick = 0.25, color = color })
	fx:after(0.2, function()
		fx:ring({ at = at, from = 0.4, to = radius * 0.7, time = 0.4, thick = 0.15, color = color or fx.c.accent })
	end)
end

-- A heart written in the air by one silk ribbon, again and again, one stroke per heartbeat.
local function heartLine(fx: Fx, on: Paint.Place, size: number, time: number?)
	for i = 0, 1 do
		track(fx, function(age)
			local a = (age / BEAT + i / 2) * TAU
			local camera = workspace.CurrentCamera
			local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
			local x = 16 * math.sin(a) ^ 3
			local y = 13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)
			return (Paint.where(on) or fx.at) + (right * x + UP * y) * size / 32
		end, size * 0.2, BEAT * 0.42, { time = time, color = if i == 0 then nil else GOLD })
	end
end

-- Something of light in the hand that throbs twice, before the cast.
local function handBeat(fx: Fx, side: number?)
	for i = 0, 1 do
		fx:after(i * 0.13, function()
			fx:puff("glow", { at = fx:hand(side), amount = 1, scale = 0.45 + i * 0.2, color = ROSE })
		end)
	end
	fx:voice("cast")
end

-- A part that rides the look and may be moved about, for things that waddle or sway.
local function joint(fx: Fx, move: (age: number) -> CFrame): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency, part.Size = 1, Vector3.one * 0.2
	part.CFrame = fx.part.CFrame
	part.Parent = fx.part
	fx:each(nil, function(_, _, age): boolean?
		part.CFrame = fx.part.CFrame * move(age)
		return nil
	end)
	return part
end

-- What every Blood ability can show ----------------------------------------------------------------------------------------------

local shared: { [string]: Look } = {
	cast = function(fx)
		handBeat(fx)
	end,

	-- Lost life floating in the air: a broad loop of silk, going round itself. It waits to be drunk.
	ribbon = function(fx)
		local size = math.clamp(0.8 + (fx.data.amount or 8) * 0.05, 1, 2.2)
		local from, at = Paint.where(fx.data.from) or fx.at, fx.at
		local phase = math.random() * TAU
		track(fx, function(age)
			local open = math.min(1, age / 0.5)
			local a = phase + age * 3.1
			local loop = Vector3.new(math.cos(a), 0.45 * math.sin(a * 2), math.sin(a)) * size
			return from:Lerp(at, open) + UP * 1.4 * math.sin(open * math.pi) + loop * open
		end, 1.25 * size, 0.85)
		fx:flat("glow", { size = size * 2.4, face = true, color = ROSE, glow = 1.2, alpha = 0.85, bob = 0.2 })
		fx:onEnd(function(how)
			if how == nil then
				fx:puff("mote", { at = at, amount = 6, scale = 0.6 })
			end
		end)
	end,

	drink = function(fx)
		local target = fx.target or fx.caster
		drunk(fx, Paint.where(fx.data.from) or fx.at, target, math.clamp((fx.data.amount or 6) * 0.1, 0.7, 1.6), 0.4)
		fx:after(0.38, function()
			fx:puff("glow", { at = Paint.where(target), amount = 1, scale = 1.3, color = ROSE })
			fx:sound("heal", { volume = 0.4, at = Paint.where(target) })
		end)
	end,

	drip = function(fx)
		local target = fx.target or fx.caster
		drunk(fx, Paint.where(fx.data.from) or fx.at, target, 0.45, 0.38, ROSE)
	end,

	paid = function(fx)
		local at = Paint.where(fx.caster) or fx.at
		fx:aura({ target = fx.caster, time = 0.25, fill = 0.7 })
		thump(fx, at, 2.6)
	end,

	nothing = function(fx)
		local at = fx:hand()
		fx:puff("mote", { at = at, amount = 5, scale = 0.5 })
		fx:figure("heart", { at = at + UP, size = 2.6, time = 0.5, color = ROSE, glow = 1.2 }) -- it beats once, alone
		fx:sound("denied", { volume = 0.6, at = at })
	end,

	hit = function(fx)
		fx:puff("glow", { amount = 1, scale = 1.2, color = PALE })
		fx:puff("streak", { amount = 6, scale = 0.7, dir = fx.dir, color = ROSE })
		unfurl(fx, fx.at, 2, 2.2, { time = 0.22 })
		fx:voice("hit", { volume = 0.6 })
	end,

	heal = function(fx)
		fx:spiral({
			on = fx.target,
			from = 1.9,
			to = 1.3,
			up = 3,
			turns = 1,
			time = 0.5,
			width = 0.5,
			strip = "ribbon",
			color = ROSE,
		})
		fx:puff("mote", { amount = 6, scale = 0.6, dir = UP, spread = 30 })
		fx:sound("heal", { volume = 0.6 })
	end,
}

-- 1 Pulse Lance -----------------------------------------------------------------------------------------------------------------

Blood["Pulse Lance"] = {
	cast = function(fx)
		-- The spear forms in the hand and throbs twice before it goes.
		local born = os.clock()
		for i, share in { 1, 0.45 } do
			local function tip(way: number): () -> Vector3
				return function()
					local grown = math.min(1, (os.clock() - born) / 0.25)
					return fx:hand() + fx.dir * way * 4.2 * grown * share
				end
			end
			fx:beam(tip(-0.7), tip(1), {
				width = if i == 1 then 1 else 0.4,
				time = 0.4,
				color = if i == 1 then fx.c.main else GOLD,
				strip = "ribbon",
			})
		end
		for i = 0, 1 do
			fx:after(0.1 + i * 0.18, function()
				fx:ring({ at = fx:hand(), from = 0.3, to = 1.8 + i, time = 0.22, dir = fx.dir, thick = 0.15 })
				fx:sound("heartbeat", { volume = 0.7, pitch = 1 + i * 0.15 })
			end)
		end
	end,
	lance = function(fx)
		local part = fx.part
		local function along(gap: number): () -> Vector3
			return function()
				return part.Position + fx.dir * gap
			end
		end
		fx:beam(along(-6.5), along(3.5), { width = 1.7, color = fx.c.main, strip = "ribbon", grow = 0.01, flow = 3 })
		fx:beam(along(-3.5), along(3), { width = 0.6, color = GOLD, grow = 0.01 })
		fx:flat("glow", { on = part, face = true, size = 4, glow = 2.2, alpha = 0.3, from = 1 })
		local side = fx.dir:Cross(UP)
		track(fx, function(age)
			local a = age * 26
			return part.Position - fx.dir * 3 + side * math.cos(a) * 0.9 + UP * math.sin(a) * 0.9
		end, 0.8, 0.35)
		fx:light({ on = part, range = 12 })
		fx:voice("cast", { pitch = 1.2 })
	end,
	lanceEnd = function(fx)
		if fx.target then
			-- Straight through: the ribbon opens behind the target.
			local way = fx.dir
			fx:puff("glow", { amount = 1, scale = 2.4, color = PALE })
			fx:puff("streak", { amount = 14, scale = 1.1, dir = way, spread = 22, color = GOLD })
			fx:ring({ from = 0.5, to = 4.4, time = 0.28, dir = way, thick = 0.2, color = fx.c.core })
			unfurl(fx, fx.at + way, 4, 4.5)
			fx:shake(0.25, fx.at)
			fx:voice("hit")
			fx:sound("heartbeat", { volume = 0.8, at = fx.at })
		else
			fx:puff("mote", { amount = 8, scale = 0.7 })
		end
	end,
	hit = function() end, -- lanceEnd draws it
}

-- 2 Gift Ribbon --------------------------------------------------------------------------------------------------------------------

Blood["Gift Ribbon"] = {
	gift = function(fx)
		local part, side = fx.part, fx.dir:Cross(UP)
		for i = 0, 1 do
			track(fx, function(age)
				local a = age * 6.5 + i * math.pi
				return part.Position + side * math.sin(a) * 1.6 + UP * math.cos(a * 0.5) * 0.8
			end, 2.6 - i * 0.8, 0.9, { color = if i == 0 then ROSE else fx.c.main })
		end
		fx:stream("mote", { on = part, rate = 10, scale = 0.6, color = GOLD })
	end,
	giftEnd = function(fx)
		if fx.target then
			-- The bow is tied: a heart opens on the friend.
			fx:figure(
				"heart",
				{ on = fx.target, offset = UP * 1.2, size = 5, time = 0.7, from = 0.3, color = ROSE, glow = 1.6 }
			)
			for i = 0, 1 do
				fx:spiral({
					on = fx.target,
					from = 2.4,
					to = 1.6,
					up = 3.4,
					phase = i / 2,
					turns = 1.2,
					time = 0.6,
					width = 1.5,
					core = false,
					life = 0.4,
					strip = "ribbon",
					color = if i == 0 then ROSE else fx.c.main,
				})
			end
			fx:aura({ target = fx.target, time = 0.5, color = ROSE, fill = 0.75 })
			fx:sound("heal")
		else
			unfurl(fx, fx.at, 5, 4, { color = ROSE })
		end
	end,
}

-- 3 Homeward Rush ---------------------------------------------------------------------------------------------------------------

Blood["Homeward Rush"] = {
	line = function(fx)
		local to = fx.data.to
		fx:beam(fx.caster, to, { width = 1, time = 0.4, color = ROSE, grow = 0.12 })
		fx:ring({ at = to, from = 5, to = 0.6, time = 0.34, thick = 0.2 })
		fx:sound("heartbeat", { volume = 0.7 })
	end,
	rush = function(fx)
		fx:rush({ time = fx.time, color = ROSE, ghosts = 3, width = 3 })
		local side = fx.dir:Cross(UP)
		for i = -1, 1, 2 do
			fx:ribbon(function(k)
				local at = Paint.where(fx.caster) or fx.at
				return at + side * i * (1.6 - k) + UP * math.sin(k * 9 + i) * 0.7
			end, { time = math.max(fx.time, 0.2), width = 1.8, life = 0.5, strip = "ribbon", core = false })
		end
		fx:after(fx.time, function()
			local at = Paint.where(fx.caster) or fx.at
			unfurl(fx, at, 5, 5)
			thump(fx, at, 5)
		end)
		fx:lines(0.25)
		fx:sound("dash")
	end,
}

-- 4 Listening Palm ---------------------------------------------------------------------------------------------------------------

Blood["Listening Palm"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(), radius = 4, time = 0.25 })
		-- An open palm of light, laid on the air to listen.
		fx:figure("hand", {
			at = fx:hand() + fx.dir * 3 + UP * 1.5,
			size = 5,
			time = 0.8,
			from = 0.5,
			color = fx.c.main,
			glow = 1.6,
		})
	end,
	listen = function(fx)
		-- Slow rings over the ground, one with every beat.
		fx:every(BEAT, 4, function()
			local at = Paint.where(fx.caster) or fx.at
			local floor = Paint.ground(at) + UP * 0.25
			fx:ring({ at = floor + UP * 0.3, from = 1, to = 12, time = 0.7, color = ROSE, thick = 0.12 })
			for i = 0, 1 do
				fx:after(i * 0.2, function()
					fx:flat("ringSoft", {
						at = floor,
						size = fx.radius * (2 - i * 0.7),
						from = 0.02,
						time = 1.5,
						fadeIn = 1.3,
						fadeOut = 0.7,
						color = if i == 0 then fx.c.main else ROSE,
						glow = 2.6,
						alpha = 0.15,
					})
					fx:sound("heartbeat", { volume = 0.9 - i * 0.25, pitch = 0.9 + i * 0.08 })
				end)
			end
		end)
	end,
	heard = function(fx)
		local hurt = fx.data.power or 0
		-- A heart seen through the chest; the more hurt, the brighter.
		fx:figure("heart", {
			on = fx.target,
			offset = UP * 0.4,
			size = 2.6 + hurt * 1.4,
			time = 0.7,
			from = 1.5,
			glow = 1.4 + hurt * 2,
			color = fx.c.main:Lerp(GOLD, hurt * 0.5),
		})
		if fx.data.first then
			fx:aura({ target = fx.target, time = 0.8, fill = 0.8, line = 0 })
			fx:sound("chime_soft", { volume = 0.4 })
		end
	end,
}

-- 5 Red Leash ------------------------------------------------------------------------------------------------------------------------

Blood["Red Leash"] = {
	reach = function(fx)
		fx:beam(fx:hand(), fx.data.to, { width = 0.7, time = 0.3, strip = "ribbon", wave = 1.5 })
		fx:voice("cast", { volume = 0.6 })
	end,
	snare = function(fx)
		for i = 0, 1 do
			fx:spiral({
				on = fx.target,
				from = 2.8,
				to = 1.3,
				up = 1.4 - i * 2.4,
				phase = i / 2,
				turns = 1.4,
				time = 0.28,
				width = 0.9,
				life = 0.4,
				strip = "ribbon",
			})
		end
		fx:puff("glow", { amount = 1, scale = 1.6, color = PALE })
		fx:voice("hit")
	end,
	leash = function(fx)
		local a, b = fx.data.a, fx.data.b
		fx:beam(a, b, { width = 1.3, strip = "ribbon", sag = 0.5, flow = -2 })
		-- With every heartbeat one bright knot of life runs home along it.
		fx:every(BEAT / 2, nil, function(i)
			fx:ribbon(function(k)
				local p, q = Paint.where(b) or fx.at, Paint.where(a) or fx.at
				return p:Lerp(q, k * k) - UP * 0.5 * math.sin(k * math.pi)
			end, { time = 0.36, width = 1.1, life = 0.14, color = GOLD })
			if i % 2 == 1 then
				fx:sound("heartbeat", { volume = 0.6 })
			end
		end)
		fx:onEnd(function(how)
			if how then
				unfurl(fx, fx.at, 3, 3)
				fx:sound("snap", { volume = 0.6 })
			end
		end)
	end,
}

-- 6 Rose Armour -------------------------------------------------------------------------------------------------------------------

Blood["Rose Armour"] = {
	rose = function(fx)
		-- Rows of petals close round the body from the feet up. The back stays open, marked by one gold leaf.
		local part = fx.part
		for row = 0, 2 do
			for i = -1, 1 do
				local a = i * 1.15 + (row % 2) * 0.35
				fx:solid({
					on = part,
					cf = CFrame.Angles(0, a, 0)
						* CFrame.new(0, -1.6 + row * 1.5, -2.1 + row * 0.1)
						* CFrame.Angles(0.35, 0, math.pi / 4),
					size = Vector3.new(1.25, 1.25, 0.1),
					color = if (i + row) % 2 == 0 then fx.c.main else ROSE,
					material = M.ForceField,
					rise = 0.2 + row * 0.12,
				})
			end
		end
		-- One great rose opens in front, then folds on to the body.
		for i = 1, 6 do
			fx:after(i * 0.03, function()
				local a = i / 6 * TAU
				fx:flat("petal", {
					at = fx.at
						+ fx.dir * 3
						+ UP * (1.5 + math.cos(a) * 1.9)
						+ workspace.CurrentCamera.CFrame.RightVector * math.sin(a) * 1.9,
					face = true,
					size = 3.6,
					turn = -math.deg(a),
					from = 0.3,
					time = 0.6,
					color = if i % 2 == 0 then fx.c.main else ROSE,
					glow = 1.4,
				})
			end)
		end
		fx:each(nil, function(): boolean?
			local root = fx.caster:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				part.CFrame = root.CFrame
			end
			return nil
		end)
		track(fx, function(age)
			-- the leaf in the gap
			local a = age * 4
			return (part.CFrame * CFrame.new(math.sin(a) * 0.35, 0.6 + math.sin(a * 2) * 0.5, 1.5)).Position
		end, 0.35, 0.35, { color = GOLD, bright = 1.2 })
		fx:flutter(
			"petal",
			{ amount = 14, area = 4.5, inward = true, speed = 5, up = 3, time = 0.6, size = 1.2, color = ROSE }
		)
		fx:sound("guard_up")
		fx:onEnd(function()
			fx:flutter("petal", { at = fx.at, amount = 12, size = 0.8, speed = 9, up = 4, fall = 5 })
			fx:sound("guard_break", { volume = 0.4 })
		end)
	end,
}

-- 7 Seed Vial ------------------------------------------------------------------------------------------------------------------------

Blood["Seed Vial"] = {
	seed = function(fx)
		local floor = Paint.ground(fx.at)
		-- A closed bud, faint enough to miss.
		for i = 0, 3 do
			fx:solid({
				cf = CFrame.new(floor + UP * 0.6)
					* CFrame.Angles(0, i * math.pi / 2, 0)
					* CFrame.new(0, 0, -0.2)
					* CFrame.Angles(-0.18, 0, 0),
				size = Vector3.new(0.5, 1.1, 0.14),
				color = if i % 2 == 0 then fx.c.deep else fx.c.main,
				material = M.Fabric,
				alpha = 0.25,
				rise = 0.6,
			})
		end
		fx:flat("glow", { at = floor + UP * 0.15, size = 3.4, color = fx.c.main, glow = 1.2, alpha = 0.5 })
		-- A heartbeat goes down into it, then it lies still.
		drunk(fx, fx:hand(), floor + UP * 0.6, 1.3, 0.4)
		fx:after(0.4, function()
			thump(fx, floor + UP * 0.4, 4)
			unfurl(fx, floor + UP * 0.4, 4, 2.6)
		end)
		fx:sound("trap_set", { volume = 0.6 })
	end,
	bloom = function(fx)
		-- Eight broad petals of silk roll open over the ground.
		local floor = Paint.ground(fx.at) + UP * 0.4
		for i = 1, 8 do
			local a = i / 8 * TAU
			local way = Vector3.new(math.cos(a), 0, math.sin(a))
			local side = way:Cross(UP)
			fx:ribbon(function(k)
				local bend = math.sin(k * math.pi)
				return floor
					+ way * fx.radius * 1.1 * math.sin(k * 2.4)
					+ side * bend * 1.8
					+ UP * bend * (2.5 + i % 2 * 1.5)
			end, {
				time = 0.4,
				width = 2.4,
				life = 0.6,
				strip = "ribbon",
				color = if i % 2 == 0 then ROSE else fx.c.main,
				ease = true,
			})
		end
		fx:puff("glow", { at = floor + UP * 2, amount = 1, scale = 4, color = PALE })
		fx:puff("streak", { at = floor + UP, amount = 16, scale = 1.1, dir = UP, spread = 70, color = GOLD })
		fx:flat("ringSoft", { at = floor, size = fx.radius * 2.6, from = 0.1, time = 0.5, glow = 2 })
		fx:flutter("petal", { at = floor + UP * 2, amount = 14, speed = 12, up = 9, fall = 6, size = 0.8 })
		fx:shake(0.3, fx.at)
		fx:sound("trap_go")
		fx:voice("hit")
	end,
}

-- 8 Donor Spring ------------------------------------------------------------------------------------------------------------------

Blood["Donor Spring"] = {
	pour = function(fx)
		drunk(fx, fx:hand(0), fx.data.to, 1.8, 0.45)
		thump(fx, Paint.where(fx.caster) or fx.at, 2.4)
	end,
	spring = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:flat("markRipple", { at = floor + UP * 0.12, size = r * 2, glow = 1.5, alpha = 0.25, spin = 12 })
		fx:flat("ringThin", { at = floor + UP * 0.16, size = r * 2, glow = 1.6, alpha = 0.3 })
		-- Three streams stand up in the middle and fall over outwards, swelling with the pulse.
		for i = 0, 2 do
			track(fx, function(age)
				local k = (age * 1.15 + i / 3) % 1
				local a = i / 3 * TAU + math.floor(age * 1.15 + i / 3) * 1.1
				local way = Vector3.new(math.cos(a), 0, math.sin(a))
				local high = 7 + pump(age) * 1.5
				return floor
					+ way * r * 0.75 * k
					+ UP * math.max(0.2, high * math.sin(math.min(1, k * 1.15) * math.pi) ^ 0.7)
			end, 2.2, 0.6, { color = if i == 1 then ROSE else fx.c.main })
		end
		fx:stream("mote", {
			on = fx.part,
			rate = 14,
			area = r * 0.8,
			height = 6,
			offset = CFrame.new(0, 5, 0),
			color = GOLD,
			scale = 0.6,
		})
		heartLine(fx, floor + UP * 9, 4)
		fx:light({ on = fx.part, range = 16, power = 0.8 })
		fx:hum(nil, 0.4)
	end,
}

-- 9 Thirsting Blade ------------------------------------------------------------------------------------------------------------------------------

Blood["Thirsting Blade"] = {
	thirst = function(fx)
		-- The next blow is thirsty: silk winds round the weapon hand and quivers.
		track(fx, function(age)
			local a = age * 15
			local r = 0.7 + 0.3 * pump(age)
			return fx:hand() + Vector3.new(math.cos(a) * r, math.sin(a * 0.4) * 1.2, math.sin(a) * r)
		end, 0.6, 0.3)
		fx:stream("glow", { on = fx.caster, rate = 2, scale = 0.6 })
		fx:sound("buff", { volume = 0.7 })
		fx:hum(nil, 0.35)
	end,
	bite = function(fx)
		-- Two ribbons close from above and below, like a mouth, and everything runs back to the drinker.
		local side = fx.dir:Cross(UP)
		for i = -1, 1, 2 do
			for j = -1, 1 do
				fx:ribbon(function(k)
					return fx.at
						+ side * (j * 2.2 + math.sin(k * 3) * 0.5)
						+ UP * i * 4.2 * (1 - k * k)
						- fx.dir * (1 - k) * 2
				end, {
					time = 0.13,
					width = 1.1,
					life = 0.25,
					strip = "ribbon",
					color = if j == 0 then GOLD else nil,
				})
			end
		end
		fx:after(0.12, function()
			fx:strike({ at = fx.at, size = 2, dir = fx.dir, puff = "mote", sound = "blood_big" })
			fx:freeze(0.06)
			for _ = 1, 3 do
				drunk(fx, fx.at, fx.caster, 0.8, 0.45)
			end
		end)
	end,
}

-- 10 Second Beat ----------------------------------------------------------------------------------------------------------------

Blood["Second Beat"] = {
	ring = function(fx)
		local root = fx.caster
		fx:flat(
			"ringDouble",
			{ on = root, size = 7, from = 1, dir = fx.dir, double = true, spin = 90, alpha = 0.2, glow = 1.6 }
		)
		fx:flat("glow", { on = root, face = true, size = 5, alpha = 0.6 })
		fx:figure("heart", { on = root, offset = UP * 5.2, size = 3.6, from = 0.4, color = fx.c.main, glow = 1.6 })
		fx:gather({ at = Paint.where(root), radius = 5, time = 0.5 })
		fx:sound("heartbeat", { volume = 1 })
		fx:sound("guard_up", { volume = 0.5 })
	end,
	beat = function(fx)
		-- The second stroke: everything the ring held goes out at once.
		thump(fx, fx.at, 10)
		fx:dome({ at = fx.at - UP * 2, from = 1, to = 8, time = 0.35 })
		fx:puff("glow", { amount = 1, scale = 2.6, color = PALE })
		fx:puff("streak", { amount = 18, scale = 1.1, color = GOLD })
		unfurl(fx, fx.at, 6, 7)
		fx:shake(0.35, fx.at)
		fx:sound("counter")
		fx:voice("big", { volume = 0.8 })
	end,
}

-- 11 Shared Heart ----------------------------------------------------------------------------------------------------------------

Blood["Shared Heart"] = {
	braid = function(fx)
		local a, b = fx.data.a, fx.data.b
		-- Two strands wound round each other between two hearts that beat as one.
		for i = 0, 1 do
			fx:beam(function()
				return a()
			end, function()
				return b()
			end, {
				width = 1.5,
				strip = "ribbon",
				sag = 0.6,
				wave = if i == 0 then 0.7 else -0.7,
				color = if i == 0 then fx.c.main else GOLD,
				grow = 0.35,
			})
		end
		for _, tip in { a, b } do
			heartLine(fx, function()
				return (Paint.where(tip) or fx.at) + UP * 4.6
			end, 2.6, BEAT * 3)
		end
		fx:every(BEAT, nil, function()
			for _, tip in { a, b } do
				local at = Paint.where(tip)
				if at then
					fx:puff("glow", { at = at, amount = 1, scale = 1.1 })
					fx:ring({ at = at, from = 0.8, to = 2.4, time = 0.4, thick = 0.15 })
				end
			end
			fx:sound("heartbeat", { volume = 0.45 })
		end)
		fx:sound("buff")
	end,
}

-- 12 Little Drop --------------------------------------------------------------------------------------------------------------------

Blood["Little Drop"] = {
	drop = function(fx)
		-- A round little beast: clear skin with a warm heart in it, two feet, big eyes, a curl on its head.
		local size = fx.radius
		local body = joint(fx, function(age)
			local step = age * 9
			return CFrame.new(0, math.abs(math.sin(step)) * 0.35 - 0.2, 0) * CFrame.Angles(0, 0, math.sin(step) * 0.2)
		end)
		fx:solid({
			on = body,
			round = true,
			size = Vector3.one * size,
			color = fx.c.main,
			material = M.Glass,
			alpha = 0.25,
		})
		fx:solid({ on = body, round = true, size = Vector3.one * size * 0.5, color = ROSE, material = M.Neon })
		for i = -1, 1, 2 do
			fx:solid({
				on = body,
				cf = CFrame.new(i * size * 0.2, size * 0.14, -size * 0.42),
				round = true,
				size = Vector3.one * size * 0.24,
				color = PALE,
				material = M.SmoothPlastic,
			})
			fx:solid({
				on = body,
				cf = CFrame.new(i * size * 0.2, size * 0.14, -size * 0.51),
				round = true,
				size = Vector3.one * size * 0.12,
				color = WINE,
				material = M.SmoothPlastic,
			})
			local foot = joint(fx, function(age)
				local step = math.sin(age * 9 + (if i > 0 then math.pi else 0))
				return CFrame.new(i * size * 0.24, -size * 0.5 + math.max(0, step) * 0.35, -step * 0.4)
			end)
			fx:solid({
				on = foot,
				round = true,
				size = Vector3.one * size * 0.3,
				color = fx.c.deep,
				material = M.SmoothPlastic,
			})
		end
		track(fx, function(age)
			local a = age * 5
			return (body.CFrame * CFrame.new(math.sin(a) * 0.35, size * 0.65 + math.cos(a) * 0.3, 0)).Position
		end, 0.45, 0.35, { color = GOLD })
		fx:sound("summon", { volume = 0.5, pitch = 1.3 })
		fx:onEnd(function()
			unfurl(fx, fx.at, 4, 2.8)
			fx:sound("splash_small", { at = fx.at })
		end)
	end,
	gulp = function(fx)
		fx:gather({ radius = 3.5, time = 0.25 })
		fx:puff("mote", { amount = 6, scale = 0.7, color = GOLD })
		fx:sound("splash_small", { volume = 0.5, pitch = 1.4 })
	end,
}

-- 13 Red Promise ---------------------------------------------------------------------------------------------------------------------

Blood["Red Promise"] = {
	tie = function(fx)
		local to = fx.data.to
		for i = -1, 1, 2 do
			fx:beam(fx.caster, to, {
				width = 1,
				time = 0.7,
				strip = "ribbon",
				sag = i * 2.4,
				grow = 0.25,
				color = if i > 0 then GOLD else nil,
			})
		end
		fx:after(0.3, function()
			local p, q = Paint.where(fx.caster), Paint.where(to)
			if p and q then
				heartLine(fx, (p + q) / 2 + UP * 1.5, 3.6, 0.9)
			end
			fx:sound("snap", { volume = 0.7 })
			fx:sound("bell_low", { volume = 0.5 })
		end)
	end,
	promise = function(fx)
		heartLine(fx, function()
			local at = Paint.where(fx.target)
			return if at then at + UP * 4.4 else nil
		end, 1.7)
		fx:every(BEAT, nil, function()
			fx:sound("heartbeat", { volume = 0.3 })
		end)
		fx:onEnd(function()
			fx:puff("mote", { at = fx.at + UP * 4.4, amount = 8, scale = 0.7 })
		end)
	end,
}

-- 14 Ribbon Mill --------------------------------------------------------------------------------------------------------------------------

local wide: { [Model]: number } = {} -- how wide each mill is now

Blood["Ribbon Mill"] = {
	mill = function(fx)
		-- Low wheel of silk; the sails are gold at the tips and it widens when it is fed.
		wide[fx.caster] = fx.radius
		local root = fx.part
		for i = 0, 3 do
			local gold = i % 2 == 1
			track(fx, function(age)
				local r = (wide[fx.caster] or fx.radius) * (if gold then 1 else 0.68)
				local a = -age * 7.5 + i / 4 * TAU
				return root.Position + Vector3.new(math.cos(a) * r, -1.7 + 0.35 * math.sin(a * 2), math.sin(a) * r)
			end, if gold then 0.7 else 2, 0.26, { flat = UP, color = if gold then GOLD else fx.c.main })
		end
		fx:every(0.42, nil, function()
			fx:sound("wing", { volume = 0.4, pitch = 0.85 })
		end)
		fx:hum(nil, 0.4)
		fx:onEnd(function()
			wide[fx.caster] = nil
		end)
	end,
	wider = function(fx)
		drunk(fx, Paint.where(fx.data.from) or fx.at, fx.caster, 1.2, 0.3)
		wide[fx.caster] = fx.radius
		fx:flat("ringSoft", {
			at = Paint.ground(Paint.where(fx.caster) or fx.at) + UP * 0.3,
			size = fx.radius * 2,
			from = 0.6,
			time = 0.4,
		})
	end,
}

-- 15 Fair Trade --------------------------------------------------------------------------------------------------------------------------------

Blood["Fair Trade"] = {
	arms = function(fx)
		for i = -1, 1, 2 do
			fx:slash({
				at = (Paint.where(fx.caster) or fx.at) - fx.dir * 0.8,
				radius = 2.9,
				arc = 90,
				tilt = i * 45,
				time = 0.14,
				width = 0.9,
				life = 0.4,
				strip = "ribbon",
			})
			fx:stream("glow", { on = fx.caster, rate = 5, scale = 0.8 })
		end
		fx:sound("guard_up")
	end,
	trade = function(fx)
		-- Two lives pass each other in the air, one bright and one dark, and change bodies.
		local a, b = fx.data.from, fx.data.to
		local first, last = Paint.where(a) or fx.at, Paint.where(b) or fx.at
		local side = (last - first):Cross(UP)
		side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
		for i = -1, 1, 2 do
			for j = 0, 1 do
				fx:ribbon(function(k)
					local p, q = Paint.where(a) or first, Paint.where(b) or last
					local share = if i > 0 then k else 1 - k
					return p:Lerp(q, share)
						+ side * i * (2.4 + j) * math.sin(k * math.pi)
						+ UP * math.sin(k * math.pi) * (1.5 + j)
				end, {
					time = 0.55,
					width = 1.8 - j,
					life = 0.45,
					strip = "ribbon",
					color = if i > 0 then GOLD else fx.c.deep,
				})
			end
		end
		fx:tint(fx.c.main, 0.25)
		fx:sound("counter")
		fx:sound("heartbeat")
		fx:after(0.5, function()
			fx:aura({ target = fx.caster, time = 0.5, color = GOLD, fill = 0.5 })
			fx:puff("glow", { at = Paint.where(b), amount = 1, scale = 2.4, color = GOLD })
			fx:puff("glow", { at = Paint.where(a), amount = 1, scale = 2, color = fx.c.main })
			fx:voice("big", { volume = 0.8 })
		end)
	end,
}

-- 16 Red Overdrive -----------------------------------------------------------------------------------------------------------------------------------

Blood["Red Overdrive"] = {
	overdrive = function(fx)
		local part = fx.part
		fx:aura({ target = fx.caster, fill = 0.88, line = 0.25, edge = fx.c.main, pulse = 1 / BEAT })
		thump(fx, fx.at, 7)
		-- Two long ribbons stream behind the shoulders.
		for i = -1, 1, 2 do
			track(fx, function(age)
				return (part.CFrame * CFrame.new(
					i * (1.1 + 0.2 * math.sin(age * 8)),
					1 + 0.25 * math.sin(age * 9 + i),
					0.9
				)).Position
			end, 0.8, 0.5)
		end
		fx:each(nil, function(): boolean?
			local root = fx.caster:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				part.CFrame = root.CFrame
			end
			return nil
		end)
		fx:every(BEAT / 1.5, nil, function()
			fx:sound("heartbeat", { volume = 0.75, pitch = 1.15 })
			fx:ring({ at = Paint.ground(fx.at) + UP * 0.2, from = 0.8, to = 3.6, time = 0.4, thick = 0.12 })
		end)
		fx:lens(-4, 0.1)
	end,
}

-- 17 Golden Apple -------------------------------------------------------------------------------------------------------------------------------

Blood["Golden Apple"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(0), radius = 3, time = 0.4 })
		fx:sound("heartbeat", { volume = 0.8 })
	end,
	apple = function(fx)
		local part = fx.part
		local fruit = joint(fx, function(age)
			return CFrame.new(0, 1.2 + math.sin(age * 5) * 0.4, 0) * CFrame.Angles(0, age * 3, 0.15)
		end)
		-- Two round halves and a stalk with one leaf make a fruit, not a ball.
		for i = -1, 1, 2 do
			fx:solid({
				on = fruit,
				cf = CFrame.new(i * 0.24, 0, 0),
				round = true,
				size = Vector3.one * 1.35,
				color = GOLD,
				material = M.SmoothPlastic,
			})
		end
		fx:solid({
			on = fruit,
			cf = CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, 0.3),
			size = Vector3.new(0.12, 0.6, 0.12),
			color = WINE,
			material = M.Wood,
		})
		fx:flat(
			"leaf",
			{ on = fruit, offset = UP * 1.1 + Vector3.xAxis * 0.4, face = true, size = 0.9, color = fx.c.main }
		)
		fx:flat("glow", { on = fruit, face = true, size = 5, color = GOLD, glow = 1.8, alpha = 0.45 })
		track(fx, function(age)
			local a = age * 11
			return part.Position + UP * 1.2 + Vector3.new(math.cos(a) * 1.4, math.sin(a * 0.7) * 0.6, math.sin(a) * 1.4)
		end, 0.7, 0.35)
		fx:stream("mote", { on = part, rate = 12, scale = 0.6, color = GOLD })
	end,
	golden = function(fx)
		fx:aura({ target = fx.target, color = GOLD, edge = GOLD, fill = 0.88, line = 0.3 })
		fx:spiral({
			on = fx.target,
			from = 2.6,
			to = 1.4,
			up = 4,
			turns = 1.6,
			time = 0.6,
			width = 0.8,
			strip = "ribbon",
			color = GOLD,
		})
		fx:puff("star", { at = fx.at, amount = 8, scale = 0.7, color = GOLD })
		fx:stream("mote", { on = fx.part, rate = 7, scale = 0.55, color = GOLD })
		fx:sound("buff")
		fx:sound("chime_soft", { volume = 0.6 })
	end,
}

-- 18 Every Drop Rises ----------------------------------------------------------------------------------------------------------------------------------

Blood["Every Drop Rises"] = {
	double = function(fx)
		-- You again, in ribbon light: it wears whatever pose you have.
		local part = fx.part
		fx:every(0.13, nil, function()
			fx:ghost({ of = fx.caster, at = part.CFrame, time = 0.24, color = fx.c.main, alpha = 0.3 })
		end)
		for i = 0, 1 do
			track(fx, function(age)
				local a = age * 7 + i * math.pi
				return part.Position + Vector3.new(math.cos(a) * 1.5, math.sin(age * 3 + i) * 2, math.sin(a) * 1.5)
			end, 0.6, 0.35, { color = if i == 0 then GOLD else ROSE })
		end
		unfurl(fx, fx.at, 4, 3)
		fx:sound("appear", { volume = 0.7 })
		fx:onEnd(function()
			unfurl(fx, fx.at, 4, 3.4)
			fx:sound("vanish", { volume = 0.6, at = fx.at })
		end)
	end,
	cut = function(fx)
		fx:slash({
			at = fx.data.at,
			radius = 4,
			arc = 130,
			tilt = math.random(-45, 45),
			width = 1.1,
			strip = "ribbon",
			back = math.random() < 0.5,
		})
		fx:sound("wing", { volume = 0.4 })
	end,
}

-- 19 Bronze Vein --------------------------------------------------------------------------------------------------------------------------------------

Blood["Bronze Vein"] = {
	stomp = function(fx)
		local r = fx.radius
		fx:crater({ radius = r * 0.6, amount = if r > 7 then 9 else 5, time = 1.3 })
		fx:flat(
			"ringSoft",
			{ at = Paint.ground(fx.at) + UP * 0.25, size = r * 2.5, from = 0.1, time = 0.45, glow = 1.8, color = GOLD }
		)
		fx:puff("smoke", { amount = 8, area = r * 0.5, scale = 1.2, color = BRONZE:Lerp(PALE, 0.4) })
		fx:shake(if r > 7 then 0.45 else 0.2, fx.at)
		fx:sound("stomp", { volume = if r > 7 then 1 else 0.6 })
	end,
	bronze = function(fx)
		local part = fx.part
		fx:aura({ target = fx.caster, color = GOLD, edge = fx.c.main, fill = 0.72, line = 0.15 })
		-- The giant stands up in light before the body follows.
		fx:figure(
			"giant",
			{ at = fx.at + fx.dir * 6 + UP * 5, size = 13, time = 0.9, from = 0.5, color = GOLD, glow = 1.3 }
		)
		fx:each(nil, function(): boolean?
			local root = fx.caster:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				part.CFrame = root.CFrame
			end
			return nil
		end)
		-- One vein, neck to heel, down the back: the only soft place.
		track(fx, function(age)
			local k = (age * 1.3) % 1
			return (part.CFrame * CFrame.new(-0.55 + math.sin(k * 7) * 0.16, 2 - k * 5.2, 0.95)).Position
		end, 0.7, 0.62, { bright = 5 })
		fx:every(BEAT, nil, function()
			fx:sound("heartbeat", { volume = 0.5, pitch = 0.8 })
		end)
		fx:sound("bell_low", { volume = 0.7 })
		fx:onEnd(function()
			fx:puff("smoke", { at = fx.at, amount = 8, scale = 1, color = BRONZE })
		end)
	end,
	heel = function(fx)
		local at = Paint.ground(Paint.where(fx.caster) or fx.at) + UP * 0.7
		fx:puff("glow", { at = at, amount = 1, scale = 2, color = PALE })
		unfurl(fx, at, 4, 3)
		fx:sound("guard_break")
	end,
}

-- 20 Great Tide ---------------------------------------------------------------------------------------------------------------------------------

local function across(fx: Fx): (Vector3, Vector3, number, number)
	local dir = fx.dir * FLAT
	dir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.zAxis
	return dir, dir:Cross(UP), fx.radius, fx.data.angle or 42
end

Blood["Great Tide"] = {
	cast = function(fx)
		handBeat(fx, 0)
	end,
	rise = function(fx)
		-- The road of the wave lights up first, and threads of life leave the ground all along it.
		local dir, side, half, far = across(fx)
		local floor = Paint.ground(fx.at) + UP * 0.25
		for i = -1, 1, 2 do
			fx:beam(
				floor + side * i * half,
				floor + side * i * half + dir * far,
				{ width = 0.9, time = fx.time, grow = 0.8, color = ROSE }
			)
		end
		for i = 0, 3 do
			fx:after(i * 0.12, function()
				fx:flat("glow", {
					at = floor + dir * far * (i + 0.5) / 4,
					size = half * 2.2,
					time = fx.time - i * 0.12,
					glow = 1.3,
					alpha = 0.45,
					color = fx.c.main,
				})
			end)
		end
		fx:every(0.09, 13, function()
			local at = floor + dir * far * math.random() + side * half * (math.random() * 2 - 1)
			local bend = math.random() * TAU
			fx:ribbon(function(k)
				return at + UP * 7 * k * k - dir * 6 * k * k + side * math.sin(bend + k * 6) * 0.9
			end, { time = 0.6, width = 0.7, life = 0.4, strip = "ribbon" })
		end)
		for i = 0, 2 do
			fx:after(i * 0.45, function()
				thump(fx, floor + dir * 2, 5 + i * 2)
				fx:sound("heartbeat", { volume = 0.7 + i * 0.15, pitch = 0.85 })
			end)
		end
		fx:sound("rumble", { volume = 0.5 })
	end,
	tide = function(fx)
		local dir, side, half, far = across(fx)
		local floor, born = Paint.ground(fx.at), os.clock()
		local function crest(i: number, way: number): () -> Vector3
			return function()
				local k = math.min(1, (os.clock() - born) / fx.time)
				return floor + dir * (far * k - i * 1.7) + side * way * (half + 0.6) + UP * (0.7 + i * 0.4)
			end
		end
		-- Rows of silk arched into one rolling front, highest in the middle.
		for i = 0, 2 do
			fx:beam(crest(i, -1), crest(i, 1), {
				width = 4.6 - i * 0.8,
				time = fx.time,
				strip = "ribbon",
				sag = -(5.5 - i * 1.3),
				color = if i == 0 then ROSE elseif i == 1 then fx.c.main else fx.c.deep,
				alpha = 0.1 + i * 0.1,
				flow = 2,
			})
		end
		for i = -2, 2 do
			fx:ribbon(function(k)
				local a = k * 26 + i * 1.7
				local high = (3.2 - math.abs(i) * 0.7) * (1 + 0.55 * math.sin(a))
				return floor + dir * (far * k + math.cos(a) * 1.9) + side * i * half * 0.42 + UP * (0.8 + high)
			end, {
				time = fx.time,
				width = 1.7,
				life = 0.42,
				strip = "ribbon",
				color = if i % 2 == 0 then fx.c.main else GOLD,
			})
		end
		fx:every(0.12, math.floor(fx.time / 0.12), function(i)
			local at = floor + dir * far * math.min(1, i * 0.12 / fx.time)
			fx:puff("mist", { at = at + UP, amount = 4, area = half * 0.8, scale = 1.3, color = ROSE })
		end)
		fx:shake(0.6, fx.at)
		fx:lens(-6, 0.2)
		fx:tint(fx.c.main, 0.12)
		fx:voice("big")
		fx:sound("rumble", { volume = 0.7 })
	end,
	wash = function(fx)
		fx:puff("glow", { amount = 1, scale = 2.6, color = PALE })
		fx:puff("streak", { amount = 12, scale = 1.1, dir = fx.dir, color = GOLD })
		unfurl(fx, fx.at, 4, 4.5)
		fx:voice("hit")
	end,
}

for _, looks in Blood do
	for name, look in shared do
		looks[name] = looks[name] or look
	end
end

return Blood
