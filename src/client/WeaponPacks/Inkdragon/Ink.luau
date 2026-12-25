--!strict
-- The ink of Inkdragon: one brush stroke that everything is made of (cuts, block, draw, dragon), its drops and blots.
-- A stroke runs along a curve `path(s)`, s = 0 where the brush lands, 1 where it lifts. It is black, with a thin line of
-- jade light along its inner edge; it is drawn, stays wet, dries into streaks and tears.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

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
local BLOTS = { asset(98643202669590), asset(113631335048390) }
local DROPS = asset(119317062468826)
Ink.WET, Ink.DRY, Ink.TORN, Ink.EDGE = WET, DRY, TORN, EDGE

export type Path = (s: number) -> Vector3

-- A strip: beams end to end along a path, one picture over all of them ------------------------------------------------------

export type Strip = { nodes: { Attachment }, beams: { Beam }, last: { number }, over: number }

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
	return { nodes = nodes, beams = beams, last = { -1, -1, -1 }, over = if light > 0 then 0 else 0.048 / count }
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
	local frame = Kit.facing(at, way)
	throw(DROP, frame, Ink.BLACK, scale, amount)
	throw(SPARK, frame, Ink.JADE, math.sqrt(scale), math.ceil(amount / 3))
end

-- One drop lets go at `at`.
function Ink.fall(at: Vector3, scale: number)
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
	count: number, -- beams: one for each quarter turn of the curve
	width: number,
	draw: number, -- seconds the brush takes
	wet: number?, -- seconds it stays before it dries
	dry: number?, -- seconds it takes to dry and tear
	frame: (() -> CFrame)?, -- what it follows while it is drawn; it stays in the air afterwards
	hold: boolean?, -- follows `frame` to the end, and stays wet until `dry` is called
	edge: number?, -- how strong the line of light is, 0 = none
	rim: boolean?, -- false = no light behind the ink: right before the eye it shows as blocks
	inner: Vector3?, -- the side of the light: toward this point (space of `path`), else down
	texture: string?,
	drops: number?, -- how many fall while it dries
	grow: number?, -- studs it swells while it is drawn
	drift: Vector3?, -- studs a second, after it is drawn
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
	local light = spec.edge or 1
	local body = Ink.strip(part, spec.count, spec.texture or DRY, Ink.BLACK, 0)
	local edge = if light > 0 then Ink.strip(part, spec.count, EDGE, Ink.JADE, 1) else nil
	-- a rim of light behind the black: it draws the stroke's outline at night
	local rim = if light > 0 and spec.rim ~= false then Ink.strip(part, spec.count, WET, Ink.GLOW, 1) else nil
	if rim then
		for _, beam in rim.beams do
			beam.ZOffset = -0.6 -- less, and a black piece, which is longer, can sort behind its own rim
		end
	end
	if edge then
		for _, beam in edge.beams do
			-- it lies on the ink, which makes it bright on any ground; right before the eye the next piece of ink is much nearer
			beam.ZOffset = if spec.rim == false then 1.6 else 0.5
		end
	end
	if edge and spec.count < 6 then
		-- the long wide pieces of a cut: the layers lie at different depths, so at a joint the nearer piece's light shows
		-- beside its ink, and its ink hides the farther light. Measured: this much overlap closes both.
		body.over, edge.over = 0.1 / spec.count, 0.15 / spec.count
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
	-- turns the stroke to the camera; the light lies along one side of it
	local point = math.max(0.3, 1 / spec.count) -- both ends run out to a point over this share of it
	local function face(head: number)
		local eye = part.CFrame:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
		local width = spec.width + (spec.grow or 0) * head
		-- a curve seen from its side gets a thinner line, or the ink would fill it to a black egg
		local middle = space(0.5)
		local normal = (space(0.1) - middle):Cross(space(0.9) - middle)
		if normal.Magnitude > 1 then
			width *= 0.35 + 0.65 * math.abs(normal.Unit:Dot((eye - middle).Unit))
		end
		Ink.lay(body, space, width, eye, point)
		if rim then
			Ink.lay(rim, space, width * 1.12 + 0.12, eye, point)
		end
		if not edge then
			return
		end
		Ink.lay(edge, function(s)
			local at = space(s)
			local across = (space(s + 0.01) - space(s - 0.01)):Cross(eye - at)
			if across.Magnitude < 1e-4 then
				return at
			end
			local toward = if inner then inner - at else part.CFrame:VectorToObjectSpace(-Vector3.yAxis)
			local taper = math.clamp(math.min(s, 1 - s) / point, 0, 1)
			return at + across.Unit * (if across:Dot(toward) < 0 then -1 else 1) * width * 0.24 * taper
		end, math.min(width * 0.3, if spec.hold then 0.6 else 0.36), eye, point)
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
	local age, drying, held, owed, look = 0, -1, spec.hold == true, 0, 1
	local first: number? = nil -- `reach` when it was drawn
	local link: RBXScriptConnection
	follow()
	face(0)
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
				Ink.paint(body, if want == 3 then TORN else DRY)
			end
			owed += dt / dry * (spec.drops or 6)
			while owed >= 1 do
				owed -= 1
				local at = part.CFrame * space(math.random())
				Ink.fall(at, math.clamp(spec.width / 3, 0.25, 1.2))
			end
		end
		face(head)
		-- a runner's camera flies through what was left in the air: it clears out of the way, or it would black out the view
		local seen = 1
		if age > spec.draw and not spec.hold then
			local now = reach()
			first = first or now
			seen = math.clamp((now / (first :: number) - 0.3) / 0.4, 0, 1)
		end
		local tail = math.max(k - 0.35, 0) / 0.65
		Ink.wipe(body, tail * 1.1, head, 1 - (1 - math.max(k - 0.7, 0)) * seen)
		if edge then
			-- the light goes first: bright while it is drawn, out when it dries
			local glow = seen * light * (if drying < 0 then 1 else math.max(1 - k * 2.2, 0))
			Ink.wipe(edge, tail * 1.1, head, 1 - glow)
			if rim then
				Ink.wipe(rim, tail * 1.1, head, 1 - 0.45 * glow)
			end
		end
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
	Kit.flash(at, Ink.GLOW, 8 + size)
end

-- The struck body lights up for an instant.
function Ink.struck(body: Model, strength: number)
	local light = Instance.new("Highlight")
	light.Adornee = body
	light.FillColor = Ink.JADE:Lerp(Color3.new(1, 1, 1), 0.45)
	light.FillTransparency = 1 - strength
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Parent = body
	TweenService
		:Create(light, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FillTransparency = 1 })
		:Play()
	task.delay(0.22, light.Destroy, light)
end

-- The first use of a picture is a blank slab until it has been drawn once: each is drawn, as good as invisible, before
-- the eye.
function Ink.warm()
	local all: { string } = { WET, DRY, TORN, EDGE, DROPS, BLOTS[1], BLOTS[2] }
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
