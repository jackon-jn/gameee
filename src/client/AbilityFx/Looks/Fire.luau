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

-- Burning points that run round a circle; `radius` is asked every frame, `gap` hides those near a direction.
local function ring(
	fx: Fx,
	amount: number,
	size: number,
	centre: () -> Vector3,
	radius: () -> number,
	gap: (() -> Vector3)?
)
	local points, stops = {}, {}
	for i = 1, amount do
		local post = gap ~= nil and (i == 1 or i == amount) -- two tall fires stand beside the opening
		points[i], stops[i] = burning(Vector3.new(2.5, 0.6, 2.5), if post then size * 2 else size, 24)
	end
	fx:each(nil, function(_, _, age): boolean?
		local at, r, open = centre(), radius(), gap and gap()
		for i, part in points do
			local a = i / amount * math.pi * 2 + (if open then 0 else age * 0.8)
			local out = Vector3.new(math.cos(a), 0, math.sin(a))
			if open then -- all points share the closed part of the circle
				local side = (i - 0.5) / amount * 2 - 1
				local turn = math.pi + side * (math.pi - math.rad(28))
				out = CFrame.Angles(0, turn, 0):VectorToWorldSpace(open)
			end
			part.CFrame = CFrame.new(Paint.ground(at + out * r) + UP * 0.6)
		end
		return nil
	end, function()
		for _, stop in stops do
			stop()
		end
	end)
end

-- The looks, by the name the server sends ----------------------------------------------------------------------------------

-- Moves a steered look (its middle and its size) towards what the server last said; answers with the size to draw.
local function steered(fx: Fx): (number) -> number
	local shown = fx.radius
	return function(dt)
		local share = math.min(1, dt * 8)
		local goal = fx.data.goal
		if typeof(goal) == "Vector3" then
			fx.at = fx.at:Lerp(goal, share)
			fx.part.Position = fx.part.Position:Lerp(goal, share)
		end
		shown += ((fx.data.size or fx.radius) - shown) * share
		return shown
	end
end

-- Flames that stand up around a place at once and are gone in half a second.
local function burst(fx: Fx)
	local at, r = Paint.ground(fx.at), fx.radius
	for row = 1, 2 do
		local far = r * row / 2.2
		local amount = math.clamp(math.floor(far * 1.6), 5, 14)
		for i = 1, amount do
			flame(fx, at + round(i + row / 2, amount, far), 5.5 - row, 0.5)
		end
	end
	fx:puff("ember", { at = at + UP, amount = 24, dir = UP, spread = 80, speed = { 12, 30 } })
	fx:mark("scorch", { at = at, size = r * 1.8, time = 2.5, color = COAL })
	fx:light({ range = r * 3 })
	fx:shake(0.2, at)
	fx:sound("fire_big", { volume = 0.45, pitch = 1.2 })
end

-- The outer ring of a circle on the ground, as standing flames: `amount` of them at `r` studs.
local function circle(fx: Fx, at: Vector3, r: number, tall: number, time: number)
	local amount = math.clamp(math.floor(r * 1.1), 6, 26)
	for i = 1, amount do
		flame(fx, Paint.ground(at + round(i + math.random(), amount, r) + UP * 3), tall, time)
	end
end

local WING: Piece = { at = CFrame.new(1.1, 0, 0.2), size = Vector3.new(2.2, 0.16, 1.1), color = ORANGE }

-- A bird of ash and fire: body, beak and two wings that beat. `at` says where it is and which way it looks.
local function bird(fx: Fx, size: number, time: number, at: (number) -> CFrame, color: Color3)
	local started = os.clock()
	local function place(turn: number): () -> (CFrame?, number?)
		return function()
			local age = os.clock() - started
			local beat = if turn == 0 then 0 else math.sin(age * 16) * 0.7
			local side = CFrame.Angles(0, if turn < 0 then math.pi else 0, 0) * CFrame.Angles(0, 0, beat + 0.15)
			return at(math.min(1, age / time)) * side, size
		end
	end
	model(fx, {
		{ at = CFrame.new(), size = Vector3.new(0.8, 0.7, 1.9), color = color, round = false },
		{ at = CFrame.new(0, 0.3, -1.1), size = Vector3.new(0.5, 0.5, 0.6), color = GOLD },
		{ at = CFrame.new(0, 0, 1.4), size = Vector3.new(1, 0.12, 1.2), color = EMBER },
	}, place(0), time)
	model(fx, { WING }, place(1), time)
	model(fx, { { at = CFrame.new(1.1, 0, -0.2), size = WING.size, color = ORANGE } }, place(-1), time)
	local part, out = burning(Vector3.new(size, 0.4, size), 0.4 + size * 0.25, 50, "jet")
	fx:each(time, function(k): boolean?
		part.CFrame = at(k)
		return nil
	end, out)
	fx:light({ on = part, range = 10 + size * 6 })
end

local LOOKS: { [string]: Look } = {
	lit = function(fx)
		local at = Paint.ground(Paint.where(fx.target) or fx.at)
		flame(fx, at, 7, 0.6)
		fx:puff("ember", { at = at + UP * 2, amount = 8, dir = UP, spread = 40 })
	end,
	burst = burst,
	-- a small white puff and a short streak of flame behind the body
	slip = function(fx)
		local root = fx.caster.PrimaryPart
		if root then
			fx:puff("dust", { at = Paint.ground(root.Position) + UP * 0.5, amount = 6, color = WHITE, scale = 0.7 })
		end
		local steps = math.max(2, math.floor(fx.time / 0.03))
		fx:every(fx.time / steps, steps, function()
			if root then
				fx:puff("jet", { at = root.Position - UP, amount = 2, dir = -fx.dir, spread = 8, scale = 0.45 })
			end
		end)
		fx:sound("dash", { volume = 0.4, pitch = 1.1 })
	end,
	puff = function(fx)
		fx:puff("smoke", { at = fx.at, amount = 5, scale = 0.7, dir = UP, spread = 60, color = SMOKE })
		fx:puff("ember", { at = fx.at, amount = 8, spread = 90 })
	end,
	glow = function(fx)
		-- the light of a fire reaches someone: a warm breath out of the ground
		fx:puff("ember", {
			at = fx.at,
			amount = 12,
			area = math.min(fx.radius, 8),
			dir = UP,
			spread = 15,
			color = GOLD,
			speed = { 4, 9 },
		})
		fx:light({ range = fx.radius * 1.5, color = GOLD, time = 0.5 })
	end,
	lick = function(fx)
		tongue(fx, point(fx.data.from, fx.at), to(fx), fx.time, 2, 1)
		fx:sound("fire_cast", { volume = 0.4, pitch = 1.3 })
	end,
	hop = function(fx)
		tongue(fx, point(fx.data.from, fx.at), to(fx), fx.time, 3, 1.1)
		fx:sound("fire_cast", { volume = 0.35, pitch = 1.5 })
	end,

	-- Everything Burns
	toss = function(fx)
		throw(fx, fx.at, fx.time, 7)
		fx:sound("fire_cast", { volume = 0.5, pitch = 1.2 })
		fx:after(fx.time, function()
			fx:light({ range = 14, time = 0.5 })
			fx:flat("markScorch", { at = Paint.ground(fx.at) + UP * 0.06, size = 6, color = EMBER, fadeOut = 0.5 })
		end)
	end,
	ring = function(fx)
		local at, row = Paint.ground(fx.at), 1
		fx:each(fx.time, function(k): boolean?
			while row * 4 <= fx.radius * k do
				circle(fx, at, row * 4, if row * 4 >= 30 then 9 else 2 + row * 0.8, 0.6)
				row += 1
			end
			return nil
		end)
		fx:mark("scorch", { at = at, size = 60, time = 4, color = COAL })
		fx:light({ range = 60, time = fx.time })
		fx:sound("fire_big", { volume = 0.9, pitch = 0.8 })
		fx:shake(0.35, at)
	end,

	-- Flicked Sun
	drink = function(fx)
		local function palm(): Vector3
			local cf = hand(fx)
			return if cf then cf.Position else fx.at
		end
		for i, from in fx.data.from or {} do
			for j = 0, 1 do
				fx:after(j * 0.12, function()
					tongue(fx, from + round(i + j, 5, 1.5), palm, math.max(0.15, fx.time - j * 0.12), 3, 0.9)
				end)
			end
		end
		fx:sound("guard_up", { volume = 0.5, pitch = 1 + (fx.data.heat or 0) * 0.1 })
	end,
	sun = function(fx)
		local color = RED:Lerp(BLUE, math.clamp((fx.data.heat or 4) / 4, 0, 1))
		model(fx, {
			{ at = CFrame.new(), size = Vector3.one * 2.6, color = WHITE, round = true },
			{ at = CFrame.new(0, 0, 1), size = Vector3.one * 2.4, color = color, round = true },
		}, rides(fx))
		fx:stream("jet", { on = fx.part, rate = 60, scale = 1.3, dir = -fx.dir, spread = 10, color = color })
		fx:light({ on = fx.part, range = 18, color = color })
		fx:sound("fire_cast", { volume = 0.7, pitch = 0.8 })
	end,
	sunhit = function(fx)
		local heat = fx.data.heat or 0
		local at = Paint.ground(fx.at)
		for i = 1, 3 + heat do
			flame(fx, at + round(i, 3 + heat, 1.5 + heat * 0.4), 7 + heat * 2.5, 0.7)
		end
		local color = RED:Lerp(BLUE, math.clamp(heat / 4, 0, 1))
		fx:puff("ember", { at = fx.at, amount = 16 + heat * 8, spread = 180, speed = { 16, 36 }, color = color })
		fx:mark("scorch", { at = at, size = 8 + heat * 2, time = 3, color = COAL })
		fx:light({ range = 24 + heat * 5, color = color })
		fx:shake(0.2 + heat * 0.08, at)
		fx:sound("fire_big", { volume = 0.5 + heat * 0.1, pitch = 1.2 - heat * 0.1 })
	end,

	-- Let It Loose: a front of fire as wide as the zone that runs after people
	beast = function(fx)
		local steer = steered(fx)
		local part, out = burning(Vector3.new(11, 1, 3), 2, 60)
		local way, left = fx.dir, 0
		fx:each(nil, function(_, dt): boolean?
			local before = fx.at
			steer(dt)
			local move = (fx.at - before) * Vector3.new(1, 0, 1)
			if move.Magnitude > 0.05 then
				way = way:Lerp(move.Unit, math.min(1, dt * 10))
			end
			local flat = way * Vector3.new(1, 0, 1)
			if flat.Magnitude > 0.01 then
				part.CFrame = CFrame.lookAlong(Paint.ground(fx.at + UP * 3) + UP, flat.Unit)
			end
			left -= dt
			if left <= 0 then
				left = 0.12
				for i = -2, 2 do
					flame(fx, (part.CFrame * CFrame.new(i * 2.4, -1, math.abs(i))).Position, 6 - math.abs(i), 0.5)
				end
			end
			return nil
		end, out)
		fx:light({ on = part, range = 26 })
		fx:sound("fire_big", { volume = 0.6, pitch = 0.9 })
		fx:hum(nil, 0.5)
	end,

	-- Burn the Field: a strip of flames that races away from the feet; with `grow` it widens, a `flare` only flickers up
	strip = function(fx)
		local from, goal = fx.at, point(fx.data.to, fx.at)
		local way = goal - from
		local side = if way.Magnitude > 0.1 then way.Unit:Cross(UP) else Vector3.xAxis
		local grow, count = fx.data.grow or 0, math.max(2, math.floor(way.Magnitude / 4))
		local waves = if fx.data.flare then 1 else math.max(1, math.floor(fx.time / 0.5))
		for wave = 0, waves - 1 do
			local half = fx.radius + grow * wave * 0.5
			local edges: { number } = if half > 6 then { -0.9, -0.3, 0.3, 0.9 } else { -0.6, 0.6 }
			for i = 0, count do
				fx:after(wave * 0.5 + if wave == 0 then i * 0.02 else 0, function()
					for _, edge in edges do
						local at = from + way * (i / count) + side * edge * half * (0.8 + math.random() * 0.4)
						flame(fx, Paint.ground(at + UP * 3), if wave == 0 then 7 else 4.5, 0.6)
					end
				end)
			end
		end
		fx:light({ range = 26, time = fx.time, at = from + way / 2 + UP * 3 })
		fx:sound("fire_big", { volume = if fx.data.flare then 0.25 else 0.5, pitch = 1.3 })
	end,
	-- what it burned stays black, and no fire of yours crosses it
	char = function(fx)
		local from, goal = fx.at, point(fx.data.to, fx.at)
		local way = (goal - from) * Vector3.new(1, 0, 1)
		if way.Magnitude > 0.1 then
			-- a clear dark shape: this is the only safe ground, so it must be seen at once
			fx:solid({
				cf = CFrame.lookAlong((from + goal) / 2 + UP * 0.05, way.Unit),
				size = Vector3.new(fx.radius * 2, 0.2, way.Magnitude + fx.radius * 1.4),
				color = Color3.fromHex("120c0b"),
				material = Enum.Material.Basalt,
				time = fx.time,
				sink = 0.6,
			})
		end
		local step = math.max(3, fx.radius * 0.9)
		local count = math.max(1, math.floor((goal - from).Magnitude / step))
		for i = 0, count do
			local at = Paint.ground(from:Lerp(goal, i / count) + UP * 3)
			fx:mark("scorch", { at = at, size = fx.radius * 2.3, time = fx.time, color = COAL })
			fx:puff("smoke", { at = at + UP, amount = 2, scale = 0.7, dir = UP, color = SMOKE })
		end
	end,

	-- Sparks Fly: sparks out of the back of the body that was hit, and the little fires of a miss
	fan = function(fx)
		fx:puff("ember", { at = fx.at, amount = 26, dir = fx.dir, spread = 28, speed = { 35, 60 }, color = GOLD })
		fx:puff("jet", { at = fx.at, amount = 6, dir = fx.dir, spread = 20, scale = 0.45, speed = { 30, 45 } })
	end,
	patch = function(fx)
		fx:every(0.5, 4, function()
			circle(fx, fx.at, fx.radius * 0.6, 2.5, 0.6)
		end)
	end,

	-- Put Me Out: how far the heat reaches, once a second
	heat = function(fx)
		circle(fx, Paint.ground(fx.at), fx.radius, 2.5, 0.8)
	end,

	spark = function(fx)
		fx:stream("jet", { on = fx.part, rate = 60, scale = 0.5, dir = -fx.dir, spread = 10 })
		fx:light({ on = fx.part, range = 12 })
	end,

	-- Get Low: a lid of smoke over head height, clear air below
	smoke = function(fx)
		local at = Paint.ground(fx.at)
		fx:solid({
			at = at + UP * 7,
			size = Vector3.new(8, fx.radius * 2, fx.radius * 2),
			column = true,
			material = Enum.Material.SmoothPlastic,
			color = SMOKE,
			alpha = 0.45,
			time = fx.time,
		})
		local lid: BasePart = Kit.part("Lid")
		lid.CFrame = CFrame.new(at + UP * 6)
		fx:stream("smoke", {
			on = lid,
			rate = 45,
			scale = 3.4,
			dir = UP,
			spread = 90,
			color = SMOKE,
			area = fx.radius * 0.9,
		})
		Debris:AddItem(lid, fx.time + 2)
		local step = 0
		fx:every(0.4, math.floor(fx.time / 0.4), function()
			step += 1
			circle(fx, at, fx.radius, 1.6, 0.5) -- the edge glows, so everybody sees where it ends
		end)
		fx:sound("trap_go", { volume = 0.5, pitch = 0.7 })
	end,

	-- Candle Trick
	thread = function(fx)
		fx:solid({
			at = fx.at + UP * 0.5,
			size = Vector3.one * 1.1,
			round = true,
			material = Enum.Material.SmoothPlastic,
			color = SMOKE,
			alpha = 0.35,
			time = fx.time,
		})
		fx:puff("smoke", { at = fx.at + UP * 0.6, amount = 2, scale = 0.6, dir = UP, color = SMOKE })
	end,
	fuse = function(fx)
		flame(fx, fx.at, 4, 0.7)
		fx:puff("ember", { at = fx.at, amount = 5, dir = UP, spread = 50 })
		if (fx.data.i or 1) % 4 == 1 then
			fx:light({ range = 14 })
			fx:sound("snap", { volume = 0.3, pitch = 1.2 })
		end
	end,

	-- Only Ash: it looks like stone; thin dust falls from the top
	ashwall = function(fx)
		local size: Vector3 = if typeof(fx.data.size) == "Vector3" then fx.data.size else Vector3.new(24, 12, 2)
		local frame = CFrame.lookAlong(Paint.ground(fx.at), fx.dir)
		local blocks = 6
		local parts = {}
		for i = 1, blocks do
			local part = Kit.part("Ash")
			part.Material, part.Transparency = Enum.Material.Slate, 0
			part.Color = Color3.fromHex("8d8379"):Lerp(Color3.fromHex("6f665f"), i % 2)
			part.Size = Vector3.new(size.X / blocks + 0.1, size.Y - (i % 3) * 0.8, size.Z)
			parts[i] = part
		end
		fx:each(nil, function(_, _, age): boolean?
			local up = math.min(1, age / 0.25)
			for i, part in parts do
				local x = (i - 0.5) / blocks * size.X - size.X / 2
				part.CFrame = frame * CFrame.new(x, part.Size.Y * (up - 0.5), 0)
			end
			return nil
		end, function()
			for _, part in parts do
				fx:puff(
					"smoke",
					{ at = part.Position, amount = 4, area = 4, scale = 1.6, color = Color3.fromHex("8d8379") }
				)
				part:Destroy()
			end
		end)
		fx:puff("dust", { at = fx.at, amount = 16, area = size.X / 2, dir = UP })
		fx:sound("trap_go", { volume = 0.6, pitch = 0.6 })
	end,
	ashfall = function(fx)
		fx:puff("smoke", { at = fx.at + UP * 3, amount = 14, area = 8, scale = 2, color = Color3.fromHex("8d8379") })
		burst(fx)
	end,

	-- White Hot
	clap = function(fx)
		local palm = fx.at + UP * 3 + fx.dir * 2
		fx:puff("ember", { at = palm, amount = 24, dir = fx.dir, spread = 40, speed = { 20, 50 } })
		-- hot air: a fan of low fire runs forward and out
		local row = 1
		fx:each(0.3, function(k): boolean?
			while row * 5 <= fx.radius * k do
				local r = row * 5
				for i = -3, 3 do
					local way = CFrame.Angles(0, i * math.rad(14), 0):VectorToWorldSpace(fx.dir)
					flame(fx, Paint.ground(fx.at + way * r + UP * 3), 2.6, 0.35)
				end
				row += 1
			end
			return nil
		end)
		fx:light({ range = 30 })
		fx:shake(0.25, fx.at)
		fx:sound("snap", { volume = 0.9, pitch = 0.7 })
	end,
	drop = function(fx)
		local at = Paint.ground(fx.at)
		-- the white-hot weapon lies on the ground until it can be picked up
		fx:solid({
			cf = CFrame.new(at + UP * 0.4) * CFrame.Angles(0, 1, math.rad(80)),
			size = Vector3.new(0.35, 4, 0.5),
			color = WHITE,
			time = 1.5,
		})
		circle(fx, at, fx.radius, 4, 0.7)
		fx:light({ range = 20, time = 1.2 })
		fx:sound("trap_go", { volume = 0.7, pitch = 1.3 })
	end,

	-- Locked In
	shell = function(fx)
		ring(fx, 14, 2.6, function()
			return fx.at
		end, function()
			return fx.radius
		end)
		fx:solid({
			at = fx.at,
			size = Vector3.one * fx.radius * 2,
			round = true,
			material = Enum.Material.ForceField,
			color = ORANGE,
			alpha = 0.3,
			time = fx.time,
		})
		fx:light({ range = 30, time = fx.time })
		fx:sound("guard_up", { volume = 0.7, pitch = 0.7 })
	end,

	-- Up in Flames
	spot = function(fx)
		local step = fx.data.step or 1
		local at = Paint.where(fx.target) or fx.at
		fx:puff("jet", {
			at = at + UP * (step - 2) * 1.6,
			amount = 8,
			scale = 0.7 + step * 0.2,
			dir = UP,
			spread = 40,
			color = BLUE,
		})
		fx:light({ range = 8 + step * 4, color = BLUE })
		fx:sound("snap", { volume = 0.35 + step * 0.12, pitch = 0.8 + step * 0.25 })
	end,

	-- Down to the Coals
	stamp = function(fx)
		local at = Paint.ground(fx.at)
		circle(fx, at, fx.radius * 0.5, 2.5, 0.4)
		circle(fx, at, fx.radius, 2.5, 0.5)
		fx:puff("dust", { at = at, amount = 16, area = 4, dir = UP, spread = 80, speed = { 10, 26 } })
		fx:shake(0.4, at)
		fx:sound("trap_go", { volume = 0.8, pitch = 0.6 })
	end,
	coals = function(fx)
		local at = Paint.ground(fx.at)
		local parts = {}
		for i = 1, 22 do
			local part = Kit.part("Coal")
			local size = 1 + (i % 3) * 0.5
			part.Transparency = 0
			part.Material = if i % 3 == 0 then Enum.Material.Slate else Enum.Material.Neon
			part.Color = if i % 3 == 0 then COAL else EMBER
			part.Size = Vector3.new(size, 0.5, size)
			part.CFrame = CFrame.new(at + round(i * 2.4, 6.28, fx.radius * math.sqrt(i / 22)) + UP * 0.15)
				* CFrame.Angles(0, i, 0.1)
			parts[i] = part
		end
		fx:stream("ember", { rate = 26, area = fx.radius * 0.8, dir = UP, spread = 20 })
		fx:light({ range = 24, time = fx.time, color = EMBER })
		fx:each(nil, function(_, _, age): boolean?
			for i, part in parts do
				if i % 3 ~= 0 then
					part.Color = RED:Lerp(ORANGE, 0.5 + 0.5 * math.sin(age * 5 + i))
				end
			end
			return nil
		end, function()
			for _, part in parts do
				part:Destroy()
			end
		end)
	end,

	-- Put Me Out: the caster stands in a circle of fire that grows and shrinks
	bonfire = function(fx)
		local steer = steered(fx)
		local shown = fx.radius
		ring(fx, 18, 2.2, function()
			return fx.at
		end, function()
			return shown
		end)
		fx:each(nil, function(_, dt): boolean?
			shown = steer(dt)
			return nil
		end)
		fx:sound("fire_big", { volume = 0.7, pitch = 0.9 })
		fx:hum(nil, 0.6)
	end,
	roar = function(fx)
		local at = Paint.ground(fx.at)
		for row = 1, 5 do
			fx:after(row * 0.05, function()
				circle(fx, at, fx.radius * row / 5, 9, 0.7)
			end)
		end
		fx:light({ range = 60, time = 0.6 })
		fx:shake(0.7, at)
		fx:sound("fire_big", { volume = 1, pitch = 0.6 })
	end,

	-- Campfire
	campfire = function(fx)
		local at = Paint.ground(fx.at)
		for i = 1, 5 do
			fx:solid({
				cf = CFrame.new(at + UP * 0.8) * CFrame.Angles(0, i * 1.257, 0) * CFrame.Angles(math.rad(55), 0, 0),
				size = Vector3.new(0.5, 0.5, 3),
				material = Enum.Material.Wood,
				color = COAL,
				time = fx.time,
			})
		end
		local part, out = burning(Vector3.new(1.6, 0.6, 1.6), 1.8, 26)
		part.CFrame = CFrame.new(at + UP * 1.2)
		fx:light({ on = part, range = 30, time = fx.time, color = GOLD })
		-- the edge of the light is where it heals: a thin line of sparks
		ring(fx, 12, 0.4, function()
			return at
		end, function()
			return fx.radius
		end)
		fx:each(nil, function(): boolean?
			return nil
		end, out)
		fx:hum(nil, 0.5)
	end,

	-- Out of the Ash
	bird = function(fx)
		local from, goal = point(fx.data.from, fx.at), to(fx)
		local size = fx.data.size or 1
		local last = CFrame.lookAt(from, goal() + Vector3.new(0.01, 0, 0))
		bird(fx, size, fx.time, function(k)
			local at = from:Lerp(goal(), k) + UP * math.sin(k * math.pi) * (3 + size)
			local way = at - last.Position
			last = if way.Magnitude > 0.05 then CFrame.lookAlong(at, way.Unit) else last.Rotation + at
			return last
		end, Color3.fromHex("6f665f"))
		fx:sound("dash", { volume = 0.5, pitch = 1.3 - size * 0.15 })
	end,
	ash = function(fx)
		local at = Paint.ground(fx.at)
		fx:solid({
			at = at,
			size = Vector3.new(1.5, 0.6, 1.5) * fx.radius,
			round = false,
			material = Enum.Material.Slate,
			color = Color3.fromHex("6f665f"),
			time = fx.time,
		})
		local part, out = burning(Vector3.new(fx.radius, 0.4, fx.radius), 0.5, 14, "ember")
		part.CFrame = CFrame.new(at + UP * 0.6)
		fx:light({ on = part, range = 14 + fx.radius * 2, time = fx.time, color = ORANGE })
		fx:flat("markScorch", { at = at + UP * 0.08, size = fx.radius * 3, color = EMBER, fadeOut = 0.5 })
		fx:each(nil, function(): boolean?
			return nil
		end, out)
	end,
	phoenix = function(fx)
		local from = point(fx.data.from, fx.at)
		local way = CFrame.lookAt(from, fx.at)
		bird(fx, 6, fx.time, function(k)
			return way.Rotation + from:Lerp(fx.at, k) + UP * 4
		end, GOLD)
		local row = 1
		local far = (fx.at - from).Magnitude
		fx:each(fx.time, function(k): boolean?
			while row * 6 <= far * k do
				for i = -2, 2 do
					flame(fx, Paint.ground((way * CFrame.new(i * 4.5, 3, -row * 6)).Position), 6, 0.6)
				end
				row += 1
			end
			return nil
		end)
		fx:shake(0.6, from)
		fx:sound("fire_big", { volume = 1, pitch = 0.75 })
	end,

	-- a burning close weapon throws its fire off the blade: a crescent as wide as the cut
	sweep = function(fx)
		local r = fx.radius
		crescent(fx, {
			arc = math.rad(math.min(fx.data.arc or 100, 220)),
			side = 1,
			tall = 3,
			time = 0.24,
			open = 0.45,
			roll = 0.16,
			where = function(k)
				return fx.at + UP * 0.3, 3.5 + (r - 3.5) * (1 - (1 - k) ^ 2)
			end,
		})
		fx:light({ range = 14 })
		fx:sound("ember_swing", { volume = 0.35, pitch = 1.1 })
	end,
}

local Fire: { [string]: { [string]: Look } } = {}
for name, ability in Abilities.BY_NAME do
	if ability.type == "Fire" then
		Fire[name] = table.clone(LOOKS)
	end
end

Fire["Flicked Sun"].cast = function(fx)
	-- a sun grows on the hand, from orange to blue, for the half second in which it drinks the flames
	local time, started = 0.5, os.clock()
	local parts: { Part }
	parts = model(
		fx,
		{ { at = CFrame.new(0, 0, -0.8), size = Vector3.one * 1.5, color = ORANGE, round = true } },
		function()
			local k = math.clamp((os.clock() - started) / time, 0, 1)
			if parts then
				parts[1].Color = ORANGE:Lerp(BLUE, k)
			end
			return hand(fx), 0.3 + k
		end,
		time
	)
end

return Fire
