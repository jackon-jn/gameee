--!strict
-- How each Fire ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Fire here is drawn: a white heart, an orange body, a deep red edge, and soft smoke after it. Nothing roars.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PropPoses = require(ReplicatedStorage.Shared.PropPoses)

local Feel = require(script.Parent.Parent.Parent.FireballFx.Feel)
local Paint = require(script.Parent.Parent.Paint)
local Creatures = require(script.Parent.Parent.Creatures)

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
local DUSK = Color3.fromHex("3a0710")

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- Most of the fire is drawn frame by frame (fx:card and the "blaze", "boom", "soot" and "cloud" particles): big shapes
-- with a dark edge, and a black twin behind the brightest ones.

-- One fire that stands on the ground: a wide flame with a lower one leaning out of it, so the outline is ragged.
local function flame(fx: Fx, at: Vector3, tall: number, time: number?, wait: number?)
	fx:card("flame", {
		at = at,
		stand = true,
		size = tall * (0.85 + 0.35 * math.random()),
		tall = tall,
		time = time,
		wait = wait,
		fps = 15 + 7 * math.random(),
		mirror = math.random() < 0.5,
	})
	if tall > 3.5 then
		local a = math.random() * math.pi * 2
		fx:card("flame", {
			at = at + Vector3.new(math.cos(a), 0, math.sin(a)) * tall * 0.28,
			stand = true,
			size = tall * 0.7,
			tall = tall * (0.5 + 0.2 * math.random()),
			time = time,
			wait = wait,
			fps = 20 + 6 * math.random(),
			mirror = math.random() < 0.5,
		})
	end
end

-- The edges of the view go dark red for a moment, so the fire is the brightest thing in it. Caster only.
local function dusk(fx: Fx, seconds: number, strength: number?)
	if fx.mine then
		Feel.vignette(DUSK, seconds, strength or 0.6)
	end
end

-- A burning comet: white heart, a long drawn flame behind it, a black twin behind that.
local function sun(fx: Fx, size: number)
	fx:card(
		"flame",
		{ on = fx.part, trail = true, aim = -fx.dir, size = size * 5, tall = size * 9, ink = "soot", back = 1 }
	)
	fx:card(
		"flame",
		{ on = fx.part, trail = true, aim = -fx.dir, size = size * 4, tall = size * 7.4, fps = 22, glow = 1.6 }
	)
	fx:solid({
		on = fx.part,
		round = true,
		size = Vector3.one * size * 0.9,
		color = WHITE,
		material = M.Neon,
		rise = 0.06,
		sink = 0.05,
	})
	fx:flat("glow", { on = fx.part, face = true, size = size * 7, glow = 1.6, alpha = 0.4, color = fx.c.main })
	fx:stream("blaze", { rate = 26, scale = size * 0.7, speed = { 0, 3 }, life = { 0.25, 0.5 } })
	fx:stream("soot", { rate = 9, scale = size * 0.6, speed = { 0, 2 }, life = { 0.5, 0.9 } })
end

-- Burning ground: real flames as tall as a person, a cracked glowing floor, embers, for as long as it burns.
local function burning(fx: Fx, strength: number?)
	local r, power = fx.radius, strength or 1
	local floor = Paint.ground(fx.at)
	fx:flat("markScorch", { at = floor + UP * 0.06, size = r * 2.5, color = COAL, glow = 0.4, fadeOut = 0.8 })
	fx:flat("markCrack", { at = floor + UP * 0.1, size = r * 2, color = fx.c.main, glow = 2.4, fadeOut = 0.6 })
	local amount = math.floor(math.clamp(r * 1.3, 4, 11))
	local turn = math.random() * 6
	for i = 1, amount do
		local out = if i <= 2
			then round(i, 2, r * 0.25, turn)
			else round(i, amount - 2, r * (0.62 + 0.25 * math.random()), turn)
		flame(fx, floor + out, (3 + r * 0.22) * power * (0.7 + 0.6 * math.random()), nil, 0.03 * i)
	end
	fx:stream("ember", { rate = 6 * power, area = r * 0.7, speed = { 3, 9 }, dir = UP, spread = 25 })
	fx:light({ on = fx.part, range = 10 + r })
	fx:hum(nil, 0.5)
end

-- The camera feels a heavy blow: it is thrown back, rolls to one side and springs level. Less from further away.
local function punch(fx: Fx, power: number)
	local camera = workspace.CurrentCamera
	local far = if camera then (camera.CFrame.Position - fx.at).Magnitude else 100
	if not fx.mine and far > 30 then
		return
	end
	local felt = power * math.clamp(1.3 - far / 80, 0.2, 1)
	Feel.zoomKick(9 * felt, 0.5)
	Feel.tilt((if math.random() < 0.5 then -6 else 6) * felt, 0.5)
	Feel.shakeAlong(-UP, felt)
end

-- The caster's camera goes to `eye`, looks at `focus`, and comes back to where it was. Short, and only for the caster.
local function shot(fx: Fx, eye: Vector3, focus: Vector3, fov: number, seconds: number)
	local camera = workspace.CurrentCamera
	if not fx.mine or camera == nil then
		return
	end
	local from, ahead = camera.CFrame.Position, camera.CFrame.Position + camera.CFrame.LookVector * 20
	Feel.shot(fx.caster, {
		{ t = 0, eye = from, focus = ahead, fov = camera.FieldOfView },
		{ t = seconds * 0.35, eye = eye, focus = focus, fov = fov },
		{ t = seconds * 0.75, eye = eye, focus = focus, fov = fov + 4 },
		{ t = seconds, eye = from, focus = ahead, fov = camera.FieldOfView },
	}, seconds)
end

-- A ring of flame petals that opens one after another, each with its black twin.
local function petals(fx: Fx, centre: Vector3, radius: number, amount: number, tall: number)
	local turn = math.random() * 6
	for i = 1, amount do
		local out = round(i, amount, 1, turn)
		local axis = (UP + out * 0.7).Unit
		local at = centre + out * radius + axis * tall * 0.26
		local wait = 0.018 * i
		fx:card("flame", {
			at = at,
			aim = axis,
			size = tall * 0.6,
			tall = tall,
			time = 0.42,
			wait = wait,
			fps = 24,
			move = out * tall * 0.2,
			glow = 1.6,
		})
		fx:card("flame", {
			at = at,
			aim = axis,
			size = tall * 0.7,
			tall = tall * 1.08,
			time = 0.3, -- gone before the flame is: alone it reads as a thorn
			wait = wait,
			fadeOut = 0.12,
			move = out * tall * 0.24,
			ink = "soot",
			back = 0.7,
		})
	end
end

-- Drawn crescents of fire that whirl up round a tower, tipped this way and that, each with its black twin.
local function braid(fx: Fx, floor: Vector3, radius: number, tall: number, time: number)
	for i = 1, 5 do
		local lean = round(i, 5, 0.34)
		local cut = {
			at = floor + UP * tall * (0.02 + 0.13 * i),
			dir = (UP + lean).Unit,
			size = radius * (5.6 - 0.45 * i),
			time = time * 0.6,
			wait = 0.06 * i,
			move = UP * tall * 0.12,
			turn = i * 140,
			spin = if i % 2 == 0 then -620 else 620,
			mirror = i % 2 == 0,
			glow = 1.6,
		}
		fx:card("slash", cut)
		local twin = table.clone(cut) :: any
		twin.ink, twin.size, twin.wait, twin.at = "soot", cut.size * 1.15, cut.wait + 0.033, cut.at - UP * 0.5
		fx:card("slash", twin)
	end
end

-- The ground splits from `from` to `to`: glowing cracks run along it and small flames stand up in them.
local function fissure(fx: Fx, from: Vector3, to: Vector3, time: number)
	local along = to - from
	local steps = math.clamp(math.floor(along.Magnitude / 3.5), 1, 12)
	for i = 1, steps do
		fx:after(time * i / steps, function()
			local at = Paint.ground(from + along * i / steps)
			fx:flat("markCrack", {
				at = at + UP * 0.1,
				size = 5,
				time = 0.9,
				color = GOLD,
				glow = 3,
				turn = math.random(360),
				fadeOut = 0.5,
			})
			flame(fx, at, 2 + 2.5 * i / steps, 0.55)
			fx:puff("ember", { at = at, amount = 3, dir = UP, spread = 30 })
		end)
	end
end

-- A white sun that swells open in the air, throbs behind a crown of flames and goes out.
local function secondSun(fx: Fx, at: Vector3, size: number, time: number, wait: number?)
	fx:after(wait or 0.01, function()
		fx:card("burst", { at = at, size = size * 4.4, ink = "soot", time = 0.6, back = 3 })
		fx:card("burst", { at = at, size = size * 3.8, time = 0.5, back = 2, glow = 1.6 })
		fx:solid({
			cf = CFrame.new(at),
			round = true,
			size = Vector3.one * size,
			color = WHITE,
			material = M.Neon,
			time = time,
			rise = 0.25,
			sink = 0.35,
		})
		fx:flat("glow", { at = at, face = true, size = size * 3.4, time = time, color = GOLD, glow = 1.6, alpha = 0.3 })
		fx:flat("circleFire", { at = at, face = true, size = size * 2.4, time = time, spin = 80, glow = 2 })
		local camera = workspace.CurrentCamera
		local view = if camera then camera.CFrame else CFrame.new()
		for i = 1, 9 do
			local a = i / 9 * math.pi * 2
			local way = view.RightVector * math.cos(a) + view.UpVector * math.sin(a)
			fx:card("flame", {
				at = at + way * size * 0.55,
				aim = way,
				size = size * 0.9,
				tall = size * (1.1 + 0.5 * math.random()),
				time = time,
				back = 1,
				wait = 0.12,
			})
		end
		fx:ring({ at = at, from = size * 0.6, to = size * 3, time = 0.4, color = WHITE, thick = size * 0.12 })
		fx:light({ at = at, range = 40, time = time })
	end)
end

-- A blast drawn in order: flash, the burst and its black twin, a wave over the ground, flung fire, a smoke head,
-- flames left standing on broken ground.
local function blast(fx: Fx, power: number)
	local r, floor = fx.radius, Paint.ground(fx.at)
	local low = (fx.at - floor).Magnitude < 7
	local turn = math.random(360)
	fx:puff("glow", { amount = 1, scale = r * 0.5, color = WHITE })
	fx:card("burst", { size = r * 3.1, ink = "soot", back = 2, time = 0.62, wait = 0.05, turn = turn + 20 })
	fx:card("burst", { size = r * 2.7, time = 0.5, turn = turn, from = 0.6, glow = 1.6 })
	fx:card("spark", { size = r * 3.6, time = 0.34, turn = turn, glow = 1.8 })
	fx:puff("streak", { amount = 8 + 10 * power, scale = 0.7 + r * 0.06, color = fx.c.accent })
	fx:ball({ from = r * 0.3, to = r * 0.85, time = 0.12, color = WHITE, alpha = { 0, 0.2, 1 } })
	if power > 0.6 then
		punch(fx, power)
		if low then
			fx:ring({ at = floor + UP * 0.4, from = r * 0.6, to = r * 1.8, time = 0.35, color = GOLD, thick = r * 0.1 })
		end
		fx:after(0.16, function()
			fx:sound("rumble", { volume = 0.35 })
		end)
	end
	fx:after(0.05, function()
		fx:puff("boom", {
			amount = 4 + 7 * power,
			scale = 0.4 + r * 0.09,
			area = r * 0.2,
			speed = { r * 1.5, r * 5 },
		})
		if low then
			fx:card("wave", { at = floor + UP * 0.35, dir = UP, size = r * 3.2, time = 0.42, turn = turn })
		end
	end)
	fx:after(0.16, function()
		for i = 1, if power > 0.6 then 4 else 2 do
			local out = round(i, 4, r * 0.55, turn)
			fx:card("smoke", {
				at = fx.at + out + UP * r * 0.2,
				ink = if i % 2 == 0 then "ash" else "soot",
				size = r * (1.1 + 0.5 * math.random()),
				time = 0.9 + 0.5 * math.random(),
				move = out * 0.5 + UP * r * (0.6 + 0.5 * math.random()),
				back = 1,
				turn = math.random(360),
				spin = 30,
			})
		end
		fx:puff("ember", { amount = 10 * power, area = r * 0.5, dir = UP, spread = 50, life = { 0.7, 1.5 } })
	end)
	if low then
		fx:mark("scorch", { at = floor, size = r * 2.4, time = 4, color = COAL, glow = 0.4 })
		fx:mark("crack", { at = floor, size = r * 2, time = 1.6, color = fx.c.main })
		for i = 1, math.floor(3 + 4 * power) do
			local out = round(i, 3 + 4 * power, r * (0.5 + 0.4 * math.random()), turn)
			flame(fx, floor + out, r * (0.35 + 0.3 * math.random()), 0.6 + 0.7 * math.random(), 0.12)
		end
		if power > 0.6 then
			fx:crater({ radius = r * 0.8, amount = 9, time = 4.5 })
			fx:crater({ radius = r * 0.55, amount = 10, time = 4, slabs = false })
		end
	end
	fx:light({ range = 16 + r * 1.5 })
	fx:shake(0.15 + 0.3 * power, fx.at)
end

-- A flame that shoots up and sinks back.
local function tongue(fx: Fx, at: Vector3, tall: number, lean: Vector3, width: number, time: number?)
	fx:card("flame", {
		at = at,
		stand = true,
		size = math.max(width * 2, tall * 0.6),
		tall = tall * 1.15,
		time = (time or 0.28) + 0.3,
		move = lean,
		fps = 22,
		mirror = math.random() < 0.5,
	})
end

-- A tower of fire: black twin, drawn column, white core, a burst and a wave at its foot.
local function inferno(fx: Fx, floor: Vector3, width: number, tall: number, time: number)
	fx:card("column", {
		at = floor,
		stand = true,
		size = width * 1.35,
		tall = tall * 1.05,
		time = time + 0.1,
		ink = "soot",
		back = 2,
		fadeOut = 0.3,
	})
	fx:card("column", { at = floor, stand = true, size = width, tall = tall, time = time, fadeOut = 0.25, glow = 1.6 })
	fx:pillar({
		at = floor,
		tall = tall * 0.9,
		width = width * 0.22,
		time = time * 0.7,
		color = WHITE,
		strip = "energy",
	})
	if tall > 20 then
		braid(fx, floor, width * 0.5, tall, time + 0.2)
		-- bursts climb the tower, a halo snaps open round it, and the smoke comes last
		for i = 1, 3 do
			local at = floor + UP * tall * (0.12 + 0.24 * i)
			fx:card("burst", { at = at, size = width * (1.9 - 0.3 * i), time = 0.4, wait = 0.05 * i, turn = i * 80 })
			fx:card("smoke", {
				at = at,
				ink = "soot",
				size = width * 1.2,
				time = 1.1,
				move = UP * 6 + round(i, 3, 4),
				wait = time * 0.7 + 0.05 * i,
				turn = i * 110,
			})
		end
		fx:ring({
			at = floor + UP * tall * 0.4,
			from = width * 0.4,
			to = width * 1.8,
			time = 0.4,
			color = WHITE,
			thick = 0.4,
		})
	end
	fx:card("wave", { at = floor + UP * 0.4, dir = UP, size = width * 3.2, time = 0.45 })
	fx:card("wave", { at = floor + UP * 0.6, dir = UP, size = width * 2.4, time = 0.4, wait = 0.18, ink = "soot" })
	for i = 1, 7 do
		flame(fx, floor + round(i, 7, width * 0.62), width * (0.55 + 0.3 * math.random()), time * 1.1, 0.02 * i)
	end
	fx:stream(
		"ember",
		{ at = floor, rate = 50, time = time, area = width * 0.4, dir = UP, spread = 14, speed = { 20, 45 } }
	)
end

-- Fire all over a body: a tall flame behind it, licks in front of the legs.
local function coat(fx: Fx, on: Model | BasePart, tall: number, time: number?, ink: string?, feet: number?)
	-- Three flames round the body make it wide from every side; a low one licks over the front.
	for i = 1, 4 do
		local front = i == 4
		local high = if front then tall * 0.42 else tall * (0.85 + 0.2 * i)
		fx:card("flame", {
			on = on,
			offset = UP * -(feet or 3) + if front then Vector3.zero else round(i, 3, tall * 0.2),
			stand = true,
			size = if front then tall * 0.7 else high * 0.95,
			tall = high,
			time = time,
			back = if front then -1.6 else 1.6,
			fps = 13 + 3 * i,
			mirror = i % 2 == 0,
			ink = ink,
		})
	end
	fx:stream("blaze", { on = on, rate = 12, area = 1.2, height = 3, scale = 0.6, time = time })
end

-- Two white-hot eye slits in front of the face.
local function eyes(fx: Fx, on: Model, time: number?)
	local head = on:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	for _, s in { -1, 1 } do
		fx:solid({
			on = head,
			cf = CFrame.new(s * 0.24, 0.1, -0.64) * CFrame.Angles(0, 0, s * math.rad(16)),
			size = Vector3.new(0.3, 0.1, 0.05),
			color = WHITE,
			material = M.Neon,
			time = time,
			rise = 0.05,
			sink = 0.1,
		})
	end
end

-- The body turns black against its own fire: a white-hot outline and burning eyes.
local function mantle(fx: Fx, on: Model, time: number?)
	fx:aura({ target = on, time = time, color = Color3.fromHex("120a0a"), edge = WHITE, fill = 0.06, line = 0 })
	eyes(fx, on, time)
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
		coat(fx, fx.caster, 8)
		dusk(fx, 1.2, 0.4)
		fx:sigil({ on = fx.caster, offset = UP * -2.8, size = 11, spin = 70, alpha = 0.15 })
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
		fx:card("burst", { at = hand + fx.dir * 2, size = 3.5 + 4 * size, time = 0.3, glow = 1.6 })
		fx:card("wave", { at = hand + fx.dir * 3, dir = fx.dir, size = 4 + 6 * size, time = 0.35 })
		fx:puff("ember", { at = hand, dir = fx.dir, spread = 30, amount = 10 })
		fx:voice("cast", { pitch = 1.1 - 0.15 * size })
	end,
	bolt = function(fx)
		local size = fx.data.size or 1
		sun(fx, size * 1.3)
		fx:stream("ember", { rate = 14, scale = 0.7, dir = -fx.dir, spread = 30 })
		fx:light({ on = fx.part, range = 9 + size * 4 })
	end,
	boltEnd = function(fx)
		fx:strike({ size = 1, dir = -fx.dir })
		fx:card("burst", { size = 7, time = 0.35 })
	end,
	burst = function(fx)
		local power = math.clamp(fx.radius / 11, 0.4, 1)
		blast(fx, power)
		if power > 0.8 then
			inferno(fx, Paint.ground(fx.at), fx.radius * 0.9, fx.radius * 2.6, 0.6)
			secondSun(fx, Paint.ground(fx.at) + UP * fx.radius * 1.4, fx.radius * 0.45, 1.1, 0.3)
			dusk(fx, 0.9)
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
		sun(fx, 0.45)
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
			if i % 3 == 0 then -- the fire climbs the body
				coat(fx, fx.part, 4 + 1.3 * i, nil, nil, 2.6)
			end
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
			fx:card("burst", {
				on = fx.part,
				size = 7 + 7 * k,
				time = 0.36,
				back = -2,
				turn = math.random(360),
				ink = if i % 2 == 0 then "fire" else "soot",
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
				fx:puff("cloud", { at = fx.part.Position, amount = 3, scale = 0.5, color = ASH })
			end
		end)
	end,
	bloom = function(fx)
		local k = math.clamp((fx.radius - 5) / 6, 0, 1)
		blast(fx, 0.5 + 0.5 * k)
		petals(fx, Paint.ground(fx.at), fx.radius * 0.35, 8, fx.radius * (0.8 + 0.4 * k))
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
		fx:slash({ at = foot + UP * 0.3, radius = 6, arc = 190, tilt = 0, width = 2, strip = "flame" })
		fx:card("slash", { at = foot + UP * 0.5 + fx.dir * 2, dir = UP, size = 13, time = 0.35 })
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
			-- Columns that overlap make the thick wall, black behind them; flames break its foot and its top.
			local amount = math.clamp(math.floor(length / 3), 4, 9)
			for i = 0, amount do
				local at = a + dir * length * i / amount
				local tall, wait = 11 + 5 * math.random(), 0.03 * i
				fx:card(
					"column",
					{ at = at, stand = true, size = 9, tall = tall * 1.15, ink = "soot", back = 1.5, wait = wait }
				)
				fx:card("column", {
					at = at,
					stand = true,
					size = 7.5,
					tall = tall,
					wait = wait,
					fps = 16 + 8 * math.random(),
					mirror = i % 2 == 0,
				})
				flame(fx, at + dir * 1.5 + dir:Cross(UP) * 1.2, 5 + 4 * math.random(), nil, 0.05 + wait)
			end
			-- It catches like a fuse: one burst after another, down the seam.
			for i = 0, 5 do
				local at = a + along * i / 5 + UP * 2.5
				fx:card("burst", { at = at, size = 11, time = 0.45, wait = 0.06 * i, turn = i * 70, glow = 1.6 })
				fx:card("burst", {
					at = at,
					size = 13,
					time = 0.55,
					wait = 0.06 * i + 0.033,
					turn = i * 70,
					ink = "soot",
					back = 1.5,
				})
			end
			fx:flat(
				"markScorch",
				{ at = (a + b) / 2 + UP * 0.08, size = length * 1.2, tall = 7, color = COAL, glow = 0.4 }
			)
			fx:stream(
				"ember",
				{ rate = 9, area = length / 3, offset = CFrame.new(along / 2 + UP), dir = UP, spread = 20 }
			)
			fx:voice("cast", { at = (a + b) / 2, volume = 0.8 })
		end)
		fx:light({ on = fx.part, range = 16 })
		fx:hum(nil, 0.7)
		fx:onEnd(function()
			for i = 0, 3 do
				fx:puff("soot", { at = a + dir * length * (i + 0.5) / 4 + UP, amount = 2, color = COAL, scale = 0.8 })
			end
		end)
	end,
	stoked = function(fx)
		fx:puff("boom", { amount = 8, scale = 1.2 })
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
		fx:card("wave", { at = floor + UP * 0.35, dir = UP, size = r * 3, time = 0.4 })
		fx:card("burst", { at = floor + UP * 2, size = r * 2, time = 0.4, back = 1 })
		fx:crater({ radius = r * 0.5, amount = 8, time = 2 })
		petals(fx, floor, r * 0.5, 12, r * 1.5)
		punch(fx, 0.5)
		-- Steam from under the lid.
		for i = 1, 5 do
			local out = round(i, 5, 1, math.random() * 2)
			tongue(fx, floor + out * 2.4, 5, out * 3.6, 1.6, 0.2)
		end
		fx:puff("cloud", { at = floor, amount = 5, area = r * 0.4, color = ASH })
		fx:shake(0.2, fx.at)
		fx:sound("stomp", { volume = 0.6 })
		fx:voice("hit", { volume = 0.7 })
	end,
	kick = function(fx)
		local body = fx.caster
		fx:rush({ time = fx.time, ghosts = 3, width = 1.6, puff = "ember" })
		coat(fx, body, 8, fx.time)
		fx:card("burst", { at = Paint.ground(fx.at) + UP, size = 9, time = 0.4 })
		fx:card("slash", { on = body, size = 13, time = 0.32, wait = 0.08, glow = 1.6, turn = 90 })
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
		dusk(fx, 0.8, 0.5)
		fx:card(
			"smoke",
			{ on = on, ink = "soot", size = 13, time = 0.5, from = 1.3, grow = -0.7, spin = -260, back = 2 }
		)
		fx:card("wave", { on = on, size = 15, time = 0.45, from = 1.2, grow = -0.8, back = 1 })
		fx:stream("mote", { on = on, rate = 60, area = 6, height = 5, inward = true, life = { 0.25, 0.4 } })
		for i = 1, 5 do
			fx:card("slash", {
				on = on,
				dir = (UP + round(i, 5, 0.5)).Unit,
				size = 17 - i,
				time = 0.42,
				wait = 0.04 * i,
				from = 1.3,
				grow = -0.75,
				turn = 72 * i,
				spin = -420,
			})
		end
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
		mantle(fx, on, 0.7)
		fx:flat("glow", { on = on, face = true, size = 5, time = 0.6, color = GOLD, glow = 2.4 })
		coat(fx, on, 9, 0.8)
		fx:card("burst", { on = on, size = 11, time = 0.4, back = 1, glow = 1.6 })
		fx:freeze(0.06)
		fx:sound("guard_hit", { volume = 0.6, pitch = 0.8 })
	end,
	breath = function(fx)
		local mouth = fx.at + UP * 1.4
		local side = fx.dir:Cross(UP)
		local r = fx.radius
		fx:every(0.09, 6, function(i)
			local from = (Paint.where(fx.caster) or fx.at) + UP * 1.4
			fx:puff("boom", {
				at = from + fx.dir * 2.5,
				amount = 9,
				dir = fx.dir,
				spread = 26,
				speed = { r * 1.5, r * 2.6 },
				scale = 1.7,
				life = { 0.35, 0.6 },
			})
			-- The jet: long flames fanned out from the mouth, tips first.
			for lane = -2, 2 do
				local way = (fx.dir + side * (lane * 0.24 + (math.random() - 0.5) * 0.12) + UP * 0.06).Unit
				local long = r * (0.95 - math.abs(lane) * 0.12)
				fx:card("flame", {
					at = from + way * (1 + long * 0.42),
					aim = way,
					size = long * 0.42,
					tall = long,
					time = 0.3,
					wait = 0.012 * math.abs(lane),
					move = way * long * 0.25,
					fps = 24,
					mirror = (i + lane) % 2 == 0,
					glow = 1.5,
				})
			end
			-- Each breath rolls out as a row of bursts that grow as they go.
			for step = 1, 4 do
				local far = r * step / 4
				fx:card(if step % 2 == i % 2 then "burst" else "smoke", {
					at = from + fx.dir * far + side * (math.random() - 0.5) * far * 0.6,
					ink = if step % 2 == i % 2 then "fire" else "soot",
					size = 3 + far * 0.55,
					time = 0.42,
					move = fx.dir * 4 + UP * 1.5,
					wait = 0.035 * step,
					turn = math.random(360),
				})
			end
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
		fx:card(
			"flame",
			{ at = mouth + fx.dir * 2, aim = fx.dir, size = r * 0.55, tall = r * 1.5, time = 0.6, glow = 1.6 }
		)
		dusk(fx, 0.8)
		punch(fx, 0.8)
		fx:shake(0.3)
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
				inferno(fx, Paint.ground(fx.at), 5, 17, 0.5)
				for i = 1, 6 do
					local out = round(i, 6, 1)
					tongue(fx, Paint.ground(fx.at) + out * 1.5, 8, out * 2.4, 1.7)
				end
				fx:flutter("coin", { amount = 9, size = 0.5, speed = 13, up = 20, fall = 40, color = GOLD, glow = 2 })
				fx:sound("trap_go", { volume = 0.6 })
				fx:voice("big", { volume = 0.8 })
			else
				fx:puff("cloud", { amount = 2, scale = 0.5, color = ASH })
			end
		end)
	end,
	zone = function(fx)
		burning(fx)
	end,
}

-- 7 Lantern Hound --------------------------------------------------------------------------------------------------------------------------

local hounds: { [Model]: Creatures.Creature } = setmetatable({}, { __mode = "k" }) :: any -- the one each caster has out

Fire["Lantern Hound"] = {
	cast = function(fx)
		local at = Paint.ground(fx.at + fx.dir * 3)
		fx:sigil({ at = at + UP * 0.1, size = 9, time = 0.9, spin = 60 })
		inferno(fx, at, 4, 13, 0.45)
		fx:sound("summon", { volume = 0.6 })
	end,
	hound = function(fx)
		-- A guardian dog of cooled coal: flame for a mane, a gold lantern at its throat, fire under every paw.
		local hound = Creatures.show(fx, "hound", 1.3)
		hounds[fx.caster] = hound
		hound.step = function(at)
			fx:card("flame", { at = at, stand = true, size = 1.5, tall = 1.9, time = 0.4, fps = 22 })
			fx:puff("ember", { at = at, amount = 2 })
		end
		fx:stream("blaze", { on = hound.core, rate = 9, area = 0.9, height = 1.2, scale = 0.55 })
		fx:light({ on = hound.core, range = 14 })
		fx:onEnd(function()
			if hounds[fx.caster] == hound then
				hounds[fx.caster] = nil
			end
			local at = hound.core.Position
			inferno(fx, Paint.ground(at), 3, 7, 0.35)
			fx:puff("boom", { at = at, amount = 6 })
			fx:puff("mote", { at = at, amount = 12, area = 1.4, color = GOLD })
			fx:sound("vanish", { at = at, volume = 0.4 })
		end)
	end,
	eat = function(fx)
		if hounds[fx.caster] then
			hounds[fx.caster]:bite()
		end
		fx:gather({ at = fx.at + UP, radius = math.max(fx.radius, 4), time = 0.3, color = GOLD })
		fx:puff("ember", { amount = 10 })
		fx:sound("snap", { volume = 0.4, pitch = 0.8 })
	end,
	fed = function(fx)
		if hounds[fx.caster] then
			hounds[fx.caster]:cheer()
		end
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
		fx:card("wave", { at = Paint.ground(fx.at) + UP * 0.4, dir = UP, size = r * 2, time = 0.6, ink = "ash" })
		fx:card("burst", { at = hand, size = 10, time = 0.35 })
		fx:card("burst", { at = hand, size = 13, time = 0.45, ink = "ash", back = 2 })
		fx:sound("clap", { volume = 0.7 })
	end,
	snuff = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		fx:puff("cloud", { at = from, amount = 6, color = SILVER, area = 2 })
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k) + UP * (1 + math.sin(k * math.pi) * 3)
		end, { time = 0.4, width = 1.6, strip = "smoke", color = SILVER, tail = COAL, core = false, life = 0.5 })
	end,
	smoke = function(fx)
		local r = fx.radius
		local floor = Paint.ground(fx.at)
		fx:puff("cloud", { at = floor + UP, amount = 24, area = r * 0.8, scale = 2, color = SILVER })
		for i = 1, 14 do
			local out = round(i, 14, r * (0.45 + 0.45 * math.random()))
			fx:card("smoke", {
				at = floor + out + UP * 1.5,
				ink = "ash",
				size = r * (0.3 + 0.2 * math.random()),
				time = 1.5 + 0.8 * math.random(),
				move = out * 0.35 + UP * 4,
				wait = 0.03 * i,
				turn = math.random(360),
				spin = 20,
			})
		end
		fx:stream("cloud", {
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

local beats: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- when each caster's heart last beat

Fire["Drumming Heart"] = {
	cast = function(fx)
		fx:sound("heartbeat", { volume = 0.8 })
	end,
	heart = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = fx.c.main, edge = fx.c.accent, fill = 0.93, line = 0.35 })
		-- a second heart hangs over the shoulder, on a soft spring, and does what the drum does
		local place: Vector3?, pace = nil, Vector3.zero
		local frame = CFrame.new(fx.at)
		beats[fx.caster] = os.clock()
		Creatures.prop(fx, "heart", nil, function(age, dt)
			local since = os.clock() - (beats[fx.caster] or 0)
			if on.Parent then
				local pivot = on:GetPivot()
				local goal = pivot * Vector3.new(-3.1, 2.5 + 0.15 * math.sin(age * 1.7), 0.6)
				local now = place or goal
				if dt > 0 then
					now, pace = TweenService:SmoothDamp(now, goal, pace, 0.09, math.huge, dt)
				end
				place = now
				frame = CFrame.new(now - UP * 1.5 * (1 - math.min(1, age / 0.25)) ^ 2)
					* pivot.Rotation
					* CFrame.Angles(0, 0.35 + 0.12 * math.sin(age * 0.9), -0.12)
			end
			return frame, PropPoses.heart(since, age)
		end)
		coat(fx, on, 8)
		fx:card("burst", { on = on, size = 13, time = 0.4, back = 1 })
	end,
	beat = function(fx)
		beats[fx.caster] = os.clock()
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
		fx:card(
			"wave",
			{ at = floor + UP * 0.35, dir = UP, size = fx.radius * 2.2, time = 0.36, turn = math.random(360) }
		)
		petals(fx, floor, fx.radius * 0.45, 7, 6 + 3 * fast)
		fx:card("burst", { on = fx.caster, size = 8 + 5 * fast, time = 0.3, back = 1.5, turn = math.random(360) })
		local licks = 4 + math.floor(4 * fast)
		for i = 1, licks do
			local out = round(i, licks, 1, os.clock() * 3)
			tongue(fx, floor + out * fx.radius * 0.6, 3 + 3 * fast, out * 2.5, 1.4, 0.18)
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
		eyes(fx, on)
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
		coat(fx, on, 5)
		fx:card("burst", { on = on, size = 16, time = 0.45, ink = "soot", back = 2 })
		fx:card("burst", { on = on, size = 13, time = 0.38, back = 1 })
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
		dusk(fx, 0.7)
		fx:impact()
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
		-- a hand of cooled coal rushes in from the caster's side and lays its palm on the wound
		local way = (chest - fx.caster:GetPivot().Position) * Vector3.new(1, 0, 1)
		way = if way.Magnitude > 1 then way.Unit else fx.caster:GetPivot().LookVector
		Creatures.prop(fx, "hand", 0.95, function(age)
			local wound = Paint.where(on) or chest
			local frame = CFrame.lookAlong(wound - way * (1.1 + PropPoses.reach(age)), way)
				* CFrame.Angles(0, 0, -0.4)
				* CFrame.new(0, -1.1, 0)
			return frame, PropPoses.hand(age)
		end)
		fx:after(PropPoses.PRESS, function()
			fx:puff("star", { at = chest, amount = 8, color = WHITE })
			fx:card("burst", { at = chest, size = 13, time = 0.4, glow = 1.6, back = 1 })
			fx:card("spark", { at = chest, size = 16, time = 0.34, glow = 1.8 })
			petals(fx, Paint.ground(chest), 2.5, 8, 6)
			coat(fx, on, 9, 0.9)
			fx:puff("cloud", { at = chest, amount = 3, scale = 0.5, color = ASH })
			fx:ring({ at = chest, dir = way, from = 2.4, to = 0.4, time = 0.22, color = GOLD, thick = 0.15 })
			fx:sound("fire_hit", { volume = 0.5, pitch = 1.3 })
		end)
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
		inferno(fx, Paint.ground(fx.at), 9, 32, 0.6)
		local pivot = fx.caster:GetPivot()
		shot(
			fx,
			pivot.Position + pivot.LookVector * 11 + pivot.RightVector * 4 - UP,
			pivot.Position + UP * 1.5,
			66,
			0.7
		)
		dusk(fx, 1)
		fx:tint(GOLD, 0.18)
		fx:impact()
		fx:voice("big", { volume = 0.9 })
	end,
	white = function(fx)
		local on = fx.target or fx.caster
		mantle(fx, on)
		fx:flat("glow", { on = on, face = true, size = 9, color = GOLD, glow = 0.8, alpha = 0.6 })
		-- White heat burns blue at the edge.
		coat(fx, on, 11, nil, "blue")
		coat(fx, on, 7)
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
		fx:card("burst", { size = 5, time = 0.3, turn = math.random(360) })
	end,
	step = function(fx)
		local floor = Paint.ground(fx.at)
		fx:flat("markScorch", { at = floor + UP * 0.07, size = 2.6, color = GOLD, glow = 2.2, fadeOut = 0.8 })
		flame(fx, floor, 3.4)
	end,
	spent = function(fx)
		fx:puff("cloud", { amount = 8, color = ASH, area = 1.4 })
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
		fx:card("flame", { at = from, aim = UP, size = 5, tall = 11, time = 0.5, move = UP * 16 })
		fx:ribbon(function(k)
			return from:Lerp(fx.at, k * k) + bend * math.sin(k * math.pi)
		end, { time = 0.75, width = 2.2, life = 0.4, strip = "flame", puff = "ember" })
	end,
	kiln = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		local sky = floor + UP * 34
		local pivot = fx.caster:GetPivot()
		if (pivot.Position - floor).Magnitude < 120 then
			fissure(fx, pivot.Position, floor, 0.5)
			shot(fx, pivot.Position - pivot.LookVector * 9 + UP * 1, sky, 80, 0.75)
		end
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
		-- A mouth of spinning fire snaps open in the sky.
		fx:ring({ at = sky, from = r * 0.2, to = r * 1.7, time = 0.28, color = WHITE, thick = 0.6 })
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
		dusk(fx, fx.time + 1.2, 0.5)
		for i = 1, 7 do
			local out = round(i, 7, r * 1.1)
			fx:card("smoke", {
				at = sky + out + UP * 6,
				ink = "soot",
				size = r * 1.4,
				time = fx.time + 0.8,
				spin = 24,
				turn = i * 50,
				wait = 0.05 * i,
			})
		end
		-- The sun itself: it swells in the mouth, then falls the last stretch.
		fx:card("burst", { at = sky, size = r * 1.6, time = fx.time, from = 0.1, glow = 1.7, spin = 50 })
		for i = 1, 8 do
			flame(fx, floor + round(i, 8, r), 3 + 2 * math.random(), fx.time * 0.8, 0.1 * i)
		end
		fx:after(fx.time - 0.2, function()
			fx:card("flame", {
				at = sky,
				aim = UP,
				size = r * 1.7,
				tall = r * 3,
				time = 0.26,
				move = UP * -30,
				from = 0.9,
				glow = 1.7,
				fps = 30,
			})
			fx:puff("glow", { at = sky, amount = 1, scale = r * 0.9, color = WHITE })
		end)
		fx:sound("rumble", { at = floor, volume = 0.45 })
	end,
	pour = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		-- Molten colour comes down as one fat stream, then spreads.
		inferno(fx, floor, r * 1.3, 46, 0.9)
		for i = 1, 4 do
			local out = round(i, 4, r * 0.3)
			fx:ribbon(function(k)
				return floor + out * (1 + k) + UP * 34 * (1 - k)
			end, { time = 0.14, width = 3, life = 0.35, strip = "flame" })
		end
		secondSun(fx, floor + UP * 26, r * 0.45, 1.5, 0.35)
		-- Burning stones fall round the edge, one after another.
		for i = 1, 6 do
			local at = Paint.ground(floor + round(i, 6, r * (0.75 + 0.35 * math.random())) + UP * 4)
			local wait = 0.2 + 0.09 * i
			fx:card("flame", {
				at = at + UP * 34,
				aim = UP,
				size = 5,
				tall = 13,
				time = 0.3,
				wait = wait,
				move = UP * -32,
				from = 0.9,
				glow = 1.6,
			})
			fx:after(wait + 0.2, function()
				fx:card("burst", { at = at + UP * 2, size = 8.5, time = 0.42, turn = i * 60, glow = 1.6 })
				fx:card("burst", { at = at + UP * 2, size = 9.6, time = 0.5, turn = i * 60, ink = "soot", back = 1.5 })
				fx:card("wave", { at = at + UP * 0.4, dir = UP, size = 10, time = 0.36 })
				flame(fx, at, 5, 0.8)
			end)
		end
		fx:after(0.08, function()
			blast(fx, 1)
			fx:dome({ at = floor, from = r * 0.3, to = r, time = 0.35, color = GOLD, alpha = { 0.3, 0.6, 1 } })
			for i = 1, 9 do
				local out = round(i, 9, 1)
				tongue(fx, floor + out * r * 0.7, 9, out * 4, 2.6, 0.34)
			end
			fx:crater({ radius = r * 0.9, amount = 14, time = 3.4 })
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
	fx:card("burst", { at = at, size = 16 * power, time = 0.45, back = 1, glow = 1.6 })
	fx:card("wave", { at = floor + UP * 0.35, dir = UP, size = 21 * power, time = 0.42 })
	fx:crater({ at = floor, radius = 4.5 * power, amount = 10, time = 1.2, slabs = false })
	petals(fx, floor, 2.5 * power, 9, 7 * power)
	for i = 1, 8 do
		flame(fx, floor + round(i, 8, 4.5 * power), 4 + 3 * power * math.random(), 0.8 + 0.5 * math.random(), 0.08)
	end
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
		coat(fx, fx.caster, 7.5, fx.time + 0.1)
		fx:card("smoke", { at = Paint.ground(fx.at) + UP * 1.5, ink = "ash", size = 9, time = 0.6 })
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
		inferno(fx, Paint.ground(fx.at), 7, 26, 0.5)
		petals(fx, Paint.ground(fx.at), 3, 10, 7)
		punch(fx, 0.9)
		dusk(fx, 0.8)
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
		for i = 1, 16 do
			flame(fx, floor + round(i, 16, r * 0.95), 4.5 + 3.5 * math.random(), nil, 0.02 * i)
		end
		fx:card("wave", { at = floor + UP * 0.4, dir = UP, size = r * 3, time = 0.5 })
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
			end, { time = 0.55, width = 1.8, life = 0.32, strip = "flame", color = GOLD })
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
		fx:puff("boom", { at = fx:hand(), amount = 5, scale = 0.7 })
		petals(fx, Paint.ground(fx.at), 2.5, 9, 8)
		coat(fx, fx.caster, 7, 0.7)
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
		fx:flat("feather", { on = feather, face = true, size = 3.4, tall = 3.6, color = GOLD, glow = 2.6, spin = 40 })
		fx:flat("glow", { on = feather, face = true, size = 4.6, glow = 1.4, alpha = 0.4 })
		fx:card("flame", { on = feather, trail = true, size = 3.6, tall = 5.5, back = 0.4 })
		fx:ribbon(function()
			return if feather.Parent then feather.Position else start
		end, { time = fx.time, width = 1.2, life = 0.6, strip = "flame" })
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
		inferno(fx, Paint.ground(fx.at), 8, 34, 0.8)
		petals(fx, Paint.ground(fx.at), 4, 12, 7)
		mantle(fx, on, 0.45)
		punch(fx, 0.8)
		-- Two great wings of drawn fire.
		for _, s in { -1, 1 } do
			for i = 1, 4 do
				local way = side * s * (0.5 + 0.25 * i) + UP * (1.25 - 0.32 * i)
				fx:card("flame", {
					at = at + way.Unit * 1.5,
					aim = way,
					size = 5.5,
					tall = 15 - i * 1.4,
					time = 0.9,
					wait = 0.08 + 0.03 * i,
					fps = 20,
					glow = 1.6,
					back = 0.5,
				})
			end
		end
		dusk(fx, 1.1)
		fx:impact()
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
		fx:puff("cloud", { at = fx:hand(), amount = 4, scale = 0.5, color = ASH })
		fx:sound("denied", { volume = 0.5 })
	end,
	warm = warm,
}

-- 17 Ash Double ----------------------------------------------------------------------------------------------------------------------------------------------------------

Fire["Ash Double"] = {
	flare = function(fx)
		inferno(fx, Paint.ground(fx.at), 4.5, 14, 0.3)
		fx:ring({ at = fx.at + UP * 0.3, from = 3.5, to = 0.5, time = 0.18, color = GOLD, thick = 0.2 })
		fx:puff("boom", { amount = 6 })
	end,
	ash = function(fx)
		-- The outline stands a heartbeat, then blows away.
		fx:ghost({ of = fx.caster, time = 1.5, color = ASH, alpha = 0.15, material = M.Slate, drift = UP * 0.5 })
		fx:stream(
			"cloud",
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
		fx:card("smoke", { at = fx.at + UP * 2.5, ink = "ash", size = 8, time = 0.9, move = UP * 3 })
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
			fx:card("burst", { size = 11, time = 0.42, glow = 1.6 })
			fx:card("wave", { at = Paint.ground(fx.at) + UP * 0.4, dir = UP, size = 14, time = 0.36 })
			coat(fx, fx.caster, 8, 0.5)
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
				width = 1.1,
				life = 0.3,
				strip = "flame",
				puff = "blaze",
				rate = 26,
				color = if s < 0 then fx.c.main else GOLD,
			})
			-- The weight itself: a burning head.
			local weight = fx:solid({
				cf = CFrame.new(at(0)),
				round = true,
				size = Vector3.one * 1.3,
				color = WHITE,
				material = M.Neon,
				time = fx.time,
			})
			if weight then
				fx:each(fx.time, function()
					if weight.Parent then
						weight.CFrame = CFrame.new(at(os.clock() - born))
					end
					return nil
				end)
				fx:card(
					"flame",
					{ on = weight, trail = true, size = 4.6, tall = 7.5, time = fx.time, fps = 22, glow = 1.6 }
				)
			end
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
			local under = Paint.ground(Paint.where(body) or fx.at)
			for s = -1, 1, 2 do
				fx:card("slash", {
					on = body,
					offset = UP * (0.4 + 0.5 * s),
					dir = (UP + round(i, 6, 0.18 * s)).Unit,
					size = wide.value * 2.7,
					time = 0.34,
					turn = i * 100 + s * 90,
					spin = 520 * s,
					mirror = s < 0,
					ink = if s < 0 then "soot" else "fire",
					glow = 1.6,
				})
			end
			fx:card("wave", { at = under + UP * 0.35, dir = UP, size = wide.value * 2.6, time = 0.34, turn = i * 70 })
			for step = 1, 4 do
				tongue(fx, under + round(step, 4, wide.value, i * 0.5), 4.5, Vector3.zero, 1.6, 0.16)
			end
			fx:sound("fire_cast", { volume = 0.35, pitch = 1 + 0.05 * (i % 2) })
			return nil
		end)
	end,
	wider = function(fx)
		fx:ring({ from = fx.radius * 0.5, to = fx.radius, time = 0.24, color = GOLD, thick = 0.4 })
		fx:slash({ radius = fx.radius * 0.9, arc = 300, tilt = 6, width = 2.4, strip = "flame", color = GOLD })
		fx:card(
			"wave",
			{ at = Paint.ground(fx.at) + UP * 0.5, dir = UP, size = fx.radius * 2.6, time = 0.42, glow = 1.6 }
		)
		petals(fx, Paint.ground(fx.at), fx.radius * 0.6, 12, fx.radius * 0.7)
		fx:puff("ember", { amount = 16, area = 3 })
		fx:sound("ready", { volume = 0.4 })
	end,
	again = function() end,
}

-- 19 Sleeping Vent --------------------------------------------------------------------------------------------------------------------------------------------------------------

Fire["Sleeping Vent"] = {
	cracks = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		local from = fx.caster:GetPivot().Position
		if (from - floor).Magnitude < 90 then
			fissure(fx, from, floor, math.min(fx.time * 0.5, 0.6))
		end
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
		inferno(fx, floor, r * 1.5, 44, 1)
		secondSun(fx, floor + UP * 22, r * 0.8, 1.7, 0.35)
		dusk(fx, 1.1)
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
			fx:card(
				"burst",
				{ at = at, size = 10 + 4 * math.random(), time = 0.42, turn = math.random(360), glow = 1.6 }
			)
			fx:card("burst", { at = at, size = 15, time = 0.5, wait = 0.033, ink = "soot", back = 1.5 })
			local under = Paint.ground(at)
			if (at - under).Magnitude < 6 then
				for fan = -1, 1 do
					flame(fx, under + Vector3.new(fan * 1.4, 0, fan), if fan == 0 then 9 else 6, 0.45)
				end
			end
			fx:card("smoke", {
				at = at + UP,
				ink = if i % 2 == 0 then "soot" else "ash",
				size = 4.5,
				time = 0.8,
				move = UP * 3,
				wait = 0.12,
			})
			fx:puff("star", { at = at, amount = 5, color = GOLD, speed = { 8, 18 } })
			return nil
		end)
		fx:flutter(
			"page",
			{ amount = 12, size = 0.45, speed = 11, up = 11, fall = 9, time = 1.6, color = RED, glow = 1 }
		)
		fx:ring({ from = 0.6, to = fx.radius, time = 0.2, color = RED, thick = 0.2 })
		fx:puff("cloud", { amount = 3, scale = 0.6, color = ASH })
		fx:shake(0.1, fx.at)
		fx:sound("snap", { volume = 0.6 })
	end,
}

return Fire
