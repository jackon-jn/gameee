--!strict
-- How the ten reactions look and sound: two types meet on one target (server Systems/Abilities/Reactions). Each shows
-- both types: their two colours cross first, then the new thing happens.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Reactions: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local WHITE = Color3.fromHex("fffaf0")
local GOLD = Color3.fromHex("ffd45e")
local FOG = Color3.fromHex("ffffff")
local NIGHT = Color3.fromHex("1b1530")

-- Two strokes, one of each type, cross on the target; a small white flash where they meet.
local function meet(fx: Fx, first: string, second: string)
	local a, b = Paint.colors(first), Paint.colors(second)
	fx:slash({ at = fx.at, radius = 5, arc = 170, tilt = 50, color = a.main, tail = a.deep, time = 0.16, width = 1.7 })
	fx:slash({
		at = fx.at,
		radius = 5,
		arc = 170,
		tilt = -50,
		back = true,
		color = b.main,
		tail = b.deep,
		time = 0.16,
		width = 1.7,
	})
	fx:flat("glint", { at = fx.at, face = true, size = 9, from = 0.2, time = 0.22, color = WHITE, glow = 2.6 })
	fx:puff("streak", { amount = 8, scale = 0.9, color = a.accent })
	fx:puff("streak", { amount = 8, scale = 0.9, color = b.accent })
	fx:sound("react", { volume = 0.5 })
	fx:light({ range = 14, color = a.main, time = 0.3 })
end

local function round(i: number, amount: number, radius: number): Vector3
	local a = i / amount * math.pi * 2
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

Reactions.Steam = {
	react = function(fx)
		meet(fx, "Fire", "Water")
		fx:puff("mist", { amount = 14, scale = 1.6, color = FOG, dir = UP, spread = 70 })
		fx:sound("water_hit", { volume = 0.45 })
	end,
	cloud = function(fx)
		fx:stream(
			"mist",
			{ rate = 28, area = fx.radius * 0.8, height = 5, scale = 2.4, color = FOG, speed = { 0.5, 2 } }
		)
		fx:flat(
			"ringSoft",
			{ at = Paint.ground(fx.at) + UP * 0.1, size = fx.radius * 2, color = FOG, glow = 0.8, alpha = 0.5 }
		)
	end,
}

Reactions.Shatter = {
	react = function(fx)
		meet(fx, "Earth", "Ice")
		local ice = Paint.colors("Ice")
		fx:flat(
			"impactInk",
			{ at = fx.at, face = true, size = 8, from = 0.5, time = 0.14, color = ice.accent, glow = 2.4 }
		)
		fx:flutter(
			"shard",
			{ amount = 16, size = 0.9, speed = 20, up = 14, fall = 50, color = ice.main, glow = 2, time = 0.9 }
		)
		fx:puff("dust", { amount = 6, scale = 0.9 })
		fx:sound("ice_hit", { volume = 0.7 })
		fx:shake(0.2, fx.at)
	end,
}

Reactions["Live Water"] = {
	react = function(fx)
		meet(fx, "Lightning", "Water")
		fx:sound("lightning_hit", { volume = 0.6 })
		for i = 1, 4 do
			fx:bolt(fx.at, Paint.ground(fx.at) + round(i, 4, 4), { width = 0.4, time = 0.25 })
		end
	end,
	jump = function(fx)
		local from, target = fx.data.from, fx.target
		if from and target then
			local c = Paint.colors("Lightning")
			fx:beam(
				from,
				target,
				{ strip = "water", color = Paint.colors("Water").main, width = 0.9, time = 0.35, sag = 1 }
			)
			fx:bolt(from, target, { width = 0.6, time = 0.3, color = c.main })
			fx:puff("star", { amount = 6, scale = 0.7, color = c.accent })
		end
	end,
}

Reactions.Wildfire = {
	react = function(fx)
		meet(fx, "Fire", "Wind")
	end,
	wind = function(fx)
		-- Five flames roll away from the caster, each on its own curl of wind.
		local side = fx.dir:Cross(UP)
		local floor = Paint.ground(fx.at)
		for i = -2, 2 do
			local way = (fx.dir + side * i * 0.24).Unit
			fx:ribbon(function(k)
				local swirl = UP * (1.2 + 1.1 * math.sin(k * 9 + i)) + side * math.cos(k * 9 + i) * 1.1
				return floor + way * fx.radius * k + swirl * (1 - k * 0.6)
			end, {
				time = 0.5,
				width = 2.4,
				life = 0.3,
				strip = "flame",
				color = Paint.colors("Fire").main,
				puff = "ember",
				rate = 30,
			})
		end
		fx:sound("wind_cast", { volume = 0.5 })
		fx:sound("fire_cast", { volume = 0.6 })
	end,
}

Reactions.Overgrowth = {
	react = function(fx)
		meet(fx, "Nature", "Water")
		fx:sound("nature_cast", { volume = 0.6 })
	end,
	grow = function(fx)
		local c = Paint.colors("Nature")
		fx:ring({
			at = Paint.ground(fx.at) + UP * 0.3,
			from = fx.radius * 0.4,
			to = fx.radius,
			time = 0.5,
			color = c.main,
			thick = 0.4,
		})
		fx:flutter("leaf", { amount = 12, area = fx.radius * 0.7, speed = 3, up = 9, fall = 8, color = c.main })
	end,
	garden = function(fx)
		local c, floor = Paint.colors("Nature"), Paint.ground(fx.at)
		fx:flat("markFlowers", { at = floor + UP * 0.1, size = fx.radius * 2, color = c.accent, glow = 1.4 })
		for i = 1, 6 do
			local foot = floor + round(i, 6, fx.radius * 0.7)
			fx:ribbon(function(k)
				return foot + UP * 4 * k + round(k * 5 + i, 6, 0.8 * k)
			end, { time = 0.45, width = 0.9, life = 1.2, strip = "vine", color = c.main, ease = true })
		end
		fx:stream("mote", { rate = 6, area = fx.radius * 0.8, height = 3, color = c.accent })
		fx:onEnd(function(how)
			if how == "burn" then
				fx:puff("flame", { amount = 14, area = fx.radius * 0.6, color = Paint.colors("Fire").main })
				fx:sound("fire_hit", { volume = 0.5 })
			else
				fx:flutter(
					"petal",
					{ amount = 10, area = fx.radius * 0.7, speed = 2, up = 5, fall = 5, color = c.accent }
				)
			end
		end)
	end,
}

Reactions.Eclipse = {
	react = function(fx)
		meet(fx, "Light", "Shadow")
	end,
	ring = function(fx)
		-- A black sun rises over the target while its ring closes: the way out is shown the whole time.
		local over, floor = fx.at + UP * 9, Paint.ground(fx.at) + UP * 0.15
		fx:flat("ringThin", { at = floor, size = fx.radius * 2, from = 1, time = fx.time, color = GOLD, glow = 2 })
		fx:flat("ringSoft", { at = over, face = true, size = 13, from = 0.8, time = fx.time, color = GOLD, glow = 3 })
		fx:solid({
			at = over,
			round = true,
			size = Vector3.one * 4.6,
			time = fx.time,
			color = NIGHT,
			rise = 0.3,
			sink = 0.1,
		})
		fx:stream("mote", { rate = 30, area = fx.radius, inward = true, color = GOLD })
		fx:sound("shadow_cast", { volume = 0.5 })
	end,
	eclipse = function(fx)
		fx:pillar({ at = Paint.ground(fx.at), tall = 26, width = 5, time = 0.35, color = GOLD })
		fx:flat("impactInk", { at = fx.at, face = true, size = 14, from = 0.5, time = 0.12, color = NIGHT, glow = 1 })
		fx:ring({ at = Paint.ground(fx.at) + UP * 0.5, to = fx.radius, time = 0.35, color = GOLD, thick = 0.4 })
		fx:dome({ to = fx.radius * 0.9, time = 0.35, color = Paint.colors("Shadow").main })
		fx:sound("light_big", { volume = 0.7 })
		fx:shake(0.25, fx.at)
	end,
}

Reactions["Late Thunder"] = {
	react = function(fx)
		meet(fx, "Lightning", "Time")
		fx:figure(
			"clock",
			{ on = fx.target, offset = UP * 4.5, face = true, size = 3, time = 1.6, color = Paint.colors("Time").main }
		)
		fx:sound("tick", { volume = 0.45 })
	end,
	thunder = function(fx)
		fx:bolt(fx.at + UP * 32, fx.at, { width = 1.4, time = 0.3, forks = 3, color = Paint.colors("Lightning").main })
		fx:flat("impactBurst", { at = fx.at, face = true, size = 9, from = 0.5, time = 0.12, color = WHITE, glow = 3 })
		fx:puff("streak", { amount = 12, color = Paint.colors("Time").accent })
		fx:sound("lightning_big", { volume = 0.5 })
		fx:shake(0.2, fx.at)
	end,
}

Reactions["Haunted Song"] = {
	react = function(fx)
		meet(fx, "Sound", "Spirit")
		local c = Paint.colors("Spirit")
		for i = 1, 2 do
			fx:after(i * 0.12, function()
				fx:ring({ from = 1, to = 7 + i * 2, time = 0.5, color = Paint.colors("Sound").main, thick = 0.25 })
			end)
		end
		fx:flutter(
			"note",
			{ amount = 8, size = 0.9, speed = 4, up = 6, fall = -2, swirl = 0.6, color = c.main, time = 1.6 }
		)
		fx:sound("bell_low", { volume = 0.4 })
	end,
}

Reactions["Falling Sky"] = {
	react = function(fx)
		meet(fx, "Space", "Stars")
	end,
	omen = function(fx)
		local c, floor = Paint.colors("Space"), Paint.ground(fx.at) + UP * 0.15
		fx:flat(
			"markStars",
			{ at = floor, size = fx.radius * 2, from = 1, time = fx.time, color = c.main, glow = 2, spin = 90 }
		)
		fx:stream("streak", { rate = 40, area = fx.radius, inward = true, color = c.accent, time = fx.time })
		-- The star itself, on its way down for the whole warning.
		local top = fx.at + UP * 55 + fx.dir * -16
		fx:ribbon(function(k)
			return top:Lerp(floor, k * k)
		end, {
			time = fx.time,
			width = 4.5,
			life = 0.25,
			strip = "stars",
			color = Paint.colors("Stars").main,
			puff = "star",
			rate = 50,
		})
	end,
	star = function(fx)
		local c = Paint.colors("Stars")
		fx:flat(
			"star",
			{ at = fx.at + UP * 2, face = true, size = 15, from = 0.4, time = 0.18, color = WHITE, glow = 3 }
		)
		fx:pillar({ at = Paint.ground(fx.at), tall = 34, width = 4, time = 0.3, color = c.main })
		fx:ring({ at = Paint.ground(fx.at) + UP * 0.5, to = fx.radius * 1.1, time = 0.35, color = c.main, thick = 0.5 })
		fx:flutter("star", { amount = 16, size = 0.8, speed = 16, up = 18, fall = 30, color = c.accent, glow = 2.4 })
		fx:sound("stars_big", { volume = 0.7 })
		fx:shake(0.3, fx.at)
	end,
}

Reactions["Bad Dream"] = {
	react = function(fx)
		meet(fx, "Illusion", "Shadow")
	end,
	dream = function(fx)
		local c = Paint.colors("Illusion")
		fx:flat("eye", {
			on = fx.target,
			offset = UP * 4.2,
			face = true,
			size = 2.6,
			time = fx.time,
			color = c.main,
			glow = 1.8,
			bob = 0.2,
		})
		fx:stream("smoke", { on = fx.target, rate = 5, area = 1.5, scale = 0.5, color = NIGHT, time = fx.time })
	end,
	shadow = function(fx)
		-- Its own shadow stands behind it and strikes.
		local target = fx.target
		if target then
			local c = Paint.colors("Shadow")
			fx:ghost({
				of = target,
				at = target:GetPivot() * CFrame.new(0, 0, 3),
				time = 0.4,
				color = NIGHT,
				alpha = 0.2,
			})
			fx:slash({
				at = fx.at,
				radius = 4,
				arc = 160,
				tilt = 35,
				dir = target:GetPivot().LookVector,
				color = c.main,
				tail = NIGHT,
				time = 0.14,
			})
			fx:sound("shadow_hit", { volume = 0.6 })
		end
	end,
}

return Reactions
