--!strict
-- How each Light ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Light is drawn thin and exact: rays with a white core, fine rings, dials, small stars, warm gold. Never a white screen.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Light: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local WHITE = Color3.fromHex("fff0b8")
local GOLD = Color3.fromHex("ffb520")
local AMBER = Color3.fromHex("d87410")
local ROSE = Color3.fromHex("ff7f9e")
local SKY = Color3.fromHex("62bcff")
local INK = Color3.fromHex("1c1712")
local RAINBOW = {
	Color3.fromHex("ff5a5f"),
	Color3.fromHex("ff9d3c"),
	Color3.fromHex("ffe04a"),
	Color3.fromHex("6fe37a"),
	Color3.fromHex("4fd0ff"),
	Color3.fromHex("5b7bff"),
	Color3.fromHex("b36bff"),
}

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function limb(fx: Fx, name: string): BasePart
	return (fx.caster:FindFirstChild(name) or fx.part) :: BasePart
end

local function polar(angle: number, radius: number, height: number?): Vector3
	return Vector3.new(math.cos(angle) * radius, height or 0, math.sin(angle) * radius)
end

-- A solid that follows a path: `where` gives its place in the world at every age.
local function moved(fx: Fx, options: any, where: (number) -> CFrame): BasePart?
	options.on, options.cf = workspace.Terrain, where(0)
	fx:each(options.time, function(_, _, age)
		options.cf = where(age)
		return nil
	end)
	return fx:solid(options)
end

-- A short star of light with a hair-thin ring.
local function gleam(fx: Fx, at: Vector3, size: number, color: Color3?)
	fx:flat(
		"glint",
		{ at = at, face = true, size = size * 2.4, time = 0.22, glow = 2.6, fadeIn = 0.04, fadeOut = 0.14 }
	)
	fx:flat("ringThin", {
		at = at,
		face = true,
		size = size * 2.8,
		time = 0.34,
		color = color or GOLD,
		glow = 2,
		fadeIn = 0.03,
		fadeOut = 0.25,
	})
	fx:puff("star", { at = at, amount = 4, scale = 0.7, speed = { 5, 12 }, color = color or fx.c.main })
end

-- One ray: a white thread inside a wide faint band of gold, dust shining in it, a spark where it ends.
local function thread(fx: Fx, color: Color3, width: number, time: number)
	local a, b = fx.at, fx.to
	fx:beam(a, b, { width = width * 0.45, time = time, color = WHITE, strip = "energy", grow = 0.05, taper = false })
	fx:beam(a, b, { width = width * 1.9, time = time * 1.3, color = color, strip = "ray", grow = 0.05, alpha = 0.35 })
	for i = 1, 3 do
		fx:puff("mote", { at = a:Lerp(b, i / 4), amount = 3, area = 1.2, color = color })
	end
	fx:puff("streak", { at = b, amount = 5, dir = a - b, spread = 50, scale = 0.7, color = color })
	gleam(fx, b, 0.9 + width * 0.5, color)
end

local function rayLook(fx: Fx)
	thread(fx, GOLD, 0.8, 0.28)
	fx:voice("cast", { at = fx.at, volume = 0.6 })
end

-- Light meets glass.
local function flash(fx: Fx)
	gleam(fx, fx.at, 1.5)
	fx:sound("glass_small", { at = fx.at, volume = 0.6, pitch = 1.25 })
end

local function quiet() end

-- A path that follows the thing this look belongs to.
local function trail(fx: Fx, width: number, color: Color3, strip: string?, life: number?)
	local part, last = fx.part, fx.part.Position
	fx:ribbon(function()
		if part.Parent then
			last = part.Position
		end
		return last
	end, { time = math.min(fx.time, 5), width = width, life = life or 0.22, color = color, strip = strip or "ray" })
end

local SHARED: { [string]: (Fx) -> () } = { ray = rayLook, flash = flash, quiet = quiet }
for i, color in RAINBOW do
	SHARED[`colour{i}`] = function(fx: Fx)
		thread(fx, color, 0.75, 0.5)
		if i == 4 then
			fx:voice("hit", { at = fx.at })
			fx:sound("chime_soft", { at = fx.at, volume = 0.7, pitch = 1.2 })
		end
	end
end

-- Sunbow --------------------------------------------------------------------------------------------------------------------

-- The bow: one bent sunbeam from tip to tip through the left hand, and a string to the right one.
local function bow(fx: Fx, time: number)
	local root = limb(fx, "HumanoidRootPart")
	local function tip(sign: number): () -> Vector3?
		return function()
			return fx:hand(-1) + UP * sign * 4.8 - root.CFrame.RightVector * -0.2 - root.CFrame.LookVector * 0.9
		end
	end
	local function grip(): Vector3?
		return fx:hand(-1) + root.CFrame.LookVector * 0.35
	end
	for _, sign in { -1, 1 } do
		fx:beam(grip, tip(sign), { width = 2.4, time = time, color = AMBER, sag = -0.9 * sign, grow = 0.08 })
		fx:beam(tip(sign), function()
			return fx:hand(1)
		end, { width = 0.3, time = time, color = AMBER, grow = 0.08, taper = false })
	end
end

Light["Sunbow"] = {
	cast = function(fx)
		bow(fx, 0.4)
		fx:voice("cast", { volume = 0.7 })
	end,
	charge = function(fx)
		bow(fx, 1.3)
		fx:beam(function()
			return fx:hand(1)
		end, function()
			return fx:hand(-1) + limb(fx, "HumanoidRootPart").CFrame.LookVector * 1.6
		end, { width = 1, time = 1.3, color = GOLD, strip = "ray", grow = 1.2 })
		fx:flat("ringDouble", {
			at = fx:hand(-1) + fx.dir * 1.5,
			dir = fx.dir,
			double = true,
			size = 7,
			from = 1.5,
			time = 1.3,
			color = GOLD,
			spin = 90,
		})
		fx:every(0.2, 6, function(i)
			fx:puff("mote", { at = fx:hand(-1), amount = 3 + i, area = 1.6, inward = true, color = GOLD })
			if i == 6 then
				gleam(fx, fx:hand(-1), 2)
				fx:sound("ready", { volume = 0.7 })
			end
		end)
	end,
	arrow = function(fx)
		local size = fx.data.size or 1
		trail(fx, 0.7 + size * 0.6, WHITE, "energy", 0.24 + size * 0.06)
		trail(fx, 1.8 + size * 1.6, GOLD, "ray", 0.3 + size * 0.1)
		fx:flat("glint", { on = fx.part, face = true, size = 3 + size * 1.5, glow = 2.6, spin = 90 })
		fx:stream("mote", { rate = 16, color = GOLD, area = 0.4 })
		fx:light({ on = fx.part, range = 9, power = 0.8 })
	end,
	arrowEnd = function(fx)
		gleam(fx, fx.at, 2.4)
		fx:puff("streak", { amount = 8, color = GOLD, scale = 0.8 })
	end,
	hit = function(fx)
		fx:strike({ dir = fx.dir, size = if (fx.data.damage or 0) > 20 then 2 else 1 })
		fx:flat("stabStreak", { dir = fx.dir:Cross(UP), at = fx.at, size = 9, tall = 0.8, time = 0.25, double = true })
	end,
}

-- Lent Daylight -------------------------------------------------------------------------------------------------------------

Light["Lent Daylight"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(1), radius = 3, time = 0.16, color = GOLD })
		fx:voice("cast", { volume = 0.6 })
	end,
	ribbon = function(fx)
		local a, b = fx.data.a, fx.data.b
		fx:beam(a, b, { width = 2.6, color = GOLD, strip = "ribbon", wave = 0.7, sag = -0.8, alpha = 0.1, flow = 1.5 })
		fx:beam(a, b, { width = 0.8, color = AMBER, strip = "energy", wave = 0.7, sag = -0.8, flow = 2 })
		fx:every(0.12, nil, function(i)
			local from, to = Paint.where(a), Paint.where(b)
			if from and to then
				fx:puff(
					"mote",
					{ at = from:Lerp(to, i * 0.17 % 1), amount = 2, area = 0.8, dir = to - from, color = GOLD }
				)
			end
		end)
		fx:hum(nil, 0.7)
	end,
	warm = function(fx)
		local body = fx.target or fx.caster
		local at = Paint.ground(Paint.where(body) or fx.at)
		fx:flat("ringDouble", { at = at + UP * 0.1, size = 11, time = 0.9, color = AMBER, spin = 30 })
		fx:pillar({ at = at, tall = 16, width = 2.4, time = 0.7, color = GOLD, strip = "ray" })
		fx:spiral({ on = body, from = 3, to = 1.6, up = 6, turns = 1.5, time = 0.6, width = 1.2, color = GOLD })
		-- A small sun stands over whoever is given the day.
		fx:figure(
			"sun",
			{ on = body, offset = UP * 6.5, size = 6, from = 0.3, time = 0.95, color = GOLD, glow = 2, spin = 40 }
		)
		fx:puff("mote", { at = at + UP, amount = 10, area = 1.6, dir = UP, color = GOLD, accel = UP * 4 })
		fx:sound("heal", { at = at, volume = 0.5 })
	end,
}

-- Polished Guard ------------------------------------------------------------------------------------------------------------

Light["Polished Guard"] = {
	cast = quiet,
	polish = function(fx)
		local arm = limb(fx, "Left Arm")
		local function face(): Vector3
			return arm.Position + limb(fx, "HumanoidRootPart").CFrame.LookVector * 1.1
		end
		local dir = limb(fx, "HumanoidRootPart").CFrame.LookVector
		fx:flat(
			"ringThin",
			{ at = face() - dir * 0.06, dir = dir, size = 6, double = true, glow = 2.2, color = GOLD, spin = 90 }
		)
		fx:flat(
			"circleLight",
			{ at = face() - dir * 0.06, dir = dir, size = 5, double = true, color = AMBER, alpha = 0.2 }
		)
		fx:solid({
			cf = CFrame.lookAlong(face(), dir) * CFrame.Angles(math.pi / 2, 0, 0),
			size = Vector3.new(4.4, 0.08, 4.4),
			column = true,
			material = M.SmoothPlastic,
			color = GOLD,
			alpha = 0.35,
			rise = 0.05,
			sink = 0.1,
		})
		-- One bright line runs over the polish.
		gleam(fx, face() + dir * 0.2 + UP * 1.2, 3)
		fx:beam(face() + UP * 2.1, face() - UP * 2.1, { width = 0.6, time = 0.25, color = WHITE })
		fx:sound("guard_up", { volume = 0.7, pitch = 1.2 })
	end,
}

-- Three Mirrors -------------------------------------------------------------------------------------------------------------

Light["Three Mirrors"] = {
	cast = function(fx)
		fx:every(0.13, 3, function(i)
			gleam(fx, fx:hand(1), 0.5)
			fx:sound("chime_soft", { volume = 0.5, pitch = 0.95 + i * 0.12 })
		end)
	end,
	disc = function(fx)
		local size, dir = fx.data.size or Vector3.new(5, 5.4, 0.6), fx.dir
		local at = fx.at + UP * size.Y / 2
		-- A solid gold plate with a pale face (two clear ones sort at random) and the drawing just off both sides.
		-- No glass: glass hides every picture on it.
		for layer, share in { 1.16, 1 } do
			fx:solid({
				cf = CFrame.lookAlong(at, dir) * CFrame.Angles(math.pi / 2, 0, 0),
				size = Vector3.new(size.X * share, 0.03 + layer * 0.02, size.X * share),
				column = true,
				material = M.SmoothPlastic,
				color = if layer == 1 then GOLD else SKY:Lerp(WHITE, 0.5),
			})
		end
		for _, side in { dir, -dir } do
			local spot = at + side * 0.06
			fx:flat(
				"circleLight",
				{ at = spot, dir = side, size = size.X * 0.9, color = AMBER, alpha = 0.1, spin = 14 }
			)
		end
		fx:flat("glow", { at = fx.at + UP * 0.1, size = size.X * 1.2, color = AMBER, alpha = 0.5 })
		gleam(fx, at, 1.6)
		fx:sound("glass_small", { at = at, volume = 0.6 })
		fx:every(1.3, nil, function()
			local side = dir:Cross(UP) * (math.random() - 0.5) * size.X * 0.7
			fx:puff("star", { at = at + side + UP * (math.random() - 0.5) * 3, amount = 1, speed = { 0, 0.4 } })
		end)
		fx:onEnd(function(how)
			if how == "break" then
				fx:shatter({
					at = at,
					amount = 10,
					size = 0.7,
					color = SKY:Lerp(WHITE, 0.6),
					material = M.Glass,
					alpha = 0.3,
				})
				fx:sound("glass_small", { at = at })
			end
		end)
	end,
	-- The lines everybody can read between the discs.
	thread = function(fx)
		fx:beam(fx.data.a, fx.data.b, { width = 0.14, color = GOLD, alpha = 0.45, taper = false, grow = 0.3 })
	end,
}

-- Bridge Step ---------------------------------------------------------------------------------------------------------------

Light["Bridge Step"] = {
	cast = function(fx)
		fx:puff("mote", { at = fx:hand(0), amount = 6, area = 1, color = GOLD })
	end,
	path = function(fx)
		fx:beam(fx.at, fx.to, { width = 0.16, time = 0.32, color = WHITE, grow = 0.08, taper = false })
		gleam(fx, fx.to, 0.8)
		fx:voice("cast")
	end,
	-- The body is one long bright stripe; five soft colours lie beside each other after it, arched like a bridge.
	dash = function(fx)
		local a = fx.at
		local b = a + fx.dir.Unit * fx.radius
		local side = fx.dir.Unit:Cross(UP)
		fx:rush({ time = fx.time, color = GOLD, ghosts = 0, width = 1.4 })
		fx:every(0.07, 3, function()
			fx:ghost({ of = fx.caster, color = AMBER, time = 0.3, alpha = 0.82, material = M.SmoothPlastic })
		end)
		for i, color in { RAINBOW[1], RAINBOW[2], RAINBOW[3], RAINBOW[5], RAINBOW[7] } do
			local off = side * (i - 3) * 0.62 - UP * 0.4
			fx:beam(a + off, b + off, {
				width = 0.75,
				time = 0.75 + i * 0.05,
				color = color,
				strip = "ray",
				sag = -fx.radius * 0.09,
				alpha = 0.3,
				grow = fx.time,
			})
		end
		fx:beam(a, b, { width = 0.5, time = 0.3, color = WHITE, strip = "energy", grow = fx.time })
		fx:after(fx.time, function()
			fx:puff("star", { at = b, amount = 8, area = 1.6, color = GOLD })
			fx:ring({ at = Paint.ground(b) + UP * 0.2, to = 4, thick = 0.2, time = 0.3, color = GOLD })
		end)
		fx:sound("dash", { volume = 0.8, pitch = 1.25 })
	end,
	again = function(fx)
		gleam(fx, Paint.where(fx.caster) or fx.at, 1.6)
	end,
}

-- Creeping Shade ------------------------------------------------------------------------------------------------------------

Light["Creeping Shade"] = {
	cast = function(fx)
		local foot = limb(fx, "Right Leg").Position - UP
		fx:ring({ at = Paint.ground(foot) + UP * 0.15, to = 4, thick = 0.3, time = 0.3, color = GOLD })
		fx:beam(
			foot,
			foot + limb(fx, "HumanoidRootPart").CFrame.LookVector * 6,
			{ width = 0.3, time = 0.3, color = GOLD }
		)
		fx:sound("snap", { volume = 0.4 })
	end,
	-- A sundial: fine rings, twelve marks, a standing pin; its dark finger goes round once and then it fires.
	dial = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.1
		fx:flat("glow", { at = floor, size = r * 2.3, color = AMBER, glow = 1, alpha = 0.35 })
		fx:flat("ringThin", { at = floor + UP * 0.03, size = r * 2.05, color = GOLD, glow = 2 })
		fx:flat("ringDouble", { at = floor + UP * 0.02, size = r * 1.5, color = GOLD, glow = 1.8 })
		for i = 1, 12 do
			local out = polar(i * math.pi / 6, 1)
			local long = if i % 3 == 0 then 1.5 else 0.8
			fx:solid({
				cf = CFrame.lookAlong(floor + out * (r - 0.7 - long / 2), out),
				size = Vector3.new(0.4, 0.4, long),
				material = M.Neon,
				color = GOLD,
			})
		end
		fx:solid({ at = floor, size = Vector3.new(0.45, 6, 0.45), color = GOLD, material = M.Metal, rise = 0.2 })
		moved(fx, { size = Vector3.new(1.2, 0.16, r * 0.86), color = INK, material = M.SmoothPlastic }, function(age)
			local out = polar(age / fx.time * math.pi * 2 - math.pi / 2, 1)
			return CFrame.lookAlong(floor + UP * 0.07 + out * r * 0.44, out)
		end)
		fx:every(fx.time / 12, 12, function(i)
			fx:sound("tick", { at = floor, volume = 0.35, pitch = 0.9 + i * 0.03 })
			fx:puff("star", { at = floor + polar(i * math.pi / 6 - math.pi / 2, r - 1), amount = 1, speed = { 0, 1 } })
		end)
	end,
	column = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:pillar({ at = floor, tall = 34, width = r * 0.9, time = 0.55, color = GOLD, strip = "ray" })
		fx:pillar({ at = floor, tall = 40, width = r * 0.3, time = 0.45, color = WHITE })
		fx:ring({ at = floor + UP * 0.3, from = r * 0.6, to = r * 1.5, thick = 0.3, time = 0.35, color = GOLD })
		fx:flat("circleLight", { at = floor + UP * 0.14, size = r * 2.2, time = 0.9, color = GOLD, glow = 2.2 })
		for i = 1, 6 do
			local foot = floor + polar(i * math.pi / 3, r * 0.8)
			fx:beam(foot, foot + UP * (9 + i % 3 * 4), { width = 0.4, time = 0.45, color = fx.c.main })
		end
		fx:puff("star", { at = floor + UP * 2, amount = 16, area = r * 0.7, dir = UP, speed = { 8, 22 }, spread = 25 })
		fx:light({ at = floor + UP * 4, range = 26, time = 0.45 })
		fx:voice("big")
		fx:shake(0.35, floor)
	end,
	warmth = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.1
		fx:flat("glow", { at = floor, size = fx.radius * 2.4, color = AMBER, glow = 0.9, alpha = 0.55 })
		fx:stream("mote", { rate = 7, area = fx.radius * 0.7, color = GOLD, dir = UP })
	end,
}

-- Open Palm -----------------------------------------------------------------------------------------------------------------

Light["Open Palm"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(1), radius = 2, time = 0.12, color = WHITE })
	end,
	-- One white frame drawn in ink for everybody near; then the colours come back.
	palm = function(fx)
		local at = fx.at + fx.dir * 2.4 + UP * 1.8
		fx:impact()
		fx:flat(
			"figureHand",
			{ at = at + UP * 0.6, face = true, size = 3, time = 0.3, color = WHITE, glow = 2.4, fadeIn = 0.03 }
		)
		fx:flat(
			"speedLines",
			{ at = at, dir = fx.dir, size = 9, time = 0.24, double = true, color = WHITE, alpha = 0.3 }
		)
		for i = 1, 9 do
			local angle = math.rad((i - 5) * 12)
			local way = CFrame.fromAxisAngle(UP, angle):VectorToWorldSpace(fx.dir)
			fx:beam(at + way * 1.5, at + way * (15 + i % 3 * 5) + UP * (i % 2 * 3 - 1), {
				width = 0.34,
				time = 0.3,
				color = if i % 2 == 0 then WHITE else GOLD,
				strip = "ray",
				grow = 0.08,
			})
		end
		fx:light({ at = at, range = 24, time = 0.25 })
		fx:voice("hit")
		fx:sound("clap", { at = at, volume = 0.5, pitch = 1.3 })
	end,
	dazzle = function(fx)
		local head = fx.at + UP * 2
		gleam(fx, head, 1.4, WHITE)
		for i = 1, 3 do
			fx:after(i * 0.2, function()
				fx:puff("star", { at = head + polar(i * 2, 1.4), amount = 2, speed = { 0, 2 }, color = GOLD })
			end)
		end
		if fx.mine or fx.target == game:GetService("Players").LocalPlayer.Character then
			fx:tint(fx.c.main, 0.3)
		end
	end,
}

-- Sun Crow ------------------------------------------------------------------------------------------------------------------

Light["Sun Crow"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.5, pitch = 1.5 })
		fx:sound("chime_soft", { volume = 0.5, pitch = 1.4 })
	end,
	crow = function(fx)
		local part = fx.part
		-- A dark bird with a gold rim, and the small sun it came from behind it.
		fx:flat("ringThin", { on = part, face = true, size = 5.4, color = GOLD, glow = 2.4, spin = 30 })
		fx:flat("glow", { on = part, face = true, size = 6.5, color = AMBER, glow = 1.3, alpha = 0.4 })
		fx:figure("crow", { on = part, size = 5, color = GOLD, glow = 2.4, bob = 0.4 })
		fx:figure("crow", { on = part, size = 4.5, color = INK, glow = 1, alpha = 0, bob = 0.4 })
		trail(fx, 1.1, GOLD, "ray", 0.4)
		fx:flutter("feather", { at = part.Position, amount = 6, color = GOLD, size = 0.7 })
		fx:every(0.9, nil, function()
			fx:puff("ember", { at = part.Position, amount = 3, speed = { 1, 4 }, color = GOLD, accel = UP * -6 })
		end)
		fx:sound("wing", { at = part.Position, volume = 0.6 })
		fx:onEnd(function()
			fx:flutter("feather", { at = part.Position, amount = 10, color = GOLD, size = 0.7 })
			fx:sound("vanish", { at = part.Position, volume = 0.6 })
		end)
	end,
	feather = function(fx)
		trail(fx, 0.7, GOLD, "ray", 0.35)
		fx:flat("feather", { on = fx.part, face = true, size = 1.8, color = GOLD, glow = 2.4, spin = 200 })
	end,
	featherEnd = function(fx)
		gleam(fx, fx.at, 0.9)
		fx:puff("ember", { amount = 6, color = GOLD, speed = { 5, 14 } })
	end,
}

-- Cave Dance ----------------------------------------------------------------------------------------------------------------

Light["Cave Dance"] = {
	cast = function(fx)
		fx:sound("stomp", { volume = 0.5 })
		fx:ring({ at = Paint.ground(fx.at) + UP * 0.2, to = 6, thick = 0.2, time = 0.3, color = ROSE })
	end,
	dance = function(fx)
		for i, color in { GOLD, ROSE, SKY } do
			local start = i * math.pi * 2 / 3
			fx:ribbon(function(k)
				local angle = start + k * math.pi * 7
				return (Paint.where(fx.caster) or fx.at) + polar(angle, 3.4, math.sin(angle * 1.5 + i) * 1.6)
			end, { time = math.min(fx.time, 3), width = 0.5, life = 0.4, color = color, strip = "ribbon" })
		end
	end,
	rings = function(fx)
		local floor, beat = Paint.ground(fx.at) + UP * 0.12, fx.data.beat or 1
		for i, color in { GOLD, ROSE, SKY, fx.c.main } do
			fx:after((i - 1) * 0.07, function()
				fx:ring({
					at = floor,
					from = 1,
					to = fx.radius * (0.55 + i * 0.11),
					thick = 0.16,
					time = 0.6,
					color = color,
				})
			end)
		end
		fx:flat(
			"circleLight",
			{ at = floor, size = 13, time = 0.8, color = if beat % 2 == 0 then ROSE else GOLD, spin = 60 }
		)
		fx:puff("star", { at = floor + UP * 2, amount = 7, area = 7, dir = UP, color = GOLD })
		fx:sound("chime_soft", { volume = 0.7, pitch = ({ 1, 1.12, 1.26, 1.5 })[beat] or 1 })
		fx:sound("clap", { volume = 0.35 })
	end,
	-- The dark comes off like old paper.
	peel = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:flutter("page", { at = at, amount = 6, size = 0.8, color = INK, glow = 0.6, up = 7 })
		fx:aura({ target = fx.target, time = 0.7, color = GOLD, fill = 0.75 })
		fx:sound("paper", { at = at, volume = 0.4 })
	end,
}

-- Day Boat ------------------------------------------------------------------------------------------------------------------

Light["Day Boat"] = {
	cast = function(fx)
		fx:slash({
			at = fx.at - UP,
			dir = limb(fx, "HumanoidRootPart").CFrame.LookVector,
			radius = 4,
			arc = 130,
			tilt = 70,
			color = GOLD,
			width = 0.9,
			strip = "water",
		})
		fx:sound("splash_small", { volume = 0.5 })
	end,
	-- Two long curved sides that meet at a high bow and stern, a deck line, and the disc of the day over them.
	boat = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		local function hull(along: number, side: number, up: number): () -> Vector3?
			return function()
				local cf = root.CFrame
				return cf.Position + cf.LookVector * along + cf.RightVector * side + UP * up
			end
		end
		for _, side in { -1, 1 } do
			-- Rail, waterline and ribs.
			local points = { { 9, 0, 2.6 }, { 5.4, 3.2, -0.6 }, { 1, 4.2, -1.4 }, { -2.6, 3.2, -1 }, { -5, 0, 1 } }
			for i = 1, 4 do
				local p, q = points[i], points[i + 1]
				local a, b = hull(p[1], p[2] * side, p[3]), hull(q[1], q[2] * side, q[3])
				fx:beam(a, b, { width = 0.24, color = AMBER, strip = "ray", taper = false, alpha = 0.3, sag = 0.3 })
				fx:beam(a, b, { width = 0.07, color = GOLD, strip = "energy", taper = false, sag = 0.3 })
				local c = hull(p[1] * 0.8, p[2] * side * 0.7, p[3] * 0.8 - 0.9)
				local d = hull(q[1] * 0.8, q[2] * side * 0.7, q[3] * 0.8 - 0.9)
				fx:beam(c, d, { width = 0.4, color = AMBER, strip = "ray", taper = false, alpha = 0.6 })
			end
		end
		fx:flat("sun", { on = root, offset = UP * 7, face = true, size = 3.4, color = GOLD, glow = 1.8, bob = 0.2 })
		fx:every(0.25, nil, function()
			local floor = Paint.ground(root.Position) + UP * 0.3
			for _, side in { -1, 1 } do
				local at = floor + root.CFrame.RightVector * side * 4 + root.CFrame.LookVector * 4
				fx:puff("mote", { at = at, amount = 2, area = 0.8, dir = root.CFrame.RightVector * side, color = GOLD })
			end
		end)
		fx:sound("bell_low", { volume = 0.6 })
		fx:hum(nil, 0.6)
		fx:onEnd(function(how)
			fx:puff("star", { at = root.Position, amount = 14, area = 5, color = GOLD, dir = UP })
			if how == "break" then
				fx:sound("guard_break", { at = root.Position })
			end
		end)
	end,
	hull = function(fx)
		local from = if typeof(fx.data.from) == "Vector3" then fx.data.from :: Vector3 else fx.at + fx.dir
		local way = (from - fx.at) * Vector3.new(1, 0, 1)
		local at = fx.at + (if way.Magnitude > 0.1 then way.Unit else fx.dir) * 6
		gleam(fx, at, 1.6)
		fx:sound("guard_hit", { at = at, volume = 0.6 })
	end,
}

-- Carried Dawn --------------------------------------------------------------------------------------------------------------

Light["Carried Dawn"] = {
	cast = function(fx)
		local options = { size = Vector3.one * 0.7, round = true, material = M.Neon, color = WHITE, time = 0.7 }
		local lamp = moved(fx, options, function()
			return CFrame.new(fx:hand(1) + UP * 0.6)
		end)
		if lamp then
			fx:flat("glow", { on = lamp, face = true, size = 4, time = 0.7, color = ROSE, glow = 1.8, alpha = 0.2 })
		end
		fx:gather({ at = fx:hand(1), radius = 2.4, time = 0.28, color = ROSE })
		fx:voice("cast")
	end,
	-- Morning on the ground: rose at the rim, gold inside, low rays all round and flowers that open.
	dawn = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.1
		fx:flat("glow", { at = floor, size = r * 2.5, color = ROSE, glow = 0.9, alpha = 0.55, fadeIn = 1 })
		fx:flat("glow", { at = floor + UP * 0.04, size = r * 1.5, color = GOLD, glow = 0.9, alpha = 0.5, fadeIn = 1.3 })
		fx:flat(
			"ringThin",
			{ at = floor + UP * 0.05, size = r * 2.05, color = ROSE, glow = 1.6, alpha = 0.45, fadeIn = 0.6 }
		)
		fx:flat(
			"markFlowers",
			{ at = floor + UP * 0.08, size = r * 1.1, color = ROSE, glow = 1.1, alpha = 0.6, fadeIn = 1.6 }
		)
		fx:flat(
			"markFlowers",
			{ at = floor + UP * 0.07, size = r * 0.7, turn = 70, color = GOLD, glow = 1.2, alpha = 0.5, fadeIn = 2 }
		)
		for i = 1, 14 do
			local foot = floor + polar(i * math.pi / 7, r * (0.97 + i % 2 * 0.03))
			local color = if i % 2 == 0 then ROSE else GOLD
			fx:beam(
				foot,
				foot + UP * (3 + i % 3 * 1.6),
				{ width = 1, color = color, strip = "ray", alpha = 0.5, grow = 0.6 }
			)
		end
		fx:ring({ at = floor + UP * 0.2, from = 2, to = r, thick = 0.25, time = 0.7, color = ROSE })
		fx:stream("mote", { rate = 14, area = r * 0.8, color = GOLD, dir = UP })
		fx:every(0.8, nil, function(i)
			fx:flutter(
				"petal",
				{ at = floor + polar(i * 2.4, r * 0.6, 5), amount = 3, color = ROSE, size = 0.5, up = 1 }
			)
		end)
		fx:light({ at = floor + UP * 6, range = 30, color = ROSE, power = 0.7 })
		fx:sound("heal", { at = floor, volume = 0.6, pitch = 0.9 })
		fx:hum(nil, 0.5)
	end,
}

-- Turning Halo --------------------------------------------------------------------------------------------------------------

-- The lit quarters of each caster's halo (server: "quarters").
local quartersOf: { [Model]: number } = {}

Light["Turning Halo"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(0), radius = 2.4, time = 0.22, color = GOLD })
		fx:voice("cast")
	end,
	-- A fine ring round the head and shoulders with four stones; each blow lights one.
	halo = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		local offset = UP * 3.3
		quartersOf[fx.caster] = 0
		local tilt = CFrame.Angles(math.rad(-14), 0, math.rad(6))
		fx:flat(
			"ringThin",
			{ on = root, offset = offset, dir = tilt.UpVector, size = 4.4, double = true, color = GOLD, glow = 2 }
		)
		for i = 1, 4 do
			local stone: BasePart? = nil
			local options = { size = Vector3.one * 0.42, round = true, material = M.SmoothPlastic, color = AMBER }
			stone = moved(fx, options, function(age)
				local bright = i <= (quartersOf[fx.caster] or 0)
				if stone then
					stone.Material = if bright then M.Neon else M.SmoothPlastic
					stone.Color = if bright then fx.c.main else AMBER
				end
				local out = tilt:VectorToWorldSpace(polar(i * math.pi / 2 + age * 0.9, 2))
				return CFrame.new(root.Position + offset + out)
			end)
		end
		fx:sound("buff", { volume = 0.7 })
		fx:light({ on = root, range = 11, power = 0.6 })
		fx:onEnd(function()
			quartersOf[fx.caster] = nil
			gleam(fx, root.Position + offset, 1.6)
		end)
	end,
	quarters = function(fx)
		local now = fx.data.amount or 0
		local before = quartersOf[fx.caster] or 0
		quartersOf[fx.caster] = now
		if now > before then
			fx:sound("chime_soft", { volume = 0.6, pitch = 0.9 + now * 0.12 })
		end
		if now == 4 then
			gleam(fx, (Paint.where(fx.caster) or fx.at) + UP * 3.3, 1.4)
			fx:sound("ready", { volume = 0.7 })
		end
	end,
	-- Leaves flat over the ground, wide and thin, tilted so it reads from behind.
	crescent = function(fx)
		local dir = fx.dir * Vector3.new(1, 0, 1)
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
		local side = dir:Cross(UP)
		local part = fx.part
		for i, color in { GOLD, WHITE } do
			local function edge(sign: number): () -> Vector3?
				return function()
					return part.Position + side * sign * 5 - dir * 2.6 + UP * sign * 1.5
				end
			end
			local function mid(): Vector3?
				return part.Position + dir * 1.4
			end
			local width = if i == 1 then 2 else 0.6
			fx:beam(edge(-1), mid, { width = width, color = color, strip = "ray", grow = 0.05, taper = true })
			fx:beam(mid, edge(1), { width = width, color = color, strip = "ray", grow = 0.05, taper = true })
		end
		for _, sign in { -1, 0, 1 } do
			local last = part.Position
			fx:ribbon(function()
				if part.Parent then
					last = part.Position + side * sign * 4 - dir * math.abs(sign) * 2 + UP * sign * 1.2
				end
				return last
			end, { time = 0.6, width = 1, life = 0.25, color = GOLD, strip = "ray" })
		end
		fx:slash({ at = Paint.where(fx.caster), dir = dir, radius = 6, arc = 170, tilt = 30, color = GOLD, width = 1.4 })
		fx:stream("star", { rate = 26, area = 3.4, color = GOLD })
		fx:light({ on = part, range = 14 })
		fx:voice("big")
		fx:shake(0.35)
	end,
	crescentEnd = function(fx)
		fx:puff("star", { amount = 12, area = 3, color = GOLD })
	end,
}

-- Long Spear of Noon --------------------------------------------------------------------------------------------------------

Light["Long Spear of Noon"] = {
	cast = function(fx)
		fx:beam(function()
			return fx:hand(1)
		end, function()
			return fx:hand(-1)
		end, { width = 0.4, time = 0.16, color = GOLD })
		fx:sound("breath", { volume = 0.4 })
	end,
	-- The shaft shoots out, stands for a blink and snaps back into the hands.
	spear = function(fx)
		local a, b = fx.at, fx.to
		local dir = (b - a).Unit
		local tip = a
		fx:each(0.34, function(k)
			tip = a:Lerp(b, if k < 0.2 then k / 0.2 elseif k < 0.55 then 1 else math.max(0.05, 1 - (k - 0.55) / 0.45))
			return nil
		end)
		local function head(): Vector3?
			return tip
		end
		local function hands(): Vector3?
			return fx:hand(0)
		end
		fx:beam(hands, head, { width = 0.34, time = 0.34, color = WHITE, strip = "energy", grow = 0, taper = false })
		fx:beam(hands, head, { width = 1.5, time = 0.34, color = GOLD, strip = "ray", grow = 0, alpha = 0.25 })
		-- A long leaf-shaped blade: two bands that close to a point.
		local side = dir:Cross(UP)
		for _, sign in { -1, 1 } do
			fx:beam(function()
				return tip - dir * 3.4
			end, function()
				return tip + dir * 0.8
			end, { width = 0.9, time = 0.3, color = fx.c.main, sag = 0.35 * sign, strip = "energy", grow = 0 })
			fx:beam(b, b - dir * 5 + side * sign * 1.8, { width = 0.3, time = 0.22, color = GOLD, strip = "ray" })
		end
		fx:flat(
			"ringThin",
			{ at = a + dir * 3, dir = dir, size = 3.4, time = 0.25, double = true, color = GOLD, glow = 2 }
		)
		gleam(fx, b, 1.5)
		fx:voice("cast", { pitch = 0.85 })
		fx:shake(0.12)
	end,
}

-- Returning Disc ------------------------------------------------------------------------------------------------------------

Light["Returning Disc"] = {
	cast = function(fx)
		local hand = limb(fx, "Right Arm")
		fx:every(0.05, 4, function(i)
			local at = fx:hand(1) + UP * 0.5
			fx:flat(
				"ringThin",
				{ at = at, size = 1.4 + i * 0.4, time = 0.12, color = GOLD, glow = 2.4, double = true, fadeIn = 0.02 }
			)
		end)
		fx:puff("mote", { at = hand.Position + UP * 2, amount = 5, area = 1, color = GOLD })
		fx:sound("chime_soft", { volume = 0.4, pitch = 1.5 })
	end,
	wheel = function(fx)
		local part = fx.part
		-- Lies a little tilted so its round shape reads from behind.
		local dir = (UP + (fx.dir * Vector3.new(1, 0, 1)) * -0.55).Unit
		fx:flat("ringDouble", { on = part, dir = dir, size = 4.2, double = true, color = GOLD, glow = 2.6, spin = 720 })
		fx:flat(
			"circleLight",
			{ on = part, dir = dir, size = 3.2, double = true, color = WHITE, glow = 1.8, spin = -900, alpha = 0.2 }
		)
		for i = 1, 2 do
			local last = part.Position
			fx:ribbon(function(k)
				if part.Parent then
					last = part.Position + polar(k * fx.time * 22 + i * math.pi, 1.8)
				end
				return last
			end, { time = math.min(fx.time, 4), width = 0.4, life = 0.18, color = if i == 1 then WHITE else GOLD })
		end
		fx:light({ on = part, range = 9, power = 0.7 })
		fx:voice("cast")
	end,
	turn = function(fx)
		gleam(fx, fx.at, 1.3)
		fx:sound("chime_soft", { at = fx.at, volume = 0.6, pitch = 1.3 + math.random() * 0.3 })
	end,
	wheelEnd = function(fx)
		fx:puff("star", { amount = 8, color = GOLD })
	end,
	catch = function(fx)
		local at = fx:hand(1)
		gleam(fx, at, 1.4)
		fx:puff("mote", { at = at, amount = 10, area = 1.4, inward = true, color = GOLD })
		fx:sound("ready", { volume = 0.6, pitch = 1.2 })
	end,
}

-- Splitting Jewel -----------------------------------------------------------------------------------------------------------

Light["Splitting Jewel"] = {
	cast = function(fx)
		fx:puff("star", { at = fx:hand(1), amount = 4, color = WHITE })
	end,
	toss = function(fx)
		local a, b = fx.at, fx.to
		fx:ribbon(function(k)
			return a:Lerp(b, k) + UP * math.sin(k * math.pi) * 3
		end, { time = 0.35, width = 0.5, life = 0.25, color = SKY, strip = "ray" })
		fx:voice("cast", { volume = 0.5 })
	end,
	-- Clear cut glass: two crossed blocks turning on their corner, with a little of every colour round it.
	jewel = function(fx)
		local part = fx.part
		local tilt = CFrame.Angles(math.rad(54), 0, math.rad(45))
		for i, size in { 1.7, 1.2 } do
			moved(fx, {
				size = Vector3.one * size,
				material = if i == 1 then M.Glass else M.Neon,
				color = if i == 1 then SKY:Lerp(WHITE, 0.5) else WHITE,
				alpha = if i == 1 then 0.35 else 0.55,
			}, function(age)
				local turn = CFrame.Angles(0, age * (if i == 1 then 1 else -1.4), 0)
				return CFrame.new(part.Position + UP * math.sin(age * 2) * 0.2) * turn * tilt
			end)
		end
		fx:flat("glint", { on = part, face = true, size = 3.4, color = WHITE, glow = 2, alpha = 0.2, spin = 20 })
		fx:flat("ringThin", { at = Paint.ground(part.Position) + UP * 0.1, size = 4, color = SKY, alpha = 0.3 })
		fx:every(0.5, nil, function(i)
			local at = part.Position + polar(i * 0.9, 1.6)
			fx:puff("star", { at = at, amount = 1, speed = { 0, 1 }, color = RAINBOW[i % 7 + 1] })
		end)
		fx:sound("glass_small", { at = part.Position, volume = 0.5, pitch = 1.3 })
		fx:onEnd(function(how)
			if how then
				fx:shatter({ at = part.Position, amount = 9, size = 0.4, material = M.Glass, color = SKY, alpha = 0.3 })
				fx:sound("glass_small", { at = part.Position })
			end
		end)
	end,
}

-- Harbour Flame -------------------------------------------------------------------------------------------------------------

-- The way each lighthouse shines right now (server: "sweep").
local sweepOf: { [Model]: Vector3 } = {}

Light["Harbour Flame"] = {
	cast = function(fx)
		fx:gather({ at = fx.at + UP * 1.2, radius = 3.4, time = 0.2, color = GOLD })
		fx:sound("stomp", { volume = 0.4 })
	end,
	sweep = function(fx)
		sweepOf[fx.caster] = fx.data.dir
	end,
	-- A broad band of lamp light with dust in it, narrow at the chest and wide at sea.
	lamp = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		local now = root.CFrame.LookVector
		sweepOf[fx.caster] = now
		fx:each(nil, function(_, dt)
			now = now:Lerp(sweepOf[fx.caster] or now, math.min(1, dt * 9))
			return nil
		end)
		local function from(): Vector3?
			return root.Position + UP * 4.4
		end
		local function out(angle: number, far: number, up: number): () -> Vector3?
			return function()
				local way = CFrame.fromAxisAngle(UP, math.rad(angle)):VectorToWorldSpace(now)
				return root.Position + way * far + UP * up
			end
		end
		for i, angle in { -12, -6, 0, 6, 12 } do
			fx:beam(from, out(angle, 34, 0.6), {
				width = if angle == 0 then 0.4 else 1,
				color = if i % 2 == 0 then GOLD else AMBER,
				strip = "ray",
				alpha = if angle == 0 then 0.3 else 0.68,
				taper = false,
				grow = 0.2,
				flow = 0.4,
			})
		end
		fx:flat("glint", { on = root, offset = UP * 4.4, face = true, size = 2.4, color = GOLD, spin = 40 })
		fx:flat("ringThin", { on = root, offset = UP * 4.4, face = true, size = 2.4, color = GOLD, glow = 2 })
		fx:every(0.08, nil, function(i)
			local at = out((i * 7) % 24 - 12, 6 + (i * 11) % 26, (i % 5) * 0.7)()
			if at then
				fx:puff("mote", { at = at, amount = 2, area = 1.6, color = GOLD })
			end
		end)
		fx:light({ on = root, range = 16, power = 0.7 })
		fx:hum()
		fx:onEnd(function()
			sweepOf[fx.caster] = nil
		end)
	end,
	dazzle = function(fx)
		fx:puff("star", { at = fx.at + UP * 1.6, amount = 1, area = 1, color = WHITE, speed = { 0, 3 } })
	end,
}

-- Far Mirage ----------------------------------------------------------------------------------------------------------------

Light["Far Mirage"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.5 })
	end,
	-- A bright copy of you that walks off; the air ripples where it came apart.
	image = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		local part, start, cf = fx.part, fx.part.Position, root.CFrame
		local time = math.min(fx.time, 4) - 0.35
		fx:after(0.35, function()
			local way = (part.Position - start) * Vector3.new(1, 0, 1)
			local dir = if way.Magnitude > 0.05 then way.Unit else cf.LookVector
			fx:ghost({
				at = CFrame.lookAlong(cf.Position + dir * 1.6, dir),
				time = time,
				alpha = 0.1,
				real = true,
				drift = dir * 4.6,
			})
			fx:ghost({
				at = CFrame.lookAlong(cf.Position + dir * 1.6, dir),
				time = time,
				alpha = 0.92,
				color = GOLD,
				drift = dir * 4.6,
			})
		end)
		fx:flat("ringThin", { on = part, offset = UP * -1.8, size = 5, color = GOLD, alpha = 0.3 })
		for i = -2, 2 do
			local at = start + root.CFrame.RightVector * i * 1.2
			fx:beam(at - UP * 3, at + UP * 4, { width = 0.5, time = 0.5, color = GOLD, wave = 0.5, alpha = 0.5 })
		end
		fx:stream("mote", { rate = 9, area = 1.6, color = GOLD })
		fx:sound("appear", { at = start, volume = 0.7, pitch = 1.2 })
		fx:onEnd(function()
			fx:puff("star", { at = part.Position, amount = 14, area = 2, color = GOLD })
			fx:sound("vanish", { at = part.Position, volume = 0.6, pitch = 1.2 })
		end)
	end,
	shimmer = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		fx:every(0.4, nil, function(i)
			local at = root.Position + polar(i * 2.2, 2.4)
			fx:beam(at - UP * 2.4, at + UP * 2.4, { width = 0.3, time = 0.5, color = GOLD, wave = 0.4, alpha = 0.6 })
		end)
	end,
}

-- Born Armed ----------------------------------------------------------------------------------------------------------------

Light["Born Armed"] = {
	cast = function(fx)
		fx:flat("circleLight", { at = Paint.ground(fx.at) + UP * 0.1, size = 6, time = 0.3, color = GOLD })
		fx:sound("breath", { volume = 0.4 })
	end,
	-- Half a sun comes up out of the ground under the fist and its rim carries the enemy.
	rise = function(fx)
		local floor = Paint.ground(fx.at)
		local eye = workspace.CurrentCamera
		local face = if eye then (eye.CFrame.Position - floor) * Vector3.new(1, 0, 1) else Vector3.zAxis
		local side = (if face.Magnitude > 0.1 then face.Unit else Vector3.zAxis):Cross(UP)
		local height = 0
		fx:each(0.5, function(k)
			height = (1 - (1 - math.min(1, k * 2.2)) ^ 3) * 5
			return nil
		end)
		local function rim(angle: number, radius: number): () -> Vector3?
			return function()
				return floor + side * math.cos(angle) * radius + UP * (math.sin(angle) * radius - 3 + height)
			end
		end
		for i = 0, 5 do
			local a, b = i * math.pi / 6, (i + 1) * math.pi / 6
			fx:beam(
				rim(a, 3.6),
				rim(b, 3.6),
				{ width = 0.7, time = 0.45, color = GOLD, strip = "ray", taper = false, sag = -0.3 }
			)
			fx:beam(rim(a, 3.6), rim(b, 3.6), { width = 0.2, time = 0.45, color = WHITE, taper = false, sag = -0.3 })
		end
		for i = 0, 6 do
			local angle = i * math.pi / 6
			fx:beam(
				rim(angle, 4.2),
				rim(angle, 6 + i % 2 * 1.6),
				{ width = 0.45, time = 0.4, color = AMBER, strip = "ray" }
			)
		end
		fx:spiral({ from = 1.2, to = 1.8, up = 9, turns = 1, at = floor, time = 0.28, color = GOLD, width = 0.7 })
		fx:puff("ember", { at = floor + UP, amount = 14, dir = UP, spread = 25, speed = { 14, 34 }, color = GOLD })
		fx:ring({ at = floor + UP * 0.2, to = 6, thick = 0.25, time = 0.3, color = GOLD })
		fx:light({ at = floor + UP * 2, range = 16, time = 0.4 })
		fx:voice("hit")
	end,
	launch = function(fx)
		fx:strike({ size = 2, dir = UP })
		fx:shake(0.3, fx.at)
		fx:freeze(0.05)
	end,
}

-- Stored Noon ---------------------------------------------------------------------------------------------------------------

Light["Stored Noon"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(0) + UP, radius = 3, time = 0.26, color = GOLD })
		fx:tint(Color3.fromHex("b9a98a"), 0.25)
	end,
	pour = function(fx)
		local body = fx.target or fx.caster
		local from = fx:hand(0) + UP
		for i = 1, 3 do
			fx:ribbon(function(k)
				local to = (Paint.where(body) or fx.at) + UP * 2
				return from:Lerp(to, k) + UP * math.sin(k * math.pi) * (2 + i) + polar(i * 2 + k * 4, 0.6)
			end, {
				time = 0.3 + i * 0.05,
				width = 0.6,
				life = 0.3,
				color = if i == 2 then WHITE else GOLD,
				strip = "ribbon",
			})
		end
		fx:voice("cast")
	end,
	noon = function(fx)
		local body = fx.target or fx.caster
		local arm = body:FindFirstChild("Right Arm") or body.PrimaryPart
		if arm and arm:IsA("BasePart") then
			fx:flat(
				"glint",
				{ on = arm, offset = UP * -0.8, face = true, size = 2.6, color = WHITE, glow = 2, spin = 60 }
			)
			fx:flat("ringThin", { on = arm, offset = UP * -0.8, face = true, size = 2.2, color = GOLD, glow = 2.2 })
		end
		fx:aura({ target = body, time = fx.time, color = GOLD, fill = 0.88 })
		fx:every(0.5, nil, function()
			fx:puff("mote", { at = Paint.where(body), amount = 2, area = 1.4, color = GOLD })
		end)
		fx:sound("buff", { at = Paint.where(body), volume = 0.7 })
	end,
	noonRay = function(fx)
		thread(fx, GOLD, 1, 0.32)
		fx:voice("hit", { at = fx.at, volume = 0.7 })
	end,
}

-- Ten Suns ------------------------------------------------------------------------------------------------------------------

-- A small sun: white heart, gold disc, thin ring, turning rays.
local function smallSun(fx: Fx, part: BasePart, size: number, time: number?)
	fx:flat("glow", { on = part, face = true, size = size * 2.6, time = time, color = AMBER, glow = 1.6, alpha = 0.3 })
	fx:flat("sun", { on = part, face = true, size = size * 1.7, time = time, color = GOLD, glow = 2, spin = 50 })
	fx:solid({
		on = part,
		round = true,
		size = Vector3.one * size * 0.62,
		material = M.Neon,
		color = fx.c.main,
		time = time,
		rise = 0.2,
	})
end

local function fallingSun(i: number): (Fx) -> ()
	return function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		local root = limb(fx, "HumanoidRootPart")
		local start = root.Position + UP * 15 + root.CFrame.RightVector * (i - 3) * 5 + root.CFrame.LookVector * 6
		fx:flat("ringThin", { at = floor + UP * 0.12, size = r * 2, color = GOLD, glow = 2.2 })
		fx:flat("glow", { at = floor + UP * 0.08, size = r * 2.2, color = AMBER, glow = 0.8, alpha = 0.5 })
		local ball = moved(fx, { size = Vector3.one * 0.2, round = true, alpha = 1, rise = 0.01 }, function(age)
			local k = math.min(1, age / fx.time)
			local fall = math.max(0, (k - 0.35) / 0.65) ^ 2
			return CFrame.new(start:Lerp(floor + UP, fall) + UP * math.sin(math.min(1, k / 0.35) * math.pi) * 1.5)
		end)
		if not ball then
			return
		end
		smallSun(fx, ball, 2.2)
		local last = start
		fx:ribbon(function()
			if ball.Parent then
				last = ball.Position
			end
			return last
		end, { time = fx.time, width = 1.5, life = 0.28, color = GOLD, strip = "flame" })
	end
end

Light["Ten Suns"] = {
	cast = function(fx)
		for _, side in { -1, 1 } do
			fx:beam(function()
				return fx:hand(side)
			end, function()
				return fx:hand(side) + UP * 6
			end, { width = 0.5, time = 0.4, color = GOLD, strip = "ray", grow = 0.3 })
		end
		fx:voice("cast", { pitch = 0.8 })
	end,
	row = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		fx:tint(Color3.fromHex("ffcf8a"), 0.25)
		fx:lens(6, 1.6)
		-- The five wait above in a row and leave one by one.
		for i = 1, 5 do
			local at = root.Position + UP * 15 + root.CFrame.RightVector * (i - 3) * 5 + root.CFrame.LookVector * 6
			local wait_ = (i - 1) * 0.4
			local place = fx:solid({
				at = at,
				size = Vector3.one * 0.2,
				round = true,
				alpha = 1,
				time = wait_ + 0.1,
				rise = 0.01,
			})
			if place and wait_ > 0.2 then
				smallSun(fx, place, 1.8, wait_ + 0.1)
			end
		end
	end,
	sun1 = fallingSun(1),
	sun2 = fallingSun(2),
	sun3 = fallingSun(3),
	sun4 = fallingSun(4),
	sun5 = fallingSun(5),
	sunburst = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:flat(
			"impactBurst",
			{ at = floor + UP * 2, face = true, size = r * 1.7, time = 0.16, color = GOLD, glow = 2.2, fadeIn = 0.02 }
		)
		fx:ring({ at = floor + UP * 0.25, to = r * 1.4, thick = 0.25, time = 0.32, color = GOLD })
		for i = 1, 5 do
			local out = polar(i * math.pi * 0.4 + fx.at.X, 1)
			fx:beam(
				floor + UP + out,
				floor + out * r + UP * 4,
				{ width = 0.5, time = 0.25, color = fx.c.main, strip = "ray" }
			)
		end
		fx:puff("ember", { at = floor + UP, amount = 12, speed = { 12, 30 }, dir = UP, spread = 70, color = GOLD })
		fx:puff("smoke", { at = floor + UP, amount = 4, scale = 1.1, color = Color3.fromHex("b98a5c") })
		fx:mark("scorch", { at = floor, size = r * 1.6, color = Color3.fromHex("5a341c"), glow = 0.5 })
		fx:light({ at = floor + UP * 2, range = 18, time = 0.35, color = GOLD })
		fx:voice("hit", { pitch = 0.8 })
		fx:shake(0.18, floor)
	end,
}

for _, looks in Light do
	for name, draw in SHARED do
		looks[name] = looks[name] or draw
	end
end

return Light
