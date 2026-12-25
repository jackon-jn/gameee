--!strict
-- What the Clockwork Titan's effects are made of: loose pieces of the gold machine (great gears, cogs, bolts, teeth),
-- the toothed cut, the drill of the ram, the rocket's flame, and ground that breaks into gear teeth.

local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)
local SlashPath = require(ReplicatedStorage.Shared.SlashPath)

local Machine = {}

Machine.GOLD = Color3.fromRGB(255, 190, 70)
Machine.PALE = Color3.fromRGB(255, 232, 170)
Machine.BLUE = Color3.fromRGB(58, 107, 255)
Machine.HOT = Color3.fromRGB(205, 224, 255)
Machine.INK = Color3.fromRGB(20, 22, 58)
Machine.STEAM = Color3.fromRGB(236, 238, 244)

-- Loose pieces ---------------------------------------------------------------------------------------------------------

-- Uploaded pieces (art/clockworktitan/build.py, view partsgame). Turned about their middle; the great gear's axle is Z,
-- a tooth points along X and moves along Y, a slab lies on its back with its broad end at +X, the flame's tip is at -X.
local MESH: { [string]: { mesh: number, size: Vector3, raw: boolean? } } = {
	Wheel = { mesh = 0, size = Vector3.new(1.994, 1.978, 0.44) },
	Tooth = { mesh = 0, size = Vector3.new(1, 1.04, 0.3) },
	Cog = { mesh = 0, size = Vector3.new(0.98, 1, 0.2) },
	Bolt = { mesh = 0, size = Vector3.new(0.589, 0.9, 0.52) },
	SlabA = { mesh = 0, size = Vector3.new(1, 0.917, 1.022), raw = true },
	SlabB = { mesh = 0, size = Vector3.new(1, 0.834, 0.868), raw = true },
	Flame = { mesh = 0, size = Vector3.new(1, 0.945, 0.914), raw = true },
	Gauge = { mesh = 0, size = Vector3.new(0.997, 0.997, 0.14) },
	Needle = { mesh = 0, size = Vector3.new(0.1, 0.35, 0.15) },
}

local stock: { [string]: MeshPart } = {}
for name, row in MESH do
	task.spawn(function()
		local ok, part = pcall(function(): MeshPart
			local options = { CollisionFidelity = Enum.CollisionFidelity.Box }
			return AssetService:CreateMeshPartAsync(Content.fromAssetId(row.mesh), options)
		end)
		if not ok then
			warn("[ClockworkTitan] piece did not load:", name, part)
			return
		end
		local skins = script.Parent:FindFirstChild("LooseSkins")
		local skin = skins and skins:FindFirstChildOfClass("SurfaceAppearance")
		if skin and not row.raw then
			skin:Clone().Parent = part
		end
		part.Name = name
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.CastShadow = false
		part.Size = row.size
		pcall(ContentProvider.PreloadAsync, ContentProvider, { part })
		stock[name] = part
	end)
end

-- One loose piece, `scale` times its own size; nil while its mesh still loads.
function Machine.piece(name: string, scale: number): MeshPart?
	local first = stock[name]
	if not first then
		return nil
	end
	local part = first:Clone()
	part.Size = MESH[name].size * scale
	part.Parent = Kit.folder()
	return part
end

function Machine.sizeOf(name: string): Vector3
	return MESH[name].size
end

-- Time -----------------------------------------------------------------------------------------------------------------

-- Runs `step(dt, k, t)` every frame for `seconds` (k from 0 to 1), then `done`.
function Machine.run(seconds: number, step: (number, number, number) -> (), done: (() -> ())?)
	local t = 0
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function(dt: number)
		t += dt
		if t < seconds then
			step(dt, t / seconds, t)
			return
		end
		link:Disconnect()
		step(dt, 1, seconds)
		if done then
			done()
		end
	end)
end

function Machine.ease(k: number): number
	return 1 - (1 - math.clamp(k, 0, 1)) ^ 3
end

-- A lock snapping in: goes a little too far and settles.
function Machine.snap(k: number): number
	k = math.clamp(k, 0, 1)
	return 1 + 2.4 * (k - 1) ^ 3 + 1.4 * (k - 1) ^ 2
end

-- Fades a loose piece that would stand before the eye, or between the camera and the wielder's back.
function Machine.clear(part: BasePart)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye, wide = camera.CFrame.Position, part.Size.Magnitude / 2
	local off = part.Position - eye
	local first = ViewAngle.first()
	local seen = (off.Magnitude - wide - (if first then 3 else 7)) / 2
	local char = Players.LocalPlayer.Character
	if first and off.Magnitude < 14 then
		seen = math.min(seen, -1 - off.Y - wide)
	elseif not first and char then
		local back = char:GetPivot().Position - eye
		local along = off:Dot(back.Unit)
		if along < back.Magnitude + 1 then
			seen = math.min(seen, (off - back.Unit * along).Magnitude - wide - 2.6)
		end
	end
	part.LocalTransparencyModifier = 1 - math.clamp(seen, 0, 1)
end

-- Sparks and light -----------------------------------------------------------------------------------------------------

local SPARK: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.16, 0.34, 0.04 },
	life = { 0.25, 0.5 },
	speed = { 14, 34 },
	spread = 26,
	accel = Vector3.new(0, -46, 0),
	drag = 2,
	stretch = 0.85,
	orient = Enum.ParticleOrientation.VelocityParallel,
	emission = 1,
	brightness = 2.6,
	shades = { 0.5, 0, -0.35 },
	alpha = { 0, 0, 0.7 },
	zOffset = 0.4,
}
local PUFF: Kit.Spec = {
	texture = Kit.T.smokeToon,
	size = { 0.5, 1.5, 2.1 },
	life = { 0.35, 0.6 },
	speed = { 9, 18 },
	spread = 12,
	drag = 4,
	rot = { 0, 360 },
	rotSpeed = { -60, 60 },
	emission = 0.15,
	alpha = { 0.35, 0.55, 1 },
}

-- Gold sparks thrown from `at` along `way`.
function Machine.sparks(at: Vector3, way: Vector3, amount: number, speed: number?)
	local fast = speed or 1
	Kit.shoot(SPARK, Kit.facing(at, way.Unit), Machine.GOLD, amount, 14 * fast, 36 * fast)
end

-- White steam let off along `way`: a valve opens.
function Machine.steam(at: Vector3, way: Vector3, amount: number, size: number?)
	if ViewAngle.first() then
		amount = math.ceil(amount / 2)
	end
	Kit.burst(PUFF, Kit.facing(at, way.Unit), Machine.STEAM, size or 1, amount)
end

function Machine.star(at: Vector3, color: Color3, size: number)
	Kit.burst(SoulKit.STAR, CFrame.new(at), color, if ViewAngle.first() then size * 0.32 else size, 1)
end

-- Cogs and bolts that spring out of a blow, spin, fall and are gone.
function Machine.scrap(at: Vector3, way: Vector3, amount: number, size: number, speed: number)
	local first = ViewAngle.first()
	for i = 1, amount do
		local own = size * (0.7 + math.random() * 0.7) * (if first then 0.6 else 1)
		local part = Machine.piece(if i % 3 == 0 then "Bolt" else "Cog", own)
		if not part then
			return
		end
		local whole = part.Size
		local turn, lean = math.random() * math.pi * 2, math.rad(10 + math.random() * 42)
		local out = (Kit.facing(at, way) * CFrame.Angles(0, turn, 0) * CFrame.Angles(lean, 0, 0)).UpVector
		local go = out * speed * (0.6 + math.random() * 0.6)
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
		local start = CFrame.new(at) * CFrame.Angles(turn, lean * 3, 0)
		Machine.run(0.55 + math.random() * 0.25, function(_, k, t)
			local pos = at + go * ((1 - math.exp(-3 * t)) / 3 * 1.6) - Vector3.new(0, 30 * t * t, 0)
			part.CFrame = CFrame.new(pos) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t) * start.Rotation
			part.Size = whole * math.max(1 - k ^ 4, 0.02)
			Machine.clear(part)
		end, function()
			part:Destroy()
		end)
	end
end

-- The rocket's flame -----------------------------------------------------------------------------------------------------

export type Jet = { set: (at: CFrame, power: number) -> (), drop: () -> () }

local DISC: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 1.1, 1.3, 0.9 },
	life = { 0.07, 0.1 },
	speed = { 0, 0 },
	emission = 1,
	brightness = 2.4,
	alpha = { 0.25, 0.3, 1 },
	locked = true,
	zOffset = 0.3,
}
local STREAK: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.3, 0.42, 0.05 },
	life = { 0.12, 0.22 },
	speed = { 20, 38 },
	spread = 7,
	stretch = 0.8,
	orient = Enum.ParticleOrientation.VelocityParallel,
	emission = 1,
	brightness = 2.4,
	shades = { 0.6, 0.1, -0.2 },
	alpha = { 0.1, 0.2, 0.9 },
}

-- A flame that `set` lays at the nozzle every frame (its LookVector is where the flame points), `power` 0 to 1.5: a
-- white core in a blue coat, a glowing disc at the mouth and streaks along the way. `width` is the nozzle's.
function Machine.jet(width: number): Jet
	local coat, core = Machine.piece("Flame", 1), Machine.piece("Flame", 1)
	for part, color in { [coat or false] = Machine.BLUE, [core or false] = Machine.HOT } :: { [any]: Color3 } do
		if part then
			part.Material = Enum.Material.Neon
			part.Color = color
			part.Transparency = 1
		end
	end
	local hub = Kit.part("Jet")
	hub.Size = Vector3.one * 0.1
	local disc = Kit.stream(DISC, CFrame.identity, Machine.HOT, width, 0)
	local streak = Kit.stream(STREAK, CFrame.identity, Machine.BLUE, width, 0)
	local lamp = Instance.new("PointLight")
	lamp.Color = Machine.BLUE
	lamp.Range = 10
	lamp.Brightness = 0
	lamp.Parent = hub
	local jet = {}
	function jet.set(at: CFrame, power: number)
		local on = power > 0.02
		local flicker = 1 + math.noise(os.clock() * 31, width) * 0.35
		local long = width * 4.6 * power * flicker
		local wide = width * (0.75 + 0.35 * math.min(power, 1)) * math.min(power * 3, 1)
		local turn = CFrame.Angles(0, -math.pi / 2, 0) -- the mesh's -X lies along LookVector
		for part, share in { [coat or false] = 1, [core or false] = 0.56 } :: { [any]: number } do
			if part then
				local size = Vector3.new(math.max(long * share, 0.05), math.max(wide * share, 0.05), 0)
				part.Size = Vector3.new(size.X, size.Y, size.Y)
				part.CFrame = at * CFrame.new(0, 0, -size.X / 2) * turn * CFrame.Angles(os.clock() * 24 % 6.283, 0, 0)
				part.Transparency = if not on then 1 elseif share == 1 then 0.45 else 0.05
			end
		end
		hub.CFrame = at * CFrame.new(0, 0, -1)
		-- a blue lamp paints day grass, so it is weak by day
		local clock = game:GetService("Lighting").ClockTime
		lamp.Brightness = math.min(power, 1.2) * (if clock > 6 and clock < 18 then 0.6 else 2.4)
		disc.attachment.WorldCFrame = at
		disc.emitter.Rate = if on then 26 else 0
		streak.attachment.WorldCFrame = Kit.facing(at.Position, at.LookVector)
		streak.emitter.Rate = if on then 60 * power else 0
	end
	local dropped = false
	function jet.drop()
		if dropped then
			return
		end
		dropped = true
		Kit.finish(disc)
		Kit.finish(streak)
		hub:Destroy()
		for _, part in { coat or false, core or false } :: { any } do
			if part then
				part:Destroy()
			end
		end
	end
	return jet
end

-- The toothed cut --------------------------------------------------------------------------------------------------------

type Layer = { width: number, outer: number, colors: { Color3 }, texture: string, light: number, level: number }
local LAYERS: { Layer } = {
	{
		width = 3.9,
		outer = 0.15,
		colors = { Machine.INK, Machine.INK },
		texture = Kit.T.ray,
		light = 0,
		level = 0.55,
	},
	{
		width = 3.4,
		outer = -0.1,
		colors = { Machine.BLUE, Machine.BLUE },
		texture = Kit.T.flameStrip,
		light = 0.9,
		level = 0.85,
	},
	{
		width = 2.1,
		outer = 0.25,
		colors = { Color3.fromRGB(196, 116, 24), Machine.GOLD },
		texture = Kit.T.ray,
		light = 0.45,
		level = 1,
	},
	{
		width = 0.8,
		outer = 0.2,
		colors = { Machine.GOLD, Machine.PALE },
		texture = Kit.T.ray,
		light = 0.9,
		level = 1,
	},
}
local JOINTS, TEETH = 8, 13
local WIDEST, LEAST, OPEN, LINGER = math.rad(235), math.rad(165), 0.55, 0.3
local EYE_GAP, EYE_RADIUS, EYE_SWEEP, EYE_WIDTH = 2.5, 1.9, math.rad(150), 0.3

-- How broad the cut is along its way: nothing at the tail, full near the head, a point at the very end.
local function outline(k: number): number
	return (k / 0.65) ^ 1.3 * (math.max(1 - k, 0) / 0.35) ^ 0.7
end

-- In first person the cut is a small crescent before the eye, along the way the hammer goes across the screen.
local function beforeEye(eye: CFrame, swing: CFrame, radius: number): CFrame
	local run = eye:VectorToObjectSpace(swing.YVector) * Vector3.new(1, 1, 0)
	run = if run.Magnitude > 0.15 then run.Unit else -Vector3.xAxis
	local belly = Vector3.new(-run.Y, run.X, 0)
	if belly:Dot(eye:PointToObjectSpace(swing * Vector3.new(radius, 0, 0))) < 0 then
		belly = -belly
	end
	local out = (belly * 0.92 - Vector3.zAxis * 0.39).Unit
	local middle = Vector3.new(0, 0, -EYE_GAP) - belly * EYE_RADIUS * 0.3
	return eye * CFrame.fromMatrix(middle, out, run)
end

-- A crescent that the hammer's head bites out of the air tooth by tooth: gold teeth lock in behind the head, bound by
-- a gold ribbon with the rocket's blue on its inner side, then spring off one after another from the tail.
function Machine.cut(root: BasePart, path: SlashPath.Path, swing: number, width: number)
	if path.thrust then
		Machine.drill(root, path, swing, width)
		return
	end
	local sweep = math.clamp(path.sweep, LEAST, WIDEST) -- the head end stays where the hammer stops
	local frame = path.frame * CFrame.Angles(0, 0, (path.sweep - sweep) / 2)
	local camera = workspace.CurrentCamera
	local view = if camera
		then root.CFrame:VectorToObjectSpace(camera.CFrame.Position - (root.CFrame * frame).Position).Unit
		else Vector3.zAxis
	local seen, axle = frame.ZVector:Dot(view), frame.ZVector:Cross(view)
	if math.abs(seen) < OPEN and axle.Magnitude > 1e-3 then -- edge-on: opened toward the eye
		local turn = math.asin(OPEN) - math.asin(math.abs(seen))
		local middle = frame.Position
		frame = CFrame.fromAxisAngle(axle.Unit, if seen < 0 then -turn else turn) * frame.Rotation + middle
	end
	local edge, thick = path.radius * 1.08, 1
	if camera and ViewAngle.first() then
		sweep, edge, thick = EYE_SWEEP, EYE_RADIUS, EYE_WIDTH
		width *= EYE_WIDTH
		frame = root.CFrame:ToObjectSpace(beforeEye(camera.CFrame, root.CFrame * path.frame, path.radius))
	end

	local hub = Kit.part("Cut")
	hub.Size = Vector3.one * 0.1
	local strips = {}
	for i, layer in LAYERS do
		local points, beams = {}, {}
		for j = 1, JOINTS + 1 do
			local point = Instance.new("Attachment")
			point.Parent = hub
			points[j] = point
		end
		for j = 1, JOINTS do
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = points[j], points[j + 1]
			beam.FaceCamera = false
			beam.Segments = 8
			beam.Texture = layer.texture
			beam.TextureMode = Enum.TextureMode.Stretch
			beam.TextureSpeed = 0
			beam.TextureLength = 1 / JOINTS
			beam:SetTextureOffset((j - 1) / JOINTS)
			beam.LightEmission = layer.light
			beam.LightInfluence = 0
			beam.Brightness = if layer.light == 0 then 1 else 1.7
			beam.ZOffset = 0.05 * i
			beam.Color = ColorSequence.new(
				layer.colors[1]:Lerp(layer.colors[2], (j - 1) / JOINTS),
				layer.colors[1]:Lerp(layer.colors[2], j / JOINTS)
			)
			beam.Parent = hub
			beams[j] = beam
		end
		strips[i] = { layer = layer, points = points, beams = beams }
	end
	hub.Parent = Kit.folder()
	local teeth = {}
	for i = 1, TEETH do
		local tooth = Machine.piece("Tooth", 1)
		if tooth then
			tooth.Transparency = 1
			table.insert(teeth, { part = tooth, k = (i - 0.5) / TEETH, drift = 0.6 + math.random() * 0.8 })
		end
	end

	-- X runs out through the head, Y along its way, Z is the axle
	local function spot(k: number, r: number): CFrame
		local turn = (k - 0.5) * sweep
		local out = Vector3.new(math.cos(turn), math.sin(turn), 0)
		return CFrame.fromMatrix(out * r, Vector3.new(-out.Y, out.X, 0), Vector3.zAxis)
	end
	local long = sweep * edge / TEETH
	local life = swing + LINGER
	Machine.run(life, function(_, _, t)
		local base = root.CFrame * frame
		hub.CFrame = base
		local head = math.min(t / swing, 1)
		local late = math.clamp((t - swing * 0.9) / (life - swing * 0.9), 0, 1)
		local tail = math.min(late ^ 1.8, head)
		local full = width * math.clamp((head - tail) * 2.2, 0, 1)
		local gone = math.clamp((t - swing) / LINGER, 0, 1)
		local arc = math.max((head - tail) / JOINTS * sweep, 1e-3)
		for _, strip in strips do
			local layer = strip.layer
			local before, faint = 0, 1
			for j = 1, JOINTS + 1 do
				local k = (j - 1) / JOINTS
				local wide = 0.82 * layer.width * full * outline(k)
				local r = edge + layer.outer * width - wide / 2
				strip.points[j].CFrame = spot(tail + (head - tail) * k, r)
				local alpha = 1 - layer.level * math.clamp(k * 3 + 0.15 - gone, 0, 1) * (1 - gone ^ 3)
				if j > 1 then
					local beam = strip.beams[j - 1]
					beam.CurveSize0 = 4 / 3 * math.tan(arc / 4) * r
					beam.CurveSize1 = beam.CurveSize0
					beam.Width0, beam.Width1 = before, wide
					beam.Transparency = NumberSequence.new(faint, alpha)
				end
				before, faint = wide, alpha
			end
		end
		for _, tooth in teeth do
			local part, k = tooth.part, tooth.k
			local since = t - k * swing
			if since < 0 then
				continue
			end
			local off = math.clamp((late - k * 0.55) / 0.45, 0, 1) -- the tail lets go first
			local big = width * (0.35 + 0.95 * outline(math.min(k + 0.12, 0.9))) * Machine.snap(since / 0.07)
			big *= 1 - off ^ 2
			part.Size = Vector3.new(big * 1.1, long * 1.1 * (1 - off * 0.7), 0.42 * thick * (1 - off * 0.6))
			part.CFrame = base
				* spot(k, edge + big * 0.35 + off * tooth.drift * 1.6 * thick)
				* CFrame.Angles(0, 0, off * tooth.drift * 1.4)
			part.Transparency = off ^ 2
		end
	end, function()
		hub:Destroy()
		for _, tooth in teeth do
			tooth.part:Destroy()
		end
	end)
end

-- The ram's cut: teeth on a turning screw that bores ahead and runs to a point, the rocket's blue behind it.
function Machine.drill(root: BasePart, path: SlashPath.Path, swing: number, width: number)
	local first = ViewAngle.first()
	local small = if first then 0.42 else 1
	local long = path.radius * 1.25 * (if first then 0.8 else 1)
	local frame = path.frame
	local camera = workspace.CurrentCamera
	if first and camera then
		frame = root.CFrame:ToObjectSpace(camera.CFrame * CFrame.new(0.9, -0.9, -2.4) * CFrame.Angles(0.06, 0.1, 0))
	end
	local teeth = {}
	for i = 1, 16 do
		local tooth = Machine.piece("Tooth", 1)
		if tooth then
			tooth.Transparency = 1
			table.insert(teeth, { part = tooth, k = (i - 0.5) / 16 })
		end
	end
	local jet = Machine.jet(1.5 * small * width)
	local life = swing + 0.28
	Machine.run(life, function(_, _, t)
		local base = root.CFrame * frame
		local out = Machine.ease(t / (swing * 0.9))
		local gone = math.clamp((t - swing) / 0.28, 0, 1)
		for _, tooth in teeth do
			local k = tooth.k
			if k > out then
				continue
			end
			local fly = gone ^ 2 * 1.4
			local r = (0.25 + 1.35 * (1 - k) ^ 0.8) * width * small + fly * small
			local turn = k * math.pi * 4.6 + t * 17
			local big = (0.45 + 0.75 * (1 - k)) * width * small * (1 - gone ^ 2)
			tooth.part.Size = Vector3.new(big, big * 1.25, 0.4 * small)
			-- out from the axis, its way along the turn, leaning forward like the thread of a screw
			tooth.part.CFrame = base
				* CFrame.new(0, 0, -long * (0.18 + 0.9 * k) - gone * 1.5 * small)
				* CFrame.Angles(0, 0, turn)
				* CFrame.new(r, 0, 0)
				* CFrame.Angles(0, math.rad(38), 0)
			tooth.part.Transparency = gone ^ 2
		end
		-- the coat of the shot: blue that starts at the hammer and runs to the drill's point
		jet.set(
			base * CFrame.new(0, 0, -long * 0.12),
			math.max(out * (1 - gone) * 0.95 * long / (6.9 * small * width), 0)
		)
	end, function()
		jet.drop()
		for _, tooth in teeth do
			tooth.part:Destroy()
		end
	end)
end

-- Ground ---------------------------------------------------------------------------------------------------------------

-- The ground breaks into the shape of a gear: slabs like teeth burst up round the blow, tilt outward and stay a while.
function Machine.gearCrater(floor: Kit.Floor, radius: number, amount: number, linger: number)
	local start = math.random() * math.pi
	local camera = workspace.CurrentCamera
	local view = if camera then (camera.CFrame.Position - floor.position) * Vector3.new(1, 0, 1) else Vector3.zero
	for i = 1, amount do
		local angle = start + i / amount * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		if view.Magnitude > 0.1 and view.Magnitude < 32 and out:Dot(view.Unit) > 0.3 then
			continue -- it would stand in front of the camera
		end
		local wide = 2 * math.pi * radius / amount * 0.8
		local slab = Machine.piece(if i % 2 == 0 then "SlabA" else "SlabB", 1)
		if not slab then
			return
		end
		slab.Size = Vector3.new(radius * 0.52, 0.5 + radius * 0.12, wide * (0.9 + math.random() * 0.2))
		slab.Color = floor.color:Lerp(Color3.fromRGB(70, 60, 50), 0.15 + math.random() * 0.25)
		slab.Material = floor.material
		slab.CastShadow = true
		local lean = math.rad(16 + math.random() * 16)
		local place = CFrame.fromMatrix(floor.position + out * radius * 0.82, out, Vector3.yAxis)
		local high = slab.Size.Y
		local delay = math.random() * 0.03
		Machine.run(linger + 0.5, function(_, _, t)
			local up = math.clamp((t - delay) / 0.1, 0, 1)
			local over = math.sin(math.clamp((t - delay) / 0.26, 0, 1) * math.pi) * 0.7
			local sink = math.clamp((t - linger) / 0.5, 0, 1) ^ 2
			local y = -high * 0.75 + (up * 0.75 + 0.05 - sink * 0.9) * high + over
			slab.CFrame = place * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, lean * up + over * 0.25)
			Machine.clear(slab)
		end, function()
			slab:Destroy()
		end)
	end
end

-- Stones of the ground thrown up and out.
function Machine.fling(floor: Kit.Floor, amount: number, speed: number, size: number)
	for i = 1, amount do
		local stone = Machine.piece(if i % 2 == 0 then "SlabA" else "SlabB", 1)
		if not stone then
			return
		end
		local r = math.random()
		local angle = (i + math.random() * 0.7) / amount * math.pi * 2
		local whole = Vector3.new(0.6 + 0.3 * r, 0.5 + 0.3 * r, 0.7) * size
		stone.Color = floor.color:Lerp(Color3.fromRGB(70, 60, 50), 0.35 * r)
		stone.Material = floor.material
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local go = (out * (0.35 + 0.5 * math.random()) + Vector3.new(0, 0.6 + 0.4 * math.random(), 0)) * speed
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 18
		Machine.run(0.7 + 0.25 * r, function(_, k, t)
			stone.CFrame = CFrame.new(floor.position + go * t - Vector3.new(0, 48 * t * t, 0))
				* CFrame.Angles(spin.X * t + angle, spin.Y * t, spin.Z * t)
			stone.Size = whole * math.max(1 - k ^ 4, 0.02)
			Machine.clear(stone)
		end, function()
			stone:Destroy()
		end)
	end
end

return Machine
