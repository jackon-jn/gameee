--!strict
-- How each Wind ability looks and sounds (see ../Paint). You never see wind itself: you see long pale lines, drawn in one
-- stroke and curling at the end like ink, and the leaves, dust and petals it carries. Nothing here has a corner.
local Cinema = require(script.Parent.Parent.Parent.WeaponFx.Cinema)
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Wind: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = math.pi * 2
local WHITE = Color3.fromHex("8dffc4") -- tinted: pure white vanishes in daylight
local PALE = Color3.fromHex("7fe8b0") -- the drawn line: green enough to read on grass and stone
local MINT = Color3.fromHex("4fdca0")
local JADE = Color3.fromHex("2fa584")
local PINE = Color3.fromHex("2f6b62")
local LEAF = Color3.fromHex("8fc46a")
local STRAW = Color3.fromHex("e8d9a0")
local PETAL = Color3.fromHex("ff9fc0")
local DUST = Color3.fromHex("c9bfa6")
local PAPER = Color3.fromHex("fff3d8")
local rng = Random.new()

local function round(i: number, n: number, r: number, phase: number?): Vector3
	local a = ((i / n) + (phase or 0)) * TAU
	return Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
end

local function flat(way: Vector3): Vector3
	local level = way * FLAT
	return if level.Magnitude > 0.05 then level.Unit else Vector3.zAxis
end

type Stroke = {
	bend: number?,
	curl: number?,
	time: number?,
	width: number?,
	life: number?,
	color: Color3?,
	puff: string?,
	strip: string?,
}

-- The line everything here is drawn with: it bends on its way and, with `curl`, ends in a little spiral.
local function stroke(fx: Fx, from: Vector3, to: Vector3, o: Stroke?)
	local options: Stroke = o or {}
	local way = to - from
	if way.Magnitude < 0.1 then
		return
	end
	local ahead = way.Unit
	local side = if math.abs(ahead.Y) > 0.9 then Vector3.xAxis else ahead:Cross(UP).Unit
	local lift = side:Cross(ahead).Unit
	local bend, curl = options.bend or 0, options.curl or 0
	local turn = if bend < 0 then -1 else 1
	local straight = if curl > 0 then 0.68 else 1
	fx:ribbon(function(k)
		if k <= straight then
			local s = k / straight
			return from
				+ way * s
				+ (side * bend + lift * bend * 0.25) * math.sin(s * math.pi)
				+ lift * math.sin(s * TAU * 1.2) * 0.3
		end
		local s = (k - straight) / (1 - straight)
		local a = s * TAU * 1.15
		local r = curl * (1 - s * 0.72)
		return to + ahead * math.sin(a) * r + (side * turn * 0.8 + lift * 0.6) * (curl - math.cos(a) * r)
	end, {
		time = options.time or 0.35,
		width = options.width or 1,
		life = options.life or 0.32,
		color = options.color or PALE,
		tail = JADE,
		strip = options.strip or "wind",
		puff = options.puff,
		rate = 14,
		ease = true,
		core = false,
	})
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

-- Several strokes side by side in a fan. They never start together.
local function gust(fx: Fx, at: Vector3, dir: Vector3, length: number, angle: number, amount: number, o: Stroke?)
	local options: Stroke = o or {}
	for i = 1, amount do
		local share = if amount > 1 then (i - 1) / (amount - 1) - 0.5 else 0
		local way = CFrame.Angles(0, math.rad(-share * angle), 0):VectorToWorldSpace(dir)
		local start = at + way * 1.5 + UP * rng:NextNumber(-0.8, 1.4)
		local reach = length * rng:NextNumber(0.75, 1)
		fx:after((i * 0.37 % 1) * 0.14, function()
			stroke(fx, start, start + way * reach + UP * rng:NextNumber(0, 1.6), {
				bend = (if i % 2 == 0 then -1 else 1) * rng:NextNumber(1, 2.4),
				curl = options.curl or rng:NextNumber(0.9, 1.7),
				time = options.time or 0.36,
				width = options.width,
				life = options.life,
				color = options.color,
				puff = options.puff,
			})
		end)
	end
end

local function leaves(fx: Fx, at: Vector3, amount: number, speed: number, dir: Vector3?, size: number?)
	fx:flutter("leaf", {
		at = at,
		amount = amount,
		size = size or 0.65,
		speed = speed,
		up = 6,
		dir = dir,
		fall = 6,
		swirl = 0.5,
		time = 1.7,
		color = LEAF,
		glow = 0.6,
	})
end

-- A cast starts with a curl round the hand.
local function curlAt(fx: Fx, side: number?, pitch: number?)
	fx:spiral({
		at = fx:hand(side),
		axis = fx.dir,
		from = 1.7,
		to = 0.3,
		up = 0.8,
		turns = 1.4,
		time = 0.22,
		width = 0.6,
		life = 0.24,
		color = PALE,
		tail = JADE,
		strip = "wind",
		core = false,
	})
	fx:voice("cast", { pitch = pitch or 1, volume = 0.6 })
end

-- Two crossing curves that slide off the body, and what they tear loose.
local function buffet(fx: Fx, at: Vector3, dir: Vector3, size: number)
	local way = if dir.Magnitude > 0.1 then dir.Unit else fx.dir
	fx:slash({
		at = at - way * 1.6 * size,
		dir = way,
		radius = 3.2 * size,
		arc = 200,
		tilt = 50,
		width = 1.2 * size,
		time = 0.16,
		life = 0.3,
		color = WHITE,
		tail = JADE,
		strip = "wind",
		core = false,
	})
	fx:after(0.05, function()
		fx:slash({
			at = at - way * 1.3 * size,
			dir = way,
			radius = 2.5 * size,
			arc = 190,
			tilt = 42,
			back = true,
			width = 0.9 * size,
			time = 0.16,
			life = 0.3,
			color = MINT,
			tail = PINE,
			strip = "wind",
			core = false,
		})
	end)
	fx:flat(
		"glint",
		{ at = at, face = true, size = 2.2 * size, from = 1, time = 0.1, fadeIn = 0.02, color = WHITE, glow = 2 }
	)
	fx:flat(
		"ringThin",
		{ at = at, dir = way, size = 5 * size, from = 0.2, time = 0.3, color = PALE, double = true, alpha = 0.2 }
	)
	fx:puff("dust", { at = at, amount = math.floor(6 * size), color = DUST, speed = { 6, 14 }, scale = 0.7 })
	leaves(fx, at, 3, 9, way * 10)
end

local function hit(fx: Fx)
	local at = Paint.where(fx.target) or fx.at
	local from = Paint.where(fx.data.from) or fx.caster:GetPivot().Position
	buffet(fx, at, at - from, math.clamp((fx.data.damage or 12) / 16, 0.6, 1.25))
	fx:voice("hit", { at = at, volume = 0.6 })
end

-- Cuts and strikes -----------------------------------------------------------------------------------------------------------------------------------------

Wind["Late Cut"] = {
	cast = function(fx)
		curlAt(fx, nil, 1.3)
	end,
	-- One thin line, and no sound at all.
	cut = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		local to = fx.to
		stroke(fx, from, to, { bend = 2.4, curl = 2.6, time = 0.4, width = 0.7, life = 0.6, color = WHITE })
		stroke(fx, from - UP * 0.35, to, { bend = 2, time = 0.36, width = 0.25, life = 0.7, strip = "ray" })
		-- Behind it the grass falls apart, late.
		local way = to - from
		for i = 1, 5 do
			fx:after(0.35 + i * 0.09, function()
				local at = Paint.ground(from + way * (i / 5.5)) + UP * 0.6
				fx:flutter("leaf", {
					at = at,
					amount = 3,
					size = 0.45,
					speed = 2,
					up = 5,
					fall = 7,
					time = 1.1,
					color = LEAF,
					glow = 0.5,
				})
			end)
		end
	end,
	line = function() end,
	thread = function(fx)
		-- A hair-thin line across the body. Nothing else says that it is already cut.
		local across = workspace.CurrentCamera.CFrame.RightVector + UP * 0.45
		fx:beam(function()
			local at = Paint.where(fx.target)
			return at and at - across * 1.9
		end, function()
			local at = Paint.where(fx.target)
			return at and at + across * 1.9
		end, { width = 0.1, color = WHITE, strip = "ray", time = fx.time, grow = 0.3, alpha = 0.2 })
	end,
	part = function(fx)
		local at = Paint.where(fx.target) or fx.at
		local side = workspace.CurrentCamera.CFrame.RightVector
		stroke(
			fx,
			at - side * 3.4 - UP * 1.5,
			at + side * 3.4 + UP * 1.5,
			{ bend = 0.3, time = 0.09, width = 0.7, life = 0.3, strip = "ray" }
		)
		-- The upper half slides off for a blink; it is only the look of it.
		fx:ghost({ of = fx.target, time = 0.35, color = MINT, alpha = 0.5, drift = side * 5 + UP * 2 })
		fx:flutter(
			"shard",
			{ at = at, amount = 7, size = 0.4, speed = 9, up = 6, time = 0.9, color = PALE, glow = 1.2 }
		)
		fx:sound("snap", { at = at, volume = 0.6, pitch = 1.2 })
		fx:voice("hit", { at = at, volume = 0.5, pitch = 1.3 })
		fx:shake(0.15, at)
	end,
}

Wind["Treading Air"] = {
	cast = function() end,
	drum = function(fx)
		-- A skin of air, struck by the foot.
		fx:flat(
			"ringDouble",
			{ at = fx.at, size = 15, from = 0.3, time = 0.5, color = WHITE, double = true, glow = 2.4 }
		)
		fx:flat("slashWind", {
			at = fx.at + UP * 0.2,
			size = 12,
			from = 0.5,
			time = 0.55,
			color = MINT,
			spin = 420,
			double = true,
			alpha = 0.25,
		})
		-- The drum gives the step back: three curls of wind climb round the leaper.
		for i = 0, 2 do
			fx:spiral({
				at = fx.at,
				from = 3.4,
				to = 1.2,
				up = 8,
				turns = 1.1,
				phase = i / 3,
				time = 0.34,
				width = 1.3,
				life = 0.35,
				color = if i == 0 then WHITE else MINT,
				tail = JADE,
				strip = "wind",
				core = false,
			})
		end
		fx:ring({ at = fx.at, from = 1, to = fx.radius, time = 0.22, color = WHITE, thick = 0.14 })
		fx:puff(
			"dust",
			{ at = fx.at, amount = 8, dir = -UP, spread = 60, color = DUST, speed = { 8, 16 }, scale = 0.7 }
		)
		leaves(fx, fx.at, 4, 8)
		fx:sound("leap", { at = fx.at, volume = 0.5 })
		fx:sound("stomp", { at = fx.at, volume = 0.35, pitch = 1.7 })
	end,
}

Wind["Feather Robe"] = {
	cast = function(fx)
		curlAt(fx, 0, 1.2)
	end,
	robe = function(fx)
		-- One long scarf: from hand to hand behind the back, and two tails that never hang still.
		local function tail(side: number, reach: number): () -> Vector3?
			return function()
				local hand = fx:hand(side)
				local pivot = fx.caster:GetPivot()
				local t = os.clock() * 2.2 + side
				return hand
					+ pivot:VectorToWorldSpace(
						Vector3.new(
							side * (1.2 + math.sin(t) * 0.8),
							0.6 + math.sin(t * 1.3) * 0.9,
							reach + math.cos(t) * 0.7
						)
					)
			end
		end
		for _, side in { -1, 1 } do
			local function hand(): Vector3?
				return fx:hand(side)
			end
			local function back(): Vector3?
				return (fx.caster:GetPivot() * CFrame.new(side * 0.3, 1.6, 2)).Position
			end
			fx:beam(hand, back, {
				width = 1.3,
				color = MINT,
				strip = "ribbon",
				sag = -1.2,
				wave = 0.5,
				taper = false,
				alpha = 0.35,
				grow = 0.4,
			})
			fx:beam(
				hand,
				tail(side, 5.4),
				{ width = 1.5, color = PALE, strip = "ribbon", sag = 0.9, wave = 1.1, alpha = 0.3, grow = 0.5 }
			)
		end
		fx:every(0.6, nil, function()
			if fx.alive then
				fx:flutter("feather", {
					at = (Paint.where(fx.caster) or fx.at) + UP,
					amount = 1,
					size = 0.7,
					speed = 3,
					up = 2,
					fall = 2,
					swirl = 0.4,
					color = PALE,
					glow = 1.2,
					time = 1.6,
				})
			end
		end)
		fx:sound("wing", { volume = 0.5, pitch = 1.3 })
		fx:hum(nil, 0.4)
		fx:onEnd(function()
			fx:flutter("feather", {
				at = Paint.where(fx.caster) or fx.at,
				amount = 6,
				size = 0.7,
				speed = 6,
				up = 6,
				fall = 3,
				color = PALE,
				glow = 1.2,
			})
		end)
	end,
}

Wind["Return Post"] = {
	cast = function(fx)
		curlAt(fx, nil, 1.4)
	end,
	brush = function(fx)
		-- Two long lines led round the face.
		local pivot = fx.caster:GetPivot()
		for i = 0, 1 do
			fx:after(i * 0.1, function()
				fx:slash({
					at = pivot.Position + UP * (0.4 + i * 0.7),
					dir = pivot.LookVector,
					radius = 3.2 + i,
					arc = 230,
					tilt = 18 + 26 * i,
					back = i == 1,
					time = 0.3,
					width = 1,
					life = 0.42,
					color = WHITE,
					tail = JADE,
					strip = "wind",
				})
			end)
		end
		fx:sound("dash", { volume = 0.5 })
	end,
	loop = function(fx)
		-- The shot writes a neat loop and goes home.
		local at = fx.at
		local home = (Paint.where(fx.target) or at + fx.dir * 10) - at
		local away = flat(home)
		fx:ribbon(function(k)
			local a = k * TAU
			return at - away * math.sin(a) * 2.6 + UP * (1 - math.cos(a)) * 2.3 + away * k * 2
		end, { time = 0.3, width = 0.9, life = 0.55, color = WHITE, tail = JADE, strip = "wind" })
		fx:after(0.22, function()
			stroke(fx, at, at + home * 0.7, { bend = 1.2, curl = 1.4, time = 0.3 })
		end)
		leaves(fx, at, 4, 7)
		fx:sound("counter", { at = at, volume = 0.5 })
	end,
}

-- Dust Dancer -----------------------------------------------------------------------------------------------------------------------------------------------

type Coat = { picture: string, color: Color3, glow: number, stream: string? }

local COATS: { [string]: Coat } = {
	Fire = { picture = "ember", color = Color3.fromHex("ff9a3d"), glow = 2.4, stream = "flame" },
	Water = { picture = "drop", color = Color3.fromHex("7fd0ff"), glow = 1.4, stream = "drop" },
	Ice = { picture = "snow", color = Color3.fromHex("dff4ff"), glow = 1.6, stream = "mist" },
	Lightning = { picture = "spark", color = Color3.fromHex("d9ccff"), glow = 2.6, stream = "streak" },
	Poison = { picture = "bubble", color = Color3.fromHex("a6d64a"), glow = 1.3, stream = "smoke" },
	Nature = { picture = "petal", color = PETAL, glow = 1, stream = nil },
	Earth = { picture = "shard", color = Color3.fromHex("a08a6a"), glow = 0.3, stream = "dust" },
	Ink = { picture = "cloud", color = Color3.fromHex("22242c"), glow = 0.1, stream = "smoke" },
}
local PLAIN: Coat = { picture = "star", color = WHITE, glow = 1.8, stream = "mote" }

-- Where the dancers are, so what they put on can follow them.
local dancers: { [any]: BasePart } = {}

Wind["Dust Dancer"] = {
	cast = function(fx)
		curlAt(fx, 0, 0.8)
	end,
	dancer = function(fx)
		local part: BasePart = fx.part
		dancers[fx.data.thing] = part
		-- A thin waist and a wide hem, swaying like someone who likes this tune.
		local function spine(y: number): Vector3
			local t = os.clock() * 2.4
			return part.Position
				+ Vector3.new(math.sin(t + y * 0.28), 0, math.cos(t * 0.8 + y * 0.28)) * (0.35 + y * 0.1)
				+ UP * y
		end
		fx:every(0.13, nil, function(i)
			if not fx.alive then
				return
			end
			local phase = i * 0.38
			local tall = if i % 3 == 0 then 15 else 11
			fx:ribbon(function(k)
				local y = 0.4 + k * tall
				local hem = 4.2 * (1 - k) ^ 2 + 0.9 + 2.4 * k * k
				local a = (phase + k * 2.3) * TAU
				return spine(y) + Vector3.new(math.cos(a), 0, math.sin(a)) * hem
			end, {
				time = 0.5,
				width = 1.05,
				life = 0.5,
				color = if i % 2 == 0 then PALE else DUST,
				tail = JADE,
				strip = "wind",
				core = i % 2 == 0,
			})
		end)
		fx:every(0.35, nil, function(i)
			if fx.alive then
				fx:flutter("leaf", {
					at = part.Position + UP * (1 + i % 4 * 2.2),
					amount = 3,
					size = 1,
					area = 2.4,
					speed = 4,
					up = 8,
					fall = 3,
					swirl = 1.5,
					time = 1.1,
					color = LEAF,
					glow = 0.5,
				})
			end
		end)
		fx:stream("dust", { on = part, rate = 12, area = 3, color = DUST, scale = 0.9 })
		fx:stream("mist", { on = part, offset = CFrame.new(0, 4, 0), rate = 9, area = 1.6, height = 9, color = DUST })
		fx:flat(
			"ringBroken",
			{ on = part, offset = UP * 0.2, size = 11, color = DUST, spin = 200, alpha = 0.5, glow = 0.6 }
		)
		fx:hum(nil, 0.9)
		fx:onEnd(function()
			dancers[fx.data.thing] = nil
			fx:spiral({
				at = part.Position,
				from = 2,
				to = 6,
				up = 12,
				turns = 1.4,
				time = 0.4,
				width = 0.6,
				color = PALE,
				tail = JADE,
				strip = "wind",
			})
			leaves(fx, part.Position + UP * 5, 8, 9)
		end)
	end,
	wear = function(fx)
		local part = dancers[fx.data.host]
		local coat = COATS[fx.data.worn] or PLAIN
		if not part then
			return
		end
		if coat.stream then
			fx:stream(coat.stream, { on = part, rate = 18, time = fx.time, area = 2, height = 9, color = coat.color })
		end
		fx:every(0.22, math.floor(fx.time / 0.22), function(i)
			if part.Parent then
				fx:flutter(coat.picture, {
					at = part.Position + UP * (1 + i % 5 * 2),
					amount = 2,
					size = 0.8,
					area = 1.8,
					speed = 3,
					up = 9,
					fall = 2,
					swirl = 1.7,
					time = 0.9,
					color = coat.color,
					glow = coat.glow,
				})
			end
		end)
		fx:spiral({
			at = part.Position,
			from = 4.5,
			to = 2.5,
			up = 12,
			turns = 2.2,
			time = 0.5,
			width = 0.9,
			color = coat.color,
			tail = coat.color,
			strip = "wind",
		})
		fx:sound("buff", { at = part.Position, volume = 0.4 })
	end,
}

-- Big gusts --------------------------------------------------------------------------------------------------------------------------------------------------

Wind["Knotted Bag"] = {
	cast = function(fx)
		fx:sound("rumble", { volume = 0.3, pitch = 1.5 })
	end,
	bag = function(fx)
		local function mouth(): Vector3
			return fx:hand(0) + UP * 0.6 + fx.dir * 0.8
		end
		local start = mouth()
		-- The sack is cloth: it swells on the side the wind is pushing.
		local sack = fx:solid({
			cf = CFrame.new(start),
			size = Vector3.one * 1.8,
			round = true,
			color = Color3.fromHex("c9a878"),
			material = Enum.Material.Fabric,
			time = fx.time,
			rise = 0.05,
		})
		local neck = fx:solid({
			cf = CFrame.new(start + UP),
			size = Vector3.new(0.7, 0.5, 0.7),
			column = true,
			color = Color3.fromHex("8c2f3a"),
			material = Enum.Material.Fabric,
			time = fx.time,
			rise = 0.05,
		})
		fx:each(fx.time, function(k, _, age)
			if sack and sack.Parent and neck and neck.Parent then
				local kick = Vector3.new(math.sin(age * 41), math.sin(age * 53), math.sin(age * 47)) * 0.22 * (0.4 + k)
				local s = 1.8 + 1.7 * k
				sack.Size = Vector3.new(s * (1 + kick.X), s * (0.95 - kick.X * 0.6), s * (1 + kick.Z))
				sack.CFrame = CFrame.new(mouth() + kick) * CFrame.Angles(kick.Z * 2, 0, kick.X * 2)
				neck.CFrame = sack.CFrame * CFrame.new(0, sack.Size.Y / 2 + 0.05, 0)
			end
			return nil
		end)
		fx:every(0.11, 4, function(i)
			fx:spiral({
				at = mouth() + UP * 1.6,
				from = 0.4,
				to = 1.8,
				up = 1.6,
				turns = 0.9,
				phase = i * 0.3,
				time = 0.18,
				width = 0.6,
				life = 0.22,
				color = PALE,
				tail = JADE,
				strip = "wind",
				core = false,
			})
		end)
	end,
	rush = function(fx)
		local at, dir = fx.at, fx.dir
		gust(fx, at, dir, fx.radius, fx.data.angle or 80, 9, { time = 0.34, width = 1.7, life = 0.45 })
		-- The wind has a face for a moment: a crane of air goes out first.
		fx:figure("crane", {
			at = at + dir * 12 + UP * 7,
			size = 13,
			time = 0.45,
			from = 0.4,
			color = MINT,
			glow = 1.5,
			mirror = dir:Dot(workspace.CurrentCamera.CFrame.RightVector) < 0,
		})
		-- Low lines press the grass flat, row after row.
		for row = 1, 3 do
			fx:after(row * 0.07, function()
				local mid = Paint.ground(at) + dir * row * 9 + UP * 0.4
				fx:slash({
					at = mid - dir * row * 7,
					dir = dir,
					radius = row * 9,
					arc = 70,
					tilt = 0,
					width = 2,
					time = 0.16,
					life = 0.4,
					color = MINT,
					tail = JADE,
					strip = "wind",
					core = false,
				})
				fx:puff(
					"dust",
					{ at = mid, amount = 9, dir = dir, spread = 40, area = row * 3, color = DUST, speed = { 20, 40 } }
				)
			end)
		end
		leaves(fx, at + UP, 14, 14, dir * 46, 0.8)
		fx:light({ at = at, range = 14, time = 0.2, color = PALE })
		fx:lines(0.18)
		fx:voice("big", { volume = 0.9 })
		fx:sound("snap", { volume = 0.4, pitch = 0.8 })
		fx:shake(0.5)
	end,
}

Wind["Banana Leaf Fan"] = {
	cast = function(fx)
		-- The leaf unfolds as the arm draws back.
		fx:sound("paper", { volume = 0.5, pitch = 0.7 })
	end,
	fold = function(fx)
		local pivot = fx.caster:GetPivot()
		local dir = flat(fx.dir)
		local base = pivot.Position + UP * 0.4
		-- A leaf on a stem, taller than you, that sweeps from the right to the left once.
		local stem = fx:solid({ cf = CFrame.new(base), size = Vector3.one * 0.1, alpha = 1, time = 0.5, rise = 0.01 })
		if stem then
			local blade = fx:flat("leaf", {
				on = stem,
				face = true,
				size = 8.5,
				tall = 1,
				from = 0.7,
				time = 0.42,
				fadeIn = 0.04,
				fadeOut = 0.15,
				color = Color3.fromHex("7fae4e"),
				glow = 0.8,
				turn = -45,
			})
			fx:each(0.3, function(k)
				local a = math.rad(95 - 190 * Paint.out(k))
				local way = CFrame.Angles(0, -a, 0):VectorToWorldSpace(dir)
				stem.CFrame = CFrame.new(base + way * 5.2 + UP * 1.6)
				return nil
			end)
			if blade then
				fx:beam(function()
					return fx:hand()
				end, stem, { width = 0.4, color = PINE, strip = "vine", time = 0.42, taper = false, grow = 0.02 })
			end
		end
		for i = 0, 2 do
			fx:after(0.06 + i * 0.05, function()
				fx:slash({
					at = base + UP * (i * 0.9 - 0.6),
					dir = dir,
					radius = 7 + i * 3.4,
					arc = 140,
					tilt = 8,
					back = true,
					width = 1.7 - i * 0.3,
					time = 0.2,
					life = 0.34,
					color = if i == 0 then MINT else PALE,
					tail = JADE,
					strip = "wind",
				})
			end)
		end
		-- The air itself folds and goes.
		fx:after(0.12, function()
			gust(fx, base, dir, fx.radius, 100, 5, { width = 0.8 })
			fx:puff("dust", {
				at = Paint.ground(base) + dir * 5,
				amount = 14,
				dir = dir,
				spread = 70,
				area = 4,
				color = DUST,
				speed = { 16, 32 },
			})
			leaves(fx, base + dir * 3, 8, 10, dir * 28)
			fx:voice("big", { volume = 0.7, pitch = 0.9 })
			fx:sound("wing", { volume = 0.6, pitch = 0.6 })
			fx:shake(0.25)
		end)
	end,
	slam = function(fx)
		local at = Paint.where(fx.target) or fx.at
		local back = fx.caster:GetPivot().Position - at
		fx:flat("ringDouble", { at = at, dir = back, size = 9, from = 0.2, time = 0.3, color = PALE, double = true })
		fx:flat(
			"markCrack",
			{ at = at - flat(back) * 1.5, dir = back, size = 7, time = 1.4, color = PINE, glow = 0.4, double = true }
		)
		fx:puff("dust", { at = at, amount = 14, color = DUST, speed = { 10, 22 } })
		fx:shatter({ at = at, amount = 5, size = 0.5, speed = 14 })
		fx:sound("stomp", { at = at, volume = 0.7 })
		fx:shake(0.35, at)
	end,
}

Wind["Falling Kite Heel"] = {
	cast = function(fx)
		curlAt(fx, nil, 0.8)
	end,
	dive = function(fx)
		-- Wide at the start, a needle at the heel.
		local time = math.max(fx.time, 0.12)
		for i = 0, 2 do
			fx:ribbon(function(k)
				local a = (i / 3 + k * 1.1) * TAU
				local spread = 2.6 * (1 - k)
				return fx.caster:GetPivot().Position - UP * 2.4 + Vector3.new(math.cos(a), 0, math.sin(a)) * spread
			end, { time = time, width = 0.9, life = 0.4, color = WHITE, tail = JADE, strip = "wind" })
		end
		fx:sound("dash", { volume = 0.6, pitch = 0.7 })
	end,
	heel = function(fx)
		local at = Paint.ground(fx.at)
		local size = fx.radius / 9
		fx:crater({ at = at, radius = 4.5 * size, amount = 9, time = 2 })
		fx:ring({ at = at + UP * 0.3, from = 1, to = fx.radius * 1.2, time = 0.28, color = PALE, thick = 0.22 })
		for i = 1, 6 do
			local out = round(i, 6, 1, 0.08)
			stroke(
				fx,
				at + out * 1.5 + UP * 0.5,
				at + out * fx.radius + UP * 0.8,
				{ bend = 2.2, curl = 1.3, time = 0.32, width = 0.65 }
			)
		end
		fx:flat(
			"impactBurst",
			{ at = at + UP * 1.4, face = true, size = 5 * size, from = 0.7, time = 0.09, color = WHITE, glow = 2 }
		)
		fx:puff("dust", { at = at + UP * 0.4, amount = 16, area = 2, color = DUST, speed = { 14, 26 }, spread = 100 })
		leaves(fx, at + UP, 7, 13)
		fx:sound("land", { at = at, volume = 0.7 })
		fx:voice("big", { at = at, volume = 0.6, pitch = 1.1 })
		fx:shake(0.4, at)
	end,
}

Wind["Heavy Sky"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(0) + UP * 2, radius = 5, time = fx.time, color = PALE })
		fx:sound("rumble", { volume = 0.4 })
	end,
	press = function(fx)
		local r = fx.radius
		local function ground(): Vector3
			return Paint.ground(fx.part.Position) + UP * 0.3
		end
		-- Lines come down from the sky, touch the ground and are pressed out flat.
		fx:every(0.17, nil, function(i)
			if not fx.alive then
				return
			end
			local out = round(i * 5 % 12, 12, 1, rng:NextNumber(0, 0.05))
			local base = ground()
			local inner = rng:NextNumber(3, 7)
			fx:ribbon(function(k)
				if k < 0.45 then
					local s = k / 0.45
					return base + out * inner + UP * (13 * (1 - s) ^ 1.4 + 0.2)
				end
				local s = (k - 0.45) / 0.55
				return base + out * (inner + (r - inner) * s) + out:Cross(UP) * math.sin(s * math.pi) * 1.4 + UP * 0.2
			end, { time = 0.5, width = 0.42, life = 0.34, color = MINT, tail = JADE, strip = "wind", core = false })
		end)
		fx:every(0.75, nil, function()
			if fx.alive then
				fx:flat(
					"ringSoft",
					{ at = ground(), size = r * 2, from = 0.25, time = 0.7, color = DUST, alpha = 0.35, glow = 0.9 }
				)
				fx:puff("dust", {
					at = ground(),
					amount = 10,
					area = r * 0.5,
					color = DUST,
					speed = { 10, 18 },
					dir = UP,
					spread = 90,
					height = 0.2,
				})
				fx:sound("stomp", { volume = 0.35, pitch = 0.6 })
			end
		end)
		fx:flat(
			"ringThin",
			{ on = fx.part, offset = ground() - fx.part.Position, size = r * 2, color = MINT, alpha = 0.35, spin = 16 }
		)
		fx:hum(nil, 0.7)
		fx:shake(0.2)
	end,
	dropped = function(fx)
		local at = Paint.ground(Paint.where(fx.target) or fx.at)
		fx:pillar({ at = at, tall = 16, width = 2.4, time = 0.3, color = PALE, strip = "wind" })
		fx:flat("ringDouble", { at = at + UP * 0.2, size = 9, time = 0.3, color = PALE })
		fx:puff("dust", { at = at, amount = 12, color = DUST, speed = { 12, 20 }, spread = 90 })
		fx:sound("stomp", { at = at, volume = 0.6 })
		fx:shake(0.2, at)
	end,
}

Wind["Leaning Wall"] = {
	cast = function(fx)
		curlAt(fx, 0, 0.7)
	end,
	lean = function(fx)
		-- Rain on a window: short lines hit something unseen, spread over it and run off to the sides.
		fx:every(0.07, nil, function(i)
			if not fx.alive then
				return
			end
			local cf = fx.caster:GetPivot() * CFrame.new(0, 0, -3.6)
			local x, y = rng:NextNumber(-2.2, 2.2), rng:NextNumber(-1.8, 2.6)
			local side = if x < 0 then -1 else 1
			fx:ribbon(function(k)
				if k < 0.3 then
					return (cf * CFrame.new(x, y, -5 * (1 - k / 0.3))).Position
				end
				local s = (k - 0.3) / 0.7
				return (cf * CFrame.new(x + side * s * 3.6, y + math.sin(s * 3) * 0.5, s * s * 2.6)).Position
			end, {
				time = 0.24,
				width = 0.5,
				life = 0.26,
				color = if i % 3 == 0 then WHITE else MINT,
				tail = JADE,
				strip = "wind",
				core = i % 3 == 0,
			})
		end)
		fx:every(0.45, nil, function()
			if fx.alive then
				local at = fx.caster:GetPivot() * Vector3.new(0, -2, -4)
				fx:flat("ringSoft", {
					at = at + UP * 2.3,
					dir = fx.caster:GetPivot().LookVector,
					size = 7.5,
					from = 0.7,
					time = 0.45,
					color = PALE,
					alpha = 0.7,
					double = true,
				})
				fx:puff("dust", {
					at = Paint.ground(at),
					amount = 5,
					dir = fx.caster:GetPivot().LookVector,
					spread = 60,
					color = DUST,
					speed = { 8, 18 },
				})
				leaves(fx, at + UP * 2, 1, 6, fx.caster:GetPivot().LookVector * 14)
			end
		end)
		fx:hum(nil, 0.9)
	end,
	shove = function(fx)
		gust(fx, fx.at, fx.dir, fx.radius, 80, 6, { width = 0.9, time = 0.28 })
		for i = 1, 2 do
			fx:after(i * 0.06, function()
				fx:flat("ringDouble", {
					at = fx.at + fx.dir * i * 4,
					dir = fx.dir,
					size = 6 + i * 4,
					from = 0.4,
					time = 0.3,
					color = PALE,
					double = true,
					alpha = 0.2,
				})
			end)
		end
		fx:puff(
			"dust",
			{ at = Paint.ground(fx.at), amount = 12, dir = fx.dir, spread = 60, color = DUST, speed = { 18, 34 } }
		)
		leaves(fx, fx.at, 6, 10, fx.dir * 26)
		fx:voice("big", { volume = 0.7 })
		fx:shake(0.3)
	end,
}

-- Traps and places ---------------------------------------------------------------------------------------------------------------------------------------

Wind["Held Nothing"] = {
	cast = function(fx)
		-- A pinch: everything near goes into the fingers.
		fx:spiral({
			at = fx:hand(),
			axis = fx.dir,
			from = 2.6,
			to = 0.1,
			turns = 1.8,
			time = math.max(fx.time, 0.2),
			width = 0.7,
			life = 0.2,
			color = PALE,
			tail = PINE,
			strip = "wind",
			core = false,
		})
		fx:sound("dash", { volume = 0.35, pitch = 0.6 })
	end,
	nothing = function(fx)
		local at = fx.at + UP * 3
		-- Leaves that hang quite still: that is all there is to see.
		for i = 1, 7 do
			local spot = round(i, 7, 1.3 + i % 3 * 0.8) + UP * ((i * 0.37 % 1) * 3.4 - 1.7)
			fx:flat("leaf", {
				at = at + spot,
				dir = (spot + UP * 0.7),
				size = 1.25,
				from = 1,
				turn = i * 51,
				color = LEAF,
				glow = 0.6,
				double = true,
				fadeIn = 0.3 + i * 0.05,
			})
		end
		fx:flat("ringThin", { at = at, face = true, size = 6.4, from = 1.5, color = MINT, alpha = 0.4, spin = 6 })
		fx:flat("ringSoft", { at = fx.at + UP * 0.2, size = 9, from = 1.3, color = PINE, alpha = 0.55, glow = 0.7 })
		fx:sound("trap_set", { at = at, volume = 0.3, pitch = 0.7 })
	end,
	fallin = function(fx)
		for i = 1, 7 do
			fx:after(i * 0.012, function()
				fx:ribbon(function(k)
					local a = (i / 7 + k * 0.55) * TAU
					local r = fx.radius * (1 - k)
					return fx.at + Vector3.new(math.cos(a) * r, (1 - k) * (i % 3 - 1) * 2, math.sin(a) * r)
				end, {
					time = 0.24,
					width = 1.3,
					life = 0.24,
					color = PALE,
					tail = JADE,
					strip = "wind",
					core = false,
				})
			end)
		end
		fx:ball({ at = fx.at, from = 4, to = 0.4, time = 0.26, color = PINE, glass = true })
		fx:flutter("leaf", {
			at = fx.at,
			amount = 8,
			inward = true,
			area = 7,
			size = 0.6,
			speed = 24,
			color = LEAF,
			glow = 0.5,
			time = 0.3,
		})
		fx:sound("trap_go", { at = fx.at, volume = 0.5, pitch = 0.8 })
	end,
	pop = function(fx)
		local at = fx.at + UP * 3
		fx:flat("glow", { at = at, face = true, size = 6, from = 1, time = 0.1, color = WHITE, glow = 2, alpha = 0.3 })
		fx:flat("ringThin", { at = at, face = true, size = 15, from = 0.15, time = 0.26, color = WHITE, glow = 2 })
		fx:ring({
			at = Paint.ground(fx.at) + UP * 0.3,
			from = 1,
			to = fx.radius * 1.3,
			time = 0.28,
			color = PALE,
			thick = 0.2,
		})
		for i = 1, 5 do
			local out = round(i, 5, 1)
			stroke(fx, at + out, at + out * 6 + UP * 4, { bend = 2, curl = 1.6, time = 0.3, width = 1.5, life = 0.4 })
		end
		leaves(fx, at, 8, 14)
		fx:puff(
			"dust",
			{ at = Paint.ground(fx.at), amount = 12, color = DUST, speed = { 10, 24 }, dir = UP, spread = 60 }
		)
		fx:sound("clap", { at = at, volume = 0.6, pitch = 0.7 })
		fx:voice("big", { at = at, volume = 0.6 })
		fx:shake(0.35, at)
	end,
}

-- The three brothers. Each is a running curl of wind with the animal in its head.
local function weasel(fx: Fx, which: number)
	local color = if which == 3 then Color3.fromHex("c4f06a") elseif which == 2 then WHITE else MINT
	local part: BasePart = fx.part
	local mirror = fx.dir:Dot(workspace.CurrentCamera.CFrame.RightVector) < 0
	fx:figure("weasel", {
		on = part,
		face = true,
		size = 6,
		from = 0.9,
		color = color,
		glow = 1.6,
		spin = if mirror then 300 else -300,
		mirror = mirror,
		fadeIn = 0.04,
	})
	fx:ribbon(function()
		local a = os.clock() * 16 + which * 2
		return part.Position + UP * math.sin(a) * 1.2 + fx.dir * math.cos(a) * 1.2
	end, { time = 1.1, width = 1.2, life = 0.36, color = color, tail = JADE, strip = "wind", core = false })
end

Wind["Sickle Weasels"] = {
	cast = function(fx)
		curlAt(fx, nil, 1.2)
	end,
	weasel = function(fx)
		weasel(fx, math.floor((fx.data.size or 1) + 0.5))
		fx:sound("dash", { volume = 0.25, pitch = 1.4 })
	end,
	weaselEnd = function(fx)
		leaves(fx, fx.at, 2, 6)
	end,
	slice = function(fx)
		-- Clean, quick and without pain. That comes later.
		local at = Paint.where(fx.target) or fx.at
		local way = at - (Paint.where(fx.data.from) or fx.caster:GetPivot().Position)
		fx:slash({
			at = at - way.Unit * 2,
			dir = way,
			radius = 4.4,
			arc = 190,
			tilt = 55,
			width = 1.6,
			time = 0.09,
			life = 0.32,
			color = WHITE,
			tail = JADE,
			strip = "ray",
			core = false,
		})
		fx:sound("snap", { at = at, volume = 0.4, pitch = 1.4 })
	end,
	visit = function(fx)
		local from = Paint.where(fx.data.from) or fx.at
		local time = math.clamp(((Paint.where(fx.target) or from) - from).Magnitude / 60, 0.1, 0.8) + 0.3
		local body = fx:solid({ cf = CFrame.new(from), size = Vector3.one * 0.1, alpha = 1, time = time, rise = 0.01 })
		if body then
			fx:figure("weasel", {
				on = body,
				face = true,
				size = 5,
				from = 0.9,
				time = time,
				color = Color3.fromHex("d8f7c0"),
				glow = 1.6,
			})
			fx:ribbon(function(k)
				local goal = Paint.where(fx.target) or from
				local at = from:Lerp(goal, math.min(k * 1.3, 1))
					+ round(1, 1, 2.4 * k, k * 2)
					+ UP * math.abs(math.sin(k * 9)) * 1.2
				body.CFrame = CFrame.new(at)
				return at
			end, { time = time, width = 1.1, life = 0.38, color = PALE, tail = JADE, strip = "wind", core = false })
		end
	end,
	salve = function(fx)
		local target = fx.target or fx.caster
		fx:spiral({
			on = target,
			from = 2,
			to = 1.2,
			up = 3,
			turns = 1.4,
			time = 0.5,
			width = 0.5,
			color = Color3.fromHex("d8f7c0"),
			tail = LEAF,
			strip = "wind",
		})
		fx:puff(
			"mote",
			{ at = Paint.where(target), amount = 10, area = 1.6, color = Color3.fromHex("d8f7c0"), dir = UP }
		)
		fx:sound("heal", { at = Paint.where(target), volume = 0.5 })
	end,
	numb = function(fx)
		fx:flat("leaf", {
			on = fx.caster,
			offset = UP * 3.4,
			face = true,
			size = 1.1,
			color = Color3.fromHex("d8f7c0"),
			glow = 1.4,
			bob = 0.15,
		})
	end,
}

Wind["West Road"] = {
	cast = function(fx)
		curlAt(fx, 0, 1.1)
	end,
	road = function(fx)
		local a, b = Paint.ground(fx.at), Paint.ground(fx.to)
		local way = b - a
		local side = if way.Magnitude > 0.1 then way.Unit:Cross(UP) else Vector3.xAxis
		local function lane(i: number)
			local off = side * ((i * 0.618 % 1) * 2 - 1) * fx.radius * 0.85
			local tall = 0.8 + (i * 0.37 % 1) * 3
			local start = if i % 2 == 0 then 0 else 0.35
			fx:ribbon(function(k)
				local s = start + k * 0.62
				local spot = a:Lerp(b, s)
				return Paint.ground(spot + UP * 3)
					+ off
					+ side * math.sin(s * 9 + i) * 0.8
					+ UP * (tall + math.sin(s * 7 + i * 2) * 0.6)
			end, {
				time = 0.62,
				width = 1.3,
				life = 0.55,
				core = false,
				color = if i % 3 == 0 then MINT else PALE,
				tail = JADE,
				strip = if i % 4 == 0 then "ribbon" else "wind",
			})
		end
		-- One long gale opens the way, low over the ground.
		fx:flat(
			"ringDouble",
			{ at = a + UP * 2.5, dir = way, size = 8, from = 0.2, time = 0.4, color = WHITE, double = true }
		)
		for i = -1, 1, 2 do
			fx:ribbon(function(k)
				return a:Lerp(b, k) + side * i * fx.radius * 0.9 + UP * (0.7 + math.sin(k * 8) * 0.4)
			end, { time = 0.5, width = 1.4, life = 0.8, color = MINT, tail = JADE, strip = "wind", core = false })
		end
		for i = 1, 4 do
			fx:after(i * 0.05, function()
				lane(i)
			end)
		end
		fx:every(0.17, nil, function(i)
			if fx.alive then
				lane(i + 4)
				if i % 2 == 0 then
					fx:flutter("petal", {
						at = a:Lerp(b, i * 0.29 % 0.8) + UP * 1.6,
						amount = 3,
						size = 0.8,
						area = 3,
						speed = 2,
						up = 3,
						dir = way.Unit * 26,
						fall = 3,
						time = 1.2,
						color = PETAL,
						glow = 0.8,
					})
				end
			end
		end)
		fx:voice("big", { volume = 0.5, pitch = 1.3 })
		fx:hum(nil, 0.7)
	end,
}

Wind["Body of Leaves"] = {
	cast = function(fx)
		leaves(fx, fx.at, 6, 8)
		fx:sound("vanish", { volume = 0.5 })
	end,
	leaves = function(fx)
		local body = fx.caster
		-- The shape of you, held loosely: each leaf keeps near its own place on the body.
		local places = {
			Vector3.new(0, 2.1, 0),
			Vector3.new(0.5, 1.7, 0),
			Vector3.new(-0.5, 1.6, 0.2),
			Vector3.new(0.6, 0.8, 0),
			Vector3.new(-0.6, 0.8, 0),
			Vector3.new(0, 0.2, 0.3),
			Vector3.new(0.3, -0.5, 0),
			Vector3.new(1.5, 0.7, 0),
			Vector3.new(1.5, -0.4, 0),
			Vector3.new(-1.5, 0.7, 0),
			Vector3.new(-1.5, -0.4, 0),
			Vector3.new(0.5, -1.5, 0),
			Vector3.new(0.5, -2.5, 0),
			Vector3.new(-0.5, -1.5, 0),
			Vector3.new(-0.5, -2.5, 0),
		}
		for i, place in places do
			fx:flat("leaf", {
				on = body,
				offset = place,
				face = true,
				size = 1.25 + i % 3 * 0.25,
				from = 0.4,
				turn = i * 77,
				spin = if i % 2 == 0 then 130 else -110,
				bob = 0.25,
				color = LEAF:Lerp(STRAW, i % 4 * 0.2),
				glow = 0.7,
				double = true,
			})
		end
		fx:every(0.16, nil, function(i)
			if fx.alive then
				fx:spiral({
					on = body,
					from = 1.9,
					to = 1.3,
					up = 3.6,
					turns = 1,
					phase = i * 0.31,
					time = 0.34,
					width = 0.4,
					life = 0.28,
					color = PALE,
					tail = JADE,
					strip = "wind",
				})
				if i % 2 == 0 then
					fx:flutter("leaf", {
						at = body:GetPivot().Position,
						amount = 1,
						size = 0.7,
						area = 1,
						speed = 4,
						up = 2,
						fall = 4,
						swirl = 0.6,
						color = LEAF,
						glow = 0.6,
					})
				end
			end
		end)
		fx:each(nil, function()
			for _, part in body:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = 1
				end
			end
			return nil
		end)
		fx:hum(nil, 0.6)
		fx:onEnd(function()
			for _, part in body:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = 0
				end
			end
		end)
	end,
	gather = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:flutter("leaf", {
			at = at,
			amount = 14,
			inward = true,
			area = 5,
			size = 0.8,
			speed = 16,
			color = LEAF,
			glow = 0.6,
			time = 0.35,
		})
		fx:spiral({
			on = fx.caster,
			from = 4,
			to = 0.8,
			up = 2,
			turns = 1.6,
			time = 0.35,
			width = 0.5,
			color = PALE,
			tail = JADE,
			strip = "wind",
		})
		fx:sound("appear", { at = at, volume = 0.5 })
	end,
}

-- Support and summons -----------------------------------------------------------------------------------------------------------------------------------

Wind["Second Wind"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.6 })
	end,
	breath = function(fx)
		local from = Paint.where(fx.data.from) or fx:hand()
		local to = Paint.where(fx.target) or fx.at
		if (to - from).Magnitude < 4 then
			from = to + fx.dir * 5 + UP
		end
		for i = -1, 1 do
			stroke(fx, from, to, {
				bend = i * 2.2 + 0.4,
				curl = 1.8,
				time = 0.4,
				width = 1.4,
				color = if i == 0 then WHITE else LEAF,
				puff = if i == 0 then "mote" else nil,
			})
		end
	end,
	breeze = function(fx)
		local body = fx.caster
		-- Wings of breath open once behind the shoulders.
		for side = -1, 1, 2 do
			for i = 1, 3 do
				fx:after(i * 0.05, function()
					local from = body:GetPivot().Position + UP
					local out = fx.dir:Cross(UP) * side
					stroke(fx, from, from + out * (2 + i * 1.3) + UP * (6 - i * 1.6), {
						bend = side * 1.6,
						time = 0.25,
						width = 0.9,
						life = 0.5,
						color = if i == 1 then WHITE else MINT,
					})
				end)
			end
		end
		fx:every(0.42, nil, function(i)
			if fx.alive then
				fx:spiral({
					on = body,
					at = body:GetPivot().Position,
					from = 2.6,
					to = 1.7,
					up = 4.4,
					turns = 1.1,
					phase = i * 0.37,
					time = 0.55,
					width = 1,
					life = 0.45,
					color = PALE,
					tail = LEAF,
					strip = "wind",
					core = false,
				})
				fx:flutter("petal", {
					at = body:GetPivot().Position - UP * 2,
					amount = 2,
					size = 0.8,
					area = 1.8,
					speed = 1,
					up = 8,
					fall = 2,
					swirl = 0.8,
					time = 1.4,
					color = PETAL,
					glow = 1,
				})
			end
		end)
		fx:sound("buff", { volume = 0.4 })
	end,
	petal = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:puff("mote", { at = at, amount = 5, area = 1.5, color = Color3.fromHex("d4f7cf"), dir = UP, scale = 0.8 })
	end,
}

-- A dandelion head: a round of fine strokes, never a ball.
local function seedHead(fx: Fx, on: BasePart, offset: Vector3, size: number)
	fx:flat(
		"snow",
		{ on = on, offset = offset, face = true, size = size, color = WHITE, glow = 1.4, spin = 40, bob = 0.15 }
	)
	fx:flat("snow", {
		on = on,
		offset = offset,
		face = true,
		size = size * 0.8,
		color = PALE,
		glow = 1.2,
		spin = -55,
		bob = 0.15,
		turn = 30,
	})
	fx:flat(
		"ringSoft",
		{ on = on, offset = offset, face = true, size = size * 1.25, color = PALE, alpha = 0.5, glow = 1, bob = 0.15 }
	)
end

Wind["Seed Clocks"] = {
	cast = function(fx)
		curlAt(fx, nil, 1.4)
		fx:flutter("snow", {
			at = fx:hand(),
			amount = 6,
			size = 0.4,
			speed = 7,
			dir = fx.dir * 14,
			fall = 1,
			color = WHITE,
			glow = 1.2,
		})
	end,
	clock = function(fx)
		seedHead(fx, fx.part, UP * 2.6, 2.6)
		fx:beam(fx.at, fx.at + UP * 2, { width = 0.14, color = LEAF, strip = "vine", taper = false, sag = 0.2 })
		fx:flat("ringThin", { at = fx.at + UP * 0.15, size = 6, color = MINT, alpha = 0.6, spin = 30 })
		fx:sound("trap_set", { volume = 0.2, pitch = 1.5 })
	end,
	scatter = function(fx)
		local at = fx.at + UP * 1.2
		fx:flutter("snow", {
			at = at,
			amount = 14,
			size = 0.5,
			speed = 13,
			up = 7,
			fall = 3,
			swirl = 0.4,
			time = 1.5,
			color = WHITE,
			glow = 1.4,
		})
		fx:flat("ringBroken", { at = at, face = true, size = fx.radius * 2, from = 0.2, time = 0.3, color = PALE })
		for i = 1, 3 do
			stroke(fx, at, at + round(i, 3, 4, 0.1) + UP * 1.5, { bend = 1.2, curl = 0.9, time = 0.24, width = 0.4 })
		end
		fx:voice("hit", { at = at, volume = 0.5, pitch = 1.4 })
	end,
	seed = function(fx)
		seedHead(fx, fx.part, Vector3.zero, 1.8)
		fx:stream("mote", { on = fx.part, rate = 14, color = WHITE, scale = 0.6 })
		fx:sound("dash", { volume = 0.25, pitch = 1.4 })
	end,
	seedEnd = function(fx)
		fx:flutter("snow", { at = fx.at, amount = 7, size = 0.45, speed = 10, fall = 3, color = WHITE, glow = 1.3 })
	end,
}

Wind["Windmill Arms"] = {
	cast = function(fx)
		fx:sound("dash", { volume = 0.5 })
	end,
	mill = function(fx)
		-- Everything loose leans toward you, and goes round once before it arrives.
		fx:every(0.09, nil, function(i)
			if fx.alive then
				local middle = fx.caster:GetPivot().Position
				local phase = i * 0.29
				local tall = (i % 4) - 1.8
				fx:ribbon(function(k)
					local a = (phase + k * 0.75) * TAU
					local r = 13 * (1 - k) ^ 0.8 + 2.4
					return middle + Vector3.new(math.cos(a) * r, tall * (1 - k * 0.4), math.sin(a) * r)
				end, {
					time = 0.42,
					width = 0.6,
					life = 0.26,
					color = if i % 3 == 0 then DUST else PALE,
					tail = JADE,
					strip = "wind",
					core = i % 3 ~= 0,
				})
				if i % 3 == 0 then
					fx:flutter("leaf", {
						at = middle,
						amount = 2,
						inward = true,
						area = 10,
						size = 0.65,
						speed = 15,
						swirl = 0.7,
						color = LEAF,
						glow = 0.5,
						time = 0.7,
					})
				end
			end
		end)
		fx:flat(
			"slashWind",
			{ on = fx.caster, offset = UP * -2.5, size = 12, color = PALE, spin = 500, alpha = 0.5, double = true }
		)
		fx:hum(nil, 1)
	end,
	hurl = function(fx)
		local at = Paint.ground(fx.at) + UP * 1.5
		for i = 1, 7 do
			fx:ribbon(function(k)
				local a = (i / 7 + k * 0.3) * TAU
				return at + Vector3.new(math.cos(a), 0, math.sin(a)) * (2 + k * fx.radius * 1.15) + UP * k * 2.6
			end, { time = 0.26, width = 0.9, life = 0.32, color = PALE, tail = JADE, strip = "wind", ease = true })
		end
		fx:ring({ at = at - UP, from = 2, to = fx.radius * 1.2, time = 0.28, color = WHITE, thick = 0.2 })
		leaves(fx, at, 11, 17)
		fx:puff("dust", { at = at - UP, amount = 14, area = 3, color = DUST, speed = { 14, 28 } })
		fx:voice("big", { volume = 0.8 })
		fx:shake(0.4)
	end,
}

Wind["Paper Kite"] = {
	cast = function(fx)
		curlAt(fx, nil, 1.5)
		fx:sound("paper", { volume = 0.5 })
	end,
	kite = function(fx)
		follow(fx)
		local part: BasePart = fx.part
		fx:figure("kite", { on = part, face = true, size = 8, from = 0.4, color = PAPER, glow = 1.6, bob = 0.35 })
		fx:flat("eye", {
			on = part,
			offset = UP * 0.3,
			face = true,
			size = 2.4,
			color = Color3.fromHex("e0563f"),
			glow = 1.6,
			bob = 0.35,
		})
		-- String to the hand, and a tail of ribbon that writes its path.
		fx:beam(function()
			return fx:hand()
		end, part, { width = 0.16, color = WHITE, strip = "thread", sag = 2.5, taper = false, alpha = 0.3 })
		fx:every(0.5, nil, function(i)
			if fx.alive then
				fx:ribbon(function(k)
					local a = os.clock() * 5 + i
					return part.Position - UP * (1.8 + k * 2.4) + Vector3.new(math.sin(a), 0, math.cos(a)) * 0.9 * k
				end, {
					time = 0.5,
					width = 0.7,
					life = 0.6,
					color = Color3.fromHex("ff9f8a"),
					tail = Color3.fromHex("e0563f"),
					strip = "ribbon",
					core = false,
				})
			end
		end)
		fx:sound("paper", { at = part.Position, volume = 0.3, pitch = 1.3 })
		fx:onEnd(function()
			fx:flutter(
				"page",
				{ at = part.Position, amount = 5, size = 0.8, speed = 5, up = 2, fall = 4, color = PAPER, glow = 0.8 }
			)
		end)
	end,
	seen = function(fx)
		-- It dips toward what it has found.
		local target = fx.target
		local from = Paint.where(fx.data.from)
		if not target or not from then
			return
		end
		stroke(
			fx,
			from,
			(Paint.where(target) or fx.at) + UP * 3,
			{ bend = 1.5, curl = 1.2, time = 0.35, width = 0.4, color = PAPER }
		)
		fx:flat("eye", {
			on = target,
			offset = UP * 4.4,
			face = true,
			size = 1.6,
			from = 1.6,
			time = fx.time,
			color = PAPER,
			glow = 1.8,
			bob = 0.15,
		})
		fx:aura({ target = target, time = 0.5, color = PAPER, edge = WHITE, fill = 0.75 })
		fx:sound("tick", { at = Paint.where(target), volume = 0.25, pitch = 1.4 })
	end,
	ride = function(fx)
		fx:rush({ of = fx.caster, time = math.max(fx.time, 0.2), color = PALE, ghosts = 2, width = 1.4 })
		leaves(fx, fx.at, 5, 8)
		fx:sound("leap", { volume = 0.5 })
	end,
}

Wind["Willow Answer"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.35 })
	end,
	sway = function(fx)
		-- Hanging branches round a body that has stopped resisting.
		fx:figure("tree", {
			at = fx.at + fx.dir * 5 + UP * 3.5,
			size = 11,
			time = 0.7,
			from = 0.7,
			color = LEAF,
			glow = 1.2,
			alpha = 0.25,
		})
		for i = 1, 6 do
			local out = round(i, 6, 2.4)
			fx:beam(function()
				return (Paint.where(fx.caster) or fx.at) + out * 0.35 + UP * 4.4
			end, function()
				local t = os.clock() * 5 + i
				return (Paint.where(fx.caster) or fx.at)
					+ out
					+ Vector3.new(math.sin(t), 0, math.cos(t)) * 0.6
					- UP * 1.4
			end, { width = 0.5, color = LEAF, strip = "vine", sag = -0.9, grow = 0.12, alpha = 0.15 })
		end
		fx:flutter("leaf", {
			at = fx.at + UP * 3,
			amount = 4,
			size = 0.5,
			area = 2,
			speed = 2,
			up = 0,
			fall = 5,
			color = LEAF,
			glow = 0.6,
		})
	end,
	tossed = function(fx)
		-- The blow only pushes the air that you ride away on.
		stroke(fx, fx.at, fx.at + fx.dir * 15 + UP * 6, { bend = 2.5, curl = 2, time = 0.45, width = 1.8, life = 0.5 })
		stroke(
			fx,
			fx.at - UP,
			fx.at + fx.dir * 13 + UP * 3,
			{ bend = -2, curl = 1.4, time = 0.4, width = 1.3, life = 0.45, color = LEAF }
		)
		fx:flutter("petal", {
			at = fx.at,
			amount = 12,
			size = 0.9,
			speed = 8,
			dir = fx.dir * 22,
			up = 8,
			fall = 5,
			swirl = 0.5,
			time = 1.6,
			color = PETAL,
			glow = 1,
		})
		fx:flat(
			"ringDouble",
			{ at = fx.at, dir = fx.dir, size = 7, from = 0.25, time = 0.3, color = PALE, double = true }
		)
		fx:sound("counter", { volume = 0.5 })
		fx:voice("cast", { volume = 0.7 })
	end,
	lightfoot = function(fx)
		fx:every(0.4, nil, function(i)
			if fx.alive then
				local feet = fx.caster:GetPivot().Position - UP * 2.6
				fx:spiral({
					on = fx.caster,
					at = feet,
					from = 1.8,
					to = 1.2,
					up = -2,
					turns = 0.8,
					phase = i * 0.4,
					time = 0.3,
					width = 0.8,
					color = PALE,
					tail = LEAF,
					strip = "wind",
					core = false,
				})
				fx:flutter(
					"petal",
					{ at = feet, amount = 1, size = 0.5, speed = 3, up = 3, fall = 4, color = PETAL, glow = 0.9 }
				)
			end
		end)
	end,
}

Wind["Wing of the Roc"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.5, pitch = 0.7 })
		curlAt(fx, 0, 0.6)
	end,
	-- The sun goes: something is above, too large to have an outline.
	shadow = function(fx)
		local dir = flat(fx.dir)
		Cinema.hush(fx.caster, 1.4)
		local at = Paint.ground(fx.at) + UP * 0.25
		local body =
			fx:solid({ cf = CFrame.new(at - dir * 26), size = Vector3.one * 0.1, alpha = 1, time = 2.2, rise = 0.01 })
		if body then
			for i = -1, 1 do
				fx:flat("cloud", {
					on = body,
					offset = dir:Cross(UP) * i * 17 - dir * math.abs(i) * 8,
					size = 30,
					from = 0.9,
					time = 2,
					color = Color3.fromHex("10201f"),
					glow = 0,
					alpha = 0.45,
					fadeIn = 0.5,
					fadeOut = 0.6,
				})
			end
			fx:each(2.1, function(k)
				body.CFrame = CFrame.new(at + dir * (k * 62 - 26))
				return nil
			end)
		end
		leaves(fx, at + UP, 8, 5, dir * 8)
		fx:sound("rumble", { volume = 0.6, pitch = 0.7 })
		fx:sound("wing", { at = at + UP * 20, volume = 0.6, pitch = 0.45 })
	end,
	wing = function(fx)
		local dir = flat(fx.dir)
		local side = dir:Cross(UP)
		local at = Paint.ground(fx.at)
		-- One wing: seven great feathers, each a single stroke, low over the ground from one side to the other.
		for i = 0, 6 do
			fx:after(i * 0.03, function()
				local reach = 10 + i * 4.5
				local tall = 7.5 - i * 0.75
				fx:ribbon(function(k)
					local a = math.rad(-100 + 200 * k)
					return at
						+ dir * (math.cos(a) * reach * 0.8 - 6 + k * 6)
						+ side * math.sin(a) * reach
						+ UP * (tall - math.sin(k * math.pi) * tall * 0.65)
				end, {
					time = 0.34,
					width = 3.4 - i * 0.2,
					life = 0.42,
					color = if i % 2 == 0 then PALE else MINT,
					tail = PINE,
					strip = "wind",
					core = i % 2 == 0,
					bright = 2,
				})
			end)
		end
		fx:after(0.12, function()
			gust(fx, at + UP * 2, dir, 34, 90, 5, { width = 1.2, time = 0.4, curl = 2.6, life = 0.5 })
			fx:flutter("feather", {
				at = at + UP * 6,
				amount = 14,
				size = 1.7,
				area = 9,
				speed = 10,
				up = 4,
				dir = dir * 20,
				fall = 4,
				swirl = 0.3,
				time = 2.4,
				color = PALE,
				glow = 0.9,
			})
			for i = -1, 1 do
				fx:puff("dust", {
					at = at + side * i * 10 + UP,
					amount = 9,
					area = 5,
					dir = dir,
					spread = 40,
					color = DUST,
					speed = { 26, 48 },
					scale = 1.4,
				})
			end
			fx:voice("big", { volume = 1, pitch = 0.75 })
			fx:sound("wing", { at = at, volume = 0.9, pitch = 0.6 })
			fx:lens(10, 0.15)
			fx:shake(0.6)
		end)
	end,
}

for _, looks in Wind do
	looks.hit = looks.hit or hit
	looks[""] = looks[""] or function() end -- what the server does without a drawing; else the default of its shape shows
end

return Wind
