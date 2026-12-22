--!strict
-- How each Fire ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Fire here is drawn: a white heart, an orange body, a deep red edge, and soft smoke after it. Nothing roars.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Fire: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local WHITE = Color3.fromHex("fffaf0")
local GOLD = Color3.fromHex("ffd45e")
local COAL = Color3.fromHex("2a1512")
local ASH = Color3.fromHex("8c8088")
local SILVER = Color3.fromHex("5b5966")
local RED = Color3.fromHex("d8261c")

-- Shared pieces -------------------------------------------------------------------------------------------------------------

-- A small sun: white heart, orange skin, a glow round it.
local function sun(fx: Fx, size: number)
	fx:flat("glow", { on = fx.part, face = true, size = size * 4.6, glow = 2.2, alpha = 0.2, color = fx.c.main })
	-- The heart is almost white; the colour lives in the flames that turn round it.
	fx:solid({
		on = fx.part,
		round = true,
		size = Vector3.one * size * 0.62,
		color = WHITE,
		material = M.Neon,
		rise = 0.06,
		sink = 0.05,
	})
	fx:flat("glow", { on = fx.part, face = true, size = size * 1.9, glow = 3, alpha = 0, color = GOLD })
	fx:flat(
		"cloud",
		{ on = fx.part, face = true, size = size * 2.1, spin = 260, color = fx.c.main, glow = 2.6, alpha = 0.1 }
	)
	fx:flat(
		"flame",
		{ on = fx.part, face = true, size = size * 1.7, spin = -340, color = fx.c.accent, glow = 2.4, alpha = 0.2 }
	)
end

local function trailOf(fx: Fx, size: number, strip: string?)
	local part, last = fx.part, fx.part.Position
	fx:ribbon(function()
		if part.Parent then
			last = part.Position
		end
		return last
	end, { time = math.min(fx.time, 6), width = size * 1.7, life = 0.3, strip = strip or "flame" })
end

-- Burning ground: low flames, a glowing floor, embers, for as long as it burns.
local function burning(fx: Fx, strength: number?)
	local r, power = fx.radius, strength or 1
	local floor = Paint.ground(fx.at)
	fx:flat("markScorch", { at = floor + UP * 0.06, size = r * 2.3, color = COAL, glow = 0.4, fadeOut = 0.8 })
	fx:flat("markCrack", { at = floor + UP * 0.1, size = r * 1.9, color = fx.c.main, glow = 2.4, fadeOut = 0.6 })
	fx:stream(
		"fire",
		{ rate = (5 + r * 2.4) * power, area = r * 0.8, scale = 0.9 + r * 0.05, offset = CFrame.new(0, 0.6, 0) }
	)
	fx:stream("ember", { rate = 4 * power, area = r * 0.7, speed = { 2, 7 }, dir = UP, spread = 25 })
	fx:light({ on = fx.part, range = 8 + r })
	fx:hum(nil, 0.5)
end

-- A blast drawn in order: flash, body, ring, sparks, smoke, scorched ground.
local function blast(fx: Fx, power: number)
	local r, floor = fx.radius, Paint.ground(fx.at)
	local low = (fx.at - floor).Magnitude < 7
	fx:puff("glow", { amount = 1, scale = r * 0.5, color = WHITE })
	fx:flat("impactBurst", {
		at = fx.at,
		face = true,
		size = r * 1.9,
		from = 0.5,
		time = 0.12,
		turn = math.random(360),
		color = GOLD,
		glow = 3,
	})
	fx:ball({ from = r * 0.25, to = r * 0.75, time = 0.2, color = GOLD })
	fx:puff("streak", { amount = 8 + 10 * power, scale = 0.7 + r * 0.06, color = fx.c.accent })
	fx:after(0.04, function()
		fx:puff("flame", { amount = 8 + 8 * power, scale = 0.7 + r * 0.09, area = r * 0.3 })
		fx:ring({ at = floor + UP * 0.5, from = r * 0.3, to = r * 1.2, time = 0.32, color = fx.c.main, thick = 0.35 })
	end)
	fx:after(0.1, function()
		fx:puff("smoke", { amount = 3 + 4 * power, scale = 0.7 + r * 0.08, area = r * 0.5, color = COAL })
		fx:puff("ember", { amount = 10 * power, area = r * 0.5, dir = UP, spread = 50, life = { 0.7, 1.5 } })
	end)
	if low then
		fx:mark("scorch", { at = floor, size = r * 2.2, time = 2.4, color = COAL, glow = 0.4 })
	end
	fx:light({ range = 14 + r })
	fx:shake(0.12 + 0.2 * power, fx.at)
end

-- A tongue of flame that lifts off the ground and closes to nothing.
local function tongue(fx: Fx, at: Vector3, tall: number, lean: Vector3, width: number, time: number?)
	fx:ribbon(function(k)
		return at + UP * tall * k + lean * math.sin(k * math.pi) + lean * 0.6 * k * k
	end, { time = time or 0.28, width = width, life = 0.26, strip = "flame", ease = true })
end

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- 1 Ember Bolt ----------------------------------------------------------------------------------------------------------------

Fire["Ember Bolt"] = {
	cast = function(fx)
		local hand = fx:hand()
		fx:puff("glow", { at = hand, amount = 1, scale = 1.1 })
		fx:puff("ember", { at = hand, amount = 8, scale = 0.7 })
	end,
	charge = function(fx)
		local hand = fx:hand()
		local ball = fx:solid({
			at = hand,
			round = true,
			size = Vector3.one * 1.6,
			color = WHITE,
			material = M.Neon,
			rise = 0.01,
		})
		if ball then
			ball.Size = Vector3.one * 0.2
		end
		-- The sun grows between the hands and the air bends in toward it.
		fx:each(nil, function(_, _, age)
			if ball and ball.Parent then
				local k = math.min(age / math.max(fx.time, 0.2), 1)
				local at = (fx:hand(0)) + fx.caster:GetPivot().LookVector * 0.8
				ball.Size = Vector3.one * (0.3 + 1.3 * k + 0.1 * math.sin(age * 30) * k)
				ball.CFrame = CFrame.new(at)
			end
			return nil
		end)
		if ball then
			fx:flat(
				"glow",
				{ on = ball, face = true, size = 7, from = 0.1, time = fx.time, color = fx.c.main, glow = 2.4 }
			)
			fx:flat(
				"cloud",
				{ on = ball, face = true, size = 3.6, from = 0.1, spin = 300, color = fx.c.main, glow = 2.6 }
			)
		end
		fx:sigil({ on = fx.caster, offset = UP * -2.8, size = 9, spin = 70, alpha = 0.25 })
		fx:stream("mote", { on = fx.caster, rate = 26, area = 4.5, inward = true, height = 4 })
		fx:light({ on = fx.caster, range = 15 })
		fx:hum(nil, 0.8)
	end,
	release = function(fx)
		local size = 0.6 + (fx.data.charge or 0)
		local hand = fx:hand()
		fx:ring({
			at = hand + fx.dir * 2,
			dir = fx.dir,
			from = 0.4,
			to = 2.6 * size,
			time = 0.2,
			color = GOLD,
			thick = 0.2,
		})
		fx:slash({ at = hand, dir = fx.dir, radius = 3.4 * size, arc = 190, tilt = 55, strip = "flame", width = 1.1 })
		fx:puff("ember", { at = hand, dir = fx.dir, spread = 30, amount = 10 })
		fx:voice("cast", { pitch = 1.1 - 0.15 * size })
	end,
	bolt = function(fx)
		local size = fx.data.size or 1
		sun(fx, size * 1.3)
		trailOf(fx, size * 1.2)
		fx:stream("flame", { rate = 22, scale = 0.35 + size * 0.25, speed = { 0, 3 }, life = { 0.2, 0.45 } })
		fx:stream("ember", { rate = 14, scale = 0.7, dir = -fx.dir, spread = 30 })
		fx:light({ on = fx.part, range = 9 + size * 4 })
	end,
	boltEnd = function(fx)
		fx:strike({ size = 1, dir = -fx.dir })
		fx:puff("flame", { amount = 6, scale = 0.8 })
	end,
	burst = function(fx)
		local power = math.clamp(fx.radius / 11, 0.4, 1)
		blast(fx, power)
		if power > 0.8 then
			fx:crater({ radius = fx.radius * 0.5, amount = 9, time = 2.4 })
			for i = 1, 6 do
				local out = round(i, 6, 1, 0.4)
				tongue(fx, Paint.ground(fx.at) + out * fx.radius * 0.5, 6, out * 3, 1.8)
			end
			fx:freeze(0.05)
			fx:impact()
		end
		fx:voice(if power > 0.6 then "big" else "hit", { volume = 0.9 })
	end,
	crater = function(fx)
		burning(fx, 1.1)
	end,
}

-- 2 Clinging Coal ---------------------------------------------------------------------------------------------------------------

Fire["Clinging Coal"] = {
	cast = function(fx)
		fx:puff("ember", { at = fx:hand(), amount = 5, dir = fx.dir, spread = 25, scale = 0.7 })
		fx:sound("fire_cast", { volume = 0.5, pitch = 1.25 })
	end,
	coal = function(fx)
		fx:solid({
			on = fx.part,
			round = true,
			size = Vector3.one * 0.7,
			color = COAL,
			material = M.Slate,
			rise = 0.02,
			spin = 600,
		})
		fx:flat("glow", { on = fx.part, face = true, size = 1.8, glow = 1.4, alpha = 0.3 })
		trailOf(fx, 0.35, "ray")
	end,
	coalEnd = function(fx)
		fx:puff("ember", { amount = 5, scale = 0.7 })
		fx:sound("fire_hit", { volume = 0.4, pitch = 1.3 })
	end,
	stuck = function(fx)
		fx:solid({
			on = fx.part,
			round = true,
			size = Vector3.one * 0.9,
			color = COAL,
			material = M.CrackedLava,
			rise = 0.05,
			sink = 0.05,
		})
		-- One pulse a second at first, faster and brighter to the end.
		local function pulse(i: number)
			if not fx.alive then
				return
			end
			local k = math.min(i / 11, 1)
			fx:flat("glow", {
				on = fx.part,
				face = true,
				size = 2 + 4 * k,
				time = 0.3,
				color = fx.c.main:Lerp(WHITE, k),
				glow = 2,
				fadeOut = 0.2,
			})
			fx:ring({
				at = fx.part.Position,
				from = 0.3,
				to = 1.2 + 1.8 * k,
				time = 0.25,
				thick = 0.12,
				color = fx.c.accent,
			})
			fx:puff("ember", { at = fx.part.Position, amount = 2 + math.floor(4 * k), scale = 0.7 })
			fx:sound("tick", { at = fx.part.Position, volume = 0.3 + 0.3 * k, pitch = 0.8 + 0.6 * k })
			fx:after(0.85 - 0.55 * k, function()
				pulse(i + 1)
			end)
		end
		pulse(0)
		fx:onEnd(function(how)
			if how == "break" then
				fx:puff("smoke", { at = fx.part.Position, amount = 3, scale = 0.5, color = ASH })
			end
		end)
	end,
	bloom = function(fx)
		local k = math.clamp((fx.radius - 5) / 6, 0, 1)
		blast(fx, 0.5 + 0.5 * k)
		-- Opens like a flower: petals of flame, then they fall.
		for i = 1, 7 do
			local out = round(i, 7, 1)
			fx:ribbon(function(t)
				return fx.at + out * fx.radius * 0.9 * t + UP * math.sin(t * math.pi * 0.8) * fx.radius * 0.45
			end, { time = 0.24, width = 1.2 + k, life = 0.24, strip = "flame", ease = true })
		end
		fx:flutter("petal", { amount = 10, size = 0.7, speed = 12, up = 9, color = GOLD, glow = 2.4 })
		fx:voice(if k > 0.6 then "big" else "hit")
	end,
}

-- 3 Ploughed Flame ------------------------------------------------------------------------------------------------------------------

Fire["Ploughed Flame"] = {
	cast = function(fx)
		local foot = Paint.ground(fx.at)
		fx:slash({ at = foot + UP * 0.3, radius = 4, arc = 170, tilt = 0, width = 1, strip = "flame" })
		fx:puff("dust", { at = foot, amount = 6, dir = fx.dir })
		fx:sound("fire_cast", { volume = 0.7, pitch = 0.9 })
	end,
	curtain = function(fx)
		local a, b = fx.at, fx.to
		local along = b - a
		local length = math.max(along.Magnitude, 1)
		local dir = along / length
		-- The seam is cut first, then the curtain rolls up along it.
		fx:ribbon(function(k)
			return a + along * k + UP * 0.25
		end, { time = 0.22, width = 0.7, life = 0.7, color = GOLD, puff = "ember", rate = 60 })
		fx:beam(a + UP * 0.12, b + UP * 0.12, { width = 0.9, strip = "energy", color = fx.c.accent, grow = 0.22 })
		fx:after(0.12, function()
			if not fx.alive then
				return
			end
			fx:beam(
				a + UP * 2.1,
				b + UP * 2.1,
				{ width = 5.4, strip = "flame", flow = 1.4, grow = 0.3, alpha = 0.2, wave = 0.8 }
			)
			fx:beam(
				a + UP * 1.4,
				b + UP * 1.4,
				{ width = 3, strip = "flame", flow = -1, grow = 0.3, color = GOLD, alpha = 0.3 }
			)
			for i = 0, 3 do
				local at = CFrame.new(along * ((i + 0.5) / 4) + UP * 0.8)
				fx:stream("fire", { rate = 13, area = length / 9, offset = at, scale = 1.35 })
			end
			fx:stream(
				"ember",
				{ rate = 9, area = length / 3, offset = CFrame.new(along / 2 + UP), dir = UP, spread = 20 }
			)
			for i = 0, 5 do
				fx:after(i * 0.04, function()
					tongue(fx, a + dir * length * (i + 0.5) / 6, 6, dir * 1.2, 1.7)
				end)
			end
			fx:voice("cast", { at = (a + b) / 2, volume = 0.8 })
		end)
		fx:light({ on = fx.part, range = 16 })
		fx:hum(nil, 0.7)
		fx:onEnd(function()
			for i = 0, 3 do
				fx:puff("smoke", { at = a + dir * length * (i + 0.5) / 4 + UP, amount = 2, color = COAL, scale = 0.8 })
			end
		end)
	end,
	stoked = function(fx)
		fx:puff("flame", { amount = 8, scale = 1.2 })
		fx:ring({ dir = fx.dir, from = 0.6, to = 3.4, time = 0.22, color = GOLD, thick = 0.2 })
		fx:sound("ready", { volume = 0.5 })
	end,
}

-- 4 Kettle Kick ---------------------------------------------------------------------------------------------------------------------

Fire["Kettle Kick"] = {
	stamp = function(fx)
		local floor = Paint.ground(fx.at)
		local r = fx.radius
		fx:puff("glow", { at = floor + UP, amount = 1, scale = 2.4 })
		fx:ring({ at = floor + UP * 0.4, from = 1, to = r * 1.3, time = 0.26, color = GOLD, thick = 0.35 })
		fx:mark("scorch", { at = floor, size = r * 1.8, time = 2, color = COAL, glow = 0.4 })
		fx:puff("flame", { at = floor + UP * 0.5, amount = 9, scale = 1.1, area = 1.5 })
		-- Steam from under the lid.
		for i = 1, 5 do
			local out = round(i, 5, 1, math.random() * 2)
			tongue(fx, floor + out * 1.4, 3, out * 3.6, 1.1, 0.2)
		end
		fx:puff("smoke", { at = floor, amount = 5, area = r * 0.4, color = ASH })
		fx:shake(0.2, fx.at)
		fx:sound("stomp", { volume = 0.6 })
		fx:voice("hit", { volume = 0.7 })
	end,
	kick = function(fx)
		local body = fx.caster
		fx:rush({ time = fx.time, ghosts = 3, width = 1.6, puff = "ember" })
		for _, name in { "Left Leg", "Right Leg" } do
			local leg = body:FindFirstChild(name)
			if leg and leg:IsA("BasePart") then
				local last = leg.Position
				fx:ribbon(function()
					if leg.Parent then
						last = leg.Position - leg.CFrame.UpVector
					end
					return last
				end, { time = fx.time, width = 1.7, life = 0.34, strip = "flame", puff = "ember", rate = 30 })
			end
		end
		fx:lines(0.2)
		fx:lens(5, 0.1)
		fx:sound("dash", { volume = 0.7 })
	end,
	count = function() end,
}

-- 5 Swallowed Blaze -------------------------------------------------------------------------------------------------------------------

Fire["Swallowed Blaze"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.7 })
	end,
	inhale = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = fx.c.deep, edge = GOLD, fill = 0.8, line = 0.1 })
		fx:stream("mote", { on = on, rate = 60, area = 6, height = 5, inward = true, life = { 0.25, 0.4 } })
		for i = 1, 4 do
			fx:after((i - 1) * 0.1, function()
				if fx.alive then
					local at = Paint.where(on) or fx.at
					fx:ring({
						at = at + fx.dir * 3,
						dir = fx.dir,
						from = 5,
						to = 0.5,
						time = 0.24,
						thick = 0.15,
						alpha = { 1, 0.4, 0.2 },
					})
				end
			end)
		end
		fx:onEnd(function() end)
	end,
	swallow = function(fx)
		local on = fx.target or fx.caster
		local chest = Paint.where(on) or fx.at
		fx:gather({ at = chest, radius = 5, time = 0.16, color = GOLD })
		fx:aura({ target = on, time = 0.6, color = GOLD, edge = WHITE, fill = 0.35, line = 0 })
		fx:flat("glow", { on = on, face = true, size = 5, time = 0.6, color = GOLD, glow = 2.4 })
		fx:freeze(0.06)
		fx:sound("guard_hit", { volume = 0.6, pitch = 0.8 })
	end,
	breath = function(fx)
		local mouth = fx.at + UP * 1.4
		local side = fx.dir:Cross(UP)
		local r = fx.radius
		fx:every(0.09, 6, function(i)
			local from = (Paint.where(fx.caster) or fx.at) + UP * 1.4
			fx:puff("flame", {
				at = from + fx.dir * 2.5,
				amount = 9,
				dir = fx.dir,
				spread = 26,
				speed = { r * 1.5, r * 2.6 },
				scale = 1.5,
				life = { 0.35, 0.6 },
			})
			local bend = (if i % 2 == 0 then 1 else -1) * (0.5 + math.random()) * r * 0.24
			fx:ribbon(function(k)
				local swell = math.sin(k * math.pi * 1.4)
				return from + fx.dir * r * k + side * bend * swell + UP * (swell * 1.4 - k)
			end, { time = 0.22, width = 2.6, life = 0.24, strip = "flame", puff = "ember", rate = 24 })
			return nil
		end)
		fx:beam(
			mouth + fx.dir * 1.5,
			mouth + fx.dir * r * 0.8,
			{ time = 0.5, width = 4, strip = "flame", flow = 3, color = GOLD, alpha = 0.3 }
		)
		fx:light({ at = mouth + fx.dir * 5, range = 20 })
		fx:shake(0.18)
		fx:voice("big", { volume = 0.8 })
	end,
}

-- 6 False Treasure ----------------------------------------------------------------------------------------------------------------------

Fire["False Treasure"] = {
	cast = function(fx)
		fx:sound("chime_soft", { volume = 0.35 })
	end,
	treasure = function(fx)
		local lift = UP * 1.3
		fx:flat("coin", { on = fx.part, offset = lift, face = true, size = 1.3, color = WHITE, glow = 1.2, bob = 0.25 })
		fx:flat("glow", { on = fx.part, offset = lift, face = true, size = 3.6, color = GOLD, glow = 1, alpha = 0.75 })
		fx:stream("star", { rate = 5, area = 1, height = 2, color = GOLD, offset = CFrame.new(lift) })
		-- The tell: now and then the glint shivers and shows a red heart.
		fx:every(1.7, nil, function()
			if not fx.alive then
				return false
			end
			fx:flat(
				"flame",
				{ on = fx.part, offset = lift, face = true, size = 1.5, time = 0.16, color = RED, glow = 2 }
			)
			return nil
		end)
		fx:onEnd(function(how)
			if how then
				fx.radius = 5
				blast(fx, 0.8)
				for i = 1, 6 do
					local out = round(i, 6, 1)
					tongue(fx, Paint.ground(fx.at) + out * 1.5, 8, out * 2.4, 1.7)
				end
				fx:flutter("coin", { amount = 9, size = 0.5, speed = 13, up = 20, fall = 40, color = GOLD, glow = 2 })
				fx:sound("trap_go", { volume = 0.6 })
				fx:voice("big", { volume = 0.8 })
			else
				fx:puff("smoke", { amount = 2, scale = 0.5, color = ASH })
			end
		end)
	end,
	zone = function(fx)
		burning(fx)
	end,
}

-- 7 Lantern Hound --------------------------------------------------------------------------------------------------------------------------

Fire["Lantern Hound"] = {
	cast = function(fx)
		local at = Paint.ground(fx.at + fx.dir * 3)
		fx:sigil({ at = at + UP * 0.1, size = 6, time = 0.9, spin = 60 })
		fx:sound("summon", { volume = 0.6 })
	end,
	hound = function(fx)
		-- A paper-thin hound with a lantern for a heart.
		fx:figure(
			"hound",
			{ on = fx.part, face = true, size = 4.6, offset = UP * 0.9, color = fx.c.main, glow = 2.2, bob = 0.2 }
		)
		fx:flat(
			"glow",
			{ on = fx.part, offset = UP * 0.9, face = true, size = 2.2, color = GOLD, glow = 2.6, alpha = 0.2 }
		)
		fx:stream("fire", { rate = 12, area = 0.8, height = 1, scale = 0.6, offset = CFrame.new(0, 0.8, 0) })
		trailOf(fx, 0.7)
		fx:light({ on = fx.part, range = 12 })
		fx:onEnd(function()
			fx:puff("flame", { at = fx.part.Position, amount = 6 })
			fx:puff("mote", { at = fx.part.Position, amount = 12, area = 1.4, color = GOLD })
			fx:sound("vanish", { at = fx.part.Position, volume = 0.4 })
		end)
	end,
	eat = function(fx)
		fx:gather({ at = fx.at + UP, radius = math.max(fx.radius, 4), time = 0.3, color = GOLD })
		fx:puff("ember", { amount = 10 })
		fx:sound("snap", { volume = 0.4, pitch = 0.8 })
	end,
	fed = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		fx:ribbon(function(k)
			local to = Paint.where(fx.target or fx.caster) or fx.at
			return from:Lerp(to, k) + UP * math.sin(k * math.pi) * 3
		end, { time = 0.35, width = 0.9, strip = "flame", color = GOLD, puff = "mote" })
		fx:after(0.33, function()
			fx:puff("star", { at = Paint.where(fx.target or fx.caster), amount = 8, color = GOLD, area = 1.5 })
			fx:sound("chime_soft", { volume = 0.5 })
		end)
	end,
}

-- 8 Smother ------------------------------------------------------------------------------------------------------------------------------------

Fire["Smother"] = {
	clap = function(fx)
		local r = fx.radius
		local hand = fx:hand()
		fx:puff("glow", { at = hand, amount = 1, scale = 1.4 })
		fx:ring({ at = fx.at - UP * 1.5, from = 1, to = r, time = 0.4, color = SILVER, thick = 0.3 })
		fx:ring({
			at = fx.at,
			from = r * 0.7,
			to = 1,
			time = 0.45,
			color = fx.c.main,
			alpha = { 1, 0.5, 0.2 },
			thick = 0.2,
		})
		fx:sound("clap", { volume = 0.7 })
	end,
	snuff = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		fx:puff("smoke", { at = from, amount = 6, color = SILVER, area = 2 })
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k) + UP * (1 + math.sin(k * math.pi) * 3)
		end, { time = 0.4, width = 1.6, strip = "smoke", color = SILVER, tail = COAL, core = false, life = 0.5 })
	end,
	smoke = function(fx)
		local r = fx.radius
		local floor = Paint.ground(fx.at)
		fx:puff("smoke", { at = floor + UP, amount = 24, area = r * 0.8, scale = 2, color = SILVER })
		fx:stream("smoke", {
			rate = 15,
			area = r * 0.85,
			height = 3,
			scale = 2.5,
			life = { 1.4, 2.2 },
			color = SILVER,
			offset = CFrame.new(0, 2, 0),
		})
		fx:stream("mist", {
			rate = 9,
			area = r,
			height = 1,
			scale = 2.4,
			life = { 1.4, 2.4 },
			color = ASH,
			offset = CFrame.new(0, 0.8, 0),
		})
		-- What is left of the fire glows deep inside.
		fx:stream("ember", {
			rate = 5,
			area = r * 0.7,
			height = 3,
			speed = { 0.5, 2 },
			life = { 0.8, 1.6 },
			scale = 0.7,
			color = fx.c.deep,
		})
		fx:every(0.8, nil, function(i)
			if not fx.alive then
				return false
			end
			fx:spiral({
				at = floor + UP * (0.6 + (i % 3)),
				from = r * 0.95,
				to = r * 0.75,
				up = 1.2,
				turns = 0.6,
				phase = i * 0.37,
				time = 0.8,
				width = 2.2,
				life = 0.6,
				strip = "smoke",
				color = SILVER,
				tail = COAL,
				core = false,
			})
			return nil
		end)
		fx:sound("breath", { volume = 0.6, pitch = 0.75 })
	end,
}

-- 9 Drumming Heart --------------------------------------------------------------------------------------------------------------------------------

Fire["Drumming Heart"] = {
	cast = function(fx)
		fx:sound("heartbeat", { volume = 0.8 })
	end,
	heart = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = fx.c.main, edge = fx.c.accent, fill = 0.93, line = 0.35 })
		fx:figure("heart", { on = on, face = true, size = 3.4, time = 0.5, color = fx.c.main, glow = 2.4, from = 1.5 })
		fx:stream("ember", { on = on, rate = 9, area = 1.4, height = 4, dir = UP, spread = 20 })
	end,
	beat = function(fx)
		local fast = math.clamp((fx.radius - 7) / 3, 0, 1)
		local floor = Paint.ground(fx.at)
		fx:flat(
			"glow",
			{ on = fx.caster, face = true, size = 3 + 2 * fast, time = 0.22, color = GOLD, glow = 2, fadeOut = 0.15 }
		)
		fx:ring({
			at = floor + UP * 0.5,
			from = 1,
			to = fx.radius,
			time = 0.3,
			color = fx.c.main:Lerp(GOLD, fast),
			thick = 0.3,
		})
		fx:ring({ at = floor + UP * 1.6, from = 0.8, to = fx.radius * 0.75, time = 0.26, color = GOLD, thick = 0.12 })
		if fast > 0.6 then
			for i = 1, 5 do
				local out = round(i, 5, 1, os.clock() * 3)
				tongue(fx, floor + out * fx.radius * 0.6, 3, out * 1.4, 1, 0.18)
			end
		end
		fx:puff("ember", { at = floor + UP * 0.5, amount = 5 + 6 * fast, area = 2 })
		fx:sound("heartbeat", { volume = 0.45 + 0.2 * fast, pitch = 0.95 + 0.2 * fast })
	end,
}

-- 10 Obsidian Crust --------------------------------------------------------------------------------------------------------------------------------

Fire["Obsidian Crust"] = {
	cast = function(fx)
		fx:spiral({
			at = Paint.ground(fx.at),
			from = 4.5,
			to = 1.8,
			up = 5.5,
			turns = 1.5,
			time = 0.3,
			width = 1.7,
			strip = "flame",
		})
		fx:sound("fire_cast", { volume = 0.7, pitch = 0.8 })
	end,
	crust = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = COAL, edge = fx.c.main, fill = 0.25, line = 0.1, pulse = 1.2 })
		-- Plates of black glass ride the shoulders, chest and back.
		local plates = {
			CFrame.new(1.55, 1.05, 0) * CFrame.Angles(0, 0, -0.35),
			CFrame.new(-1.55, 1.05, 0) * CFrame.Angles(0, 0, 0.35),
			CFrame.new(0, 0.3, -0.75) * CFrame.Angles(0, math.pi / 2, 0),
			CFrame.new(0, 0.3, 0.75) * CFrame.Angles(0, math.pi / 2, 0),
		}
		local root = on:FindFirstChild("Torso") or on.PrimaryPart
		if root and root:IsA("BasePart") then
			for i, plate in plates do
				local size = if i <= 2 then Vector3.new(1.4, 0.7, 1.7) else Vector3.new(0.5, 1.5, 1.7)
				fx:solid({
					on = root,
					cf = plate,
					size = size,
					color = COAL,
					material = M.Glass,
					rise = 0.12 + i * 0.03,
					sink = 0.05,
				})
				fx:solid({
					on = root,
					cf = plate * CFrame.new(0, 0.03, 0),
					size = size * Vector3.new(1.04, 0.3, 0.5),
					color = fx.c.main,
					material = M.CrackedLava,
					rise = 0.2 + i * 0.03,
					sink = 0.05,
				})
			end
		end
		fx:stream("ember", { on = on, rate = 6, area = 1.5, height = 4, speed = { 1, 4 } })
		fx:sound("guard_up", { volume = 0.7, pitch = 0.85 })
		fx:onEnd(function(how)
			if not how then
				fx:shatter({ at = Paint.where(on), amount = 8, size = 0.4, color = COAL, material = M.Glass, speed = 8 })
			end
		end)
	end,
	shell = function(fx)
		blast(fx, 0.9)
		fx:shatter({ amount = 18, size = 0.9, speed = 34, color = COAL, material = M.Glass, time = 0.9 })
		fx:shatter({ amount = 8, size = 0.6, speed = 28, color = fx.c.main, material = M.Neon, time = 0.6 })
		fx:lens(-3, 0.05, 6)
		fx:freeze(0.05)
		fx:sound("guard_break", { volume = 0.7, pitch = 0.9 })
		fx:voice("big", { volume = 0.8 })
	end,
}

-- 11 Cautery --------------------------------------------------------------------------------------------------------------------------------------------

local function warm(fx: Fx)
	local at = Paint.where(fx.target or fx.caster) or fx.at
	fx:puff("mote", { at = at - UP, amount = 7, area = 1.6, color = GOLD, speed = { 2, 5 }, dir = UP, spread = 25 })
	fx:flat(
		"glow",
		{ on = fx.target or fx.caster, face = true, size = 3, time = 0.4, color = GOLD, glow = 1.2, alpha = 0.4 }
	)
	fx:sound("heal", { volume = 0.35 })
end

Fire["Cautery"] = {
	palm = function(fx)
		local on = fx.target or fx.caster
		local chest = Paint.where(on) or fx.at
		fx:figure("hand", {
			on = on,
			offset = -fx.caster:GetPivot().LookVector * -1.2,
			face = true,
			size = 2.4,
			time = 0.9,
			from = 1.3,
			color = WHITE,
			glow = 3,
			fadeOut = 0.6,
		})
		fx:puff("star", { at = chest, amount = 8, color = WHITE })
		fx:puff("smoke", { at = chest, amount = 3, scale = 0.5, color = ASH })
		fx:ring({ at = chest, dir = fx.dir, from = 2.4, to = 0.4, time = 0.22, color = GOLD, thick = 0.15 })
		fx:sound("fire_hit", { volume = 0.5, pitch = 1.3 })
	end,
	seal = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GOLD, edge = fx.c.main, fill = 0.92, line = 0.35, pulse = 1 })
		fx:spiral({
			on = on,
			from = 2.4,
			to = 1.6,
			up = 4,
			turns = 2,
			time = 0.7,
			width = 0.5,
			color = GOLD,
			strip = "thread",
		})
		fx:onEnd(function()
			fx:puff("mote", { at = Paint.where(on), amount = 8, area = 1.5, color = GOLD })
		end)
	end,
	warm = warm,
}

-- 12 White Heat ------------------------------------------------------------------------------------------------------------------------------------------

Fire["White Heat"] = {
	cast = function(fx)
		fx:gather({ radius = 6, time = 0.28, color = fx.c.main })
		fx:aura({ target = fx.caster, time = 0.35, color = RED, edge = GOLD, fill = 0.4, line = 0.1 })
		fx:sound("breath", { volume = 0.6, pitch = 1.1 })
	end,
	ignite = function(fx)
		blast(fx, 0.8)
		fx:pillar({ at = fx.at, tall = 24, width = 5, time = 0.45, color = GOLD, strip = "flame" })
		fx:tint(GOLD, 0.18)
		fx:lens(4, 0.1, 8)
		fx:impact()
		fx:voice("big", { volume = 0.9 })
	end,
	white = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GOLD, edge = WHITE, fill = 0.72, line = 0 })
		fx:flat("glow", { on = on, face = true, size = 9, color = GOLD, glow = 0.8, alpha = 0.6 })
		fx:stream("flame", {
			on = on,
			rate = 9,
			area = 1.1,
			height = 4,
			scale = 0.55,
			dir = UP,
			spread = 12,
			speed = { 6, 12 },
			color = GOLD,
		})
		fx:stream("ember", { on = on, rate = 12, area = 1.8, height = 4, dir = UP, spread = 15, color = WHITE })
		fx:every(0.6, nil, function(i)
			if not fx.alive then
				return false
			end
			fx:spiral({
				on = on,
				from = 2.6,
				to = 1.2,
				up = 6,
				turns = 1,
				phase = i * 0.4,
				time = 0.4,
				width = 0.9,
				strip = "flame",
				color = GOLD,
			})
			return nil
		end)
		fx:light({ on = on, range = 18, color = GOLD })
		fx:hum(nil, 0.7)
	end,
	sear = function(fx)
		fx:puff("star", { amount = 4, color = WHITE })
		fx:puff("flame", { amount = 4, scale = 0.8 })
	end,
	step = function(fx)
		local floor = Paint.ground(fx.at)
		fx:flat("markScorch", { at = floor + UP * 0.07, size = 2.6, color = GOLD, glow = 2.2, fadeOut = 0.8 })
		fx:stream("fire", { rate = 9, area = 1, scale = 0.7, offset = CFrame.new(0, 0.5, 0) })
	end,
	spent = function(fx)
		fx:puff("smoke", { amount = 8, color = ASH, area = 1.4 })
		fx:aura({ target = fx.target, time = 0.8, color = COAL, edge = SILVER, fill = 0.5, line = 0.5 })
		fx:sound("breath", { volume = 0.5, pitch = 0.8 })
	end,
}

-- 13 Kiln of the Sky -----------------------------------------------------------------------------------------------------------------------------------------

Fire["Kiln of the Sky"] = {
	cast = function(fx)
		fx:sigil({ at = Paint.ground(fx.at) + UP * 0.1, size = 11, time = 0.9, spin = 50 })
		fx:stream(
			"ember",
			{ on = fx.caster, rate = 40, time = 0.4, area = 4, dir = UP, spread = 5, speed = { 14, 26 } }
		)
		fx:sound("fire_cast", { volume = 0.8, pitch = 0.75 })
	end,
	rise = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		local bend = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 16
		fx:puff("flame", { at = from, amount = 6 })
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k * k) + bend * math.sin(k * math.pi)
		end, { time = 0.75, width = 2.2, life = 0.4, strip = "flame", puff = "ember" })
	end,
	kiln = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		local sky = floor + UP * 34
		-- The bright circle says where it lands.
		fx:sigil({ at = floor + UP * 0.12, size = r * 2, time = fx.time + 0.1, spin = 40, glow = 2.2, from = 0.6 })
		fx:ring({
			at = floor + UP * 0.4,
			from = r * 1.05,
			to = r,
			time = fx.time,
			color = GOLD,
			thick = 0.25,
			alpha = { 0.3, 0.1, 0 },
		})
		-- A mouth of spinning fire opens in the sky.
		for i = 1, 3 do
			fx:flat("circleFire", {
				at = sky + UP * (i * 1.8),
				dir = -UP,
				double = true,
				size = r * (2.1 - i * 0.4),
				time = fx.time + 0.5,
				spin = (if i % 2 == 0 then -1 else 1) * (70 + 40 * i),
				glow = 2.4,
				from = 0.1,
				fadeIn = 0.8,
			})
		end
		fx:flat("cloud", {
			at = sky + UP * 6,
			dir = -UP,
			double = true,
			size = r * 3,
			time = fx.time + 0.5,
			spin = 90,
			color = fx.c.deep,
			glow = 1.6,
			from = 0.2,
			fadeIn = 0.9,
		})
		for i = 1, 4 do
			fx:after((i - 1) * 0.28, function()
				fx:spiral({
					at = sky + UP * 2,
					from = r * 1.5,
					to = r * 0.3,
					up = 4,
					turns = 1.2,
					phase = i / 4,
					time = 0.55,
					width = 2.6,
					life = 0.4,
					strip = "flame",
				})
			end)
		end
		fx:after(fx.time - 0.2, function()
			fx:puff("glow", { at = sky, amount = 1, scale = r * 0.9, color = WHITE })
		end)
		fx:sound("rumble", { at = floor, volume = 0.45 })
	end,
	pour = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		-- Molten colour comes down as one fat stream, then spreads.
		fx:pillar({ at = floor, tall = 38, width = r * 1.1, time = 0.55, strip = "flame" })
		fx:pillar({ at = floor, tall = 38, width = r * 0.5, time = 0.45, color = WHITE, strip = "energy" })
		for i = 1, 4 do
			local out = round(i, 4, r * 0.3)
			fx:ribbon(function(k)
				return floor + out * (1 + k) + UP * 34 * (1 - k)
			end, { time = 0.14, width = 3, life = 0.35, strip = "flame" })
		end
		fx:after(0.08, function()
			blast(fx, 1)
			fx:dome({ at = floor, from = r * 0.3, to = r, time = 0.35, color = GOLD, alpha = { 0.3, 0.6, 1 } })
			for i = 1, 9 do
				local out = round(i, 9, 1)
				tongue(fx, floor + out * r * 0.7, 9, out * 4, 2.6, 0.34)
			end
			fx:crater({ radius = r * 0.6, amount = 12, time = 2.6 })
			fx:impact()
			fx:shake(0.6, fx.at)
		end)
		fx:voice("big")
	end,
	molten = function(fx)
		burning(fx, 1.2)
		fx:flat("cloud", {
			at = Paint.ground(fx.at) + UP * 0.14,
			size = fx.radius * 1.7,
			color = fx.c.main,
			glow = 2,
			spin = 14,
			alpha = 0.3,
			fadeOut = 1,
		})
	end,
}

-- 14 Anvil Drop -----------------------------------------------------------------------------------------------------------------------------------------------

local function ironRing(fx: Fx, at: Vector3, power: number)
	local floor = Paint.ground(at)
	fx:puff("glow", { at = at, amount = 1, scale = 1.8 * power, color = WHITE })
	fx:flat("impactInk", {
		at = at,
		face = true,
		size = 9 * power,
		from = 0.6,
		time = 0.1,
		color = COAL,
		glow = 0.3,
		turn = math.random(360),
	})
	fx:flat("impactBurst", {
		at = at,
		face = true,
		size = 6.5 * power,
		from = 0.5,
		time = 0.13,
		color = GOLD,
		glow = 3,
		turn = math.random(360),
	})
	-- Sparks leave flat, at knee height, like off a smith's anvil.
	for i = 1, 10 do
		local out = round(i, 10, 1, math.random())
		fx:ribbon(function(k)
			return floor + UP * (1.4 + 0.8 * math.sin(k * math.pi)) + out * (1 + 9 * power * k)
		end, { time = 0.16, width = 0.35, life = 0.14, color = GOLD, ease = true })
	end
	fx:ring({ at = floor + UP * 1.5, from = 1, to = 9 * power, time = 0.24, color = GOLD, thick = 0.14 })
	fx:puff("streak", { at = at, amount = 16, color = GOLD })
	fx:mark("crack", { at = floor, size = 11 * power, time = 2, color = fx.c.main })
	fx:puff("dust", { at = floor, amount = 6, area = 2 })
	fx:light({ at = at, range = 20 })
	fx:freeze(0.07)
end

Fire["Anvil Drop"] = {
	leap = function(fx)
		fx:rush({ time = fx.time, ghosts = 2, width = 1.8, puff = "ember" })
		fx:puff("dust", { at = Paint.ground(fx.at), amount = 6 })
		fx:sound("leap", { volume = 0.6 })
	end,
	anvil = function(fx)
		-- The arc of the hammer, straight down.
		fx:slash({
			at = fx.at + UP * 2,
			dir = -fx.caster:GetPivot().LookVector * -1,
			radius = 5,
			arc = 170,
			tilt = 90,
			strip = "flame",
			width = 2.2,
			time = 0.1,
		})
		ironRing(fx, fx.at, 1)
		fx:shake(0.35, fx.at)
		fx:voice("hit", { pitch = 0.8 })
		fx:sound("stomp", { volume = 0.5 })
	end,
	crack = function(fx)
		ironRing(fx, fx.at, 1.35)
		fx:shatter({ amount = 14, size = 0.6, speed = 26, color = fx.c.main, material = M.Neon })
		fx:flat("markCrack", { on = fx.target, face = true, size = 6, time = 0.5, color = WHITE, glow = 3 })
		fx:impact()
		fx:sound("guard_break", { volume = 0.7 })
	end,
}

-- 15 Salamander's Bath -------------------------------------------------------------------------------------------------------------------------------------------

Fire["Salamander's Bath"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.5, pitch = 0.9 })
		fx:sigil({ at = Paint.ground(fx.at) + UP * 0.1, size = 12, time = 0.7, spin = 30 })
	end,
	bath = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:flat(
			"cloud",
			{ at = floor + UP * 0.1, size = r * 2.3, color = fx.c.deep, glow = 1.6, spin = 10, from = 0.1, alpha = 0.1 }
		)
		fx:flat(
			"cloud",
			{ at = floor + UP * 0.2, size = r * 1.8, color = fx.c.main, glow = 2, spin = -16, from = 0.1, alpha = 0.2 }
		)
		fx:flat(
			"markRipple",
			{ at = floor + UP * 0.28, size = r * 1.9, color = GOLD, glow = 1.6, spin = 8, alpha = 0.35 }
		)
		fx:stream("fire", { rate = 9, area = r * 0.85, scale = 0.7, offset = CFrame.new(0, 0.5, 0) })
		fx:stream("mote", { rate = 12, area = r * 0.8, color = GOLD, offset = CFrame.new(0, 0.5, 0) })
		-- Small tails break the surface and slip under again.
		fx:every(0.45, nil, function(i)
			if not fx.alive then
				return false
			end
			local from = floor + round(i * 5, 13, r * 0.6)
			local way = round(i * 5 + 3, 13, 1)
			fx:ribbon(function(k)
				return from
					+ way * 4 * k
					+ UP * (math.sin(k * math.pi) * 1.7 - 0.2)
					+ way:Cross(UP) * math.sin(k * 9) * 0.5
			end, { time = 0.55, width = 0.9, life = 0.28, strip = "flame", color = GOLD })
			if i % 2 == 0 then
				fx:ring({
					at = floor + UP * 0.35,
					from = r * 0.2,
					to = r * 0.9,
					time = 0.9,
					color = GOLD,
					thick = 0.1,
					alpha = { 0.6, 0.7, 1 },
				})
			end
			return nil
		end)
		fx:light({ on = fx.part, range = 16 })
		fx:hum(nil, 0.5)
	end,
	warm = warm,
}

-- 16 Phoenix Debt ----------------------------------------------------------------------------------------------------------------------------------------------------

Fire["Phoenix Debt"] = {
	cast = function(fx)
		fx:puff("flame", { at = fx:hand(), amount = 5, scale = 0.7 })
		fx:sound("wing", { volume = 0.5 })
	end,
	feather = function(fx)
		local on = fx.target or fx.caster
		local start = fx:hand()
		-- It flies over, then circles its keeper.
		local feather: BasePart = Instance.new("Part")
		feather.Anchored, feather.CanCollide, feather.CanQuery, feather.CanTouch = true, false, false, false
		feather.Transparency, feather.Size = 1, Vector3.one * 0.2
		feather.Position = start
		feather.Parent = fx.part.Parent
		fx:each(nil, function(_, _, age)
			local middle = Paint.where(on) or fx.at
			local a = age * 2.6
			local orbit = middle + Vector3.new(math.cos(a) * 2.6, 1.4 + math.sin(age * 1.7) * 0.6, math.sin(a) * 2.6)
			feather.Position = start:Lerp(orbit, math.min(age / 0.5, 1))
			return nil
		end, function()
			feather:Destroy()
		end)
		fx:flat("feather", { on = feather, face = true, size = 1.5, tall = 1.6, color = GOLD, glow = 2.6, spin = 40 })
		fx:flat("glow", { on = feather, face = true, size = 2.6, glow = 1.4, alpha = 0.4 })
		fx:ribbon(function()
			return if feather.Parent then feather.Position else start
		end, { time = fx.time, width = 0.6, life = 0.55, strip = "flame" })
		fx:stream("ember", { on = feather, rate = 7, speed = { 0, 1.5 }, scale = 0.7 })
	end,
	wings = function(fx)
		local on = fx.target or fx.caster
		local pivot = on:GetPivot()
		local side, back = pivot.RightVector, -pivot.LookVector
		local at = fx.at + UP
		fx:gather({ at = at, radius = 6, time = 0.15, color = GOLD })
		for _, s in { -1, 1 } do
			for i = 1, 5 do
				local reach, high = 4.5 + i * 1.5, 7.5 - i * 1.7
				fx:after(0.1 + i * 0.025, function()
					fx:ribbon(function(k)
						return at
							+ back * 0.8
							+ side * s * reach * math.sin(k * math.pi * 0.5)
							+ UP * high * math.sin(k * math.pi * 0.72)
					end, {
						time = 0.3,
						width = 2.1,
						life = 0.75,
						strip = "flame",
						color = if i % 2 == 0 then GOLD else fx.c.main,
						puff = "ember",
						rate = 16,
						ease = true,
					})
				end)
			end
		end
		fx:pillar({ at = fx.at, tall = 30, width = 5, time = 0.6, color = GOLD, strip = "flame" })
		fx:aura({ target = on, time = 1, color = WHITE, edge = GOLD, fill = 0.35, line = 0 })
		fx:flutter(
			"feather",
			{ at = at, amount = 14, size = 0.9, speed = 9, up = 12, fall = 6, time = 2.2, color = GOLD, glow = 2 }
		)
		fx:ring({ at = Paint.ground(fx.at) + UP * 0.4, from = 1, to = 11, time = 0.45, color = GOLD, thick = 0.4 })
		fx:light({ range = 34 })
		fx:shake(0.3)
		fx:tint(GOLD, 0.2)
		fx:sound("wing", { volume = 0.9, pitch = 0.8 })
		fx:sound("bell_low", { volume = 0.5 })
	end,
	fizzle = function(fx)
		fx:puff("smoke", { at = fx:hand(), amount = 4, scale = 0.5, color = ASH })
		fx:sound("denied", { volume = 0.5 })
	end,
	warm = warm,
}

-- 17 Ash Double ----------------------------------------------------------------------------------------------------------------------------------------------------------

Fire["Ash Double"] = {
	flare = function(fx)
		tongue(fx, fx.at, 8, Vector3.new(0.6, 0, 0.4), 2.6, 0.16)
		fx:ring({ at = fx.at + UP * 0.3, from = 3.5, to = 0.5, time = 0.18, color = GOLD, thick = 0.2 })
		fx:puff("flame", { amount = 6 })
	end,
	ash = function(fx)
		-- The outline stands a heartbeat, then blows away.
		fx:ghost({ of = fx.caster, time = 1.5, color = ASH, alpha = 0.15, material = M.Slate, drift = UP * 0.5 })
		fx:stream(
			"smoke",
			{ rate = 12, area = 1.4, height = 4, scale = 0.7, color = ASH, offset = CFrame.new(0, 2.5, 0) }
		)
		fx:flutter("shard", {
			at = fx.at + UP * 2.5,
			amount = 16,
			size = 0.35,
			speed = 3,
			up = 4,
			fall = 3,
			time = 1.8,
			color = ASH,
			glow = 0.5,
		})
		fx:stream(
			"ember",
			{ rate = 9, area = 1, height = 4, speed = { 0.5, 3 }, offset = CFrame.new(0, 2.5, 0), color = fx.c.deep }
		)
		fx:sound("vanish", { volume = 0.5 })
	end,
	ashstep = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k) + UP * math.sin(k * math.pi) * 1.5
		end, {
			time = 0.12,
			width = 1.8,
			strip = "smoke",
			color = ASH,
			tail = COAL,
			core = false,
			life = 0.45,
			puff = "ember",
			rate = 90,
		})
		fx:after(0.08, function()
			fx:puff("flame", { amount = 12, scale = 1.3 })
			fx:spiral({
				at = Paint.ground(fx.at),
				from = 3,
				to = 1,
				up = 6,
				turns = 1.2,
				time = 0.25,
				width = 1.5,
				strip = "flame",
			})
			fx:aura({ target = fx.caster, time = 0.35, color = GOLD, edge = WHITE, fill = 0.2, line = 0.2 })
			fx:voice("cast", { pitch = 1.1 })
		end)
		fx:lens(4, 0.06)
	end,
}

-- 18 Poi Storm ----------------------------------------------------------------------------------------------------------------------------------------------------------------

Fire["Poi Storm"] = {
	poi = function(fx)
		local reach = fx.radius * 0.82
		local wide = { value = reach }
		fx.data.wide = wide
		local body = fx.caster
		-- Two weights on cords; they cross in front about three and a half times a second.
		for _, s in { -1, 1 } do
			local function at(age: number): Vector3
				local pivot = body:GetPivot()
				local a = age * math.pi * 2 / 0.56 * s + (if s > 0 then 0 else math.pi)
				local tip = Vector3.new(math.cos(a), 0.34 * math.sin(a * 0.5 + s), math.sin(a)) * wide.value
				return pivot.Position + UP * 0.6 + pivot:VectorToWorldSpace(tip)
			end
			local born = os.clock()
			local hand = if s < 0 then "Left Arm" else "Right Arm"
			local head = function(): Vector3?
				return at(os.clock() - born)
			end
			fx:ribbon(function()
				return at(os.clock() - born)
			end, {
				time = fx.time,
				width = 2.1,
				life = 0.34,
				strip = "flame",
				puff = "ember",
				rate = 34,
				color = if s < 0 then fx.c.main else GOLD,
			})
			local arm = body:FindFirstChild(hand)
			if arm and arm:IsA("BasePart") then
				fx:beam(function()
					return (arm.CFrame * CFrame.new(0, -1, 0)).Position
				end, head, { width = 0.18, color = GOLD, taper = false, grow = 0.02 })
			end
		end
		fx:light({ on = fx.part, range = 16 })
		fx:every(0.28, 6, function(i)
			if not fx.alive then
				return false
			end
			fx:ring({
				at = (Paint.where(body) or fx.at) - UP * 1.5,
				from = wide.value * 0.7,
				to = wide.value * 1.15,
				time = 0.22,
				thick = 0.12,
			})
			fx:sound("fire_cast", { volume = 0.35, pitch = 1 + 0.05 * (i % 2) })
			return nil
		end)
	end,
	wider = function(fx)
		fx:ring({ from = fx.radius * 0.5, to = fx.radius, time = 0.24, color = GOLD, thick = 0.4 })
		fx:slash({ radius = fx.radius * 0.9, arc = 300, tilt = 6, width = 2.4, strip = "flame", color = GOLD })
		fx:puff("ember", { amount = 16, area = 3 })
		fx:sound("ready", { volume = 0.4 })
	end,
	again = function() end,
}

-- 19 Sleeping Vent --------------------------------------------------------------------------------------------------------------------------------------------------------------

Fire["Sleeping Vent"] = {
	cracks = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		fx:flat("markCrack", {
			at = floor + UP * 0.1,
			size = r * 2,
			time = fx.time + 0.2,
			color = fx.c.deep,
			glow = 1.8,
			from = 0.15,
			fadeIn = 1.1,
		})
		fx:after(fx.time * 0.45, function()
			fx:flat("markCrack", {
				at = floor + UP * 0.12,
				size = r * 2,
				time = fx.time * 0.6,
				color = GOLD,
				glow = 3,
				from = 0.9,
				fadeIn = 0.6,
			})
			fx:stream(
				"ember",
				{ at = floor, rate = 24, time = fx.time * 0.5, area = r * 0.6, dir = UP, spread = 10, speed = { 3, 9 } }
			)
			fx:sound("rumble", { at = floor, volume = 0.35 })
		end)
		fx:ring({
			at = floor + UP * 0.3,
			from = r * 1.05,
			to = r,
			time = fx.time,
			color = fx.c.main,
			thick = 0.15,
			alpha = { 0.5, 0.3, 0.1 },
		})
	end,
	vent = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		blast(fx, 1)
		fx:pillar({ at = floor, tall = 34, width = r * 0.95, time = 0.7, strip = "flame" })
		fx:pillar({ at = floor, tall = 30, width = r * 0.4, time = 0.5, color = WHITE, strip = "energy" })
		for i = 1, 6 do
			local out = round(i, 6, 1, 0.3)
			fx:ribbon(function(k)
				return floor + out * (r * 0.3 + 2 * k) + UP * 26 * k + out:Cross(UP) * math.sin(k * 5) * 1.5
			end, { time = 0.32, width = 2.4, life = 0.35, strip = "flame", ease = true })
		end
		for i = 1, 5 do
			local out = round(i, 5, r * 0.75, 0.6)
			fx:solid({
				cf = CFrame.lookAlong(floor + out + UP * 0.8, out.Unit) * CFrame.Angles(0.5, 0, 0),
				size = Vector3.new(2.4, 3, 1.4),
				color = COAL,
				material = M.Basalt,
				time = 1.4,
				rise = 0.08,
			})
		end
		fx:crater({ radius = r * 0.8, amount = 10, time = 2 })
		fx:shatter({
			at = floor + UP * 2,
			amount = 10,
			size = 0.9,
			speed = 30,
			color = COAL,
			material = M.Basalt,
			dir = UP,
			time = 1.1,
		})
		fx:shake(0.5, fx.at)
		fx:impact()
		fx:voice("big")
	end,
	step = function(fx)
		burning(fx, 0.8)
	end,
}

-- 20 Nian's Bane -----------------------------------------------------------------------------------------------------------------------------------------------------------------

Fire["Nian's Bane"] = {
	bundle = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		local goal, time = fx.at, math.max(fx.time, 0.1)
		local throw = fx.data.velocity
		local function path(k: number): Vector3
			if typeof(throw) ~= "Vector3" then
				return from:Lerp(goal, k)
			end
			local t = k * time
			return from + throw * t - UP * 45 * t * t
		end
		local roll = fx:solid({
			cf = CFrame.new(from),
			size = Vector3.new(0.7, 1.3, 0.7),
			color = RED,
			material = M.Fabric,
			time = time,
			rise = 0.02,
			sink = 0.02,
		})
		fx:each(time, function(k, _, age)
			if roll and roll.Parent then
				roll.CFrame = CFrame.new(path(k)) * CFrame.Angles(age * 18, 0, age * 11)
			end
			return nil
		end)
		fx:ribbon(path, { time = time, width = 0.5, life = 0.22, color = GOLD, tail = RED, puff = "star", rate = 40 })
		fx:sound("paper", { at = from, volume = 0.4 })
	end,
	cracker = function(fx)
		fx:puff("glow", { amount = 1, scale = 2, color = WHITE })
		-- A string of small cracks, not one bang.
		fx:every(0.06, 4, function(i)
			local at = fx.at + Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 5
			fx:flat("impactBurst", {
				at = at,
				face = true,
				size = 2.6 + math.random() * 1.6,
				from = 0.5,
				time = 0.12,
				color = if i % 2 == 0 then GOLD else RED,
				glow = 3,
				turn = math.random(360),
			})
			fx:puff("star", { at = at, amount = 5, color = GOLD, speed = { 8, 18 } })
			return nil
		end)
		fx:flutter(
			"page",
			{ amount = 12, size = 0.45, speed = 11, up = 11, fall = 9, time = 1.6, color = RED, glow = 1 }
		)
		fx:ring({ from = 0.6, to = fx.radius, time = 0.2, color = RED, thick = 0.2 })
		fx:puff("smoke", { amount = 3, scale = 0.6, color = ASH })
		fx:shake(0.1, fx.at)
		fx:sound("snap", { volume = 0.6 })
	end,
}

return Fire
