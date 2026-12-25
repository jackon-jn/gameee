--!strict
-- What the Dark Star is made of on this client: black holes with a ring of falling fire, rings of light that turn round
-- them, star dust that falls inward, and the burst when a hole gives way. init.luau, Worn.luau and Storm.luau use them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local AssetService = game:GetService("AssetService")

local SlashPath = require(ReplicatedStorage.Shared.SlashPath)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local ViewAngle = require(Client.ViewAngle)
local WeaponModels = require(Client.WeaponModels)

local Gravity = {}

Gravity.ID = "DarkStar"
Gravity.HEAD = Vector3.new(0, 3.05, 0) -- the hole, seen from the hand
Gravity.GOLD = Color3.fromRGB(255, 134, 34)
Gravity.PALE = Color3.fromRGB(255, 214, 140)
Gravity.VIOLET = Color3.fromRGB(150, 58, 255)
Gravity.MAGENTA = Color3.fromRGB(240, 52, 190)
Gravity.DEEP = Color3.fromRGB(58, 14, 120)
local GOLD, PALE, VIOLET, MAGENTA, DEEP = Gravity.GOLD, Gravity.PALE, Gravity.VIOLET, Gravity.MAGENTA, Gravity.DEEP

local AXIS = Vector3.new(-0.242, 0.395, -0.886).Unit -- the ring of fire in the head turns about it
local STRIP = Kit.T.flameStrip
local BOULDER = "rbxassetid://77540803402899" -- the mesh of Boulder_C, the rock of the map (Systems/Mining/Rocks)
local G4 = Enum.ParticleFlipbookLayout.Grid4x4
local ALONG = Enum.ParticleOrientation.VelocityParallel

-- Runs `step` (dt, 0..1, seconds so far) every frame for `seconds`, then `done`.
function Gravity.run(seconds: number, step: (dt: number, k: number, t: number) -> (), done: (() -> ())?)
	local t = 0
	local link: RBXScriptConnection
	local function tick(dt: number)
		t += dt
		if t >= seconds then
			link:Disconnect()
			step(dt, 1, seconds)
			if done then
				done()
			end
			return
		end
		step(dt, t / seconds, t)
	end
	link = RunService.Heartbeat:Connect(tick)
end

function Gravity.ease(k: number): number
	return 1 - (1 - math.clamp(k, 0, 1)) ^ 3
end

-- Star dust -----------------------------------------------------------------------------------------------------------

local DUST: Kit.Spec = { -- grains of light
	texture = Kit.T.dot,
	size = { 0.1, 0.22, 0.05 },
	life = { 0.45, 0.75 },
	speed = { 1, 1 },
	emission = 1,
	brightness = 3,
	shades = { 0.3, 0 },
	alpha = { 1, 0, 0 },
	locked = true,
}
local INFALL: Kit.Spec = { -- lines of light, drawn out by their fall
	texture = "rbxassetid://15287960804",
	size = { 0.2, 0.75, 0.25 },
	life = { 0.24, 0.34 },
	speed = { 1, 1 },
	orient = ALONG,
	emission = 1,
	brightness = 2.6,
	shades = { 0.4, 0 },
	alpha = { 1, 0, 0.2 },
	locked = true,
}
local NEBULA: Kit.Spec = { -- a cloud of coloured gas that thins out
	texture = "rbxassetid://13013256540",
	grid = G4,
	size = { 1.6, 3.6, 4.4 },
	life = { 0.55, 1.2 },
	speed = { 3, 11 },
	spread = 180,
	drag = 4,
	rot = { 0, 360 },
	rotSpeed = { -50, 50 },
	emission = 0.45,
	brightness = 1.5,
	shades = { 0.35, 0, -0.5 },
	alpha = { 0.15, 0.4, 1 },
	zOffset = -0.5,
}
local TWINKLE: Kit.Spec = { -- small four-pointed stars that come and go
	texture = "rbxassetid://13711999895",
	size = { 0, 0.85, 0.2, 0.6, 0 },
	life = { 0.5, 1.1 },
	speed = { 1, 5 },
	spread = 180,
	drag = 3,
	rot = { -12, 12 },
	emission = 1,
	brightness = 2.6,
	shades = { 0.5, 0.1 },
	alpha = { 0, 0 },
	zOffset = 0.5,
}
Gravity.NEBULA, Gravity.TWINKLE = NEBULA, TWINKLE

local STREAM: Kit.Spec = { -- grains torn out of something and drawn away
	texture = Kit.T.dot,
	size = { 0.2, 0.5, 0.08 },
	life = { 0.24, 0.34 },
	speed = { 1, 1 },
	spread = 12,
	stretch = 0.8,
	orient = ALONG,
	emission = 0.9,
	brightness = 2.6,
	shades = { 0.3, 0 },
	alpha = { 0.1, 0, 0.3 },
}

-- Dust that is torn from `from` and arrives at `to` a third of a second later.
function Gravity.stream(from: Vector3, to: Vector3, color: Color3, amount: number)
	local way = to - from
	if way.Magnitude > 1 then
		local speed = way.Magnitude / 0.32
		Kit.shoot(STREAM, Kit.facing(from, way.Unit), color, amount, speed * 0.9, speed * 1.15)
	end
end

export type Fall = { part: Part, dust: ParticleEmitter, lines: ParticleEmitter }

-- A ball of space out of whose skin dust and lines of light fall to its middle. `Emit` or `Rate` of its two emitters.
function Gravity.fall(radius: number, seconds: number, color: Color3): Fall
	local part = Kit.part("Infall")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * radius * 2
	local function emitter(spec: Kit.Spec, tone: Color3, time: number, scale: number): ParticleEmitter
		local e = Kit.emitter(spec, tone, scale)
		e.Shape = Enum.ParticleEmitterShape.Sphere
		e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		e.SpreadAngle = Vector2.zero
		e.Lifetime = NumberRange.new(time * 0.8, time)
		e.Speed = NumberRange.new(radius / time * 0.96, radius / time)
		e.Rate, e.Enabled, e.Parent = 0, true, part
		return e
	end
	local size = math.clamp(radius / 5, 0.6, 2.4)
	local fall = {
		part = part,
		dust = emitter(DUST, PALE, seconds, size),
		lines = emitter(INFALL, color, seconds * 0.7, size),
	}
	part.Parent = Kit.folder()
	return fall
end

-- One breath in: light round `at` falls to it in `seconds`.
function Gravity.gulp(at: Vector3, radius: number, seconds: number, color: Color3, amount: number)
	local fall = Gravity.fall(radius, seconds, color)
	fall.part.CFrame = CFrame.new(at)
	fall.lines:Emit(amount)
	fall.dust:Emit(math.ceil(amount * 0.6))
	task.delay(seconds + 0.1, function()
		fall.part:Destroy()
	end)
end

-- Rings ---------------------------------------------------------------------------------------------------------------

export type Ring = {
	-- `cf`: middle, its up axis is the axle. `level` 0 is unseen. `wind`: the tails lie this much further out (a spiral).
	place: (cf: CFrame, radius: number, angle: number, level: number, width: number, wind: number?) -> (),
	drop: () -> (),
}

-- `count` brush strokes of light that chase each other round a circle, on a dark stroke of the same hue.
function Gravity.ring(count: number, head: Color3, tail: Color3, cover: number?): Ring
	local hub = Kit.part("Orbit")
	hub.Size = Vector3.one * 0.1
	local arc = (cover or 0.9) * 2 * math.pi / count
	type Stroke = { beam: Beam, from: Attachment, to: Attachment, head: number }
	local strokes: { Stroke } = {}
	for i = 1, count do
		local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		from.Parent, to.Parent = hub, hub
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = from, to, true, 20
		beam.Texture, beam.TextureMode, beam.TextureLength = Kit.T.ray, Enum.TextureMode.Stretch, 1
		beam.TextureSpeed = 0
		beam.Color = ColorSequence.new(head, tail)
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.6, 0, 1.6
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = hub
		table.insert(strokes, { beam = beam, from = from, to = to, head = (i - 1) * 2 * math.pi / count })
	end
	hub.Parent = Kit.folder()
	local shown = -1
	return {
		place = function(cf, radius, angle, level, width, wind)
			hub.CFrame = cf
			local far = radius * (1 + (wind or 0))
			local bend = 4 / 3 * math.tan(arc / 4)
			local new = math.abs(level - shown) > 0.02 or (level <= 0 and shown > 0)
			for _, s in strokes do
				for a, turn in { s.head + angle, s.head + angle - arc } do
					local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
					local along = Vector3.new(math.sin(turn), 0, -math.cos(turn))
					local r = if a == 1 then radius else far
					local point = if a == 1 then s.from else s.to
					point.CFrame = CFrame.fromMatrix(out * r, along, Vector3.yAxis)
				end
				s.beam.CurveSize0, s.beam.CurveSize1 = bend * radius, bend * far
				s.beam.Width0, s.beam.Width1 = width, 0
				if new then
					s.beam.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.12, 1 - level),
						NumberSequenceKeypoint.new(0.5, 1 - 0.8 * level),
						NumberSequenceKeypoint.new(1, 1),
					})
				end
			end
			if new then
				shown = level
			end
		end,
		drop = function()
			hub:Destroy()
		end,
	}
end

-- Cuts ----------------------------------------------------------------------------------------------------------------

type Layer = { width: number, outer: number, colors: { Color3 }, texture: string, light: number, level: number }

-- From the dark bed to the bright rim, colours from the tail to the head. `outer`: where the outer edge of a layer lies,
-- in studs past the head's way.
local LAYERS: { Layer } = {
	{ width = 4.4, outer = 0.7, colors = { DEEP, DEEP }, texture = Kit.T.ray, light = 0, level = 0.6 },
	{ width = 3.9, outer = 0.6, colors = { VIOLET, MAGENTA }, texture = Kit.T.ray, light = 0.5, level = 0.95 },
	{ width = 2.9, outer = 0.45, colors = { VIOLET, GOLD }, texture = STRIP, light = 0.8, level = 0.75 },
	{ width = 1.7, outer = 0.5, colors = { MAGENTA, GOLD }, texture = Kit.T.ray, light = 0.7, level = 1 },
	{ width = 0.75, outer = 0.35, colors = { GOLD, PALE }, texture = Kit.T.ray, light = 0.9, level = 1 },
}
local JOINTS = 8 -- a layer is this many short beams on one circle: one smooth outline, pointed at both ends
local WIDEST = math.rad(230) -- longer cuts would come round behind the wielder, before the camera
local LEAST = math.rad(165) -- shorter ones look like a leaf, not like a cut
local OPEN = 0.55 -- how much of its face a cut shows to the one who fights, at least (0 edge-on, 1 all)
local LINGER = 0.34 -- seconds a cut lives on after the swing

local COMET: Kit.Spec = { -- dust that runs along a cut after the head
	texture = Kit.T.dot,
	size = { 0.12, 0.4, 0.05 },
	life = { 0.22, 0.42 },
	speed = { 9, 20 },
	spread = 9,
	stretch = 0.75,
	orient = ALONG,
	emission = 1,
	brightness = 2.8,
	shades = { 0.4, 0, -0.2 },
	alpha = { 0, 0, 0.6 },
	zOffset = 0.4,
}

-- How wide a cut is at `k` (0 its tail, 1 its head): a point, a belly two thirds along, a point.
local function outline(k: number): number
	return (k / 0.65) ^ 1.3 * (math.max(1 - k, 0) / 0.35) ^ 0.7
end

-- First person: the hammer swings round the eye, so its true way would be a straight bar. The cut is drawn as a whole
-- crescent before the eye instead, running the way the hammer runs, its belly on the hammer's side and leaning away.
-- Studs before the eye, and its shape. A foe stands about 4 studs away: any further out and the cut is inside the foe.
local EYE_GAP, EYE_RADIUS, EYE_SWEEP, EYE_WIDTH = 2.3, 1.85, math.rad(155), 0.3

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

-- The crescent the head leaves along `path` (in the space of `root`): it runs out with the hammer in `swing` seconds and
-- its tail catches up, so it closes to a point.
function Gravity.cut(root: BasePart, path: SlashPath.Path, swing: number, width: number)
	if path.thrust then
		return
	end
	local sweep = math.clamp(path.sweep, LEAST, WIDEST) -- the head end stays where the hammer stops
	local frame = path.frame * CFrame.Angles(0, 0, (path.sweep - sweep) / 2)
	local camera = workspace.CurrentCamera
	local view = if camera
		then root.CFrame:VectorToObjectSpace(camera.CFrame.Position - (root.CFrame * frame).Position).Unit
		else Vector3.zAxis
	local seen, axle = frame.ZVector:Dot(view), frame.ZVector:Cross(view)
	if math.abs(seen) < OPEN and axle.Magnitude > 1e-3 then
		local turn = math.asin(OPEN) - math.asin(math.abs(seen))
		local middle = frame.Position
		frame = CFrame.fromAxisAngle(axle.Unit, if seen < 0 then -turn else turn) * frame.Rotation + middle
	end

	local edge, dusty = path.radius * 1.12, 1 -- the edge runs a little ahead of the head
	if camera and ViewAngle.first() then
		sweep, edge, dusty = EYE_SWEEP, EYE_RADIUS, 0.22
		width *= EYE_WIDTH
		frame = root.CFrame:ToObjectSpace(beforeEye(camera.CFrame, root.CFrame * path.frame, path.radius))
	end
	local hub = Kit.part("Cut")
	hub.Size = Vector3.one * 0.1
	type Strip = { layer: Layer, points: { Attachment }, beams: { Beam } }
	local strips: { Strip } = {}
	for i, layer in LAYERS do
		local strip: Strip = { layer = layer, points = {}, beams = {} }
		for j = 0, JOINTS do
			local point = Instance.new("Attachment")
			point.Parent = hub
			strip.points[j + 1] = point
			if j > 0 then
				local beam = Instance.new("Beam")
				beam.Attachment0, beam.Attachment1 = strip.points[j], point
				beam.FaceCamera, beam.Segments = false, 8
				beam.Texture, beam.TextureMode, beam.TextureSpeed = layer.texture, Enum.TextureMode.Stretch, 0
				beam.TextureLength = 1 / JOINTS
				beam:SetTextureOffset((j - 1) / JOINTS)
				local tail, head = layer.colors[1], layer.colors[2]
				beam.Color = ColorSequence.new(tail:Lerp(head, (j - 1) / JOINTS), tail:Lerp(head, j / JOINTS))
				beam.LightEmission, beam.LightInfluence = layer.light, 0
				beam.Brightness, beam.ZOffset = if layer.light > 0 then 1.8 else 1, 0.05 * i
				beam.Parent = hub
				strip.beams[j] = beam
			end
		end
		table.insert(strips, strip)
	end
	local streams: { { at: Attachment, dust: ParticleEmitter, k: number } } = {}
	for i, k in { 0.4, 0.62, 0.82, 0.95 } do
		local at = Instance.new("Attachment")
		at.Parent = hub
		local dust = Kit.emitter(COMET, if i % 2 == 0 then PALE else GOLD, dusty)
		dust.Rate, dust.Enabled, dust.Parent = 0, true, at
		table.insert(streams, { at = at, dust = dust, k = k })
	end
	hub.Parent = Kit.folder()

	-- a point of the circle at `k` of the sweep, `r` from its middle: X runs with the head, Y is the axle
	local function spot(k: number, r: number): CFrame
		local turn = (k - 0.5) * sweep
		local along = Vector3.new(-math.sin(turn), math.cos(turn), 0)
		return CFrame.fromMatrix(Vector3.new(math.cos(turn), math.sin(turn), 0) * r, along, Vector3.zAxis)
	end
	local life = swing + LINGER
	Gravity.run(life, function(_, _, t)
		hub.CFrame = root.CFrame * frame
		local head = math.min(t / swing, 1)
		local late = math.clamp((t - swing * 0.9) / (life - swing * 0.9), 0, 1)
		local tail = math.min(late ^ 1.8, head)
		local full = width * math.clamp((head - tail) * 2.2, 0, 1) -- a short cut is a narrow one
		local gone = math.clamp((t - swing) / LINGER, 0, 1)
		local arc = math.max((head - tail) / JOINTS * sweep, 1e-3)
		for _, s in strips do
			local before, faint = 0, 1
			for j, point in s.points do
				local k = (j - 1) / JOINTS
				local wide = 0.82 * s.layer.width * full * outline(k)
				local r = edge + s.layer.outer * width - wide / 2
				point.CFrame = spot(tail + (head - tail) * k, r)
				-- the tail thins out first
				local alpha = 1 - s.layer.level * math.clamp(k * 3 + 0.15 - gone, 0, 1) * (1 - gone ^ 3)
				if j > 1 then
					local beam = s.beams[j - 1]
					local bend = 4 / 3 * math.tan(arc / 4) * r
					beam.CurveSize0, beam.CurveSize1 = bend, bend
					beam.Width0, beam.Width1 = before, wide
					beam.Transparency = NumberSequence.new(faint, alpha)
				end
				before, faint = wide, alpha
			end
		end
		for _, stream in streams do
			local k = tail + (head - tail) * stream.k
			stream.at.CFrame = spot(k, edge - width) * CFrame.Angles(0, 0, -math.pi / 2)
			stream.dust.Rate = if gone < 0.4 then 75 * math.max(width, 0.5) else 0
		end
	end, function()
		for _, strip in strips do
			for _, beam in strip.beams do
				beam:Destroy()
			end
		end
		task.delay(COMET.life[2], hub.Destroy, hub) -- the last grains end by themselves
	end)
end

-- A frame at `at` whose up axis looks at the camera: for a ring that stands round a hole from wherever one looks.
function Gravity.toEye(at: Vector3): CFrame
	local camera = workspace.CurrentCamera
	local way = if camera then camera.CFrame.Position - at else Vector3.yAxis
	return Kit.facing(at, if way.Magnitude > 0.1 then way.Unit else Vector3.yAxis)
end

-- Holes ---------------------------------------------------------------------------------------------------------------

-- Turned by `angle` about the axle of the ring of fire.
function Gravity.turned(angle: number): CFrame
	return CFrame.fromAxisAngle(AXIS, angle)
end

export type Hole = { place: (at: Vector3, size: number, angle: number, level: number) -> (), drop: () -> () }

-- The hole of the hammer by itself. At `size` 1 it is as large as in the head (0.84 studs across, its ring 1.4).
function Gravity.hole(): Hole
	local hub = Kit.part("DarkStarHole")
	hub.Size = Vector3.one * 0.1
	hub.Parent = Kit.folder()
	local model =
		WeaponModels.attach(Gravity.ID, hub, CFrame.new(-Gravity.HEAD), Kit.folder(), { Hole = true, Disc = true })
	type Part_ = { part: BasePart, size: Vector3, disc: number, home: CFrame }
	local parts: { Part_ } = {}
	if model then
		for _, part in model:GetChildren() do
			local weld = part:FindFirstChildWhichIsA("Weld")
			local home = if weld then weld.C0.Rotation else CFrame.identity -- how the picture lies in the hammer
			if weld then
				weld:Destroy()
			end
			if part:IsA("BasePart") then
				part.Anchored = true
				table.insert(
					parts,
					{ part = part, size = part.Size, disc = if part.Name == "Disc" then 1 else 0, home = home }
				)
				if part.Name == "Disc" then -- a second, wider and thinner ring, a little behind the first
					local outer = part:Clone()
					local skin = outer:FindFirstChildWhichIsA("SurfaceAppearance")
					if skin then -- the far ring is cooler
						skin.EmissiveTint, skin.Color = MAGENTA, VIOLET
					end
					outer.Parent = model
					table.insert(parts, { part = outer, size = part.Size, disc = 1.5, home = home })
				end
			end
		end
	end
	-- a tongue of light on one side of it, and a wider, cooler haze that turns against it
	local rim, haze = Gravity.ring(1, PALE, GOLD, 0.6), Gravity.ring(3, MAGENTA, VIOLET, 0.8)
	local hole: Hole = {
		place = function(at, size, angle, level)
			-- one steady plane, leaning toward the eye, in which both rings turn
			local view = workspace.CurrentCamera.CFrame
			local up = (Vector3.yAxis * 0.85 - view.LookVector * 0.45 + view.RightVector * 0.3).Unit
			local plane = CFrame.fromRotationBetweenVectors(AXIS, up)
			for _, p in parts do
				local wide = size * (if p.disc > 0 then p.disc else 1)
				p.part.Size = p.size * math.max(wide, 0.02)
				p.part.CFrame = CFrame.new(at)
					* plane
					* Gravity.turned(if p.disc > 1 then angle * 0.6 + 1 else angle)
					* p.home
				local seen = math.clamp(if p.disc > 0 then level * 2 - 0.4 else level * 4, 0, 1) -- the dark comes first
				p.part.Transparency = 1 - seen * (if p.disc > 1 then 0.5 else 1)
			end
			local eye = Gravity.toEye(at)
			local light = math.clamp(level * 2.5 - 1.5, 0, 1) -- and its light last, out of the edge
			rim.place(eye, (0.3 + 0.16 * light) * size, angle * 0.8, light, 0.09 * size)
			haze.place(eye, (0.3 + 0.26 * light) * size, -angle * 0.45, light * 0.7, 0.13 * size)
		end,
		drop = function()
			if model then
				model:Destroy()
			end
			hub:Destroy()
			rim.drop()
			haze.drop()
		end,
	}
	hole.place(Vector3.zero, 1, 0, 0) -- unseen until somebody places it
	return hole
end

-- Pieces of the hammer's own crystal ---------------------------------------------------------------------------------

local CHIPS = { "TailLow", "FrontLow", "TailTop", "FrontTop" }

-- One splinter of the head (or the `piece` of that name), its middle at the CFrame it is given. Anchored; the caller destroys it.
function Gravity.chip(index: number, size: number, piece: string?): BasePart?
	local hub = Kit.part("Chip")
	local name = piece or CHIPS[(index - 1) % #CHIPS + 1]
	local model = WeaponModels.attach(Gravity.ID, hub, CFrame.identity, hub, { [name] = true })
	local part = if model then model:FindFirstChildWhichIsA("BasePart") else nil
	if part then
		local weld = part:FindFirstChildWhichIsA("Weld")
		if weld then
			weld:Destroy()
		end
		part.Anchored = true
		part.Size *= size
		part.CastShadow = false
		part.Parent = Kit.folder()
	end
	hub:Destroy()
	return part
end

-- Splinters thrown out of `at` along `way` (within `cone` radians), which tumble, fall and shrink away.
function Gravity.splinters(at: Vector3, way: Vector3, cone: number, amount: number, speed: number, size: number)
	local frame = Kit.facing(at, way)
	for i = 1, amount do
		local part = Gravity.chip(i, size * (0.6 + 0.6 * math.random()))
		if not part then
			return
		end
		local lean, turn = cone * math.sqrt(math.random()), math.random() * 2 * math.pi
		local out = (frame * CFrame.Angles(0, turn, 0) * CFrame.Angles(lean, 0, 0)).UpVector
		local go, spin = out * speed * (0.6 + 0.6 * math.random()), Vector3.new(math.random(), math.random(), 1) * 9
		local from, whole = CFrame.new(at) * CFrame.Angles(turn, lean * 3, 0), part.Size
		Gravity.run(0.75 + 0.35 * math.random(), function(_, k, t)
			local slow = (1 - math.exp(-3 * t)) / 3 * 1.6
			local drop = Vector3.new(0, -22 * t * t, 0)
			part.CFrame = from.Rotation * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t) + at + go * slow + drop
			part.Size = whole * math.max(1 - k ^ 3, 0.02)
			Gravity.clear(part)
		end, function()
			part:Destroy()
		end)
	end
end

-- The burst -----------------------------------------------------------------------------------------------------------

-- Long spikes of light out of `at`, each a flat needle that shoots out and is gone from its foot up.
function Gravity.rays(at: Vector3, count: number, length: number, width: number, seconds: number, flat: CFrame?)
	local hub = Kit.part("Rays")
	hub.Size = Vector3.one * 0.1
	hub.CFrame = CFrame.new(at)
	local list = {}
	for i = 1, count do
		local way: Vector3
		if flat then
			local a = (i + 0.35 * (math.random() - 0.5)) / count * 2 * math.pi
			way = flat:VectorToWorldSpace(Vector3.new(math.cos(a), 0, math.sin(a)))
		else
			way = Random.new():NextUnitVector()
			way = Vector3.new(way.X, math.abs(way.Y) * 0.9 - 0.1, way.Z).Unit
		end
		local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		from.Parent, to.Parent = hub, hub
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = from, to, true, 1
		beam.Color = ColorSequence.new(
			if i % 2 == 0 then GOLD else MAGENTA,
			if i % 3 == 0 then GOLD elseif i % 3 == 1 then VIOLET else MAGENTA
		)
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.8, 0, 1.6
		beam.Texture, beam.TextureMode, beam.TextureSpeed = Kit.T.ray, Enum.TextureMode.Stretch, 0
		beam.Transparency = NumberSequence.new(0.05, 0.35)
		beam.Width1 = 0
		beam.Parent = hub
		table.insert(
			list,
			{ from = from, to = to, beam = beam, way = way, far = length * (0.55 + 0.6 * math.random()) }
		)
	end
	hub.Parent = Kit.folder()
	Gravity.run(seconds, function(_, k)
		local out, foot = 1 - (1 - math.min(k / 0.35, 1)) ^ 3, math.max((k - 0.3) / 0.7, 0) ^ 1.6
		for _, ray in list do
			ray.from.Position = ray.way * ray.far * foot
			ray.to.Position = ray.way * ray.far * math.max(out, foot + 0.01)
			ray.beam.Width0 = width * (1 - k) ^ 0.7
		end
	end, function()
		hub:Destroy()
	end)
end

-- A ring of light strokes that runs out from `at` to `radius` about the up axis of `cf`, and frays.
function Gravity.wave(cf: CFrame, radius: number, width: number, seconds: number, head: Color3, tail: Color3)
	if ViewAngle.first() then
		return -- before the eye it is nothing but torn stripes
	end
	local ring = Gravity.ring(5, head, tail, 0.8)
	Gravity.run(seconds, function(_, k)
		local r = radius * (0.12 + 0.88 * Gravity.ease(k))
		ring.place(cf, r, 1.4 * k, (1 - k) ^ 0.8, width * (1 - 0.7 * k), 0.12 * k)
	end, ring.drop)
end

-- One four-pointed star.
function Gravity.star(at: Vector3, color: Color3, size: number)
	-- in first person it is lit right before the eye
	Kit.burst(SoulKit.STAR, CFrame.new(at), color, if ViewAngle.first() then size * 0.32 else size, 1)
end

-- The same star on the hammer `handle`, on its head or at `spot`: it goes where the hammer goes.
function Gravity.spark(handle: BasePart, color: Color3, size: number, spot: Vector3?)
	local at = Instance.new("Attachment")
	at.Position, at.Parent = spot or Gravity.HEAD, handle
	local star = Kit.emitter(SoulKit.STAR, color, if ViewAngle.first() then size * 0.32 else size)
	star.LockedToPart, star.Rate, star.Parent = true, 0, at
	star:Emit(1)
	task.delay(0.5, at.Destroy, at)
end

-- Fades out a flying piece that hides something: close to the eye, between the camera and the wearer's back, or, in first
-- person, at the height of the eyes this side of the enemy.
function Gravity.clear(part: BasePart)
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

-- Broken stone: the boulder of the map, squeezed into uneven lumps. Until its mesh is here, a split corner.
local corner = Instance.new("Part")
corner.Shape = Enum.PartType.CornerWedge
local rock: BasePart = corner
task.spawn(function()
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(
			Content.fromUri(BOULDER),
			{ CollisionFidelity = Enum.CollisionFidelity.Box }
		)
	end)
	if ok then
		rock = made
	end
end)

-- `wide` is its longest side in studs.
function Gravity.stone(floor: Kit.Floor?, wide: number): BasePart
	local part = rock:Clone()
	part.Name = "Stone"
	part.Anchored, part.CastShadow = true, false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Size = Vector3.new(0.6 + 0.25 * math.random(), 0.4 + 0.3 * math.random(), 1) * wide
	part.Color = if floor then floor.color:Lerp(DEEP, 0.35 * math.random()) else DEEP
	part.Material = if floor then floor.material else Enum.Material.Slate
	part.Transparency, part.Parent = 1, Kit.folder()
	return part
end

-- Stones that break out of the ground round `floor`, hang for a moment and are drawn into the head.
function Gravity.lift(floor: Kit.Floor, amount: number, radius: number, size: number, head: () -> Vector3)
	for i = 1, amount do
		local wide = size * (0.45 + 0.85 * math.random())
		local part = Gravity.stone(floor, wide)
		local whole = part.Size
		part.Transparency = 0
		local turn = i / amount * 2 * math.pi + math.random()
		local far = radius * (0.5 + 0.5 * math.random())
		local start = floor.position + Vector3.new(math.cos(turn) * far, -wide / 2, math.sin(turn) * far)
		local high = 2 + 2.4 * math.random()
		Gravity.run(0.85 + 0.2 * math.random(), function(_, k)
			local up = start + Vector3.new(0, high * Gravity.ease(k * 1.8), 0)
			local fall = math.clamp((k - 0.55) / 0.45, 0, 1) ^ 2
			part.CFrame = CFrame.new(up:Lerp(head(), fall)) * CFrame.Angles(4 * k + i, 3 * k, i)
			part.Size = whole * (1 - 0.75 * fall)
			Gravity.clear(part)
		end, function()
			part:Destroy()
		end)
	end
end

-- Broken stones thrown up out of the ground, which tumble, fall back and shrink away.
function Gravity.fling(floor: Kit.Floor, amount: number, speed: number, size: number)
	for i = 1, amount do
		local part = Gravity.stone(floor, size * (0.5 + 0.8 * math.random() ^ 2))
		local whole = part.Size
		part.Transparency = 0
		local turn = (i + math.random()) / amount * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn)) * (0.35 + 0.5 * math.random())
		local go = (out + Vector3.new(0, 0.6 + 0.4 * math.random(), 0)) * speed
		local spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20
		Gravity.run(0.8 + 0.4 * math.random(), function(_, k, t)
			local at = floor.position + go * t - Vector3.new(0, 48 * t * t, 0)
			part.CFrame = CFrame.new(at) * CFrame.Angles(spin.X * t + i, spin.Y * t, spin.Z * t)
			part.Size = whole * math.max(1 - k ^ 4, 0.02)
			Gravity.clear(part)
		end, function()
			part:Destroy()
		end)
	end
end

return Gravity
