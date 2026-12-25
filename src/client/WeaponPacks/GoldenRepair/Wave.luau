--!strict
-- The slash of the Golden Repair: a strip of painted porcelain glaze on a strip of gold, bent by their bones along the way
-- of the head. It is a point at the axe and at its tail. At the end of the cut the glaze breaks into crumbs that fly
-- on, and the gold under it draws together to a line and is gone.
local Kit = require(script.Parent.Parent.Parent.FireballFx.Kit)
local Shards = require(script.Parent.Shards)

local RINGS = 20 -- pairs of bones, ring 0 is the tail
local NATURAL = 7 -- studs, length of the piece
local HALF = 1.35 -- half the width in studs
local LONG = 17 -- longest strip in studs
local FINE = 0.35 -- studs between two points of the way
local GROW = 0.05 -- seconds in which the tail runs back along the lead
local SETTLE = 0.34 -- seconds from the end of the cut to nothing
local GLAZE = 0.7 -- share of the gold's width that the glaze covers
local LIFT = 0.09 -- studs by which the glaze lies nearer to the eye
local EYE = 5.2 -- in first person the strip is never nearer than this
local POINT = 0.45 -- in first person: how fast the strip widens from its point, in studs of half width per stud
local LOW = math.rad(27) -- in first person it stays inside this height of the view

-- A bone of the piece points along its own axes, not along those of the piece.
local REST = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 1, 0))

type Point = { at: Vector3, out: Vector3, way: number, born: number }

local Wave = {}

local function bones(part: MeshPart): { { Bone } }
	local list, middle = {}, Shards.middle(part.Name)
	for i = 0, RINGS - 1 do
		local pair = {}
		for side, x in { 0.5, -0.5 } do -- inner side, outer side
			local bone = Instance.new("Bone")
			bone.Name = string.format("Wave%02d%s", i, if side == 1 then "a" else "b")
			bone.CFrame = CFrame.new(Vector3.new(x, 0, i * NATURAL / (RINGS - 1) - NATURAL / 2) - middle) * REST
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
	root: BasePart,
	head: Vector3, -- the middle of the edge in the space of `root`
	from: number, -- seconds from now
	to: number,
	size: number,
	glow: number,
	crumbs: number, -- how many the glaze breaks into
	close: boolean, -- seen through the own eyes
	alive: () -> boolean, -- false as soon as the next blow begins
	body: BasePart?,
	lead: { Vector3 }?, -- where the strip comes from, and the bend on its way to the head, in the space of `body`
	moved: ((at: Vector3, move: Vector3, out: Vector3) -> ())?, -- for each frame of the cut
}

function Wave.cut(cut: Cut)
	local part = if Shards.room(90) then Shards.piece("Lining") else nil
	local glaze = Shards.piece("Glaze")
	if not part or not glaze then
		return
	end
	local rings, upper = bones(part), bones(glaze)
	local broken = false
	part.Destroying:Once(function()
		glaze:Destroy()
	end)
	local points: { Point } = {}
	local before = cut.root.CFrame
	local ended, way, flip = nil :: number?, 0, 1
	local led = 0 -- length of the lead
	-- The swing before the cut as one wide bow over the shoulder: the head itself goes too short a way there to be seen.
	local function begin(lead: { Vector3 }, space: CFrame, to: Vector3, up: Vector3, age: number)
		local last: Vector3?
		for i = 0, 30 do
			local k = i / 30
			local at = lead[1]:Lerp(lead[2], k):Lerp(lead[2]:Lerp(to, k), k)
			way += if last then (at - last).Magnitude else 0
			last = at
			local out = space:VectorToWorldSpace((at - Vector3.yAxis).Unit):Lerp(up, k * k * k)
			table.insert(points, {
				at = space * at,
				out = out,
				way = way,
				born = age,
			})
		end
		led = way
	end
	local job: Shards.Job
	job = Shards.run(part, 0, cut.to + SETTLE + 0.1, function(_, age)
		local now = cut.root.CFrame
		local going = ended == nil and age < cut.to and cut.root.Parent ~= nil and cut.alive()
		if going and age >= cut.from then
			local a, b = before * cut.head, now * cut.head
			local move = b - a
			if cut.lead and cut.body and #points == 0 then
				local space = cut.body.CFrame
				begin(cut.lead, space, space:PointToObjectSpace(a), before.UpVector, age)
			end
			if move.Magnitude > 0.02 and move.Magnitude < 14 then
				local steps = math.ceil(move.Magnitude / FINE)
				local last = a
				for i = 1, steps do
					local frame = before:Lerp(now, i / steps)
					local at = frame * cut.head
					way += (at - last).Magnitude
					last = at
					table.insert(points, { at = at, out = frame.UpVector, way = way, born = age })
				end
				if cut.moved then
					cut.moved(b, move, now.UpVector)
				end
			end
		end
		before = now
		if not going and not ended then
			ended = age
			job.life = math.min(job.life, age + SETTLE)
		end
		local gone = if ended then math.clamp((age - ended) / SETTLE, 0, 1) else 0
		local tail = math.max(way - LONG * cut.size, 0)
		tail = math.max(tail, led * (1 - (age - cut.from) / GROW))
		tail += (way - tail) * gone ^ 2.5
		if #points < 4 or way - tail < 0.6 then
			part.Transparency, glaze.Transparency = 1, 1
			if ended then
				glaze:Destroy()
			end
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
			local spot = one.at:Lerp(two.at, k) + out[i] * (old * 3.4 * cut.size)
			at[i], ahead[i] = spot, 1
			if cut.close then
				at[i], ahead[i] = seen(camera, spot)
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
		-- from the last ring that is ahead. The cold end of the piece is pointed by itself.
		local half = table.create(RINGS, HALF * cut.size * (1 - gone) ^ 1.6 * math.min((way - tail) / 14, 1))
		if cut.close then
			for _, run in { { RINGS, 1, -1 }, { 1, RINGS, 1 } } do
				local tip: Vector3? = nil
				local cold = run[3] == 1 and ahead[1] > 0
				for i = run[1], run[2], run[3] do
					if ahead[i] == 0 then
						tip, cold = nil, false
						half[i] = 0
					elseif not cold then
						local from = tip or at[i]
						tip = from
						half[i] = math.min(half[i], POINT * (at[i] - from).Magnitude)
					end
				end
			end
		end

		-- each pair of bones lies across the way: along the haft, and leaned so that the wide side meets the eye
		local along, side, votes = table.create(RINGS) :: { Vector3 }, table.create(RINGS) :: { Vector3 }, 0
		for i = 1, RINGS do
			local z = at[math.min(i + 1, RINGS)] - at[math.max(i - 1, 1)]
			along[i] = if z.Magnitude > 0.001 then z.Unit else Vector3.zAxis
			side[i] = along[i]:Cross((camera.Position - at[i]).Unit)
			out[i] -= along[i] * out[i]:Dot(along[i])
			votes += side[i]:Dot(out[i])
		end
		if math.abs(votes) > 2 or #points < 12 then
			flip = if votes < 0 then -1 else 1
		end
		part.CFrame, glaze.CFrame = CFrame.new(middle), CFrame.new(middle)
		for i = 1, RINGS do
			local x = side[i] * flip * (if cut.close then 3 else 0.9) + out[i]
			x = if x.Magnitude > 0.01 then -x.Unit else Vector3.xAxis
			local z = along[i]
			local y = z:Cross(x)
			local reach = half[i] * ahead[i]
			local turn = CFrame.fromMatrix(Vector3.zero, x, y, z)
			local lift = y * (if y:Dot(camera.Position - at[i]) > 0 then LIFT else -LIFT)
			for s = 1, 2 do
				local far = x * (if s == 1 then reach else -reach)
				local low, high = rings[i][s], upper[i][s]
				low.Transform = (part.CFrame * low.CFrame):Inverse() * (turn + at[i] + far) * REST
				high.Transform = (glaze.CFrame * high.CFrame):Inverse() * (turn + at[i] + far * GLAZE + lift) * REST
			end
		end
		if ended and not broken then
			broken = true
			glaze:Destroy()
			for i = 3, RINGS - 2, math.max(1, math.ceil(16 / math.max(cut.crumbs, 1))) do
				if ahead[i] > 0.5 and cut.crumbs > 0 then
					Shards.throw({
						at = at[i] + out[i] * half[i] * 0.4,
						way = along[i] * 16 + out[i] * 9,
						loose = 5,
						amount = 1,
						size = 0.85 * cut.size,
						life = 0.6,
					})
				end
			end
		elseif not broken then
			glaze.Transparency = 0
			if glaze.Parent == nil then
				glaze.Parent = Kit.folder()
			end
		end
		Shards.glow(part, cut.glow * (1 + 1.5 * gone))
		part.Transparency = math.clamp((gone - 0.8) / 0.2, 0, 1)
	end)
end

-- A stream of liquid gold for `life` seconds after `wait`: `path` gives, for 0 (tail) to 1 (head) of its length, the place
-- and half the width.
function Wave.stream(wait: number, life: number, glow: number, path: (u: number, age: number) -> (Vector3, number))
	local part = if Shards.room(20) then Shards.piece("Stream") else nil
	if not part then
		return
	end
	local rings = bones(part)
	Shards.glow(part, glow)
	Shards.run(part, wait, life, function(_, age)
		local eye = workspace.CurrentCamera.CFrame.Position
		local at, half, middle = {} :: { Vector3 }, {} :: { number }, Vector3.zero
		for i = 1, RINGS do
			at[i], half[i] = path((i - 1) / (RINGS - 1), age)
			middle += at[i] / RINGS
		end
		part.CFrame = CFrame.new(middle)
		for i = 1, RINGS do
			local z = at[math.min(i + 1, RINGS)] - at[math.max(i - 1, 1)]
			z = if z.Magnitude > 0.001 then z.Unit else Vector3.yAxis
			local x = z:Cross((eye - at[i]).Unit)
			x = if x.Magnitude > 0.01 then x.Unit else Vector3.xAxis
			for s, bone in rings[i] do
				local spot = at[i] + x * (if s == 1 then half[i] else -half[i])
				bone.Transform = (part.CFrame * bone.CFrame):Inverse()
					* CFrame.fromMatrix(spot, x, z:Cross(x), z)
					* REST
			end
		end
	end)
end

return Wave
