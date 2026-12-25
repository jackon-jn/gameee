--!strict
-- The gold light of the Fate Cards: strokes that run out to points. They are bent beams, one smooth curve however few
-- frames there are: the comet behind a thrown card, the cut a card leaves in what it hits, and rays along the ground.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Stage = require(script.Parent.Stage)

local Light = {}

type Layer = { color: Color3, wide: number, emission: number, brightness: number, offset: number }
type Beams = { part: Part, list: { { beam: Beam, a: Attachment, b: Attachment, wide: number } } }

local HOT = Color3.fromRGB(255, 232, 178)
local COMET: { Layer } = {
	{ color = Stage.VIOLET, wide = 1.35, emission = 0.2, brightness = 1.6, offset = 0 },
	{ color = Stage.GOLD, wide = 0.55, emission = 0.5, brightness = 2.4, offset = 0.1 },
	{ color = HOT, wide = 0.18, emission = 0.7, brightness = 2.4, offset = 0.2 },
}
-- a cut stands before a bright sky as often as before a dark body: a thin dark rim keeps its shape
local CUT: { Layer } = {
	{ color = Stage.DEEP, wide = 1.22, emission = 0, brightness = 1, offset = 0 },
	{ color = Stage.EMBER, wide = 1, emission = 0.35, brightness = 2.2, offset = 0.1 },
	{ color = Stage.GOLD, wide = 0.66, emission = 0.5, brightness = 2.5, offset = 0.2 },
	{ color = HOT, wide = 0.3, emission = 0.8, brightness = 2.6, offset = 0.3 },
}

local GROWN = 1.2 -- how long a cut is at its end, compared with its start
local ABOVE = 0.5 -- studs: the lowest point of a cut stays this far over the ground, clear of the soil

local function make(layers: { Layer }, lift: number): Beams
	local part = Kit.part("Stroke")
	part.CFrame = CFrame.new()
	local list = {}
	for _, layer in layers do
		local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
		beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = a, b, true, 18
		beam.Color, beam.LightInfluence = ColorSequence.new(layer.color), 0
		beam.LightEmission, beam.Brightness = layer.emission, layer.brightness
		beam.Transparency, beam.ZOffset = NumberSequence.new(0), lift + layer.offset
		beam.Width0, beam.Width1 = 0, 0
		a.Parent, b.Parent, beam.Parent = part, part, part
		table.insert(list, { beam = beam, a = a, b = b, wide = layer.wide })
	end
	part.Parent = Kit.folder()
	return { part = part, list = list }
end

local function along(at: Vector3, way: Vector3): CFrame -- its X axis runs along `way`
	return CFrame.lookAlong(at, if way.Magnitude > 0.001 then way else Vector3.yAxis) * CFrame.Angles(0, math.pi / 2, 0)
end

-- From `p` to `q`, leaving along `out` and arriving along `into` (their lengths: how far the bend reaches).
local function lay(beams: Beams, p: Vector3, out: Vector3, q: Vector3, into: Vector3, wide0: number, wide1: number)
	for _, one in beams.list do
		one.a.CFrame, one.b.CFrame = along(p, out), along(q, into)
		one.beam.CurveSize0, one.beam.CurveSize1 = out.Magnitude, into.Magnitude
		one.beam.Width0, one.beam.Width1 = wide0 * one.wide, wide1 * one.wide
	end
end

export type Comet = { step: (now: number) -> (), stop: (now: number) -> () }

-- The ribbon behind something that flies: `where` says where it is at a second of its flight.
function Light.comet(wide: number, long: number, where: (t: number) -> Vector3): Comet
	local beams = make(COMET, 0)
	local function draw(head: number, tail: number, width: number)
		local span = head - tail
		local a, b = where(head), where(tail)
		local pull = (a - where(head - 0.012)) / 0.012 * span / 3
		local push = (where(tail + 0.012) - b) / 0.012 * span / 3
		-- never bent further than it is long, whatever one slow frame says
		local most = (a - b).Magnitude * 0.6
		if pull.Magnitude > most then
			pull = pull.Unit * most
		end
		if push.Magnitude > most then
			push = push.Unit * most
		end
		lay(beams, b, push, a, pull, 0, width)
	end
	return {
		step = function(now)
			local eye = (where(now) - workspace.CurrentCamera.CFrame.Position).Magnitude
			draw(now, math.max(now - long, 0), wide * math.min(now / 0.06, 1) * math.clamp(eye / 18, 0.3, 1))
		end,
		stop = function(now) -- its end runs up to where it stopped
			local begun = math.max(now - long, 0)
			local span = now - begun
			Stage.run(math.max(span * 0.8, 0.05), function(t)
				local u = math.min(t / math.max(span * 0.8, 0.05), 1)
				draw(now, begun + span * u, wide * (1 - u))
			end, function()
				beams.part:Destroy()
			end)
		end,
	}
end

-- How much of a cut's half (1 = all of it) fits between `at` and the ground when it has grown to its full length.
local function room(at: Vector3, half: Vector3, bow: Vector3): number
	local far = half * GROWN
	local drop = math.max(-far.Y, 0) + math.max(bow.Y, 0) * GROWN
	if far.Y > -0.5 then -- a flat cut stays over the ground by itself
		return 1
	end
	local under = Kit.floor(at)
	local there = Kit.floor(Vector3.new(at.X + far.X, at.Y, at.Z + far.Z))
	local ground =
		math.max(if under then under.position.Y else -math.huge, if there then there.position.Y else -math.huge)
	return math.clamp((at.Y - ground - ABOVE) / drop, 0.3, 1)
end

-- One cut: a bow with a point at each end through `at`. `way` runs along it, `bow` is how far its middle stands out.
-- Both must lie across the line of sight: a beam turns to the eye by itself, so halves that run at the eye come apart.
-- It is there at once, grows a little and thins out. A half that would run into the ground is a shorter piece of the
-- same bow, so it still ends in a point above the soil.
function Light.cut(at: Vector3, way: Vector3, bow: Vector3, wide: number, life: number, lift: number)
	local half, long = way.Unit, way.Magnitude / 2
	local right, left = make(CUT, lift), make(CUT, lift)
	local short = { room(at, half * long, bow), room(at, -half * long, bow) }
	Stage.run(life, function(t)
		local grown = 0.55 + 0.45 * Stage.ease(t, -0.02, 0.05) + 0.2 * t / life
		local thin = wide * (1 - Stage.ease(t, life * 0.3, life))
		local h, b = long * grown, bow * grown
		local middle = at + b * 0.5
		-- the dark rim lies only round the two points, never across the middle, and it is gone before the gold
		local rim = Stage.ease(t, life * 0.2, life * 0.6)
		local dark = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 1),
			NumberSequenceKeypoint.new(0.45, rim),
			NumberSequenceKeypoint.new(1, rim),
		})
		for i, beams in { right, left } do
			beams.list[1].beam.Transparency = dark
			local side = if i == 1 then half else -half
			local k = short[i]
			local run, bend = h * k, b * k * k
			local reach = middle + side * run - bend
			-- a parabola's half as a beam: both bends point at the spot half way out on the level of the middle
			-- it begins a hair on the other side: the halves overlap, so no seam is seen from close by
			lay(beams, middle - side * run * 0.01, side * run * 0.36, reach, (side * run / 2 - bend) * (2 / 3), thin, 0)
		end
	end, function()
		right.part:Destroy()
		left.part:Destroy()
	end)
end

-- A thin ray that shoots from `from` along `way` (its length: how far). It stays rooted there, thins out and fades.
function Light.ray(from: Vector3, way: Vector3, wide: number, life: number)
	local back, front = make(COMET, 0.5), make(COMET, 0.5)
	-- seen from near it is thinner, or it stands there like a spike
	local eye = (from + way * 0.3 - workspace.CurrentCamera.CFrame.Position).Magnitude
	wide *= math.clamp(eye / 34, 0.2, 1)
	Stage.run(life, function(t)
		local u = t / life
		local head = 1 - (1 - u) ^ 4
		local widest = head * 0.22
		local thick, lean = wide * (1 - u), way * 0.05
		local gone = NumberSequence.new(math.clamp((u - 0.25) / 0.55, 0, 1)) -- faded before it is a wire
		for _, beams in { back, front } do
			for _, one in beams.list do
				one.beam.Transparency = gone
			end
		end
		lay(back, from, lean, from + way * widest, lean, 0, thick)
		lay(front, from + way * widest, lean, from + way * head, lean, thick, 0)
	end, function()
		back.part:Destroy()
		front.part:Destroy()
	end)
end

return Light
