--!strict
-- How each Threads ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Everything here is line: thin, taut, rose, with knots at the ends and golden beads. Lines snap tight, cross and sew;
-- when they are cut both ends curl back.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx
type Look = (Fx) -> ()
type Way = () -> Vector3?

local Threads: { [string]: { [string]: Look } } = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = math.pi * 2
local M = Enum.Material
local SILK = Color3.fromHex("fff0f3")
local PINK = Color3.fromHex("ffb3c6")
local GOLD = Color3.fromHex("ffd88a")
local STRAW = Color3.fromHex("e8cf94")
local WOOD = Color3.fromHex("8a5a3c")
local DARK = Color3.fromHex("4b2a34")
local THIN = 0.26

-- Shared pieces ---------------------------------------------------------------------------------------------

local function hidden(fx: Fx): Part
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Transparency, part.Size = 1, Vector3.one * 0.2
	part.CFrame = CFrame.new()
	part.Parent = fx.part
	return part
end

-- An even band without a picture: the shared strips are all tapered, and thread must not be.
local function plain(
	parent: Instance,
	a: Attachment,
	b: Attachment,
	color: Color3,
	width: number,
	segments: number
): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera, beam.LightInfluence, beam.LightEmission, beam.Brightness = true, 0, 0.35, 1.6
	beam.Width0, beam.Width1, beam.Segments = width, width, segments
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = parent
	return beam
end

-- One taut line. Options as in fx:beam (width, time, color, sag, wave, grow); core = false leaves out the white middle.
local function line(fx: Fx, a: Paint.Place, b: Paint.Place, o: { [string]: any }?)
	local options: any = o or {}
	local width, grow = options.width or THIN, options.grow or 0.06
	local part = hidden(fx)
	local tips = { Instance.new("Attachment"), Instance.new("Attachment") }
	tips[1].Parent, tips[2].Parent = part, part
	local beams = { plain(part, tips[1], tips[2], options.color or fx.c.main, width, 14) }
	if options.core ~= false then
		local core = plain(part, tips[1], tips[2], Color3.new(1, 1, 1), width * 0.34, 14)
		core.ZOffset = 0.05
		table.insert(beams, core)
	end
	local lasts = options.time == nil and fx.lasting
	local time = options.time or if fx.lasting then math.huge else 0.3
	local ending: number? = nil
	fx:each(time, function(_, _, age): boolean?
		if ending == nil and lasts and not fx.alive then
			ending = age
		end
		local p, q = Paint.where(a), Paint.where(b)
		local left = if ending then 0.2 - (age - ending) elseif time < math.huge then time - age else 1
		if left <= 0 or not p or not q then
			return true
		end
		q = p:Lerp(q, math.min(1, age / math.max(grow, 0.01)))
		-- The two middle points of the curve hang down together.
		local third = (q - p) / 3
		local hang = UP * ((if options.wave then math.sin(age * 9) * options.wave else 0) - (options.sag or 0)) / 0.75
		local out, back = third + hang, third - hang
		if out.Magnitude < 0.02 or back.Magnitude < 0.02 then
			return nil
		end
		tips[1].WorldPosition, tips[1].WorldAxis = p, out.Unit
		tips[2].WorldPosition, tips[2].WorldAxis = q, back.Unit
		local fade = NumberSequence.new(1 - math.clamp(left / 0.15, 0, 1))
		for _, beam in beams do
			beam.CurveSize0, beam.CurveSize1 = out.Magnitude, back.Magnitude
			beam.Transparency = fade
		end
		return nil
	end, function()
		part:Destroy()
	end)
end

-- A real knot: one thread that goes over and under itself in three loops. It faces the camera, or stands as `cf`.
local function knotAt(fx: Fx, on: Paint.Place, size: number, o: { [string]: any }?)
	local options: any = o or {}
	local part = hidden(fx)
	local points: { Attachment } = {}
	local places: { Vector3 } = {}
	for i = 1, 12 do
		local t = i / 12 * TAU
		places[i] = Vector3.new(
			math.sin(t) + 2 * math.sin(2 * t),
			math.cos(t) - 2 * math.cos(2 * t),
			-0.5 * math.sin(3 * t)
		) * size / 5.4
		points[i] = Instance.new("Attachment")
		points[i].Parent = part
	end
	local beams: { Beam } = {}
	local pulls: { number } = {}
	for i = 1, 12 do
		local t = i / 12 * TAU
		local tangent =
			Vector3.new(math.cos(t) + 4 * math.cos(2 * t), -math.sin(t) + 4 * math.sin(2 * t), -1.5 * math.cos(3 * t))
		points[i].Axis = tangent.Unit
		pulls[i] = tangent.Magnitude * TAU / 36 * size / 5.4
		beams[i] = plain(part, points[i], points[i % 12 + 1], options.color or GOLD, options.width or size * 0.085, 5)
	end
	local lasts = options.time == nil and fx.lasting
	local time = options.time or if fx.lasting then math.huge else math.max(fx.time, 0.5)
	local offset: Vector3 = options.offset or Vector3.zero
	fx:each(time, function(_, _, age): boolean?
		local at = Paint.where(on)
		if not at or (lasts and not fx.alive) then
			return true
		end
		local camera = workspace.CurrentCamera
		local turn: CFrame = options.cf or if camera then camera.CFrame.Rotation else CFrame.new()
		part.CFrame = CFrame.new(at + offset) * turn.Rotation
		-- It starts wide and loose and is pulled tight.
		local k = math.min(1, age / 0.18)
		if k < 1 or beams[1].CurveSize0 == 0 or age < 0.4 then
			local wide = 1 + 0.9 * (1 - k) ^ 2
			for i, beam in beams do
				points[i].Position = places[i] * wide
				beam.CurveSize0, beam.CurveSize1 = pulls[i] * wide, pulls[i % 12 + 1] * wide
			end
		end
		local fade = NumberSequence.new(1 - math.min(k, math.clamp((time - age) / 0.15, 0, 1)))
		for _, beam in beams do
			beam.Transparency = fade
		end
		return nil
	end, function()
		part:Destroy()
	end)
end

-- A thin line drawn along a path. path(age) -> place; stands still when the look has ended.
local function track(fx: Fx, path: (age: number) -> Vector3, life: number, o: { [string]: any }?)
	local born, last = os.clock(), path(0)
	local options: any = o or {}
	options.time = options.time or if fx.time > 0 then math.min(fx.time, 20) else 12
	options.width, options.life = options.width or THIN, life
	options.strip = options.strip or "thread"
	fx:ribbon(function()
		if fx.alive or not fx.lasting then
			last = path(os.clock() - born)
		end
		return last
	end, options)
end

-- A part moved by hand; it goes with the look.
local function joint(fx: Fx, move: (age: number) -> CFrame): BasePart
	local part = hidden(fx)
	part.CFrame = move(0)
	fx:each(if fx.lasting then nil else fx.time + 0.6, function(_, _, age): boolean?
		part.CFrame = move(age)
		return nil
	end)
	return part
end

local function frameOf(body: Model): CFrame
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then root.CFrame else body:GetPivot()
end

-- Two short lines crossed: one stitch.
local function stitch(fx: Fx, at: Vector3, size: number, time: number?)
	local camera = workspace.CurrentCamera
	local cf = if camera then camera.CFrame.Rotation else CFrame.new()
	for i = -1, 1, 2 do
		local arm = cf:VectorToWorldSpace(Vector3.new(i, 1, 0).Unit) * size
		line(
			fx,
			at - arm,
			at + arm,
			{ time = time or 0.22, width = 0.55, grow = 0.05, color = if i > 0 then nil else GOLD }
		)
	end
end

-- A cut line: both ends curl back to where they were tied.
local function curl(fx: Fx, from: Vector3, to: Vector3)
	local move = from - to
	if move.Magnitude < 0.5 then
		return
	end
	local side = move:Cross(UP)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	fx:ribbon(function(k)
		local r = 1.3 * (1 - k)
		local a = k * 15
		return from:Lerp(to, k) + side * math.sin(a) * r + UP * (math.cos(a) * r - r)
	end, { time = 0.32, width = 0.22, life = 0.25, strip = "thread", core = false, ease = true })
end

-- A thread wound round a body, tightening.
local function wind(fx: Fx, body: any, turns: number, time: number, o: { [string]: any }?)
	local options: any = o or {}
	fx:spiral({
		on = body,
		at = Paint.where(body),
		from = options.from or 3,
		to = options.to or 1.25,
		up = options.up or 3.2,
		phase = options.phase or 0,
		turns = turns,
		time = time,
		width = 0.7,
		life = options.life or 0.4,
		strip = "thread",
		color = options.color,
	})
end

-- What every Threads ability can show -----------------------------------------------------------------------

local shared: { [string]: Look } = {
	-- A length of thread pulled tight between the hands.
	cast = function(fx)
		line(fx, function()
			return fx:hand(1)
		end, function()
			return fx:hand(-1)
		end, { time = 0.24, grow = 0.08 })
		fx:puff("star", { at = fx:hand(), amount = 2, scale = 0.45, color = GOLD })
		fx:voice("cast")
	end,

	thread = function(fx)
		local a, b = fx.data.a :: Way, fx.data.b :: Way
		local born = os.clock()
		-- It quivers when it snaps tight, then stands still.
		local function tip(way: Way, share: number): Way
			return function()
				local at = way()
				local age = os.clock() - born
				return if at then at + UP * share * 0.5 * math.exp(-age * 7) * math.sin(age * 60) else nil
			end
		end
		line(fx, tip(a, 1), tip(b, -1))
		local at = a()
		local to = b()
		if at and to then
			fx:puff("star", { at = to, amount = 3, scale = 0.5, color = GOLD })
		end
		local last, far = at or fx.at, to or fx.at
		fx:each(nil, function(): boolean?
			last, far = a() or last, b() or far
			return nil
		end)
		fx:sound("snap", { volume = 0.35, pitch = 1.3 })
		fx:onEnd(function(how)
			local middle = (last + far) / 2
			if how == "break" then
				curl(fx, middle, last)
				curl(fx, middle, far)
				fx:puff("star", { at = middle, amount = 5, scale = 0.6, color = GOLD })
				fx:sound("snap", { at = middle })
			end
		end)
	end,

	-- The golden bead: small, round, always turning, a knot of thread through it. This is what to strike.
	bead = function(fx)
		fx:solid({ on = fx.part, round = true, size = Vector3.one * 0.62, color = GOLD, material = M.SmoothPlastic })
		fx:flat("glow", { on = fx.part, face = true, size = 1.7, color = GOLD, glow = 1.4, alpha = 0.55 })
		fx:flat("ringThin", { on = fx.part, face = true, size = 1.5, color = GOLD, glow = 2, spin = 120 })
	end,

	loose = function(fx)
		local at = fx:hand()
		fx:ribbon(function(k)
			return at + fx.dir * 2.5 * k - UP * 2.6 * k * k + UP * math.sin(k * 9) * 0.3
		end, { time = 0.4, width = 0.2, life = 0.3, strip = "thread" })
		fx:sound("denied", { volume = 0.6, at = at })
	end,

	hit = function(fx)
		fx:puff("glow", { amount = 1, scale = 0.9, color = SILK })
		fx:puff("streak", { amount = 5, scale = 0.6, dir = fx.dir, color = GOLD })
		stitch(fx, fx.at, 1.5)
		fx:voice("hit", { volume = 0.6 })
	end,

	heal = function(fx)
		wind(fx, fx.target, 1.2, 0.45, { from = 1.8, to = 1.3, color = PINK })
		fx:sound("heal", { volume = 0.6 })
	end,
}

-- 1 Stitching Needle ----------------------------------------------------------------------------------------

Threads["Stitching Needle"] = {
	needle = function(fx)
		local part = fx.part
		local function along(gap: number): Way
			return function()
				return part.Position + fx.dir * gap
			end
		end
		fx:beam(along(-1.6), along(2.4), { width = 0.55, color = GOLD, grow = 0.01 })
		-- The eye of the needle, and the thread it carries from your hand.
		fx:flat(
			"ringThin",
			{ on = part, dir = fx.dir:Cross(UP), size = 1, glow = 2.4, color = GOLD, double = true, from = 1 }
		)
		local start = fx:hand()
		line(fx, start, along(-1.6), { grow = 0.01 })
		track(fx, function(age)
			return part.Position - fx.dir * 1.5 + UP * math.sin(age * 34) * 0.7
		end, 0.4)
		fx:voice("cast", { pitch = 1.15 })
	end,
	needleEnd = function(fx)
		fx:puff("star", { amount = 4, scale = 0.6, color = GOLD })
	end,
	tug = function(fx)
		local at = fx.data.at
		for i = 1, 5 do
			local a = i / 5 * TAU
			line(fx, at + Vector3.new(math.cos(a) * 6, 1, math.sin(a) * 6), at, { time = 0.22 })
		end
		fx:after(0.2, function()
			stitch(fx, at, 2.6, 0.3)
			fx:puff("glow", { at = at, amount = 1, scale = 1.8, color = SILK })
			fx:sound("snap", { at = at })
		end)
	end,
}

-- 2 Wall Line -----------------------------------------------------------------------------------------------

Threads["Wall Line"] = {
	swing = function(fx)
		fx:rush({ time = fx.time, color = PINK, ghosts = 3, width = 1.4 })
		-- The line it swings on, tied high ahead.
		local peg = fx.at + fx.dir * 14 + UP * 16
		line(fx, function()
			return fx:hand()
		end, peg, { time = math.max(fx.time, 0.3), width = 0.5, sag = 0.6 })
		knotAt(fx, peg, 2.6, { time = 0.5 })
		fx:sound("leap")
	end,
	kick = function(fx)
		fx:rush({ time = fx.time, color = fx.c.main, ghosts = 3, width = 1.1 })
		local side = fx.dir:Cross(UP)
		for i = -1, 1 do
			fx:ribbon(function()
				local at = Paint.where(fx.caster) or fx.at
				return at - UP * 1.6 + side * i * 0.6
			end, {
				time = math.max(fx.time, 0.2),
				width = 0.9,
				life = 0.45,
				strip = "thread",
				color = if i == 0 then GOLD else nil,
			})
		end
		fx:lines(0.2)
		fx:sound("dash")
	end,
	hit = function(fx)
		fx:strike({ size = 2, dir = fx.dir, puff = "star" })
		stitch(fx, fx.at, 5, 0.34)
		knotAt(fx, fx.at, 4, { time = 0.4 })
		fx:freeze(0.05)
	end,
}

-- 3 Hanging Load --------------------------------------------------------------------------------------------

-- A bale of stone tied up with thread.
local function bale(fx: Fx, on: BasePart, time: number?)
	fx:solid({
		on = on,
		size = Vector3.new(3.4, 3, 3.2),
		color = Color3.fromHex("8d8292"),
		material = M.Slate,
		time = time,
		rise = 0.25,
	})
	fx:solid({
		on = on,
		cf = CFrame.Angles(0.5, 0.4, 0.6),
		size = Vector3.new(3, 3, 2.8),
		color = Color3.fromHex("776c7e"),
		material = M.Slate,
		time = time,
		rise = 0.25,
	})
	for i = 0, 1 do
		fx:solid({
			on = on,
			cf = CFrame.Angles(0, i * math.pi / 2, 0),
			size = Vector3.new(3.75, 3.5, 0.22),
			color = fx.c.main,
			material = M.Fabric,
			time = time,
			rise = 0.3,
		})
	end
	fx:solid({
		on = on,
		cf = CFrame.new(0, 1.9, 0),
		round = true,
		size = Vector3.one * 0.8,
		color = GOLD,
		material = M.SmoothPlastic,
		time = time,
	})
end

Threads["Hanging Load"] = {
	load = function(fx)
		local floor = Paint.ground(fx.at)
		fx:gather({ at = floor + UP * 15, radius = 5, time = 0.35 })
		fx:flat("ringThin", { at = floor + UP * 0.2, size = 11, from = 1.4, time = 0.5 })
	end,
	hang = function(fx)
		local a, b = fx.data.a :: Way, fx.data.b :: Way
		local top, low = a() or fx.at + UP * 6, b() or fx.at
		-- It sways a little; the shadow on the ground gives it away.
		local function sway(age: number): Vector3
			return low + Vector3.new(math.sin(age * 1.7) * 1.1, 0, math.cos(age * 1.3) * 0.6)
		end
		local load = joint(fx, function(age)
			return CFrame.new(sway(age))
				* CFrame.Angles(math.cos(age * 1.3) * 0.06, age * 0.3, math.sin(age * 1.7) * 0.08)
		end)
		bale(fx, load)
		line(fx, top, function()
			return load.Position + UP * 2
		end, { width = 0.34 })
		local shade = joint(fx, function(age)
			local at = sway(age)
			return CFrame.new(Paint.ground(Vector3.new(at.X, low.Y - 4, at.Z)) + UP * 0.12)
		end)
		fx:flat("markShadow", { on = shade, size = 7.5, color = DARK, glow = 0.5, alpha = 0.35 })
		fx:sound("trap_set")
	end,
	swing = function(fx)
		-- From behind, down through the spot, and up again.
		local floor, dir = Paint.ground(fx.at), fx.dir * FLAT
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
		local pin = floor + UP * 27
		local function place(age: number): Vector3
			local a = math.rad(-62 + 124 * math.min(1, age / 0.76) ^ 1.25)
			return pin + dir * math.sin(a) * 23.5 - UP * math.cos(a) * 23.5
		end
		local load = joint(fx, function(age)
			local at = place(age)
			return CFrame.lookAlong(at, (pin - at).Unit, dir) * CFrame.Angles(-math.pi / 2, 0, 0)
		end)
		bale(fx, load, 0.9)
		line(fx, pin, load, { time = 0.9, width = 0.34 })
		for i = -1, 1, 2 do
			track(fx, function(age)
				return place(age) + dir:Cross(UP) * i * 1.5
			end, 0.3, { time = 0.9, width = 1.2, strip = "wind", color = PINK })
		end
		fx:flat("ringSoft", { at = floor + UP * 0.2, size = 12, from = 1.6, time = 0.4 })
		fx:sound("wing", { volume = 0.8, pitch = 0.7 })
	end,
	drop = function(fx)
		local floor = Paint.ground(fx.at)
		local load = joint(fx, function(age)
			local k = math.min(1, age / 0.3)
			return CFrame.new(floor + UP * (1.6 + 13.4 * (1 - k * k))) * CFrame.Angles(0, 0.4, k * 0.3)
		end)
		bale(fx, load, 1.3)
	end,
	crash = function(fx)
		fx:puff("glow", { amount = 1, scale = 2.6, color = SILK })
		fx:crater({ at = Paint.ground(fx.at), radius = 3.6, amount = 7, time = 1.2 })
		fx:puff(
			"smoke",
			{ at = Paint.ground(fx.at) + UP, amount = 9, area = 3, scale = 1.4, color = PINK:Lerp(SILK, 0.5) }
		)
		fx:puff("streak", { amount = 14, scale = 1.1, color = GOLD })
		stitch(fx, fx.at, 4.5, 0.3)
		fx:shake(0.5, fx.at)
		fx:sound("stomp")
		fx:voice("big", { volume = 0.8 })
	end,
}

-- 4 Spinning Weight -----------------------------------------------------------------------------------------

Threads["Spinning Weight"] = {
	round = function(fx)
		local r, n = fx.data.radius or 8, fx.data.amount or 1
		local start = math.atan2(-fx.dir.X, -fx.dir.Z)
		local function place(age: number): Vector3
			local k = math.min(1, age / 0.4)
			local a = start - k * TAU * 1.02
			local at = Paint.where(fx.caster) or fx.at
			return at + Vector3.new(math.sin(a) * r, 0.2 + n * 0.3, math.cos(a) * r)
		end
		local weight = joint(fx, function(age)
			local at = place(age)
			return CFrame.lookAt(at, Paint.where(fx.caster) or fx.at)
		end)
		fx:solid({
			on = weight,
			column = true,
			size = Vector3.new(1.3, 1.5, 1.3),
			color = GOLD,
			material = M.SmoothPlastic,
			time = 0.44,
			rise = 0.02,
		})
		fx:solid({
			on = weight,
			round = true,
			cf = CFrame.new(0, 0, -0.9),
			size = Vector3.one * 0.7,
			color = fx.c.main,
			material = M.Fabric,
			time = 0.44,
			rise = 0.02,
		})
		line(fx, function()
			return fx:hand()
		end, weight, { time = 0.42, grow = 0.01 })
		track(fx, place, 0.26, { time = 0.4, width = 0.9 + n * 0.3, flat = UP, strip = "wind" })
		track(fx, function(age)
			return place(age) + UP * 0.3
		end, 0.34, { time = 0.4, color = GOLD })
		-- The quiet middle, where nothing hits.
		if n == 1 then
			fx:flat("ringBroken", { at = Paint.ground(fx.at) + UP * 0.2, size = 8, time = 1.3, alpha = 0.6, spin = 60 })
		end
		fx:sound("wing", { volume = 0.5 + n * 0.1, pitch = 1.1 - n * 0.12 })
	end,
	wrap = function(fx)
		wind(fx, fx.target, 3, 0.3)
		wind(fx, fx.target, 3, 0.3, { phase = 0.5, color = GOLD })
		knotAt(fx, fx.target :: any, 1.7, { offset = UP * 3.6, time = fx.time })
		fx:sound("snap")
	end,
}

-- 5 Fisher's Cast -------------------------------------------------------------------------------------------

Threads["Fisher's Cast"] = {
	net = function(fx)
		local from, to, r = Paint.where(fx.data.from) or fx.at, fx.data.at, fx.radius
		-- Thrown as a bundle, it opens high up and sinks as a wide dome.
		local function hub(age: number): Vector3
			local k = math.min(1, age / fx.time)
			return from:Lerp(to, 1 - (1 - k) ^ 2) + UP * (math.sin(k * math.pi) * 9 + 3 * (1 - k) + 0.6)
		end
		local function open(age: number): number
			return r * math.clamp((age / fx.time - 0.2) / 0.55, 0.08, 1)
		end
		local born = os.clock()
		local middle = joint(fx, function(age)
			return CFrame.new(hub(age))
		end)
		local function rim(i: number): Way
			return function()
				local age = os.clock() - born
				local a = i / 6 * TAU + age * 0.8
				local w = open(age)
				local at = hub(age) + Vector3.new(math.cos(a) * w, -math.min(2.4, w * 0.4), math.sin(a) * w)
				return Vector3.new(at.X, math.max(at.Y, to.Y + 0.3), at.Z)
			end
		end
		for i = 1, 6 do
			line(fx, middle, rim(i), { time = fx.time + 0.3, grow = 0.01 })
			line(fx, rim(i), rim(i + 1), { time = fx.time + 0.3, grow = 0.01, color = GOLD, width = 0.32 })
		end
		fx:after(fx.time * 0.45, function()
			fx:flat(
				"figureWeb",
				{ on = middle, size = r * 1.9, from = 0.5, time = fx.time * 0.55 + 0.5, alpha = 0.3, glow = 1.7 }
			)
		end)
		fx:flat(
			"ringThin",
			{ at = Paint.ground(to) + UP * 0.2, size = r * 2, from = 1, time = fx.time, alpha = 0.5, glow = 1.4 }
		)
		fx:sound("wing", { volume = 0.6 })
		fx:after(fx.time, function()
			fx:puff("mist", { at = to, amount = 8, area = r * 0.7, scale = 1, color = PINK })
			fx:sound("paper", { at = to })
		end)
	end,
	netted = function(fx)
		-- The mesh hangs over the body and gives with every step.
		for i = 0, 2 do
			local a = i / 3 * math.pi
			local arm = Vector3.new(math.cos(a), 0, math.sin(a)) * 1.9
			line(fx, function()
				local at = Paint.where(fx.target)
				return if at then at + arm - UP * 1.6 else nil
			end, function()
				local at = Paint.where(fx.target)
				return if at then at - arm - UP * 1.6 else nil
			end, { time = fx.time, sag = -4.6 })
		end
		wind(fx, fx.target, 1, 0.3, { up = 0, to = 1.9, color = GOLD })
	end,
}

-- 6 Bowstring Leap ------------------------------------------------------------------------------------------

local bows: { [Model]: { from: number, loosed: number?, dir: Vector3 } } = {}

Threads["Bowstring Leap"] = {
	bow = function(fx)
		local a, b = fx.data.a :: Way, fx.data.b :: Way
		local p, q = a() or fx.at, b() or fx.at
		local middle = (p + q) / 2
		-- The deep V: drawn back while somebody leans in, then it whips through and trembles out.
		local function bend(): Vector3
			local bow = bows[fx.caster]
			if not bow then
				return middle
			end
			local pull
			if bow.loosed then
				local age = os.clock() - bow.loosed
				pull = -3.6 * math.exp(-age * 4) * math.cos(age * 34)
			else
				pull = -3.6 * math.min(1, (os.clock() - bow.from) / 0.3) ^ 0.6
			end
			return middle + bow.dir * pull
		end
		line(fx, p, bend, { width = 0.36 })
		line(fx, bend, q, { width = 0.36 })
		for _, tip in { p, q } do
			fx:solid({
				at = Paint.ground(tip),
				column = true,
				size = Vector3.new(0.5, 3.4, 0.5),
				color = WOOD,
				material = M.Wood,
			})
			fx:solid({
				cf = CFrame.new(Paint.ground(tip) + UP * 3.4),
				round = true,
				size = Vector3.one * 0.8,
				color = GOLD,
				material = M.SmoothPlastic,
			})
		end
		fx:onEnd(function(how)
			bows[fx.caster] = nil
			if how == "break" then
				curl(fx, middle, p)
				curl(fx, middle, q)
				fx:sound("snap", { at = middle })
			end
		end)
	end,
	draw = function(fx)
		bows[fx.caster] = { from = os.clock(), dir = fx.dir }
		fx:sound("tick", { volume = 0.6, pitch = 0.7 })
		fx:after(0.15, function()
			fx:sound("tick", { volume = 0.7, pitch = 0.9 })
		end)
	end,
	loosed = function(fx)
		bows[fx.caster] = { from = 0, loosed = os.clock(), dir = fx.dir }
		-- An arrowhead of lines runs ahead of the one who is thrown.
		local side = fx.dir:Cross(UP)
		for i = -1, 1 do
			fx:ribbon(function(k)
				return fx.at + fx.dir * (14 - math.abs(i) * 3) * k + side * i * (4.5 * (1 - k) + 0.6)
			end, { time = 0.2, width = 0.5, life = 0.25, color = if i == 0 then GOLD else nil })
		end
		fx:ring({ dir = fx.dir, from = 1, to = 5, time = 0.3, thick = 0.15 })
		fx:sound("breath", { volume = 0.5 })
		fx:sound("snap", { pitch = 0.7 })
	end,
	leap = function(fx)
		fx:rush({ time = fx.time, color = PINK, ghosts = 3, width = 1 })
		fx:lines(0.25)
		fx:sound("leap")
	end,
}

-- 7 Cat's Cradle --------------------------------------------------------------------------------------------

Threads["Cat's Cradle"] = {
	cradle = function(fx)
		-- The string figure stands open in front of the hands: two squares, one turned in the other.
		local function corner(i: number, size: number, turn: number): Way
			return function()
				local cf = frameOf(fx.caster)
				local a = turn + i / 4 * TAU
				return (cf * CFrame.new(math.cos(a) * size, 0.7 + math.sin(a) * size, -2.6)).Position
			end
		end
		for i = 1, 4 do
			line(fx, corner(i, 2.7, math.pi / 4), corner(i + 1, 2.7, math.pi / 4), { grow = 0.1 })
			line(fx, corner(i, 1.9, 0), corner(i + 1, 1.9, 0), { color = GOLD, grow = 0.14 })
		end
		for i = 1, 2 do
			line(fx, corner(i, 2.7, math.pi / 4), corner(i + 2, 2.7, math.pi / 4), { grow = 0.18, color = SILK })
		end
		fx:sound("guard_up")
	end,
	caught = function(fx)
		-- It closes on the arm that struck: lines from every side, pulled to one knot.
		local at = fx.at
		for i = 1, 6 do
			local a = i / 6 * TAU
			line(fx, at + Vector3.new(math.cos(a) * 5, math.sin(a * 2) * 2.5, math.sin(a) * 5), fx.target :: any, {
				time = 0.75,
				grow = 0.12,
				color = if i % 2 == 0 then GOLD else nil,
			})
		end
		knotAt(fx, fx.target :: any, 2.2, { offset = UP * 3.8, time = fx.time })
		wind(fx, fx.target, 3, 0.3)
		fx:shake(0.25, at)
		fx:sound("counter")
		fx:voice("hit")
	end,
}

-- 8 Silk Cocoon ---------------------------------------------------------------------------------------------

Threads["Silk Cocoon"] = {
	cocoon = function(fx)
		-- Thread runs round and round in an egg that is narrow at both ends; the body stays visible inside.
		for i = 0, 4 do
			track(fx, function(age)
				local a = age * 15 + i / 5 * TAU
				local y = math.sin(age * 2.1 + i * 1.3)
				local r = 2.35 * math.sqrt(math.max(0.08, 1 - y * y * 0.9))
				return fx.part.Position + Vector3.new(math.cos(a) * r, y * 3.3 + 0.2, math.sin(a) * r)
			end, 0.55, { color = if i == 0 then GOLD elseif i % 2 == 0 then SILK else nil, width = 0.3 })
		end
		fx:sound("guard_up")
		fx:sound("paper", { volume = 0.5 })
		fx:hum(nil, 0.4)
		fx:onEnd(function()
			fx:flutter("feather", { at = fx.at, amount = 8, color = SILK, size = 0.7, speed = 8 })
			fx:sound("paper", { at = fx.at })
		end)
	end,
	wrapping = function(fx)
		for i = 0, 2 do
			fx:after(i * 0.07, function()
				local from, side = Paint.where(fx.data.from) or fx.at, fx.dir:Cross(UP)
				fx:ribbon(function(k)
					local to = Paint.where(fx.target) or fx.at
					return from:Lerp(to, k) + side * math.sin(k * math.pi) * (i - 1) * 4
				end, { time = 0.2, width = 0.4, life = 0.35, strip = "thread" })
			end)
			fx:after(0.2, function()
				wind(
					fx,
					fx.target,
					4,
					0.5,
					{ phase = i / 3, up = 4.4, life = 0.7, color = if i == 0 then GOLD else SILK, to = 1.5 }
				)
			end)
		end
		fx:after(0.25, function()
			fx:aura({ target = fx.target, time = 1, color = SILK, fill = 0.55 })
			fx:sound("snap", { at = fx.at })
		end)
	end,
}

-- 9 Healing Stitch ------------------------------------------------------------------------------------------

Threads["Healing Stitch"] = {
	stitch = function(fx)
		-- A golden needle sews one more seam up the body, over and under.
		local body, n = fx.target or fx.caster, fx.data.amount or 1
		local cf = frameOf(body)
		local a = (n - 2) * 0.75
		local function seam(k: number): Vector3
			local at = Paint.where(body) or fx.at
			local turned = cf.Rotation * CFrame.Angles(0, a, 0)
			return at
				+ turned:VectorToWorldSpace(
					Vector3.new(math.sin(k * TAU * 3) * 0.75, -2 + 4.6 * k, 1.35 + 0.3 * math.cos(k * TAU * 3))
				)
		end
		fx:ribbon(seam, { time = 0.55, width = 0.34, life = 0.7, strip = "thread", puff = "star", rate = 12 })
		fx:ribbon(function(k)
			return seam(math.min(1, k + 0.02))
		end, { time = 0.55, width = 0.5, life = 0.09, color = GOLD, core = false })
		for i = 1, 3 do
			fx:after(i * 0.16, function()
				fx:sound("tick", { volume = 0.4, pitch = 0.9 + n * 0.12 })
			end)
		end
		fx:after(0.55, function()
			knotAt(fx, seam(1), 1.4, { time = 0.6 })
			fx:sound("chime_soft", { volume = 0.5, pitch = 0.9 + n * 0.12 })
		end)
	end,
}

-- 10 Fighting Kite ------------------------------------------------------------------------------------------

Threads["Fighting Kite"] = {
	kite = function(fx)
		fx:figure("kite", { on = fx.part, size = 5, glow = 1.6, bob = 0.3, alpha = 0 })
		for i = -1, 1, 2 do
			track(fx, function(age)
				return fx.part.Position
					- UP * 2
					+ Vector3.new(math.sin(age * 5 + i) * 0.5 + i * 0.3, 0, math.cos(age * 4 + i) * 0.5)
			end, 0.8, { width = 0.5, strip = "ribbon", color = if i > 0 then GOLD else nil })
		end
		fx:sound("summon", { volume = 0.6 })
		fx:sound("wing", { volume = 0.5 })
		fx:onEnd(function()
			fx:flutter("page", { at = fx.at, amount = 7, size = 0.9, speed = 7, color = PINK })
			fx:sound("paper", { at = fx.at })
		end)
	end,
	dive = function(fx)
		local from, to = Paint.where(fx.data.from) or fx.at, fx.data.at
		local floor = Paint.ground(to) + UP * 0.2
		fx:flat("ringThin", { at = floor, size = fx.radius * 2, from = 1.5, time = fx.time, glow = 2 })
		-- The string it drags burns cold: pale outside, white in the middle.
		fx:ribbon(function(k)
			return from:Lerp(to, k * k)
		end, { time = fx.time, width = 0.9, life = 0.5, color = Color3.fromHex("d8c6ff"), tail = fx.c.main })
		fx:sound("wing", { pitch = 1.3 })
	end,
	peck = function(fx)
		fx:puff("glow", { amount = 1, scale = 2.2, color = SILK })
		fx:puff("streak", { amount = 14, scale = 1, dir = UP, spread = 75, color = GOLD })
		fx:flat(
			"ringSoft",
			{ at = Paint.ground(fx.at) + UP * 0.2, size = fx.radius * 2.4, from = 0.1, time = 0.35, glow = 2 }
		)
		stitch(fx, fx.at + UP, 3.4, 0.3)
		fx:shake(0.2, fx.at)
		fx:voice("hit")
	end,
	scar = function(fx)
		local to = fx.data.to or fx.at
		local a, b = Paint.ground(fx.at) + UP * 0.35, Paint.ground(to) + UP * 0.35
		fx:beam(a, b, { width = 0.8, strip = "energy", color = Color3.fromHex("d8c6ff"), flow = 2 })
		line(fx, a, b, { width = 0.3, wave = 0.15 })
	end,
}

-- 11 Eight Loom Arms ----------------------------------------------------------------------------------------

local limbs: { [Model]: { left: number, struck: { [number]: { to: any, at: number } } } } = {}

Threads["Eight Loom Arms"] = {
	limbs = function(fx)
		local state = { left = 8, struck = {} :: { [number]: { to: any, at: number } } }
		limbs[fx.caster] = state
		local born = os.clock()
		local tips: { () -> Vector3? } = {}
		for i = 1, 8 do
			local side = if i % 2 == 0 then 1 else -1
			local row = math.floor((i - 1) / 2) -- 0 lowest .. 3 highest
			local function tip(): Vector3?
				if i > state.left or not fx.alive then
					return nil
				end
				local cf = frameOf(fx.caster)
				local age = os.clock() - born
				local sway = math.sin(age * 3 + i * 1.7)
				local rest = (cf * CFrame.new(
					side * (4.6 - math.abs(row - 1.2) * 0.8),
					-1.4 + row * 2 + sway * 0.35,
					1.2 - sway * 0.5
				)).Position
				local blow = state.struck[i]
				local to = if blow then Paint.where(blow.to) else nil
				if blow and to then
					local k = (os.clock() - blow.at) / 0.34
					if k < 1 then
						return rest:Lerp(to, math.sin(k * math.pi) ^ 0.6)
					end
				end
				return rest
			end
			tips[i] = tip
			line(
				fx,
				function()
					return (frameOf(fx.caster) * CFrame.new(side * 0.35, 0.2 + row * 0.35, 0.7)).Position
				end,
				tip,
				{
					width = 0.22,
					sag = -(1.3 + row * 0.25),
					grow = 0.25 + row * 0.08,
					color = if row == 3 then GOLD else nil,
				}
			)
		end
		-- A bead at the end of every limb.
		for i, tip in tips do
			local bead = joint(fx, function()
				return CFrame.new(tip() or Vector3.new(0, -900, 0))
			end)
			fx:solid({
				on = bead,
				round = true,
				size = Vector3.one * (if i > 6 then 0.5 else 0.42),
				color = GOLD,
				material = M.SmoothPlastic,
			})
		end
		fx:sound("buff")
		fx:hum(nil, 0.3)
		fx:onEnd(function()
			limbs[fx.caster] = nil
		end)
	end,
	limb = function(fx)
		local state, n = limbs[fx.caster], fx.data.amount or 1
		if state then
			local i = (math.floor(os.clock() * 5) * 3 + n * 3) % math.max(1, state.left) + 1
			state.struck[i] = { to = fx.data.to, at = os.clock() }
		end
		fx:sound("snap", { volume = 0.4, pitch = 1.1 + n * 0.1 })
	end,
	lost = function(fx)
		local state = limbs[fx.caster]
		if state then
			state.left = fx.data.amount or 0
		end
		local at = Paint.where(fx.caster) or fx.at
		curl(fx, at + Vector3.new(4, 2, 0), at)
		fx:sound("snap")
	end,
}

-- 12 Grandmother's Weave ------------------------------------------------------------------------------------

Threads["Grandmother's Weave"] = {
	weave = function(fx)
		local size = (fx.data.size or Vector3.new(15, 9, 1.2)) :: Vector3
		local floor = Paint.ground(fx.at)
		local cf = CFrame.lookAlong(floor, fx.dir * FLAT)
		-- Warp first, then the cloth grows row by row; the shuttle runs from side to side.
		for i = -2, 2 do
			local x = i * size.X * 0.235
			line(
				fx,
				(cf * CFrame.new(x, 0, -0.36)).Position,
				(cf * CFrame.new(x, size.Y + 1, -0.36)).Position,
				{ grow = 0.18, color = GOLD, width = 0.22 }
			)
		end
		local rows = 9
		local high = size.Y / rows
		for i = 1, rows do
			fx:after(0.1 + i * 0.055, function()
				local even = i % 2 == 0
				fx:solid({
					cf = cf * CFrame.new(0, (i - 0.5) * high, if even then 0.12 else -0.12),
					size = Vector3.new(size.X, high * 0.94, 0.28),
					color = if i % 3 == 0 then GOLD elseif even then PINK else fx.c.main,
					material = M.Fabric,
					alpha = 0.12,
					rise = 0.12,
					sink = 0.25,
				})
				fx:sound("tick", { volume = 0.3, pitch = 0.8 + i * 0.06 })
			end)
		end
		fx:ribbon(function(k)
			return (cf * CFrame.new(math.sin(k * math.pi * 9) * size.X / 2, k * size.Y, -0.5)).Position
		end, { time = 0.6, width = 0.6, life = 0.12, color = SILK })
		for i = -1, 1 do
			fx:after(0.6, function()
				knotAt(
					fx,
					(cf * CFrame.new(i * size.X * 0.3, size.Y * 0.5, -0.5)).Position,
					2.8,
					{ cf = cf, color = SILK, width = 0.22 }
				)
			end)
		end
		fx:onEnd(function()
			for i = -1, 1 do
				curl(fx, (cf * CFrame.new(i * 5, size.Y, 0)).Position, (cf * CFrame.new(i * 5, 0.5, 0)).Position)
			end
			fx:sound("paper", { at = floor })
		end)
	end,
	soft = function(fx)
		-- The cloth gives like a held breath, then springs back.
		fx:flat("ringDouble", { dir = -fx.dir, double = true, size = 6, from = 0.1, time = 0.45, glow = 2 })
		fx:puff("star", { amount = 5, scale = 0.6, color = GOLD, dir = fx.dir })
		fx:sound("breath", { volume = 0.7 })
	end,
}

-- 13 Knot Record --------------------------------------------------------------------------------------------

local cords: { [Model]: number } = {}

Threads["Knot Record"] = {
	cord = function(fx)
		cords[fx.caster] = 0
		-- A cord hangs beside you in the air; knots appear on it one below the other.
		local function place(k: number): Vector3
			local cf = frameOf(fx.caster)
			return (cf * CFrame.new(2.7, 2.6 - k * 4, 0.4)).Position
				+ Vector3.new(math.sin(os.clock() * 2 + k * 2) * 0.2 * k, 0, 0)
		end
		line(fx, function()
			return place(0)
		end, function()
			return place(1)
		end, { width = 0.5 })
		for i = 1, 6 do
			local knot = joint(fx, function()
				local shown = (cords[fx.caster] or 0) >= i
				return CFrame.new(if shown then place((i - 0.3) / 6) else Vector3.new(0, -900, 0))
			end)
			fx:solid({ on = knot, round = true, size = Vector3.one * 0.85, color = GOLD, material = M.SmoothPlastic })
			fx:flat("glow", { on = knot, face = true, size = 2.4, color = GOLD, alpha = 0.35 })
		end
		-- The first tying: one great knot over the head, drawn tight.
		knotAt(fx, function()
			return frameOf(fx.caster).Position + UP * 6
		end, 4, { time = 0.9, width = 0.42, color = Color3.fromHex("ff6f91") })
		wind(fx, fx.caster, 2, 0.6, { from = 4, up = 5 })
		fx:sound("buff", { volume = 0.7 })
		fx:onEnd(function()
			cords[fx.caster] = nil
		end)
	end,
	knot = function(fx)
		local n = fx.data.amount or 1
		cords[fx.caster] = n
		fx:puff("star", {
			at = (frameOf(fx.caster) * CFrame.new(2.7, 2.6 - n * 0.62, 0.4)).Position,
			amount = 6,
			scale = 0.9,
			color = GOLD,
		})
		fx:sound("tick", { volume = 0.6, pitch = 0.8 + n * 0.08 })
	end,
	untie = function(fx)
		-- All knots come out in one pull and run up the arm.
		local n = fx.data.amount or 1
		for i = 1, n do
			fx:after(i * 0.05, function()
				local from = (frameOf(fx.caster) * CFrame.new(2.7, 2.6 - i * 0.62, 0.4)).Position
				fx:ribbon(function(k)
					return from:Lerp(fx:hand(), k) + UP * math.sin(k * math.pi) * 1.4
				end, { time = 0.25, width = 1, life = 0.3, color = GOLD })
				fx:sound("chime_soft", { volume = 0.35, pitch = 0.8 + i * 0.1 })
			end)
		end
	end,
	ready = function(fx)
		track(fx, function(age)
			local a = age * 11
			return fx:hand() + Vector3.new(math.cos(a), math.sin(a * 0.6), math.sin(a)) * 0.9
		end, 0.45, { color = GOLD, width = 0.8 })
		fx:sound("ready", { volume = 0.7 })
	end,
}

-- 14 Sacred Rope --------------------------------------------------------------------------------------------

Threads["Sacred Rope"] = {
	rope = function(fx)
		local floor, r = Paint.ground(fx.at), 11
		local function post(i: number): Vector3
			local a = i / 10 * TAU
			return floor + Vector3.new(math.cos(a) * r, 2.5, math.sin(a) * r)
		end
		for i = 1, 10 do
			local a, b = post(i), post(i + 1)
			local middle = (a + b) / 2
			fx:after(i * 0.03, function()
				line(fx, a, b, { width = 0.45, core = false, color = STRAW, sag = 0.35, grow = 0.08 })
			end)
			-- Folded paper hangs from the middle of every length: three steps, left, right, left.
			local out = CFrame.lookAt(middle - UP * 0.35, floor + UP * 2.15)
			for step = 0, 2 do
				fx:solid({
					cf = out
						* CFrame.new((step % 2) * 0.42 - 0.21, -0.35 - step * 0.62, 0)
						* CFrame.Angles(0, 0, 0.12 * (step % 2 * 2 - 1)),
					size = Vector3.new(0.6, 0.66, 0.06),
					color = SILK,
					material = M.SmoothPlastic,
					rise = 0.2 + step * 0.1,
				})
			end
		end
		fx:flat("ringThin", { at = floor + UP * 0.2, size = r * 2.05, color = GOLD, glow = 1.6, alpha = 0.35 })
		fx:every(1, nil, function()
			fx:flat(
				"ringSoft",
				{ at = floor + UP * 0.15, size = r * 2, from = 0.1, time = 0.9, alpha = 0.72, color = PINK }
			)
		end)
		fx:sound("bell_low", { volume = 0.7 })
		fx:sound("clap", { volume = 0.8 })
	end,
}

-- 15 Loose End ----------------------------------------------------------------------------------------------

Threads["Loose End"] = {
	unravel = function(fx)
		-- What was made is pulled apart into one long wavy thread, and winds up in your hand.
		local from = Paint.where(fx.data.from) or fx.at
		local side = fx.dir:Cross(UP)
		for i = 0, 2 do
			fx:after(i * 0.07, function()
				fx:ribbon(function(k)
					local to = fx:hand()
					local wide = math.sin(k * math.pi)
					return from:Lerp(to, k)
						+ (side * math.sin(k * 24 + i * 2) + UP * math.cos(k * 24 + i * 2)) * 1.1 * wide
				end, {
					time = 0.42,
					width = 0.32,
					life = 0.45,
					strip = "thread",
					color = if i == 1 then GOLD else nil,
				})
			end)
		end
		fx:spiral({ at = from, from = 0.8, to = 2.8, up = 2, turns = 2.4, time = 0.4, width = 0.26, strip = "thread" })
		fx:sound("paper", { at = from })
	end,
	yarn = function(fx)
		local size = 0.7 + (fx.data.amount or 1) * 0.35
		for i = 0, 3 do
			local tilt = CFrame.Angles(i * 0.8, i * 1.3, 0)
			fx:ribbon(function(k)
				local a = k * TAU * 3 + i
				return fx:hand() + tilt:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a))) * size
			end, { time = 0.65, width = 0.3, life = 0.3, strip = "thread", color = if i == 0 then GOLD else nil })
		end
		fx:puff("glow", { at = fx:hand(), amount = 1, scale = 1 + size, color = PINK })
		fx:sound("ready", { volume = 0.6 })
	end,
}

-- 16 Listening Web ------------------------------------------------------------------------------------------

Threads["Listening Web"] = {
	web = function(fx)
		local floor, r = Paint.ground(fx.at) + UP * 0.22, fx.radius
		fx:flat("figureWeb", { at = floor, size = r * 2, from = 0.05, fadeIn = 0.5, glow = 1.3, alpha = 0.35 })
		-- Three rings of thread tie the spokes together.
		for ring = 1, 3 do
			for i = 1, 6 do
				local a, b = i / 6 * TAU, (i + 1) / 6 * TAU
				local far = r * ring / 3.4
				line(
					fx,
					floor + Vector3.new(math.cos(a) * far, 0.2, math.sin(a) * far),
					floor + Vector3.new(math.cos(b) * far, 0.2, math.sin(b) * far),
					{ grow = 0.2 + ring * 0.12, width = 0.14, core = false, color = PINK }
				)
			end
		end
		for i = 1, 6 do
			local a = i / 6 * TAU
			local tip = floor + Vector3.new(math.cos(a) * r, 0.2, math.sin(a) * r)
			line(fx, floor + UP * 0.2, tip, { grow = 0.4, wave = 0.12 })
			fx:solid({
				cf = CFrame.new(tip),
				round = true,
				size = Vector3.one * 0.6,
				color = GOLD,
				material = M.SmoothPlastic,
				rise = 0.5,
			})
		end
		fx:sound("trap_set")
		fx:hum(nil, 0.3)
	end,
	twitch = function(fx)
		-- One strand tells: a shiver runs from the foot to the middle, and to you.
		local at, middle = Paint.ground(fx.at) + UP * 0.4, fx.data.at + UP * 0.4
		line(fx, at, middle, { time = 0.6, wave = 0.7, width = 0.4, color = GOLD })
		fx:ring({ at = at, from = 0.5, to = 3.2, time = 0.4, thick = 0.12, color = GOLD })
		knotAt(fx, (Paint.where(fx.target) or at) + UP * 4, 1.6, { time = 0.8 })
		fx:sound("chime_soft", { volume = 0.5, pitch = 1.2 })
	end,
}

-- 17 Soft Ribbon --------------------------------------------------------------------------------------------

local function bowAt(fx: Fx, on: Paint.Place, size: number, time: number?)
	-- Two loops and two tails.
	for i = -1, 1, 2 do
		track(fx, function(age)
			local a = age * 5.5
			local camera = workspace.CurrentCamera
			local right = if camera then camera.CFrame.RightVector else Vector3.xAxis
			local loop = math.sin(a) ^ 2
			return (Paint.where(on) or fx.at) + right * i * loop * size + UP * math.sin(a * 2) * size * 0.45
		end, 0.62, { width = size * 0.32, strip = "ribbon", time = time, color = if i > 0 then nil else PINK })
	end
end

Threads["Soft Ribbon"] = {
	silk = function(fx)
		bowAt(fx, fx.part, 2.6)
		for i = -1, 1, 2 do
			track(fx, function(age)
				return fx.part.Position - fx.dir * 0.8 + UP * math.sin(age * 5 + i) * 0.8 + fx.dir:Cross(UP) * i * 0.5
			end, 1.1, { width = 1.1, strip = "ribbon", color = if i > 0 then PINK else nil })
		end
		fx:flat("glow", { on = fx.part, face = true, size = 3, alpha = 0.55, color = PINK })
		fx:sound("breath", { volume = 0.5 })
	end,
	silkEnd = function(fx)
		fx:puff("star", { amount = 4, scale = 0.5, color = GOLD })
	end,
	bow = function(fx)
		local on: Way = function()
			local at = Paint.where(fx.target)
			return if at then at + UP * 0.4 - fx.dir * 1.3 else nil
		end
		bowAt(fx, on, 3.4, fx.time)
		wind(fx, fx.target, 2, 0.5, { up = 1, color = PINK })
		fx:sound("paper", { volume = 0.6 })
	end,
	tighten = function(fx)
		local n = fx.data.amount or 1
		for i = 0, 1 do
			wind(
				fx,
				fx.target,
				2,
				0.18,
				{ from = 3.4, to = 1.2, up = 0.4 + i, phase = i / 2, color = if i == 0 then GOLD else nil }
			)
		end
		fx:puff("streak", { amount = 4 + n * 2, scale = 0.6, color = GOLD })
		fx:sound("snap", { volume = 0.5 + n * 0.1, pitch = 1.3 - n * 0.1 })
	end,
}

-- 18 Puppet Hands -------------------------------------------------------------------------------------------

local swung: { [Model]: { at: number, dir: Vector3 } } = {}

Threads["Puppet Hands"] = {
	puppet = function(fx)
		-- A jointed wooden doll: the arms fly up with your swing and fall slack again.
		local dir = fx.dir * FLAT
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
		local function swing(): number
			local last = swung[fx.caster]
			local k = if last then (os.clock() - last.at) / 0.45 else 1
			return if k < 1 then math.sin(k * math.pi) else 0
		end
		local function base(age: number): CFrame
			local last = swung[fx.caster]
			local way = if last then last.dir else dir
			local k = swing()
			return CFrame.lookAlong(fx.part.Position + UP * (0.4 + 0.15 * math.sin(age * 2.4) + k * 0.6), way)
				* CFrame.Angles(-0.25 * k, k * 1.1 - 0.12, math.sin(age * 1.8) * 0.08)
		end
		local trunk = joint(fx, base)
		local function wood(on: BasePart, cf: CFrame, size: Vector3, color: Color3?)
			fx:solid({ on = on, cf = cf, size = size, color = color or WOOD, material = M.Wood })
		end
		wood(trunk, CFrame.new(0, 0.6, 0), Vector3.new(1.7, 1.3, 0.9))
		wood(trunk, CFrame.new(0, -0.4, 0), Vector3.new(1.3, 0.8, 0.8), fx.c.main)
		fx:solid({
			on = trunk,
			cf = CFrame.new(0, 2, 0),
			round = true,
			size = Vector3.one * 1.25,
			color = STRAW,
			material = M.Wood,
		})
		for i = -1, 1, 2 do
			fx:solid({
				on = trunk,
				cf = CFrame.new(i * 0.25, 2.05, -0.58),
				round = true,
				size = Vector3.one * 0.18,
				color = DARK,
				material = M.SmoothPlastic,
			})
			local arm = joint(fx, function(age)
				local lift = 0.5 + 0.12 * math.sin(age * 2 + i) + swing() * 2.1
				return base(age) * CFrame.new(i * 1.1, 1.1, 0) * CFrame.Angles(lift, 0, i * 0.35)
			end)
			wood(arm, CFrame.new(0, -0.8, 0), Vector3.new(0.45, 1.5, 0.45), STRAW)
			fx:solid({
				on = arm,
				cf = CFrame.new(0, -1.75, 0),
				round = true,
				size = Vector3.one * 0.6,
				color = GOLD,
				material = M.SmoothPlastic,
			})
			local leg = joint(fx, function(age)
				return base(age)
					* CFrame.new(i * 0.42, -0.8, 0)
					* CFrame.Angles(math.sin(age * 2 + i * 1.5) * 0.2, 0, i * 0.08)
			end)
			wood(leg, CFrame.new(0, -0.7, 0), Vector3.new(0.5, 1.4, 0.5), STRAW)
			-- Strings from the hands up to nowhere.
			line(fx, function()
				return (arm.CFrame * CFrame.new(0, -1.7, 0)).Position
			end, function()
				return trunk.Position + UP * 9 + trunk.CFrame.RightVector * i * 1.2
			end, { grow = 0.2, width = 0.4 })
		end
		-- For a breath the hand that plays it can be seen above.
		fx:figure(
			"hand",
			{ at = fx.at + UP * 9, size = 7, from = 0.4, time = 1.1, color = fx.c.main, glow = 2, bob = 0.3 }
		)
		fx:puff("smoke", { amount = 5, scale = 0.8, color = PINK })
		fx:sound("summon", { volume = 0.7 })
		fx:sound("tick")
		fx:onEnd(function()
			fx:shatter({ at = fx.at, amount = 8, size = 0.7, speed = 10, color = WOOD, material = M.Wood, time = 1 })
			fx:sound("vanish", { volume = 0.6, at = fx.at })
		end)
	end,
	strings = function(fx)
		local a, b = fx.data.a :: Way, fx.data.b :: Way
		for i = -1, 1, 2 do
			line(fx, function()
				return if a() then fx:hand(i) else nil
			end, function()
				local at = b()
				return if at then at + UP * 1.6 else nil
			end, { sag = 0.7, width = 0.45, color = if i > 0 then nil else PINK })
		end
	end,
	mimic = function(fx)
		local to = Paint.where(fx.data.to)
		local dir = if to then (to - fx.data.at) * FLAT else fx.dir * FLAT
		dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
		swung[fx.caster] = { at = os.clock(), dir = dir }
		fx:after(0.12, function()
			fx:slash({
				at = fx.data.at + UP * 0.8,
				dir = dir,
				radius = 6.5,
				arc = 150,
				tilt = 35,
				width = 1.7,
				strip = "wind",
			})
			fx:slash({
				at = fx.data.at + UP * 0.8,
				dir = dir,
				radius = 6.8,
				arc = 150,
				tilt = 35,
				width = 0.7,
				color = GOLD,
				core = false,
			})
			fx:sound("wing", { volume = 0.5, at = fx.data.at })
		end)
	end,
}

-- 19 Knot Breaker -------------------------------------------------------------------------------------------

Threads["Knot Breaker"] = {
	glow = function(fx)
		local hand = joint(fx, function()
			return CFrame.new(fx:hand(0) + UP * 0.6)
		end)
		knotAt(fx, hand, 2.6, { time = fx.time })
		fx:flat("glow", {
			on = hand,
			face = true,
			size = 4,
			from = 0.2,
			fadeIn = 0.7,
			time = fx.time,
			color = fx.c.main,
			glow = 1.6,
			alpha = 0.4,
			fadeOut = 0.08,
		})
		-- All lines of the world lean in.
		for i = 1, 6 do
			local a = i / 6 * TAU
			line(fx, function()
				return hand.Position + Vector3.new(math.cos(a) * 9, math.sin(a * 2) * 2 + 2, math.sin(a) * 9)
			end, hand, { time = fx.time, grow = 0.3 + i * 0.05, width = 0.2 })
		end
		for i = 0, 3 do
			fx:after(i * 0.2, function()
				fx:sound("tick", { volume = 0.4 + i * 0.12, pitch = 0.8 + i * 0.15 })
			end)
		end
	end,
	warn = function(fx)
		knotAt(fx, fx.at, 2, { time = fx.time })
	end,
	chop = function(fx)
		local at = fx:hand(0)
		fx:puff("glow", { at = at, amount = 1, scale = 1.1, color = SILK })
		fx:ribbon(function(k)
			return at + UP * (4 - 7.5 * k) + fx.dir * (1 + 1.4 * math.sin(k * math.pi))
		end, { time = 0.09, width = 1, life = 0.25, color = GOLD })
		for i = 1, 6 do
			local a = i / 6 * TAU
			curl(
				fx,
				at + Vector3.new(math.cos(a), 0, math.sin(a)) * 1.5,
				at + Vector3.new(math.cos(a) * 9, 1, math.sin(a) * 9)
			)
		end
		fx:impact()
		fx:shake(0.5, at)
		fx:lens(-6, 0.1)
		fx:sound("snap")
		fx:voice("big")
	end,
	lash = function(fx)
		local from, to = Paint.where(fx.data.from) or fx.at, Paint.where(fx.data.to)
		if to then
			curl(fx, from, to)
			curl(fx, from, from * 2 - to)
		end
	end,
	whip = function(fx)
		-- The loose end strikes twice across the body.
		for i = -1, 1, 2 do
			fx:slash({
				radius = 3,
				arc = 170,
				tilt = i * 40,
				back = i > 0,
				width = 0.5,
				life = 0.25,
				color = if i > 0 then GOLD else nil,
			})
		end
		fx:strike({ size = 2, dir = UP, puff = "star" })
	end,
}

-- 20 Thread From Heaven -------------------------------------------------------------------------------------

Threads["Thread From Heaven"] = {
	heaven = function(fx)
		local a, b = fx.data.a :: Way, fx.data.b :: Way
		local top, low = a() or fx.at + UP * 22, b() or fx.at
		-- One single thread, very high, beads of gold down its whole length, and light only where it ends.
		line(fx, top, low, { grow = 0.7, width = 0.32, color = SILK })
		for i = 1, 7 do
			fx:after(0.25 + i * 0.06, function()
				local at = top:Lerp(low, 0.3 + i * 0.1)
				fx:solid({
					cf = CFrame.new(at),
					round = true,
					size = Vector3.one * (0.35 + i * 0.03),
					color = GOLD,
					material = M.SmoothPlastic,
				})
				fx:flat("glow", { at = at, face = true, size = 1.6, color = GOLD, alpha = 0.5 })
			end)
		end
		fx:after(0.6, function()
			fx:pillar({ at = low, tall = 26, width = 2.4, time = 1.2, color = GOLD })
			fx:flat("ringSoft", { at = Paint.ground(low) + UP * 0.2, size = 7, color = GOLD, time = 1, from = 0.1 })
			fx:sound("chime_soft")
		end)
		fx:stream("mote", { on = fx.part, rate = 5, area = 1.5, height = 20, color = GOLD, scale = 0.6 })
		fx:onEnd(function(how)
			if how == "break" then
				curl(fx, low, top)
				fx:sound("snap", { at = low })
			else
				-- Drawn back up into the sky.
				fx:ribbon(function(k)
					return low:Lerp(top, k * k)
				end, { time = 0.6, width = 0.4, life = 0.3, color = GOLD })
			end
		end)
	end,
	lifted = function(fx)
		wind(fx, fx.target, 3, 0.5, { up = 5, from = 1.2, to = 2.4, color = GOLD })
		fx:ribbon(function()
			return (Paint.where(fx.target) or fx.at) + UP * 2.4
		end, { time = fx.time + 0.1, width = 0.6, life = 0.5, color = GOLD, puff = "star", rate = 14 })
		fx:sound("wing")
		fx:sound("heal")
	end,
	veil = function(fx)
		for i = 0, 2 do
			track(fx, function(age)
				local a = age * 4 + i / 3 * TAU
				return fx.part.Position
					+ Vector3.new(math.cos(a) * 2.1, 1.4 - i * 1.4 + math.sin(age * 3) * 0.3, math.sin(a) * 2.1)
			end, 0.9, { color = if i == 1 then GOLD else SILK, width = 0.3 })
		end
		fx:sound("guard_up", { volume = 0.6 })
	end,
}

for _, looks in Threads do
	for name, look in shared do
		looks[name] = looks[name] or look
	end
end

return Threads
