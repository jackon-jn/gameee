--!strict
-- How each Nature ability looks and sounds: [ability][look name](fx). Looks that are not written here use ../Default.
local Paint = require(script.Parent.Parent.Paint)

local Nature: { [string]: { [string]: (Paint.Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local CREAM = Color3.fromHex("f6ffd6")
local LEAF = Color3.fromHex("7ed957")
local MOSS = Color3.fromHex("4f9a3f")
local DEEP = Color3.fromHex("2c7a3f")
local PINK = Color3.fromHex("ff9ec4")
local ROSE = Color3.fromHex("ff6fa3")
local GOLD = Color3.fromHex("ffcf5c")
local AMBER = Color3.fromHex("ffa62b")
local WOOD = Color3.fromHex("8a6a45")
local BARK = Color3.fromHex("5f4a34")
local LILAC = Color3.fromHex("cdaaff")
local WHITE = Color3.fromHex("ffffff")

-- Point `i` of `amount` on a level circle.
local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
end

-- The same look with its white heart painted over, for things that are matter and not light.
local function plain(fx: Paint.Fx, color: Color3): Paint.Fx
	local palette = setmetatable({ core = color }, { __index = fx.c })
	return setmetatable({ c = palette }, { __index = fx }) :: any
end

-- A stem, rope or root between two places. Beams shine three times brighter than their colour, so it is darkened first.
local function vine(fx: Paint.Fx, a: Paint.Place, b: Paint.Place, o: Paint.BeamOptions)
	local color = (o.color or MOSS):Lerp(Color3.new(), 0.62)
	o.color = color
	plain(fx, color):beam(a, b, o)
end

local function leaves(fx: Paint.Fx, at: Vector3, amount: number, speed: number?)
	fx:flutter("leaf", { at = at, amount = amount, speed = speed or 9, up = 9, size = 0.8, fall = 12, color = LEAF })
end

local function petals(fx: Paint.Fx, at: Vector3, amount: number, speed: number?)
	fx:flutter("petal", {
		at = at,
		amount = amount,
		speed = speed or 5,
		up = 6,
		size = 0.6,
		fall = 5,
		swirl = 0.3,
		time = 1.8,
		color = PINK,
	})
end

-- A clump of leaves: three rough balls that swell out of nothing.
local function clump(fx: Paint.Fx, at: Vector3, size: number, color: Color3, time: number?)
	for i = 1, 3 do
		local wide = size * (0.7 + 0.15 * i)
		fx:solid({
			cf = CFrame.new(at + round(i, 3, size * 0.36, at.X) + UP * (0.12 * i * size)),
			size = Vector3.one * wide,
			color = color:Lerp(CREAM, 0.1 * i),
			material = M.Grass,
			round = true,
			rise = 0.35,
			time = time,
		})
	end
end

local function trunk(fx: Paint.Fx, at: Vector3, tall: number, wide: number, color: Color3?, lean: number?)
	fx:solid({
		cf = CFrame.new(at) * CFrame.Angles(0, at.X, lean or 0) * CFrame.new(0, tall / 2, 0),
		size = Vector3.new(wide, tall, wide),
		column = true,
		color = color or WOOD,
		material = M.Wood,
		rise = 0.35,
	})
end

-- A sprout, after three seconds a bush, after six a small tree in blossom.
local function growing(fx: Paint.Fx)
	local at = fx.at
	fx:mark("flowers", { at = at, size = 5, color = LEAF, alpha = 0.2 })
	trunk(fx, at, 1.6, 0.22, LEAF)
	for _, side in { -1, 1 } do
		fx:flat("leaf", {
			at = at + UP * 1.7,
			offset = Vector3.new(side * 0.45, 0, 0),
			face = true,
			size = 1.3,
			turn = side * -40,
			color = LEAF,
			glow = 1.2,
		})
	end
	local function burst(size: number)
		fx:sound("breath", { at = at, volume = 0.25, pitch = 1.5 })
		leaves(fx, at + UP * size, 3, 6)
		fx:puff("mote", { at = at + UP * size, amount = 6, color = CREAM, speed = { 2, 6 } })
	end
	fx:after(3, function()
		if fx.alive then
			clump(fx, at + UP * 0.9, 2.3, LEAF)
			burst(1.5)
		end
	end)
	fx:after(6, function()
		if fx.alive then
			trunk(fx, at, 5, 0.7)
			clump(fx, at + UP * 5.4, 4, LEAF)
			clump(fx, at + UP * 7.4, 2.4, PINK)
			burst(5)
			petals(fx, at + UP * 6, 5)
		end
	end)
	fx:onEnd(function(how)
		if how == "burn" then
			fx:puff("flame", { at = at + UP, amount = 8, color = AMBER })
			fx:puff("smoke", { at = at + UP * 2, amount = 5, color = BARK })
		else
			leaves(fx, at + UP, 3, 4)
		end
	end)
end

-- Leaves or petals that open like a flower turned to the camera.
local function rosette(
	fx: Paint.Fx,
	picture: string,
	at: Vector3,
	size: number,
	color: Color3,
	time: number,
	glow: number?
)
	local camera = workspace.CurrentCamera
	local side = if camera then camera.CFrame.RightVector else Vector3.xAxis
	local high = if camera then camera.CFrame.UpVector else UP
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		fx:flat(picture, {
			at = at + (side * math.sin(a) + high * math.cos(a)) * size * 0.32,
			face = true,
			size = size * 0.55,
			from = 0.15,
			time = time,
			turn = math.deg(a),
			color = color,
			glow = glow or 1.4,
		})
	end
end

-- What follows a thrown thing.
local function trail(fx: Paint.Fx, width: number, color: Color3, strip: string)
	local part, last = fx.part, fx.part.Position
	fx:ribbon(function()
		if part.Parent then
			last = part.Position
		end
		return last
	end, { time = math.min(fx.time, 6), width = width, life = 0.3, color = color, strip = strip })
end

-- An unseen part that follows a path for as long as the look lasts, for pictures to ride on.
local function rider(fx: Paint.Fx, path: (age: number) -> Vector3): BasePart
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency, part.Size = 1, Vector3.one * 0.2
	part.Position = path(0)
	part.Parent = workspace.CurrentCamera
	fx:each(fx.time, function(_, _, age): boolean?
		part.Position = path(age)
		return not fx.alive
	end, function()
		part:Destroy()
	end)
	return part
end

-- A small prick: two thorns' worth of light and a leaf.
local function prick(fx: Paint.Fx)
	fx:puff("glow", { amount = 1, scale = 0.6, color = LEAF })
	fx:puff("ember", { amount = 4, color = LEAF, scale = 0.8 })
	leaves(fx, fx.at, 1, 4)
	fx:sound("snap", { volume = 0.15, pitch = 1.5 })
end

Nature["Seed Sling"] = {
	cast = function(fx)
		fx:voice("cast")
		fx:gather({ at = fx:hand(1), radius = 3.5, time = 0.2, color = LEAF, puff = "mote" })
		fx:spiral({
			on = fx.caster,
			from = 2.4,
			to = 2.8,
			up = 1.5,
			turns = 1,
			axis = fx.dir:Cross(UP),
			time = 0.16,
			width = 0.8,
			life = 0.18,
			strip = "vine",
			color = LEAF,
		})
	end,
	seed = function(fx)
		trail(fx, 1.3, LEAF, "vine")
		fx:solid({
			on = fx.part,
			size = Vector3.one * 0.9,
			round = true,
			color = GOLD,
			material = M.Wood,
			spin = 700,
			rise = 0.02,
		})
		fx:stream("mote", { on = fx.part, rate = 26, color = CREAM })
		fx:flat("glow", { on = fx.part, face = true, size = 2.6, color = LEAF, glow = 1.4, alpha = 0.35 })
	end,
	seedEnd = function(fx)
		plain(fx, LEAF):strike({ size = 1.7, puff = "mote", sound = "nature_hit" })
		rosette(fx, "leaf", fx.at + UP * 1.5, 7, LEAF, 0.6)
		leaves(fx, fx.at, 8, 12)
		petals(fx, fx.at, 3)
	end,
	sprout = growing,
	shoulder = function(fx)
		for i = 1, 3 do
			fx:after((i - 1) * 1.6, function()
				if fx.alive then
					fx:flat("leaf", {
						on = fx.part,
						offset = Vector3.new(0.7 * (i - 2), 2 + 0.5 * (i % 2), 0),
						face = true,
						size = 1 + 0.3 * i,
						turn = (i - 2) * -45,
						color = LEAF,
						glow = 1.3,
					})
					fx:puff("mote", { at = fx.part.Position + UP * 2, amount = 5, color = CREAM })
					fx:sound("breath", { at = fx.part.Position, volume = 0.2, pitch = 1.6 })
				end
			end)
		end
		fx:after(4.8, function()
			if fx.alive then
				petals(fx, fx.part.Position + UP * 2, 5)
			end
		end)
	end,
	prick = prick,
}

Nature["Vine Swing"] = {
	rope = function(fx)
		local anchor = fx.at
		local body = fx.caster
		fx:voice("cast")
		fx:sound("dash", { volume = 0.4 })
		local function hand(): Vector3
			return Paint.hand(body, 1)
		end
		vine(
			fx,
			hand,
			anchor,
			{ width = 1.5, time = 0.6, color = LEAF, strip = "vine", taper = false, sag = 1.6, wave = 0.5, grow = 0.08 }
		)
		vine(
			fx,
			hand,
			anchor,
			{ width = 0.9, time = 0.6, color = MOSS, strip = "vine", taper = false, sag = -0.6, wave = 0.7, grow = 0.1 }
		)
		clump(fx, anchor, 1.8, LEAF, 0.7)
		leaves(fx, anchor, 8, 9)
		rosette(fx, "leaf", anchor, 5, LEAF, 0.45)
		fx:spiral({
			on = body,
			from = 2.6,
			to = 1,
			up = 3.5,
			turns = 1.5,
			time = 0.3,
			width = 0.8,
			strip = "vine",
			color = LEAF,
			core = false,
		})
	end,
	swing = function(fx)
		fx:rush({ of = fx.caster, time = fx.time, color = LEAF, width = 1.2, ghosts = 0 })
		fx:every(0.09, 5, function()
			local root = fx.caster.PrimaryPart
			if root then
				leaves(fx, root.Position + UP * 2, 1, 3)
			end
		end)
		fx:after(fx.time, function()
			local root = fx.caster.PrimaryPart
			if root then
				fx:puff("dust", { at = Paint.ground(root.Position), amount = 5, color = LEAF, area = 1.5 })
				leaves(fx, root.Position, 6, 12)
				fx:ring({ at = Paint.ground(root.Position), from = 1, to = 5, time = 0.35, color = LEAF, thick = 0.15 })
				fx:sound("land", { at = root.Position, volume = 0.3 })
			end
		end)
	end,
}

Nature["Sweet Bloom"] = {
	cast = function(fx)
		fx:voice("cast")
		fx:puff("mote", { at = fx:hand(1), amount = 10, color = GOLD, speed = { 1, 4 } })
	end,
	-- The stalk, and one fruit that swells and brightens as it hangs.
	fruit = function(fx)
		local at = Paint.ground(fx.at)
		local top = at + UP * 4.6
		fx:mark("flowers", { at = at, size = 7, color = PINK, alpha = 0.15 })
		trunk(fx, at, 5, 0.3, MOSS, -0.12)
		vine(
			fx,
			at + Vector3.new(0.6, 5, 0),
			top,
			{ width = 0.35, color = MOSS, strip = "vine", sag = -0.8, taper = false }
		)
		for i = 1, 4 do
			fx:flat("leaf", {
				at = at + UP * (1 + i * 0.9) + round(i, 4, 0.7),
				face = true,
				size = 2.6,
				turn = if i % 2 == 0 then 55 else -55,
				color = LEAF,
				glow = 1.2,
			})
		end
		rosette(fx, "petal", top - UP * 0.9, 6.5, ROSE, fx.time, 1.2)
		petals(fx, top, 6, 6)
		fx:spiral({
			at = at,
			from = 3.2,
			to = 0.6,
			up = 5,
			turns = 1.5,
			time = 0.5,
			width = 0.8,
			strip = "vine",
			color = LEAF,
			core = false,
		})
		local hung = rider(fx, function(age)
			return top + Vector3.new(math.sin(age * 1.6) * 0.25, -0.9 + math.sin(age * 3) * 0.12, 0)
		end)
		fx:solid({
			on = hung,
			size = Vector3.one * 2.1,
			round = true,
			color = GOLD:Lerp(PINK, 0.35),
			material = M.SmoothPlastic,
			rise = 7,
		})
		fx:flat(
			"glow",
			{ on = hung, face = true, size = 7.5, color = GOLD, glow = 1.6, from = 0.25, fadeIn = 6, alpha = 0.25 }
		)
		fx:stream("mote", { on = hung, rate = 5, color = GOLD })
		fx:light({ on = hung, range = 11, color = GOLD, power = 1.2 })
		fx:onEnd(function(how)
			if how == "break" then
				fx:puff("drop", { at = hung.Position, amount = 14, color = PINK })
				fx:sound("splash_small", { at = hung.Position, volume = 0.4 })
			end
			leaves(fx, top, 3, 4)
		end)
	end,
	juice = function(fx)
		local target = fx.target
		local ripe: number = fx.data.scale or 0.5
		fx:sound("heal")
		if target then
			for i = 1, 2 do
				fx:spiral({
					on = target,
					from = 3,
					to = 1.2,
					up = 4,
					phase = i / 2,
					turns = 1.3,
					time = 0.7,
					width = 0.5 + 0.4 * ripe,
					life = 0.4,
					strip = "ribbon",
					color = if i == 1 then GOLD else PINK,
				})
			end
			fx:aura({ target = target, time = 0.8, color = GOLD })
			petals(fx, Paint.where(target) or fx.at, 3 + math.floor(6 * ripe), 4)
		end
		fx:ring({ from = 1, to = 6, time = 0.5, color = GOLD, thick = 0.15 })
	end,
}

Nature["Bamboo Vault"] = {
	-- Jointed green stalks; the tall one leans the way you went.
	bamboo = function(fx)
		local at = fx.at
		fx:voice("cast")
		fx:mark("crack", { at = at, size = 6, color = DEEP, time = 3 })
		local base = CFrame.lookAlong(at, fx.dir * Vector3.new(1, 0, 1)) * CFrame.Angles(math.rad(-14), 0, 0)
		for joint = 0, 4 do
			fx:after(joint * 0.03, function()
				fx:solid({
					cf = base * CFrame.new(0, 1.5 + joint * 3, 0),
					size = Vector3.new(0.95 - joint * 0.1, 2.9, 0.95),
					column = true,
					color = LEAF:Lerp(GOLD, 0.12 * joint),
					material = M.SmoothPlastic,
					rise = 0.08,
				})
				fx:solid({
					cf = base * CFrame.new(0, 3 + joint * 3, 0),
					size = Vector3.new(1.15 - joint * 0.1, 0.2, 1.15),
					column = true,
					color = DEEP,
					material = M.SmoothPlastic,
					rise = 0.08,
				})
			end)
		end
		for i = 1, 3 do
			local foot = at + round(i, 3, 1.6, 0.6)
			trunk(fx, foot, 3 + 2 * i, 0.45, LEAF:Lerp(DEEP, 0.2 * i), 0.08 * i)
			fx:flat("leaf", {
				at = foot + UP * (3 + 2 * i),
				face = true,
				size = 2,
				tall = 0.7,
				turn = 40 * (i - 2),
				color = LEAF,
				glow = 1.2,
			})
		end
		-- Kaguya-hime was found inside a shining stalk.
		fx:flat("glow", { at = at + UP * 5, face = true, size = 5, color = GOLD, glow = 1.6, alpha = 0.3, time = 1.4 })
		leaves(fx, at + UP * 9, 6, 8)
	end,
	vault = function(fx)
		fx:sound("dash")
		fx:rush({ of = fx.caster, time = 0.4, color = LEAF, width = 1.2, ghosts = 0 })
	end,
	kick = function(fx)
		fx:strike({ size = 2.2, dir = fx.dir, puff = "ember", sound = "nature_big" })
		fx:ring({ from = 1.5, to = fx.radius + 2, time = 0.3, color = LEAF, thick = 0.06 })
		fx:mark("crack", { size = 9, color = DEEP, time = 2 })
		leaves(fx, fx.at + UP, 8, 16)
		fx:puff("dust", { amount = 8, area = 3, color = CREAM })
		fx:shake(0.35)
	end,
}

Nature["Jaw Flower"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.4 })
		fx:puff("dust", { at = Paint.ground(fx.caster:GetPivot().Position + fx.dir * 2), amount = 4, color = WOOD })
	end,
	patch = function(fx)
		local at = fx.at
		fx:mark("flowers", { at = at, size = 12, color = PINK, alpha = 0, glow = 1.3 })
		fx:mark("flowers", { at = at, size = 8, color = CREAM, alpha = 0.1, glow = 1.2 })
		for i = 1, 6 do
			local p = at + round(i, 6, 3.2, 0.4)
			trunk(fx, p, 1.4, 0.2, LEAF)
			fx:solid({
				cf = CFrame.new(p + UP * 1.6),
				size = Vector3.one * 1.1,
				round = true,
				color = if i % 2 == 0 then PINK else ROSE,
				material = M.SmoothPlastic,
				rise = 0.4,
			})
			fx:solid({
				cf = CFrame.new(p + UP * 2.05),
				size = Vector3.one * 0.55,
				round = true,
				color = GOLD,
				material = M.SmoothPlastic,
				rise = 0.5,
			})
		end
		fx:stream("mote", { at = at + UP, rate = 3, area = 3, color = PINK })
		-- Grown: the ground under it starts to look like teeth.
		fx:after(10, function()
			if fx.alive then
				fx:flat(
					"ringBroken",
					{ at = at + UP * 0.15, size = 11, spin = 8, color = ROSE, glow = 1.2, alpha = 0.3 }
				)
			end
		end)
	end,
	-- Eight petals fold up from the ground and shut.
	jaws = function(fx)
		local at, radius = Paint.ground(fx.at), fx.radius
		fx:sound("trap_go")
		for i = 1, 8 do
			local out = round(i, 8, radius)
			fx:ribbon(function(k)
				local a = k * math.pi * 0.46
				return at + out * math.cos(a) + UP * (math.sin(a) * radius * 1.3)
			end, {
				time = 0.13,
				width = radius * 0.7,
				life = 0.75,
				strip = "ribbon",
				color = if i % 2 == 0 then ROSE else Color3.fromHex("e8468a"),
				flat = out.Unit,
				tail = Color3.fromHex("a81f63"),
				bright = 1.5,
				core = false,
			})
		end
		fx:after(0.12, function()
			local top = at + UP * 3
			plain(fx, ROSE):strike({ at = top, size = 2.2, puff = "ember", sound = "nature_big" })
			fx:puff("mist", { at = top, amount = 8, color = GOLD, scale = 1.4 })
			petals(fx, top, 12, 14)
			rosette(fx, "petal", top + UP * 2, 9, ROSE, 0.6)
			fx:ring({ at = at, from = 2, to = radius * 1.8, time = 0.3, color = PINK, thick = 0.2 })
			fx:shake(0.35, at)
		end)
	end,
	bite = prick,
}

Nature["Sleep Pollen"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.5, pitch = 0.8 })
		for i = 1, 4 do
			fx:after(i * 0.06, function()
				fx:puff("mist", {
					at = fx:hand(if i % 2 == 0 then 1 else -1),
					amount = 3,
					color = Color3.fromHex("9a5cff"),
					scale = 1,
				})
			end)
		end
	end,
	haze = function(fx)
		local at, radius = fx.at, fx.radius
		fx:mark("flowers", { at = at, size = radius * 2, color = LILAC, alpha = 0.2 })
		fx:flat(
			"ringSoft",
			{ at = at + UP * 0.2, size = radius * 2.1, color = LILAC, glow = 1, alpha = 0.35, spin = 6 }
		)
		fx:stream("mist", {
			at = at + UP * 1.5,
			rate = 20,
			area = radius * 0.85,
			color = Color3.fromHex("9a5cff"),
			scale = 2.8,
			speed = { 0.3, 1.2 },
			life = { 1.4, 2.4 },
		})
		fx:stream("mote", { at = at + UP * 2, rate = 12, area = radius * 0.9, color = CREAM, speed = { 0.2, 1 } })
		-- A drowsy moon hangs over it.
		fx:flat("moon", {
			at = at + UP * 8,
			face = true,
			size = 6,
			from = 0.3,
			fadeIn = 0.6,
			turn = -20,
			bob = 0.4,
			color = Color3.fromHex("b07cff"),
			glow = 1.5,
		})
		-- Poppies nod round the rim.
		for i = 1, 7 do
			local p = Paint.ground(at + round(i, 7, radius * 0.8))
			trunk(fx, p, 2.6, 0.2, MOSS, 0.15)
			fx:solid({
				cf = CFrame.new(p + UP * 2.7),
				size = Vector3.one * 1.4,
				round = true,
				color = LILAC:Lerp(ROSE, 0.4),
				material = M.SmoothPlastic,
				rise = 0.5,
			})
		end
		fx:every(1, 6, function()
			petals(fx, at + round(math.random(8), 8, radius * 0.5) + UP * 4, 1, 1)
		end)
		fx:hum("poison_loop", 0.12)
		fx:onEnd(function(how)
			if how == "clear" then
				fx:puff(
					"mist",
					{ at = at + UP * 2, amount = 14, color = LILAC, speed = { 14, 26 }, area = radius * 0.6 }
				)
			end
		end)
	end,
	drowsy = function(fx)
		if fx.target then
			fx:flat("moon", { on = fx.target, offset = UP * 4, face = true, size = 1.8, color = LILAC, bob = 0.3 })
			fx:puff("mote", { at = fx.at + UP * 3, amount = 5, color = LILAC })
			fx:sound("chime_soft", { volume = 0.2, pitch = 0.7 })
		end
	end,
}

Nature["Sticky Bark"] = {
	bark = function(fx)
		fx:voice("cast", { pitch = 0.75 })
		fx:sound("guard_up", { volume = 0.4 })
		fx:aura({ target = fx.caster, color = BARK, edge = AMBER, fill = 0.75, line = 0.05 })
		-- For a blink the body is an old tree, and sap runs round it.
		fx:figure("tree", {
			at = fx.at + fx.dir * 3 + UP * 2.5,
			size = 12,
			time = 0.6,
			from = 0.6,
			color = MOSS,
			glow = 1.3,
		})
		for i = 1, 2 do
			fx:spiral({
				on = fx.caster,
				from = 2.8,
				to = 2.2,
				up = 4,
				phase = i / 2,
				turns = 1.2,
				time = 0.5,
				width = 0.7,
				life = 0.5,
				strip = "ink",
				color = AMBER,
				core = false,
			})
		end
		-- Five plates on the front and the sides: the back stays open, so its owner can be seen.
		for i = 1, 5 do
			fx:solid({
				on = fx.part,
				cf = CFrame.Angles(0, math.rad(48 * (i - 3)), 0)
					* CFrame.new(0, -0.7 + 0.5 * (i % 2), -2)
					* CFrame.Angles(math.rad(8), 0, 0),
				size = Vector3.new(1.4, 2.7, 0.35),
				color = BARK:Lerp(WOOD, 0.2 * (i % 3)),
				material = M.Wood,
				rise = 0.08,
				sink = 0.15,
			})
		end
		fx:puff("mote", { at = fx.at, amount = 14, area = 2, color = AMBER })
	end,
	sap = function(fx)
		local target, from = fx.target, fx.data.from :: Vector3
		if not target then
			return
		end
		fx:sound("counter")
		fx:voice("hit", { volume = 0.5 })
		for i = 1, 4 do
			vine(
				fx,
				from + round(i, 4, 1) + UP * (i * 0.5 - 1),
				target,
				{ width = 0.55, time = 1, color = AMBER, strip = "ink", sag = 0.6 + 0.4 * i, taper = false }
			)
		end
		fx:aura({ target = target, time = 1, color = AMBER, fill = 0.45 })
		fx:puff("drop", { at = fx.at, amount = 14, color = AMBER, speed = { 4, 14 } })
		fx:shatter({ at = from, amount = 6, size = 0.7, speed = 18, color = BARK, material = M.Wood })
		plain(fx, AMBER):strike({ size = 2.8, dir = fx.at - from, puff = "ember" })
	end,
}

Nature["Leaf Face"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.5 })
		leaves(fx, fx.caster:GetPivot().Position, 8, 6)
	end,
	-- A round shrub with a carved smile that only shows from close by.
	shrub = function(fx)
		local part = fx.part
		fx:sound("vanish", { volume = 0.35 })
		for i = 1, 7 do
			local out = if i == 7 then UP * 1.1 else round(i, 6, 1.5) - UP * (0.9 + 0.3 * (i % 2))
			fx:solid({
				on = part,
				cf = CFrame.new(out),
				size = Vector3.one * (2.9 + 0.35 * (i % 3)),
				color = MOSS:Lerp(CREAM, 0.12 + 0.1 * (i % 4)),
				material = M.Grass,
				round = true,
				rise = 0.25,
			})
		end
		fx:figure("mask", {
			on = part,
			offset = UP * 0.2 + fx.dir * 2.6,
			size = 2.4,
			color = CREAM,
			glow = 1.6,
			alpha = 0.25,
			fadeIn = 1,
		})
		for i = 1, 5 do
			fx:solid({
				on = part,
				cf = CFrame.new(round(i, 5, 2.4) + UP * (0.5 * (i % 3) - 0.4)),
				size = Vector3.one * 0.45,
				color = PINK,
				material = M.SmoothPlastic,
				round = true,
				rise = 0.8,
			})
		end
		fx:every(1, 8, function()
			fx:puff("mote", { at = part.Position + UP, amount = 2, color = LEAF, area = 2 })
		end)
		fx:onEnd(function()
			leaves(fx, part.Position + UP, 12, 14)
			fx:sound("appear", { at = part.Position, volume = 0.35 })
		end)
	end,
}

Nature["Bramble Reel"] = {
	lash = function(fx)
		local target = fx.target
		local body = fx.caster
		local held: Paint.Place = if target then target else fx.at
		local function hand(): Vector3
			return Paint.hand(body, 1)
		end
		fx:voice("cast")
		vine(fx, hand, held, {
			width = 1.1,
			time = fx.time,
			color = MOSS,
			strip = "vine",
			taper = false,
			wave = 1,
			sag = 0.5,
			grow = 0.13,
		})
		vine(fx, hand, held, {
			width = 0.4,
			time = fx.time,
			color = ROSE,
			strip = "rope",
			taper = false,
			wave = -1,
			sag = 0.5,
			grow = 0.13,
		})
		if not target then
			return
		end
		fx:after(0.13, function()
			fx:sound("snap", { at = Paint.where(target), volume = 0.5 })
			for i = 1, 2 do
				fx:spiral({
					on = target,
					from = 2.1,
					to = 1.7,
					up = 1.5,
					phase = i / 2,
					turns = 1.5,
					time = 0.25,
					width = 0.7,
					life = 0.35,
					strip = "vine",
					color = MOSS,
				})
			end
			leaves(fx, fx.at, 5, 10)
		end)
		fx:every(0.1, 5, function(i)
			local at = Paint.where(target)
			if at and i > 2 then
				fx:puff("dust", { at = Paint.ground(at), amount = 3, color = WOOD })
				leaves(fx, at - UP, 1, 4)
			end
		end)
	end,
}

Nature["Flower Crown"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.5, pitch = 1.2 })
		for i = 1, 3 do
			fx:after(i * 0.1, function()
				petals(fx, fx:hand(if i % 2 == 0 then 1 else -1), 2, 2)
			end)
		end
	end,
	crown = function(fx)
		local target = fx.target
		if not target then
			return
		end
		fx:sound("buff")
		fx:flat(
			"markFlowers",
			{ on = target, offset = UP * 2.25, size = 2.7, spin = 40, color = PINK, glow = 1.1, double = true }
		)
		fx:flat("ringThin", {
			on = target,
			offset = UP * 2.15,
			size = 2.5,
			spin = -40,
			color = LEAF,
			glow = 1.4,
			double = true,
			alpha = 0.2,
		})
		for i = 1, 6 do
			fx:flat("petal", {
				on = target,
				offset = UP * 2.35 + round(i, 6, 0.95),
				face = true,
				size = 0.75,
				turn = i * 60,
				color = if i % 2 == 0 then ROSE else CREAM,
				bob = 0.05,
			})
		end
		fx:ring({ from = 4, to = 1, time = 0.35, color = PINK, thick = 0.15 })
		fx:spiral({
			on = target,
			from = 2.4,
			to = 1.2,
			up = 4,
			turns = 1.5,
			time = 0.6,
			width = 0.6,
			life = 0.35,
			strip = "ribbon",
			color = PINK,
		})
		fx:every(0.45, nil, function()
			local at = Paint.where(target)
			if at then
				petals(fx, at + UP * 2, 1, 1.5)
			end
		end)
		fx:onEnd(function()
			local at = Paint.where(target)
			if at then
				petals(fx, at + UP * 2.4, 8, 8)
			end
		end)
	end,
	flowers = growing,
}

Nature["Wrong Way Prints"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.45 })
	end,
	-- Pairs of prints: they flash toward you, turn on the heel and lead away.
	prints = function(fx)
		local dir = fx.dir * Vector3.new(1, 0, 1)
		local side = dir.Unit:Cross(UP)
		local turn = math.deg(math.atan2(dir.X, dir.Z))
		for i = 1, 8 do
			fx:after(0.07 * i, function()
				local at = Paint.ground(fx.at + dir * (i * 3.4 - 2) + side * (if i % 2 == 0 then 0.8 else -0.8))
					+ UP * 0.12
				fx:flat("petal", {
					at = at,
					size = 2,
					tall = 1.9,
					turn = turn + 180,
					spin = 360,
					time = 0.5,
					color = CREAM,
					alpha = 0.2,
				})
				fx:puff("mote", { at = at, amount = 3, color = LEAF })
				fx:sound("tick", { at = at, volume = 0.15, pitch = 0.8 + 0.06 * i })
				fx:after(0.45, function()
					fx:flat("petal", {
						at = at,
						size = 2.3,
						tall = 1.9,
						turn = turn,
						time = 7,
						color = LEAF,
						glow = 2.2,
						alpha = 0,
					})
					fx:flat("spark", { at = at + dir.Unit * 2.6, size = 1.1, time = 7, color = GOLD, alpha = 0.1 })
				end)
			end)
		end
	end,
	-- The wood itself points the wrong way.
	misled = function(fx)
		fx:flat("ringBroken", { at = fx.at + UP * 0.15, size = 12, spin = -30, color = LEAF, glow = 1, alpha = 0.55 })
	end,
	lost = function(fx)
		if fx.target then
			fx:flat(
				"eye",
				{ on = fx.target, offset = UP * 4, face = true, size = 1.8, spin = 200, time = 1.4, color = LEAF }
			)
			leaves(fx, fx.at + UP * 3, 2, 3)
		end
	end,
}

Nature["Screaming Root"] = {
	cast = function(fx)
		fx:voice("cast", { pitch = 0.8 })
		fx:puff("dust", { at = Paint.ground(fx.caster:GetPivot().Position + fx.dir * 2), amount = 6, color = WOOD })
	end,
	-- Fat, bald and furious.
	mandrake = function(fx)
		local at = Paint.ground(fx.at + fx.dir * 5)
		local base = CFrame.lookAlong(at, -fx.dir * Vector3.new(1, 0, 1))
		local tan = Color3.fromHex("d9b27c")
		fx:mark("crack", { at = at, size = 8, color = BARK, time = 3 })
		fx:shatter({ at = at, amount = 9, size = 0.8, speed = 26, color = BARK, material = M.Ground })
		fx:solid({
			cf = base * CFrame.new(0, 2, 0),
			size = Vector3.one * 3.2,
			round = true,
			color = tan,
			material = M.Sand,
			time = 1.3,
			rise = 0.18,
		})
		fx:solid({
			cf = base * CFrame.new(0, 3.9, 0),
			size = Vector3.one * 2.3,
			round = true,
			color = tan:Lerp(CREAM, 0.15),
			material = M.Sand,
			time = 1.3,
			rise = 0.2,
		})
		for side = -1, 1, 2 do
			fx:solid({
				cf = base * CFrame.new(side * 1.9, 2.9, 0) * CFrame.Angles(0, 0, side * -0.9),
				size = Vector3.new(0.6, 2.2, 0.6),
				column = true,
				color = tan,
				material = M.Sand,
				time = 1.3,
				rise = 0.2,
			})
			fx:solid({
				cf = base * CFrame.new(side * 0.5, 4.3, -1),
				size = Vector3.one * 0.42,
				round = true,
				color = Color3.new(0.1, 0.07, 0.05),
				material = M.SmoothPlastic,
				time = 1.3,
				rise = 0.2,
			})
			fx:flat("leaf", {
				at = at + UP * 6 + Vector3.new(side * 0.7, 0, 0),
				face = true,
				size = 2.6,
				turn = side * -35,
				time = 1.3,
				color = LEAF,
				glow = 1.2,
			})
		end
		fx:flat("leaf", { at = at + UP * 6.4, face = true, size = 2.8, time = 1.3, color = LEAF, glow = 1.2 })
		-- The mouth opens for the scream.
		fx:after(0.2, function()
			fx:solid({
				cf = base * CFrame.new(0, 3.6, -0.75),
				size = Vector3.one * 1.3,
				round = true,
				color = Color3.fromHex("5a1420"),
				material = M.SmoothPlastic,
				time = 1,
				rise = 0.1,
			})
		end)
	end,
	scream = function(fx)
		local mouth = fx.at + fx.dir * 5 + UP * 3.6
		fx:voice("big", { pitch = 1.35 })
		fx:sound("sound_hit", { at = fx.at, volume = 0.5, pitch = 1.6 })
		for i = 0, 3 do
			fx:after(i * 0.11, function()
				fx:ring({
					at = mouth,
					from = 1.5,
					to = fx.radius,
					time = 0.45,
					color = if i % 2 == 0 then GOLD else PINK,
					thick = 0.1,
				})
				fx:flat("ringThin", {
					at = mouth,
					face = true,
					size = 7 + 2 * i,
					from = 0.1,
					time = 0.4,
					color = PINK,
					glow = 1.2,
					alpha = 0.35,
				})
			end)
		end
		fx:flat("speedLines", { at = mouth, face = true, size = 13, time = 0.3, color = CREAM, alpha = 0.3 })
		fx:shake(0.5)
		fx:lens(6, 0.15, 3)
	end,
}

Nature["Moss Stag"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.5, pitch = 0.8 })
		fx:sound("wind_cast", { volume = 0.15, pitch = 1.8 })
	end,
	stag = function(fx)
		local part = fx.part
		fx:sound("summon")
		clump(fx, Paint.ground(fx.at) + UP, 4, MOSS, 0.8)
		leaves(fx, fx.at + UP * 2, 10, 12)
		fx:figure(
			"deer",
			{ on = part, offset = UP * 1.8, size = 7.5, color = LEAF, glow = 1.7, bob = 0.15, from = 0.6 }
		)
		fx:flat("glow", { on = part, offset = UP * 1.8, face = true, size = 9, color = MOSS, glow = 0.8, alpha = 0.6 })
		-- Blossoms in the antlers.
		for i = 1, 5 do
			fx:flat("petal", {
				on = part,
				offset = Vector3.new(math.cos(i * 1.3) * 1.1, 4.3 + 0.35 * (i % 3), math.sin(i * 1.3) * 1.1),
				face = true,
				size = 0.6,
				turn = 72 * i,
				color = if i % 2 == 0 then PINK else CREAM,
				bob = 0.15,
			})
		end
		fx:stream("mote", { on = part, rate = 7, area = 1.5, color = CREAM })
		fx:light({ on = part, range = 12, color = LEAF, power = 0.8 })
		fx:every(0.7, nil, function()
			fx:mark("flowers", { at = part.Position, size = 3.4, time = 1.6, color = PINK, alpha = 0.3 })
			petals(fx, part.Position + UP * 3, 1, 1.5)
		end)
		fx:onEnd(function()
			leaves(fx, part.Position + UP, 12, 8)
			petals(fx, part.Position + UP * 3, 8, 4)
			fx:sound("vanish", { at = part.Position, volume = 0.35 })
		end)
	end,
	warm = function(fx)
		if fx.target then
			fx:sound("heal", { volume = 0.35 })
			fx:spiral({
				on = fx.target,
				from = 2.5,
				to = 1.2,
				up = 4,
				turns = 1.2,
				time = 0.6,
				width = 0.6,
				strip = "vine",
				color = LEAF,
			})
		end
	end,
}

Nature["Reaping"] = {
	scythe = function(fx)
		local at = fx.at
		fx:voice("cast", { pitch = 0.85 })
		fx:sound("dash")
		fx:slash({
			at = at,
			radius = 9,
			arc = 210,
			tilt = 16,
			time = 0.16,
			width = 2,
			life = 0.24,
			strip = "energy",
			color = GOLD,
		})
		fx:slash({
			at = at - UP * 0.6,
			radius = 7.4,
			arc = 190,
			tilt = 14,
			time = 0.16,
			width = 0.7,
			life = 0.3,
			color = CREAM,
		})
		for i = -2, 2 do
			local p = at + CFrame.Angles(0, i * 0.5, 0):VectorToWorldSpace(fx.dir * 8)
			fx:flutter("leaf", { at = p - UP, amount = 2, speed = 6, up = 12, color = GOLD, size = 0.7 })
		end
	end,
	-- One plant pays. The bigger it was, the louder.
	husks = function(fx)
		local size: number = fx.data.scale or 1
		local at = fx.at + UP * (1 + size)
		fx:strike({
			at = at,
			size = 1.5 + 0.6 * size,
			puff = "ember",
			sound = if size > 1 then "nature_big" else "nature_hit",
		})
		fx:ring({ from = 1, to = fx.radius, time = 0.32, color = GOLD, thick = 0.2 })
		fx:flutter(
			"leaf",
			{ at = at, amount = 5 + 3 * size, speed = 12, up = 14, color = GOLD, size = 0.8, swirl = 0.3 }
		)
		fx:puff("mist", { at = at, amount = 5, color = GOLD, scale = 0.6 + 0.4 * size })
		for i = 1, 1 + size do
			fx:spiral({
				at = fx.at,
				from = 0.8,
				to = fx.radius * 0.8,
				up = 2 + 2 * size,
				phase = i / (1 + size),
				turns = 0.6,
				time = 0.3,
				width = 0.6,
				life = 0.3,
				strip = "vine",
				color = LEAF:Lerp(GOLD, 0.6),
			})
		end
		fx:shake(0.12 + 0.1 * size)
		if size == 3 then
			fx:lens(5, 0.1, 3)
		end
	end,
}

Nature["Patient Strangler"] = {
	cast = function(fx)
		fx:voice("cast", { volume = 0.4, pitch = 0.85 })
		fx:spiral({
			at = fx:hand(1),
			from = 0.3,
			to = 0.9,
			up = 2,
			axis = fx.dir,
			turns = 1.5,
			time = 0.25,
			width = 0.25,
			strip = "vine",
			color = LEAF,
		})
	end,
	-- Each second another turn of vine and another leaf.
	strangler = function(fx)
		local target = fx.target
		if not target then
			return
		end
		fx:mark("flowers", { size = 4, color = MOSS, alpha = 0.4, time = 3 })
		fx:every(1, 8, function(i)
			if not fx.alive then
				return
			end
			for twin = 1, if i > 4 then 2 else 1 do
				fx:spiral({
					on = target,
					at = fx.at,
					from = 2,
					to = 1.7,
					up = -2.6 + 0.65 * i,
					turns = 0.8 + 0.25 * i,
					phase = twin / 2 + i * 0.13,
					time = 0.8,
					width = 0.6 + 0.08 * i,
					life = 1.2,
					core = false,
					strip = "vine",
					color = MOSS:Lerp(LEAF, i / 8),
				})
			end
			fx:flat("leaf", {
				on = target,
				offset = round(i, 5, 1.6) + UP * (-2.4 + 0.6 * i),
				face = true,
				size = 1.8,
				turn = i * 77,
				color = LEAF,
				glow = 1.1,
			})
			if i == 8 then
				petals(fx, Paint.where(target) or fx.at, 8, 6)
			end
		end)
		fx:onEnd(function(how)
			local at = Paint.where(target) or fx.at
			if how == "burn" then
				fx:puff("flame", { at = at, amount = 10, color = AMBER })
			elseif how == "cut" then
				fx:flat("slashClean", { at = at, face = true, size = 7, turn = 30, time = 0.2, color = WHITE })
				fx:sound("snap", { at = at })
			end
			leaves(fx, at, 8, 8)
		end)
	end,
	squeeze = function(fx)
		fx:puff("ember", { amount = 3, color = LEAF, scale = 0.7 })
		fx:sound("snap", { volume = 0.12, pitch = 0.7 })
	end,
	grip = function(fx)
		if fx.target then
			fx:voice("big", { volume = 0.5 })
			fx:aura({ target = fx.target, time = 0.9, color = MOSS, fill = 0.4 })
			for i = 1, 5 do
				local out = round(i, 5, 4)
				vine(
					fx,
					Paint.ground(fx.at + out),
					fx.target,
					{ width = 0.8, time = 0.9, color = MOSS, strip = "vine", sag = -1.4, taper = false }
				)
			end
			fx:mark("crack", { size = 8, color = DEEP, time = 1.5 })
		end
	end,
}

Nature["Briar Hedge"] = {
	cast = function(fx)
		fx:voice("cast")
		fx:spiral({
			at = Paint.ground(fx.data.aim or fx.at) + UP * 0.4,
			from = 11,
			to = 11,
			up = 0,
			turns = 1,
			time = 0.4,
			width = 0.7,
			life = 0.5,
			strip = "vine",
			color = LEAF,
		})
	end,
	briar = function(fx)
		local size = fx.data.size :: Vector3
		local base = CFrame.lookAlong(fx.at, fx.dir)
		local wide = size.X / 2
		fx:sound("rumble", { volume = 0.12, pitch = 1.4 })
		-- Leaf by leaf from the ground up, with gaps to see through.
		local across = math.floor(size.X / 2.3)
		for row = 0, 2 do
			for i = 1, across - row % 2 do
				local x = (i - (across - row % 2 + 1) / 2) * 2.3
				fx:after(row * 1.1, function()
					if fx.alive then
						fx:solid({
							cf = base * CFrame.new(x, (row + 0.5) * size.Y / 3, 0.35 * (i % 3 - 1)),
							size = Vector3.one * (2.3 + 0.3 * ((i + row) % 3)),
							round = true,
							color = MOSS:Lerp(CREAM, 0.1 + 0.1 * ((i + 2 * row) % 3)),
							material = M.Grass,
							rise = 0.7,
							sink = 0.6,
						})
					end
				end)
			end
		end
		-- Thorned stems arch over it, higher each second, and roses open last.
		for i = 1, 3 do
			fx:after((i - 1) * 1.1, function()
				if fx.alive then
					vine(
						fx,
						(base * CFrame.new(-wide, 0, -0.9)).Position,
						(base * CFrame.new(wide, 0, -0.9)).Position,
						{
							width = 0.7,
							color = WOOD:Lerp(MOSS, 0.4),
							strip = "vine",
							sag = -2.6 * i,
							taper = false,
							grow = 0.6,
						}
					)
					local rose = base * CFrame.new((i - 2) * 2.2, 2.6 * i, -0.9)
					fx:solid({
						cf = rose,
						size = Vector3.one * 1.1,
						round = true,
						color = ROSE,
						material = M.SmoothPlastic,
						rise = 0.6,
					})
					fx:solid({
						cf = rose * CFrame.new(0, 0, -0.35),
						size = Vector3.one * 0.6,
						round = true,
						color = PINK:Lerp(CREAM, 0.4),
						material = M.SmoothPlastic,
						rise = 0.9,
					})
				end
			end)
		end
		fx:onEnd(function(how)
			leaves(fx, fx.at + UP * 3, 3, 8)
			if how == "break" or how == "burn" then
				fx:shatter({
					at = fx.at + UP * 3,
					amount = 6,
					size = 0.9,
					speed = 16,
					color = MOSS,
					material = M.Grass,
					area = 3,
				})
				fx:sound("snap", { at = fx.at })
			end
		end)
	end,
	prick = prick,
}

Nature["Goose Tree"] = {
	cast = function(fx)
		fx:voice("cast", { pitch = 0.75 })
		fx:puff("mote", { at = fx.caster:GetPivot().Position, amount = 10, area = 2, color = LEAF })
	end,
	-- A crooked tree by the water's edge, hung with pale pods.
	podtree = function(fx)
		local at = Paint.ground(fx.at)
		fx:sound("rumble", { at = at, volume = 0.3 })
		fx:mark("crack", { at = at, size = 9, color = BARK })
		trunk(fx, at, 5.5, 1.5, WOOD, 0.28)
		trunk(fx, at + Vector3.new(-1.2, 4.6, 0), 4.6, 1, WOOD, -0.35)
		clump(fx, at + UP * 9.6, 5, MOSS)
		clump(fx, at + Vector3.new(-3.4, 8, 1), 3.2, LEAF)
		for i = 1, 4 do
			local top = at + UP * 8.4 + round(i, 4, 3.2, 0.5)
			local pod = rider(fx, function(age)
				return top - UP * 2.6 + Vector3.new(math.sin(age * 2 + i) * 0.35, 0, 0)
			end)
			vine(fx, top, pod, { width = 0.25, color = MOSS, strip = "vine", taper = false })
			fx:solid({
				on = pod,
				size = Vector3.one * 1.5,
				round = true,
				color = CREAM,
				material = M.SmoothPlastic,
				rise = 0.8,
			})
			fx:solid({
				on = pod,
				cf = CFrame.new(0, -0.7, 0),
				size = Vector3.one * 0.95,
				round = true,
				color = CREAM:Lerp(GOLD, 0.3),
				material = M.SmoothPlastic,
				rise = 0.9,
			})
		end
		leaves(fx, at + UP * 8, 8, 8)
		fx:onEnd(function()
			fx:shatter({
				at = at + UP * 4,
				amount = 8,
				size = 1.2,
				speed = 12,
				color = BARK,
				material = M.Wood,
				area = 2,
			})
			leaves(fx, at + UP * 8, 10, 8)
			fx:sound("land", { at = at })
		end)
	end,
	hatch = function(fx)
		fx:sound("clap", { volume = 0.4, pitch = 1.4 })
		fx:puff("glow", { amount = 1, scale = 2, color = CREAM })
		fx:flutter("feather", { amount = 8, speed = 8, up = 4, size = 0.9, fall = 4, color = WHITE })
	end,
	goose = function(fx)
		local part = fx.part
		fx:sound("wing", { at = fx.at, volume = 0.4 })
		fx:figure("goose", { on = part, offset = UP * 0.8, size = 6.5, color = CREAM, glow = 1.6, bob = 0.35 })
		fx:every(0.8, nil, function()
			fx:flutter(
				"feather",
				{ at = part.Position + UP, amount = 1, speed = 3, size = 0.7, fall = 3, color = WHITE }
			)
		end)
		fx:onEnd(function()
			fx:flutter(
				"feather",
				{ at = part.Position + UP, amount = 6, speed = 8, size = 0.8, fall = 4, color = WHITE }
			)
		end)
	end,
	peck = function(fx)
		local target = Paint.where(fx.target) or fx.at
		fx:flat(
			"stabStreak",
			{ at = fx.at:Lerp(target, 0.6) + UP, face = true, size = 3.4, time = 0.16, color = CREAM }
		)
		fx:puff("ember", { at = target, amount = 4, color = GOLD })
		fx:sound("snap", { at = target, volume = 0.25, pitch = 1.2 })
	end,
}

-- The staff in both hands, bare wood at first, wearing more flowers with each blow.
local function staffSwing(bloom: number): (Paint.Fx) -> ()
	return function(fx)
		local radius = 7 + 1.4 * bloom
		local color = WOOD:Lerp(LEAF, math.min(1, bloom / 2)):Lerp(PINK, math.max(0, (bloom - 1) / 3))
		local back = bloom % 2 == 1
		fx:voice("cast", { pitch = 1 + 0.06 * bloom })
		fx:sound("dash", { volume = 0.5 })
		fx:slash({
			at = fx.at,
			radius = radius,
			arc = 170 + 12 * bloom,
			tilt = 40,
			back = back,
			time = 0.15,
			width = 1.4 + 0.45 * bloom,
			life = 0.26,
			strip = if bloom < 2 then "energy" else "ribbon",
			color = color,
		})
		fx:slash({
			at = fx.at,
			radius = radius * 0.86,
			arc = 160,
			tilt = 40,
			back = back,
			time = 0.15,
			width = 0.5,
			life = 0.3,
			strip = "vine",
			color = LEAF,
		})
		local head = fx.at + fx.dir * radius * 0.9
		leaves(fx, head, 3, 8)
		petals(fx, head, 2 * bloom, 9)
		if bloom >= 2 then
			fx:mark("flowers", { at = head, size = 4 + bloom, time = 1.6, color = PINK, alpha = 0.2 })
		end
	end
end

Nature["Blooming Staff"] = {
	cast = function(fx)
		local body = fx.caster
		-- Twirled overhead: a ring the staff's ends draw.
		fx:sound("dash", { volume = 0.35, pitch = 1.2 })
		for i = 1, 2 do
			fx:spiral({
				on = body,
				at = fx.at,
				from = 2.8,
				to = 2.8,
				up = 3.4,
				turns = 1.4,
				phase = i / 2,
				time = 0.24,
				width = 0.4,
				life = 0.16,
				strip = "energy",
				color = WOOD:Lerp(CREAM, 0.3),
			})
		end
	end,
	staff0 = staffSwing(0),
	staff1 = staffSwing(1),
	staff2 = staffSwing(2),
	staff3 = staffSwing(3),
	fullbloom = function(fx)
		fx:strike({ size = 8, puff = "star", sound = "nature_big" })
		fx:ring({ from = 2, to = fx.radius * 1.9, time = 0.35, color = PINK, thick = 0.3 })
		fx:mark("flowers", { size = fx.radius * 2, color = PINK, time = 3, glow = 1.4 })
		for i = 1, 5 do
			local out = round(i, 5, 7)
			fx:ribbon(function(k)
				return fx.at + out * k + UP * (math.sin(k * math.pi * 0.75) * 7)
			end, { time = 0.25, width = 3, life = 0.5, strip = "ribbon", color = if i % 2 == 0 then PINK else ROSE })
		end
		petals(fx, fx.at + UP * 3, 18, 15)
		fx:lens(6, 0.15, 4)
		fx:shake(0.5)
	end,
	tree = function(fx)
		local at = fx.at
		trunk(fx, at, 7, 1.1)
		clump(fx, at + UP * 8, 6, PINK)
		clump(fx, at + UP * 10.4, 3.6, CREAM)
		clump(fx, at + Vector3.new(2.6, 6.8, 0.6), 2.8, ROSE:Lerp(PINK, 0.5))
		fx:mark("flowers", { at = at, size = 11, color = PINK, alpha = 0.15 })
		fx:every(0.6, nil, function()
			petals(fx, at + UP * 8 + round(math.random(6), 6, 3), 1, 2)
		end)
		fx:onEnd(function()
			petals(fx, at + UP * 8, 12, 8)
		end)
	end,
}

Nature["Forest Lord"] = {
	cast = function(fx)
		fx:voice("cast", { pitch = 0.6 })
		fx:gather({ at = fx.caster:GetPivot().Position, radius = 9, time = 0.5, color = LEAF, puff = "mote" })
		fx:mark("crack", { at = fx.caster:GetPivot().Position, size = 9, color = DEEP, time = 3 })
	end,
	rise = function(fx)
		fx:voice("big", { pitch = 0.7 })
		fx:strike({ size = 3.5, puff = "mote" })
		fx:ring({ from = 2, to = fx.radius * 1.8, time = 0.35, color = LEAF, thick = 0.3 })
		for i = 1, 3 do
			fx:spiral({
				at = fx.at,
				from = 5,
				to = 2,
				up = 9,
				phase = i / 3,
				turns = 1,
				time = 0.45,
				width = 1,
				life = 0.4,
				strip = "vine",
				color = MOSS,
			})
		end
		leaves(fx, fx.at + UP * 3, 14, 16)
		fx:crater({ radius = 5, amount = 8, time = 2 })
		fx:shake(0.6)
	end,
	-- Bark plates, moss on the shoulders, a crown of branches, and birds that think he is a tree.
	lord = function(fx)
		local part, body = fx.part, fx.caster
		fx:hum("nature_loop", 0.25)
		fx:aura({ target = body, color = MOSS, fill = 0.55, line = 0.1 })
		for side = -1, 1, 2 do
			fx:solid({
				on = part,
				cf = CFrame.new(side * 1.7, 1.2, 0),
				size = Vector3.one * 1.7,
				round = true,
				color = MOSS,
				material = M.Grass,
				rise = 0.5,
			})
			fx:solid({
				on = part,
				cf = CFrame.new(side * 0.55, 0.1, 0.75) * CFrame.Angles(0.1, 0, side * 0.12),
				size = Vector3.new(0.9, 2.1, 0.3),
				color = BARK,
				material = M.Wood,
				rise = 0.3,
			})
			for i = 1, 3 do
				local lean = side * (0.25 + 0.32 * i)
				fx:solid({
					on = part,
					cf = CFrame.new(side * 0.35, 2.2, 0.1)
						* CFrame.Angles(0, 0, -lean)
						* CFrame.new(0, 1.1 + 0.2 * i, 0),
					size = Vector3.new(0.26, 2.2 + 0.4 * i, 0.26),
					column = true,
					color = BARK,
					material = M.Wood,
					rise = 0.6,
				})
				fx:solid({
					on = part,
					cf = CFrame.new(side * 0.35, 2.2, 0.1)
						* CFrame.Angles(0, 0, -lean)
						* CFrame.new(0, 2.4 + 0.4 * i, 0),
					size = Vector3.one * 0.75,
					round = true,
					color = if i == 2 then PINK else LEAF,
					material = M.Grass,
					rise = 0.9,
				})
			end
		end
		for i = 1, 3 do
			local bird = rider(fx, function(age)
				return part.Position + round(i, 3, 4.6, age * 2.2) + UP * (5.6 + math.sin(age * 3 + i) * 0.5)
			end)
			fx:figure("bird", { on = bird, size = 1.9, color = if i == 2 then PINK else CREAM, glow = 1.5 })
		end
		fx:every(0.7, nil, function()
			fx:mark("flowers", { at = part.Position, size = 5, time = 2, color = LEAF, alpha = 0.3 })
			leaves(fx, part.Position + UP * 3, 1, 3)
		end)
		fx:onEnd(function()
			leaves(fx, part.Position + UP * 2, 14, 12)
			fx:shatter({ at = part.Position, amount = 8, size = 0.8, speed = 16, color = BARK, material = M.Wood })
			fx:sound("vanish", { at = part.Position })
		end)
	end,
	size = function(fx)
		local size: number = fx.data.scale or 0
		fx:sound("rumble", { volume = 0.15 + 0.08 * size })
		fx:spiral({
			on = fx.caster,
			at = fx.at,
			from = 2.5,
			to = 2,
			up = 3 + size,
			turns = 1.4,
			time = 0.5,
			width = 0.6,
			strip = "vine",
			color = LEAF,
		})
	end,
	tread = function(fx)
		fx:strike({ size = math.min(2.8, fx.radius * 0.5), puff = "dust", sound = "nature_hit" })
		fx:ring({ from = 1, to = fx.radius * 1.4, time = 0.3, color = LEAF, thick = 0.2 })
		for i = 1, 4 do
			local out = round(i, 4, fx.radius * 0.7, 0.5)
			fx:ribbon(function(k)
				return fx.at + out * (0.5 + 0.5 * k) + UP * (k * 3)
			end, { time = 0.15, width = 1, life = 0.35, strip = "vine", color = WOOD:Lerp(LEAF, 0.4) })
		end
	end,
}

Nature["World Shade"] = {
	cast = function(fx)
		fx:voice("cast", { pitch = 0.55 })
		fx:gather({ at = fx.caster:GetPivot().Position, radius = 12, time = 0.5, color = LEAF, puff = "mote" })
	end,
	-- The caster is the trunk. Branches run from the palms to a roof of leaves; roots run out over the ground.
	ash = function(fx)
		local at, radius = Paint.ground(fx.at), fx.radius
		local body = fx.caster
		local high = 16
		fx:voice("big", { pitch = 0.6 })
		fx:hum("nature_loop", 0.3)
		fx:shake(0.5)
		fx:mark("flowers", { at = at, size = radius * 2, color = LEAF, alpha = 0.25 })
		fx:flat("ringSoft", { at = at + UP * 0.2, size = radius * 2.05, color = CREAM, glow = 1, alpha = 0.4 })
		for i = 1, 6 do
			local out = round(i, 6, radius * 0.95)
			vine(fx, at + UP * 0.3, Paint.ground(at + out) + UP * 0.3, {
				width = 1.6,
				color = WOOD,
				strip = "vine",
				wave = 2 * (if i % 2 == 0 then 1 else -1),
				taper = false,
				grow = 0.5,
			})
			-- A bough of real wood, from over the head to the roof.
			local fork, tip = at + out.Unit * 3 + UP * 9, at + out * 0.75 + UP * high
			fx:solid({
				cf = CFrame.lookAt((fork + tip) / 2, tip) * CFrame.Angles(math.pi / 2, 0, 0),
				size = Vector3.new(0.45, (tip - fork).Magnitude, 0.45),
				column = true,
				color = WOOD,
				material = M.Wood,
				rise = 0.4,
			})
			vine(fx, function(): Vector3
				return Paint.hand(body, if i % 2 == 0 then 1 else -1)
			end, fork, { width = 0.45, color = MOSS, strip = "vine", taper = false, grow = 0.35 })
		end
		for ring = 1, 2 do
			local amount = 4 + 4 * (ring - 1)
			for i = 1, amount do
				fx:after(0.2 + 0.05 * i, function()
					if fx.alive then
						local p = at
							+ round(i, amount, radius * (0.45 * ring - 0.05), ring)
							+ UP * (high + 4 - 1.6 * ring)
						fx:solid({
							cf = CFrame.new(p),
							size = Vector3.one * (9 - ring + (i % 3)),
							round = true,
							color = LEAF:Lerp(CREAM, 0.12 * (i % 4)),
							material = M.Grass,
							rise = 0.5,
							sink = 0.6,
							alpha = 0.1,
						})
					end
				end)
			end
		end
		-- Light falls through the leaves.
		for i = 1, 4 do
			fx:beam(
				at + round(i, 4, 8, 0.7) + UP * high,
				at + round(i, 4, 10, 0.7),
				{ width = 1.8, color = GOLD, strip = "ray", alpha = 0.9, taper = false, grow = 0.8 }
			)
		end
		fx:every(0.35, nil, function(i)
			local p = at + round(math.random(12), 12, math.random(4, 15)) + UP * (high - 5)
			if i % 3 == 0 then
				petals(fx, p, 1, 2)
			else
				fx:flutter(
					"leaf",
					{ at = p, amount = 1, speed = 2, up = 0, fall = 5, time = 2.6, size = 0.9, color = LEAF }
				)
			end
		end)
		fx:stream("mote", { at = at + UP * 2, rate = 10, area = radius * 0.8, color = CREAM })
		fx:onEnd(function()
			for i = 1, 6 do
				leaves(fx, at + round(i, 6, 9) + UP * high, 4, 8)
			end
		end)
	end,
	caught = function(fx)
		leaves(fx, fx.at, 5, 8)
		fx:ring({ from = 0.5, to = 4, time = 0.25, color = LEAF, thick = 0.15 })
		fx:sound("guard_hit", { volume = 0.4 })
	end,
}

return Nature
