--!strict
-- The ink of Inkdragon: one brush stroke that everything is made of (cuts, block, draw, dragon), its drops and blots.
-- A stroke runs along a curve `path(s)`, s = 0 where the brush lands, 1 where it lifts. It is black, with a thin line of
-- jade light along its inner edge; it is drawn, stays wet, dries into streaks and tears.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)

local Ink = {}

Ink.BLACK = Color3.fromRGB(7, 11, 9)
Ink.JADE = Color3.fromRGB(150, 255, 50)
Ink.GLOW = Color3.fromRGB(60, 235, 170) -- the light it throws on things: the teal of the blade, lime would yellow the grass

local function asset(id: number): string
	return "rbxassetid://" .. id
end
-- Painted by art/inkdragon/brush.py. Along a stroke the picture ends (right side) where the brush lands.
local WET, DRY, TORN = asset(85701590331174), asset(110142582383979), asset(86191200423096)
local EDGE = asset(129824296126893)
-- A stroke in its colours, wet, dry and torn: the ink, the line of light on one side of it and a hair of teal round it.
-- These three stand upright: a Beam lays the height of its picture along its way, not the width.
local LIT = { asset(76522255112086), asset(100121900940496), asset(87503153970075) }
local BLOTS = { asset(98643202669590), asset(113631335048390) }
local DROPS = asset(119317062468826)
Ink.WET, Ink.DRY, Ink.TORN, Ink.EDGE = WET, DRY, TORN, EDGE

export type Path = (s: number) -> Vector3

-- A strip: beams end to end along a path, one picture over all of them ------------------------------------------------------

export type Strip = { nodes: { Attachment }, beams: { Beam }, last: { number }, over: number, flip: number }

function Ink.strip(parent: BasePart, count: number, texture: string, color: Color3, light: number): Strip
	local nodes, beams = {}, {}
	for i = 1, count * 2 do
		local node = Instance.new("Attachment")
		node.Parent = parent
		nodes[i] = node
	end
	for i = 1, count do
		local beam = Instance.new("Beam")
		-- a beam starts at the later end, so that the picture's right side is where the brush lands
		beam.Attachment0, beam.Attachment1 = nodes[i * 2], nodes[i * 2 - 1]
		beam.FaceCamera = true
		beam.Segments = 12
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureLength = 1 / count
		beam.TextureSpeed = 0
		beam:SetTextureOffset((count - i) / count)
		beam.Color = ColorSequence.new(color)
		beam.LightEmission = light
		beam.LightInfluence = if light > 0 then 0 else 1
		beam.Brightness = if light > 0 then 1.4 else 1
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = parent
		beams[i] = beam
	end
	return {
		nodes = nodes,
		beams = beams,
		last = { -1, -1, -1 },
		over = if light > 0 then 0 else 0.048 / count,
		flip = 0,
	}
end

-- Lays a strip along `path` (in the space of its parent). With `eye` (the camera in that space) the whole strip is one
-- ribbon turned to it; without, each beam turns by itself, which leaves gaps where two beams of a curve meet.
-- Black pieces reach a little into the next one: a gap as thin as a hair would let the light behind them through.
-- `taper`: it narrows to nothing at both ends, over that share of its length.
function Ink.lay(strip: Strip, path: Path, width: number, eye: Vector3?, taper: number?)
	local count = #strip.beams
	local sizes = table.create(count * 2, 0)
	for i, node in strip.nodes do
		local ending = i % 2 == 0
		local s = math.clamp((i // 2) / count + (if ending then strip.over else -strip.over), 0, 1)
		local at = path(s)
		local tangent = (path(s + 0.01) - path(s - 0.01)) / 0.02
		local along = if tangent.Magnitude > 1e-4 then tangent.Unit else Vector3.yAxis
		local side = if math.abs(along.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
		if eye then
			local across = along:Cross(eye - at)
			side = if across.Magnitude > 1e-3 then across.Unit else side
		end
		node.CFrame = CFrame.fromMatrix(at, -along, (side - along * side:Dot(along)).Unit)
		sizes[i] = tangent.Magnitude * (1 / count + 2 * strip.over) / 3
	end
	local function wide(s: number): number
		return if taper then width * math.clamp(math.min(s, 1 - s) / taper, 0, 1) else width
	end
	for i, beam in strip.beams do
		beam.FaceCamera = eye == nil
		beam.CurveSize0, beam.CurveSize1 = sizes[i * 2], sizes[i * 2 - 1]
		beam.Width0, beam.Width1 = wide(i / count), wide((i - 1) / count)
	end
end

local SOFT = 0.07 -- share of a stroke over which its running ends go out

-- Shows a strip only from `tail` to `head` (0..1 along it), `alpha` see-through.
function Ink.wipe(strip: Strip, tail: number, head: number, alpha: number)
	local last = strip.last
	if last[1] == tail and last[2] == head and last[3] == alpha then
		return
	end
	last[1], last[2], last[3] = tail, head, alpha
	local count = #strip.beams
	local function seen(s: number): number
		local inside = math.min(
			if tail <= 0 then 1 else math.clamp((s - tail) / SOFT, 0, 1),
			if head >= 1 then 1 else math.clamp((head - s) / SOFT, 0, 1)
		)
		return 1 - inside * (1 - alpha)
	end
	for i, beam in strip.beams do
		local points = table.create(9)
		for k = 0, 8 do
			points[k + 1] = NumberSequenceKeypoint.new(k / 8, seen((i - k / 8) / count))
		end
		beam.Transparency = NumberSequence.new(points)
	end
end

function Ink.paint(strip: Strip, texture: string)
	for _, beam in strip.beams do
		beam.Texture = texture
	end
end

-- How much is left of a piece `studs` from the camera, 0..1: right beside a camera ink is a flat slab, so it clears away.
-- The eye of the fighter has its strokes nearer than anybody else.
function Ink.sight(studs: number): number
	return math.clamp(if ViewAngle.first() then (studs - 1.5) / 1.5 else (studs - 4) / 3, 0, 1)
end

local WIDEST = 1.8 -- studs, whatever it is drawn on

-- How wide a brush line through `spots` is at each of them, at most `full`, as `eye` sees it: widest at three fifths of the
-- way, as where a brush is pressed down, and out to a point at both ends. A ribbon wider than its own bend folds over into a
-- blunt knob, as where the way turns towards the eye. So it runs thin into such a bend. And it never takes more than a set
-- share of the picture, and less still when nearer than `near`: beside a camera a broad one is a black slab.
function Ink.brush(spots: { Vector3 }, eye: Vector3, full: number, share: number, near: number): { number }
	local count = #spots
	full = math.min(full, WIDEST)
	local seen, most, flat = { 0 }, table.create(count, math.huge), Vector3.zero
	local long = 0
	for i = 2, count do
		local step, look = spots[i] - spots[i - 1], (eye - spots[i]).Unit
		local now = step - look * step:Dot(look)
		seen[i] = now.Magnitude
		if i > 2 and flat.Magnitude > 1e-4 and now.Magnitude > 1e-4 then
			most[i - 1] = 0.9 * (flat.Magnitude + now.Magnitude) / 2 / math.max(flat:Angle(now), 1e-3)
		end
		long += now.Magnitude
		flat = now
	end
	for i = 2, count do
		most[i] = math.min(most[i], most[i - 1] + 0.45 * seen[i])
	end
	for i = count - 1, 1, -1 do
		most[i] = math.min(most[i], most[i + 1] + 0.45 * seen[i + 1])
	end
	for i, spot in spots do
		local away = (eye - spot).Magnitude
		most[i] = math.min(most[i], away * share * math.min(away / near, 1))
	end
	local gone, wide = 0, {}
	for i = 1, count do
		gone += seen[i] / math.max(long, 1e-3)
		wide[i] = math.min(full * math.max(math.sin(math.pi * math.min(gone, 1) ^ 1.357), 0) ^ 0.9, most[i])
	end
	return wide
end

-- Lays `strip` as one closed ribbon over the part `tail`..`head` (0..1) of `path`, turned to `eye` and running out to a
-- point at both ends. The picture stays where it was painted, and its line of light lies on the side of `toward`.
function Ink.ribbon(
	strip: Strip,
	path: Path,
	tail: number,
	head: number,
	width: number,
	eye: Vector3,
	toward: Vector3,
	alpha: number
)
	local count, span = #strip.beams, head - tail
	local clear = if span < 0.02 then 1 else alpha
	local spots: { Vector3 }, left: { number }, close = {}, {}, false
	for i = 0, count do
		local at = path(tail + span * i / count)
		spots[i + 1], left[i + 1] = at, Ink.sight((eye - at).Magnitude)
		close = close or left[i + 1] < 1
	end
	if close or strip.last[1] ~= clear then
		strip.last[1] = if close then -1 else clear
		for i, beam in strip.beams do
			beam.Transparency = NumberSequence.new(1 - (1 - clear) * left[i + 1], 1 - (1 - clear) * left[i])
		end
	end
	if clear >= 1 then
		return
	end
	local middle = (tail + head) / 2
	local over = (path(middle + 0.01) - path(middle - 0.01)):Cross(eye - path(middle))
	-- it turns over only when the light is clearly on the wrong side, or it would flicker
	local way = if over.Magnitude > 1e-4 and toward.Magnitude > 1e-3 then over.Unit:Dot(toward.Unit) else 0
	if strip.flip == 0 or math.abs(way) > 0.2 then
		strip.flip = if way < 0 then -1 else 1
	end
	-- a stroke is always much longer than wide, as the eye sees it: a piece that has just begun is not a fat blob
	local start, half, last = path(tail), path(middle), path(head)
	local look = (eye - half).Unit
	local seen = (half - start):Cross(look).Magnitude + (last - half):Cross(look).Magnitude
	local full = math.min(width * math.min(span * 2, 1), seen * 0.2)
	local first = ViewAngle.first()
	local thick = Ink.brush(spots, eye, full, if first then 0.28 else 0.11, if first then 1 else 14)
	local side = Vector3.yAxis
	for i = 0, count do
		local s = tail + span * i / count
		local at = spots[i + 1]
		local tangent = (path(s + 0.01) - path(s - 0.01)) / 0.02
		local along = if tangent.Magnitude > 1e-4 then tangent.Unit else Vector3.xAxis
		local across = along:Cross((eye - at).Unit)
		side = if across.Magnitude > 1e-3 then across.Unit else side
		local frame = CFrame.fromMatrix(at, -along, side * strip.flip)
		local size = tangent.Magnitude * span / count / 3
		local wide = thick[i + 1]
		if i > 0 then
			local beam = strip.beams[i]
			strip.nodes[i * 2].CFrame = frame
			beam.CurveSize0, beam.Width0 = size, wide
			beam.TextureLength = span / count
			beam:SetTextureOffset(1 - s)
		end
		if i < count then
			local beam = strip.beams[i + 1]
			strip.nodes[i * 2 + 1].CFrame = frame
			beam.CurveSize1, beam.Width1 = size, wide
		end
	end
end

-- Drops and blots --------------------------------------------------------------------------------------------------------------

local GRID = Enum.ParticleFlipbookLayout.Grid4x4
local DROP: Kit.Spec = {
	texture = DROPS,
	grid = GRID,
	flipbook = false,
	size = { 0.55, 0.5, 0.2 },
	life = { 0.45, 0.85 },
	speed = { 6, 22 },
	spread = 32,
	accel = Vector3.new(0, -52, 0),
	drag = 1,
	rot = { 0, 360 },
	rotSpeed = { -120, 120 },
	emission = 0,
	brightness = 1,
	shades = { 0 },
	alpha = { 0, 0, 0, 0.2 },
}
local FALL = table.clone(DROP) -- they let go of a drying stroke
FALL.speed, FALL.spread, FALL.accel = { 0.5, 3 }, 180, Vector3.new(0, -34, 0)
local SPARK = table.clone(DROP)
SPARK.size, SPARK.life, SPARK.speed, SPARK.emission = { 0.26, 0.2, 0 }, { 0.3, 0.6 }, { 10, 30 }, 1
SPARK.brightness = 2

-- One frame of the sheet a particle, held: a drop does not change its shape while it flies.
local function hold(emitter: ParticleEmitter)
	emitter.FlipbookFramerate = NumberRange.new(0)
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	emitter.FlipbookStartRandom = true
end

local function throw(spec: Kit.Spec, frame: CFrame, color: Color3, scale: number, amount: number)
	local unit = Kit.stream(spec, frame, color, scale, 0)
	hold(unit.emitter)
	unit.carry = 0
	unit.emitter:Emit(amount)
	Kit.finish(unit)
end

-- Drops thrown from `at` along `way`, a few of them lit.
function Ink.splash(at: Vector3, way: Vector3, scale: number, amount: number)
	-- close to the eye a drop would be a flat black shape: full size from 14 studs on
	scale *= math.clamp((at - workspace.CurrentCamera.CFrame.Position).Magnitude / 14, 0.3, 1)
	local frame = Kit.facing(at, way)
	throw(DROP, frame, Ink.BLACK, scale, amount)
	throw(SPARK, frame, Ink.JADE, math.sqrt(scale), math.ceil(amount / 3))
end

-- One drop lets go at `at`. Right before the eye it would be a black flake as large as the enemy.
function Ink.fall(at: Vector3, scale: number)
	if (at - workspace.CurrentCamera.CFrame.Position).Magnitude < 5 then
		return
	end
	throw(FALL, CFrame.new(at), Ink.BLACK, scale, 1)
end

-- An emitter of falling drops for something worn: the caller sets its rate and parent.
function Ink.drip(): ParticleEmitter
	local emitter = Kit.emitter(FALL, Ink.BLACK, 0.45)
	hold(emitter)
	return emitter
end

-- A blot on the floor under `at`.
function Ink.blot(at: Vector3, size: number, life: number)
	local floor = Kit.floor(at)
	if floor then
		Kit.mark(floor, BLOTS[math.random(#BLOTS)], size, life, Ink.BLACK)
	end
end

-- Strokes ------------------------------------------------------------------------------------------------------------------------

export type Spec = {
	path: Path, -- in the space of `frame`, or the world
	count: number, -- pieces: one for each quarter turn of the curve
	width: number,
	draw: number, -- seconds the brush takes
	wet: number?, -- seconds it stays before it dries
	dry: number?, -- seconds it takes to dry and tear
	frame: (() -> CFrame)?, -- what it follows while it is drawn; it stays in the air afterwards
	hold: boolean?, -- follows `frame` to the end, and stays wet until `dry` is called
	inner: Vector3?, -- the side of the light: toward this point (space of `path`), else down
	drops: number?, -- how many fall while it dries
	grow: number?, -- studs it swells while it is drawn
	drift: Vector3?, -- studs a second, after it is drawn
	streaky: boolean?, -- a dry brush: jade streaks in the ink from the start
}
export type Stroke = { dry: () -> (), alive: () -> boolean }

local cleared = 0 -- when `Ink.clear` was called last

-- Every stroke in the air dries at once: the big blow stands alone. (Those of another Inkdragon near by too: they only
-- go half a second early.)
function Ink.clear()
	cleared = os.clock()
end

local function ease(k: number): number
	return 1 - (1 - k) ^ 2.2
end

function Ink.stroke(spec: Spec): Stroke
	local part = Kit.part("Stroke")
	local origin = CFrame.new(if spec.frame then Vector3.zero else spec.path(0.5))
	local path = spec.path
	local strip =
		Ink.strip(part, math.max(spec.count * 2, 8), LIT[if spec.streaky then 2 else 1], Color3.new(1, 1, 1), 0)
	for _, beam in strip.beams do
		beam.FaceCamera, beam.LightInfluence, beam.Segments = false, 0, 4
	end
	local function follow()
		part.CFrame = if spec.frame then spec.frame() else origin
	end
	local space: Path = if spec.frame
		then path
		else function(s)
			return path(s) - origin.Position
		end
	local inner = if spec.inner then (if spec.frame then spec.inner else spec.inner - origin.Position) else nil
	local function face(tail: number, head: number, alpha: number)
		local eye = part.CFrame:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
		local width = spec.width + (spec.grow or 0) * head
		-- a curve seen from its side gets a thinner line, or the ink would fill it to a black egg
		local middle = space(0.5)
		local normal = (space(0.1) - middle):Cross(space(0.9) - middle)
		if normal.Magnitude > 1 then
			width *= 0.35 + 0.65 * math.abs(normal.Unit:Dot((eye - middle).Unit))
		end
		local toward = if inner
			then inner - space((tail + head) / 2)
			else part.CFrame:VectorToObjectSpace(-Vector3.yAxis)
		Ink.ribbon(strip, space, tail, head, width, eye, toward, alpha)
	end

	-- how near the camera is to the stroke
	local function reach(): number
		local eye = part.CFrame:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
		local least = math.huge
		for i = 0, 4 do
			least = math.min(least, (space(0.1 + i * 0.2) - eye).Magnitude)
		end
		return least
	end

	local wet, dry, born = spec.wet or 0.2, spec.dry or 0.4, os.clock()
	local age, drying, held, owed, look = 0, -1, spec.hold == true, 0, if spec.streaky then 2 else 1
	local first: number? = nil -- `reach` when it was drawn
	local link: RBXScriptConnection
	follow()
	face(0, 0, 1)
	link = RunService.PreRender:Connect(function(dt: number)
		age += dt
		local head = ease(math.min(age / spec.draw, 1))
		if age <= spec.draw + dt or spec.hold then
			follow()
		elseif spec.drift then
			part.CFrame += spec.drift * dt
		end
		if drying < 0 and not held and age > spec.draw + wet then
			drying = 0
		end
		if cleared > born and not spec.hold then
			drying, dry = math.max(drying / dry, 0) * math.min(dry, 0.18), math.min(dry, 0.18)
		end
		local k = 0
		if drying >= 0 then
			drying += dt
			k = drying / dry
			if k >= 1 or not part.Parent then
				link:Disconnect()
				part:Destroy()
				return
			end
			-- it dries: streaks, then rags, and the rags run out toward the lifted end
			local want = if k > 0.45 then 3 else 2
			if want > look then
				look = want
				Ink.paint(strip, LIT[want])
			end
			owed += dt / dry * (spec.drops or 6)
			while owed >= 1 do
				owed -= 1
				local at = part.CFrame * space(math.random())
				Ink.fall(at, math.clamp(spec.width / 3, 0.25, 1.2))
			end
		end
		-- a runner's camera flies through what was left in the air: it clears out of the way, or it would black out the view
		local seen = 1
		if age > spec.draw and not spec.hold then
			local now = reach()
			first = first or now
			seen = math.clamp((now / (first :: number) - 0.3) / 0.4, 0, 1)
		end
		face(math.max(k - 0.35, 0) / 0.65 * 1.1, head, 1 - (1 - math.max(k - 0.7, 0)) * seen)
	end)
	return {
		dry = function()
			held = false
			if drying < 0 then
				drying = 0
			end
		end,
		alive = function()
			return part.Parent ~= nil
		end,
	}
end

-- One lens of light across the view at `at`, there for an instant: the contact of a blow. `lean` in radians.
function Ink.gleam(at: Vector3, lean: number, long: number, width: number, life: number)
	local part = Kit.part("Gleam")
	part.CFrame = CFrame.new(at)
	local halo = Ink.strip(part, 4, WET, Ink.JADE, 1)
	local core = Ink.strip(part, 4, WET, Ink.JADE:Lerp(Color3.new(1, 1, 1), 0.75), 1)
	for i, strip in { halo, core } do
		for _, beam in strip.beams do
			beam.ZOffset = i * 0.5 + 1 -- on the body it hits, not inside
		end
		Ink.wipe(strip, 0, 1, if i == 1 then 0.25 else 0)
	end
	local born = os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		local k = (os.clock() - born) / life
		if k >= 1 or not part.Parent then
			link:Disconnect()
			part:Destroy()
			return
		end
		local view = workspace.CurrentCamera.CFrame
		local way = (view * CFrame.Angles(0, 0, lean)).XVector * long * (0.75 + 0.25 * ease(k))
		local eye = view.Position - at
		for i, strip in { halo, core } do
			Ink.lay(strip, function(s)
				return way * (s - 0.5) * (if i == 1 then 1 else 0.8)
			end, width * (1 - k) ^ 0.7 * (if i == 1 then 1 else 0.45), eye, 0.5)
		end
	end)
end

-- A four-pointed star of light where a blow lands, and the light it throws.
function Ink.star(at: Vector3, lean: number, size: number, life: number)
	Ink.gleam(at, lean, size * 1.5, size * 0.2, life)
	Ink.gleam(at, lean + math.pi / 2, size * 0.8, size * 0.16, life * 0.8)
	Kit.flash(at, Ink.GLOW, 2.5 + size * 0.4)
end

-- The struck body lights up for an instant. A giant (`size` in people) mostly in its outline: filled, it is a green slab.
function Ink.struck(body: Model, strength: number, size: number?)
	local big = math.max(size or 1, 1)
	local light = Instance.new("Highlight")
	light.Adornee = body
	light.FillColor = Ink.JADE:Lerp(Color3.new(1, 1, 1), 0.45)
	light.FillTransparency = 1 - 0.6 * strength / big ^ 2.5
	light.OutlineColor = Ink.JADE
	light.OutlineTransparency = if big > 1.3 then 0.3 else 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Parent = body
	TweenService:Create(
		light,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
	task.delay(0.22, light.Destroy, light)
end

-- The first use of a picture is a blank slab until it has been drawn once: each is drawn, as good as invisible, before
-- the eye.
function Ink.warm()
	local all: { string } = { WET, DRY, TORN, EDGE, DROPS, BLOTS[1], BLOTS[2], LIT[1], LIT[2], LIT[3] }
	local part = Kit.part("WarmInk")
	for i, texture in all do
		local strip = Ink.strip(part, 1, texture, Ink.BLACK, 0)
		Ink.lay(strip, function(s)
			return Vector3.new(s - 0.5, i * 0.1 - 0.4, 0)
		end, 0.1)
		Ink.wipe(strip, 0, 1, 0.98)
	end
	local link = RunService.PreRender:Connect(function()
		part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
	end)
	task.delay(10, function()
		link:Disconnect()
		part:Destroy()
	end)
	local pictures = {}
	for i, texture in all do
		local decal = Instance.new("Decal")
		decal.Texture = texture
		pictures[i] = decal
	end
	ContentProvider:PreloadAsync(pictures)
end

return Ink
