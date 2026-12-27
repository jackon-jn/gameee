--!strict
-- How the Fire abilities look: PROTOTYPE. Plain parts and the drawn flames that already exist, enough to read what
-- happens. The final models, motion and sounds replace this file.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Combat = require(Client.Systems.Combat)
local Burn = require(script.Parent.Parent.Burn)
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx
type Look = (Fx) -> ()
type Piece = { at: CFrame, size: Vector3, color: Color3, round: boolean?, dull: boolean? }

local UP = Vector3.yAxis
local WHITE = Color3.fromHex("fffaf0")
local GOLD = Color3.fromHex("ffc94a")
local ORANGE = Color3.fromHex("ff7a2e")
local RED = Color3.fromHex("b3230f")
local EMBER = Color3.fromHex("e2450c")
local COAL = Color3.fromHex("2a1512")
local SMOKE = Color3.fromHex("4a3b38")
local BLUE = Color3.fromHex("4aa8ff")

-- Shared pieces -------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number): Vector3
	local a = i / amount * math.pi * 2
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

-- 0 to 1: how much of something at this place may show, so that no fire hides the player's own view.
local function clear(at: Vector3): number
	return math.clamp(((workspace.CurrentCamera.CFrame.Position - at).Magnitude - 6) / 18, 0, 1)
end

-- A lick of real fire on the ground, about `tall` studs high.
local function flame(fx: Fx, at: Vector3, tall: number, time: number?)
	tall = math.min(tall, 1.5 + 14 * clear(at))
	local life = time or 0.6
	fx:puff("fire", { at = at + UP * 0.5, amount = 3, scale = tall * 0.35, dir = UP, life = { life * 0.7, life } })
end

-- A model of a few blocks that follows `place` (its size as second answer) until the look ends.
local function model(fx: Fx, pieces: { Piece }, place: () -> (CFrame?, number?), time: number?)
	local parts = {}
	for i, piece in pieces do
		local part = Kit.part("Piece")
		part.Transparency = 0
		part.Color = piece.color
		part.Material = if piece.dull then Enum.Material.Slate else Enum.Material.Neon
		part.Shape = if piece.round then Enum.PartType.Ball else Enum.PartType.Block
		parts[i] = part
	end
	fx:each(time, function(): boolean?
		local cf, size = place()
		if cf then
			for i, piece in pieces do
				parts[i].Size = piece.size * (size or 1)
				parts[i].CFrame = cf * (piece.at.Rotation + piece.at.Position * (size or 1))
			end
		end
		return nil
	end, function()
		for _, part in parts do
			part:Destroy()
		end
	end)
	return parts
end

local function rides(fx: Fx): () -> (CFrame?, number?)
	return function()
		return if fx.part.Parent then fx.part.CFrame else nil, 1
	end
end

local function hand(fx: Fx, side: string?): CFrame?
	local which = side or "Right"
	local arm = fx.caster:FindFirstChild(`{which} Arm`) or fx.caster:FindFirstChild(`{which}Hand`)
	local root = fx.caster.PrimaryPart
	if arm and arm:IsA("BasePart") and root then
		return root.CFrame.Rotation + (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
	end
	return nil
end

local function point(value: any, other: Vector3): Vector3
	return if typeof(value) == "Vector3" then value else other
end

local burning = Burn.on

-- A front of fire that runs over the ground: `half` to each side, `far` studs in `time` seconds.
local function front(fx: Fx, half: number, far: number, time: number, tall: number)
	local start = Paint.ground(fx.at)
	local across = fx.dir:Cross(UP).Unit
	local part, out = burning(Vector3.new(half * 2, 1.5, 2), tall * 0.35, half * 14)
	local rows = 0
	fx:each(time, function(k): boolean?
		local at = Paint.ground(start + fx.dir * far * k + UP * 4)
		part.CFrame = CFrame.lookAlong(at + UP, fx.dir)
		while rows <= k * far / 6 do
			for i = -2, 2 do
				local side = (i + (rows % 2) * 0.5 - 0.25) * half * 0.42
				flame(fx, at + across * side, tall * (0.8 + 0.4 * math.random()), 0.55)
			end
			rows += 1
		end
		return nil
	end, out)
	fx:light({ on = part, range = 40 })
	fx:mark("scorch", { at = start + fx.dir * far * 0.5, size = half * 2, time = 3, color = COAL })
end

-- A crescent of fire, pointed at both ends: dark red under orange under pale gold. `where(k)` gives the middle and the
-- radius of its circle while it travels (k 0 to 1); it opens from one end like the cut, then tears into flames.
type Crescent = {
	arc: number,
	side: number,
	tall: number,
	time: number,
	open: number, -- share of the time until the whole cut is there
	roll: number, -- how much one end is higher than the other
	where: (number) -> (Vector3, number),
}
local BANDS = {
	{ wide = 1.3, color = RED, light = 0, alpha = 0.15 },
	{ wide = 1, color = ORANGE, light = 0.35, alpha = 0 },
	{ wide = 0.45, color = Color3.fromHex("ffd98a"), light = 0.7, alpha = 0.1 },
}
local JOINTS, TEAR = 5, 0.22

local function crescent(fx: Fx, c: Crescent)
	local hub = Kit.part("Crescent")
	hub.Size, hub.CFrame = Vector3.one, CFrame.new(fx.at)
	local points, beams = {}, {}
	for j = 0, JOINTS do
		points[j] = Instance.new("Attachment")
		points[j].Parent = hub
	end
	for i, band in BANDS do
		beams[i] = {}
		for j = 1, JOINTS do
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = points[j - 1], points[j]
			beam.FaceCamera, beam.Segments, beam.LightInfluence = false, 6, 0
			beam.Texture, beam.TextureMode = Kit.T.flameStrip, Enum.TextureMode.Wrap
			beam.TextureLength, beam.TextureSpeed = c.tall * 1.6, -2.5 - i * 0.5
			beam.Color, beam.LightEmission, beam.ZOffset = ColorSequence.new(band.color), band.light, i * 0.05
			beam.Width0, beam.Width1 = 0, 0
			beam.Parent = hub
			beams[i][j] = beam
		end
	end
	local function spot(k: number, middle: Vector3, r: number): (Vector3, Vector3)
		local turn = c.side * c.arc * (0.5 - k)
		local out = CFrame.Angles(0, turn, 0):VectorToWorldSpace(fx.dir)
		return middle + out * r + UP * math.sin(turn) * r * c.roll, out
	end
	local shed = 0
	local life = c.time + TEAR
	fx:each(life, function(_, _, age): boolean?
		local k = math.min(age / c.time, 1)
		local gone = math.clamp((age - c.time) / TEAR, 0, 1)
		local middle, r = c.where(k)
		local head = math.clamp(k / c.open, 0.05, 1)
		local bend = 4 / 3 * math.tan(c.arc * head / JOINTS / 4) * r
		for j = 0, JOINTS do
			local at, out = spot(j / JOINTS * head, middle, r)
			local along = UP:Cross(out) * c.side * -1
			local up = (UP + out * 0.75).Unit
			points[j].WorldCFrame = CFrame.fromMatrix(at, along, up)
		end
		for i, band in beams do
			for j, beam in band do
				local function wide(n: number): number
					return c.tall * BANDS[i].wide * math.sin(math.pi * (n / JOINTS) ^ 1.4) ^ 0.7 * (1 - gone * 0.7)
				end
				beam.Width0, beam.Width1 = wide(j - 1), wide(j)
				beam.CurveSize0, beam.CurveSize1 = bend, bend
				beam.Transparency = NumberSequence.new(math.max(BANDS[i].alpha, gone ^ 0.6))
			end
		end
		-- flames that stay behind, most of them where it tears
		while shed <= age / 0.03 and gone < 1 do
			local at, out = spot((0.12 + 0.76 * math.random()) * head, middle, r)
			fx:puff("jet", {
				at = at,
				amount = if gone > 0 then 3 else 1,
				dir = out + UP * 0.6,
				spread = 25,
				speed = { 4, 14 },
				scale = c.tall * 0.16 * clear(at),
			})
			fx:puff("ember", { at = at, amount = 1, dir = out, spread = 30, speed = { 12, 34 } })
			shed += 1
		end
		return nil
	end, function()
		hub:Destroy()
	end)
end

-- A ball of fire, or of smoke, leaves the head of the held weapon (else the hand) and flies to `to`.
local function throw(fx: Fx, to: Vector3, time: number, high: number, smokes: boolean?)
	local palm = hand(fx)
	local from = Combat.head(fx.caster) or (if palm then palm.Position else fx.at)
	local part, out = burning(Vector3.one, if smokes then 0.7 else 1, 80, "jet")
	if smokes then
		fx:stream("smoke", { on = part, rate = 70, scale = 1.8, dir = UP, spread = 60, color = SMOKE })
	end
	fx:each(time, function(k): boolean?
		part.CFrame = CFrame.new(from:Lerp(to, k) + UP * math.sin(k * math.pi) * high)
		return nil
	end, out)
	fx:puff("ember", { at = from, amount = 12, dir = to - from, spread = 30 })
	fx:light({ on = part, range = 16 })
end

-- Looks that every ability can cause ----------------------------------------------------------------------------------

local COMMON: { [string]: Look } = {
	fuel = function(fx)
		local a, r = Paint.ground(fx.at), fx.radius
		local b = if typeof(fx.data.to) == "Vector3" then Paint.ground(fx.data.to) else a
		local long = (b - a).Magnitude
		local amount = if long > 1 then math.clamp(math.ceil(long / 3), 2, 6) else math.clamp(math.floor(r), 3, 6)
		for i = 1, amount do
			local at = if long > 1 then a:Lerp(b, (i - 0.5) / amount) else a + round(i, amount, r * 0.55)
			flame(fx, at, 2.4 + r * 0.2)
			if long > 1 then
				fx:flat("markScorch", { at = at + UP * 0.06, size = r * 2.4, color = COAL, fadeOut = 0.5 })
			end
		end
		if long <= 1 then
			fx:flat("markScorch", { at = a + UP * 0.06, size = r * 2.3, color = COAL, fadeOut = 0.5 })
		end
		fx:onEnd(function(how)
			if how == "eaten" then
				fx:puff("ember", { at = a:Lerp(b, 0.5) + UP, amount = 14, dir = UP, spread = 30, speed = { 10, 24 } })
			end
		end)
	end,
	flare = function(fx)
		local from = point(fx.data.from, fx.at)
		local time = 0.45
		model(
			fx,
			{ { at = CFrame.new(), size = Vector3.one, color = GOLD, round = true } },
			(function()
				local started = os.clock()
				return function()
					local k = math.min(1, (os.clock() - started) / time)
					local goal = Paint.where(fx.target) or fx.at
					return CFrame.new(from:Lerp(goal, k * k) + UP * math.sin(k * math.pi) * 5), 1
				end
			end)(),
			time
		)
	end,
}

local Fire: { [string]: { [string]: Look } } = {}

-- The mage ------------------------------------------------------------------------------------------------------------

local function ball(size: number, color: Color3): Look
	return function(fx)
		model(fx, {
			{ at = CFrame.new(), size = Vector3.one * size, color = WHITE, round = true },
			{ at = CFrame.new(0, 0, size * 0.35), size = Vector3.one * size * 0.85, color = color, round = true },
		}, rides(fx))
		fx:stream(
			"fire",
			{ on = fx.part, rate = 40, scale = 0.6 + size * 0.3, dir = -fx.dir, spread = 12, color = color }
		)
		fx:light({ on = fx.part, range = 14 })
	end
end

Fire["Flicked Sun"] = {
	cast = function(fx)
		-- the wind-up: a sun grows on the fingers and turns from orange to blue
		local time = Abilities.BY_NAME[fx.name].move.hit or 0.5
		local started = os.clock()
		local parts: { Part }
		parts = model(fx, {
			{ at = CFrame.new(0, 0, -0.8), size = Vector3.one * 1.4, color = ORANGE, round = true },
			{ at = CFrame.new(0, 0, -0.8), size = Vector3.one * 1.5, color = WHITE, round = true },
		}, function()
			local k = math.clamp((os.clock() - started) / time, 0, 1)
			if parts then
				parts[1].Color = ORANGE:Lerp(BLUE, k)
				parts[2].Transparency = 0.6
			end
			return hand(fx), 0.3 + k
		end, time)
		fx:puff("ember", { at = fx:hand(), amount = 10 })
		fx:sound("guard_up", { volume = 0.5, pitch = 1.3 })
	end,
	sun = ball(3.2, BLUE),
}

-- A body catches fire.
local function lit(fx: Fx)
	local at = Paint.ground(Paint.where(fx.target) or fx.at)
	flame(fx, at, 8, 0.6)
	fx:puff("ember", { at = at + UP * 2, amount = 10, dir = UP, spread = 40 })
end

Fire["Flicked Sun"].lit = lit
Fire["Flicked Sun"].run = function(fx)
	-- fire runs over the ground and leaves a line of flames, higher with every body
	local from, to = Paint.ground(point(fx.data.from, fx.at)), Paint.ground(fx.at)
	local size = math.max(1, fx.radius)
	local amount = math.clamp(math.ceil((to - from).Magnitude / 3), 2, 6)
	if size < 1.4 then
		-- the first body: here the sun breaks open and spills
		flame(fx, from, 16, 0.7)
		fx:puff("fire", { at = from + UP * 2, amount = 16, area = 5, dir = UP, spread = 70, scale = 2.6 })
		fx:puff("ember", { at = from + UP * 3, amount = 30, spread = 90, speed = { 14, 34 } })
		fx:mark("scorch", { at = from, size = 14, time = 3, color = COAL })
		fx:light({ range = 40 })
		fx:shake(0.3, from)
		fx:sound("fire_big", { volume = 0.6 })
	end
	for i = 1, amount do
		fx:after(math.max(fx.time, 0.03) * i / amount, function()
			flame(fx, from:Lerp(to, i / amount), 5 + size * 2, 0.7)
		end)
	end
	fx:light({ range = 12 + size * 3 })
	fx:sound("snap", { volume = 0.4, pitch = 0.8 + size * 0.1 })
end

-- The shot of a burning far weapon has struck: whoever it met burns, and the fire is on all close by.
Fire["Flicked Sun"].shot = function(fx)
	local floor, r = Paint.ground(fx.at), fx.radius
	flame(fx, floor, 12, 0.6)
	for i = 1, 6 do
		fx:after(0.05, function()
			flame(fx, floor + round(i, 6, r * 0.65), 8, 0.55)
		end)
	end
	fx:puff("fire", { at = floor + UP * 1.5, amount = 14, area = r * 0.5, dir = UP, spread = 60, scale = 1.4 })
	fx:light({ range = 22 })
	fx:sound("snap", { volume = 0.35, pitch = 1.1 })
end

Fire["Gathering Flame"] = {
	toss = function(fx)
		throw(fx, Paint.ground(fx.at) + UP, fx.time, 5)
		fx:sound("snap", { volume = 0.5, pitch = 1.2 })
	end,
	gather = function(fx)
		local part = fx.part
		part.CFrame = CFrame.new(Paint.ground(fx.at))
		-- a turning column of fire: burning points climb round it and leave their flames behind
		local AMOUNT = 9
		local points, stops = {}, {}
		for i = 1, AMOUNT do
			points[i], stops[i] = burning(Vector3.one * 1.5, 2.6 - i % 3 * 0.5, 30)
		end
		fx:each(nil, function(_, dt, age)
			local goal = fx.data.goal
			if typeof(goal) == "Vector3" then
				part.CFrame = CFrame.new(part.Position:Lerp(goal, math.min(1, dt * 12)))
			end
			local r = (fx.data.size or fx.radius) * math.min(1, age * 5)
			for i, piece in points do
				-- wide at the foot and thin at the top
				local k = (i / AMOUNT + age * 0.9) % 1
				local a = age * 7 + i * 2.4 + k * 5
				local sway = Vector3.new(math.cos(a), 0, math.sin(a)) * r * (0.8 - 0.65 * k)
				piece.CFrame = CFrame.new(part.Position + sway + UP * (1 + k * r * 2))
			end
			return nil
		end, function()
			for _, stop in stops do
				stop()
			end
		end)
		-- the ring that closes shows from how far it draws everyone in
		fx:every(0.11, 8, function(i)
			local out = 20 * (1 - i / 9)
			for n = 1, 6 do
				flame(fx, Paint.ground(part.Position) + round(n + i * 0.35, 6, out), 5 + i, 0.4)
			end
		end)
		fx:stream("fire", { on = part, rate = 45, area = fx.radius, scale = 2.4, dir = UP, spread = 14 })
		fx:stream("ember", { on = part, rate = 30, area = fx.radius * 1.6, dir = UP, spread = 30 })
		fx:light({ on = part, range = 30 })
		fx:sound("trap_set")
		fx:hum(nil, 0.5)
	end,
	flareup = function(fx)
		local floor, r = Paint.ground(fx.at), fx.radius
		for i = 1, 8 do
			flame(fx, floor + round(i, 8, r * 0.7), r * 1.8, 0.8)
		end
		fx:puff("ember", { at = floor + UP * 3, amount = 30, area = r, dir = UP, spread = 40 })
		fx:light({ range = 40 })
		fx:shake(0.25, fx.at)
		fx:sound("trap_go", { volume = 0.6 })
	end,
	lit = lit,
}

Fire["Flashover"] = {
	flash = function(fx)
		-- no blast: the whole floor stands in flames at the same moment, then it is black
		local floor, r = Paint.ground(fx.at), fx.radius
		local hot = math.clamp((fx.data.fires or 0) / 8, 0, 1)
		fx:mark("scorch", { at = floor, size = r * 2, time = 5, color = COAL })
		for ring = 1, 3 do
			local amount = ring * 5
			for i = 1, amount do
				flame(fx, floor + round(i + ring * 0.4, amount, r * (ring - 0.4) / 2.8), 18 + 20 * hot, 0.9)
			end
		end
		fx:puff("ember", { at = floor + UP * 4, amount = 60, area = r, dir = UP, spread = 25 })
		fx:light({ range = 60 })
		fx:shake(0.35 + 0.3 * hot, fx.at)
		fx:sound("trap_go", { volume = 0.9, pitch = 0.8 })
	end,
	smoke = function(fx)
		local to = Paint.ground(fx.at) + UP * 2
		throw(fx, to, fx.time, 4 + (to - fx.caster:GetPivot().Position).Magnitude * 0.16, true)
		fx:sound("guard_up", { volume = 0.5, pitch = 0.8 })
	end,
	cloud = function(fx)
		-- the smoke is the warning: it rolls out to the edge of what will catch, and sparks run in it
		local floor, r = Paint.ground(fx.at), fx.radius
		for i = 1, 14 do
			local out = round(i, 14, 1)
			fx:puff("smoke", {
				at = floor + UP * 2 + out * 3,
				amount = 3,
				dir = out,
				spread = 12,
				speed = { r * 0.9, r * 1.7 },
				scale = 4.5,
				color = SMOKE,
			})
		end
		fx:stream("smoke", { on = fx.part, rate = 40, area = r * 0.8, scale = 5, dir = UP, spread = 20, color = SMOKE })
		fx:stream("ember", { on = fx.part, rate = 60, area = r * 0.8, dir = UP, spread = 40 })
		fx:hum(nil, 0.5)
	end,
	lit = lit,
}

Fire["Wildfire"] = {
	wildfire = function(fx)
		front(fx, fx.radius, fx.data.far or 60, fx.time, 13)
		fx:shake(0.25, fx.at)
		fx:sound("trap_go", { volume = 0.7, pitch = 0.9 })
	end,
	lit = lit,
}

-- The bruiser ---------------------------------------------------------------------------------------------------------

-- His own body burns, arms and legs first, and embers rise from the ground as far as he burns others. More with each Heat.
local LIMBS = { "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
local function body(fx: Fx)
	local floor = Kit.part("Rim")
	local all: { ParticleEmitter } = {}
	local function burn(
		on: Instance,
		preset: any,
		tall: number,
		shape: Enum.ParticleEmitterShape,
		style: Enum.ParticleEmitterShapeStyle
	)
		local emitter = Kit.emitter(preset, Paint.colors("Fire").main, tall)
		emitter.Shape, emitter.ShapeStyle, emitter.Rate = shape, style, 0
		emitter.Enabled = true
		emitter.Parent = on
		table.insert(all, emitter)
	end
	burn(floor, Paint.PUFF.ember, 1, Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Surface)
	for _, name in LIMBS do
		local limb = fx.caster:FindFirstChild(name)
		if limb then
			burn(limb, Paint.PUFF.fire, 0.55, Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume)
		end
	end
	fx:each(nil, function()
		local root = fx.caster.PrimaryPart
		local heat = (fx.caster:GetAttribute("Heat") :: number?) or 0
		if root then
			local reach = 2 * (7 + heat)
			floor.Size = Vector3.new(reach, 0.1, reach)
			floor.CFrame = CFrame.new(Paint.ground(root.Position))
			for i, emitter in all do
				emitter.Rate = heat * (if i == 1 then 12 else 4)
			end
		end
		return nil
	end, function()
		for _, emitter in all do
			emitter.Enabled = false
			Debris:AddItem(emitter, emitter.Lifetime.Max)
		end
		Debris:AddItem(floor, all[1].Lifetime.Max)
	end)
	local root = fx.caster.PrimaryPart
	if root then
		fx:stream("ember", { on = root, rate = 14, dir = UP, spread = 40 })
		fx:light({ on = root, range = 18 })
	end
	fx:hum(nil, 0.35)
end

Fire["Leaping Fire"] = {
	leap = function(fx)
		-- a trail of fire along the way he went
		local from, long = Paint.ground(fx.at), fx.radius
		for i = 1, math.clamp(math.ceil(long / 3), 2, 8) do
			fx:after(fx.time * i * 3 / math.max(long, 3), function()
				flame(fx, from + fx.dir * math.min(long, i * 3), 5, 0.6)
			end)
		end
		fx:puff("ember", { at = from + UP * 2, amount = 14, dir = -fx.dir, spread = 30 })
		fx:sound("snap", { volume = 0.5 })
	end,
	landed = function(fx)
		-- he comes down weapon first, and the fire runs out from under him
		local floor, r = Paint.ground(fx.at), fx.radius
		for ring = 1, 2 do
			fx:after(ring * 0.06 - 0.06, function()
				for i = 1, ring * 5 do
					flame(fx, floor + round(i + ring * 0.5, ring * 5, r * ring * 0.45), 11 - ring * 3, 0.55)
				end
			end)
		end
		for i = 1, 12 do
			local out = round(i, 12, 1)
			fx:puff("fire", {
				at = floor + UP + out * 2,
				amount = 3,
				dir = out,
				spread = 10,
				speed = { r * 2, r * 4 },
				scale = 1.3,
			})
		end
		fx:mark("scorch", { at = floor, size = r * 2, time = 2.5, color = COAL })
		fx:light({ range = 32 })
		fx:shake(0.35, fx.at)
		fx:sound("trap_go", { volume = 0.6, pitch = 1.1 })
	end,
	sweep = function(fx)
		-- every swing throws the fire off the blade: one crescent as wide as the cut that did it
		local r, heat, step = fx.radius, fx.data.heat or 0, fx.data.step or 1
		local side = if step % 2 == 0 then -1 else 1
		crescent(fx, {
			arc = math.rad(math.min(fx.data.arc or 100, 220)),
			side = side,
			tall = 3 + heat * 0.45,
			time = 0.24,
			open = 0.45,
			roll = 0.16 * side,
			where = function(k)
				return fx.at + UP * 0.3, 3.5 + (r - 3.5) * (1 - (1 - k) ^ 2)
			end,
		})
		fx:light({ range = 14 + heat * 3 })
		fx:sound("ember_swing", { volume = 0.35 + heat * 0.05, pitch = 1.1 - heat * 0.04 })
	end,
	wave = function(fx)
		-- the same crescent at its largest, along the ground, with burning ground behind it
		local half, far, start = fx.radius, fx.data.far or 40, Paint.ground(fx.at)
		local arc = math.rad(130)
		local r = half / math.sin(arc / 2)
		crescent(fx, {
			arc = arc,
			side = 1,
			tall = 9,
			time = fx.time,
			open = 0.12,
			roll = 0,
			where = function(k)
				local at = Paint.ground(start + fx.dir * far * k + UP * 4)
				return at + UP * 3.2 - fx.dir * r, r
			end,
		})
		local part, out = burning(Vector3.new(half * 1.5, 1, 2), 1.1, half * 14, "jet")
		fx:each(fx.time, function(k): boolean?
			local at = Paint.ground(start + fx.dir * (far * k - 4) + UP * 4)
			part.CFrame = CFrame.lookAlong(at + UP, fx.dir)
			return nil
		end, out)
		fx:light({ on = part, range = 40 })
		fx:mark("scorch", { at = start + fx.dir * far * 0.5, size = half * 2, time = 3, color = COAL })
		fx:shake(0.35, fx.at)
		fx:sound("trap_go", { volume = 0.8, pitch = 0.85 })
	end,
}

local breathed: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any -- how far the last breath went

local DRAGON: { Piece } = {
	{ at = CFrame.new(0, 0.1, -0.4), size = Vector3.new(1.7, 1.2, 1.8), color = RED, dull = true }, -- skull
	{ at = CFrame.new(0, 0.2, -1.9), size = Vector3.new(1.2, 0.6, 1.6), color = RED, dull = true }, -- upper jaw
	{
		at = CFrame.new(0, -0.55, -1.6) * CFrame.Angles(-0.35, 0, 0),
		size = Vector3.new(1.1, 0.35, 1.7),
		color = COAL,
		dull = true,
	},
	{ at = CFrame.new(0, -0.15, -1.4), size = Vector3.new(0.8, 0.4, 1.4), color = GOLD }, -- fire in the mouth
	{ at = CFrame.new(0.65, 0.5, -1), size = Vector3.new(0.35, 0.25, 0.4), color = WHITE },
	{ at = CFrame.new(-0.65, 0.5, -1), size = Vector3.new(0.35, 0.25, 0.4), color = WHITE },
	{
		at = CFrame.new(0.6, 0.9, 0.6) * CFrame.Angles(0.5, 0, 0),
		size = Vector3.new(0.3, 0.3, 1.6),
		color = GOLD,
		dull = true,
	},
	{
		at = CFrame.new(-0.6, 0.9, 0.6) * CFrame.Angles(0.5, 0, 0),
		size = Vector3.new(0.3, 0.3, 1.6),
		color = GOLD,
		dull = true,
	},
}

Fire["Hand Dragon"] = {
	dragon = function(fx)
		breathed[fx.caster] = nil
		model(fx, DRAGON, function()
			return hand(fx, "Left"), 0.7 + (breathed[fx.caster] or 8) / 35
		end)
		fx:sound("summon", { volume = 0.7 })
		fx:hum(nil, 0.5)
	end,
	breath = function(fx)
		local r = fx.radius
		breathed[fx.caster] = r
		-- one unbroken stream until the next breath; `speed` counts per scale, so the flames end where the cone ends
		local thick = r / 26
		fx:every(0.03, 7, function()
			local from = hand(fx, "Left")
			local at = if from then from.Position + fx.dir * 2.5 else fx.at
			local speed = { r * 1.9 / thick, r * 2.5 / thick }
			fx:puff("jet", { at = at, amount = 4, dir = fx.dir, spread = 11, speed = speed, scale = thick })
			fx:puff("ember", { at = at, amount = 1, dir = fx.dir, spread = 16, speed = { r * 1.4, r * 2.2 } })
		end)
	end,
	jaws = function(fx)
		-- two rows of fire, one from above and one from the ground, snap shut over the cone and spill along it
		local r = fx.radius
		local face = CFrame.lookAlong(Paint.ground(fx.at) + UP * 3, fx.dir)
		for side = -1, 1, 2 do
			for i = -2, 2 do
				local tooth, out = burning(Vector3.one * 1.2, 0.9, 90, "jet")
				local rest = Vector3.new(i * r * 0.16, side * 0.8, -r * (0.7 - 0.05 * i * i))
				fx:each(0.16, function(k): boolean?
					tooth.CFrame = face * CFrame.Angles(side * 0.7 * (1 - k * k), 0, 0) * CFrame.new(rest)
					return nil
				end, out)
			end
		end
		fx:after(0.14, function()
			local shut = face.Position + fx.dir * r * 0.65
			fx:puff("jet", { at = shut, amount = 30, area = r * 0.35, dir = fx.dir, spread = 50, scale = 2 })
			fx:puff("ember", { at = shut, amount = 30, dir = fx.dir, spread = 70, speed = { 20, 45 } })
		end)
		fx:light({ range = 26 })
		fx:shake(0.25, fx.at)
		fx:sound("snap", { volume = 0.9, pitch = 0.7 })
	end,
}

Fire["Fire Whirl"] = {
	whirl = function(fx)
		-- two turns with the weapon out: each is one long cut of fire, the second wider, and flames fly off its point
		local r = fx.radius
		local turn = fx.time / 2
		local function middle(): Vector3
			local root = fx.caster.PrimaryPart
			return if root then root.Position else fx.at
		end
		for i = 0, 1 do
			fx:after(i * turn, function()
				local wide = r * (0.6 + 0.3 * i)
				crescent(fx, {
					arc = math.pi * 1.9,
					side = 1,
					tall = 6,
					time = turn,
					open = 1,
					roll = 0.06,
					where = function()
						return middle(), wide
					end,
				})
				fx:sound("ember_swing", { volume = 0.6, pitch = 0.8 + i * 0.1 })
			end)
		end
		fx:every(0.025, math.floor(fx.time / 0.025), function(i)
			local out = CFrame.Angles(0, -i * 0.025 / turn * math.pi * 1.9, 0):VectorToWorldSpace(-fx.dir)
			fx:puff(
				"jet",
				{ at = middle() + out * r * 0.5, amount = 4, dir = out, spread = 16, speed = { r, r * 1.8 } }
			)
		end)
		fx:mark("scorch", { at = Paint.ground(fx.at), size = r * 1.2, time = 1, color = COAL })
		fx:light({ on = fx.caster.PrimaryPart, range = 34 })
		fx:shake(0.25, fx.at)
	end,
}

Fire["Devour"] = {
	devour = function(fx)
		-- the flames of one body are pulled off it and stream into his chest, one tongue for each layer
		local from = point(fx.data.from, fx.at)
		for i = 1, math.min(1 + (fx.data.layers or 0), 5) do
			local side = Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 9
			fx:after((i - 1) * 0.05, function()
				local part, out = burning(Vector3.one * 0.2, 0.32, 110, "jet")
				part.CFrame = CFrame.new(from)
				fx:each(0.35, function(k): boolean?
					local goal = Paint.where(fx.target) or fx.at
					part.CFrame = CFrame.new(from:Lerp(goal, k * k) + side * math.sin(k * math.pi))
					return nil
				end, out)
			end)
		end
		fx:sound("summon", { volume = 0.35, pitch = 1.4 })
	end,
}

-- The assassin --------------------------------------------------------------------------------------------------------

-- A tongue of fire that flies from one place to a body (or a place) in `time` seconds.
local function tongue(fx: Fx, from: Vector3, goal: () -> Vector3, time: number, high: number, size: number)
	local part, out = burning(Vector3.one * 0.2, size, 110, "jet")
	part.CFrame = CFrame.new(from)
	fx:each(time, function(k): boolean?
		part.CFrame = CFrame.new(from:Lerp(goal(), k) + UP * math.sin(k * math.pi) * high)
		return nil
	end, out)
end

local function to(fx: Fx): () -> Vector3
	return function()
		return Paint.where(fx.target) or fx.at
	end
end

-- He himself is a streak of fire for as long as the dash lasts: one flat line, thin, gone at once.
local function streak(scale: number, sound: string, pitch: number): Look
	return function(fx)
		local steps = math.max(2, math.floor(fx.time / 0.016))
		fx:every(fx.time / steps, steps, function()
			local root = fx.caster.PrimaryPart
			if root then
				local at = root.Position
				fx:puff("jet", { at = at, amount = 5, dir = -fx.dir, spread = 8, speed = { 6, 24 }, scale = scale })
				fx:puff("ember", { at = at, amount = 3, dir = -fx.dir, spread = 30, speed = { 10, 30 } })
			end
		end)
		fx:light({ on = fx.caster.PrimaryPart, range = 20 })
		fx:sound(sound, { volume = 0.5, pitch = pitch })
	end
end

Fire["Spark Jump"] = { spark = streak(1, "snap", 1.4) }

Fire["White Cut"] = {
	cast = function(fx)
		-- the warning: sparks are drawn into one white point on the weapon
		local time = Abilities.BY_NAME[fx.name].move.hit or 0.3
		local started = os.clock()
		model(fx, { { at = CFrame.new(), size = Vector3.one, color = WHITE, round = true } }, function()
			local head = Combat.head(fx.caster) or fx:hand()
			return CFrame.new(head), 1.7 - 1.3 * math.clamp((os.clock() - started) / time, 0, 1)
		end, time)
		fx:light({ on = fx.caster.PrimaryPart, range = 18 })
		fx:sound("guard_up", { volume = 0.5, pitch = 1.7 })
	end,
	whiteCut = function(fx)
		-- one thin upright cut that runs away from him, white in the middle, fire thrown to both sides
		local from = point(fx.data.from, fx.at)
		local goal = point(fx.data.to, from + fx.dir * 16)
		local way = goal - from
		local face = CFrame.lookAlong(from, way)
		model(fx, {
			{ at = CFrame.new(), size = Vector3.new(0.18, 5.5, way.Magnitude), color = WHITE },
			{ at = CFrame.new(0, -0.4, 0), size = Vector3.new(0.5, 3.6, way.Magnitude * 0.94), color = ORANGE },
		}, function()
			return face * CFrame.new(0, 0, -way.Magnitude / 2), 1
		end, 0.09)
		for i = 1, 8 do
			local at = from:Lerp(goal, i / 8)
			for side = -1, 1, 2 do
				local dir = face.RightVector * side + UP * 0.5
				fx:puff("jet", { at = at, amount = 3, dir = dir, spread = 14, speed = { 10, 26 }, scale = 0.9 })
			end
		end
		fx:light({ range = 26 })
		fx:shake(0.35, from)
		fx:sound("ember_swing", { volume = 0.8, pitch = 0.7 })
	end,
	deepCut = function(fx)
		-- the cut stays open in the body: one bright line, and fire runs out of it
		local target = fx.target
		local started = os.clock()
		model(fx, {
			{ at = CFrame.Angles(0, 0, 0.5), size = Vector3.new(0.22, 3.4, 0.22), color = WHITE },
			{ at = CFrame.Angles(0, 0, 0.5), size = Vector3.new(0.45, 2.8, 0.16), color = ORANGE },
		}, function()
			local at = Paint.where(target)
			if not at or os.clock() - started > 4 then
				return CFrame.new(0, -500, 0), 0.01
			end
			local flat = (fx.caster:GetPivot().Position - at) * Vector3.new(1, 0, 1)
			local out = if flat.Magnitude > 0.1 then flat.Unit else fx.dir
			return CFrame.lookAlong(at + out * 1.2, out), 1 + 0.12 * math.sin(os.clock() * 20)
		end, 4)
		fx:every(0.12, 32, function()
			local at = Paint.where(target)
			if at then
				fx:puff("ember", { at = at, amount = 2, dir = UP, spread = 60 })
			end
		end)
		lit(fx)
		fx:sound("fire_big", { volume = 0.5, pitch = 1.3 })
	end,
}

local threads: { [Model]: any } = setmetatable({}, { __mode = "k" }) :: any -- the smoke thread each one is tied to now
Fire["Relight"] = {
	out = function(fx)
		-- a blown-out flame: smoke where he stood, no fire
		local from = point(fx.data.from, fx.at)
		fx:puff("smoke", { at = from, amount = 16, area = 2, dir = UP, spread = 40, scale = 2.4, color = SMOKE })
		fx:puff("ember", { at = from, amount = 16, dir = UP, spread = 60 })
		fx:puff("smoke", { at = fx.at, amount = 8, area = 1.5, dir = UP, spread = 30, scale = 1.6, color = SMOKE })
		fx:sound("summon", { volume = 0.5, pitch = 1.5 })
	end,
	thread = function(fx)
		-- the thread of smoke between him and the one who burns, with a glow that runs along it
		local last = fx.at
		local caster = fx.caster
		threads[caster] = fx
		fx:every(0.06, math.floor(fx.time / 0.06), function(i)
			if threads[caster] ~= fx then
				return
			end
			local root = caster.PrimaryPart
			last = Paint.where(fx.target) or last
			if root then
				local from = root.Position
				for step = 1, 6 do
					local k = (step + math.random()) / 7
					local at = from:Lerp(last, k) + UP * math.sin(k * 9 + i * 0.2) * 0.6
					fx:puff("smoke", { at = at, amount = 1, dir = UP, spread = 20, scale = 0.7, color = SMOKE })
				end
				fx:puff("ember", { at = from:Lerp(last, (i % 10) / 10), amount = 3, dir = UP, spread = 60 })
			end
		end)
	end,
	threadEnd = function(fx)
		threads[fx.caster] = nil
	end,
	relight = streak(0.8, "trap_go", 1.3), -- small: the camera flies through this trail
}

Fire["Snuffed Out"] = {
	lunge = streak(0.8, "snap", 0.9),
	snuff = function(fx)
		-- the flames are torn off the body into his hand, it closes, and only smoke is left
		local from = Paint.where(fx.target) or fx.at
		local layers = fx.data.layers or 0
		for _ = 1, 3 + layers * 2 do
			local side = Vector3.new(math.random() - 0.5, math.random() * 0.9, math.random() - 0.5) * 6
			tongue(fx, from + side, function()
				local palm = hand(fx, "Left")
				return if palm then palm.Position else fx.at
			end, 0.16, 0, 0.4 + layers * 0.08)
		end
		fx:after(0.18, function()
			fx:puff("ember", { at = from, amount = 14 + layers * 10, spread = 180, speed = { 16, 30 + layers * 8 } })
			fx:puff(
				"smoke",
				-- small: the body stands between the camera and the caster, large smoke blacks out the screen
				{ at = from, amount = 5 + layers, area = 1.5, dir = UP, scale = 0.8 + layers * 0.1, color = SMOKE }
			)
			fx:shake(0.15 + layers * 0.08, from)
			fx:sound("trap_go", { volume = 0.4 + layers * 0.1, pitch = 1.2 - layers * 0.1 })
		end)
	end,
}

-- The trickster -------------------------------------------------------------------------------------------------------

-- A tumbling lump: dark crust, orange inside.
-- A glowing core under a rough black crust: the first piece is the core, so its colour can change.
local function lump(size: number): { Piece }
	local pieces: { Piece } = { { at = CFrame.new(), size = Vector3.one * size, color = EMBER, round = true } }
	for i = 1, 9 do
		local up = 1 - (i - 0.5) * 2 / 9
		local turn = CFrame.Angles(0, i * 2.4, 0) * CFrame.Angles(math.asin(up), 0, 0)
		table.insert(pieces, {
			at = turn * CFrame.new(0, 0, -size * 0.3) * CFrame.Angles(i, i * 2, 0),
			size = Vector3.new(0.52, 0.46, 0.5) * size,
			color = COAL,
			dull = true,
		})
	end
	return pieces
end

local function coalBall(fx: Fx)
	local started = os.clock()
	local where = rides(fx)
	model(fx, lump(1.6), function()
		local at = where()
		return if at then at * CFrame.Angles((os.clock() - started) * 7, 0.6, 0) else nil, 1
	end)
	fx:stream("ember", { on = fx.part, rate = 40, dir = UP, spread = 50 })
	fx:light({ on = fx.part, range = 14 })
end
Fire["Hot Coal"] = {
	coal = coalBall,
	coalLies = coalBall,
	coalHit = function(fx)
		lit(fx)
		fx:sound("snap", { volume = 0.5, pitch = 1.2 })
	end,
	coalHop = function(fx)
		tongue(fx, point(fx.data.from, fx.at), to(fx), fx.time, 5, 0.9)
		fx:sound("snap", { volume = 0.35, pitch = 1.6 })
	end,
	coalOn = function(fx)
		-- it jumps from hand to hand over the head of whoever holds it, faster and whiter until it cracks
		local started = os.clock()
		local time = math.max(fx.time, 0.5)
		local parts: { Part }
		parts = model(fx, lump(1.8), function()
			local age = os.clock() - started
			local k = math.clamp(age / time, 0, 1)
			local at = Paint.where(fx.target) or fx.part.Position
			if parts then
				parts[1].Color = EMBER:Lerp(WHITE, k)
			end
			local hop = math.abs(math.sin(age * (6 + 8 * k)))
			return CFrame.new(at + UP * (3.6 + hop * 1.6)) * CFrame.Angles(age * 5, age * 7, 0), 1 + 0.3 * k
		end)
		fx:stream("ember", { on = fx.part, rate = 30, dir = UP, spread = 60 })
		fx:light({ on = fx.part, range = 14 })
	end,
	crack = function(fx)
		-- it splits: glowing pieces fall to all sides, no blast
		local at = to(fx)() + UP * 2
		for i = 1, 7 do
			local out = round(i, 7, 5 + math.random() * 3)
			tongue(fx, at, function()
				return Paint.ground(at + out)
			end, 0.35, 3, 0.5)
		end
		flame(fx, Paint.ground(at), 12, 0.7)
		fx:puff("ember", { at = at, amount = 40, spread = 180, speed = { 14, 40 } })
		fx:light({ range = 26 })
		fx:shake(0.3, at)
		fx:sound("fire_big", { volume = 0.6, pitch = 1.3 })
	end,
}

Fire["Hotfoot"] = {
	skip = function(fx)
		-- low flames that skip like flat stones over water
		local start, far = Paint.ground(fx.at), fx.data.far or 50
		local across = fx.dir:Cross(UP).Unit
		for lane = -1, 1 do
			local part, out = burning(Vector3.one * 0.4, 0.8, 90, "jet")
			fx:each(fx.time, function(k): boolean?
				local at = Paint.ground(start + fx.dir * far * k + across * lane * fx.radius * 0.7 + UP * 4)
				part.CFrame = CFrame.new(at + UP * (0.4 + 2 * math.abs(math.sin(k * 14 + lane))))
				return nil
			end, out)
		end
		local rows = math.floor(far / 6)
		fx:every(fx.time / rows, rows, function(i)
			for lane = -1, 1 do
				local at = Paint.ground(start + fx.dir * i * 6 + across * lane * fx.radius * 0.7 + UP * 4)
				flame(fx, at, 2.5, 0.4)
			end
		end)
		fx:sound("ember_swing", { volume = 0.6, pitch = 1.2 })
	end,
	feet = function(fx)
		-- the feet burn, and every step leaves a small flame on the ground
		local last = Vector3.zero
		fx:every(0.1, math.floor(fx.time / 0.1), function(): boolean?
			local at = Paint.where(fx.target)
			if not at then
				return false
			end
			local floor = Paint.ground(at)
			fx:puff("fire", { at = floor + UP * 0.6, amount = 2, area = 1.2, dir = UP, spread = 20, scale = 0.7 })
			if (floor - last).Magnitude > 2.5 then
				last = floor
				flame(fx, floor, 3, 0.8)
			end
			return nil
		end)
	end,
	feetOut = function(fx)
		local at = Paint.ground(to(fx)())
		fx:puff("smoke", { at = at + UP, amount = 5, dir = UP, spread = 30, scale = 1, color = SMOKE })
	end,
	step = function(fx)
		fx:puff("ember", { at = Paint.ground(to(fx)()) + UP, amount = 6, dir = UP, spread = 50 })
	end,
	climb = function(fx)
		-- it climbs from the feet over the whole body
		fx:every(0.05, 7, function(i)
			local floor = Paint.ground(to(fx)())
			local at = floor + UP * i * 0.9
			fx:puff("fire", { at = at, amount = 5, area = 1.8, dir = UP, spread = 25, scale = 1.2 + i * 0.12 })
		end)
		fx:light({ range = 24 })
		fx:shake(0.2, fx.at)
		fx:sound("trap_go", { volume = 0.5, pitch = 1.2 })
	end,
}

Fire["Stolen Fire"] = {
	thief = streak(0.6, "ember_swing", 1.3),
	snatch = function(fx)
		-- their fire is torn off and flies after his weapon, one tongue for each flame
		local from = point(fx.data.from, fx.at)
		for i = 1, 1 + (fx.data.layers or 0) do
			fx:after(i * 0.04, function()
				tongue(fx, from + UP * (i * 0.6 - 1), function()
					return Combat.head(fx.caster) or fx.at
				end, 0.28, 2, 0.45)
			end)
		end
		fx:puff("smoke", { at = from, amount = 5, dir = UP, spread = 30, scale = 1.4, color = SMOKE })
		-- and burns at its point until the next hit
		if not fx.caster:GetAttribute("StolenLook") then
			fx.caster:SetAttribute("StolenLook", true)
			fx:after(0.3, function()
				local part, out = burning(Vector3.one * 0.3, 0.5, 90, "jet")
				fx:each(6, function(): boolean?
					local head = Combat.head(fx.caster)
					if head then
						part.CFrame = CFrame.new(head)
					end
					return if fx.caster:GetAttribute("StolenFire") then nil else false
				end, function()
					fx.caster:SetAttribute("StolenLook", nil)
					out()
				end)
			end)
		end
		fx:sound("summon", { volume = 0.35, pitch = 1.6 })
	end,
	handOver = function(fx)
		-- all of it goes into one body
		local from = Combat.head(fx.caster) or point(fx.data.from, fx.at)
		local layers = fx.data.layers or 1
		for i = 1, math.min(10, 2 + layers) do
			local side = round(i, 6, 1.5)
			fx:after(i * 0.015, function()
				tongue(fx, from + side, to(fx), 0.12, 1, 0.7)
			end)
		end
		fx:after(0.12, function()
			local at = Paint.ground(to(fx)())
			flame(fx, at, 8 + layers, 0.7)
			fx:puff("ember", { at = at + UP * 2, amount = 10 + layers * 5, dir = UP, spread = 80, speed = { 14, 36 } })
			fx:shake(0.12 + layers * 0.03, at)
		end)
		fx:light({ range = 26 })
		fx:sound("fire_big", { volume = 0.35 + layers * 0.04, pitch = 1.2 })
	end,
}

Fire["Smoke in Their Eyes"] = {
	haze = function(fx)
		-- thick, low, wet smoke that rolls out from the weapon and stays below his own camera
		local floor, r = Paint.ground(fx.at), fx.radius
		for i = 1, 16 do
			local out = round(i, 16, 1)
			fx:puff("smoke", {
				at = floor + UP * 1.5 + out * 2,
				amount = 3,
				dir = out,
				spread = 10,
				speed = { r * 0.8, r * 1.8 },
				scale = 3.6,
				color = SMOKE,
			})
		end
		fx:stream(
			"smoke",
			{ on = fx.part, rate = 60, area = r * 0.85, scale = 3.4, dir = UP, spread = 14, color = SMOKE }
		)
		fx:stream("ember", { on = fx.part, rate = 14, area = r * 0.8, dir = UP, spread = 40 })
		fx:shake(0.25, fx.at)
		fx:sound("trap_set", { volume = 0.8, pitch = 0.6 })
	end,
	choke = function(fx)
		local at = to(fx)() + UP * 1.6
		fx:puff("smoke", { at = at, amount = 3, dir = UP, spread = 60, scale = 1, color = COAL })
	end,
	astray = function(fx)
		-- the blow that went to the wrong one: a short flash of sparks from him to his neighbour
		local from = point(fx.data.from, fx.at)
		local goal = to(fx)()
		fx:puff("ember", { at = goal, amount = 18, dir = goal - from, spread = 40, speed = { 16, 34 } })
		fx:sound("ember_swing", { volume = 0.4, pitch = 1.5 })
	end,
}

for _, name in { "Leaping Fire", "Hand Dragon", "Fire Whirl", "Devour" } do
	Fire[name].body = body
end

for _, looks in Fire do
	looks.lit = looks.lit or lit
	for look, draw in COMMON do
		looks[look] = looks[look] or draw
	end
end

return Fire
