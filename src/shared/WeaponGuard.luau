--!strict
--!native
--!optimize 2
-- Keeps a held weapon out of its owner's body and out of the ground. The weapon is a flat set of points (its outline),
-- the body a few boxes, the ground a plane, all in Torso space. When a pose would push a point into any of them, the
-- weapon turns in the hand by the smallest angle that clears it; Client.Systems.Combat asks every frame, after the pose.
-- The turns a clip needs are worked out ahead by scripts/guard_bake.luau (Shared.GuardTurns), so they flow; the live check
-- only mends what is left (a stride, a slope, a blend). Pure math, tested over every clip of every weapon by the spec.
local WeaponAnims = require(script.Parent.WeaponAnims)
local GuardTurns = require(script.Parent.GuardTurns) :: any
local WeaponPacks = require(script.Parent.WeaponPacks)

local WeaponGuard = {}

export type Block = { cf: CFrame, half: Vector3 }
export type Floor = { normal: Vector3, at: number } -- a point is above it when normal:Dot(point) >= at

local AZIMUTHS = 12 -- ways to turn that are tried ...
local RING, RINGS = math.rad(10), 14 -- ... each by this much more, up to this many times
local SOFT = 25 -- how fast a turn that is no longer needed goes away (per second)
local BODY_BLOCKS = 4 -- the chest, the head and the legs come first in every list of blocks; arms follow
local HAND_ROOM = 0.42 -- studs between the grip and the body

-- Outline of each drawn weapon (art/soulsword/outlines.py): lowest and highest point, then the left and right edge of six
-- even slices. The soul sword's crescent pommel is 1.6 wide to each side in truth: its horns may brush the arm and the hip,
-- or every pose would have to bend around them.
-- stylua: ignore
local OUTLINE: { [string]: { number } } = {
	SoulSword = { -1.24, 5.74, -0.75, 0.75, -1.2, 1.1, -0.7, 0.65, -0.25, 0.25, -0.14, 0.14, -0.1, 0.1 },
	SunSpear = { -3.53, 4.91, -0.33, 0.33, -0.1, 0.1, -0.12, 0.12, -1.05, 1.07, -1.09, 1.12, -0.5, 0.51 },
}

-- How far each of those slices stands out to the front and the back (the hourglass and its ring).
local DEEP: { [string]: { number } } = {
	SunSpear = { 0.1, 0.08, 0.1, 0.16, 0.4, 0.1 },
}
for id, pack in WeaponPacks do
	OUTLINE[id] = pack.guard.outline
	if pack.guard.deep then
		DEEP[id] = pack.guard.deep
	end
end

-- Where the weapon's middle is at height `y` (a curved blade leans off to one side), and how wide it is there.
function WeaponGuard.middle(id: string, y: number): (number, number)
	local o = OUTLINE[id]
	if not o then
		return 0, 0.4
	end
	local at = (y - o[1]) / (o[2] - o[1]) * 6 - 0.5
	local slice = math.clamp(math.floor(at), 0, 4)
	local k = math.clamp(at - slice, 0, 1.5) -- past the last slice the curve goes on to the point
	local l0, r0, l1, r1 = o[3 + slice * 2], o[4 + slice * 2], o[5 + slice * 2], o[6 + slice * 2]
	local x0, x1 = (l0 + r0) / 2, (l1 + r1) / 2
	return x0 + (x1 - x0) * k, (r0 - l0) + ((r1 - l1) - (r0 - l0)) * math.min(k, 1)
end

-- The points of a weapon's outline in its own space (grip at the origin, blade +Y, broad side +-X): x1, y1, x2, y2 ...
local made: { [string]: { number } } = {}
function WeaponGuard.points(id: string): { number }?
	local o = OUTLINE[id]
	if made[id] or not o then
		return made[id]
	end
	local low, high = o[1], o[2]
	local out = { 0, low, (WeaponGuard.middle(id, high)), high }
	for slice = 0, 5 do
		local left, right = o[3 + slice * 2], o[4 + slice * 2]
		local across = math.max(math.ceil((right - left) / 0.7), 1)
		for _, part in { 0.2, 0.7 } do
			local y = low + (high - low) * (slice + part) / 6
			for k = 0, across do
				table.insert(out, left + (right - left) * k / across)
				table.insert(out, y)
			end
		end
	end
	made[id] = out
	return out
end

-- The same outline with its depth.
local solids: { [string]: { Vector3 } } = {}
function WeaponGuard.solid(id: string): { Vector3 }?
	local o, points = OUTLINE[id], WeaponGuard.points(id)
	if solids[id] or not (o and points) then
		return solids[id]
	end
	local out = {}
	for i = 1, #points, 2 do
		table.insert(out, Vector3.new(points[i], points[i + 1], 0))
	end
	local deeps: { number } = DEEP[id] or {}
	for i, deep in deeps do
		for _, part in { 0.1, 0.4, 0.7, 1 } do
			for _, side in { -deep, deep } do
				table.insert(out, Vector3.new(0, o[1] + (o[2] - o[1]) * (i - 1 + part) / 6, side))
			end
		end
	end
	solids[id] = out
	return out
end

-- How far the weapon reaches from the hand.
function WeaponGuard.top(id: string): number?
	local o = OUTLINE[id]
	return if o then o[2] else nil
end

-- How much of a two-handed weapon lies behind the hand (its shaft slides forward when the body is in the way).
function WeaponGuard.butt(id: string): number
	local o = OUTLINE[id]
	return if o then -o[1] else 0
end

-- Half of its width where it is widest.
function WeaponGuard.broad(id: string): number
	local most, points = 0, WeaponGuard.points(id) or {}
	for i = 1, #points, 2 do
		most = math.max(most, math.abs(points[i]))
	end
	return most
end

-- The chest and the head; a leg, and an arm down to the wrist, around the middle of their part.
function WeaponGuard.body(): { Block }
	return {
		{ cf = CFrame.new(), half = Vector3.new(1, 1, 0.5) },
		{ cf = CFrame.new(0, 1.55, 0), half = Vector3.new(0.6, 0.6, 0.6) },
	}
end
function WeaponGuard.leg(cf: CFrame): Block
	return { cf = cf, half = Vector3.new(0.5, 1, 0.5) }
end
function WeaponGuard.sleeve(cf: CFrame): Block
	return { cf = cf * CFrame.new(0, 0.45, 0), half = Vector3.new(0.45, 0.5, 0.45) }
end

-- The ground as one more block, so that the way out of the body never leads under it.
function WeaponGuard.ground(floor: Floor): Block
	local n = floor.normal
	local side = if math.abs(n.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
	local half = Vector3.one * 1000
	return { cf = CFrame.fromMatrix(n * (floor.at - half.Y), n:Cross(side).Unit, n), half = half }
end

local function inside(p: Vector3, blocks: { Block }, room: number): boolean
	for _, b in blocks do
		local q, half = b.cf:PointToObjectSpace(p), b.half
		if math.abs(q.X) < half.X + room and math.abs(q.Y) < half.Y + room and math.abs(q.Z) < half.Z + room then
			return true
		end
	end
	return false
end

-- The shortest way out of a block for a point inside it, `room` studs clear of its side; nil when the point is outside.
function WeaponGuard.push(p: Vector3, b: Block, room: number): Vector3?
	local q, half = b.cf:PointToObjectSpace(p), b.half
	local x, y, z = half.X + room - math.abs(q.X), half.Y + room - math.abs(q.Y), half.Z + room - math.abs(q.Z)
	if x <= 0 or y <= 0 or z <= 0 then
		return nil
	elseif x <= y and x <= z then
		return b.cf.RightVector * (if q.X < 0 then -x else x)
	elseif z <= y then
		return b.cf.LookVector * (if q.Z < 0 then z else -z)
	end
	return b.cf.UpVector * (if q.Y < 0 then -y else y)
end

-- The last word on where a weapon is: whatever the pose and the turns before it did, it does not stay in the body. All
-- of it leaves a block by one and the same side, or a shaft right through the chest would be pushed both ways. It turns
-- about `hand` as far as its deepest point needs; what is left (or everything, without a hand) moves it aside.
local OUT_ROOM = 0.03
local SIDES: { Vector3 } = {
	Vector3.xAxis,
	-Vector3.xAxis,
	Vector3.yAxis,
	-Vector3.yAxis,
	Vector3.zAxis,
	-Vector3.zAxis,
}
function WeaponGuard.out(cf: CFrame, solid: { Vector3 }, blocks: { Block }, hand: Vector3?): CFrame
	local gone: { Vector3 } = {} -- it never goes back on a way it took: between two legs it would swing for ever
	for try = 1, 16 do
		local way, deep, at = nil :: Vector3?, 0.01, Vector3.zero
		for _, b in blocks do
			local into = b.cf:ToObjectSpace(cf)
			local half = b.half + Vector3.one * OUT_ROOM
			local within = {}
			for _, point in solid do
				local p = into * point
				if math.abs(p.X) < half.X and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z then
					table.insert(within, p)
				end
			end
			local cheap, least, side, worst = math.huge, 0, Vector3.zero, Vector3.zero
			local ways: { Vector3 } = if #within > 0 then SIDES else {}
			for _, face in ways do
				local need, from = 0, Vector3.zero
				for _, p in within do
					local d = half:Dot(face:Abs()) - p:Dot(face)
					if d > need then
						need, from = d, p
					end
				end
				local cost = need
				for _, was in gone do
					cost += 10 * math.max(-was:Dot(b.cf:VectorToWorldSpace(face)) - 0.2, 0)
				end
				if cost < cheap then
					cheap, least, side, worst = cost, need, face, from
				end
			end
			if #within > 0 and least > deep then
				way, deep, at = b.cf:VectorToWorldSpace(side), least, b.cf * worst
			end
		end
		if not way then
			break
		end
		table.insert(gone, way)
		local arm = if hand then at - hand else Vector3.zero
		local axis = arm:Cross(way)
		if hand and try <= 10 and axis.Magnitude > 0.5 then
			local turn = CFrame.fromAxisAngle(axis.Unit, math.min(deep / axis.Magnitude, 0.6))
			cf = CFrame.new(hand) * turn * CFrame.new(-hand) * cf
		else
			cf += way * deep
		end
	end
	return cf
end

-- `out`, but it stays on the side where the blade was a frame ago (`last`): of two ways out that are nearly as short, the
-- nearest changes with every step of the legs. Only when the blade would turn more than `most` radians in this frame.
function WeaponGuard.steady(
	last: CFrame,
	cf: CFrame,
	solid: { Vector3 },
	blocks: { Block },
	hand: Vector3,
	most: number
): CFrame
	local best = WeaponGuard.out(cf, solid, blocks, hand)
	local least = best.UpVector:Angle(last.UpVector)
	if least <= most then
		return best
	end
	local step = math.min(most / math.max(cf.UpVector:Angle(last.UpVector), 1e-3), 1)
	for _, k in { 1, 0.5, 0 } do
		local turn = last.Rotation:Lerp(cf.Rotation, step * k) * cf.Rotation:Inverse()
		local free = WeaponGuard.out(CFrame.new(hand) * turn * CFrame.new(-hand) * cf, solid, blocks, hand)
		local by = free.UpVector:Angle(last.UpVector)
		if by < least then
			best, least = free, by
		end
		if by <= most then
			break
		end
	end
	return best
end

-- True when no point of a weapon held at `cf` (Torso space) is in a block or under the floor.
function WeaponGuard.clear(cf: CFrame, points: { number }, blocks: { Block }, floor: Floor?, room: number?): boolean
	local r = room or 0
	if floor then
		local n = floor.normal
		local x, y = n:Dot(cf.RightVector), n:Dot(cf.UpVector)
		local at = floor.at + r - n:Dot(cf.Position)
		for i = 1, #points, 2 do
			if x * points[i] + y * points[i + 1] < at then
				return false
			end
		end
	end
	for _, b in blocks do
		local x, y, z, xx, yx, _, xy, yy, _, xz, yz = (b.cf:Inverse() * cf):GetComponents()
		local half = b.half
		local hx, hy, hz = half.X + r, half.Y + r, half.Z + r
		for i = 1, #points, 2 do
			local u, v = points[i], points[i + 1]
			if
				math.abs(x + xx * u + yx * v) < hx
				and math.abs(y + xy * u + yy * v) < hy
				and math.abs(z + xz * u + yz * v) < hz
			then
				return false
			end
		end
	end
	return true
end

-- The smallest turn that makes `ok` true, tipping the direction `dir`; nil when none does. The way to turn is a blend of
-- the best few, so it does not jump from frame to frame.
local function escape(dir: Vector3, ok: (CFrame) -> boolean): CFrame?
	local e1 = dir:Cross(if math.abs(dir.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis).Unit
	local e2 = dir:Cross(e1)
	local function turn(way: number, angle: number): CFrame
		return CFrame.fromAxisAngle(e1 * math.cos(way) + e2 * math.sin(way), angle)
	end
	local function refine(way: number, high: number): number
		local low = high - RING
		for _ = 1, 4 do
			local mid = (low + high) / 2
			if ok(turn(way, mid)) then
				high = mid
			else
				low = mid
			end
		end
		return high
	end
	local need: { [number]: number } = {}
	local best, bestWay = math.huge, 0
	local last = RINGS
	for ring = 1, RINGS do
		for k = 1, AZIMUTHS do
			local way = 2 * math.pi * k / AZIMUTHS
			if not need[k] and ok(turn(way, ring * RING)) then
				need[k] = refine(way, ring * RING)
				if need[k] < best then
					best, bestWay = need[k], way
				end
			end
		end
		if best < math.huge and last == RINGS then
			last = ring + 1
		end
		if ring >= last then
			break
		end
	end
	if best == math.huge then
		return nil
	end
	local x, y = 0, 0
	for k, angle in need do
		local w = math.max(1 - (angle - best) / (1.2 * RING), 0) ^ 2
		x += w * math.cos(2 * math.pi * k / AZIMUTHS)
		y += w * math.sin(2 * math.pi * k / AZIMUTHS)
	end
	if x * x + y * y > 0.05 then
		local way = math.atan2(y, x)
		for ring = 1, RINGS do
			if ok(turn(way, ring * RING)) then
				local angle = refine(way, ring * RING)
				if angle < best + RING then
					return turn(way, angle)
				end
				break
			end
		end
	end
	return turn(bestWay, best)
end

-- How far an arm must turn about its shoulder so the hand stays in front of the body, not in it.
function WeaponGuard.arm(shoulder: Vector3, hand: Vector3, blocks: { Block }): CFrame
	local reach = hand - shoulder
	if not inside(hand, blocks, HAND_ROOM) then
		return CFrame.new()
	end
	return escape(reach.Unit, function(turn)
		return not inside(shoulder + turn * reach, blocks, HAND_ROOM)
	end) or CFrame.new()
end

-- The turn (about the hand) for a weapon held at `cf` whose shaft has slid `slide` studs forward through that hand.
-- `was` is last frame's: a turn grows from there at once and fades softly.
function WeaponGuard.turn(
	cf: CFrame,
	points: { number },
	blocks: { Block },
	floor: Floor?,
	was: CFrame,
	dt: number,
	slide: number
): CFrame
	local grip, held = cf.Position, cf.Rotation * CFrame.new(0, slide, 0)
	local against = blocks
	local function ok(turn: CFrame): boolean
		return WeaponGuard.clear(CFrame.new(grip) * turn * held, points, against, floor, 0.04)
	end
	local none = CFrame.new()
	local soft = was:Lerp(none, 1 - math.exp(-SOFT * dt))
	if ok(soft) or ok(none) then
		return soft
	elseif ok(was) then
		return was
	end
	-- The smallest way out from where the weapon is now. Looking for it anew from the pose each frame made big blades
	-- flop from one side to the other while the legs ran.
	local function onward(turn: CFrame): boolean
		return ok(turn * was)
	end
	local free = escape((was * cf).UpVector, onward)
	if not free then -- hemmed in: brushing a sleeve is better than cutting through the body
		against = table.move(blocks, 1, BODY_BLOCKS, 1, {})
		free = escape((was * cf).UpVector, onward)
	end
	return if free then free * was else soft
end

-- The turn (about the hand) that lifts a weapon held at `cf` out of the floor, whatever else it does. It is the smallest
-- one, so a blade that sweeps low slides along the ground.
function WeaponGuard.lift(cf: CFrame, points: { number }, floor: Floor, slide: number): CFrame
	local n = floor.normal
	local need = floor.at - n:Dot(cf.Position)
	local turn = CFrame.new()
	for _ = 1, 3 do -- another point can be the lowest after the turn
		local low, deep = nil, 1e-3
		for i = 1, #points, 2 do
			local p = turn * cf:VectorToWorldSpace(Vector3.new(points[i], points[i + 1] + slide, 0))
			local under = need - n:Dot(p)
			if under > deep then
				low, deep = p, under
			end
		end
		if not low then
			break
		end
		local long = low.Magnitude
		local axis = low:Cross(n)
		if long < 0.2 or axis.Magnitude < 1e-3 or math.abs(need) >= long then
			break
		end
		local by = math.asin(need / long) - math.asin(math.clamp(n:Dot(low) / long, -1, 1))
		turn = CFrame.fromAxisAngle(axis.Unit, by) * turn
	end
	return turn
end

-- How far a two-handed weapon slides forward so the end behind the hand stays out of the body.
local BUTT_LEFT = 0.25 -- at least this much stays behind the last hand
function WeaponGuard.slide(id: string, set: WeaponAnims.Set, hand: Vector3, blade: Vector3): number
	local two = set.hold.twoHand
	if not two then
		return 0
	end
	local butt = WeaponGuard.butt(id)
	local most = math.max(butt - BUTT_LEFT - math.abs(two), 0)
	return math.clamp(butt - WeaponAnims.buttRoom(hand, blade), 0, most)
end

-- Everything about one pose, standing: how the weapon is held, how far its shaft slides, and what is in its way (for
-- the bake and the spec).
local FLOOR = -3 -- root space
function WeaponGuard.scene(
	id: string,
	set: WeaponAnims.Set,
	row: { number },
	side: number
): (CFrame, number, { Block }, Floor)
	local body = WeaponAnims.body(row[8], row[9], row[10])
	local torso = WeaponAnims.whole(row) * CFrame.new(0, -WeaponAnims.stanceDrop(row[11]), 0) * body
	local blocks = WeaponGuard.body()
	for _, leg in { -1, 1 } do
		local split = CFrame.Angles(math.rad(-leg * row[11] / 2), 0, 0)
		local hip = CFrame.new(leg, -1, 0) * WeaponAnims.hipCounter(leg, body) * split
		table.insert(blocks, WeaponGuard.leg(hip * CFrame.new(-0.5 * leg, -1, 0)))
	end
	local function arm(which: number): CFrame
		local pose = if which == 1
			then WeaponAnims.arm(1, row[1], row[2], row[3])
			else WeaponAnims.arm(-1, row[5], row[6], row[7])
		local shoulder = Vector3.new(which, 0.5, 0)
		pose = WeaponGuard.arm(shoulder, WeaponAnims.hand(which, pose), blocks) * pose
		return CFrame.new(shoulder) * pose * CFrame.new(0.5 * which, -0.5, 0)
	end
	local mine = arm(side)
	local wrist = if side == 1 then set.wrist or row[4] else set.leftWrist or 0
	local held = mine * WeaponAnims.grip(wrist)
	table.insert(blocks, WeaponGuard.sleeve(mine))
	if not set.hold.twoHand and not set.leftWrist then
		table.insert(blocks, WeaponGuard.sleeve(arm(-side)))
	end
	local slide = WeaponGuard.slide(id, set, held.Position, held.UpVector)
	return held, slide, blocks, { normal = torso:VectorToObjectSpace(Vector3.yAxis), at = FLOOR - torso.Y }
end

-- The turns worked out ahead: a rotation vector (axis * degrees, Torso space).
WeaponGuard.RATE = 30 -- a second
local function rotation(v: Vector3): CFrame
	return if v.Magnitude < 0.01 then CFrame.new() else CFrame.fromAxisAngle(v.Unit, math.rad(v.Magnitude))
end

-- The planned turn while `move` (0..1) of the run is mixed in, and `w` of clip number `step` at `t` seconds.
function WeaponGuard.planned(id: string, side: number, move: number, step: number?, t: number, w: number): CFrame
	local pack = WeaponPacks[id]
	local turns = if pack then pack.turns else GuardTurns[id]
	local plan = turns and turns[side]
	if not plan then
		return CFrame.new()
	end
	local function at(list: { number }, i: number): CFrame
		i = math.clamp(i, 0, #list / 3 - 1) * 3
		return rotation(Vector3.new(list[i + 1], list[i + 2], list[i + 3]))
	end
	local turn = at(plan.hold, 0):Lerp(at(plan.hold, 1), move)
	local list = if step then plan.combo[step] else nil
	if list and w > 0 then
		local x = t * WeaponGuard.RATE
		local i = math.floor(x)
		turn = turn:Lerp(at(list, i):Lerp(at(list, i + 1), x - i), w)
	end
	return turn
end

-- The turn `s` (0..1) of the way from one hold to another while both still move. Half a turn apart, the shortest way
-- flips from one side to the other between two frames, so it keeps to the side of `axis`, which the last frame returned.
function WeaponGuard.sweep(from: CFrame, to: CFrame, s: number, axis: Vector3?): (CFrame, Vector3)
	local about, angle = (from.Rotation:Inverse() * to.Rotation):ToAxisAngle()
	if angle < 1e-3 then
		return to.Rotation, axis or Vector3.yAxis
	end
	if axis and about:Dot(axis) < 0 then
		about, angle = -about, 2 * math.pi - angle
	end
	return from.Rotation * CFrame.fromAxisAngle(about, angle * s), about
end

return WeaponGuard
