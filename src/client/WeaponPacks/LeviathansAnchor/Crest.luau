--!strict
-- The slash of Leviathan's Anchor: one strip of sea with claws of foam on its outer side, bent by its bones along the
-- way of the anchor. It is a point at both ends and rolls on outward while it breaks.
local Water = require(script.Parent.Water)

local RINGS = 22 -- pairs of bones, ring 0 is the tail
local NATURAL = 7 -- studs, length of the piece
local FULL = 2 -- the piece is this much bigger here
local HALF = 1.75 -- half the width in studs between the bones; the claws reach further
local LONG = 19 -- longest strip in studs
local FINE = 0.35 -- studs between two points of the way
local AHEAD = 0.9 -- studs that the strip lies outside the edge: a longer bow, not a wider one
local ROLL = 4.2 -- studs a second that the strip goes on outward
local SETTLE = 0.42 -- seconds from the end of the cut to nothing
local HURRY = 0.16 -- the same once the next blow has begun: two waves never lie over each other
local SOFTEN = 10 -- how often the way is evened out: a few pictures a second must not leave corners in the wave
local FOLD = 0.75 -- in a bend the strip is at most this share of the bend's radius wide, or it would fold
local EYE = 5.4 -- in first person the strip is never nearer than this
local POINT = 0.45 -- in first person: how fast the strip widens from its point, in studs of half width per stud
local LOW = math.rad(27) -- in first person it stays inside this height of the view

-- An imported bone is turned half round.
local REST = CFrame.Angles(0, math.pi, 0)

type Point = { at: Vector3, out: Vector3, way: number, born: number }

local Crest = {}

local function bones(part: MeshPart): { { Bone } }
	local list = {}
	local middle = Water.SHAPES.Crest.middle
	for i = 0, RINGS - 1 do
		local pair = {}
		for side, x in { 1, -1 } do -- the side of the foam, the inner side
			local bone = Instance.new("Bone")
			bone.Name = string.format("Crest%02d%s", i, if side == 1 then "a" else "b")
			bone.CFrame = CFrame.new((Vector3.new(x, i * NATURAL / (RINGS - 1), 0) - middle) * FULL) * REST
			bone.Parent = part
			pair[side] = bone
		end
		list[i + 1] = pair
	end
	return list
end

-- Moves a point of the way into the view: a curve round the eye instead of one that runs over the head or the feet.
-- The second value says how much the point is ahead: 0 above, below and behind the eye, 1 in the picture.
local function seen(camera: CFrame, at: Vector3): (Vector3, number)
	local p = camera:PointToObjectSpace(at)
	local flat = Vector3.new(p.X, 0, p.Z)
	if flat.Magnitude < 0.1 then
		flat = -Vector3.zAxis
	end
	local up = LOW * math.tanh(math.atan2(p.Y, flat.Magnitude) / LOW)
	local far = math.max(p.Magnitude, EYE)
	return camera:PointToWorldSpace(flat.Unit * (far * math.cos(up)) + Vector3.yAxis * (far * math.sin(up))),
		math.clamp((-p.Z / math.max(p.Magnitude, 0.01) - 0.25) / 0.3, 0, 1)
end

export type Cut = {
	at: () -> CFrame, -- the middle of the edge now, its +Y points outward
	from: number, -- seconds from now
	to: number,
	size: number,
	slim: number?, -- a share of the usual width
	close: boolean, -- seen through the own eyes
	alive: () -> boolean, -- false as soon as the next blow begins
	moved: ((at: Vector3, move: Vector3, out: Vector3) -> ())?, -- for each frame of the cut
}

function Crest.cut(cut: Cut)
	local part = if Water.room(60) then Water.piece("Crest") else nil
	if not part then
		return
	end
	part.Size = Water.SHAPES.Crest.size * FULL
	local rings = bones(part)
	local points: { Point } = {}
	local before = cut.at()
	local ended, way, flip, gone = nil :: number?, 0, 1, 0
	local job: Water.Job
	job = Water.run(part, 0, cut.to + SETTLE + 0.1, function(_, age, dt)
		local now = cut.at()
		local going = ended == nil and age < cut.to and cut.alive()
		if going and age >= cut.from then
			local move = now.Position - before.Position
			if move.Magnitude > 0.02 and move.Magnitude < math.max(300 * dt, 14) then
				local steps = math.ceil(move.Magnitude / FINE)
				local last = before.Position
				for i = 1, steps do
					local frame = before:Lerp(now, i / steps)
					way += (frame.Position - last).Magnitude
					last = frame.Position
					table.insert(points, { at = frame.Position, out = frame.UpVector, way = way, born = age })
				end
				if cut.moved then
					cut.moved(now.Position, move, now.UpVector)
				end
			end
		end
		before = now
		if not going and not ended then
			ended = age
			job.life = math.min(job.life, age + SETTLE)
		end
		if ended then
			gone = math.min(gone + dt / (if cut.alive() then SETTLE else HURRY), 1)
		end
		local tail = math.max(way - LONG * cut.size, 0)
		tail += (way - tail) * gone ^ 2.5
		if #points < 4 or way - tail < 0.6 then
			part.Transparency = 1
			return
		end

		-- the points of the strip, spread evenly
		local camera = workspace.CurrentCamera.CFrame
		local at, out = table.create(RINGS) :: { Vector3 }, table.create(RINGS) :: { Vector3 }
		local n, middle = 1, Vector3.zero
		local ahead = table.create(RINGS) :: { number }
		for i = 1, RINGS do
			local want = tail + (way - tail) * (i - 1) / (RINGS - 1)
			while n < #points - 1 and points[n + 1].way < want do
				n += 1
			end
			local one, two = points[n], points[n + 1]
			local k = math.clamp((want - one.way) / math.max(two.way - one.way, 0.001), 0, 1)
			local old = math.min(age - one.born, 0.4)
			out[i] = one.out:Lerp(two.out, k)
			local spot = one.at:Lerp(two.at, k) + out[i] * (old * ROLL * cut.size + (if cut.close then 0 else AHEAD))
			at[i], ahead[i] = spot, 1
		end
		for _ = 1, SOFTEN do
			local last, lean = at[1], out[1]
			for i = 2, RINGS - 1 do
				local here, up = at[i], out[i]
				at[i] = here * 0.5 + (last + at[i + 1]) * 0.25
				out[i] = up * 0.5 + (lean + out[i + 1]) * 0.25
				last, lean = here, up
			end
		end
		for i = 1, RINGS do
			if cut.close then
				at[i], ahead[i] = seen(camera, at[i])
			end
			middle += at[i] / RINGS
		end
		-- what passes over the head must not hang in the picture: it is drawn together into the nearest ring ahead
		for i = RINGS - 1, 1, -1 do
			at[i] = if ahead[i] == 0 then at[i + 1] else at[i]
		end
		for i = 2, RINGS do
			at[i] = if ahead[i] == 0 then at[i - 1] else at[i]
		end

		-- close to the eyes a blunt end would be a thick stump: every end in the picture runs out to a point, measured
		-- from the last ring that is ahead
		local half =
			table.create(RINGS, HALF * cut.size * (cut.slim or 1) * (1 - gone ^ 2) * math.min((way - tail) / 17, 1))
		if cut.close then
			for _, run in { { RINGS, 1, -1 }, { 1, RINGS, 1 } } do
				local tip: Vector3? = nil
				for i = run[1], run[2], run[3] do
					if ahead[i] == 0 then
						tip = nil
						half[i] = 0
					else
						local from = tip or at[i]
						tip = from
						half[i] = math.min(half[i], POINT * (at[i] - from).Magnitude)
					end
				end
			end
		else -- a point at both ends, no wider than a bend allows, and thin where it would fill the view
			for i = 1, RINGS do
				local k = (i - 1) / (RINGS - 1)
				local near = math.clamp(((at[i] - camera.Position).Magnitude - 5) / 7, 0, 1)
				half[i] *= math.min(k / 0.2, (1 - k) / 0.14, 1) ^ 0.7 * near
				if i > 1 and i < RINGS then
					local one, two = at[i] - at[i - 1], at[i + 1] - at[i]
					local angle = one:Angle(two)
					half[i] = math.min(half[i], FOLD * (one.Magnitude + two.Magnitude) / 2 / math.max(angle, 0.01))
				end
			end
			for _ = 1, 3 do -- the width changes softly
				local last = half[1]
				for i = 2, RINGS - 1 do
					local here = half[i]
					half[i] = math.min(here, (last + here * 2 + half[i + 1]) / 4)
					last = here
				end
			end
		end

		-- each pair of bones lies across the way: along the blade, and leaned so that the wide side meets the eye
		local along, side, votes = table.create(RINGS) :: { Vector3 }, table.create(RINGS) :: { Vector3 }, 0
		for i = 1, RINGS do
			local y = at[math.min(i + 1, RINGS)] - at[math.max(i - 1, 1)]
			along[i] = if y.Magnitude > 0.001 then y.Unit else Vector3.zAxis
			side[i] = along[i]:Cross((camera.Position - at[i]).Unit)
			out[i] -= along[i] * out[i]:Dot(along[i])
			votes += side[i]:Dot(out[i])
		end
		if math.abs(votes) > 2 or #points < 12 then
			flip = if votes < 0 then -1 else 1
		end
		part.CFrame = CFrame.new(middle)
		for i = 1, RINGS do
			local x = side[i] * flip * (if cut.close then 3 elseif cut.slim then 0.45 else 0.9) + out[i]
			x = if x.Magnitude > 0.01 then x.Unit else Vector3.xAxis
			local y = along[i]
			x = (x - y * x:Dot(y)).Unit
			local reach = half[i] * ahead[i]
			for s, bone in rings[i] do
				local spot = at[i] + x * (if s == 1 then reach else -reach)
				bone.Transform = (part.CFrame * bone.CFrame):Inverse() * CFrame.fromMatrix(spot, x, y) * REST
			end
		end
		part.Transparency = math.clamp((gone - 0.8) / 0.2, 0, 1)
	end)
end

return Crest
