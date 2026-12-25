--!strict
-- The gold light of the Fate Cards: strokes that run out to points. They are bent beams, one smooth curve however few
-- frames there are: the comet behind a thrown card, the cut a card leaves in what it hits, and rays along the ground.
local ContentProvider = game:GetService("ContentProvider")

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
local LENS = "rbxassetid://82296590909741" -- white, a point at each end (art/fatecards/make.sh)
local SLIM = 1.3 -- the points of the lens are so fine that a cut looks shorter than its beam
local ABOVE = 0.5 -- studs: the lowest point of a cut stays this far over the ground, clear of the soil

local ready = false -- a beam whose picture is still loading is a plain slab: no cuts until it is there

local function make(layers: { Layer }, lift: number, picture: string?): Beams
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
		if picture then -- one picture over the whole length
			beam.Texture, beam.TextureMode = picture, Enum.TextureMode.Stretch
			beam.TextureLength, beam.TextureSpeed = 1, 0
		end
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

-- The ribbon behind something that flies: `where` says where it is at a second of its flight. A drop with a point at each
-- end, thickest near the front, and behind what flies: a thin card seen from its edge would show any flat front.
function Light.comet(wide: number, long: number, where: (t: number) -> Vector3): Comet
	if not ready then
		return { step = function() end, stop = function() end }
	end
	local beams = make(COMET, -0.5, LENS)
	for _, one in beams.list do
		one.beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.1),
			NumberSequenceKeypoint.new(0.8, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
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
		lay(beams, b, push, a, pull, width * 0.5, width)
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
-- Both must lie across the line of sight, because a beam turns to the eye by itself. Each layer is one beam from point to
-- point (a parabola), its lens shape comes from a picture: two halves with a width of their own would show their joint.
-- It is there at once, grows a little, thins and fades out. A half that would run into the ground is a shorter piece of the
-- same bow, so it still ends in a point above the soil.
function Light.cut(at: Vector3, way: Vector3, bow: Vector3, wide: number, life: number, lift: number)
	if not ready then
		return
	end
	local side, long = way.Unit, way.Magnitude / 2 * SLIM
	bow *= SLIM
	local beams = make(CUT, lift, LENS)
	local from, to = -room(at, -side * long, bow), room(at, side * long, bow)
	Stage.run(life, function(t)
		local grown = 0.55 + 0.45 * Stage.ease(t, -0.02, 0.05) + 0.2 * t / life
		local thin = wide * (1 - 0.6 * Stage.ease(t, life * 0.3, life))
		local gone = Stage.ease(t, life * 0.4, life * 0.9) -- faded before it is a wire
		local run, bend = side * long * grown, bow * grown
		local middle = at + bend * 0.5
		-- the dark rim lies only round the two points, never across the middle, and it is gone before the gold
		local rim = Stage.ease(t, life * 0.2, life * 0.6)
		beams.list[1].beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.28, rim),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(0.72, rim),
			NumberSequenceKeypoint.new(1, 1),
		})
		-- seen from afar the picture is a small copy whose point is a flat edge: the beam itself fades to nothing there
		local tip = 1 - (1 - gone) * 0.2
		for i = 2, #beams.list do
			beams.list[i].beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.12, tip),
				NumberSequenceKeypoint.new(0.3, gone),
				NumberSequenceKeypoint.new(0.7, gone),
				NumberSequenceKeypoint.new(0.88, tip),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		local third = (to - from) / 3
		lay(
			beams,
			middle + run * from - bend * from * from,
			(run - bend * 2 * from) * third,
			middle + run * to - bend * to * to,
			(run - bend * 2 * to) * third,
			thin,
			thin
		)
	end, function()
		beams.part:Destroy()
	end)
end

-- Draws the picture of a cut before the eye, as good as invisible, so that the first cut has it.
function Light.warm()
	local beams = make(CUT, 0, LENS)
	local there = false
	repeat -- the first call right after joining can fail, so it asks again
		ContentProvider:PreloadAsync({ beams.list[1].beam }, function(_, status)
			there = there or status == Enum.AssetFetchStatus.Success
		end)
		task.wait(1)
	until there
	for _, one in beams.list do
		one.beam.Transparency = NumberSequence.new(0.98)
	end
	Stage.run(4, function()
		local eye = workspace.CurrentCamera.CFrame
		local way = eye.RightVector
		lay(beams, eye * Vector3.new(-1, 0, -7), way, eye * Vector3.new(1, 0, -7), way, 0.5, 0.5)
	end, function()
		ready = true
		beams.part:Destroy()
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
