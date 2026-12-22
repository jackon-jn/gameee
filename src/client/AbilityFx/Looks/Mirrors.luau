--!strict
-- How each Mirrors ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- A mirror is a real thing: a thin pane that shows the sky, in a worn bronze frame, dull wood behind. What it does to
-- light is a glint and a thin line; when it goes, it goes in clean shards.
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Mirrors: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local WHITE = Color3.fromHex("6fc0ff") -- tinted: pure white vanishes in daylight
local PANE = Color3.fromHex("86c8f7")
local GLASS = Color3.fromHex("55a9ec") -- lit from within; the golden sun turns anything paler to cream
local BRONZE = Color3.fromHex("c08a2c")
local WOOD = Color3.fromHex("3d2d28")
local SUN = Color3.fromHex("ffc94a")
local NIGHT = Color3.fromHex("22304f")
local JADE = Color3.fromHex("4fd39a")

-- Shared pieces -------------------------------------------------------------------------------------------------------------

-- A star of light on glass, gone at once.
local function glint(fx: Fx, at: Vector3, size: number, color: Color3?)
	fx:flat("glint", {
		at = at,
		face = true,
		size = size,
		from = 0.2,
		time = 0.26,
		fadeIn = 0.04,
		fadeOut = 0.18,
		turn = math.random(-14, 14),
		color = color or WHITE,
		glow = 3,
		alpha = 0,
	})
end

local function shards(fx: Fx, at: Vector3, amount: number, dir: Vector3?, size: number?)
	fx:shatter({
		at = at,
		amount = amount,
		size = size or 0.75,
		speed = 15,
		color = PANE,
		material = M.Glass,
		alpha = 0.15,
		dir = dir,
		time = 0.75,
	})
	fx:puff("star", { at = at, amount = math.ceil(amount / 2), scale = 0.8, color = WHITE })
end

-- A framed pane that rides `on`; its face looks along `cf`. Pale and clear from both sides, with two slanted bars of glare.
local function pane(fx: Fx, on: BasePart, cf: CFrame, w: number, h: number, time: number?, frame: Color3?)
	local bar = math.clamp(w * 0.055, 0.12, 0.4)
	local function piece(at: CFrame, size: Vector3, color: Color3, material: Enum.Material, alpha: number?)
		fx:solid({
			on = on,
			cf = cf * at,
			size = size,
			color = color,
			material = material,
			alpha = alpha,
			rise = 0.14,
			time = time,
		})
	end
	piece(CFrame.new(), Vector3.new(w, h, 0.1), GLASS, M.Neon, 0.8)
	local slant = CFrame.Angles(0, 0, math.rad(-32))
	piece(CFrame.new(-w * 0.12, h * 0.12, 0) * slant, Vector3.new(w * 0.13, h * 0.5, 0.16), WHITE, M.Neon, 0.65)
	piece(CFrame.new(w * 0.14, -h * 0.02, 0) * slant, Vector3.new(w * 0.05, h * 0.42, 0.16), WHITE, M.Neon, 0.65)
	local metal = frame or BRONZE
	for side = -1, 1, 2 do
		piece(CFrame.new(side * w / 2, 0, 0), Vector3.new(bar, h + bar, 0.34), metal, M.SmoothPlastic)
		piece(CFrame.new(0, side * h / 2, 0), Vector3.new(w + bar, bar, 0.34), metal, M.SmoothPlastic)
	end
end

-- A round polished mirror in a bronze rim. `cf` is a column's: its face looks along the Y axis.
local function disc(fx: Fx, on: BasePart, cf: CFrame, wide: number)
	for i, part in { { wide * 1.25, 0.16 }, { wide, 0.24 } } do
		fx:solid({
			on = on,
			cf = cf,
			column = true,
			size = Vector3.new(part[1], part[2], part[1]),
			color = if i == 1 then BRONZE else GLASS,
			material = if i == 1 then M.Metal else M.Neon,
			alpha = if i == 1 then 0 else 0.15,
			rise = 0.08,
		})
	end
	-- The slanted glare that makes it glass and not a coin.
	fx:solid({
		on = on,
		cf = cf * CFrame.Angles(0, math.rad(35), 0),
		size = Vector3.new(wide * 0.16, 0.3, wide * 0.74),
		color = Color3.fromHex("d9f1ff"),
		material = M.Neon,
		rise = 0.08,
	})
end

-- Two thin streaks that slide over the face of a pane, the way light does on glass.
local function sheen(fx: Fx, at: Vector3, dir: Vector3, w: number, h: number)
	local right = dir:Cross(UP)
	if right.Magnitude < 0.1 then
		return
	end
	right = right.Unit
	for i, wide in { 0.5, 0.18 } do
		fx:ribbon(function(k)
			local x = (k * 1.2 - 0.6) * w
			return at + dir * 0.25 + right * (x + (i - 1) * 0.9) + UP * (k - 0.5) * h * 0.9
		end, { time = 0.28, width = wide, life = 0.12, color = WHITE, tail = PANE, core = false })
	end
end

local function sizeOf(fx: Fx): Vector3
	return if typeof(fx.data.size) == "Vector3" then fx.data.size else Vector3.new(4, 6.5, 0.8)
end

-- The look of every standing mirror: unfolds, catches the light now and then, breaks clean.
local function standing(fx: Fx, tilt: number?, quiet: boolean?)
	local size = sizeOf(fx)
	local middle = fx.at + UP * size.Y / 2
	pane(fx, fx.part, CFrame.Angles(math.rad(tilt or 0), 0, 0), size.X, size.Y)
	sheen(fx, middle, fx.dir, size.X, size.Y)
	if not quiet then
		fx:sound("glass_small", { at = middle, volume = 0.45, pitch = 0.95 + math.random() * 0.15 })
	end
	fx:every(1.7, nil, function(i)
		if fx.alive and i > 1 then
			sheen(fx, middle, fx.dir, size.X, size.Y)
		end
	end)
	fx:onEnd(function(how)
		if how == "break" then
			shards(fx, middle, 16, fx.dir * 0.4, 1.1)
			glint(fx, middle, 6)
			fx:voice("hit", { at = middle, volume = 0.8 })
		elseif how == nil then
			shards(fx, middle, 5, nil, 0.45)
		end
	end)
end

-- The hand mirror every cast begins with: a wink of light in the palm.
local function wink(fx: Fx, size: number?, side: number?)
	glint(fx, fx:hand(side), size or 2.6)
	fx:voice("cast", { volume = 0.6 })
end

-- A thin straight ray of light with a bright landing.
local function ray(fx: Fx, a: Vector3, b: Vector3, width: number, time: number, color: Color3?)
	fx:beam(a, b, { width = width, time = time, color = color or PANE, taper = false, grow = 0.05, flow = 3 })
	glint(fx, b, width * 5, color)
end

local function cut(fx: Fx, at: Vector3, power: number)
	glint(fx, at, 3 + power * 2)
	fx:puff("streak", { at = at, amount = 5 + 4 * power, scale = 0.6 + 0.2 * power, color = WHITE })
	shards(fx, at, math.ceil(3 + 3 * power), nil, 0.5)
end

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

local function from(fx: Fx): Vector3
	return if typeof(fx.data.from) == "Vector3" then fx.data.from else fx.at
end

-- Looks many abilities share: a plain pane, a shot turned by one, light in the eyes.
local function common(own: { [string]: (Fx) -> () }): { [string]: (Fx) -> () }
	own.pane = own.pane or function(fx: Fx)
		standing(fx)
	end
	own.flash = own.flash
		or function(fx: Fx)
			glint(fx, fx.at, 5)
			fx:ring({ dir = fx.dir, from = 0.4, to = 3, time = 0.24, color = WHITE, thick = 0.1 })
			fx:puff("star", { amount = 6, scale = 0.9, color = WHITE })
			fx:sound("chime_soft", { volume = 0.5, pitch = 1.3 })
		end
	own.hit = own.hit or function(fx: Fx)
		cut(fx, fx.at, 0.5)
		fx:voice("hit", { volume = 0.5 })
	end
	return own
end

-- 1 Skipping Glint ----------------------------------------------------------------------------------------------------------

Mirrors["Skipping Glint"] = common({
	cast = function(fx)
		wink(fx, 2)
	end,
	-- A coin of light on its edge. Each bounce adds a ring to it.
	glint = function(fx)
		fx:flat("ringThin", { on = fx.part, face = true, size = 6.5, spin = 900, color = SUN, glow = 3, from = 1 })
		fx:flat("glint", { on = fx.part, face = true, size = 8, spin = 200, color = WHITE, glow = 3, from = 1 })
		local part, last = fx.part, fx.part.Position
		local side = fx.dir:Cross(UP)
		for i = -1, 1, 2 do
			local age = 0
			fx:ribbon(function(k)
				age = k * 6
				if part.Parent then
					last = part.Position
				end
				-- Skips: three low hops a second, like a stone on water.
				return last + UP * math.abs(math.sin(age * 9)) * 0.5 + side * i * 0.35
			end, { time = 6, width = 2, life = 0.55, color = SUN, tail = PANE, core = i == 1 })
		end
		-- Hoops of light hang where it skipped, like rings on a pond stood on edge.
		fx:every(0.12, nil, function(i)
			if fx.alive then
				fx:flat("ringThin", {
					at = part.Position,
					dir = fx.dir,
					double = true,
					size = 8,
					time = 0.7,
					color = if i % 2 == 0 then WHITE else SUN,
					glow = 2,
				})
			end
		end)
	end,
	turn = function(fx)
		glint(fx, fx.at, 6, SUN)
		fx:ring({ dir = fx.dir, from = 0.4, to = 4, time = 0.25, color = SUN, thick = 0.1 })
		fx:sound("chime_soft", { pitch = 1.5, volume = 0.8 })
	end,
	hit = function(fx)
		cut(fx, fx.at, 1.4)
		glint(fx, fx.at, 9, SUN)
		fx:ring({ dir = fx.dir, from = 0.6, to = 6, time = 0.3, color = SUN, thick = 0.1 })
		fx:voice("hit", { volume = 0.7, pitch = 1.15 })
	end,
	glintEnd = function(fx)
		glint(fx, fx.at, 3, SUN)
	end,
})

-- 2 Standing Glass ----------------------------------------------------------------------------------------------------------

Mirrors["Standing Glass"] = common({
	cast = function(fx)
		fx:voice("cast", { volume = 0.7, pitch = 0.85 })
		for i = -1, 1, 2 do
			local hand = fx:hand(i)
			fx:ribbon(function(k)
				return hand + UP * k * 5
			end, { time = 0.24, width = 0.3, life = 0.2, color = WHITE })
		end
	end,
	standing = function(fx)
		local size = sizeOf(fx)
		standing(fx)
		-- A cross of thin bars and a round boss on top make it a great hall mirror, not a sheet.
		local top = CFrame.new(0, size.Y / 2 + 0.5, 0)
		fx:solid({ on = fx.part, cf = top, round = true, size = Vector3.one * 1.5, color = BRONZE, material = M.Metal })
		fx:solid({
			on = fx.part,
			cf = top * CFrame.new(0, 0, -0.4),
			round = true,
			size = Vector3.one * 0.9,
			color = PANE,
			material = M.Glass,
		})
		for i = -1, 1, 2 do
			fx:solid({
				on = fx.part,
				cf = CFrame.new(i * (size.X / 2 + 0.1), 0, 0.05),
				column = true,
				size = Vector3.new(0.7, size.Y + 0.8, 0.7),
				color = BRONZE,
				material = M.Metal,
			})
			fx:puff("dust", { at = fx.at + fx.dir:Cross(UP) * i * size.X * 0.45, amount = 4, color = PANE })
		end
		fx:shake(0.15, fx.at)
		fx:sound("stomp", { volume = 0.5, at = fx.at })
	end,
})

-- 3 Through the Glass -------------------------------------------------------------------------------------------------------

Mirrors["Through the Glass"] = common({
	cast = function(fx)
		fx:voice("cast", { volume = 0.6, pitch = 1.2 })
	end,
	door = function(fx)
		standing(fx, 0, true)
		local size = sizeOf(fx)
		local middle = fx.at + UP * size.Y / 2
		glint(fx, middle, 7)
	end,
	step = function(fx)
		local a = from(fx)
		shards(fx, a, 6, nil, 0.5)
		shards(fx, fx.at, 9, fx.dir * 0.8, 0.6)
		fx:ribbon(function(k)
			return a:Lerp(fx.at, k)
		end, { time = 0.09, width = 0.5, life = 0.18, color = WHITE })
		fx:sound("appear", { volume = 0.7, pitch = 1.2 })
	end,
})

-- 4 Round the Corner --------------------------------------------------------------------------------------------------------

Mirrors["Round the Corner"] = common({
	ready = function(fx)
		local hand = from(fx)
		-- The near pane takes the arm, the far one glows before the fist leaves it.
		fx:flat(
			"ringDouble",
			{ at = hand, dir = fx.dir, double = true, size = 5, from = 0.2, time = 0.4, color = WHITE }
		)
		glint(fx, hand, 3)
		fx:gather({ at = fx.at, radius = 3.5, time = 0.16, color = WHITE })
		fx:light({ at = fx.at, range = 12 })
		fx:voice("cast", { volume = 0.5 })
	end,
	fist = function(fx)
		local a, b = from(fx), fx.to
		local way = (b - a).Unit
		local fist = CFrame.lookAlong(a, way)
		-- Glass knuckles: a block of a fist with four round knuckles, driven through on a glass arm.
		local driver = Instance.new("Part")
		driver.Anchored, driver.CanCollide, driver.CanQuery, driver.Transparency = true, false, false, 1
		driver.Size, driver.CFrame, driver.Parent = Vector3.one, fist, fx.part
		local function glass(offset: CFrame, block: Vector3, ball: boolean?)
			local part = fx:solid({
				on = driver,
				cf = CFrame.new(offset.Position * 1.6) * offset.Rotation,
				size = block * 1.6,
				round = ball,
				color = PANE,
				material = M.Glass,
				alpha = 0.05,
				rise = 0.02,
				sink = 0.12,
				time = 0.55,
			})
			if part then
				part.Reflectance = 0.3
			end
		end
		glass(CFrame.new(0, 0, 0.3), Vector3.new(2.3, 2, 1.7))
		for i = -1.5, 1.5 do
			glass(CFrame.new(i * 0.58, 0.35, -0.65), Vector3.one * 0.95, true)
			glass(CFrame.new(i * 0.58, -0.45, -0.5), Vector3.one * 0.8, true)
		end
		glass(CFrame.new(1.2, -0.3, 0), Vector3.one * 0.95, true)
		glass(CFrame.new(0, 0, 2.6), Vector3.new(1.4, 1.4, 3.4))
		local reach = (b - a).Magnitude
		fx:each(0.12, function(k)
			driver.CFrame = fist + way * reach * (1 - (1 - k) ^ 3)
			return nil
		end)
		fx:after(0.07, function()
			cut(fx, b - way * 3, 1.2)
			fx:ring({ at = b - way * 3, dir = way, from = 0.6, to = 5, time = 0.24, color = WHITE, thick = 0.12 })
			fx:voice("hit")
			fx:shake(0.18, b)
			fx:freeze(0.05)
		end)
	end,
	hit = function() end,
})

-- 5 Ground Flash ------------------------------------------------------------------------------------------------------------

Mirrors["Ground Flash"] = common({
	cast = function(fx)
		wink(fx, 5)
	end,
	stripe = function(fx)
		local a = from(fx)
		local over = fx.data.over
		-- The stripe first crawls over the floor, then jumps up into the eyes.
		local foot = Paint.ground(fx.at:Lerp(a, 0.18)) + UP * 0.15
		local start = Paint.ground(a) + UP * 0.15
		glint(fx, a, 3.4)
		fx:ribbon(function(k)
			return start:Lerp(foot, k)
		end, { time = 0.09, width = 3, life = 0.45, flat = UP, color = SUN, tail = PANE })
		if typeof(over) == "Vector3" then
			ray(fx, a, over, 1.7, 0.34, SUN)
			ray(fx, over, fx.at, 1.7, 0.38, SUN)
		else
			fx:after(0.07, function()
				ray(fx, foot, fx.at, 1.7, 0.4, SUN)
			end)
		end
		fx:voice("cast", { volume = 0.7, pitch = 1.25 })
	end,
	dazzle = function(fx)
		local head = function(): Vector3?
			local at = Paint.where(fx.target)
			return if at then at + UP * 1.7 else nil
		end
		local function star(size: number)
			local at = head()
			if at then
				glint(fx, at, size, SUN)
			end
		end
		star(18)
		fx:flat("eye", {
			at = (head() or fx.at) + UP * 2.6,
			face = true,
			size = 7,
			from = 1.4,
			time = 0.6,
			color = SUN,
			glow = 2.4,
		})
		fx:every(0.22, 8, function(i)
			star(11 - i * 0.6)
		end)
		local at = head()
		if at then
			fx:puff("star", { at = at, amount = 9, scale = 1, color = SUN })
			fx:light({ at = at, range = 14, color = SUN })
		end
		if fx.target == game:GetService("Players").LocalPlayer.Character then
			fx:tint(WHITE, 0.6)
		end
		fx:sound("chime_soft", { volume = 0.6, pitch = 1.4 })
	end,
})

-- 6 Heart Guard -------------------------------------------------------------------------------------------------------------

-- Four round plates, front, back, left and right, slowly turning with a wide gap to the body.
Mirrors["Heart Guard"] = common({
	cast = function(fx)
		wink(fx, 3, 0)
	end,
	plates = function(fx)
		local on = fx.target or fx.caster
		local hub = Instance.new("Part")
		hub.Anchored, hub.CanCollide, hub.CanQuery, hub.Transparency = true, false, false, 1
		hub.Size, hub.Position, hub.Parent = Vector3.one, fx.at, fx.part
		fx:each(nil, function(_, _, age)
			local at = Paint.where(on)
			if at then
				hub.CFrame = CFrame.new(at + UP * 0.3) * CFrame.Angles(0, age * 0.7 + 0.8, 0)
			end
			return nil
		end)
		for i = 1, 4 do
			local cf = CFrame.Angles(0, math.rad(90 * i), 0)
				* CFrame.new(0, 0, -4.2)
				* CFrame.Angles(math.rad(90), 0, 0)
			disc(fx, hub, cf, 2.3)
			fx:after(0.07 * i, function()
				glint(fx, (hub.CFrame * cf).Position, 4)
			end)
		end
		fx:sound("guard_up", { volume = 0.7, pitch = 1.15 })
		fx:onEnd(function()
			shards(fx, hub.Position, 8, nil, 0.45)
		end)
	end,
	plate = function(fx)
		local at = Paint.where(fx.target) or fx.at
		local way = (from(fx) - at) * Vector3.new(1, 0, 1)
		local spot = at + (if way.Magnitude > 0.1 then way.Unit else fx.dir) * 4.4
		glint(fx, spot, 9)
		shards(fx, spot, 8, way.Magnitude > 0.1 and way.Unit or nil, 0.5)
		fx:sound("guard_hit", { volume = 0.7, pitch = 1.2 })
	end,
})

-- 7 Show It Itself ----------------------------------------------------------------------------------------------------------

Mirrors["Show It Itself"] = common({
	handmirror = function(fx)
		local root = fx.part
		local cf = CFrame.new(0, 0.5, -3)
		disc(fx, root, cf * CFrame.Angles(math.rad(90), 0, 0), 2.7)
		fx:solid({
			on = root,
			cf = cf * CFrame.new(0, -2.2, 0.1),
			column = true,
			size = Vector3.new(0.4, 1.7, 0.4),
			color = BRONZE,
			material = M.Metal,
			rise = 0.05,
		})
		-- Two eyes look back out of it for a moment: whoever strikes sees them.
		fx:after(0.05, function()
			local at = (root.CFrame * cf).Position + fx.dir * 0.3
			for i = -1, 1, 2 do
				fx:flat("eye", {
					at = at + fx.dir:Cross(UP) * i * 0.62 + UP * 0.15,
					dir = fx.dir,
					double = true,
					size = 1.1,
					time = 0.45,
					color = NIGHT,
					glow = 1,
				})
			end
			glint(fx, at + UP, 4)
			fx:ring({ at = at, dir = fx.dir, from = 1.4, to = 3.4, time = 0.25, color = WHITE, thick = 0.08 })
		end)
		fx:sound("guard_up", { volume = 0.6, pitch = 1.3 })
		fx:onEnd(function(how)
			if how then
				shards(fx, (root.CFrame * cf).Position, 10, fx.dir, 0.5)
			end
		end)
	end,
	-- Caught by their own look: a grey still copy stands over them until it cracks.
	froze = function(fx)
		cut(fx, fx.at, 1.3)
		fx:ghost({ of = fx.target, time = 0.8, color = PANE, alpha = 0.2, grow = 1.06, real = true, material = M.Glass })
		fx:aura({ target = fx.target, time = 0.8, color = PANE, edge = WHITE, fill = 0.35 })
		fx:after(0.8, function()
			shards(fx, fx.at, 9)
		end)
		fx:sound("counter", { volume = 0.8 })
		fx:shake(0.2, fx.at)
	end,
})

-- 8 Cracked Luck ------------------------------------------------------------------------------------------------------------

Mirrors["Cracked Luck"] = common({
	cast = function(fx)
		local hand = fx:hand(0)
		pane(fx, fx.part, CFrame.new(0, 1, -3), 3.4, 3.4, 0.45)
		fx:after(0.4, function()
			shards(fx, hand, 10, UP * 0.4, 0.5)
			fx:sound("glass_small", { volume = 0.9 })
		end)
	end,
	crack = function(fx)
		cut(fx, fx.at, 0.9)
		fx:flat("markCrack", { at = fx.at, face = true, size = 14, from = 0.6, time = 0.6, color = WHITE, glow = 2 })
		fx:voice("hit", { volume = 0.8 })
	end,
	-- Seven shards go round the unlucky one; each misfortune costs some of them.
	luck = function(fx)
		local target = fx.target
		local age0 = os.clock()
		for i = 1, 7 do
			local part = fx:solid({
				at = fx.at,
				size = Vector3.new(0.16, 2.8 + (i % 3) * 0.7, 1.2),
				color = GLASS,
				material = M.Neon,
				alpha = 0.1,
				time = fx.time,
				rise = 0.2,
			})
			if part then
				fx:each(fx.time, function()
					local at = Paint.where(target)
					if at and part.Parent then
						local t = os.clock() - age0
						local spot = at + round(i, 7, 3.8, t * 1.7) + UP * (0.5 + math.sin(t * 2 + i) * 0.8)
						part.CFrame = CFrame.lookAt(spot, at) * CFrame.Angles(0.3, 0, math.rad(20 + i * 9))
					end
					return nil
				end)
			end
		end
		fx:every(1, math.floor(fx.time), function(i)
			local at = Paint.where(target)
			if at then
				glint(fx, at + round(i * 3, 7, 3.8) + UP, 4)
			end
		end)
	end,
	unlucky = function(fx)
		cut(fx, fx.at, 0.8)
		fx:ring({ at = fx.at, from = 5, to = 0.5, time = 0.25, color = fx.c.accent, thick = 0.3 })
		fx:sound("glass_small", { volume = 0.8, pitch = 0.8 })
	end,
})

-- 9 Springing Pane ----------------------------------------------------------------------------------------------------------

Mirrors["Springing Pane"] = common({
	spring = function(fx)
		standing(fx, -35)
		local size = sizeOf(fx)
		for i = 0, 1 do
			fx:after(0.05 + i * 0.07, function()
				fx:ring({
					at = fx.at + UP * size.Y / 2,
					dir = (fx.dir + UP * 0.6).Unit,
					from = 0.6,
					to = 3.4 + i,
					time = 0.24,
					color = WHITE,
					thick = 0.12,
				})
			end)
		end
	end,
	leap = function(fx)
		fx:rush({ time = 0.36, color = PANE, ghosts = 1, width = 1.1 })
		fx:sound("leap", { volume = 0.8, pitch = 1.15 })
	end,
	kick = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.2
		glint(fx, fx.at, 5)
		fx:ring({ at = floor, from = 1, to = fx.radius * 1.3, time = 0.26, color = WHITE, thick = 0.15 })
		shards(fx, fx.at, 8, fx.dir * 0.6)
		fx:sound("land", { volume = 0.8 })
		fx:shake(0.18, fx.at)
	end,
	kickBig = function(fx)
		local floor = Paint.ground(fx.at) + UP * 0.2
		glint(fx, fx.at, 9)
		for i = 1, 2 do
			fx:ring({ at = floor, from = 1, to = fx.radius * (1 + i * 0.5), time = 0.2 + i * 0.1, color = WHITE })
		end
		-- The ground itself breaks like a pane for a moment.
		fx:flat("markCrack", { at = floor, size = fx.radius * 2.6, from = 0.5, time = 0.9, color = WHITE, glow = 2.2 })
		shards(fx, fx.at, 18, UP * 0.4, 1)
		fx:voice("big", { volume = 0.8 })
		fx:shake(0.35, fx.at)
		fx:freeze(0.06)
	end,
})

-- 10 Gathered Sun -----------------------------------------------------------------------------------------------------------

Mirrors["Gathered Sun"] = common({
	cast = function(fx)
		for i = -1, 1, 2 do
			glint(fx, fx:hand(i) + UP, 1.8, SUN)
		end
		fx:voice("cast", { volume = 0.8, pitch = 0.8 })
	end,
	rays = function(fx)
		local spot = Paint.ground(fx.at) + UP * 0.4
		local list: { Vector3 } = if type(fx.data.from) == "table" then fx.data.from else {}
		local function send(a: Vector3 | (() -> Vector3?), width: number)
			fx:beam(
				a,
				spot,
				{ width = width, time = fx.time, color = SUN, taper = false, grow = 0.25, flow = 4, alpha = 0.25 }
			)
		end
		send(function()
			return fx:hand(0)
		end, 0.5)
		for i, at in list do
			fx:after(i * 0.06, function()
				glint(fx, at, 6, SUN)
				send(at, 0.9)
			end)
		end
		fx:ring({ at = spot, from = 9, to = 1.2, time = 0.4, color = SUN, thick = 0.12 })
		fx:sound("ready", { at = spot, volume = 0.6, pitch = 1.2 })
	end,
	-- The spot itself: a white-hot coin on the floor, the ring of a burning glass closing on it.
	sunspot = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.12
		fx:flat("glow", { at = floor, size = r * 2.6, color = SUN, glow = 1.3, alpha = 0.45 })
		fx:flat("ringDouble", { at = floor + UP * 0.05, size = r * 2, spin = 70, color = SUN, glow = 2.4 })
		fx:flat("markScorch", { at = floor - UP * 0.04, size = r * 1.7, color = WOOD, glow = 0.5, fadeOut = 0.9 })
		fx:flat("figureSun", { at = floor + UP * 0.1, size = r * 0.95, spin = -40, color = WHITE, glow = 3, alpha = 0 })
		fx:every(0.3, nil, function(i)
			if fx.alive then
				fx:ring({ at = floor, from = r * 1.1, to = r * 0.2, time = 0.28, color = SUN, thick = 0.1 })
				if i % 2 == 0 then
					fx:puff("streak", { at = floor, amount = 5, dir = UP, spread = 35, color = SUN, scale = 0.8 })
				end
			end
		end)
		fx:stream("mote", { rate = 16, area = r * 0.5, dir = UP, speed = { 5, 12 }, color = SUN })
		fx:light({ on = fx.part, range = 18, color = SUN })
		fx:hum(nil, 0.5)
	end,
	hit = function(fx)
		glint(fx, fx.at, 2.4, SUN)
	end,
})

-- 11 Demon Glass ------------------------------------------------------------------------------------------------------------

Mirrors["Demon Glass"] = common({
	-- A lantern of glass in the fist; its beam walks from left to right.
	sweep = function(fx)
		local reach = fx.radius
		local ahead = CFrame.lookAlong(Vector3.zero, fx.dir)
		local dir = fx.dir
		fx:each(fx.time, function(k)
			dir = (ahead * CFrame.Angles(0, math.rad(45 - 90 * k), 0)).LookVector
			return nil
		end)
		local function eye(): Vector3?
			return fx:hand()
		end
		fx:beam(eye, function()
			return fx:hand() + dir * reach
		end, { width = 6, time = fx.time, color = JADE, taper = false, alpha = 0.75, flow = 0.4 })
		fx:beam(eye, function()
			return fx:hand() + dir * reach
		end, { width = 0.5, time = fx.time, color = WHITE, taper = false, alpha = 0.1 })
		fx:every(0.09, math.floor(fx.time / 0.09), function()
			local floor = Paint.ground(fx:hand() + dir * (10 + math.random() * (reach - 12)))
			fx:puff("mote", { at = floor + UP, amount = 2, scale = 0.8, color = JADE, dir = UP })
		end)
		fx:every(0.3, math.floor(fx.time / 0.3), function()
			glint(fx, fx:hand(), 1, JADE)
		end)
		fx:voice("cast", { volume = 0.7, pitch = 0.75 })
	end,
	unmasked = function(fx)
		cut(fx, fx.at, 0.6)
		fx:aura({ target = fx.target, time = fx.time, color = JADE, edge = WHITE, fill = 0.8, line = 0, pulse = 1 })
		-- An honest eye opens over the head and stays.
		fx:flat("eye", {
			on = fx.target,
			offset = UP * 4.2,
			face = true,
			size = 2.4,
			time = fx.time,
			color = JADE,
			glow = 2.2,
			bob = 0.15,
		})
		fx:sound("denied", { volume = 0.5, at = fx.at })
	end,
	crack = function(fx)
		cut(fx, fx.at, 1.4)
		fx:voice("hit", { at = fx.at })
	end,
})

-- 12 Passed Mercy -----------------------------------------------------------------------------------------------------------

Mirrors["Passed Mercy"] = common({
	cast = function(fx)
		wink(fx, 3, 0)
	end,
	-- A drop of warm light thrown from pane to pane; it swells at each one.
	mercy = function(fx)
		local a, b = from(fx), fx.at
		local size = 0.8 + 0.35 * (tonumber(fx.data.size) or 1)
		local spot = a
		local function path(k: number): Vector3
			spot = a:Lerp(b, k) + UP * math.sin(k * math.pi) * 1.4
			return spot
		end
		fx:ribbon(path, { time = fx.time, width = size * 0.7, life = 0.24, color = fx.c.accent, tail = SUN })
		fx:flat("glow", {
			on = fx.part,
			face = true,
			size = size * 1.8,
			time = fx.time + 0.1,
			color = fx.c.accent,
			glow = 2,
		})
		fx:flat(
			"glint",
			{ on = fx.part, face = true, size = size * 2.2, time = fx.time + 0.1, color = WHITE, glow = 3 }
		)
		fx:each(fx.time + 0.1, function()
			fx.part.Position = spot
			return nil
		end)
		fx:sound("chime_soft", { at = b, volume = 0.6, pitch = 0.9 + 0.15 * (tonumber(fx.data.size) or 1) })
	end,
	soak = function(fx)
		fx:puff("mist", { amount = 4, color = fx.c.accent })
	end,
	mercyHeal = function(fx)
		local at = fx.at
		glint(fx, at + UP, 4, fx.c.accent)
		fx:spiral({
			on = fx.target,
			from = 2.6,
			to = 1,
			up = 5,
			turns = 1.4,
			time = 0.5,
			width = 0.5,
			color = fx.c.accent,
		})
		fx:puff("star", { amount = 8, area = 1.8, dir = UP, color = SUN })
		fx:sound("heal", { volume = 0.7 })
	end,
})

-- 13 Honest Answer ----------------------------------------------------------------------------------------------------------

Mirrors["Honest Answer"] = common({
	-- The tall wall mirror of the tale, asked with a tilt of the head.
	question = function(fx)
		local at = Paint.ground(fx.at)
		fx.part.CFrame = CFrame.lookAlong(at + UP * 4, -fx.dir)
		pane(fx, fx.part, CFrame.new(), 4.4, 7.4, 1.5)
		sheen(fx, at + UP * 4, -fx.dir, 4.4, 7.4)
		fx:flat("figureMask", {
			at = at + UP * 4.4 - fx.dir * 0.3,
			dir = -fx.dir,
			double = true,
			size = 4.4,
			time = 1.4,
			fadeIn = 0.35,
			color = JADE,
			glow = 1.6,
			alpha = 0.05,
		})
		fx:after(1.4, function()
			shards(fx, at + UP * 4, 8, nil, 0.5)
		end)
		fx:sound("bell_low", { volume = 0.5, pitch = 1.2 })
	end,
	answered = function(fx)
		local on = fx.target or fx.caster
		fx:flat("eye", { on = on, offset = UP * 4.6, face = true, size = 3.6, time = 1.2, color = WHITE, glow = 2.4 })
		fx:aura({ target = on, color = PANE, fill = 1, line = 0.35 })
	end,
	strongest = function(fx)
		local on = fx.target
		fx:aura({ target = on, time = fx.time, color = fx.c.accent, edge = SUN, fill = 0.6, line = 0, pulse = 1 })
		fx:flat("ringDouble", {
			on = on,
			offset = UP * 6,
			face = true,
			size = 5,
			time = fx.time,
			spin = 40,
			color = SUN,
			glow = 2.4,
		})
		fx:flat(
			"figureLionFace",
			{ on = on, offset = UP * 6, face = true, size = 4.4, time = fx.time, color = SUN, glow = 2 }
		)
		fx:puff("mist", { amount = 5, color = PANE })
		fx:sound("ready", { volume = 0.6 })
	end,
	weakest = function(fx)
		local on = fx.target
		fx:aura({ target = on, time = fx.time, color = PANE, edge = WHITE, fill = 0.65, line = 0, pulse = 1 })
		fx:flat(
			"ringBroken",
			{ on = on, offset = UP * 6, face = true, size = 5, time = fx.time, spin = -40, glow = 2.4 }
		)
		fx:flat(
			"figureHare",
			{ on = on, offset = UP * 6, face = true, size = 4.2, time = fx.time, color = WHITE, glow = 2 }
		)
		fx:puff("mist", { amount = 5, color = PANE })
	end,
})

-- 14 Grasp the Moon ---------------------------------------------------------------------------------------------------------

Mirrors["Grasp the Moon"] = common({
	cast = function(fx)
		fx:sound("splash_small", { volume = 0.6 })
	end,
	-- Still dark water with a fat moon in it. The moon is what moves.
	moonpool = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.1
		fx:solid({
			cf = CFrame.new(floor),
			column = true,
			size = Vector3.new(r * 2, 0.12, r * 2),
			color = NIGHT,
			material = M.SmoothPlastic,
			alpha = 0.35,
		})
		fx:flat("ringThin", { at = floor + UP * 0.1, size = r * 2.1, color = PANE, glow = 1.8, spin = 8 })
		fx:flat("glow", { at = floor + UP * 0.12, size = r * 1.7, color = SUN, glow = 1.2, alpha = 0.45 })
		fx:flat("moon", { at = floor + UP * 0.16, size = r * 1.05, spin = 6, color = SUN, glow = 1.9, alpha = 0 })
		-- Its light stands over the water, so the pool is found from afar.
		fx:beam(floor, floor + UP * 6.5, { width = r * 1.2, color = SUN, strip = "ray", alpha = 0.5 })
		fx:flat("moon", { at = floor + UP * 6.5, face = true, size = 7.5, color = SUN, glow = 1.9, bob = 0.4 })
		fx:every(1.2, nil, function()
			if fx.alive then
				fx:ring({
					at = floor,
					from = 0.4,
					to = r,
					time = 1,
					color = WHITE,
					thick = 0.14,
					alpha = { 0.4, 0.6, 1 },
				})
			end
		end)
		fx:stream("mote", { rate = 5, area = r * 0.7, color = SUN, dir = UP, speed = { 0.5, 2 } })
		fx:light({ on = fx.part, range = 12, color = SUN })
		fx:sound("trap_set", { volume = 0.5 })
		fx:onEnd(function(how)
			if how then
				fx:puff("drop", { at = floor, amount = 16, dir = UP, spread = 40, scale = 1.2 })
				fx:sound("splash_small")
			end
		end)
	end,
	sink = function(fx)
		local target, floor = fx.target, Paint.ground(fx.at) + UP * 0.2
		fx:aura({ target = target, time = fx.time, color = NIGHT, edge = SUN, fill = 0.35 })
		fx:every(0.2, math.floor(fx.time / 0.2), function(i)
			fx:ring({
				at = floor,
				from = 6,
				to = 0.6,
				time = 0.35,
				color = if i % 2 == 0 then SUN else PANE,
				thick = 0.1,
			})
		end)
		fx:flat("moon", { at = floor, size = 10, from = 1.4, time = fx.time, spin = 200, color = SUN, glow = 1.8 })
	end,
	-- The moon comes up out of the water with them.
	moonrise = function(fx)
		local floor = Paint.ground(fx.at)
		fx:flat("moon", { on = fx.part, face = true, size = 13, from = 0.5, time = 0.9, color = SUN, glow = 2.2 })
		fx:each(0.9, function(k)
			fx.part.Position = floor + UP * (1 + 9 * (1 - (1 - k) ^ 2))
			return nil
		end)
		fx:puff("drop", { at = floor + UP, amount = 26, dir = UP, spread = 30, scale = 1.6 })
		fx:ring({ at = floor + UP * 0.3, from = 1, to = 10, time = 0.35, color = SUN })
		fx:light({ at = floor + UP * 4, range = 20, color = SUN })
		fx:voice("big", { volume = 0.7 })
		fx:shake(0.3, fx.at)
	end,
})

-- 15 Mirror of Deeds --------------------------------------------------------------------------------------------------------

Mirrors["Mirror of Deeds"] = common({
	-- A broad low mirror between horns of bronze; it darkens with what it has seen.
	deeds = function(fx)
		local cf = CFrame.new(0, 0.2, -3.4)
		pane(fx, fx.part, cf, 6, 5)
		for i = -1, 1, 2 do
			for step = 0, 2 do
				fx:solid({
					on = fx.part,
					cf = cf
						* CFrame.new(i * (3.1 + step * 0.45), 1.6 + step * 0.95, 0)
						* CFrame.Angles(0, 0, math.rad(-i * (34 - step * 16))),
					column = true,
					size = Vector3.new(0.62 - step * 0.16, 1.3, 0.62 - step * 0.16),
					color = BRONZE,
					material = M.Metal,
				})
			end
		end
		fx:flat("coin", {
			on = fx.part,
			offset = fx.dir * 3.6 + UP * 0.3,
			dir = fx.dir,
			size = 3.4,
			spin = 30,
			color = PANE,
			glow = 1.8,
			alpha = 0.4,
			double = true,
		})
		fx:sound("guard_up", { volume = 0.8, pitch = 0.8 })
		fx:hum(nil, 0.35)
	end,
	deed = function(fx)
		fx:flat("impactInk", {
			at = fx.at + fx.dir * 0.4,
			dir = fx.dir,
			double = true,
			size = 5,
			time = 0.4,
			color = NIGHT,
			glow = 1,
		})
		fx:ring({ dir = fx.dir, from = 3.5, to = 0.4, time = 0.25, color = WHITE, thick = 0.12 })
		fx:sound("guard_hit", { volume = 0.7 })
	end,
	answer = function(fx)
		for i = -2, 2 do
			local way = CFrame.Angles(0, math.rad(i * 15), 0):VectorToWorldSpace(fx.dir)
			local start = fx.at + way * 3.5 + UP * 0.6
			fx:ribbon(function(k)
				return start + way * k * (fx.radius - 5)
			end, { time = 0.14, width = 1.3, life = 0.24, color = WHITE, tail = PANE })
		end
		glint(fx, fx.at + fx.dir * 4, 7)
		shards(fx, fx.at + fx.dir * 4, 8, fx.dir * 1.5, 0.6)
		fx:sound("counter", { volume = 0.7 })
		fx:shake(0.2, fx.at)
	end,
	-- All of it given back: the whole pane flies out as spears of glass.
	answerBig = function(fx)
		for i = -4, 4 do
			local way = CFrame.Angles(0, math.rad(i * 9), 0):VectorToWorldSpace(fx.dir)
			local start = fx.at + way * 3.5 + UP * (0.6 + (i % 2) * 1.4)
			fx:after(math.abs(i) * 0.012, function()
				fx:ribbon(function(k)
					return start + way * k * (fx.radius - 4)
				end, { time = 0.16, width = 1.7, life = 0.3, color = if i % 2 == 0 then WHITE else fx.c.accent })
			end)
		end
		shards(fx, fx.at + fx.dir * 4, 22, fx.dir * 2.2, 1)
		fx:ring({ at = fx.at + fx.dir * 4, dir = fx.dir, from = 1, to = 10, time = 0.3, color = WHITE })
		fx:light({ at = fx.at + fx.dir * 6, range = 22 })
		fx:voice("big")
		fx:shake(0.45, fx.at)
		if fx.mine then
			fx:impact()
		end
	end,
})

-- 16 Hall of Panes ----------------------------------------------------------------------------------------------------------

Mirrors["Hall of Panes"] = common({
	cast = function(fx)
		fx:voice("cast", { volume = 0.9, pitch = 0.75 })
		fx:spiral({ on = fx.caster, from = 1.5, to = 5, up = 2, turns = 1.5, time = 0.5, width = 0.4, color = WHITE })
	end,
	-- Thin lines of light on the floor join the panes.
	hall = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.06
		fx:flat(
			"circleMirrors",
			{ at = floor + UP * 0.12, size = r * 1.9, spin = 12, time = fx.time, color = PANE, glow = 1, alpha = 0.6 }
		)
		fx:ring({ at = floor, from = 1, to = r, time = 0.5, color = WHITE })
		fx:sound("bell_low", { volume = 0.5, at = fx.at })
		fx:shake(0.25, fx.at)
	end,
	-- One white streak runs from face to face.
	wander = function(fx)
		local a, b = from(fx), fx.to
		fx:ribbon(function(k)
			return a:Lerp(b, k)
		end, { time = 0.13, width = 1.5, life = 0.3, color = WHITE, tail = fx.c.accent })
		glint(fx, a, 5)
		fx:after(0.12, function()
			glint(fx, b, 7)
		end)
		fx:sound("chime_soft", { at = b, volume = 0.4, pitch = 1.2 + math.random() * 0.3 })
	end,
	hit = function(fx)
		glint(fx, fx.at, 3.4)
		fx:puff("streak", { amount = 5, scale = 0.6, color = WHITE })
	end,
})

-- 17 Other Self -------------------------------------------------------------------------------------------------------------

Mirrors["Other Self"] = common({
	pulled = function(fx)
		local at, back = fx.at, (from(fx) - fx.at).Unit
		cut(fx, at, 0.8)
		-- Drawn out of them like thread, toward the pulling hand.
		for i = 1, 4 do
			local side = back:Cross(UP) * (i - 2.5) * 0.8
			fx:ribbon(function(k)
				return at + side + back * k * 12 + UP * math.sin(k * math.pi) * (i % 2 + 0.6)
			end, { time = 0.3, width = 0.4, life = 0.25, color = PANE, tail = fx.c.accent })
		end
		fx:voice("hit", { volume = 0.6 })
	end,
	copy = function(fx)
		fx:light({ on = fx.part, range = 9 })
		fx:sound("summon", { volume = 0.7, pitch = 1.2 })
		fx:onEnd(function()
			shards(fx, fx.part.Position, 20, nil, 1)
			glint(fx, fx.part.Position, 7)
			fx:voice("big", { at = fx.part.Position, volume = 0.6 })
		end)
	end,
	-- The body of the copy: the enemy's own shape in glass, worn the wrong way round.
	other = function(fx)
		local body, target = fx.data.part, fx.target
		if typeof(body) ~= "Instance" or not body:IsA("BasePart") or not target then
			return
		end
		local root = target:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		local drop = body.Size.Y / 2 - 3
		for _, part in target:GetDescendants() do
			if part:IsA("BasePart") and part.Transparency < 0.9 and part.Size.Magnitude < 14 then
				local offset = root.CFrame:ToObjectSpace(part.CFrame)
				-- Mirrored left to right, as a reflection is.
				local cf = CFrame.new(-offset.X, offset.Y - drop, offset.Z) * offset.Rotation
				local glass = fx:solid({
					on = body,
					cf = cf,
					size = part.Size * 1.02,
					color = PANE,
					material = M.Glass,
					alpha = 0.1,
					time = fx.time,
					rise = 0.35,
				})
				if glass then
					glass.Reflectance = 0.35
					body.Destroying:Once(function()
						glass.Transparency = 1
						glass.Size = Vector3.zero
						glass:Destroy()
					end)
				end
			end
		end
		glint(fx, body.Position + UP * 2, 6)
	end,
	copyHit = function(fx)
		local a = from(fx)
		local way = (fx.at - a).Unit
		fx:slash({ at = a, dir = way, radius = 5, arc = 120, tilt = 50, color = PANE, width = 1.2 })
		cut(fx, fx.at, 0.5)
		fx:voice("hit", { volume = 0.4 })
	end,
})

-- 18 Mirror Stance ----------------------------------------------------------------------------------------------------------

Mirrors["Mirror Stance"] = common({
	cast = function(fx)
		fx:slash({
			at = Paint.ground(fx.at) + UP * 0.4,
			dir = fx.dir,
			radius = 5,
			arc = 200,
			tilt = 0,
			width = 0.8,
			color = WHITE,
		})
		fx:voice("cast", { volume = 0.7 })
	end,
	-- The body silvers over; on the shoulders and before the chest hang slim plates that move with it.
	stance = function(fx)
		local on = fx.target or fx.caster
		fx:aura({ target = on, color = PANE, edge = WHITE, fill = 0.88, line = 0.15, pulse = 0.5 })
		local root = on:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			for i = -1, 1, 2 do
				fx:solid({
					on = root,
					cf = CFrame.new(i * 2, 1.1, -0.3) * CFrame.Angles(0, math.rad(-i * 28), math.rad(i * 14)),
					size = Vector3.new(0.12, 1.9, 1.3),
					color = GLASS,
					material = M.Neon,
				})
				fx:solid({
					on = root,
					cf = CFrame.new(i * 1.9, 1.1, -0.27) * CFrame.Angles(0, math.rad(-i * 28), math.rad(i * 14)),
					size = Vector3.new(0.1, 2.15, 1.55),
					color = BRONZE,
					material = M.Metal,
				})
			end
		end
		fx:flat(
			"ringThin",
			{ on = on, offset = UP * -2.8, size = 6, spin = -30, color = WHITE, glow = 1.2, alpha = 0.6 }
		)
		fx:sound("buff", { volume = 0.7, pitch = 1.15 })
		fx:onEnd(function()
			shards(fx, Paint.where(on) or fx.at, 8, nil, 0.5)
		end)
	end,
	second = function(fx)
		local way = (fx.at - from(fx)).Unit
		fx:ghost({ time = 0.2, color = PANE, alpha = 0.5, drift = way * 6 })
		fx:slash({ at = fx.at - way * 3, dir = way, radius = 4, arc = 130, tilt = -50, color = WHITE, width = 0.9 })
		cut(fx, fx.at, 0.5)
		fx:voice("hit", { volume = 0.5, pitch = 1.2 })
	end,
	back = function(fx)
		shards(fx, fx.at, 9, nil, 0.6)
		fx:sound("glass_small", { volume = 0.8, pitch = 0.85 })
	end,
})

-- 19 Endless Jewels ---------------------------------------------------------------------------------------------------------

Mirrors["Endless Jewels"] = common({
	cast = function(fx)
		for i = -1, 1, 2 do
			fx:puff("star", { at = fx:hand(i), amount = 6, dir = UP, spread = 40, color = fx.c.accent })
		end
		fx:voice("cast", { volume = 0.8, pitch = 1.1 })
	end,
	-- Threads of light between the knots, high over the heads.
	net = function(fx)
		local r = fx.radius
		local top = fx.at + UP * 11
		for i = 1, 6 do
			local a, b = top + round(i, 6, r * 0.85, math.pi / 2), top + round(i + 1, 6, r * 0.85, math.pi / 2)
			fx:beam(a, b, { width = 0.22, color = WHITE, sag = 1.4, taper = false, flow = 0.5 })
			if i <= 3 then
				local c = top + round(i + 3, 6, r * 0.85, math.pi / 2)
				fx:beam(a, c, { width = 0.16, color = fx.c.accent, sag = 2.2, taper = false, flow = 0.5 })
			end
		end
		fx:flat(
			"ringThin",
			{ at = Paint.ground(fx.at) + UP * 0.12, size = r * 2, spin = 10, color = PANE, alpha = 0.4 }
		)
		fx:every(0.35, nil, function(i)
			if fx.alive then
				glint(
					fx,
					top + round(i * 5, 13, r * (0.2 + (i % 4) * 0.2)) - UP * 1.2,
					1.8,
					if i % 2 == 0 then fx.c.accent else WHITE
				)
			end
		end)
	end,
	jewel = function(fx)
		for i = 0, 1 do
			local gem = fx:solid({
				on = fx.part,
				cf = CFrame.Angles(math.rad(45), math.rad(45 * i), math.rad(35)),
				size = Vector3.one * 1.35,
				color = if i == 0 then PANE else fx.c.accent,
				material = M.Glass,
				alpha = 0.1,
				spin = 60,
			})
			if gem then
				gem.Reflectance = 0.4
			end
		end
		fx:flat("glint", { on = fx.part, face = true, size = 4.4, spin = 25, color = WHITE, glow = 2.2, alpha = 0.2 })
		fx:onEnd(function(how)
			if how == "break" then
				shards(fx, fx.part.Position, 9)
				fx:voice("hit", { at = fx.part.Position, volume = 0.6 })
			end
		end)
	end,
	netfall = function(fx)
		local floor = Paint.ground(fx.at)
		for i = 1, 9 do
			fx:after(i * 0.025, function()
				local spot = floor + round(i, 9, fx.radius * (0.3 + (i % 3) * 0.25))
				fx:beam(
					spot + UP * 11,
					spot,
					{ width = 0.35, time = 0.25, color = if i % 2 == 0 then fx.c.accent else WHITE }
				)
				glint(fx, spot + UP * 0.5, 3)
			end)
		end
		fx:voice("hit", { volume = 0.8 })
	end,
	echoes = function(fx)
		local a = from(fx)
		fx:beam(a, fx.at + UP * 9.5, { width = 0.4, time = 0.2, color = WHITE })
		for i = 1, 6 do
			glint(fx, fx.at + UP * 11 + round(i, 6, fx.radius * 0.85, math.pi / 2), 4, fx.c.accent)
		end
	end,
	echo = function(fx)
		fx:beam(fx.at + UP * 9, fx.at, { width = 0.4, time = 0.18, color = fx.c.accent })
		glint(fx, fx.at, 3, fx.c.accent)
	end,
})

-- 20 Backward World ---------------------------------------------------------------------------------------------------------

Mirrors["Backward World"] = common({
	cast = function(fx)
		-- The unseen pane the palms lean on shows only where they touch it.
		for i = -1, 1, 2 do
			fx:after(0.2, function()
				fx:ring({
					at = fx:hand(i) + fx.dir * 0.6,
					dir = fx.dir,
					from = 0.2,
					to = 3.2,
					time = 0.35,
					color = WHITE,
					thick = 0.2,
				})
			end)
		end
		fx:voice("cast", { volume = 0.7, pitch = 0.7 })
	end,
	invert = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.1
		fx:flat(
			"ringBroken",
			{ at = floor, size = r * 2, time = fx.time, spin = -120, color = fx.c.accent, glow = 2.2 }
		)
		fx:flat("ringThin", { at = floor, size = r * 1.6, time = fx.time, spin = 160, color = WHITE, glow = 2 })
		-- Thin panes slide in round the edge and lean over the place.
		for i = 1, 8 do
			fx:after(0.12 * i, function()
				local out = round(i, 8, r)
				local at = floor + out + UP * 5
				local side = fx:solid({
					cf = CFrame.lookAt(at, floor + UP * 9),
					size = Vector3.new(r * 0.74, 9, 0.1),
					color = PANE,
					material = M.Glass,
					alpha = 0.3,
					time = fx.time - 0.12 * i + 4,
				})
				if side then
					side.Reflectance = 0.3
				end
				glint(fx, at, 6)
				fx:sound("glass_small", { at = at, volume = 0.3, pitch = 0.8 + i * 0.07 })
			end)
		end
	end,
	-- Inside, things fall upward and the sky lies on the floor.
	backward = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at) + UP * 0.08
		local sky = fx:solid({
			cf = CFrame.new(floor),
			column = true,
			size = Vector3.new(r * 2, 0.1, r * 2),
			color = PANE,
			material = M.Glass,
			alpha = 0.3,
		})
		if sky then
			sky.Reflectance = 0.5
		end
		fx:flat(
			"cloud",
			{ at = floor + UP * 0.12, size = r * 1.5, spin = -14, color = WHITE, glow = 1.3, alpha = 0.55 }
		)
		fx:stream("streak", {
			rate = 14,
			area = r * 0.8,
			dir = UP,
			speed = { 14, 26 },
			color = fx.c.accent,
			offset = CFrame.new(0, -3, 0),
		})
		fx:stream(
			"mote",
			{ rate = 12, area = r * 0.8, dir = UP, speed = { 4, 9 }, color = WHITE, offset = CFrame.new(0, -3, 0) }
		)
		fx:every(0.5, nil, function(i)
			if fx.alive then
				fx:ring({
					at = floor + UP * (i % 4) * 2.2,
					from = r,
					to = r * 0.7,
					time = 0.45,
					color = WHITE,
					thick = 0.08,
				})
			end
		end)
		fx:hum(nil, 0.5)
		fx:tint(PANE, 0.12)
	end,
	wrap = function(fx)
		glint(fx, from(fx), 5, fx.c.accent)
		glint(fx, fx.at, 5)
		fx:ring({ at = fx.at, dir = fx.dir, from = 0.3, to = 2.6, time = 0.22, color = WHITE, thick = 0.1 })
		fx:sound("chime_soft", { volume = 0.5, pitch = 0.8 })
	end,
	-- The right way round again, all at once: every pane breaks inward.
	rightway = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		for i = 1, 8 do
			local out = round(i, 8, r)
			shards(fx, floor + out + UP * 5, 4, -out.Unit * 1.4, 1.2)
		end
		glint(fx, floor + UP * 4, 14)
		fx:ring({ at = floor + UP * 0.3, from = 1, to = r * 1.5, time = 0.35, color = WHITE })
		fx:light({ at = floor + UP * 5, range = 26 })
		fx:voice("big")
		fx:shake(0.55, fx.at)
		if fx.mine then
			fx:impact()
		end
	end,
	hit = function(fx)
		glint(fx, fx.at, 2.2)
	end,
})

return Mirrors
