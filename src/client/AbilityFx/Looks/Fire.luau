--!strict
-- How the Fire abilities look: PROTOTYPE. Plain parts and the drawn flames that already exist, enough to read what
-- happens. The final models, motion and sounds replace this file.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Stage = require(Client.WeaponPacks.FateCards.Stage)
local Worn = require(Client.WeaponPacks.FateCards.Worn)
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx
type Look = (Fx) -> ()
type Piece = { at: CFrame, size: Vector3, color: Color3, round: boolean?, dull: boolean? }

local UP = Vector3.yAxis
local WHITE = Color3.fromHex("fffaf0")
local GOLD = Color3.fromHex("ffc94a")
local ORANGE = Color3.fromHex("ff7a2e")
local RED = Color3.fromHex("b3230f")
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

local function flame(fx: Fx, at: Vector3, tall: number, time: number?)
	tall = math.min(tall, 1.5 + 14 * clear(at))
	fx:card("flame", {
		at = at,
		stand = true,
		size = tall * (0.8 + 0.3 * math.random()),
		tall = tall,
		time = time,
		fps = 15 + 7 * math.random(),
		mirror = math.random() < 0.5,
	})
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

-- Fire on a box that the caller moves; it goes on burning where the box has been. The answer puts it out.
local function burning(size: Vector3, tall: number, rate: number): (BasePart, () -> ())
	local part = Kit.part("Burning")
	part.Size = size
	local all = {}
	for i, preset in { "fire", "ember" } do
		local emitter = Kit.emitter(Paint.PUFF[preset], Paint.colors("Fire").main, if i == 1 then tall else 1)
		emitter.Shape, emitter.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		emitter.Rate = if i == 1 then rate else rate * 0.3
		emitter.Enabled = true
		emitter.Parent = part
		all[i] = emitter
	end
	return part, function()
		for _, emitter in all do
			emitter.Enabled = false
		end
		Debris:AddItem(part, 2)
	end
end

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

-- A page leaves the open book, burns, and flies to `to`.
local function page(fx: Fx, to: Vector3, time: number, high: number, smokes: boolean?)
	local palm = hand(fx)
	local from = Worn.place(fx.caster) or (if palm then palm.Position else fx.at)
	local part, out = burning(Vector3.one, if smokes then 1 else 1.4, 60)
	local function where(k: number): Vector3
		return from:Lerp(to, k) + UP * math.sin(k * math.pi) * high
	end
	Stage.fly("Sun", time, function(t)
		local spin = CFrame.Angles(t * 16, 0, t * 5)
		return CFrame.new(where(math.min(1, t / time))) * spin, 1.3
	end)
	if smokes then
		fx:stream("smoke", { on = part, rate = 50, scale = 1.6, dir = UP, spread = 30, color = SMOKE })
	end
	fx:each(time, function(k): boolean?
		part.CFrame = CFrame.new(where(k))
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
			"flame",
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
	sun = ball(2, BLUE),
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
	for i = 1, amount do
		fx:after(math.max(fx.time, 0.03) * i / amount, function()
			flame(fx, from:Lerp(to, i / amount), 3 + size * 1.5, 0.7)
		end)
	end
	fx:light({ range = 12 + size * 3 })
	fx:sound("snap", { volume = 0.4, pitch = 0.8 + size * 0.1 })
end

-- A page of the book has struck: whoever it met burns, and the fire is on all close by.
Fire["Flicked Sun"].page = function(fx)
	local floor, r = Paint.ground(fx.at), fx.radius
	flame(fx, floor, 9, 0.6)
	for i = 1, 6 do
		fx:after(0.05, function()
			flame(fx, floor + round(i, 6, r * 0.65), 5, 0.5)
		end)
	end
	fx:puff("fire", { at = floor + UP * 1.5, amount = 14, area = r * 0.5, dir = UP, spread = 60, scale = 1.4 })
	fx:light({ range = 22 })
	fx:sound("snap", { volume = 0.35, pitch = 1.1 })
end

Fire["Gathering Flame"] = {
	toss = function(fx)
		page(fx, Paint.ground(fx.at) + UP, fx.time, 5)
		fx:sound("snap", { volume = 0.5, pitch = 1.2 })
	end,
	gather = function(fx)
		local part = fx.part
		part.CFrame = CFrame.new(Paint.ground(fx.at))
		local flames = {}
		for i = 1, 36 do
			local piece = Kit.part("Flame")
			piece.Shape = Enum.PartType.Ball
			piece.Material = Enum.Material.Neon
			piece.Color = if i % 3 == 0 then GOLD else ORANGE
			piece.Transparency = 0.35
			flames[i] = piece
		end
		-- a leaning, turning column of fire that follows the hand; ponytail: plain balls until the real flame is made
		fx:each(nil, function(_, dt, age)
			local goal = fx.data.goal
			if typeof(goal) == "Vector3" then
				part.CFrame = CFrame.new(part.Position:Lerp(goal, math.min(1, dt * 12)))
			end
			local r = (fx.data.size or fx.radius) * math.min(1, age * 5)
			for i, piece in flames do
				-- each spark climbs and turns, wide at the foot and thin at the top
				local k = (i / 36 + age * 0.9) % 1
				local wide = r * 0.32 * (1 - 0.75 * k)
				local a = age * 6 + i * 2.4 + k * 5
				local sway = Vector3.new(math.cos(a), 0, math.sin(a)) * r * (0.8 - 0.65 * k)
				local at = part.Position + sway + UP * (wide * 0.4 + k * r * 2)
				piece.Size = Vector3.one * wide
				piece.Transparency = 1 - 0.7 * clear(at)
				piece.CFrame = CFrame.new(at)
			end
			return nil
		end, function()
			for _, piece in flames do
				piece:Destroy()
			end
		end)
		fx:stream("flame", { on = part, rate = 45, area = fx.radius, scale = 2.4, dir = UP, spread = 14 })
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
		page(fx, to, fx.time, 4 + (to - fx.caster:GetPivot().Position).Magnitude * 0.16, true)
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

-- His own body burns, arms and legs first, and a low rim of flames shows how far he burns others. More with each Heat.
local LIMBS = { "Right Arm", "Left Arm", "Right Leg", "Left Leg" }
local function body(fx: Fx)
	local floor = Kit.part("Rim")
	local all: { ParticleEmitter } = {}
	local function burn(
		on: Instance,
		tall: number,
		shape: Enum.ParticleEmitterShape,
		style: Enum.ParticleEmitterShapeStyle
	)
		local emitter = Kit.emitter(Paint.PUFF.fire, Paint.colors("Fire").main, tall)
		emitter.Shape, emitter.ShapeStyle, emitter.Rate = shape, style, 0
		emitter.Enabled = true
		emitter.Parent = on
		table.insert(all, emitter)
	end
	burn(floor, 0.9, Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Surface)
	for _, name in LIMBS do
		local limb = fx.caster:FindFirstChild(name)
		if limb then
			burn(limb, 0.55, Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume)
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
		-- he comes down sword first, and the fire runs out from under him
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
		-- every swing throws the fire off the blade: a fan of flames as wide as the cut that did it
		local r, heat = fx.radius, fx.data.heat or 0
		local arc = math.rad(math.min(fx.data.arc or 100, 340))
		local side = if (fx.data.step or 1) % 2 == 0 then -1 else 1
		local amount = 9 + heat * 2
		for i = 0, amount - 1 do
			local k = i / (amount - 1)
			local out = CFrame.Angles(0, side * arc * (0.5 - k), 0):VectorToWorldSpace(fx.dir)
			fx:after(k * 0.12, function()
				fx:puff("fire", {
					at = fx.at + out * 3.5,
					amount = 5,
					dir = out,
					spread = 9,
					speed = { r * 1.6, r * 4.2 },
					scale = 1 + heat * 0.14,
				})
				fx:puff("ember", { at = fx.at + out * 4, amount = 2, dir = out, spread = 14, speed = { r * 2, r * 5 } })
			end)
		end
		fx:light({ range = 14 + heat * 3 })
		fx:sound("ember_swing", { volume = 0.35 + heat * 0.05, pitch = 1.1 - heat * 0.04 })
	end,
	wave = function(fx)
		front(fx, fx.radius, fx.data.far or 40, fx.time, 12)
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
		local from = hand(fx, "Left")
		local at = if from then from.Position + fx.dir * 2.5 else fx.at
		local speed: any = { r * 1.4, r * 2.2 }
		fx:puff("flame", { at = at, amount = 14, dir = fx.dir, spread = 18, speed = speed, scale = 1 + r * 0.05 })
		fx:puff("ember", { at = at, amount = 5, dir = fx.dir, spread = 20, speed = speed })
	end,
	jaws = function(fx)
		-- two rows of teeth made of fire close over the cone
		local r = fx.radius
		local face = CFrame.lookAlong(Paint.ground(fx.at) + UP * 3, fx.dir)
		for side = -1, 1, 2 do
			local teeth: { Piece } = {}
			for i = -2, 2 do
				table.insert(teeth, {
					at = CFrame.new(i * r * 0.14, side * r * 0.12, -r * (0.75 - 0.05 * i * i)),
					size = Vector3.new(r * 0.09, r * 0.22, r * 0.09),
					color = if i % 2 == 0 then GOLD else ORANGE,
				})
			end
			local started = os.clock()
			model(fx, teeth, function()
				local k = math.min(1, (os.clock() - started) / 0.14)
				return face * CFrame.Angles(side * 0.7 * (1 - k * k), 0, 0), 1
			end, 0.32)
		end
		fx:light({ range = 26 })
		fx:shake(0.25, fx.at)
		fx:sound("snap", { volume = 0.9, pitch = 0.7 })
	end,
}

Fire["Fire Whirl"] = {
	whirl = function(fx)
		-- two turns with the sword out: fire flies off its point all the way round
		local r = fx.radius
		local function spot(k: number): Vector3
			local root = fx.caster.PrimaryPart
			local out = CFrame.Angles(0, k * math.pi * 4, 0):VectorToWorldSpace(fx.dir)
			return (if root then root.Position else fx.at) + out * r * 0.45
		end
		fx:every(0.025, math.floor(fx.time / 0.025), function(i)
			local k = i * 0.025 / fx.time
			for arm = 0, 1 do
				local at = spot(k + arm * 0.25)
				local out = at - spot(k + arm * 0.25 + 0.25)
				fx:puff("fire", { at = at, amount = 4, dir = out, spread = 14, speed = { r, r * 3 }, scale = 1.5 })
				fx:puff("ember", { at = at, amount = 1, dir = out, spread = 20, speed = { r * 2, r * 4 } })
			end
		end)
		for turn = 0, 1 do
			fx:after(turn * fx.time / 2, function()
				local floor = Paint.ground(fx.caster:GetPivot().Position)
				for i = 1, 9 do
					flame(fx, floor + round(i + turn * 0.5, 9, r * (0.6 + 0.25 * turn)), 6, 0.45)
				end
				fx:sound("ember_swing", { volume = 0.6, pitch = 0.8 + turn * 0.1 })
			end)
		end
		fx:mark("scorch", { at = Paint.ground(fx.at), size = r * 1.8, time = 2, color = COAL })
		fx:light({ on = fx.caster.PrimaryPart, range = 34 })
		fx:shake(0.25, fx.at)
	end,
}

Fire["Devour"] = {
	devour = function(fx)
		-- the flames of one body leave it and fly into his chest, one ball for each layer
		local from = point(fx.data.from, fx.at)
		for i = 1, 1 + (fx.data.layers or 0) do
			local started = os.clock() + i * 0.05
			local side = Vector3.new(math.random() - 0.5, math.random(), math.random() - 0.5) * 9
			local spark = {
				at = CFrame.new(),
				size = Vector3.one * 1.3,
				color = if i % 2 == 0 then GOLD else ORANGE,
				round = true,
			}
			model(fx, { spark }, function()
				local k = math.clamp((os.clock() - started) / 0.35, 0, 1)
				local goal = Paint.where(fx.target) or fx.at
				return CFrame.new(from:Lerp(goal, k * k) + side * math.sin(k * math.pi)), 1.1 - 0.5 * k
			end, 0.4 + i * 0.05)
		end
		fx:sound("summon", { volume = 0.35, pitch = 1.4 })
	end,
}

for _, name in { "Leaping Fire", "Hand Dragon", "Fire Whirl", "Devour" } do
	Fire[name].body, Fire[name].lit = body, lit
end

for _, looks in Fire do
	for look, draw in COMMON do
		looks[look] = looks[look] or draw
	end
end

return Fire
