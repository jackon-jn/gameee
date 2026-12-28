--!strict
-- How the Fire abilities look: PROTOTYPE. Plain parts and the drawn flames that already exist, enough to read what
-- happens. The final models, motion and sounds replace this file.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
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
local ASH = Color3.fromHex("6f665f")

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

-- The looks, by the name the server sends ----------------------------------------------------------------------------------

-- The outer ring of a circle on the ground, as standing flames: `amount` of them at `r` studs.
local function circle(fx: Fx, at: Vector3, r: number, tall: number, time: number)
	local amount = math.clamp(math.floor(r * 1.1), 6, 26)
	for i = 1, amount do
		flame(fx, Paint.ground(at + round(i + math.random(), amount, r) + UP * 3), tall, time)
	end
end

local WING: Piece = { at = CFrame.new(1.1, 0, 0.2), size = Vector3.new(2.2, 0.16, 1.1), color = RED, dull = true }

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
		{ at = CFrame.new(), size = Vector3.new(0.8, 0.7, 1.9), color = color, dull = true },
		{ at = CFrame.new(0, 0.3, -1.1), size = Vector3.new(0.5, 0.5, 0.6), color = color, dull = true },
		{ at = CFrame.new(0, 0, 1.4), size = Vector3.new(1, 0.12, 1.2), color = RED, dull = true },
	}, place(0), time)
	local far: Piece = { at = CFrame.new(1.1, 0, -0.2), size = WING.size, color = RED, dull = true }
	for _, wing in { model(fx, { WING }, place(1), time), model(fx, { far }, place(-1), time) } do
		wing[1].Material = Enum.Material.CrackedLava
	end
	local part, out = burning(Vector3.new(size, 0.4, size), 0.4 + size * 0.25, 50, "jet")
	fx:each(time, function(k): boolean?
		part.CFrame = at(k)
		return nil
	end, out)
	fx:light({ on = part, range = 10 + size * 6 })
end

-- Fire over a whole circle at once, `tall` studs high; one emitter each, so that a circle of 50 studs costs no more
-- than one of 5.
local function blaze(fx: Fx, at: Vector3, r: number, tall: number)
	local area = r * 0.9
	fx:puff("fire", { at = at + UP, area = area, amount = math.clamp(r * 1.3, 8, 55), scale = tall * 0.4 })
	fx:puff("jet", { at = at + UP, area = area * 0.7, amount = math.clamp(r * 0.5, 4, 22), scale = tall * 0.25 })
	fx:puff("ember", { at = at + UP, area = area, amount = math.clamp(r, 8, 40), speed = { 14, 34 }, spread = 30 })
end

-- A ball of fire: a pale core in an orange shell with flames that tear off. `place` gives its middle and its width.
local function sun(fx: Fx, place: () -> (Vector3?, number), time: number?)
	local function frame(): (CFrame?, number?)
		local at, wide = place()
		return if at then CFrame.new(at) else nil, wide
	end
	local parts = model(fx, {
		{ at = CFrame.new(), size = Vector3.one * 0.85, color = ORANGE, round = true, dull = true },
		{ at = CFrame.new(), size = Vector3.one, color = EMBER, round = true },
	}, frame, time)
	parts[1].Material, parts[2].Transparency = Enum.Material.CrackedLava, 0.65
	local shed = 0
	fx:each(time, function(_, _, age): boolean?
		local at, wide = place()
		if at and age > shed then
			shed = age + 0.05
			fx:puff("jet", { at = at, amount = 3, scale = wide * 0.24, dir = -fx.dir, spread = 180 })
		end
		return nil
	end)
	fx:light({ on = fx.part, range = 40 })
end

-- Flames that ride a body for `time` seconds.
local function rider(
	fx: Fx,
	body: () -> Vector3?,
	size: Vector3,
	tall: number,
	rate: number,
	time: number,
	kind: string?
)
	local part, out = burning(size, tall, rate, kind or "fire")
	fx:each(time, function(): boolean?
		local at = body()
		if at then
			part.CFrame = CFrame.new(at)
		end
		return nil
	end, out)
end

local function middle(fx: Fx): () -> Vector3?
	return function()
		local root = fx.caster.PrimaryPart
		return root and root.Position
	end
end

local function mouth(fx: Fx): Vector3
	local head = fx.caster:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head.Position + head.CFrame.LookVector else fx.at + UP * 1.5
end

-- Burning ground, so that fire that was lifted or eaten goes out at once.
local grounds: { [Vector3]: number } = {}
-- What a passive keeps drawing round its owner.
local drifts: { [Model]: () -> () } = {}

-- A person made of fire, seen in the heat: legs, body, arms, head.
local FIGURE: { Piece } = {
	{ at = CFrame.new(0, -1.9, 0), size = Vector3.new(1.5, 2, 0.8), color = EMBER },
	{ at = CFrame.new(0, 0.2, 0), size = Vector3.new(2, 2.2, 1), color = ORANGE },
	{ at = CFrame.new(1.5, 0.6, -0.6) * CFrame.Angles(1.2, 0, 0), size = Vector3.new(0.8, 2, 0.8), color = ORANGE },
	{ at = CFrame.new(-1.5, 0.2, 0), size = Vector3.new(0.8, 2, 0.8), color = EMBER },
	{ at = CFrame.new(0, 1.9, 0), size = Vector3.one * 1.3, color = GOLD, round = true },
}

-- Where the giant stands, seen from its owner: left, behind the enemies; any nearer and its head is above the screen.
local GIANT = CFrame.new(-16, -3, -42)

local LOOKS: { [string]: Look } = {
	lit = function(fx)
		local at = Paint.ground(Paint.where(fx.target) or fx.at)
		flame(fx, at, 7, 0.6)
		fx:puff("ember", { at = at + UP * 2, amount = 8, dir = UP, spread = 40 })
	end,
	-- the flames jump up a body, from the feet over the head
	climb = function(fx)
		local at = Paint.ground(Paint.where(fx.target) or fx.at)
		fx:every(0.06, 5, function(i)
			flame(fx, at + UP * i * 1.4, 4 + i, 0.5)
		end)
		fx:puff("ember", { at = at + UP * 5, amount = 16, dir = UP, spread = 30 })
	end,
	burst = function(fx)
		local at, r = Paint.ground(fx.at), fx.radius
		blaze(fx, at, r, math.clamp(r * 0.5, 6, 13))
		circle(fx, at, r, 6, 0.6)
		fx:mark("scorch", { at = at, size = r * 1.8, time = 2.5, color = COAL })
		fx:light({ range = math.min(60, r * 3) })
		fx:shake(math.clamp(r / 60, 0.15, 0.6), at)
		fx:sound("fire_big", { volume = 0.5, pitch = math.clamp(1.4 - r / 60, 0.7, 1.3) })
	end,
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
	hop = function(fx)
		tongue(fx, point(fx.data.from, fx.at), function()
			return fx.at
		end, math.max(fx.time, 0.12), 2, 0.7)
	end,

	-- Flicked Sun: it grows on the hand, and goes on growing while it flies
	wind = function(fx)
		local started = os.clock()
		sun(fx, function()
			local palm = hand(fx)
			local k = math.clamp((os.clock() - started) / math.max(fx.time, 0.1), 0, 1)
			return palm and palm.Position + UP * k, 0.6 + 2.2 * k
		end, fx.time)
		fx:sound("ember_swing", { volume = 0.4, pitch = 0.7 })
	end,
	sun = function(fx)
		local from = fx.at
		sun(fx, function()
			local at = fx.part.Position
			return if fx.part.Parent then at else nil, 2.8 + 13 * math.min(1, (at - from).Magnitude / 100)
		end)
		fx:sound("ember_swing", { volume = 0.5, pitch = 0.6 })
	end,
	sunburst = function(fx)
		local at, r = fx.at, fx.radius
		local ground = Paint.ground(at)
		local started = os.clock()
		local parts = model(fx, {
			{ at = CFrame.new(), size = Vector3.one * 2, color = ORANGE, round = true },
			{ at = CFrame.new(), size = Vector3.one * 2.4, color = EMBER, round = true },
		}, function()
			local k = math.min(1, (os.clock() - started) / 0.22)
			return CFrame.new(ground + UP * 2), r * (0.35 + 0.45 * (1 - (1 - k) ^ 2))
		end, 0.22)
		parts[1].Transparency, parts[2].Transparency = 0.35, 0.6
		for i = 1, 14 do
			local out = round(i, 14, 1)
			fx:puff(
				"jet",
				{ at = ground + out * r * 0.4 + UP * 2, amount = 2, dir = out + UP * 0.35, scale = r * 0.13 }
			)
		end
		fx:after(0.12, function()
			blaze(fx, ground, r, r * 0.55)
			fx:puff(
				"smoke",
				{ at = ground + UP * r * 0.4, amount = 10, scale = r * 0.16, dir = UP, spread = 60, color = SMOKE }
			)
		end)
		fx:mark("scorch", { at = ground, size = r * 2, time = 3, color = COAL })
		fx:light({ range = 60 })
		fx:shake(0.55, at)
		fx:sound("fire_big", { volume = 0.8, pitch = 0.75 })
	end,

	-- Breathe Out
	inhale = function(fx)
		fx:puff("ember", { at = mouth(fx), area = 7, inward = true, amount = 26, life = { 0.2, 0.35 } })
		fx:sound("dash", { volume = 0.4, pitch = 0.6 })
	end,
	breath = function(fx)
		local far = fx.data.range or 60
		fx:every(0.06, 4, function()
			local from = mouth(fx) + fx.dir * 2
			fx:puff(
				"jet",
				{ at = from, amount = 5, dir = fx.dir, spread = 13, scale = 3.4, speed = { far * 0.4, far * 0.75 } }
			)
			fx:puff("fire", {
				at = Paint.ground(from + fx.dir * far * (0.25 + 0.7 * math.random())),
				area = 9,
				amount = 4,
				scale = 2.6,
			})
		end)
		fx:puff("ember", { at = mouth(fx), amount = 10, dir = fx.dir, spread = 14, speed = { 60, 110 } })
		fx:light({ on = fx.caster.PrimaryPart, range = 40 })
		fx:shake(0.1, fx.at)
		fx:sound("fire_big", { volume = 0.35, pitch = 1.1 })
	end,

	-- Running Fire: a front that starts at the knees and ends as high as a house
	wave = function(fx)
		local from, far = fx.at, fx.data.range or 100
		local side = fx.dir:Cross(UP)
		local steps = 26
		fx:every(fx.time / steps, steps, function(i)
			local k = i / steps
			local wide, tall = 30 + 70 * k, 3 + 11 * k
			local amount = 9
			for j = 1, amount do
				local across = ((j - 0.5 + (math.random() - 0.5) * 0.8) / amount - 0.5) * wide
				local at = Paint.ground(from + fx.dir * far * k + side * across + UP * 4)
				fx:puff("jet", { at = at + UP * tall * 0.2, amount = 2, dir = fx.dir * 0.8 + UP, scale = tall * 0.24 })
				if j % 3 == i % 3 then
					fx:puff("fire", { at = at + UP, amount = 2, scale = tall * 0.38, dir = UP })
				end
			end
		end)
		fx:shake(0.35, from)
		fx:sound("fire_big", { volume = 0.8, pitch = 0.65 })
	end,

	-- Lift the Field: the ground glows first, then everything stands up
	glow = function(fx)
		for _, spot in fx.data.spots or {} do
			local at = Paint.ground(spot.at)
			fx:puff("jet", { at = at, area = spot.radius, amount = 12, scale = spot.radius * 0.12, speed = { 2, 6 } })
			fx:puff("ember", { at = Paint.ground(spot.at), area = spot.radius, amount = 14, life = { 0.4, 0.8 } })
		end
		fx:sound("ember_swing", { volume = 0.5, pitch = 0.5 })
	end,
	towers = function(fx)
		for _, spot in fx.data.spots or {} do
			local at, r = Paint.ground(spot.at), spot.radius
			fx:solid({
				at = at,
				size = Vector3.new(r * 0.7, r * 2.6, r * 0.7),
				column = true,
				material = Enum.Material.Neon,
				color = RED,
				alpha = 0.45,
				rise = 0.12,
				time = 0.3,
				sink = 0.25,
			})
			for i = 1, 3 do
				fx:puff(
					"jet",
					{ at = at + UP * r * 0.8 * i, area = r * 0.35, amount = 7, scale = r * 0.26, speed = { 14, 30 } }
				)
			end
			fx:puff("jet", { at = at + UP * 2, area = r * 0.8, amount = 16, scale = r * 0.28, speed = { 10, 26 } })
			fx:puff("fire", { at = at + UP, area = r, amount = 18, scale = r * 0.25 })
			fx:puff("ember", { at = at, area = r, amount = 24, speed = { 30, 70 }, spread = 12 })
			fx:mark("scorch", { at = at, size = r * 2, time = 3, color = COAL })
		end
		fx:light({ range = 60 })
		fx:shake(0.6, fx.at)
		fx:sound("fire_big", { volume = 0.9, pitch = 0.6 })
	end,

	ground = function(fx)
		local at, r = fx.at, fx.radius
		local mine = os.clock()
		grounds[at] = mine
		local tall = math.clamp(r * 0.14, 1.6, 2.8)
		local part, out = burning(Vector3.new(r * 1.6, 0.4, r * 1.6), tall, math.clamp(r * r * 0.12, 12, 70), "fire")
		part.CFrame = CFrame.new(Paint.ground(at + UP * 2) + UP)
		fx:each(fx.time, function(): boolean?
			return if grounds[at] ~= mine then true else nil
		end, function()
			out()
			if grounds[at] == mine then
				grounds[at] = nil
			end
		end)
		fx:mark("scorch", { at = at, size = r * 2, time = fx.time, color = COAL })
	end,
	out = function(fx)
		for at in table.clone(grounds) do
			if (at - fx.at).Magnitude <= fx.radius then
				grounds[at] = nil
			end
		end
		fx:puff("smoke", { at = fx.at + UP, area = math.min(fx.radius, 20), amount = 8, dir = UP, color = SMOKE })
	end,

	-- Fire Dance: an arm of fire as long as a house goes round the body twice
	dance = function(fx)
		local root, r, first = fx.caster.PrimaryPart, fx.radius, fx.data.first or 0
		local amount = 6
		for i = 1, amount do
			local share = i / amount
			local part, out = burning(Vector3.new(1, 1.5, 1), 0.7 + 1.5 * share, 90, "jet")
			fx:each(fx.time, function(k): boolean?
				if root then
					local a = first + k * math.pi * 4 - (1 - share) * -0.25
					local way = Vector3.new(math.cos(a), 0, math.sin(a))
					part.CFrame = CFrame.new(root.Position + way * r * share - UP * share)
				end
				return nil
			end, out)
		end
		fx:light({ on = root, range = 36 })
		for i = 0, 1 do
			fx:after(i * fx.time / 2, function()
				fx:sound("ember_swing", { volume = 0.5, pitch = 0.8 + i * 0.15 })
			end)
		end
	end,

	-- It Got Away: tongues run off over the ground in all directions
	tongues = function(fx)
		local at, amount = Paint.ground(fx.at), 14
		blaze(fx, at, 12, 7)
		for i = 1, amount do
			local goal = Paint.ground(at + round(i + math.random() * 0.6, amount, fx.radius) + UP * 5) + UP
			tongue(fx, at + UP, function()
				return goal
			end, fx.time, 1.5, 1.7)
		end
		fx:light({ range = 60 })
		fx:shake(0.35, at)
		fx:sound("fire_big", { volume = 0.7, pitch = 0.85 })
	end,
	step = function(fx)
		local at = Paint.ground(fx.at)
		blaze(fx, at, fx.radius, 4.5)
		fx:shake(0.12, at)
		fx:sound("fire_big", { volume = 0.35, pitch = 1.3 })
	end,

	-- Lose Control
	wild = function(fx)
		rider(fx, middle(fx), Vector3.new(3, 4, 3), 1.1, 30, fx.time)
		fx:light({ on = fx.caster.PrimaryPart, range = 40, time = fx.time })
	end,
	outbreak = function(fx)
		local from = middle(fx)() or fx.at
		for _, goal in fx.data.goals or {} do
			tongue(fx, from, function()
				return goal
			end, 0.3, 5, 1.1)
		end
		fx:shake(0.12, from)
		fx:sound("fire_big", { volume = 0.4, pitch = 1.1 })
	end,

	sparkling = function(fx)
		fx:stream("ember", { on = fx.caster.PrimaryPart, rate = 45, time = fx.time, spread = 180 })
	end,

	-- The Burning House: four walls that come closer
	house = function(fx)
		local at, half, height = Paint.ground(fx.at), fx.data.half or 30, 12
		for i = 1, 4 do
			local out = round(i, 4, 1)
			local face = CFrame.lookAlong(Vector3.zero, out)
			local wall, stop = burning(Vector3.new(half * 2, 2, 1), 4, 90, "fire")
			wall.Material, wall.Color, wall.Transparency = Enum.Material.CrackedLava, EMBER, 0.6
			fx:each(fx.time, function(k, _, age): boolean?
				local now = math.max(5, half * (1 - k))
				local tall = height * math.min(1, age / 0.25)
				wall.Size = Vector3.new(now * 2, tall, 0.8)
				wall.CFrame = face + at + out * now + UP * tall / 2
				return nil
			end, function()
				wall.Transparency = 1
				stop()
			end)
		end
		fx:shake(0.3, at)
		fx:sound("fire_big", { volume = 0.7, pitch = 0.7 })
	end,

	-- Carry the Fire
	torch = function(fx)
		rider(fx, function()
			return mouth(fx) + UP * 2
		end, Vector3.new(1.5, 0.5, 1.5), 2.4, 40, fx.time)
		fx:light({ on = fx.caster.PrimaryPart, range = 50, time = fx.time })
	end,
	kindle = function(fx)
		rider(fx, function()
			return (Paint.where(fx.target) or fx.at) + UP * 3.4
		end, Vector3.new(1, 0.4, 1), 1.5, 26, fx.time)
		fx:sound("ember_swing", { volume = 0.35, pitch = 1.3 })
	end,

	-- Seeing Things: hot air with people in it who are not there
	haze = function(fx)
		local at, r = Paint.ground(fx.at), fx.radius
		fx:solid({
			at = at,
			size = Vector3.new(r * 2, 0.3, r * 2),
			column = true,
			material = Enum.Material.Neon,
			color = EMBER,
			alpha = 0.75,
			time = fx.time,
		})
		local started = os.clock()
		for i = 1, 6 do
			for _, part in
				model(fx, FIGURE, function()
					local age = os.clock() - started
					local spot = at + round(i + age * (0.25 + i * 0.05), 6, r * (0.35 + 0.1 * i)) + UP * 3
					return CFrame.lookAt(spot, Vector3.new(at.X, spot.Y, at.Z)), 1 + 0.06 * math.sin(age * 9 + i)
				end, fx.time)
			do
				part.Transparency = 0.45
			end
		end
		fx:every(0.25, math.floor(fx.time / 0.25), function()
			fx:puff("dust", { at = at, area = r, amount = 5, dir = UP, scale = 1.6, color = GOLD, speed = { 4, 9 } })
		end)
	end,
	swipe = function(fx)
		local from = point(fx.data.from, fx.at + UP * 3)
		tongue(fx, from, function()
			return fx.at
		end, 0.12, 1, 1)
	end,

	-- Out of the Ash
	ashfall = function(fx)
		fx:stream("dust", {
			on = fx.caster.PrimaryPart,
			offset = CFrame.new(0, 16, 0) * CFrame.Angles(math.pi, 0, 0),
			area = 40,
			rate = 45,
			scale = 0.35,
			speed = { 14, 22 },
			life = { 1.2, 1.8 },
			spread = 12,
			color = ASH,
			time = fx.time,
		})
	end,
	heap = function(fx)
		local at, size, started = Paint.ground(fx.at), fx.data.size or 1, os.clock()
		model(fx, {
			{ at = CFrame.new(), size = Vector3.new(4, 1.6, 4), color = ASH, round = true, dull = true },
			{ at = CFrame.new(0, 0.5, 0), size = Vector3.one * 1.2, color = ORANGE, round = true },
		}, function()
			return CFrame.new(at), size * math.min(1, 0.3 + (os.clock() - started) * 1.6)
		end, 0.5)
		fx:puff("smoke", { at = at + UP, amount = 5, scale = 0.7 * size, dir = UP, color = ASH })
	end,
	bird = function(fx)
		local from, goal = fx.at + UP, to(fx)
		local size = (fx.data.size or 1) * 1.3
		local last = CFrame.lookAt(from, goal() + Vector3.new(0.01, 0, 0))
		bird(fx, size, fx.time, function(k)
			local at = from:Lerp(goal(), k) + UP * math.sin(k * math.pi) * (6 + size * 2)
			local way = at - last.Position
			last = if way.Magnitude > 0.05 then CFrame.lookAlong(at, way.Unit) else last.Rotation + at
			return last
		end, ASH)
		fx:sound("dash", { volume = 0.4, pitch = 1.3 - size * 0.12 })
	end,

	-- The passives
	drift = function(fx)
		local old = drifts[fx.caster]
		if old then
			old()
			drifts[fx.caster] = nil
		end
		local root = fx.caster.PrimaryPart
		if fx.data.on and root then
			local flakes = {}
			for i = 1, 9 do
				local flake = Kit.part("Ash")
				flake.Size, flake.Color, flake.Transparency = Vector3.new(0.35, 0.08, 0.3), ASH, 0
				flakes[i] = flake
			end
			local on = true
			fx:each(600, function(_, _, age): boolean?
				if not on or not root.Parent then
					return true
				end
				for i, flake in flakes do
					local at = root.Position + round(i + age * 0.5, 9, 2.6 + 0.3 * math.sin(age + i))
					flake.CFrame = CFrame.new(at + UP * math.sin(age * 1.3 + i * 2) * 2)
						* CFrame.Angles(age + i, age, i)
				end
				return nil
			end, function()
				for _, flake in flakes do
					flake:Destroy()
				end
			end)
			drifts[fx.caster] = function()
				on = false
			end
		end
	end,
	fog = function(fx)
		local at, r = Paint.ground(fx.at), fx.radius
		fx:puff("smoke", { at = at + UP * 2, area = r * 0.8, amount = 26, scale = 3, dir = UP, color = ASH })
		fx:every(0.2, math.floor(fx.time / 0.2), function()
			fx:puff("smoke", { at = at + UP * 2, area = r * 0.8, amount = 7, scale = 3, dir = UP, color = ASH })
			fx:puff("ember", { at = at + UP, area = r * 0.8, amount = 3, speed = { 2, 6 } })
		end)
		fx:sound("dash", { volume = 0.5, pitch = 0.5 })
	end,
	hair = function(fx)
		rider(fx, function()
			return mouth(fx) + UP
		end, Vector3.new(1, 0.4, 1), 0.9, 26, fx.time)
	end,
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

	-- Dry Wood
	throat = function(fx)
		rider(fx, function()
			local palm = hand(fx)
			return palm and palm.Position
		end, Vector3.one, 0.9, 70, fx.time, "jet")
	end,

	-- Run Them Down: a mane of fire streams from the shoulders, then falls over the whole way
	mane = function(fx)
		local root = fx.caster.PrimaryPart
		local side = fx.dir:Cross(UP)
		for i = -2, 2 do
			local part, out = burning(Vector3.new(1, 2, 1), 1.4 - math.abs(i) * 0.2, 45, "jet")
			fx:each(fx.time, function(): boolean?
				if root then
					part.CFrame =
						CFrame.new(root.Position + side * i * 3 - fx.dir * (1 + math.abs(i)) + UP * (3 - math.abs(i)))
				end
				return nil
			end, out)
		end
		fx:light({ on = root, range = 40, time = fx.time })
		fx:sound("fire_big", { volume = 0.6, pitch = 0.9 })
	end,
	manefall = function(fx)
		local from, goal, r = point(fx.data.from, fx.at), fx.at, fx.radius
		local steps = 6
		fx:every(0.05, steps, function(i)
			local at = Paint.ground(from:Lerp(goal, i / steps) + UP * 4)
			blaze(fx, at, r * 0.75, 8)
			fx:mark("scorch", { at = at, size = r * 1.5, time = 2.5, color = COAL })
		end)
		fx:shake(0.4, goal)
		fx:sound("fire_big", { volume = 0.7, pitch = 0.7 })
	end,

	-- Eat the Fire
	eaten = function(fx)
		tongue(fx, point(fx.data.from, fx.at), function()
			return mouth(fx)
		end, math.max(fx.time, 0.2), 3, 1.2)
	end,
	roar = function(fx)
		local at, r = Paint.ground(fx.at), fx.radius
		fx:every(0.05, 4, function(i)
			circle(fx, at, r * i / 4, 5 + i * 1.5, 0.5)
		end)
		blaze(fx, at, r, 7)
		fx:light({ range = 60 })
		fx:shake(0.5, at)
		fx:sound("fire_big", { volume = 0.8, pitch = 0.6 })
	end,

	-- The Giant: head, shoulders and arms of fire stand over the body; each stroke brings a fist down
	giant = function(fx)
		local root = fx.caster.PrimaryPart
		local started = os.clock()
		-- it climbs out of the ground ahead of you, where your own camera can see it
		local function place(): (CFrame?, number?)
			local up = math.min(1, (os.clock() - started) * 2.5)
			return root and root.CFrame * GIANT * CFrame.new(0, (up - 1) * 16, 0), 1
		end
		local parts = model(fx, {
			{ at = CFrame.new(0, 17, 0), size = Vector3.new(4, 4, 4), color = EMBER, dull = true },
			{ at = CFrame.new(0, 10.5, 0), size = Vector3.new(8, 8, 4), color = EMBER, dull = true },
			{ at = CFrame.new(6, 10.5, 0), size = Vector3.new(3.6, 9, 3.6), color = EMBER, dull = true },
			{ at = CFrame.new(-6, 10.5, 0), size = Vector3.new(3.6, 9, 3.6), color = EMBER, dull = true },
			{ at = CFrame.new(2.1, 3.2, 0), size = Vector3.new(3.6, 6.5, 3.6), color = COAL, dull = true },
			{ at = CFrame.new(-2.1, 3.2, 0), size = Vector3.new(3.6, 6.5, 3.6), color = COAL, dull = true },
		}, place, fx.time)
		for _, part in parts do
			part.Material = Enum.Material.CrackedLava
		end
		for i, spot in { Vector3.new(0, 18, 0), Vector3.new(0, 12, 0), Vector3.new(6, 12, 0), Vector3.new(-6, 12, 0) } do
			rider(fx, function()
				local cf = place()
				return cf and cf:PointToWorldSpace(spot)
			end, if i == 2 then Vector3.new(8, 8, 4) else Vector3.new(4, 6, 4), 5.5, 34, fx.time, "fire")
		end
		fx:light({ on = parts[2] :: BasePart, range = 60, time = fx.time })
		fx:shake(0.4, fx.at)
		fx:sound("fire_big", { volume = 0.8, pitch = 0.5 })
	end,
	fist = function(fx)
		local at, r = Paint.ground(fx.at), fx.radius
		local root = fx.caster.PrimaryPart
		local from = (if root then (root.CFrame * GIANT):PointToWorldSpace(Vector3.new(6, 16, -3)) else at + UP * 22)
		local started = os.clock()
		for _, part in
			model(fx, {
				{ at = CFrame.new(0, 3.5, 0), size = Vector3.new(7, 6, 7), color = RED, dull = true },
				{ at = CFrame.new(0, 13, 0), size = Vector3.new(4, 13, 4), color = RED, dull = true },
			}, function()
				local k = math.min(1, (os.clock() - started) / math.max(fx.time, 0.1))
				return CFrame.new(from:Lerp(at, k ^ 2))
			end, fx.time + 0.15)
		do
			part.Material = Enum.Material.CrackedLava
		end
		fx:after(fx.time, function()
			blaze(fx, at, r, 8)
			circle(fx, at, r, 6, 0.5)
			fx:mark("scorch", { at = at, size = r * 2, time = 2.5, color = COAL })
			fx:light({ range = 50 })
			fx:shake(0.45, at)
			fx:sound("fire_big", { volume = 0.7, pitch = 0.65 })
		end)
	end,

	-- Take His Breath: every flame near is pulled into one point and is gone, then the air comes back burning
	snuff = function(fx)
		local at = Paint.ground(fx.at) + UP * 3
		for i = 1, 12 do
			tongue(fx, at + round(i, 12, fx.radius), function()
				return at
			end, math.max(fx.time * 0.7, 0.2), 1, 0.9)
		end
		fx:solid({
			cf = CFrame.new(at),
			size = Vector3.one * 7,
			round = true,
			material = Enum.Material.Neon,
			color = COAL,
			alpha = 0.35,
			time = fx.time,
		})
		fx:sound("dash", { volume = 0.6, pitch = 0.5 })
	end,
	backburst = function(fx)
		local far = fx.data.range or 18
		fx:puff(
			"jet",
			{ at = fx.at, amount = 26, dir = fx.dir, spread = 26, scale = 2.6, speed = { far * 0.5, far * 1.3 } }
		)
		blaze(fx, Paint.ground(fx.at + fx.dir * far * 0.5), far * 0.6, 7)
		fx:light({ range = 40 })
		fx:shake(0.35, fx.at)
		fx:sound("fire_big", { volume = 0.7, pitch = 1 })
	end,

	flicker = function(fx)
		rider(fx, middle(fx), Vector3.new(1.6, 4, 1), 1.3, 70, fx.time)
	end,

	-- Everything Melts: the ground round the body glows and runs
	melt = function(fx)
		local root, r = fx.caster.PrimaryPart, fx.radius
		local disc = Kit.part("Molten")
		disc.Shape, disc.Material, disc.Color = Enum.PartType.Cylinder, Enum.Material.CrackedLava, EMBER
		fx:each(fx.time, function(_, _, age): boolean?
			if root then
				local wide = r * 2 * math.min(1, age / 0.3)
				disc.Size = Vector3.new(0.3, wide, wide)
				disc.CFrame = CFrame.new(Paint.ground(root.Position)) * CFrame.Angles(0, 0, math.pi / 2)
				disc.Transparency = 0.1
			end
			return nil
		end, function()
			disc:Destroy()
		end)
		rider(fx, function()
			return root and Paint.ground(root.Position) + UP
		end, Vector3.new(r * 1.5, 0.3, r * 1.5), 1.6, 40, fx.time)
		fx:light({ on = root, range = 40, time = fx.time })
		fx:sound("fire_big", { volume = 0.6, pitch = 0.6 })
	end,
}

local Fire: { [string]: { [string]: Look } } = {}
for name, ability in Abilities.BY_NAME do
	if ability.type == "Fire" then
		Fire[name] = LOOKS
	end
end

return Fire
