--!strict
-- How each Illusion ability looks and sounds. One table per ability, one function per event (see ../Paint).
-- Illusion is drawn as doubled bodies with colour-split edges, butterflies, masks and doors, and it comes apart in
-- petals when touched. Every fake has one small tell: it casts no shadow, and its colours do not quite meet.
local Players = game:GetService("Players")

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)
local Art = require(script.Parent.Parent.Art)
local Paint = require(script.Parent.Parent.Paint)

type Fx = Paint.Fx

local Illusion: { [string]: { [string]: (Fx) -> () } } = {}

local UP = Vector3.yAxis
local TAU = math.pi * 2
local M = Enum.Material
local WHITE = Color3.fromHex("fff4ff")
local PINK = Color3.fromHex("ff5fc8")
local CYAN = Color3.fromHex("5ff2ff")
local LILAC = Color3.fromHex("e58cff")
local VIOLET = Color3.fromHex("7a3fd0")
local DEEP = Color3.fromHex("2a1658")
local MINT = Color3.fromHex("7dffe4")
local GOLD = Color3.fromHex("ffdf8f")
local STRAW = Color3.fromHex("e2bf6a")

-- Shared pieces -------------------------------------------------------------------------------------------------------------

local function round(i: number, amount: number, radius: number, turn: number?): Vector3
	local a = (i / amount) * TAU + (turn or 0)
	return Vector3.new(math.cos(a), 0, math.sin(a)) * radius
end

local function flatOf(v: Vector3): Vector3
	local w = v * Vector3.new(1, 0, 1)
	return if w.Magnitude > 0.01 then w.Unit else Vector3.zAxis
end

local function floorOf(at: Vector3): Vector3
	return Paint.ground(at) + UP * 0.12
end

local function cameraRight(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.RightVector else Vector3.xAxis
end

-- How much Doubt you carry yourself, 0 to 1. The more, the better the fakes look to you.
local function belief(): number
	local character = Players.LocalPlayer.Character
	local layers = character and character:GetAttribute("Layers")
	local amount = if type(layers) == "string" then tonumber(string.match(layers, "Illusion=(%d+)")) else nil
	return math.min((amount or 0) / 5, 1)
end

local function wingbeats(fx: Fx, at: Vector3, amount: number, color: Color3?, area: number?)
	fx:flutter("butterfly", {
		at = at,
		amount = amount,
		size = 1.1,
		area = area or 1.2,
		speed = 8,
		up = 9,
		fall = 1,
		swirl = 0.35,
		time = 1.5,
		color = color or LILAC,
		glow = 1.9,
	})
end

local function petals(fx: Fx, at: Vector3, amount: number, color: Color3?)
	fx:flutter(
		"petal",
		{ at = at, amount = amount, size = 0.7, speed = 10, up = 6, fall = 6, swirl = 0.2, color = color or LILAC }
	)
end

-- One picture seen three times, the colours not quite on top of each other: the mark of this type.
local function split(fx: Fx, picture: string, o: any, gap: number?)
	local side = cameraRight() * (gap or 0.22)
	local at: Vector3 = o.at or fx.at
	for i, color in { PINK, CYAN, WHITE } do
		local one = table.clone(o)
		one.at = at + side * (if i == 1 then -1 elseif i == 2 then 1 else 0)
		one.color = if i == 3 then (o.color or WHITE) else color
		one.alpha = if i == 3 then (o.alpha or 0.1) else 0.35
		fx:flat(picture, one)
	end
end

-- A butterfly that really beats its wings, on a path of your own.
local function butterfly(fx: Fx, size: number, color: Color3, path: (age: number) -> Vector3, time: number?)
	local part = Kit.part("Butterfly")
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local decal = Instance.new("Decal")
		decal.Face = face
		decal.Color3 = Color3.new(color.R * 1.9, color.G * 1.9, color.B * 1.9)
		Art.draw(decal, "butterfly")
		decal.Parent = part
	end
	local beat = 13 + math.random() * 6
	local last = path(0)
	fx:each(time, function(_, _, age)
		local at = path(age)
		local way = flatOf(at - last + Vector3.zAxis * 0.0001)
		last = at
		local grown = size * math.min(1, age * 5)
		part.Size = Vector3.new(math.max(0.12, grown * (0.3 + 0.7 * math.abs(math.sin(age * beat)))), grown, 0.05)
		local camera = workspace.CurrentCamera
		local eye = if camera then flatOf(camera.CFrame.Position - at) else way
		part.CFrame = CFrame.lookAlong(at, (eye + UP * 0.5).Unit) * CFrame.Angles(0, 0, math.sin(age * 2 + beat) * 0.5)
		return nil
	end, function()
		part:Destroy()
	end)
end

type Doubled = { part: BasePart, of: BasePart, clear: number, push: number }

local LIMBS =
	{ Head = true, Torso = true, ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true }

-- A second body that moves as the first one does. `place` says where its middle is now; nil hides it.
-- `edge` 0 to 1: how far its colours have come apart. It dissolves sideways when it ends.
local function double(
	fx: Fx,
	place: (age: number) -> CFrame?,
	o: { time: number?, clear: number?, edge: number?, color: Color3?, quiet: boolean? }?
)
	local options: any = o or {}
	local body = fx.caster
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local pieces: { Doubled } = {}
	local edge = (options.edge or 1) * (1 - 0.6 * belief())
	local clear = (options.clear or 0) * (1 - 0.6 * belief())
	local function add(of: BasePart, tint: Color3?, push: number, see: number)
		of.Archivable = true
		local copy = of:Clone()
		copy:ClearAllChildren()
		local mesh = of:FindFirstChildOfClass("SpecialMesh")
		if mesh then
			local shape = mesh:Clone()
			if tint then
				shape.TextureId = ""
			end
			shape.Parent = copy
		end
		copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
		copy.CastShadow = false
		copy.LocalTransparencyModifier = 0
		if tint then
			copy.Material, copy.Color = M.Neon, tint
			if copy:IsA("MeshPart") then
				copy.TextureID = ""
			end
		end
		copy.Transparency = 1
		copy.Parent = Kit.folder()
		table.insert(pieces, { part = copy, of = of, clear = see, push = push })
	end
	local count = 0
	for _, piece in body:GetDescendants() do
		if
			piece:IsA("BasePart")
			and piece ~= root
			and piece.Transparency < 0.9
			and count < 14
			and not piece:FindFirstAncestorWhichIsA("Tool")
		then
			count += 1
			add(piece, options.color, 0, math.max(clear, piece.Transparency))
			if edge > 0.05 and LIMBS[piece.Name] then
				add(piece, PINK, -0.17 * edge, 0.62)
				add(piece, CYAN, 0.17 * edge, 0.62)
			end
		end
	end
	local last: CFrame? = nil
	local function draw(cf: CFrame, more: number, gone: number)
		local side = cameraRight()
		local back = root.CFrame:Inverse()
		for _, piece in pieces do
			if piece.of.Parent then
				piece.part.CFrame = cf * back * piece.of.CFrame + side * (piece.push * (1 + more))
			end
			piece.part.Transparency = piece.clear + (1 - piece.clear) * gone
		end
	end
	fx:each(options.time, function(_, _, age)
		local cf = place(age)
		if cf then
			last = cf
			-- Now and then the picture slips, like a mirror that is knocked.
			local slip = if (age * 0.8) % 1 > 0.93 then 2.5 else 0
			draw(cf, slip, 1 - math.min(1, age * 6))
		end
		return nil
	end, function()
		local from = last
		if from then
			if not options.quiet then
				wingbeats(fx, from.Position, 3)
				petals(fx, from.Position, 5)
				fx:sound("vanish", { at = from.Position, volume = 0.4 })
			end
			Paint.run(0.35, function(k)
				draw(from, k * 9, k)
				return nil
			end, function()
				for _, piece in pieces do
					piece.part:Destroy()
				end
			end)
		else
			for _, piece in pieces do
				piece.part:Destroy()
			end
		end
	end)
end

-- Stands a double on the ground where a thing is, looking the way it walks.
local function onThing(fx: Fx): (age: number) -> CFrame?
	local part = fx.part
	local look = flatOf(fx.caster:GetPivot().LookVector)
	local was = part.Position
	return function()
		local at = part.Position
		local step = (at - was) * Vector3.new(1, 0, 1)
		if step.Magnitude > 0.04 then
			look = flatOf(look:Lerp(step.Unit, 0.25))
		end
		was = at
		return CFrame.lookAlong(Paint.ground(at) + UP * 3, look)
	end
end

-- Hides a real body on this screen for as long as the look lasts.
local function hide(fx: Fx, amount: number)
	local body = fx.caster
	local function set(share: number)
		for _, part in body:GetDescendants() do
			if part:IsA("BasePart") or part:IsA("Decal") then
				(part :: any).LocalTransparencyModifier = share
			end
		end
	end
	fx:each(nil, function()
		set(amount)
		return nil
	end, function()
		set(0)
	end)
end

-- Small landing: the picture slips and a few petals fall out of it.
local function pop(fx: Fx, at: Vector3, size: number)
	split(fx, "glint", { at = at, face = true, size = size * 2.6, time = 0.22, glow = 2.4 }, 0.35)
	split(
		fx,
		"ringThin",
		{ at = at, face = true, size = size * 2.6, from = 0.2, time = 0.32, color = LILAC, glow = 2 },
		0.3
	)
	petals(fx, at, 3 + math.floor(size * 2))
end

local function smokePop(fx: Fx, at: Vector3, size: number)
	fx:puff("smoke", { at = at, amount = 4, scale = size * 0.28, color = LILAC, area = size * 0.6 })
	fx:puff("mist", { at = at, amount = 4, scale = size * 0.4, color = WHITE, area = size * 0.5 })
	wingbeats(fx, at, 4)
	fx:sound("vanish", { at = at, volume = 0.6 })
end

local function copyLook(fx: Fx)
	double(fx, onThing(fx), { clear = 0.04 })
end

-- Split Step ------------------------------------------------------------------------------------------------------------------

Illusion["Split Step"] = {
	tear = function(fx)
		local at = fx.at
		-- The body tears down the middle: pink goes one way, cyan the other.
		local side = fx.dir:Cross(UP)
		fx:ghost({ time = 0.35, color = PINK, alpha = 0.25, drift = side * 9 })
		fx:ghost({ time = 0.35, color = CYAN, alpha = 0.25, drift = side * -9 })
		fx:rush({ time = 0.24, ghosts = 1, color = VIOLET, width = 0.9 })
		split(fx, "slashClean", { at = at, face = true, size = 9, turn = 90, time = 0.3, glow = 1.5 }, 0.5)
		petals(fx, at, 12, VIOLET)
		wingbeats(fx, at, 3)
		fx:voice("cast", { volume = 0.7 })
		fx:sound("dash", { volume = 0.6 })
	end,
	copy = copyLook,
}

-- One True Orb ----------------------------------------------------------------------------------------------------------------

-- Each orb weaves round its real path like a firefly. Only one of them throws a shadow.
local function orb(fx: Fx, real: boolean)
	local part, seed = fx.part, fx.id * 1.7
	local ahead = fx.dir
	local side = ahead:Cross(UP)
	side = if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis
	local rider: BasePart = Kit.part("Orb")
	rider.Transparency = 1
	rider.CFrame = CFrame.new(fx.at)
	local last = fx.at
	fx:flat("glow", { on = rider, face = true, size = 4.6, color = VIOLET, glow = 1.6, alpha = 0.3 })
	-- A clear ball with an edge: a glow alone melts into its neighbours.
	fx:flat("bubble", { on = rider, face = true, size = 3.2, color = if real then PINK else VIOLET, glow = 2 })
	fx:flat("glow", { on = rider, face = true, size = 1.6, color = if real then WHITE else PINK, glow = 2.4 })
	fx:flat(
		"ringThin",
		{ on = rider, face = true, size = 4, color = if real then CYAN else PINK, glow = 2, spin = 200 }
	)
	fx:each(nil, function(_, _, age)
		last = if part.Parent then part.Position else last
		local sway = math.min(1, age * 3) * (if real then 0.6 else 2.2)
		rider.CFrame =
			CFrame.new(last + side * math.sin(age * 9 + seed) * sway + UP * math.cos(age * 7 + seed) * sway * 0.7)
		return nil
	end, function()
		task.delay(0.4, rider.Destroy, rider)
	end)
	fx:ribbon(function()
		return rider.Position
	end, { time = math.min(fx.time, 2), width = 0.8, life = 0.25, color = PINK, tail = VIOLET, strip = "stars" })
	if real then
		local shade: BasePart = Kit.part("Shade")
		shade.Transparency = 1
		fx:flat("markShadow", { on = shade, size = 4, color = Color3.fromHex("140a26"), glow = 1, alpha = 0.1 })
		fx:each(nil, function()
			shade.CFrame = CFrame.new(floorOf(rider.Position))
			return nil
		end, function()
			task.delay(0.5, shade.Destroy, shade)
		end)
	end
end

Illusion["One True Orb"] = {
	cast = function(fx)
		split(
			fx,
			"ringDouble",
			{ at = fx.at + fx.dir * 2.5, dir = fx.dir, size = 7, time = 0.4, double = true, glow = 2 }
		)
		fx:voice("cast", { volume = 0.7 })
	end,
	fakeOrb = function(fx)
		orb(fx, false)
	end,
	fakeOrbEnd = function(fx)
		wingbeats(fx, fx.at, 4)
		split(fx, "ringThin", { at = fx.at, face = true, size = 4, time = 0.3, color = LILAC })
		fx:sound("paper", { at = fx.at, volume = 0.3 })
	end,
	trueOrb = function(fx)
		orb(fx, true)
		fx:sound("chime_soft", { volume = 0.5 })
	end,
	trueOrbEnd = function(fx)
		pop(fx, fx.at, 2.4)
		fx:puff("glow", { at = fx.at, amount = 1, scale = 1.4, color = WHITE })
		fx:puff("streak", { at = fx.at, amount = 16, color = LILAC, scale = 1.1 })
		fx:voice("hit", { at = fx.at })
		fx:shake(0.15, fx.at)
	end,
}

-- Soft Landing ----------------------------------------------------------------------------------------------------------------

-- A pillow of cloud: many soft puffs in a low ring, brighter on top.
local function pillow(fx: Fx, at: Vector3, time: number, grow: number)
	local floor = Paint.ground(at)
	for i = 1, 7 do
		local way = round(i, 7, 2.6)
		fx:flat("cloud", {
			at = floor + way + UP * (1 + (i % 2) * 0.7),
			face = true,
			size = 5.5,
			tall = 0.7,
			from = grow,
			time = time,
			color = if i % 3 == 0 then PINK elseif i % 3 == 1 then LILAC else VIOLET,
			glow = 1.3,
			alpha = 0.2,
			bob = 0.15,
		})
	end
	fx:flat("ringSoft", { at = floor + UP * 0.12, size = 11, from = grow, time = time, color = LILAC, alpha = 0.3 })
end

Illusion["Soft Landing"] = {
	cloud = function(fx)
		pillow(fx, fx.at, math.max(fx.time, 0.6), 0.3)
		fx:flutter(
			"feather",
			{ at = fx.at, amount = 5, size = 0.9, speed = 4, up = 5, fall = 2, swirl = 0.3, color = WHITE }
		)
		fx:sound("breath", { at = fx.at, volume = 0.6 })
	end,
	swell = function(fx)
		pillow(fx, fx.at, math.max(fx.time, 0.5) + 0.5, 0.1)
		fx:flat(
			"ringThin",
			{ at = floorOf(fx.at), size = 15, from = 1, time = math.max(fx.time, 0.4), color = MINT, glow = 2 }
		)
	end,
	pop = function(fx)
		fx:sound("appear", { at = fx.at, volume = 0.6 })
	end,
	feathers = function(fx)
		local at = fx.at + UP
		fx:flutter(
			"feather",
			{ at = at, amount = 16, size = 1.5, speed = 15, up = 13, fall = 4, swirl = 0.3, time = 1.8, color = WHITE }
		)
		fx:puff("mist", { at = at, amount = 12, scale = 1.3, color = LILAC, area = 3 })
		split(fx, "ringSoft", { at = floorOf(at), size = fx.radius * 2.2, from = 0.2, time = 0.45, color = WHITE }, 0.4)
		fx:sound("wing", { at = at, volume = 0.6 })
		fx:shake(0.15, at)
	end,
}

-- Drunken Sway ----------------------------------------------------------------------------------------------------------------

Illusion["Drunken Sway"] = {
	-- Two faint selves lean the other way, always a little late.
	sway = function(fx)
		local root = fx.part
		for side = -1, 1, 2 do
			double(fx, function(age)
				local lean = math.sin(age * 3.2 - side * 0.7)
				return root.CFrame
					* CFrame.new(side * 1.1 + lean * 0.9, 0, 0.5)
					* CFrame.Angles(0, 0, -lean * 0.22 - side * 0.08)
			end, { color = if side < 0 then PINK else CYAN, clear = 0.87, edge = 0, quiet = true })
		end
		fx:flat("ringBroken", { on = root, offset = UP * -2.75, size = 7, color = LILAC, spin = -50, glow = 1.6 })
		fx:stream("mist", { rate = 4, area = 1.5, color = LILAC, scale = 0.6 })
		fx:voice("cast", { volume = 0.6 })
	end,
	dodge = function(fx)
		local side = fx.caster:GetPivot().RightVector
		fx:ghost({ time = 0.45, color = PINK, alpha = 0.4, drift = side * 5 })
		fx:ghost({ time = 0.45, color = CYAN, alpha = 0.4, drift = side * -5 })
		petals(fx, fx.at, 6)
		fx:sound("breath", { at = fx.at, volume = 0.6, pitch = 1.3 })
	end,
	odd = function(fx)
		pop(fx, Paint.where(fx.target) or fx.at, 1.4)
	end,
}

-- Painted Floor ---------------------------------------------------------------------------------------------------------------

Illusion["Painted Floor"] = {
	hole = function(fx)
		local floor, r = floorOf(fx.at), fx.radius
		-- Painted depth: darker rounds, each a little smaller and off centre. The wet shine is the tell.
		fx:flat("glow", { at = floor, size = r * 3.1, color = Color3.fromHex("0c1a4a"), glow = 0.5, alpha = 0 })
		fx:flat(
			"markInk",
			{ at = floor + UP * 0.02, size = r * 2.3, color = Color3.fromHex("101c52"), glow = 0.6, alpha = 0 }
		)
		for i = 1, 3 do
			fx:flat("ringSoft", {
				at = floor + UP * (0.02 + i * 0.015) + Vector3.new(0, 0, i * 0.18),
				size = r * (2.2 - i * 0.45),
				color = Color3.fromHex("3558c8"):Lerp(DEEP, i / 3),
				glow = 1,
				alpha = 0.2 + i * 0.12,
			})
		end
		fx:flat("brush", { at = floor + UP * 0.08, size = r * 2.5, color = LILAC, glow = 1, alpha = 0.55, turn = 40 })
		if not fx.mine then
			fx:every(1.6, nil, function(i)
				fx:flat("glint", {
					at = floor + round(i * 3, 7, r * 0.6) + UP * 0.3,
					face = true,
					size = 1.4,
					time = 0.5,
					color = CYAN,
				})
			end)
		else
			fx:flat("ringThin", { at = floor + UP * 0.1, size = r * 2.2, color = MINT, glow = 1.6, spin = 20 })
		end
		fx:sound("paper", { at = floor, volume = 0.6 })
		fx:onEnd(function(how)
			if how == "washed" then
				fx:puff("drop", { at = floor, amount = 16, area = r * 0.7, color = Color3.fromHex("3558c8") })
			end
		end)
	end,
	falling = function(fx)
		local at = floorOf(fx.at)
		fx:every(0.12, 5, function(i)
			fx:flat(
				"ringThin",
				{ at = at + UP * 0.1, size = 9 - i * 1.4, from = 1, time = 0.35, color = CYAN, glow = 2 }
			)
		end)
		fx:flutter("shard", { at = at, amount = 6, size = 0.7, speed = 7, up = 12, color = LILAC })
		fx:voice("hit", { at = at, pitch = 0.8 })
	end,
}

-- Smoke Laugh -----------------------------------------------------------------------------------------------------------------

Illusion["Smoke Laugh"] = {
	smoke = function(fx)
		fx:stream("smoke", { rate = 7, area = 1.6, color = VIOLET, scale = 0.7 })
		fx:flat("ringBroken", { on = fx.part, offset = UP * -2.7, size = 7, color = LILAC, spin = 80, glow = 1.6 })
		for side = -1, 1, 2 do
			fx:figure("mask", {
				on = fx.part,
				offset = fx.caster:GetPivot().RightVector * side * 3 + UP * 1.6,
				size = 1.7,
				color = if side < 0 then PINK else CYAN,
				bob = 0.35,
				alpha = 0.25,
			})
		end
		fx:voice("cast", { volume = 0.6, pitch = 1.2 })
	end,
	laugh = function(fx)
		smokePop(fx, fx.at, 4)
		split(fx, "ringSoft", { at = floorOf(fx.at), size = 14, from = 0.2, time = 0.45, color = VIOLET }, 0.5)
		-- One big grin hangs where you stood.
		split(
			fx,
			"figureMask",
			{ at = fx.at + UP * 3.5, face = true, size = 5.5, time = 0.8, from = 0.6, color = LILAC, glow = 2 },
			0.35
		)
		fx:voice("big", { at = fx.at, volume = 0.6, pitch = 1.3 })
		fx:shake(0.15, fx.at)
	end,
}

-- Drowsy Moth -----------------------------------------------------------------------------------------------------------------

local function moth(fx: Fx, on: BasePart, high: number, size: number, slow: number)
	local last = on.Position
	butterfly(fx, size, Color3.fromHex("cdb8ff"), function(age)
		last = if on.Parent then on.Position else last
		return last + UP * (high + math.sin(age * slow) * 0.4) + round(age * slow * 0.2, 1, 0.3)
	end)
	fx:flat(
		"glow",
		{ on = on, offset = UP * high, face = true, size = size * 1.7, color = VIOLET, glow = 1.2, alpha = 0.5 }
	)
end

Illusion["Drowsy Moth"] = {
	moth = function(fx)
		moth(fx, fx.part, 0, 3.6, 3)
		fx:stream("mote", { rate = 10, area = 1, color = GOLD, scale = 0.7 })
		fx:sound("wing", { volume = 0.5, pitch = 0.8 })
		fx:onEnd(function(how)
			if how ~= "land" then
				fx:puff("mote", { at = fx.part.Position, amount = 14, color = GOLD })
				petals(fx, fx.part.Position, 5)
			end
		end)
	end,
	settled = function(fx)
		moth(fx, fx.part, 3.3, 3.2, 1.2)
		fx:stream("mote", { rate = 8, area = 1.4, color = GOLD, scale = 0.6, height = 3 })
		fx:flat("ringSoft", { on = fx.part, offset = UP * -2.7, size = 6, color = VIOLET, alpha = 0.3 })
	end,
}

-- Swapped Masks ---------------------------------------------------------------------------------------------------------------

Illusion["Swapped Masks"] = {
	cast = function(fx)
		split(fx, "ringDouble", { at = floorOf(fx.at), size = 13, from = 0.2, time = 0.5, color = VIOLET }, 0.4)
		wingbeats(fx, fx.at, 4)
		fx:voice("cast", { volume = 0.7 })
	end,
	mask = function(fx)
		local on = fx.part
		fx:figure("mask", { on = on, offset = UP * 3.6, size = 2.4, color = LILAC, glow = 2, bob = 0.15 })
		fx:figure(
			"mask",
			{ on = on, offset = UP * 3.6 + cameraRight() * 0.2, size = 2.4, color = CYAN, alpha = 0.5, bob = 0.15 }
		)
		fx:flat("ringThin", { on = on, offset = UP * -2.7, size = 5.5, color = VIOLET, spin = 60 })
		-- The mask comes down over the head with a flip.
		fx:spiral({ on = on, from = 3, to = 0.6, up = 4, turns = 2, time = 0.5, color = LILAC })
		fx:sound("snap", { volume = 0.4 })
		fx:onEnd(function()
			fx:flutter("shard", { at = on.Position + UP * 3, amount = 5, size = 0.8, color = LILAC })
		end)
	end,
	copy = copyLook,
}

-- Borrowed Sleep --------------------------------------------------------------------------------------------------------------

Illusion["Borrowed Sleep"] = {
	dream = function(fx)
		local on = fx.part
		fx:flat("moon", { on = on, offset = UP * 5, face = true, size = 2.6, color = GOLD, glow = 2, bob = 0.3 })
		fx:flat("glow", { on = on, offset = UP * 5, face = true, size = 5, color = LILAC, alpha = 0.5 })
		fx:mark("flowers", { at = fx.at, size = 13, color = LILAC, glow = 1.6 })
		fx:mark("stars", { at = fx.at, size = 10, color = MINT, glow = 1.6 })
		fx:flat("ringSoft", { at = floorOf(fx.at), size = 14, color = VIOLET, alpha = 0.3 })
		for i = 1, 4 do
			butterfly(fx, 1, if i % 2 == 0 then MINT else LILAC, function(age)
				return on.Position
					+ round(i + age * 0.5, 4, 4 + math.sin(age + i))
					+ UP * (0.5 + math.sin(age * 1.7 + i * 2))
			end)
		end
		fx:stream("mote", { rate = 7, area = 5, color = MINT })
		fx:voice("loop", { volume = 0.4 })
	end,
	wake = function(fx)
		local at = Paint.where(fx.target) or fx.at
		split(fx, "ringThin", { at = floorOf(at), size = 9, from = 0.2, time = 0.45, color = MINT })
		wingbeats(fx, at, 4, MINT)
		fx:sound("chime_soft", { at = at, volume = 0.5, pitch = 1.2 })
	end,
}

-- Dream Eater -----------------------------------------------------------------------------------------------------------------

-- How full each caster's beast is. A meal is its own event, so the two looks meet here.
local fed: { [Model]: number } = {}

local CREAM = Color3.fromHex("fff1e6")
-- shape, size, place, colour: a round plush beast with a short trunk, looking along -Z.
local HIDE = Color3.fromHex("46307f")

local BEAST: { { any } } = {
	{ "Ball", Vector3.new(2.5, 2.5, 4), Vector3.new(0, 2.1, 0.3), HIDE },
	{ "Ball", Vector3.new(2.75, 2.7, 1.9), Vector3.new(0, 2.15, 0.6), CREAM },
	{ "Ball", Vector3.new(1.8, 1.8, 2.1), Vector3.new(0, 2.7, -1.9), HIDE },
	{ "Ball", Vector3.new(0.95, 0.95, 1.4), Vector3.new(0, 2.4, -2.9), HIDE },
	{ "Ball", Vector3.new(0.72, 0.8, 0.9), Vector3.new(0, 2, -3.5), HIDE },
	{ "Ball", Vector3.new(0.55, 0.8, 0.55), Vector3.new(0, 1.55, -3.75), PINK },
	{ "Ball", Vector3.new(0.7, 0.9, 0.35), Vector3.new(-0.72, 3.6, -1.6), CREAM },
	{ "Ball", Vector3.new(0.3, 0.4, 0.2), Vector3.new(-0.5, 2.95, -2.75), MINT },
	{ "Ball", Vector3.new(0.8, 1.7, 0.85), Vector3.new(-0.75, 0.8, -0.9), HIDE },
	{ "Ball", Vector3.new(0.8, 1.7, 0.85), Vector3.new(-0.75, 0.8, 1.5), HIDE },
	{ "Ball", Vector3.new(0.7, 0.9, 0.35), Vector3.new(0.72, 3.6, -1.6), CREAM },
	{ "Ball", Vector3.new(0.3, 0.4, 0.2), Vector3.new(0.5, 2.95, -2.75), MINT },
	{ "Ball", Vector3.new(0.8, 1.7, 0.85), Vector3.new(0.75, 0.8, -0.9), HIDE },
	{ "Ball", Vector3.new(0.8, 1.7, 0.85), Vector3.new(0.75, 0.8, 1.5), HIDE },
	{ "Ball", Vector3.new(0.35, 0.35, 1), Vector3.new(0, 2.7, 2.4), HIDE },
}

Illusion["Dream Eater"] = {
	eater = function(fx)
		local caster, look = fx.caster, flatOf(fx.caster:GetPivot().LookVector)
		fed[caster] = 0
		local pieces = {}
		for _, one in BEAST do
			local part = Kit.part("Beast") :: Part
			local mesh = Instance.new("SpecialMesh") -- a stretched ball: Ball parts cannot be squashed
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
			part.Material, part.Color, part.Transparency = M.Fabric, one[4], 0
			table.insert(pieces, part)
		end
		local grown = 0.1
		fx:each(nil, function(_, dt, age)
			local goal = 1 + math.min(fed[caster] or 0, 100) / 130
			grown += (goal - grown) * math.min(1, dt * 7)
			local puff = grown * (1 + math.sin(age * 3) * 0.03)
			local base = CFrame.lookAlong(Paint.ground(fx.part.Position + look:Cross(UP) * 5), look)
				* CFrame.Angles(0, math.sin(age * 0.9) * 0.25, 0)
			for i, part in pieces do
				local one = BEAST[i]
				part.Size = one[2] * puff
				part.CFrame = base * CFrame.new(one[3] * grown)
			end
			return nil
		end, function()
			for _, part in pieces do
				part:Destroy()
			end
			smokePop(fx, fx.part.Position + look:Cross(UP) * 5, 3)
			fed[caster] = nil
		end)
		local floor = floorOf(fx.at)
		fx:flat("ringDouble", { on = fx.part, offset = UP * -2.75, size = 12, color = LILAC, spin = 20, glow = 1.6 })
		fx:flat("markStars", { on = fx.part, offset = UP * -2.8, size = 11, color = VIOLET, glow = 1.4, alpha = 0.4 })
		fx:stream("mote", { rate = 6, area = 3, color = MINT })
		fx:sound("summon", { at = floor, volume = 0.6 })
	end,
	meal = function(fx)
		local from = Paint.where(fx.target) or fx.at
		local pivot = fx.caster:GetPivot()
		local mouth = pivot.Position + pivot.RightVector * 5
		fed[fx.caster] = (fed[fx.caster] or 0) + (fx.data.amount or 8)
		fx:ribbon(function(k)
			return from:Lerp(mouth, k) + UP * math.sin(k * math.pi) * 4 + round(k * 2, 1, 1 - k)
		end, { time = 0.45, width = 1.3, life = 0.35, color = LILAC, tail = MINT, strip = "smoke", ease = true })
		fx:after(0.45, function()
			split(fx, "ringThin", { at = mouth, face = true, size = 4, time = 0.3, color = PINK })
			fx:sound("breath", { at = mouth, volume = 0.5, pitch = 1.5 })
		end)
	end,
}

-- Borrowed Shape --------------------------------------------------------------------------------------------------------------

-- The little leaf on top is always there: that is the tell.
local function leafOn(fx: Fx, high: number)
	fx:flat("leaf", { on = fx.part, offset = UP * high, face = true, size = 1.3, color = MINT, glow = 1.6, bob = 0.08 })
end

local function shape(fx: Fx)
	hide(fx, 1)
	smokePop(fx, fx.at, 3)
	fx:onEnd(function()
		smokePop(fx, fx.part.Position, 3)
	end)
end

Illusion["Borrowed Shape"] = {
	barrel = function(fx)
		shape(fx)
		local wood = Color3.fromHex("8a5a34")
		for i, one in { { -2.1, 2.6 }, { -1, 3.1 }, { 0.1, 3.1 }, { 1.2, 2.6 } } do
			fx:solid({
				on = fx.part,
				cf = CFrame.new(0, one[1] - 0.35, 0),
				size = Vector3.new(one[2], 1.15, one[2]),
				column = true,
				color = wood:Lerp(Color3.fromHex("6d4426"), (i % 2) * 0.5),
				material = M.WoodPlanks,
			})
		end
		for _, high in { -1.95, 0.35 } do
			fx:solid({
				on = fx.part,
				cf = CFrame.new(0, high - 0.1, 0),
				size = Vector3.new(3.2, 0.25, 3.2),
				column = true,
				color = Color3.fromHex("5a5560"),
				material = M.Metal,
			})
		end
		leafOn(fx, 2)
	end,
	lantern = function(fx)
		shape(fx)
		local stone = Color3.fromHex("a7a2ab")
		for _, one in
			{
				{ -2.7, 2.6, 0.6 },
				{ -1.4, 1, 2 },
				{ -0.2, 2.2, 0.4 },
				{ 1.6, 2.8, 0.4 },
				{ 2, 1.6, 0.5 },
			}
		do
			fx:solid({
				on = fx.part,
				cf = CFrame.new(0, one[1], 0),
				size = Vector3.new(one[2], one[3], one[2]),
				color = stone,
				material = M.Slate,
			})
		end
		fx:solid({
			on = fx.part,
			cf = CFrame.new(0, 0.7, 0),
			size = Vector3.new(1.4, 1.4, 1.4),
			color = GOLD,
			material = M.Neon,
			alpha = 0.25,
		})
		fx:light({ on = fx.part, range = 9, color = GOLD })
		leafOn(fx, 2.8)
	end,
	bush = function(fx)
		shape(fx)
		for i = 1, 8 do
			fx:solid({
				on = fx.part,
				cf = CFrame.new(round(i, 8, if i % 2 == 0 then 1.3 else 0.7) + UP * (-1.9 + (i % 3) * 0.7)),
				size = Vector3.one * (1.9 + (i % 3) * 0.3),
				round = true,
				color = Color3.fromHex("4d8a4a"):Lerp(Color3.fromHex("76b85e"), (i % 4) / 4),
				material = M.LeafyGrass,
			})
		end
		leafOn(fx, 1.7)
	end,
	surprise = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pop(fx, at, 2.4)
		fx:flutter("leaf", { at = at, amount = 8, size = 0.8, color = MINT })
		fx:voice("hit", { at = at })
	end,
}

-- Hall of Doors ---------------------------------------------------------------------------------------------------------------

-- Nine doors at once, so each is few pieces: a frame and a corridor of light that runs away inside it.
Illusion["Hall of Doors"] = {
	door = function(fx)
		local floor = Paint.ground(fx.at)
		local cf = CFrame.lookAlong(floor, flatOf(fx.dir))
		local frame = Color3.fromHex("4b2f7d")
		for side = -1, 1, 2 do
			fx:solid({
				cf = cf * CFrame.new(side * 2.4, 4.4, 0),
				size = Vector3.new(0.6, 8.8, 0.9),
				color = frame,
				material = M.Marble,
				rise = 0.35,
			})
		end
		fx:solid({
			cf = cf * CFrame.new(0, 9, 0),
			size = Vector3.new(5.9, 0.45, 1.1),
			color = GOLD,
			material = M.Metal,
			rise = 0.5,
		})
		fx:solid({
			cf = cf * CFrame.new(0, 4.3, 0),
			size = Vector3.new(4.3, 8.6, 0.12),
			color = Color3.fromHex("5a2fb0"),
			material = M.Neon,
			alpha = 0.72,
			rise = 0.4,
		})
		-- Door inside door inside door.
		for i = 1, 2 do
			fx:flat("figureDoor", {
				at = floor + UP * (4.2 - i * 0.4),
				dir = cf.LookVector,
				size = 4.4 - i * 1.3,
				tall = 1.8,
				color = if i == 1 then LILAC else WHITE,
				glow = 1.6,
				alpha = 0.15,
				double = true,
			})
		end
		fx:sound("appear", { at = floor, volume = 0.25 })
	end,
	through = function(fx)
		local from = (fx.data.from or fx.at) :: Vector3
		for _, at in { from, fx.at } do
			split(fx, "ringDouble", { at = at, face = true, size = 6, from = 0.2, time = 0.4, color = LILAC }, 0.35)
			wingbeats(fx, at, 3)
		end
		fx:sound("vanish", { at = from, volume = 0.5 })
		fx:sound("appear", { at = fx.at, volume = 0.6 })
	end,
}

-- Long Arm Dream --------------------------------------------------------------------------------------------------------------

Illusion["Long Arm Dream"] = {
	arms = function(fx)
		-- Sleeves of dream hang from both hands and sway like weed under water.
		for side = -1, 1, 2 do
			local clock = 0
			fx:each(nil, function(_, dt)
				clock += dt
				return nil
			end)
			local function tip(): Vector3
				local pivot = fx.caster:GetPivot()
				local swing =
					Vector3.new(side * (3.6 + math.sin(clock * 2 + side)), -0.6 + math.sin(clock * 1.6) * 0.8, -3)
				return pivot:PointToWorldSpace(swing)
			end
			for i, color in { LILAC, if side < 0 then PINK else CYAN } do
				fx:beam(
					function()
						return fx:hand(if side < 0 then -1 else nil)
					end,
					tip,
					{ width = 1.3 - i * 0.35, color = color, strip = "ribbon", wave = 0.7, alpha = 0.2, taper = false }
				)
			end
			local palm: BasePart = Kit.part("Palm")
			palm.Transparency = 1
			fx:figure("hand", { on = palm, size = 2.2, color = LILAC, alpha = 0.15, glow = 2 })
			fx:each(nil, function()
				palm.CFrame = CFrame.new(tip())
				return nil
			end, function()
				task.delay(0.5, palm.Destroy, palm)
			end)
		end
		fx:flat("ringSoft", { on = fx.part, offset = UP * -2.7, size = 7, color = VIOLET, alpha = 0.3 })
		fx:voice("cast", { volume = 0.7 })
	end,
	stretch = function(fx)
		local dir = flatOf(fx.dir)
		local side = dir:Cross(UP)
		local from = Paint.hand(fx.caster)
		local to = from + dir * fx.radius
		for i = -1, 1 do
			fx:ribbon(function(k)
				local bend = math.sin(k * math.pi * 1.5) * 2.2
				return from:Lerp(to, k) + side * (bend + i * 0.25) + UP * math.sin(k * 7) * 0.4
			end, {
				time = 0.16,
				width = if i == 0 then 1.8 else 1,
				life = 0.28,
				color = if i == 0 then LILAC elseif i < 0 then PINK else CYAN,
				strip = "ribbon",
				ease = true,
			})
		end
		fx:after(0.13, function()
			split(
				fx,
				"figureFist",
				{ at = to, face = true, size = 3.4, from = 0.7, time = 0.25, color = WHITE, glow = 2 },
				0.3
			)
		end)
		fx:sound("dash", { at = from, volume = 0.5, pitch = 1.3 })
	end,
	slap = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pop(fx, at, 2)
		fx:sound("clap", { at = at, volume = 0.6 })
	end,
}

-- Rope or Snake ---------------------------------------------------------------------------------------------------------------

local function coil(fx: Fx, real: boolean)
	local floor, turn = Paint.ground(fx.at), math.rad((fx.id * 47) % 360)
	-- Same coil for all three; the real one breathes, just a little.
	for i = 1, 3 do
		local r = 1.9 - i * 0.4
		for j = 1, 5 do
			local a = turn + (j / 5) * TAU + i * 0.4
			local place = floor + Vector3.new(math.cos(a) * r, 0.1 + i * 0.32, math.sin(a) * r)
			local part = fx:solid({
				cf = CFrame.lookAlong(place, Vector3.new(-math.sin(a), 0, math.cos(a)))
					* CFrame.Angles(math.pi / 2, 0, 0),
				size = Vector3.new(0.5, r * 1.3, 0.5),
				column = true,
				color = if j % 2 == 0 then Color3.fromHex("a8875a") else Color3.fromHex("8b6c46"),
				material = M.Fabric,
			})
			if part and real then
				fx:each(nil, function(_, _, age)
					local swell = 1 + math.max(0, math.sin(age * 2.2)) * 0.14
					part.Size *= Vector3.new(1, swell, swell)
					return nil
				end)
			end
		end
	end
	if fx.mine and real then
		fx:flat("ringThin", { at = floor + UP * 0.12, size = 6, color = MINT, glow = 1.6, spin = 30 })
	end
	fx:puff("mist", { at = floor + UP, amount = 5, color = LILAC, scale = 0.8 })
	fx:onEnd(function(how)
		if how == "bite" then
			local at = floor + UP * 1.4
			for i = -1, 1 do
				fx:ribbon(function(k)
					return at
						+ UP * math.sin(k * math.pi * 0.7) * 5
						+ round(k * 1.4, 1, 1.5 - k, turn)
						+ cameraRight() * i * 0.22
				end, {
					time = 0.2,
					width = 1.5,
					life = 0.4,
					color = if i == 0 then VIOLET elseif i < 0 then PINK else CYAN,
					strip = "ribbon",
				})
			end
			split(
				fx,
				"figureSerpent",
				{ at = at + UP * 3, face = true, size = 7, from = 0.5, time = 0.55, color = LILAC, glow = 2 },
				0.35
			)
			fx:voice("hit", { at = at })
			fx:shake(0.2, at)
		else
			petals(fx, floor + UP, 6, STRAW)
			fx:sound("snap", { at = floor, volume = 0.4 })
		end
	end)
end

Illusion["Rope or Snake"] = {
	rope = function(fx)
		coil(fx, false)
	end,
	snake = function(fx)
		coil(fx, true)
	end,
	bitten = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pop(fx, at, 2.2)
		fx:puff("drop", { at = at, amount = 8, color = MINT })
	end,
}

-- Empty Gate ------------------------------------------------------------------------------------------------------------------

Illusion["Empty Gate"] = {
	-- The open city stands behind you, wide enough that you stay in plain sight in front of it.
	gate = function(fx)
		local pivot = fx.caster:GetPivot()
		local cf = CFrame.lookAlong(Paint.ground(fx.at), flatOf(pivot.LookVector)) * CFrame.new(0, 0, 8)
		local wall = Color3.fromHex("c9b6e8")
		for side = -1, 1, 2 do
			fx:solid({
				cf = cf * CFrame.new(side * 9, 7, 0),
				size = Vector3.new(5, 14, 4),
				color = wall,
				material = M.Limestone,
				alpha = 0.25,
				rise = 0.4,
			})
			fx:solid({
				cf = cf * CFrame.new(side * 9, 14.6, 0),
				size = Vector3.new(6.4, 1, 5.4),
				color = VIOLET,
				material = M.Slate,
				alpha = 0.15,
				rise = 0.5,
			})
			fx:solid({
				cf = cf * CFrame.new(side * 19, 5, 0),
				size = Vector3.new(15, 10, 3),
				color = wall,
				material = M.Limestone,
				alpha = 0.4,
				rise = 0.5,
			})
			-- The two leaves stand open.
			fx:solid({
				cf = cf * CFrame.new(side * 6.2, 5.5, -2.6) * CFrame.Angles(0, side * math.rad(80), 0),
				size = Vector3.new(5, 11, 0.5),
				color = Color3.fromHex("6b4a9c"),
				material = M.WoodPlanks,
				alpha = 0.2,
				rise = 0.4,
			})
			for i = 1, 3 do
				fx:solid({
					cf = cf * CFrame.new(side * (13 + i * 3.6), 10.8, 0),
					size = Vector3.new(1.8, 1.6, 3.2),
					color = wall,
					material = M.Limestone,
					alpha = 0.4,
					rise = 0.6,
				})
			end
			fx:figure(
				"lantern",
				{ at = (cf * CFrame.new(side * 6, 11.6, -2.5)).Position, size = 2.2, color = GOLD, glow = 2, bob = 0.2 }
			)
		end
		fx:solid({
			cf = cf * CFrame.new(0, 13, 0),
			size = Vector3.new(13, 1.6, 3),
			color = VIOLET,
			material = M.Slate,
			alpha = 0.2,
			rise = 0.6,
		})
		-- Something moves behind the walls.
		for i = 1, 4 do
			fx:figure("knight", {
				at = (cf * CFrame.new(-10.5 + i * 4.2, 3.4, 7)).Position,
				size = 6,
				color = DEEP,
				glow = 1,
				alpha = 0.45,
				bob = 0.2,
			})
		end
		fx:stream("mist", { rate = 6, area = 9, color = LILAC, scale = 1.2 })
		if fx.mine then
			fx:tint(Color3.fromHex("d8c8f0"), 0.25)
		end
		fx:voice("cast", { volume = 0.5, pitch = 0.8 })
	end,
	army = function(fx)
		local at = fx.at
		local target = Paint.where(fx.target)
		local dir = if target then flatOf(target - at) else flatOf(fx.caster:GetPivot().LookVector)
		local side = dir:Cross(UP)
		local floor = Paint.ground(at)
		-- The army rushes out past you on both sides and is gone.
		for i = 1, 8 do
			local lane = (if i % 2 == 0 then 1 else -1) * (3 + i * 1.3)
			local rider: BasePart = Kit.part("Soldier")
			rider.Transparency = 1
			local from = floor + side * lane - dir * 9 + UP * 3.2
			rider.CFrame = CFrame.new(from)
			fx:figure(if i % 3 == 0 then "horse" else "knight", {
				on = rider,
				size = 6,
				time = 0.9,
				color = if i % 3 == 1 then PINK elseif i % 3 == 2 then CYAN else LILAC,
				glow = 1.8,
				alpha = 0.2,
			})
			Paint.run(0.9, function(k)
				rider.CFrame = CFrame.new(from + dir * 36 * k + UP * math.abs(math.sin(k * 12 + i)) * 0.7)
				return nil
			end, function()
				rider:Destroy()
			end)
			fx:ribbon(function(k)
				return from + dir * 36 * k
			end, { time = 0.9, width = 1.6, life = 0.3, color = VIOLET, strip = "smoke" })
		end
		fx:lens(-6, 0.1, 4)
		fx:puff("smoke", { at = floor + UP, amount = 14, area = 7, color = VIOLET, scale = 1.2 })
		fx:voice("big", { at = at })
		fx:sound("rumble", { at = at, volume = 0.6 })
		fx:shake(0.4, at)
	end,
}

-- Castle in the Air -----------------------------------------------------------------------------------------------------------

Illusion["Castle in the Air"] = {
	-- It floats a hand above the ground: that is the tell.
	castle = function(fx)
		local a, b = Paint.ground(fx.at), Paint.ground(fx.to)
		local along = b - a
		local cf = CFrame.lookAlong((a + b) / 2 + UP * 0.9, flatOf(along:Cross(UP)))
		local long = along.Magnitude
		local stone = Color3.fromHex("f3e4ff")
		local function block(
			x: number,
			y: number,
			size: Vector3,
			color: Color3,
			alpha: number,
			column: boolean?,
			bright: boolean?
		)
			fx:solid({
				cf = cf * CFrame.new(x, y, 0),
				size = size,
				color = color,
				column = column,
				material = if bright then M.Neon else M.Marble,
				alpha = alpha,
				rise = 0.5,
				sink = 0.5,
			})
		end
		block(0, 4, Vector3.new(long, 8, 1.6), stone, 0.35)
		block(0, 0.1, Vector3.new(long + 2, 0.2, 2), LILAC, 0.55, false, true)
		block(0, 8.2, Vector3.new(long, 0.3, 2.2), GOLD, 0.15)
		for i = -4, 4 do
			block(i * long / 9.5, 9, Vector3.new(1.6, 1.3, 1.6), stone, 0.35)
		end
		for i, x in { -long / 2, -long / 5, long / 5, long / 2 } do
			local tall = if i == 1 or i == 4 then 13 else 16.5
			block(x, tall / 2, Vector3.new(4.4, tall, 4.4), stone, 0.3, true)
			-- Round roofs in steps, a narrower drum on each.
			for step = 1, 4 do
				block(
					x,
					tall + step * 0.9 - 0.4,
					Vector3.new(5.6 - step * 1.25, 0.95, 5.6 - step * 1.25),
					VIOLET,
					0.15,
					true
				)
			end
			fx:flat("figureDoor", {
				at = (cf * CFrame.new(x, tall * 0.68, 2.35)).Position,
				dir = -cf.LookVector,
				size = 1.7,
				tall = 1.8,
				color = GOLD,
				glow = 1.3,
				double = true,
			})
			fx:figure("kite", {
				at = (cf * CFrame.new(x, tall + 5.4, 0)).Position,
				size = 1.8,
				color = if i % 2 == 0 then PINK else CYAN,
				bob = 0.3,
			})
		end
		-- Heat haze along its foot.
		fx:every(0.35, nil, function(i)
			local at = (cf * CFrame.new(((i * 7) % 10 / 10 - 0.5) * long, 0, 0)).Position
			fx:puff("mist", { at = at, amount = 3, area = 3, color = WHITE, scale = 1.2 })
		end)
		fx:mark("shadow", { at = (a + b) / 2, size = long * 0.7, color = VIOLET, alpha = 0.6 })
		fx:voice("cast", { at = cf.Position, volume = 0.7 })
		fx:onEnd(function()
			for i = 1, 5 do
				wingbeats(fx, (cf * CFrame.new((i / 5 - 0.6) * long, 5, 0)).Position, 3, nil, 3)
			end
		end)
	end,
	bent = function(fx)
		split(
			fx,
			"markRipple",
			{ at = fx.at, face = true, size = 6, from = 0.2, time = 0.5, color = CYAN, glow = 2 },
			0.3
		)
		fx:sound("glass_small", { at = fx.at, volume = 0.4 })
	end,
}

-- Straw Army ------------------------------------------------------------------------------------------------------------------

Illusion["Straw Army"] = {
	-- A straw man under a painted coat: from afar it is you.
	straw = function(fx)
		local floor = Paint.ground(fx.at)
		local cf = CFrame.lookAlong(floor, flatOf(fx.caster:GetPivot().LookVector))
		local function bundle(place: CFrame, size: Vector3, color: Color3?)
			fx:solid({
				cf = cf * place,
				size = size,
				column = true,
				color = color or STRAW,
				material = M.Grass,
				rise = 0.25,
			})
		end
		bundle(CFrame.new(0, 1.2, 0), Vector3.new(0.5, 2.4, 0.5), Color3.fromHex("7a5530"))
		bundle(CFrame.new(0, 3.1, 0), Vector3.new(1.9, 2.4, 1.3))
		bundle(CFrame.new(0, 3.2, 0), Vector3.new(2.05, 0.4, 1.45), VIOLET)
		bundle(CFrame.new(0, 3.9, 0) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.7, 4.8, 0.7))
		bundle(CFrame.new(0, 5, 0), Vector3.new(1.2, 1.3, 1.2))
		bundle(CFrame.new(0, 5.65, 0), Vector3.new(2.5, 0.2, 2.5), Color3.fromHex("c99a45"))
		bundle(CFrame.new(0, 5.95, 0), Vector3.new(1.3, 0.5, 1.3), Color3.fromHex("c99a45"))
		fx:figure("mask", { at = (cf * CFrame.new(0, 5, -0.8)).Position, size = 1.2, color = LILAC, glow = 1.6 })
		fx:flat("ringBroken", { at = floor + UP * 0.12, size = 4.4, color = LILAC, spin = 30, glow = 1.4, alpha = 0.3 })
		fx:puff("smoke", { at = floor + UP * 3, amount = 6, color = VIOLET, scale = 0.9 })
		fx:sound("appear", { at = floor, volume = 0.3 })
		fx:onEnd(function()
			fx:flutter("leaf", { at = floor + UP * 3, amount = 8, size = 0.7, speed = 9, color = STRAW })
			fx:puff("dust", { at = floor + UP * 2, amount = 6, color = STRAW })
		end)
	end,
	caught = function(fx)
		split(fx, "glint", { at = fx.at + UP, face = true, size = 3, time = 0.2, color = GOLD }, 0.25)
		fx:flutter("leaf", { at = fx.at, amount = 3, size = 0.5, color = STRAW })
		fx:sound("snap", { at = fx.at, volume = 0.4 })
	end,
	harvest = function(fx)
		fx:gather({ at = fx.at + UP * 3, radius = 6, time = 0.4, color = GOLD, puff = "mote" })
		wingbeats(fx, fx.at + UP * 2, 5, GOLD)
		fx:sound("chime_soft", { at = fx.at, volume = 0.6 })
	end,
}

-- Late Blade ------------------------------------------------------------------------------------------------------------------

Illusion["Late Blade"] = {
	-- Big, loud, bright and false.
	falseCut = function(fx)
		local at = fx.at + UP * 0.4
		for i, color in { PINK, CYAN, WHITE } do
			fx:after((i - 1) * 0.02, function()
				fx:slash({
					at = at + cameraRight() * (i - 2) * 0.3,
					dir = fx.dir,
					radius = 8 - i * 0.3,
					arc = 160,
					tilt = 48,
					width = 2.6 - i * 0.5,
					color = color,
					life = 0.35,
				})
			end)
		end
		fx:sound("dash", { at = at, volume = 0.7 })
		fx:after(0.12, function()
			petals(fx, at + fx.dir * 5, 10)
		end)
		-- The thin glint on the true side.
		fx:flat(
			"glint",
			{ at = at - fx.dir:Cross(UP) * 2 + UP * 0.5, face = true, size = 2, time = 0.35, color = VIOLET, glow = 3 }
		)
	end,
	trueCut = function(fx)
		local at = fx.at + UP * 0.3
		fx:slash({
			at = at,
			dir = fx.dir,
			radius = 8.6,
			arc = 175,
			tilt = -38,
			back = true,
			width = 1.1,
			color = VIOLET,
			life = 0.3,
		})
		fx:slash({
			at = at,
			dir = fx.dir,
			radius = 8.4,
			arc = 175,
			tilt = -38,
			back = true,
			width = 0.35,
			color = WHITE,
			life = 0.22,
		})
		fx:voice("hit", { at = at, pitch = 1.2 })
		fx:shake(0.2, at)
	end,
	cut = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pop(fx, at, 2.6)
		fx:flat(
			"stabStreak",
			{ at = at, face = true, size = 9, tall = 0.35, turn = -35, time = 0.18, color = WHITE, glow = 3 }
		)
		fx:freeze(0.06)
	end,
}

-- Butterfly Dream -------------------------------------------------------------------------------------------------------------

Illusion["Butterfly Dream"] = {
	swarm = function(fx)
		hide(fx, 1)
		local on = fx.part
		smokePop(fx, fx.at, 4)
		for i = 1, 22 do
			local color = if i % 4 == 0 then PINK elseif i % 4 == 1 then CYAN elseif i % 4 == 2 then LILAC else WHITE
			local pace, high, wide = 0.25 + (i % 5) * 0.08, ((i * 7) % 11) / 11 * 4 - 2, 1.4 + ((i * 3) % 7) * 0.45
			butterfly(fx, 0.9 + (i % 3) * 0.25, color, function(age)
				return on.Position
					+ round(i * 2.4 + age * pace * 6, 6, wide + math.sin(age * 2 + i) * 0.6)
					+ UP * (high + math.sin(age * 3 + i) * 0.6)
			end)
		end
		-- The big one in the middle is you.
		butterfly(fx, 2.6, WHITE, function(age)
			return on.Position + UP * math.sin(age * 2.4) * 0.4
		end)
		fx:flat("glow", { on = on, face = true, size = 5, color = LILAC, alpha = 0.45 })
		fx:stream("mote", { rate = 14, area = 2.5, color = MINT })
		fx:sound("wing", { volume = 0.6, pitch = 1.3 })
		fx:hum(nil, 0.4)
	end,
	reform = function(fx)
		local at = fx.at
		fx:flutter("butterfly", {
			at = at,
			amount = 14,
			size = 1.2,
			area = 7,
			speed = 16,
			up = 4,
			inward = true,
			time = 0.4,
			color = LILAC,
			glow = 2,
		})
		split(
			fx,
			"ringDouble",
			{ at = floorOf(at), size = fx.radius * 2.2, from = 0.15, time = 0.45, color = WHITE, glow = 2.2 },
			0.45
		)
		fx:puff("glow", { at = at, amount = 1, scale = 2, color = WHITE })
		fx:puff("streak", { at = at, amount = 20, color = LILAC, scale = 1.2 })
		wingbeats(fx, at, 10, nil, 3)
		fx:voice("big", { at = at, volume = 0.7 })
		fx:shake(0.3, at)
	end,
}

-- Veil of Maya ----------------------------------------------------------------------------------------------------------------

Illusion["Veil of Maya"] = {
	veil = function(fx)
		local floor, r = floorOf(fx.at), fx.radius
		local top = floor + UP * 21
		-- One second to fall: folds of night run from the top down to the ring.
		for i = 1, 10 do
			local foot = floor + round(i, 10, r)
			fx:beam(top + round(i, 10, r * 0.4), foot, {
				width = 3.4,
				color = if i % 2 == 0 then VIOLET else Color3.fromHex("4a2fa8"),
				strip = "stars",
				sag = 3,
				grow = 1,
				alpha = 0.55,
				taper = false,
			})
		end
		fx:flat("ringDouble", { at = floor, size = r * 2.08, from = 1, color = LILAC, glow = 2, spin = 10 })
		fx:flat(
			"markStars",
			{ at = floor, size = r * 1.9, from = 1, color = VIOLET, glow = 1.5, alpha = 0.25, spin = -6, fadeIn = 1 }
		)
		fx:flat(
			"eye",
			{ at = top - UP * 1.5, face = true, size = 6, color = GOLD, glow = 1.8, fadeIn = 0.8, bob = 0.3 }
		)
		fx:every(0.3, nil, function(i)
			fx:flutter("star", {
				at = floor + round(i * 5, 13, r * 0.6) + UP * 13,
				amount = 2,
				size = 1,
				speed = 2,
				up = -4,
				fall = 3,
				time = 2,
				color = if i % 2 == 0 then WHITE else MINT,
			})
		end)
		fx:light({ on = fx.part, range = r + 10, color = VIOLET })
		fx:voice("big", { at = floor, volume = 0.7 })
		fx:hum(nil, 0.4)
	end,
	-- A copy steps up to the enemy and cuts, and cuts nothing.
	feint = function(fx)
		local target = fx.target
		local i = fx.data.amount or 1
		local start = Paint.where(target)
		if not start then
			return
		end
		double(fx, function(age)
			local at = Paint.where(target) or start
			local k = math.min(1, age / 0.3)
			local way = round(i * 3, 8, 7 - 3 * k * k)
			local stand = Paint.ground(at + way) + UP * 3
			return CFrame.lookAlong(stand, -flatOf(way)) * CFrame.Angles(-0.25 * k, 0, 0)
		end, { time = 0.75, edge = 0.8, clear = 0.15 })
		fx:after(0.3, function()
			local at = Paint.where(target) or start
			local way = flatOf(-round(i * 3, 8, 1))
			fx:slash({
				at = at - way * 3,
				dir = way,
				radius = 5,
				arc = 150,
				tilt = if i % 2 == 0 then 50 else -50,
				width = 1.2,
				color = LILAC,
				life = 0.25,
			})
			petals(fx, at, 4)
			fx:sound("breath", { at = at, volume = 0.4, pitch = 1.4 })
		end)
	end,
	step = function(fx)
		fx:ghost({ time = 0.4, color = PINK, alpha = 0.5, drift = cameraRight() * -4 })
		fx:ghost({ time = 0.4, color = CYAN, alpha = 0.5, drift = cameraRight() * 4 })
		fx:sound("vanish", { volume = 0.5 })
	end,
	snap = function(fx)
		local floor = floorOf(fx.at)
		fx:impact()
		fx:sound("snap", { at = floor, volume = 0.9 })
		split(
			fx,
			"ringDouble",
			{ at = floor, size = fx.radius * 2.6, from = 0.6, time = 0.5, color = WHITE, glow = 2.6 },
			0.7
		)
		fx:flutter("shard", {
			at = floor + UP * 8,
			amount = 14,
			size = 1.5,
			area = fx.radius * 0.8,
			speed = 9,
			up = 2,
			fall = 16,
			time = 1.4,
			color = LILAC,
		})
		fx:flutter(
			"star",
			{ at = floor + UP * 6, amount = 10, size = 1.1, area = fx.radius * 0.8, speed = 7, fall = 9, color = GOLD }
		)
		wingbeats(fx, floor + UP * 3, 8, nil, 7)
		fx:shake(0.5, floor)
	end,
	truth = function(fx)
		local at = Paint.where(fx.target) or fx.at
		pop(fx, at, 2.6)
		fx:flat(
			"stabStreak",
			{ at = at, face = true, size = 11, tall = 0.3, turn = 30, time = 0.2, color = WHITE, glow = 3 }
		)
		fx:voice("hit", { at = at })
	end,
}

-- What all of them share ------------------------------------------------------------------------------------------------------

local shared: { [string]: (Fx) -> () } = {
	none = function() end,
	copy = copyLook,
	fooled = function(fx)
		local at = (Paint.where(fx.target) or fx.at) + UP * 3.6
		split(
			fx,
			"ringBroken",
			{ at = at, face = true, size = 2.6, time = 0.6, color = LILAC, spin = 200, glow = 2 },
			0.2
		)
		wingbeats(fx, at, 1)
		fx:sound("paper", { at = at, volume = 0.3, pitch = 1.3 })
	end,
	stained = function(fx)
		fx:aura({ target = fx.target or fx.caster, color = VIOLET, edge = LILAC, fill = 0.75 })
	end,
	asleep = function(fx)
		fx:flat(
			"moon",
			{ on = fx.part, offset = UP * 4.2, face = true, size = 2.2, color = LILAC, glow = 2, bob = 0.35 }
		)
		fx:every(0.6, nil, function()
			fx:flutter(
				"butterfly",
				{ at = fx.part.Position + UP * 2.5, amount = 1, size = 0.8, speed = 2, up = 4, fall = 0, color = MINT }
			)
		end)
	end,
	hit = function(fx)
		pop(fx, Paint.where(fx.target) or fx.at, 1.6)
		fx:voice("hit", { at = fx.at, volume = 0.6 })
	end,
}
for _, looks in Illusion do
	for name, look in shared do
		looks[name] = looks[name] or look
	end
end

return Illusion
