--!strict
-- What the Dark Star is made of on this client: black holes with a ring of falling fire, rings of light that turn round
-- them, star dust that falls inward, and the burst when a hole gives way. init.luau, Worn.luau and Storm.luau use them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
	type Stroke = { beam: Beam, from: Attachment, to: Attachment, head: number, dark: boolean }
	local strokes: { Stroke } = {}
	for i = 1, count do
		for _, dark in { true, false } do
			local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
			from.Parent, to.Parent = hub, hub
			beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = from, to, true, 20
			beam.Texture, beam.TextureMode, beam.TextureLength = STRIP, Enum.TextureMode.Stretch, 1
			beam.TextureSpeed = if dark then 0.3 else 0.9
			beam.Color = if dark then ColorSequence.new(DEEP) else ColorSequence.new(head, tail)
			beam.LightEmission, beam.LightInfluence = if dark then 0 else 0.5, 0
			beam.Brightness, beam.ZOffset = if dark then 1 else 1.25, if dark then -0.1 else 0
			beam.Transparency = NumberSequence.new(1)
			beam.Parent = hub
			table.insert(
				strokes,
				{ beam = beam, from = from, to = to, head = (i - 1) * 2 * math.pi / count, dark = dark }
			)
		end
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
				s.beam.Width0, s.beam.Width1 = if s.dark then width * 1.3 else width, 0
				if new then
					local most = if s.dark then 0.75 else 1
					s.beam.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.12, 1 - most * level),
						NumberSequenceKeypoint.new(0.5, 1 - 0.8 * most * level),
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

export type Layer = { width: number, outer: number, colors: ColorSequence, light: number, level: number }

-- From the dark bed to the bright rim. `outer`: where the outer edge of a layer lies, in studs past the head's way.
local LAYERS: { Layer } = {
	{ width = 4.6, outer = 0.5, colors = ColorSequence.new(DEEP, DEEP), light = 0, level = 0.5 },
	{ width = 3.7, outer = 0.35, colors = ColorSequence.new(VIOLET, MAGENTA), light = 0.6, level = 1 },
	{ width = 1.9, outer = 0.4, colors = ColorSequence.new(MAGENTA, GOLD), light = 0.6, level = 1 },
	{ width = 0.8, outer = 0.5, colors = ColorSequence.new(GOLD, PALE), light = 0.8, level = 1 },
}
local THICK = 0.62 -- how far along a cut is at its widest
local WIDEST = math.rad(230) -- longer cuts would come round behind the wielder, before the camera
local OPEN = 0.55 -- how much of its face a cut shows to the one who fights, at least (0 edge-on, 1 all)

-- The crescent the head leaves along `path` (in the space of `root`): it runs out with the hammer in `swing` seconds and
-- its tail catches up, so it closes to a point.
function Gravity.cut(root: BasePart, path: SlashPath.Path, swing: number, width: number)
	if path.thrust then
		return
	end
	local sweep = math.min(path.sweep, WIDEST)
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

	if ViewAngle.first() then
		width *= 0.7
	end
	local hub = Kit.part("Cut")
	hub.Size = Vector3.one * 0.1
	type Strip = { beam: Beam, from: Attachment, to: Attachment, layer: Layer, front: boolean }
	local strips: { Strip } = {}
	for i, layer in LAYERS do
		for _, front in { false, true } do
			local from, to, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
			from.Parent, to.Parent = hub, hub
			beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = from, to, false, 24
			beam.Texture, beam.TextureMode, beam.TextureLength = STRIP, Enum.TextureMode.Stretch, 0.5
			beam:SetTextureOffset(if front then 0.5 else 0)
			beam.TextureSpeed = 0
			local half = layer.colors.Keypoints[1].Value:Lerp(layer.colors.Keypoints[2].Value, 0.6)
			beam.Color = if front
				then ColorSequence.new(half, layer.colors.Keypoints[2].Value)
				else ColorSequence.new(layer.colors.Keypoints[1].Value, half)
			beam.LightEmission, beam.LightInfluence = layer.light, 0
			beam.Brightness, beam.ZOffset = if layer.light > 0 then 1.7 else 1, 0.05 * i
			beam.Parent = hub
			table.insert(strips, { beam = beam, from = from, to = to, layer = layer, front = front })
		end
	end
	hub.Parent = Kit.folder()
	local life = swing + 0.3
	Gravity.run(life, function(_, _, t)
		hub.CFrame = root.CFrame * frame
		local head = math.min(t / swing, 1)
		local tail = math.min(math.clamp((t - swing * 0.45) / (life - swing * 0.45), 0, 1) ^ 1.6, head)
		local thick = tail + (head - tail) * THICK
		local full = width * math.clamp((head - tail) * 2.2, 0, 1) -- a short cut is a narrow one
		for _, s in strips do
			local a, b = if s.front then thick else tail, if s.front then head else thick
			local arc = math.max((b - a) * sweep, 1e-3)
			local wide = s.layer.width * full
			for j, point in { s.from, s.to } do
				local turn = ((if j == 1 then a else b) - 0.5) * sweep
				local out = Vector3.new(math.cos(turn), math.sin(turn), 0)
				local along = Vector3.new(-math.sin(turn), math.cos(turn), 0)
				local broad = (j == 1) == s.front
				local r = path.radius + (s.layer.outer * full) - (if broad then wide / 2 else 0)
				point.CFrame = CFrame.fromMatrix(out * r, along, Vector3.zAxis)
				local bend = 4 / 3 * math.tan(arc / 4) * r
				if j == 1 then
					s.beam.CurveSize0, s.beam.Width0 = bend, if broad then wide else 0
				else
					s.beam.CurveSize1, s.beam.Width1 = bend, if broad then wide else 0
				end
			end
			local gone = math.clamp((t - swing) / (life - swing), 0, 1) ^ 2
			s.beam.Transparency = NumberSequence.new(1 - s.layer.level * (1 - 0.6 * gone))
		end
	end, function()
		hub:Destroy()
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
	local rim = Gravity.ring(3, GOLD, MAGENTA, 1.05)
	return {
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
				p.part.Transparency = 1 - level * (if p.disc > 1 then 0.5 else 1)
			end
			rim.place(Gravity.toEye(at), 0.47 * size, angle * 0.8, level, 0.09 * size)
		end,
		drop = function()
			if model then
				model:Destroy()
			end
			hub:Destroy()
			rim.drop()
		end,
	}
end

-- Pieces of the hammer's own crystal ---------------------------------------------------------------------------------

local CHIPS = { "TailLow", "FrontLow", "TailTop", "FrontTop" }

-- One splinter of the head, its middle at the CFrame it is given. Anchored; the caller destroys it.
function Gravity.chip(index: number, size: number): BasePart?
	local hub = Kit.part("Chip")
	local name = CHIPS[(index - 1) % #CHIPS + 1]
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

return Gravity
