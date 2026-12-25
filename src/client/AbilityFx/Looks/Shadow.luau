--!strict
-- How each Shadow ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Shadow is soft and dark: ink pools with a violet edge so they read on any ground, slow smoke, and things that move
-- at the edge of sight. Bright only where something bites.
local Players = game:GetService("Players")

local Art = require(script.Parent.Parent.Art)
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Shadow: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local M = Enum.Material
local INK = Color3.fromHex("120b22")
local DUSK = Color3.fromHex("2a1c4e")
local VIOLET = Color3.fromHex("8a63ff")
local PALE = Color3.fromHex("e6dcff")
local ROSE = Color3.fromHex("ff5f8f")
local GOLD = Color3.fromHex("ffc766")

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function quiet() end

local function limb(fx: Fx, name: string): BasePart
	return (fx.caster:FindFirstChild(name) or fx.part) :: BasePart
end

local function facing(fx: Fx): Vector3
	return limb(fx, "HumanoidRootPart").CFrame.LookVector
end

local function polar(angle: number, radius: number, height: number?): Vector3
	return Vector3.new(math.cos(angle) * radius, height or 0, math.sin(angle) * radius)
end

local function flatten(dir: Vector3): Vector3
	local way = dir * Vector3.new(1, 0, 1)
	return if way.Magnitude > 0.05 then way.Unit else Vector3.zAxis
end

-- The turn that points the top of a picture on the ground along `dir`.
local function groundTurn(dir: Vector3): number
	return math.deg(math.atan2(-dir.X, dir.Z))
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

-- A pool of dark on the ground: ink body, soft wide fringe, thin violet rim.
local function pool(fx: Fx, at: Vector3, radius: number, time: number?)
	fx:mark("shadow", { at = at, size = radius * 3, time = time, color = INK, glow = 1, alpha = 0.1 })
	fx:mark(
		"ink",
		{ at = at + UP * 0.03, size = radius * 2.3, time = time, color = INK, glow = 1, alpha = 0, spin = 6 }
	)
	fx:flat("ringThin", {
		at = Paint.ground(at) + UP * 0.16,
		size = radius * 2.2,
		time = time,
		color = VIOLET,
		glow = 1.5,
		alpha = 0.3,
		spin = 14,
	})
end

-- Ink smoke that hangs low.
local function fume(fx: Fx, at: Vector3, amount: number, area: number, scale: number?)
	fx:puff("smoke", { at = at, amount = amount, area = area, scale = scale or 1, color = INK, speed = { 1, 5 } })
	fx:puff("mist", { at = at, amount = math.ceil(amount / 3), area = area, scale = scale or 1, color = DUSK })
end

-- Two pale eyes that look at the camera.
local function eyes(fx: Fx, on: BasePart, up: number, apart: number, size: number, color: Color3?, time: number?)
	for _, side in { -1, 1 } do
		local part = moved(fx, { size = Vector3.one * 0.1, round = true, alpha = 1, time = time }, function()
			local eye = if workspace.CurrentCamera then workspace.CurrentCamera.CFrame else CFrame.new()
			return CFrame.new(on.Position + UP * up + eye.RightVector * side * apart - eye.LookVector * 0.5)
		end)
		if part then
			fx:flat("glow", {
				on = part,
				face = true,
				size = size,
				tall = 0.55,
				time = time,
				color = color or PALE,
				glow = 3,
				alpha = 0,
			})
		end
	end
end

-- A dark figure with a violet edge behind it.
local function dark(fx: Fx, name: string, on: BasePart, size: number, more: any?)
	local options: any = more or {}
	local layers: { { any } } = { { size * 1.09, VIOLET, 1.8, 0.2 }, { size, INK, 1, 0 } }
	for _, layer in layers do
		fx:figure(name, {
			on = on,
			size = layer[1],
			color = layer[2],
			glow = layer[3],
			alpha = layer[4],
			offset = options.offset,
			bob = options.bob,
			time = options.time,
			mirror = options.mirror,
			tall = options.tall,
		})
	end
end

-- A dark hand that comes up out of the ground at a place, holds and sinks.
local function risingHand(fx: Fx, at: Vector3, tall: number, time: number, name: string?)
	local floor = Paint.ground(at)
	local part = moved(fx, { size = Vector3.one * 0.1, round = true, alpha = 1, time = time }, function(age)
		local k = math.min(1, age / 0.16) * math.min(1, math.max(0, time - age) / 0.25)
		return CFrame.new(floor + UP * tall * (k * 0.95 - 0.5))
	end)
	if part then
		dark(fx, name or "reach", part, tall, { time = time })
	end
end

local function bite(fx: Fx)
	fx:strike({ dir = fx.dir, size = if (fx.data.damage or 0) >= 26 then 2 else 1 })
	fx:puff("smoke", { amount = 5, scale = 0.7, color = INK, speed = { 3, 9 } })
end

-- The cast came out of the loose shadow, not out of you.
local function lend(fx: Fx)
	pool(fx, fx.at, 2, 0.6)
	fume(fx, fx.at, 8, 1)
	fx:sound("breath", { at = fx.at, volume = 0.6, pitch = 0.7 })
end

local SHARED: { [string]: (Fx) -> () } = { quiet = quiet, lend = lend, hit = bite }

-- Long Reach ----------------------------------------------------------------------------------------------------------------

Shadow["Long Reach"] = {
	cast = function(fx)
		pool(fx, limb(fx, "Right Arm").Position, 1.4, 0.6)
		fx:voice("cast")
	end,
	-- The arm is laid on the ground piece by piece, so it bends round corners; the hand opens at the front.
	arm = function(fx)
		local part, last = fx.part, fx.part.Position
		fx:every(0.035, 34, function(i)
			local at = part.Position
			local way = at - last
			if way.Magnitude < 0.4 then
				return
			end
			local turn = groundTurn(flatten(way))
			local floor = Paint.ground(at) + UP * 0.09
			local middle = floor:Lerp(Paint.ground(last) + UP * 0.09, 0.5)
			local long = way.Magnitude + 1.4
			last = at
			fx:flat("glow", {
				at = middle,
				size = 2.6,
				tall = long / 2.2,
				turn = turn,
				time = 0.62,
				color = VIOLET,
				alpha = 0.35,
				from = 1,
			})
			fx:flat("cloud", {
				at = middle + UP * 0.03,
				size = 1.7,
				tall = long / 1.4,
				turn = turn,
				time = 0.7,
				color = INK,
				glow = 1,
				alpha = 0,
				from = 1,
			})
			fx:flat("figureHand", {
				at = floor + UP * 0.08,
				size = 4.6,
				turn = turn,
				time = 0.09,
				color = INK,
				glow = 1,
				alpha = 0,
				from = 1,
				fadeIn = 0.01,
				fadeOut = 0.03,
			})
			if i % 3 == 0 then
				fx:puff("smoke", { at = floor + UP * 0.4, amount = 2, scale = 0.6, color = INK, speed = { 0, 2 } })
			end
		end)
	end,
	turn = function(fx)
		pool(fx, fx.at, 1.4, 0.4)
	end,
	grab = function(fx)
		for i = 1, 3 do
			risingHand(fx, fx.at + polar(i * 2.1, 1.5), 3.4, 0.6)
		end
		fx:sound("snap", { at = fx.at, volume = 0.6, pitch = 0.7 })
	end,
	armEnd = function(fx)
		pool(fx, fx.at, 1.6, 0.5)
		fume(fx, fx.at, 5, 1, 0.8)
	end,
}

-- Heel Pin ------------------------------------------------------------------------------------------------------------------

Shadow["Heel Pin"] = {
	cast = function(fx)
		fx:puff("smoke", { at = fx:hand(1), amount = 5, scale = 0.5, color = INK })
		fx:sound("dash", { volume = 0.5 })
	end,
	-- A thin black needle drops, a pale line shows its way.
	needle = function(fx)
		local floor, time = Paint.ground(fx.at), math.max(fx.time, 0.2)
		local tilt = CFrame.Angles(0.22, 0, 0.18)
		fx:beam(floor + UP * 13, floor, { width = 0.25, time = time, color = VIOLET })
		moved(fx, {
			size = Vector3.new(0.34, 6, 0.34),
			color = INK,
			material = M.SmoothPlastic,
			time = time + 0.9,
			rise = 0.01,
		}, function(age)
			local k = math.min(1, age / time)
			return CFrame.new(floor + UP * (2.4 + 11 * (1 - k * k))) * tilt
		end)
		fx:flat(
			"markShadow",
			{ at = floor + UP * 0.1, size = fx.radius * 2.4, time = time + 0.1, color = INK, glow = 1 }
		)
	end,
	nail = function(fx)
		local floor = Paint.ground(fx.at)
		pool(fx, floor, fx.radius * 0.9, 1.4)
		fx:ring({ at = floor + UP * 0.2, to = fx.radius * 1.4, thick = 0.2, time = 0.3, color = VIOLET })
		fx:puff("dust", { at = floor, amount = 8, dir = UP, speed = { 5, 14 }, color = DUSK })
		-- The thread at the head of the needle.
		fx:beam(
			floor + UP * 5,
			floor + Vector3.new(1.6, 3, 1),
			{ width = 0.2, time = 0.9, color = ROSE, wave = 0.4, sag = 0.6 }
		)
		fx:voice("hit", { at = floor })
		fx:shake(0.14, floor)
	end,
	-- The body pulls, its shadow stays nailed: dark bands stretched between foot and needle.
	strain = function(fx)
		local body, nail = fx.target or fx.caster, Paint.ground(fx.data.at or fx.at)
		for i = 1, 3 do
			fx:beam(function()
				local at = Paint.where(body)
				return if at then Paint.ground(at) + polar(i * 2.1, 0.7, 0.3) else nil
			end, nail + UP * 0.2, { width = 0.4, time = 0.8, color = VIOLET, wave = 0.3, strip = "ink" })
		end
		fx:sound("breath", { at = nail, volume = 0.4, pitch = 0.6 })
	end,
}

-- Dusk Dive -----------------------------------------------------------------------------------------------------------------

Shadow["Dusk Dive"] = {
	cast = function(fx)
		local floor = Paint.ground(fx.at)
		pool(fx, floor, 3, 0.8)
		for i = 1, 8 do
			fx:puff(
				"smoke",
				{ at = floor + polar(i * 0.8, 1.4), amount = 2, dir = UP, scale = 0.6, color = INK, speed = { 6, 12 } }
			)
		end
		fx:sound("splash_small", { volume = 0.6, pitch = 0.6 })
	end,
	-- The body is gone; a pool with a ripple runs over the ground, for a friend two eyes in it.
	under = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		local faded: { [BasePart]: boolean } = {}
		for _, part in fx.caster:GetDescendants() do
			if part:IsA("BasePart") and part ~= root then
				faded[part] = true
			end
		end
		fx:each(nil, function()
			for part in faded do
				part.LocalTransparencyModifier = 1
			end
			return nil
		end)
		fx:flat("markShadow", { on = root, offset = UP * -2.86, size = 8.4, color = INK, glow = 1, alpha = 0.1 })
		fx:flat("markInk", { on = root, offset = UP * -2.82, size = 6, color = INK, glow = 1, alpha = 0, spin = 60 })
		fx:flat("ringBroken", { on = root, offset = UP * -2.76, size = 6, color = VIOLET, glow = 1.8, spin = -80 })
		fx:every(0.14, nil, function()
			local floor = Paint.ground(root.Position)
			fx:flat(
				"ringThin",
				{ at = floor + UP * 0.14, size = 6, time = 0.5, color = VIOLET, glow = 1.2, alpha = 0.35 }
			)
			fx:puff(
				"smoke",
				{ at = floor + UP * 0.4, amount = 2, area = 1.6, scale = 0.7, color = INK, speed = { 0, 2 } }
			)
		end)
		fx:hum(nil, 0.6)
		fx:onEnd(function()
			for part in faded do
				part.LocalTransparencyModifier = 0
			end
		end)
	end,
	surface = function(fx)
		local floor = Paint.ground(fx.at)
		pool(fx, floor, fx.radius * 0.8, 1)
		for i = 1, 6 do
			local out = polar(i * math.pi / 3, 1)
			fx:slash({
				at = floor + out * 2 + UP * 2,
				dir = out,
				radius = 3.4,
				arc = 110,
				tilt = 80,
				color = VIOLET,
				width = 0.9,
				strip = "ink",
				time = 0.25,
			})
		end
		fx:puff("smoke", { at = floor + UP, amount = 14, dir = UP, spread = 40, speed = { 10, 24 }, color = INK })
		fx:ring({ at = floor + UP * 0.2, to = fx.radius * 1.4, thick = 0.3, time = 0.3, color = VIOLET })
		fx:voice("hit")
		fx:shake(0.3, floor)
	end,
}

-- Loose Shadow --------------------------------------------------------------------------------------------------------------

Shadow["Loose Shadow"] = {
	cast = function(fx)
		local dir = facing(fx)
		-- It peels off the ground behind you.
		pool(fx, fx.at - dir * 2.5, 2.2, 1)
		fx:ghost({ time = 0.5, color = INK, alpha = 0.25, drift = -dir * 7, material = M.SmoothPlastic })
		fx:sound("paper", { volume = 0.5, pitch = 0.7 })
	end,
	shade = function(fx)
		local part = fx.part
		fx:flat("markShadow", { on = part, offset = UP * -2.8, size = 6.5, color = INK, glow = 1, alpha = 0.1 })
		-- Your own body in ink, a little late.
		fx:every(0.2, nil, function()
			local at = CFrame.lookAlong(part.Position + UP * 0.5, flatten(facing(fx)))
			fx:ghost({ at = at, time = 0.42, color = INK, alpha = 0.1, material = M.SmoothPlastic })
		end)
		eyes(fx, part, 1.6, 0.28, 0.6)
		fx:stream("smoke", { rate = 9, area = 1.1, color = INK, scale = 0.7, offset = CFrame.new(0, -2, 0) })
		-- The thread that says whose shadow it is.
		fx:beam(function()
			return part.Position - UP * 2.7
		end, function()
			local at = Paint.where(fx.caster)
			return if at then Paint.ground(at) + UP * 0.2 else nil
		end, { width = 0.35, color = VIOLET, alpha = 0.45, wave = 0.4 })
		fx:sound("appear", { at = part.Position, volume = 0.7, pitch = 0.7 })
		fx:onEnd(function()
			fume(fx, part.Position, 12, 1.5)
			fx:sound("vanish", { at = part.Position, volume = 0.7, pitch = 0.7 })
		end)
	end,
	ache = function(fx)
		fx:aura({ target = fx.target or fx.caster, time = 0.4, color = ROSE, fill = 0.7 })
		fx:sound("heartbeat", { volume = 0.6 })
	end,
}

-- Lampblack -----------------------------------------------------------------------------------------------------------------

Shadow["Lampblack"] = {
	cast = function(fx)
		fx:puff("ember", { at = fx:hand(1), amount = 5, color = GOLD, speed = { 1, 4 } })
		fx:sound("breath", { volume = 0.6 })
	end,
	throw = function(fx)
		local a, b = fx.at, fx.to
		fx:every(fx.time / 6, 6, function(i)
			local k = i / 6
			local at = a:Lerp(b, k) + UP * math.sin(k * math.pi) * 4
			fx:puff("smoke", { at = at, amount = 4, scale = 0.6 + k * 0.4, color = INK, area = 0.5 })
		end)
	end,
	-- A wide low cloud of soot; you see the edge and dark shapes in it, never through it.
	soot = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		pool(fx, floor, r * 0.95)
		for i = 1, 3 do
			fx:stream("smoke", {
				rate = 9,
				area = r * 0.55,
				height = 1.5,
				offset = CFrame.new(polar(i * 2.1, r * 0.4, 1.6)),
				color = INK,
				scale = 2.2,
				speed = { 0.5, 2.5 },
			})
		end
		fx:every(0.5, nil, function(i)
			local at = floor + polar(i * 2.4, r * 0.75, 2)
			fx:puff("mist", { at = at, amount = 2, color = VIOLET, scale = 1.2, area = 1.5 })
			fx:puff("ember", { at = at, amount = 1, color = GOLD, speed = { 0, 2 } })
		end)
		fx:sound("land", { at = floor, volume = 0.6, pitch = 0.7 })
		fx:hum(nil, 0.6)
		fx:onEnd(function(how)
			if how == "break" then
				fx:ring({ at = floor + UP, from = r * 0.5, to = r * 1.4, thick = 1, time = 0.4, color = PALE })
				fx:sound("vanish", { at = floor })
			end
		end)
	end,
}

-- Swallowing Cloak ----------------------------------------------------------------------------------------------------------

Shadow["Swallowing Cloak"] = {
	cast = quiet,
	-- Cloth of night swung in front: broad overlapping folds that fall from the raised arm.
	cloak = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		for i = -3, 3 do
			local lean = i / 3
			moved(fx, {
				size = Vector3.new(1.7, 5 - math.abs(lean) * 0.8, 0.12),
				color = if i % 2 == 0 then INK else DUSK,
				material = M.Fabric,
				rise = 0.12,
				sink = 0.2,
			}, function(age)
				local sway = math.sin(age * 5 + i) * 0.09
				local place = CFrame.new(i * 0.95, 0.3, -2.6 + math.abs(lean) * 1.1)
				return root.CFrame * place * CFrame.Angles(sway, -lean * 0.5, lean * 0.08)
			end)
		end
		local function top(side: number, up: number): () -> Vector3?
			return function()
				return (root.CFrame * CFrame.new(side, up, -2.7)).Position
			end
		end
		fx:beam(top(-3.4, 3.2), top(3.4, 3.2), { width = 0.5, color = VIOLET, taper = false, sag = 0.4 })
		fx:beam(top(-3.4, -2.6), top(3.4, -2.6), { width = 0.7, color = VIOLET, wave = 0.4, strip = "ink" })
		fx:sound("wing", { volume = 0.6, pitch = 0.7 })
		fx:onEnd(function(how)
			if how == "break" then
				local at = root.Position + root.CFrame.LookVector * 2.6
				fx:puff("smoke", { at = at, amount = 14, inward = true, area = 3, color = INK })
				fx:flat("ringThin", { at = at, face = true, size = 7, from = 1.5, time = 0.3, color = VIOLET })
				fx:sound("snap", { at = at, pitch = 0.6 })
			end
		end)
	end,
	-- What it ate beats under the cloth.
	bulge = function(fx)
		local root = limb(fx, "Torso")
		fx:every(0.55, nil, function()
			fx:flat("ringThin", { on = root, face = true, size = 3.8, time = 0.4, color = ROSE, glow = 2 })
			fx:puff("smoke", { at = root.Position, amount = 3, scale = 0.7, color = INK, area = 1 })
			fx:sound("heartbeat", { at = root.Position, volume = 0.45 })
		end)
		fx:aura({ time = fx.time, color = VIOLET, fill = 0.85 })
	end,
	spit = function(fx)
		local part = fx.part
		fx:flat("cloud", { on = part, face = true, size = 4.6, color = INK, glow = 1, alpha = 0, spin = 200 })
		fx:flat("ringBroken", { on = part, face = true, size = 4.4, color = ROSE, glow = 2, spin = -300 })
		fx:flat("glow", { on = part, face = true, size = 2, color = PALE, glow = 2.4 })
		fx:stream("smoke", { rate = 40, color = INK, scale = 1, area = 0.6 })
		fx:voice("big")
	end,
	spitEnd = function(fx)
		fume(fx, fx.at, 12, 1.5)
		fx:flat("impactInk", { face = true, size = 8, time = 0.25, color = VIOLET, glow = 1.8 })
		fx:shake(0.3, fx.at)
	end,
}

-- Waiting Shade -------------------------------------------------------------------------------------------------------------

Shadow["Waiting Shade"] = {
	cast = function(fx)
		fx:puff("smoke", { at = fx:hand(1), amount = 5, dir = -UP, scale = 0.6, color = INK })
		fx:sound("trap_set", { volume = 0.6, pitch = 0.7 })
	end,
	-- Friends see the pool and two eyes; enemies a shadow that is a little too dark.
	waiting = function(fx)
		local floor = Paint.ground(fx.at)
		fx:mark("shadow", { at = floor, size = fx.radius * 2.2, color = INK, glow = 1, alpha = 0.25 })
		local me = Players.LocalPlayer.Character
		if
			fx.mine
			or (me and me:GetAttribute("Side") ~= nil and me:GetAttribute("Side") == fx.caster:GetAttribute("Side"))
		then
			fx:mark("ink", { at = floor, size = fx.radius * 1.3, color = INK, glow = 1, alpha = 0.1, spin = 10 })
			fx:flat("ringThin", { at = floor + UP * 0.15, size = fx.radius * 2, color = VIOLET, alpha = 0.4 })
			local here = fx:solid({ at = floor, size = Vector3.one * 0.1, alpha = 1 })
			if here then
				eyes(fx, here, 0.7, 0.45, 0.7)
			end
		end
		fx:onEnd(function(how)
			if how == "go" then
				fx:sound("trap_go", { at = floor, pitch = 0.7 })
			end
		end)
	end,
	hands = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		pool(fx, floor, r)
		for i = 1, 7 do
			local at = floor + (if i == 7 then Vector3.zero else polar(i * math.pi / 3, r * 0.6))
			risingHand(fx, at, if i == 7 then 7 else 4.6 + i % 3 * 0.7, fx.time)
		end
		fume(fx, floor + UP, 12, r * 0.6)
		fx:voice("hit", { at = floor })
		fx:shake(0.25, floor)
	end,
}

-- Night Parasol -------------------------------------------------------------------------------------------------------------

Shadow["Night Parasol"] = {
	cast = function(fx)
		fx:sound("wing", { volume = 0.6, pitch = 0.8 })
		fx:sound("paper", { volume = 0.5 })
	end,
	-- Twelve dark panels on violet ribs that open over the group and turn slowly; night hangs from the edge.
	parasol = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		local r = math.min(fx.radius, 7)
		local function rib(i: number, share: number): () -> Vector3?
			return function()
				local angle = i * math.pi / 6 + os.clock() * 0.35
				return root.Position + UP * (8.2 - share * share * 2.6) + polar(angle, r * share)
			end
		end
		for i = 1, 12 do
			moved(fx, {
				size = Vector3.new(r * 0.5, 0.1, r * 0.98),
				color = if i % 2 == 0 then INK else DUSK,
				material = M.Fabric,
				rise = 0.2,
				sink = 0.25,
			}, function(age)
				local angle = i * math.pi / 6 + os.clock() * 0.35
				local open = math.min(1, age / 0.25)
				local a = root.Position + UP * 8.2
				local b = root.Position + UP * (5.6 - (1 - open) * 2.5) + polar(angle, r * (0.3 + 0.7 * open))
				return CFrame.lookAt((a + b) / 2, b)
			end)
			if i % 2 == 0 then
				fx:beam(
					rib(i, 0.05),
					rib(i, 1.02),
					{ width = 0.12, color = VIOLET, taper = false, sag = -0.5, alpha = 0.4 }
				)
			end
		end
		fx:beam(function()
			return fx:hand(1)
		end, function()
			return root.Position + UP * 9.4
		end, { width = 0.14, color = VIOLET, taper = false, alpha = 0.3 })
		fx:flat("markShadow", { on = root, offset = UP * -2.85, size = r * 2.4, color = INK, glow = 1, alpha = 0.25 })
		fx:flat("ringThin", { on = root, offset = UP * -2.75, size = r * 2, color = VIOLET, alpha = 0.4 })
		fx:every(0.4, nil, function(i)
			fx:puff("star", {
				at = root.Position + polar(i * 2.4, r * 0.9, 5),
				amount = 1,
				dir = -UP,
				speed = { 1, 3 },
				color = PALE,
			})
		end)
		fx:hum(nil, 0.4)
	end,
	drum = function(fx)
		local from = if typeof(fx.data.from) == "Vector3" then fx.data.from :: Vector3 else fx.at + facing(fx)
		local at = fx.at + flatten(from - fx.at) * 3 + UP * 3.5
		fx:flat("ringThin", { at = at, dir = UP, double = true, size = 4, time = 0.3, color = VIOLET, glow = 2 })
		fx:puff("smoke", { at = at, amount = 5, scale = 0.7, color = INK })
		fx:sound("guard_hit", { at = at, volume = 0.55, pitch = 0.7 })
	end,
}

-- Puppet Screen -------------------------------------------------------------------------------------------------------------

local BEASTS = { "wolf", "dragon", "crane" }

local function beast(i: number): (Fx) -> ()
	return function(fx)
		local a, b, time = fx.at, fx.to, math.max(fx.time, 0.25)
		local part = moved(fx, { size = Vector3.one * 0.1, round = true, alpha = 1, time = time + 0.25 }, function(age)
			local k = math.min(1, age / time)
			return CFrame.new(a:Lerp(b, k * k) + UP * math.sin(k * math.pi) * 1.6)
		end)
		if part then
			dark(fx, BEASTS[i], part, 6.5, { time = time + 0.25 })
			fx:every(time / 5, 5, function()
				fx:puff("smoke", { at = part.Position, amount = 3, scale = 0.8, color = INK, area = 1.2 })
			end)
		end
		fx:sound("wing", { at = a, volume = 0.5, pitch = 0.7 + i * 0.08 })
	end
end

Shadow["Puppet Screen"] = {
	cast = function(fx)
		fx:puff("ember", { at = fx:hand(0), amount = 6, color = GOLD, speed = { 1, 4 } })
		fx:sound("paper", { volume = 0.6, pitch = 0.8 })
	end,
	-- A lit cloth on two poles in front of the hands, with the shadows of the fingers on it.
	screen = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		local cf = CFrame.lookAlong(root.Position, flatten(root.CFrame.LookVector)) * CFrame.new(0, 1.4, -4)
		fx:solid({ cf = cf, size = Vector3.new(8, 5, 0.1), color = GOLD, material = M.Neon, alpha = 0.72, rise = 0.25 })
		for _, side in { -1, 1 } do
			fx:solid({
				cf = cf * CFrame.new(side * 4.1, -0.7, 0),
				size = Vector3.new(0.25, 6.6, 0.25),
				color = INK,
				material = M.Wood,
			})
		end
		fx:solid({
			cf = cf * CFrame.new(0, 2.6, 0),
			size = Vector3.new(8.8, 0.25, 0.25),
			color = INK,
			material = M.Wood,
		})
		for i, name in BEASTS do
			local at = (cf * CFrame.new((i - 2) * 2.5, 0, 0.2)).Position
			fx:flat("figure" .. string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2), {
				at = at,
				dir = -cf.LookVector,
				double = true,
				size = 2.4,
				color = INK,
				glow = 1,
				alpha = 0,
				bob = 0.15 * i,
			})
		end
		fx:light({ at = cf.Position, range = 12, color = GOLD, power = 0.6 })
	end,
	beast1 = beast(1),
	beast2 = beast(2),
	beast3 = beast(3),
	bite = function(fx)
		fx:flat(
			"impactInk",
			{ face = true, size = fx.radius * 1.6, time = 0.24, color = VIOLET, glow = 1.6, fadeIn = 0.03 }
		)
		fx:puff("smoke", { amount = 8, color = INK, speed = { 6, 16 }, scale = 0.9 })
		fx:puff("streak", { amount = 6, color = PALE, scale = 0.7 })
		fx:voice("hit", { volume = 0.7 })
		fx:shake(0.12, fx.at)
	end,
}

-- Borrowed Shade ------------------------------------------------------------------------------------------------------------

Shadow["Borrowed Shade"] = {
	cast = function(fx)
		fx:sound("breath", { volume = 0.5, pitch = 0.8 })
	end,
	-- The shadow is pulled off the enemy's feet and flows to you over the ground.
	tear = function(fx)
		local body = fx.target or fx.caster
		local a = Paint.ground(Paint.where(body) or fx.at)
		pool(fx, a, 2.2, 0.7)
		fx:ghost({
			of = body,
			time = 0.5,
			color = INK,
			alpha = 0.3,
			drift = flatten(fx.caster:GetPivot().Position - a) * 12,
			material = M.SmoothPlastic,
		})
		for i = 1, 7 do
			fx:after(i * 0.05, function()
				local to = Paint.ground(Paint.where(fx.caster) or a)
				local at = a:Lerp(to, i / 7)
				fx:flat("markInk", {
					at = at + UP * 0.12,
					size = 4 - i * 0.2,
					time = 0.45,
					color = INK,
					glow = 1,
					alpha = 0,
					turn = i * 50,
				})
				fx:flat("ringBroken", { at = at + UP * 0.16, size = 3.8, time = 0.35, color = VIOLET, glow = 1.6 })
			end)
		end
		fx:sound("paper", { at = a, pitch = 0.6 })
		fx:voice("hit", { at = a, volume = 0.7 })
	end,
	-- Two shadows at your feet: yours and one that turns by itself.
	borrowed = function(fx)
		local root = limb(fx, "HumanoidRootPart")
		fx:flat("markShadow", { on = root, offset = UP * -2.85, size = 7, color = INK, glow = 1, alpha = 0.15 })
		fx:flat(
			"figureMan",
			{ on = root, offset = UP * -2.8, size = 8, color = INK, glow = 1, alpha = 0.05, spin = 45 }
		)
		fx:flat("ringBroken", { on = root, offset = UP * -2.76, size = 7, color = VIOLET, spin = -30, alpha = 0.25 })
		fx:every(0.5, nil, function()
			fx:puff("smoke", { at = root.Position - UP * 2, amount = 2, area = 1.6, scale = 0.7, color = INK })
		end)
		fx:sound("buff", { volume = 0.6, pitch = 0.7 })
	end,
}

-- Starless Armour -----------------------------------------------------------------------------------------------------------

Shadow["Starless Armour"] = {
	cast = function(fx)
		fx:puff("smoke", { at = fx.at + UP * 4, amount = 10, area = 3, color = INK, inward = true })
		fx:tint(DUSK, 0.2)
		fx:voice("cast")
	end,
	-- Plates of night on chest and shoulders with a violet seam; nothing shines in them.
	coat = function(fx)
		local torso = limb(fx, "Torso")
		local plates: { { any } } = {
			{ torso, CFrame.new(0, 0.1, -0.62) * CFrame.Angles(0.06, 0, 0), Vector3.new(1.9, 1.7, 0.25) },
			{ torso, CFrame.new(0, 0.1, 0.62), Vector3.new(1.9, 1.8, 0.25) },
			{ torso, CFrame.new(0, -1.1, 0), Vector3.new(2.2, 0.45, 1.3) },
			{
				limb(fx, "Right Arm"),
				CFrame.new(0.15, 0.75, 0) * CFrame.Angles(0, 0, -0.2),
				Vector3.new(1.35, 0.75, 1.35),
			},
			{
				limb(fx, "Left Arm"),
				CFrame.new(-0.15, 0.75, 0) * CFrame.Angles(0, 0, 0.2),
				Vector3.new(1.35, 0.75, 1.35),
			},
			{ limb(fx, "Right Arm"), CFrame.new(0, -0.45, 0), Vector3.new(1.18, 0.8, 1.18) },
			{ limb(fx, "Left Arm"), CFrame.new(0, -0.45, 0), Vector3.new(1.18, 0.8, 1.18) },
		}
		for i, plate in plates do
			fx:after(i * 0.05, function()
				local on = plate[1] :: BasePart
				fx:solid({
					on = on,
					cf = plate[2],
					size = plate[3],
					color = INK,
					material = M.SmoothPlastic,
				})
				fx:puff("smoke", { at = on.Position, amount = 3, scale = 0.5, color = INK, inward = true })
			end)
		end
		fx:aura({ time = fx.time, color = VIOLET, fill = 0.92, line = 0.15 })
		fx:stream("smoke", { rate = 6, area = 1, color = INK, scale = 0.7, on = torso })
		fx:sound("guard_up", { volume = 0.6, pitch = 0.6 })
		fx:onEnd(function()
			fx:shatter({
				at = torso.Position,
				amount = 8,
				size = 0.5,
				color = INK,
				material = M.SmoothPlastic,
				speed = 10,
			})
			fx:sound("vanish", { volume = 0.6, pitch = 0.7 })
		end)
	end,
}

-- Sun Eater -----------------------------------------------------------------------------------------------------------------

Shadow["Sun Eater"] = {
	cast = function(fx)
		fx:gather({ at = fx:hand(0), radius = 3, time = 0.3, color = VIOLET })
		fx:voice("cast")
	end,
	-- The mouth opens in the ground round you: a dark lake with a rim of teeth, a thin eclipse over it.
	jaws = function(fx)
		local r, floor, time = fx.radius, Paint.ground(fx.at), fx.time
		pool(fx, floor, r)
		fx:flat("ringThin", { at = floor + UP * 0.2, size = r * 2.05, color = ROSE, glow = 1.8, alpha = 0.15 })
		for i = 1, 14 do
			local out = polar(i * math.pi / 7, 1)
			moved(fx, {
				size = Vector3.new(1.7, 5.2 + i % 3, 0.7),
				color = INK,
				material = M.SmoothPlastic,
				sink = 0.12,
				rise = 0.4,
			}, function(age)
				-- They stand up and lean out, then close over the middle.
				local k = math.clamp((age - time + 0.3) / 0.25, 0, 1)
				local lean = -0.35 + k * 1.25
				return CFrame.lookAlong(floor + out * (r - k * 2.4) + UP * 1.6, out) * CFrame.Angles(lean, 0, 0)
			end)
		end
		local sky = floor + UP * 15
		fx:flat("glow", { at = sky, face = true, size = 10, color = ROSE, glow = 1.2, alpha = 0.4 })
		fx:flat("ringThin", { at = sky, face = true, size = 6.4, color = GOLD, glow = 2.4 })
		fx:flat("moon", { at = sky, face = true, size = 5.6, color = INK, glow = 1, alpha = 0 })
		fx:every(0.12, nil, function(i)
			local at = floor + polar(i * 2.4, r * 0.95, 1)
			fx:puff("smoke", { at = at, amount = 2, dir = floor - at, color = INK, speed = { 8, 14 }, scale = 0.9 })
		end)
		fx:tint(DUSK, 0.35)
		fx:sound("rumble", { at = floor, volume = 0.6 })
	end,
	snap = function(fx)
		local r, floor = fx.radius, Paint.ground(fx.at)
		fx:impact()
		fx:flat(
			"impactInk",
			{ at = floor + UP * 4, face = true, size = r * 1.5, time = 0.28, color = VIOLET, glow = 1.6, fadeIn = 0.02 }
		)
		fx:ring({ at = floor + UP * 0.3, to = r * 1.7, thick = 0.5, time = 0.4, color = VIOLET })
		fx:puff(
			"smoke",
			{ at = floor + UP * 2, amount = 16, area = r * 0.4, speed = { 10, 26 }, color = INK, scale = 1.3 }
		)
		fx:puff("streak", { at = floor + UP * 2, amount = 14, dir = UP, spread = 70, color = PALE })
		fx:crater({ at = floor, radius = r * 0.7, amount = 8 })
		fx:voice("big")
		fx:shake(0.6, floor)
	end,
}

-- Behind You ----------------------------------------------------------------------------------------------------------------

Shadow["Behind You"] = {
	cast = function(fx)
		pool(fx, fx.at, 2.4, 0.6)
		fx:puff("smoke", { at = fx.at - UP * 2, amount = 8, area = 1, color = INK, dir = UP })
	end,
	sink = function(fx)
		local at = Paint.where(fx.target) or fx.data.at or fx.at
		pool(fx, at, 2.4, 0.6)
		fx:sound("breath", { at = at, volume = 0.7, pitch = 0.6 })
	end,
	rise = function(fx)
		fx:ghost({ time = 0.35, color = INK, alpha = 0.2, material = M.SmoothPlastic, grow = 1.05 })
		fx:slash({
			at = fx.at,
			dir = facing(fx),
			radius = 4,
			arc = 140,
			tilt = 60,
			color = VIOLET,
			width = 0.9,
			strip = "ink",
		})
		fume(fx, fx.at - UP * 2, 10, 1.2)
		fx:sound("dash", { at = fx.at, volume = 0.6, pitch = 0.7 })
	end,
	ready = function(fx)
		local arm = limb(fx, "Right Arm")
		fx:flat("glow", { on = arm, offset = UP * -1, face = true, size = 2.4, color = ROSE, glow = 2.2 })
		fx:stream("smoke", { on = arm, rate = 14, color = INK, scale = 0.5 })
	end,
}

-- Two Against One -----------------------------------------------------------------------------------------------------------

Shadow["Two Against One"] = {
	cast = quiet,
	punch = function(fx)
		local side, dir = fx.data.side or 1, facing(fx)
		fx:slash({
			at = fx.at,
			dir = dir,
			radius = 3.4,
			arc = 90,
			tilt = 20 * side,
			back = side < 0,
			color = VIOLET,
			width = 0.7,
			time = 0.16,
		})
		fx:sound("dash", { at = fx.at, volume = 0.45, pitch = 1.1 })
	end,
	-- The shadow strikes the same blow from the other side a moment later.
	answer = function(fx)
		local side = fx.data.side or 1
		local target = Paint.where(fx.target) or fx.at
		local from = if typeof(fx.data.from) == "Vector3" then fx.data.from :: Vector3 else target - facing(fx) * 3
		local dir = flatten(target - from)
		local stand = Vector3.new(from.X, fx.caster:GetPivot().Position.Y, from.Z)
		fx:ghost({
			at = CFrame.lookAlong(stand, dir),
			time = 0.32,
			color = INK,
			alpha = 0.15,
			material = M.SmoothPlastic,
			drift = dir * 3,
		})
		fx:slash({
			at = target,
			dir = dir,
			radius = 3.4,
			arc = 120,
			tilt = -30 * side,
			back = side > 0,
			color = ROSE,
			width = 0.8,
			time = 0.16,
		})
		fx:puff("smoke", { at = stand - UP * 2, amount = 4, color = INK, scale = 0.7, area = 0.8 })
		fx:flat("markShadow", { at = Paint.ground(stand) + UP * 0.1, size = 5, time = 0.5, color = INK, glow = 1 })
	end,
}

-- Black Dog -----------------------------------------------------------------------------------------------------------------

Shadow["Black Dog"] = {
	cast = function(fx)
		pool(fx, fx.at + facing(fx) * 3, 2.6, 0.9)
		fx:sound("snap", { volume = 0.6, pitch = 0.8 })
	end,
	dog = function(fx)
		local part = fx.part
		fx:flat("markShadow", { on = part, offset = UP * -1.9, size = 6.5, color = INK, glow = 1, alpha = 0.1 })
		dark(fx, "hound", part, 6, { bob = 0.15 })
		fx:flat("glow", { on = part, offset = UP * 1.2, face = true, size = 1, color = ROSE, glow = 3 })
		fx:stream("smoke", { rate = 14, area = 1.3, color = INK, scale = 0.8 })
		fx:sound("summon", { at = part.Position, volume = 0.7, pitch = 0.7 })
		fx:onEnd(function()
			fume(fx, part.Position, 12, 1.6)
			fx:sound("vanish", { at = part.Position, volume = 0.6, pitch = 0.7 })
		end)
	end,
	bark = function(fx)
		local dir = flatten((fx.data.to or fx.to) - fx.at)
		for i = 1, 3 do
			fx:after((i - 1) * 0.08, function()
				local at = fx.at + dir * (2 + i * 1.6)
				fx:flat(
					"ringThin",
					{ at = at, dir = dir, double = true, size = 2 + i * 1.6, time = 0.3, color = VIOLET, glow = 1.8 }
				)
			end)
		end
		fx:sound("stomp", { at = fx.at, volume = 0.6, pitch = 1.3 })
	end,
	fangs = function(fx)
		bite(fx)
		for _, side in { -1, 1 } do
			fx:slash({
				at = fx.at,
				dir = fx.dir,
				radius = 2.6,
				arc = 100,
				tilt = 70 * side,
				color = ROSE,
				width = 0.7,
				time = 0.15,
			})
		end
		fx:sound("snap", { at = fx.at, volume = 0.7 })
	end,
}

-- Under My Coat -------------------------------------------------------------------------------------------------------------

Shadow["Under My Coat"] = {
	cast = function(fx)
		fx:slash({
			at = fx.at,
			dir = facing(fx),
			radius = 3.6,
			arc = 200,
			tilt = 8,
			color = VIOLET,
			width = 1.6,
			strip = "ink",
		})
		fx:sound("wing", { volume = 0.6, pitch = 0.7 })
	end,
	-- The coat hangs heavier: dark cloth at the back, a small light and a second heartbeat in it.
	pocket = function(fx)
		local torso = limb(fx, "Torso")
		for i = -1, 1 do
			moved(fx, {
				size = Vector3.new(1.1, 4.2, 0.14),
				color = if i == 0 then DUSK else INK,
				material = M.Fabric,
			}, function(age)
				local place = CFrame.new(i * 0.85, -1, 0.85 + math.sin(age * 4 + i) * 0.1)
				return torso.CFrame * place * CFrame.Angles(-0.22 + math.sin(age * 3 + i) * 0.05, i * -0.2, i * 0.08)
			end)
		end
		fx:flat("glow", { on = torso, offset = UP * 0.4, face = true, size = 1.6, color = PALE, glow = 1.8, bob = 0.2 })
		fx:every(0.8, nil, function()
			fx:sound("heartbeat", { at = torso.Position, volume = 0.35, pitch = 1.2 })
			fx:puff("smoke", { at = torso.Position - UP, amount = 2, color = INK, scale = 0.6 })
		end)
	end,
	unfold = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pool(fx, at, 2.2, 0.8)
		fume(fx, at, 10, 1.2)
		fx:flat("ringThin", { at = at, face = true, size = 6, time = 0.35, color = PALE })
		fx:sound("appear", { at = at, volume = 0.7, pitch = 0.8 })
	end,
}

-- Night Dew -----------------------------------------------------------------------------------------------------------------

Shadow["Night Dew"] = {
	cast = function(fx)
		fx:puff("drop", { at = fx:hand(1), amount = 6, color = PALE, speed = { 2, 6 }, dir = UP })
		fx:sound("chime_soft", { volume = 0.4, pitch = 0.7 })
	end,
	-- A small night that hangs over the friend: dark cloud, a moon, drops that fall slowly.
	dew = function(fx)
		local root: BasePart = fx.part
		local r = math.min(fx.radius, 6)
		fx:flat("cloud", {
			on = root,
			offset = UP * 7.4,
			face = true,
			size = 7,
			tall = 0.5,
			color = DUSK,
			glow = 1.2,
			alpha = 0.05,
			bob = 0.2,
		})
		fx:flat("moon", { on = root, offset = UP * 9, face = true, size = 2.2, color = PALE, glow = 1.6, bob = 0.2 })
		fx:flat("markShadow", { on = root, offset = UP * -2.85, size = r * 2.2, color = INK, glow = 1, alpha = 0.3 })
		fx:flat("ringThin", { on = root, offset = UP * -2.75, size = r * 2, color = VIOLET, alpha = 0.35 })
		fx:stream(
			"drop",
			{ rate = 16, area = 2.6, offset = CFrame.new(0, 6.6, 0), dir = -UP, speed = { 5, 8 }, color = PALE }
		)
		fx:hum(nil, 0.35)
	end,
	drop = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:flat("ringThin", { at = Paint.ground(at) + UP * 0.15, size = 4.6, time = 0.6, color = PALE, glow = 1.6 })
		fx:puff("mote", { at = at, amount = 5, area = 1.2, color = PALE })
		fx:sound("splash_small", { at = at, volume = 0.3, pitch = 1.4 })
	end,
	dry = function(fx)
		local at = Paint.where(fx.target) or fx.at
		fx:puff("mist", { at = at, amount = 6, color = PALE, dir = UP })
	end,
}

-- Bat Cloud -----------------------------------------------------------------------------------------------------------------

Shadow["Bat Cloud"] = {
	cast = function(fx)
		task.spawn(Art.paint, "figureBat") -- painted before the first bat flies, or it shows as a blot
		fume(fx, fx.at + UP, 4, 1, 0.6)
		fx:every(0.07, 4, function(i)
			fx:sound("wing", { volume = 0.35, pitch = 1.2 + i * 0.1 })
		end)
	end,
	bat = function(fx)
		local part, last = fx.part, fx.part.Position
		dark(fx, "bat", part, 4.8, { bob = 0.4 })
		fx:ribbon(function()
			if part.Parent then
				last = part.Position
			end
			return last
		end, { time = math.min(fx.time, 3), width = 0.25, life = 0.18, color = VIOLET, core = false, bright = 0.8 })
	end,
	batEnd = function(fx)
		fx:puff("smoke", { amount = 3, scale = 0.6, color = INK })
	end,
	hit = function(fx)
		fx:puff("streak", { amount = 4, color = PALE, scale = 0.6 })
		fx:flat("impactInk", { face = true, size = 2.6, time = 0.16, color = VIOLET, glow = 1.6 })
		fx:sound("snap", { at = fx.at, volume = 0.25, pitch = 1.4 })
	end,
}

-- Blind Wall ----------------------------------------------------------------------------------------------------------------

Shadow["Blind Wall"] = {
	cast = function(fx)
		fx:puff("smoke", { at = fx:hand(0), amount = 6, scale = 0.7, color = INK })
		fx:sound("paper", { volume = 0.4, pitch = 0.6 })
	end,
	-- A plaster wall painted black in broad strokes; it drips, and one painted eye is shut.
	plaster = function(fx)
		local size, dir = fx.data.size or Vector3.new(18, 10, 1.6), flatten(fx.dir)
		local at = fx.at + UP * size.Y / 2
		local cf = CFrame.lookAlong(at, dir)
		for i = -2, 2 do
			local wide = size.X / 5
			fx:solid({
				cf = cf * CFrame.new(i * wide, 0, 0),
				size = Vector3.new(wide + 0.05, size.Y - math.abs(i) * 0.7 + i % 2 * 0.5, size.Z * 0.8),
				color = if i % 2 == 0 then INK else DUSK,
				material = M.Plaster,
				rise = 0.18 + math.abs(i) * 0.05,
			})
		end
		for _, front in { -1, 1 } do
			local face = dir * front
			local on = at + face * size.Z * 0.45
			fx:flat("brush", {
				at = on + UP * 0.4,
				dir = face,
				size = size.X * 0.9,
				tall = 0.24,
				color = VIOLET,
				glow = 1,
				alpha = 0.35,
			})
			fx:flat("brush", {
				at = on - UP * 2,
				dir = face,
				size = size.X * 0.8,
				tall = 0.2,
				color = VIOLET,
				glow = 0.8,
				alpha = 0.5,
				mirror = true,
			})
		end
		-- The shut eye: a hanging lid line and three lashes.
		for _, side in { dir, -dir } do
			local middle, right = at + side * size.Z * 0.55 + UP * 2.8, side:Cross(UP)
			local function lid(x: number): Vector3
				return middle + right * x * 2.6 - UP * (1 - x * x) * 0.9
			end
			for i = -1, 0 do
				fx:beam(lid(i), lid(i + 1), { width = 0.3, color = VIOLET, taper = false, sag = 0.25 })
			end
			for i = -1, 1 do
				local root = lid(i * 0.6)
				fx:beam(root, root + right * i * 0.5 - UP, { width = 0.25, color = VIOLET, taper = false })
			end
		end
		fx:mark("shadow", { at = fx.at, size = size.X * 1.1, color = INK, glow = 1, alpha = 0.2 })
		fx:every(0.6, nil, function(i)
			local spot = (cf * CFrame.new((i * 5 % 15) - 7, size.Y * 0.3, -size.Z * 0.6)).Position
			fx:puff("smoke", { at = spot, amount = 2, dir = -UP, scale = 0.6, color = INK, speed = { 1, 3 } })
		end)
		fx:sound("land", { at = at, volume = 0.7, pitch = 0.7 })
		fx:shake(0.15, at)
		fx:onEnd(function(how)
			if how == "break" then
				fx:shatter({ at = at, amount = 14, size = 1.2, color = INK, material = M.Plaster, area = size.X * 0.4 })
				fx:sound("guard_break", { at = at, pitch = 0.7 })
			else
				fume(fx, at - UP * 3, 14, size.X * 0.4, 1.3)
			end
		end)
	end,
}

-- Empty Coat ----------------------------------------------------------------------------------------------------------------

Shadow["Empty Coat"] = {
	cast = quiet,
	flinch = function(fx)
		fx:aura({ time = 0.4, color = VIOLET, fill = 0.75 })
		fx:sound("guard_up", { volume = 0.5, pitch = 0.7 })
	end,
	-- The blow lands in cloth: a coat with nobody in it folds and falls.
	husk = function(fx)
		local at = fx.data.at or fx.at
		fx:ghost({
			at = CFrame.lookAlong(at, facing(fx)),
			time = 0.8,
			color = INK,
			alpha = 0.1,
			material = M.Fabric,
			drift = UP * -2.4,
			grow = 0.75,
		})
		fx:flutter("shard", { at = at, amount = 8, size = 0.8, color = DUSK, glow = 1 })
		fume(fx, at, 10, 1.2)
		pool(fx, at, 2.2, 1)
		fx:sound("paper", { at = at, pitch = 0.6 })
	end,
	rise = function(fx)
		pool(fx, fx.at, 2, 0.6)
		fume(fx, fx.at - UP * 2, 8, 1)
		fx:flat("glint", { at = fx.at + UP * 1.6, face = true, size = 3, time = 0.25, color = ROSE, glow = 2.4 })
		fx:sound("counter", { at = fx.at, volume = 0.7, pitch = 0.8 })
	end,
}

for _, looks in Shadow do
	for name, draw in SHARED do
		looks[name] = looks[name] or draw
	end
end

return Shadow
