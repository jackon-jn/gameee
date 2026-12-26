--!strict
-- How the 16 Fire abilities look: PROTOTYPE. Plain parts and the drawn flames that already exist, enough to read what
-- happens. The final models, motion and sounds replace this file.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Abilities = require(ReplicatedStorage.Shared.Abilities)

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)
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
local BLUE = Color3.fromHex("4aa8ff")

-- Shared pieces -------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number): Vector3
	local a = i / amount * math.pi * 2
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

local function flame(fx: Fx, at: Vector3, tall: number, time: number?)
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

local function hand(fx: Fx): CFrame?
	local arm = fx.caster:FindFirstChild("Right Arm") or fx.caster:FindFirstChild("RightHand")
	local root = fx.caster.PrimaryPart
	if arm and arm:IsA("BasePart") and root then
		return root.CFrame.Rotation + (arm.CFrame * CFrame.new(0, -arm.Size.Y / 2, 0)).Position
	end
	return nil
end

local function blast(fx: Fx, power: number)
	local r, floor = fx.radius, Paint.ground(fx.at)
	fx:puff("glow", { amount = 1, scale = r * 0.5, color = WHITE })
	fx:card("burst", { size = r * 2.6, time = 0.5, turn = math.random(360), from = 0.6, glow = 1.6 })
	fx:puff("streak", { amount = 6 + 8 * power, scale = 0.7 + r * 0.06, color = GOLD })
	fx:puff("ember", { amount = 12 * power, area = r * 0.5, dir = UP, spread = 50 })
	if (fx.at - floor).Magnitude < 8 then
		fx:ring({ at = floor + UP * 0.3, from = r * 0.2, to = r, time = 0.3, color = ORANGE })
		fx:mark("scorch", { at = floor, size = r * 2, time = 3, color = COAL })
		for i = 1, math.floor(3 + 4 * power) do
			flame(fx, floor + round(i, 3 + 4 * power, r * 0.6), r * 0.4, 0.6)
		end
	end
	fx:light({ range = 14 + r })
	fx:shake(0.12 + 0.25 * power, fx.at)
	fx:sound(if power > 0.6 then "trap_go" else "snap", { volume = 0.7 })
end

local function bang(power: number): Look
	return function(fx)
		blast(fx, power)
	end
end

-- A small burning ball that flies from one place to another on a low bow.
local function hop(fx: Fx, from: Vector3, to: Vector3, time: number, size: number, high: number?)
	model(
		fx,
		{ { at = CFrame.new(), size = Vector3.one * size, color = GOLD, round = true } },
		(function()
			local started = os.clock()
			return function()
				local k = math.min(1, (os.clock() - started) / time)
				return CFrame.new(from:Lerp(to, k) + UP * math.sin(k * math.pi) * (high or 4)), 1
			end
		end)(),
		time
	)
	fx:ribbon(function(k)
		return from:Lerp(to, k) + UP * math.sin(k * math.pi) * (high or 4)
	end, { time = time, width = size, life = 0.25, color = ORANGE })
end

local function point(value: any, other: Vector3): Vector3
	return if typeof(value) == "Vector3" then value else other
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

-- Area ----------------------------------------------------------------------------------------------------------------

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
			return hand(fx), 0.7 + (breathed[fx.caster] or 8) / 45
		end)
		fx:sound("summon", { volume = 0.7 })
		fx:hum(nil, 0.5)
	end,
	breath = function(fx)
		local r = fx.radius
		breathed[fx.caster] = r
		local from = hand(fx)
		local at = if from then from.Position + fx.dir * 2.5 else fx.at
		fx:puff("flame", {
			at = at,
			amount = 9,
			dir = fx.dir,
			spread = 22,
			speed = { r * 1.4, r * 2.2 },
			scale = 1 + r * 0.05,
		})
		fx:puff("ember", { at = at, amount = 4, dir = fx.dir, spread = 24, speed = { r, r * 2 } })
		for _, k in { 0.45, 0.8 } do
			fx:card(
				"burst",
				{ at = at + fx.dir * r * k, size = r * 0.55 * k + 2, time = 0.28, turn = math.random(360) }
			)
		end
	end,
	spray = bang(0.8),
}

Fire["One Spark"] = {
	spark = function(fx)
		local pieces: { Piece } = {
			{ at = CFrame.new(0, 0, 0), size = Vector3.one * 1.6, color = ORANGE, round = true },
			{ at = CFrame.new(0, 1, 0), size = Vector3.one * 0.9, color = GOLD, round = true },
			{ at = CFrame.new(0.35, 0.3, -0.7), size = Vector3.new(0.25, 0.5, 0.2), color = COAL, dull = true },
			{ at = CFrame.new(-0.35, 0.3, -0.7), size = Vector3.new(0.25, 0.5, 0.2), color = COAL, dull = true },
		}
		local size = 1
		model(fx, pieces, function()
			local tall = if typeof(fx.data.goal) == "Vector3" then fx.data.goal.X else 1
			if tall > size + 0.9 then
				fx:puff("ember", { amount = 10, dir = UP, spread = 60 })
				fx:sound("snap", { volume = 0.5, pitch = 1.4 - tall * 0.08 })
			end
			size += (tall - size) * 0.2
			return fx.part.CFrame * CFrame.new(0, (size - 1) * 0.8, 0), size
		end)
		fx:stream("flame", { on = fx.part, rate = 22, scale = 1.1, dir = UP, spread = 15 })
		fx:light({ on = fx.part, range = 14 })
	end,
	whirl = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		local tall = 14 + r
		fx:card("column", { at = floor, stand = true, size = r * 1.7, tall = tall, fadeOut = 0.3, glow = 1.5 })
		for i = 1, 7 do
			flame(fx, floor + round(i, 7, r * 0.7), 4 + r * 0.3)
		end
		fx:spiral({ on = fx.part, from = r * 0.4, to = r, up = tall, turns = 4, time = 3, width = 1.6 })
		fx:stream("ember", { rate = 40, area = r * 0.6, dir = UP, spread = 14, speed = { 20, 40 } })
		fx:light({ on = fx.part, range = 30 })
		fx:shake(0.3, fx.at)
		fx:sound("trap_go", { volume = 0.8 })
		fx:hum(nil, 0.7)
	end,
}

Fire["Flashover"] = {
	smoke = function(fx)
		local r = fx.radius
		local floor = Paint.ground(fx.at)
		fx:stream(
			"smoke",
			{ rate = 26, area = r * 0.8, height = 5, scale = 3.2, color = Color3.fromHex("3a3138"), time = 6 }
		)
		fx:ring({ at = floor + UP * 0.3, from = 1, to = r, time = 0.4, color = COAL })
		fx:after(1.5, function() -- thick enough: it glows from inside, light it now
			if fx.alive then
				fx:stream("glow", { rate = 5, area = r * 0.6, height = 4, scale = 2.2, color = RED })
				fx:stream("ember", { rate = 14, area = r * 0.7, height = 5 })
				fx:ring({ at = floor + UP * 0.4, from = r * 0.8, to = r, time = 0.5, color = ORANGE })
				fx:sound("trap_set", { volume = 0.6 })
			end
		end)
	end,
	flash = bang(1.4),
}

Fire["Running Fire"] = {
	run = function(fx)
		fx:stream(
			"flame",
			{ on = fx.target or fx.caster, rate = 16, area = 1, offset = CFrame.new(0, -2.5, 0), scale = 0.9 }
		)
		fx:sound("dash")
	end,
	race = function(fx)
		local points = fx.data.points
		if type(points) ~= "table" then
			return
		end
		local middle = Paint.ground(fx.at)
		for i, at in points do
			if i % math.max(1, math.ceil(#points / 14)) == 0 and typeof(at) == "Vector3" then
				hop(fx, Paint.ground(at) + UP, middle + UP, fx.time, 1.6, 0.5)
				flame(fx, Paint.ground(at), 5, fx.time)
			end
		end
	end,
	meet = bang(1.2),
}

-- Fighter and assassin ------------------------------------------------------------------------------------------------

local function lash(color: Color3, width: number): Look
	return function(fx)
		local from, to = point(fx.data.from, fx.at), fx.to
		fx:beam(from, to, { width = width, time = 0.25, color = color, grow = 0.05 })
		fx:puff("flame", { at = to, amount = 5, dir = fx.dir, spread = 40, color = color })
		fx:sound("snap", { volume = 0.5, pitch = if color == BLUE then 1.4 else 1 })
	end
end

Fire["Fan the Flames"] = {
	fan = function(fx)
		local on = fx.target or fx.caster
		fx:stream("flame", { on = on, rate = 12, area = 1.4, height = 2, scale = 0.8 })
		fx:aura({ target = on, fill = 0.92, line = 0.3, color = ORANGE })
		fx:sound("buff", { volume = 0.7 })
	end,
	tongue = lash(ORANGE, 2),
	tongueBlue = lash(BLUE, 3),
}

Fire["Backdraft"] = {
	home = function(fx)
		local from, to = point(fx.data.from, fx.at), fx.to
		hop(fx, from, to, 0.3, 1.8, 1)
		fx:beam(from, to, { width = 2.4, time = 0.35, color = ORANGE, grow = 0.2 })
	end,
	updraft = function(fx)
		blast(fx, 0.9)
		fx:pillar({ at = Paint.ground(fx.at), tall = 16, width = fx.radius, time = 0.5, color = ORANGE })
	end,
}

Fire["Snuffed Out"] = {
	snuff = function(fx)
		-- every flame on the body goes dark at once: a black ball closes, then smoke
		fx:ball({ from = 5, to = 0.5, time = 0.18, color = Color3.new(0, 0, 0), alpha = { 0.6, 0.2, 0 } })
		fx:after(0.18, function()
			fx:puff("smoke", { amount = 14, area = 1.5, dir = UP, spread = 60, color = Color3.fromHex("4a4550") })
			fx:ring({ dir = fx.dir, from = 0.5, to = 6, time = 0.2, color = WHITE })
			fx:shake(0.35, fx.at)
		end)
		fx:sound("guard_break", { volume = 0.8, pitch = 0.8 })
	end,
}

-- Mage and marksman ---------------------------------------------------------------------------------------------------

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
	sunburst = bang(1.1),
}

local BIRD: { Piece } = {
	{ at = CFrame.new(0, 0, 0), size = Vector3.new(1, 0.9, 2.4), color = ORANGE },
	{ at = CFrame.new(0, 0.5, -1.4), size = Vector3.new(0.7, 0.7, 0.8), color = GOLD },
	{ at = CFrame.new(0, 0.4, -2), size = Vector3.new(0.25, 0.25, 0.6), color = WHITE },
	{ at = CFrame.new(1.7, 0, 0), size = Vector3.new(2.6, 0.15, 1.3), color = GOLD },
	{ at = CFrame.new(-1.7, 0, 0), size = Vector3.new(2.6, 0.15, 1.3), color = GOLD },
	{ at = CFrame.new(0, 0, 2), size = Vector3.new(0.8, 0.12, 2.2), color = RED },
}

Fire["Ash Phoenix"] = {
	bird = function(fx)
		local pieces = table.clone(BIRD)
		local size = (fx.data.size or 2) / 2
		model(fx, pieces, function()
			local flap = math.sin(os.clock() * 16) * 0.6
			for i, side in { [4] = 1, [5] = -1 } do
				local wing = table.clone(BIRD[i])
				wing.at = CFrame.Angles(0, 0, flap * side) * BIRD[i].at
				pieces[i] = wing
			end
			return if fx.part.Parent then fx.part.CFrame else nil, size
		end)
		fx:stream("flame", { on = fx.part, rate = 26, scale = 0.9 * size, dir = -fx.dir, spread = 15 })
		fx:light({ on = fx.part, range = 14 })
		fx:sound("summon", { volume = 0.6, pitch = 1.3 })
	end,
	trodden = function(fx)
		fx:puff("smoke", { amount = 8, dir = UP, spread = 50 })
		fx:sound("vanish", { volume = 0.5 })
	end,
}

-- Tank and support ----------------------------------------------------------------------------------------------------

Fire["Too Hot to Touch"] = {
	heat = function(fx)
		local r = fx.radius
		local colors = { RED, ORANGE, WHITE }
		fx:every(1.67, 3, function(i) -- hotter each time: red, orange, white
			local color = colors[math.min(i, 3)]
			fx:aura({ target = fx.caster, time = 1.67, color = color, edge = color, fill = 0.8 - 0.15 * i, line = 0 })
			fx:ring({ at = Paint.ground(fx.at) + UP * 0.3, from = 1, to = r, time = 0.4, color = color })
			fx:sound("guard_up", { volume = 0.5, pitch = 0.8 + 0.2 * i })
		end)
		fx:stream("flame", { on = fx.part, rate = 14 + r, area = r * 0.8, offset = CFrame.new(0, -2.5, 0) })
	end,
	ash = function(fx)
		fx:puff("smoke", { amount = 6, scale = 0.7 })
		fx:puff("ember", { amount = 6 })
		fx:sound("snap", { volume = 0.5, pitch = 1.3 })
	end,
}

local function leaps(high: number): Look
	return function(fx)
		local from = point(fx.data.from, fx.at)
		hop(fx, from, if typeof(fx.data.at) == "Vector3" then fx.data.at else fx.to, math.max(fx.time, 0.15), 1.6, high)
		fx:sound("dash", { volume = 0.6 })
	end
end

Fire["Pass the Torch"] = {
	torch = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, fill = 0.9, line = 0.2, color = GOLD })
		fx:stream("flame", { on = on, rate = 14, area = 0.8, offset = CFrame.new(0, 2.8, 0) })
		fx:sound("buff", { volume = 0.7 })
	end,
	leapOn = leaps(4),
	strike = leaps(1),
	waiting = function(fx)
		model(fx, { { at = CFrame.new(0, 4, 0), size = Vector3.one, color = GOLD, round = true } }, rides(fx))
		fx:light({ on = fx.part, range = 8 })
	end,
	spray = bang(0.7),
}

-- Controller and trickster --------------------------------------------------------------------------------------------

Fire["One Way Out"] = {
	ring = function(fx)
		local r, floor, amount = fx.radius, Paint.ground(fx.at), 22
		local posts = {}
		for i = 1, amount do
			local part = Kit.part("Wall")
			part.Color, part.Material = if i % 2 == 0 then ORANGE else GOLD, Enum.Material.Neon
			posts[i] = part
		end
		fx:each(nil, function(_, _, age)
			local open = fx.data.goal
			for i, part in posts do
				local out = round(i, amount, 1)
				local gap = typeof(open) == "Vector3" and out:Dot(open) > math.cos(math.rad(29))
				local tall = if gap then 0.3 else (6 + math.sin(age * 9 + i * 1.7) * 1.5) * math.min(1, age * 5)
				part.Size = Vector3.new(r * 0.24, math.max(0.1, tall), 0.8)
				part.Transparency = if gap then 0.8 else 0.35
				part.CFrame = CFrame.lookAlong(floor + out * r + UP * tall / 2, out)
			end
			return nil
		end, function()
			for _, part in posts do
				part:Destroy()
			end
		end)
		for i = 1, 8 do
			flame(fx, floor + round(i, 8, r * 1.04), 1.8)
		end
		fx:light({ on = fx.part, range = 24 })
		fx:sound("trap_set")
		fx:hum(nil, 0.5)
	end,
}

Fire["Hot Coal"] = {
	coal = ball(1.4, ORANGE),
	coalOn = function(fx)
		-- blinks faster and faster until it blows
		local parts: { Part }
		parts = model(
			fx,
			{ { at = CFrame.new(0, 3.6, 0), size = Vector3.one * 1.5, color = ORANGE, round = true } },
			function()
				return if fx.part.Parent then fx.part.CFrame else nil, 1
			end
		)
		fx:each(nil, function(_, _, age)
			parts[1].Color = if math.sin(age * age * 6) > 0 then WHITE else RED
			return nil
		end)
		fx:stream("ember", { on = fx.part, rate = 14, offset = CFrame.new(0, 3.6, 0) })
		fx:sound("trap_set", { volume = 0.7 })
	end,
	coalLies = function(fx)
		model(fx, { { at = CFrame.new(0, 0.6, 0), size = Vector3.one * 1.4, color = ORANGE, round = true } }, rides(fx))
		fx:ring({ from = 0.5, to = math.max(3, fx.radius), time = 0.4 })
		fx:stream("ember", { rate = 8 })
	end,
	coalKept = function(fx)
		model(fx, { { at = CFrame.new(), size = Vector3.one * 1.2, color = WHITE, round = true } }, function()
			return hand(fx), 1
		end)
		fx:sound("buff", { volume = 0.7 })
	end,
	fountain = bang(0.9),
}

-- Summoner ------------------------------------------------------------------------------------------------------------

Fire["Cinderlings"] = {
	sow = function(fx)
		local to = point(fx.data.at, fx.at)
		for i = 1, 4 do
			hop(fx, fx:hand(), to + round(i, 4, 3), math.max(fx.time, 0.2), 0.8, 5)
		end
	end,
	cinder = function(fx)
		local pieces: { Piece } = {
			{ at = CFrame.new(0, 0, 0), size = Vector3.new(1.2, 1.1, 1.2), color = COAL, dull = true },
			{ at = CFrame.new(0, 0.6, 0), size = Vector3.new(0.9, 0.4, 0.9), color = ORANGE },
			{ at = CFrame.new(0.28, 0.1, -0.6), size = Vector3.new(0.22, 0.3, 0.15), color = GOLD },
			{ at = CFrame.new(-0.28, 0.1, -0.6), size = Vector3.new(0.22, 0.3, 0.15), color = GOLD },
			{ at = CFrame.new(0.35, -0.8, 0), size = Vector3.new(0.3, 0.6, 0.35), color = COAL, dull = true },
			{ at = CFrame.new(-0.35, -0.8, 0), size = Vector3.new(0.3, 0.6, 0.35), color = COAL, dull = true },
		}
		local seed = math.random() * 6
		model(fx, pieces, function()
			local bounce = math.abs(math.sin(os.clock() * 9 + seed)) * 0.6
			return if fx.part.Parent then fx.part.CFrame * CFrame.new(0, bounce, 0) else nil, 1
		end)
		fx:stream("flame", { on = fx.part, rate = 7, scale = 0.5, offset = CFrame.new(0, 0.8, 0) })
		fx:onEnd(function()
			fx:puff("smoke", { amount = 4, scale = 0.6 })
		end)
	end,
	hop = function(fx)
		fx:puff("ember", { amount = 5 })
	end,
	fountain = bang(1),
}

-- Counter and mover ---------------------------------------------------------------------------------------------------

local function stamp(fx: Fx)
	local floor = Paint.ground(fx.at)
	fx:ring({ at = floor + UP * 0.3, from = 1, to = fx.radius, time = 0.25, color = WHITE })
	fx:puff("smoke", { at = floor + UP, amount = 10, dir = UP, spread = 80, color = WHITE })
	fx:shake(0.2, fx.at)
	fx:sound("stomp")
end

Fire["Short Fuse"] = {
	fuse = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = GOLD, edge = WHITE, fill = 0.75, line = 0, pulse = 6 })
		fx:stream("streak", { on = on, rate = 30, area = 0.5, offset = CFrame.new(0, 3, 0), color = GOLD })
		fx:sound("guard_up", { volume = 0.8, pitch = 1.3 })
	end,
	hiss = function(fx)
		local from, to = point(fx.data.from, fx.at), point(fx.data.at, fx.to)
		hop(fx, from, to, 0.4, 0.8, 0)
		fx:sound("trap_set", { volume = 0.7, pitch = 1.5 })
	end,
	crack = bang(1),
	stamp = stamp,
}

Fire["Kettle Kick"] = {
	stamp = function(fx)
		stamp(fx)
		fx:puff(
			"smoke",
			{ at = Paint.ground(fx.at), amount = 16, dir = UP, spread = 25, speed = { 20, 45 }, color = WHITE }
		)
	end,
	meteor = bang(1.6),
	ignite = function(fx)
		-- where the kick lands, and the comet round the body
		local floor = Paint.ground(fx.at)
		fx:flat("markCrack", { at = floor + UP * 0.1, size = 14, time = fx.time, color = ORANGE })
		fx:ring({ at = floor + UP * 0.3, from = 14, to = 2, time = math.max(fx.time, 0.1), color = ORANGE })
		fx:stream("flame", { on = fx.caster, rate = 60, area = 1.5, scale = 2, time = fx.time, dir = UP, spread = 10 })
		fx:sound("dash")
	end,
}

for _, looks in Fire do
	for look, draw in COMMON do
		looks[look] = looks[look] or draw
	end
end

return Fire
