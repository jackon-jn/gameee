--!strict
-- The solid lava and basalt of the Magma Heart: pieces from art/magmaheart/effects.py that grow, cool from orange to
-- dark stone, and break up. One loop moves all of them.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)
local ViewAngle = require(script.Parent.Parent.Parent.ViewAngle)

local Lava = {}

local MOST = 260 -- pieces at once; more are left out
local GRAVITY = 70

type Shape = { id: number, size: Vector3, middle: Vector3 } -- `middle` from the piece's own origin (the floor under it)
type Move = (part: MeshPart, age: number, dt: number) -> ()
export type Job = { part: MeshPart, age: number, life: number, step: Move } -- set `life` to 0 to end it early

local function shape(id: number, x: number, y: number, z: number, mx: number, my: number, mz: number): Shape
	return { id = id, size = Vector3.new(x, y, z), middle = Vector3.new(mx, my, mz) }
end

local SHAPES: { [string]: Shape } = {
	ColumnsA = shape(103996162745985, 2.73, 5.25, 2.83, -0.037, 2.023, -0.002),
	ColumnsB = shape(97359500127920, 1.89, 4.75, 2.89, -0.453, 1.775, 0.038),
	CrackHot = shape(136176995886340, 18.48, 0.16, 17.37, -0.444, 0.08, 0.978),
	CrackWide = shape(104689646074335, 18.48, 0.1, 17.37, -0.444, 0.05, 0.978),
	Flake1 = shape(90823880056068, 0.49, 0.19, 1.14, 0, 0, 0),
	Flake2 = shape(117305226326601, 0.49, 0.21, 1.32, 0, 0, 0),
	Flake3 = shape(133746050307079, 0.45, 0.17, 1.24, 0, 0, 0),
	GushDeep = shape(75590875659677, 7.68, 11.87, 7.21, 0.244, 5.934, -0.015),
	GushHot = shape(78025319546700, 3.31, 11.31, 3.61, -0.038, 5.656, -0.108),
	RockA = shape(111568590379207, 0.81, 0.65, 0.96, 0, 0, 0),
	RockB = shape(134334652871014, 1.03, 0.6, 0.75, 0, 0, 0),
	SplashDeep = shape(116661026477898, 5.16, 2.68, 5.64, 0.039, 1.34, 0.226),
	SplashHot = shape(133981640786190, 2.08, 1.92, 3.09, -0.343, 0.962, -0.215),
	Tile = shape(125246954064059, 0.97, 0.48, 0.81, 0, 0, 0), -- a hexagon, Y is its thickness
	Wave = shape(96584272959250, 0.862, 0.409, 7.1, 0.005, -0.012, 0.039), -- the slash, bent by Wave.luau
}
local SKIN = script.Parent.Skins.Lava :: SurfaceAppearance
local COLD, HOT = Color3.new(0.6, 0.55, 0.55), Color3.new(1, 1, 1) -- over the picture of the skin
local HEATS = { 0, 0.4, 0.7, 1 } -- of the pieces without a skin
local COLORS = {
	Color3.new(0.17, 0.14, 0.17),
	Color3.new(0.7, 0.2, 0.04),
	Color3.new(0.85, 0.26, 0.04),
	Color3.new(1, 0.39, 0.07),
}
local GLOWS = 0.4 -- below this heat a piece is stone

local pieces: { [string]: MeshPart } = {}
local jobs: { Job } = {}
local looping = false

-- Gets every piece once, so the first blow already has them.
function Lava.load()
	for name, one in SHAPES do
		if one.id == 0 or pieces[name] then
			continue
		end
		local ok, part = pcall(function(): MeshPart
			return AssetService:CreateMeshPartAsync(
				Content.fromAssetId(one.id),
				{ CollisionFidelity = Enum.CollisionFidelity.Box }
			)
		end)
		if ok then
			part.Name = name
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			part.CastShadow, part.Massless = false, true
			part.Color = COLORS[1] -- seen only while the skin is still loading
			SKIN:Clone().Parent = part
			pieces[name] = part
		else
			warn(`[MagmaHeart] {name}: {part}`)
		end
	end
	local list: { Instance } = {}
	for _, part in pieces do
		table.insert(list, part)
	end
	ContentProvider:PreloadAsync(list)
end

function Lava.color(heat: number): Color3
	for i = 2, #HEATS do
		if heat <= HEATS[i] then
			local k = (heat - HEATS[i - 1]) / (HEATS[i] - HEATS[i - 1])
			return COLORS[i - 1]:Lerp(COLORS[i], math.clamp(k, 0, 1))
		end
	end
	return COLORS[#COLORS]
end

function Lava.heat(part: BasePart, heat: number)
	local skin = part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		heat = math.clamp(heat, 0, 1)
		skin.EmissiveStrength = 3.2 * heat ^ 1.5
		skin.Color = COLD:Lerp(HOT, math.min(heat * 1.5, 1))
		return
	end
	part.Color = Lava.color(heat)
	part.Material = if heat > GLOWS then Enum.Material.Neon else Enum.Material.Basalt
end

-- Puts a piece with its own origin at `frame`, `x`, `y`, `z` times its size.
function Lava.put(part: BasePart, frame: CFrame, x: number, y: number?, z: number?)
	local one = SHAPES[part.Name]
	local scale = Vector3.new(x, y or x, z or x)
	part.Size = one.size * scale
	part.CFrame = frame * CFrame.new(one.middle * scale)
end

-- A loose piece, or nil while it is not loaded. The caller owns it. `plain`: without its skin, for a seam of even glow.
function Lava.piece(name: string, plain: boolean?): MeshPart?
	local from = pieces[name]
	local part = if from then from:Clone() else nil
	if part and plain then
		part:ClearAllChildren()
	end
	return part
end

-- Every piece, almost invisible before the camera for some seconds: a picture that was never drawn is white at first.
-- One lava piece stays for good, because the engine drops the skin's pictures when nothing in the world wears them.
function Lava.warm(more: { BasePart })
	local parts = more
	for _, piece in pieces do
		table.insert(parts, 1, piece:Clone())
	end
	for _, part in parts do
		part.Anchored, part.CanCollide, part.CanQuery, part.CastShadow = true, false, false, false
		part.Size *= 0.6 / part.Size.Magnitude
		part.Transparency, part.LocalTransparencyModifier = 0.98, 0
		part.Parent = Kit.folder()
	end
	local link = RunService.PreRender:Connect(function()
		for i, part in parts do
			part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new((i % 7 - 3) * 0.5, (i // 7 - 2) * 0.5, -6)
		end
	end)
	task.delay(10, function()
		link:Disconnect()
		for i = #parts, 2, -1 do
			parts[i]:Destroy()
		end
		local last = parts[1]
		last.Size *= 0.1
		RunService.PreRender:Connect(function()
			last.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
		end)
	end)
end

local function step(dt: number)
	for i = #jobs, 1, -1 do
		local job = jobs[i]
		job.age += dt
		if job.age >= job.life then
			table.remove(jobs, i)
			job.part:Destroy()
		elseif job.age >= 0 then
			job.step(job.part, job.age, dt)
			if job.part.Parent == nil then
				job.part.Parent = Kit.folder()
			end
		end
	end
end

-- Moves a loose part for `life` seconds after `wait`, then destroys it; `move` places it every frame.
function Lava.run(part: MeshPart, wait: number, life: number, move: Move): Job
	local job: Job = { part = part, age = -wait, life = life, step = move }
	table.insert(jobs, job)
	if not looping then
		looping = true
		RunService.PreRender:Connect(step)
	end
	return job
end

-- Whether there is room for `extra` pieces. Slashes ask, so that the summon always finds room.
function Lava.room(extra: number): boolean
	return #jobs + extra < MOST
end

function Lava.show(name: string, wait: number, life: number, move: Move, plain: boolean?): Job?
	local part = if #jobs < MOST then Lava.piece(name, plain) else nil
	return if part then Lava.run(part, wait, life, move) else nil
end

local function between(a: number, b: number): number
	return a + (b - a) * math.random()
end

function Lava.turned(): CFrame
	return CFrame.Angles(between(0, 6.28), between(0, 6.28), between(0, 6.28))
end

-- 0 to 1 with a little too much on the way.
function Lava.spring(k: number): number
	k = math.clamp(k, 0, 1) - 1
	return 1 + 2.4 * k * k * k + 1.4 * k * k
end

export type Throw = {
	at: Vector3,
	way: Vector3, -- main direction and speed
	loose: number, -- how much the speed of each one differs, studs per second
	amount: number,
	size: number,
	heat: number,
	life: number?,
	wait: number?,
	names: { string }?,
	floor: number?, -- height at which they come to lie
}
local ROCKS = { "RockA", "RockB" }
Lava.FLAKES = { "Flake1", "Flake2", "Flake3" }

-- Throws loose pieces that turn, fall, cool to stone, lie still and shrink away.
function Lava.throw(t: Throw)
	local names = t.names or ROCKS
	for _ = 1, t.amount do
		local pos = t.at
		local speed = t.way + Vector3.new(between(-1, 1), between(-0.6, 1), between(-1, 1)) * t.loose
		local turn, spin = Lava.turned(), Vector3.new(between(-9, 9), between(-9, 9), between(-9, 9))
		local size = t.size * between(0.5, 1.15)
		local life = (t.life or 1.1) * between(0.75, 1.2)
		local heat = t.heat * between(0.8, 1.1)
		Lava.show(names[math.random(#names)], (t.wait or 0) + between(0, 0.04), life, function(part, age, dt)
			if t.floor and pos.Y <= t.floor + size * 0.2 and speed.Y < 0 then
				speed = Vector3.zero
			else
				speed -= Vector3.yAxis * GRAVITY * dt
				pos += speed * dt
				turn *= CFrame.Angles(spin.X * dt, spin.Y * dt, spin.Z * dt)
			end
			local k = age / life
			local far = (pos - workspace.CurrentCamera.CFrame.Position).Magnitude
			part.LocalTransparencyModifier = if far < 4 then 1 else 0
			-- before the own eyes a near one would be a large flat blot
			local seen = if ViewAngle.first() then math.clamp((far - 4) / 8, 0.05, 1) else 1
			Lava.put(part, CFrame.new(pos) * turn, size * seen * math.min(1, (1 - k) * 4))
			Lava.heat(part, heat * (1 - k * 1.5))
		end)
	end
end

function Lava.frame(floor: Kit.Floor, turn: number): CFrame
	local side = floor.normal:Cross(Vector3.zAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	return CFrame.fromMatrix(floor.position, side, floor.normal) * CFrame.Angles(0, turn, 0)
end

-- The ground splits open round `frame` and closes as cold stone: a wide dark gash with the lava in it.
function Lava.crack(frame: CFrame, size: number, open: number, life: number, hot: number, peak: number?)
	for _, name in { "CrackWide", "CrackHot" } do
		local core = name == "CrackHot"
		Lava.show(name, 0, life, function(part, age)
			local k = 1 - (1 - math.clamp(age / open, 0, 1)) ^ 3
			local left = math.clamp((life - age) / 0.6, 0, 1)
			local up = 0.6 + 0.4 * left
			-- cooling, but with a flash of heat at `peak`
			local heat = hot * (1 - 0.9 * math.clamp((age - (peak or 0) - 0.25) / (life - (peak or 0) - 0.8), 0, 1))
			if peak then
				heat = if age < peak then hot * (0.6 + 0.4 * (age / peak) ^ 2) else heat
			end
			Lava.put(
				part,
				frame * CFrame.new(0, -0.06 + 0.06 * left, 0),
				size * k * (if core then left ^ 0.3 else 1),
				up
			)
			Lava.heat(part, if core then heat else heat * 0.6)
			part.Transparency = 1 - left
		end)
	end
end

export type Rim = {
	middle: Vector3,
	radius: number,
	amount: number,
	open: Vector3, -- the ring is open toward this side
	big: number,
	from: number, -- seconds until the first column
	every: number,
	blast: number, -- until then they glow at the foot, then they flash and cool
	sink: number,
}

-- A ring of basalt columns that shoots out of the ground one after another, leans outward and sinks back.
function Lava.rim(r: Rim)
	local turn = between(0, 6.28)
	for i = 1, r.amount do
		local angle = turn + i / r.amount * 6.283
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		if out:Dot(r.open) > 0.7 then
			continue
		end
		local floor = Kit.floor(r.middle + out * r.radius * between(0.94, 1.05) + Vector3.yAxis * 2)
		if not floor then
			continue
		end
		local size = between(0.72, 1.08) * r.big
		local frame = CFrame.fromMatrix(floor.position, out, Vector3.yAxis) * CFrame.Angles(0, 0, -between(0.2, 0.42))
		local spin = CFrame.Angles(0, between(0, 6.28), 0)
		local wait = r.from + r.every * i
		Lava.show(if i % 2 == 0 then "ColumnsA" else "ColumnsB", wait, r.sink + 0.8 - wait, function(part, age)
			local now = age + wait
			local up = Lava.spring(age / 0.16)
			local down = math.clamp((now - r.sink) / 0.75, 0, 1) ^ 2
			Lava.put(part, frame * CFrame.new(0, -5.2 * size * (1 - up + down), 0) * spin, size)
			Lava.heat(part, if now < r.blast then 0.5 else 0.75 * (1 - (now - r.blast) * 1.4))
		end)
	end
end

-- Lava that shoots up at `frame` and falls back into itself: `wide` and `high` times the piece.
function Lava.gush(frame: CFrame, wait: number, wide: number, high: number, life: number)
	for _, name in { "GushDeep", "GushHot" } do
		local core = name == "GushHot"
		local start = between(0, 6.28)
		Lava.show(name, wait, life, function(part, age)
			local up = Lava.spring(age / 0.2)
			local sink = math.clamp((age - life * 0.5) / (life * 0.5), 0, 1)
			local churn = 1 + 0.07 * math.sin(age * 31 + start)
			local w = wide * (0.45 + 0.55 * up) * (1 - 0.75 * sink ^ 1.5) * (if core then 1.35 else 1)
			local h = high * up * churn * (1 - 0.85 * sink ^ 2) * (if core then 0.82 else 1)
			Lava.put(part, frame * CFrame.Angles(0, start + age * 2.2, 0), w / churn, h, w / churn)
			Lava.heat(part, (if core then 1 else 0.8) * (1 - 0.7 * sink))
			part.Transparency = 0.8 * math.clamp((sink - 0.8) / 0.2, 0, 1)
		end)
	end
end

-- A splash that opens along the up vector of `frame`.
function Lava.splash(frame: CFrame, size: number, hot: number)
	for _, name in { "SplashDeep", "SplashHot" } do
		local core = name == "SplashHot"
		local life = if core then 0.26 else 0.36
		Lava.show(name, 0, life, function(part, age)
			local k = age / life
			local out = 0.35 + 0.65 * (1 - (1 - math.min(age / 0.09, 1)) ^ 3) + 0.25 * k
			local thin = 1 - math.clamp((k - 0.45) / 0.55, 0, 1) ^ 1.5 * 0.92
			Lava.put(part, frame, size * out, size * out * thin, size * out)
			Lava.heat(part, (if core then 1 else 0.8) * hot * (1 - 0.7 * k * k))
		end)
	end
end

return Lava
