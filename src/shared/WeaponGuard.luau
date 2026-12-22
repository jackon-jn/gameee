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

local WeaponGuard = {}

export type Block = { cf: CFrame, half: Vector3 }
export type Floor = { normal: Vector3, at: number } -- a point is above it when normal:Dot(point) >= at

local AZIMUTHS = 12 -- ways to turn that are tried ...
local RING, RINGS = math.rad(10), 14 -- ... each by this much more, up to this many times
local SOFT = 25 -- how fast a turn that is no longer needed goes away (per second)
local BODY_BLOCKS = 4 -- the chest, the head and the legs come first in every list of blocks; arms follow
local HAND_ROOM = 0.42 -- studs between the grip and the body

-- Outline of each drawn weapon (art/samjogo): lowest and highest point, then the left and right edge of six even slices.
-- stylua: ignore
local OUTLINE: { [string]: { number } } = {
	bakunawa = { -1.62, 6.92, -0.27, 0.27, -0.95, 0.95, -1.22, 1.4, -1.18, 1.65, -1.64, 1.26, -1.86, 1.36 },
	barque = { -1.22, 4.78, -0.26, 0.26, -0.59, 0.59, -1.17, 1.17, -1.32, 1.32, -0.33, 1.51, -0, 1.46 },
	butterfly = { -1.61, 4.87, -0.14, 0.14, -0.14, 0.14, -1.78, 1.78, -1.72, 1.72, -2.4, 2.4, -2.39, 2.39 },
	caladbolg = { -1.21, 4.99, -0.25, 0.25, -0.82, 0.82, -1.23, 1.23, -0.55, 0.58, -0.52, 0.52, -0.49, 0.49 },
	cave = { -1.13, 5.32, -0.12, 0.12, -1.01, 1.01, -0.93, 0.89, -0.2, 0.3, -0.04, 0.46, 0.14, 0.57 },
	firebird = { -1.06, 2.85, -0.1, 0.21, -0.12, 0.12, -0.3, 0.3, -0.26, 0.43, -0.25, 0.51, -0.03, 0.4 },
	houyi = { -2.89, 3.12, -0.62, 0.58, 0.29, 0.97, -1.33, 2.51, -1.29, 1.79, 0.05, 0.97, -0.67, 0.48 },
	impundulu = { -1.14, 4.87, -0.4, 0.4, -1.24, 1.3, -1.41, 1.42, -1.11, 1.17, -0.38, 0.41, -0.06, 0.23 },
	keris = { -0.59, 3.36, -0.28, 0.15, -0.44, 0.68, -0.37, 0.67, -0.34, 0.37, -0.3, 0.31, -0.15, 0.21 },
	leigong = { -1.71, 5.37, -0.17, 0.17, -0.17, 0.17, -0.61, 0.61, -1.89, 1.94, -1.96, 1.97, -1.71, 1.77 },
	maui = { -1.9, 4.63, -0.27, 0.27, -0.19, 0.19, -0.96, 0.96, -0.35, 0.29, -0.43, 1.14, -0.45, 1.35 },
	pike = { -2.83, 5.15, -0.13, 0.13, -0.13, 0.13, -0.33, 0.33, -0.73, 0.73, -0.83, 0.83, -0.71, 0.71 },
	samjogo = { -1.15, 5.7, -0.34, 0.34, -1.02, 1.02, -1.44, 1.44, -1.36, 1.36, -0.4, 0.4, -0.3, 0.3 },
	sickle = { -2.5, 4.61, -0.27, 0.28, -0.27, 0.28, -0.27, 0.28, -0.27, 0.28, -0.89, 2.34, -0.75, 2.31 },
	simurgh = { -1.12, 4.46, -0.46, 0.13, -0.8, 1.02, -0.88, 1.1, -0.2, 0.55, -0.02, 0.77, 0.42, 1.06 },
	surtr = { -1.39, 5.52, -0.16, 0.16, -0.89, 0.88, -1.89, 1.89, -1.29, 1.29, -0.93, 0.93, -0.99, 0.99 },
	talos = { -0.98, 3.65, -0.22, 0.23, -0.6, 0.6, -0.65, 0.65, -0.47, 0.47, -0.49, 0.49, -0.34, 0.34 },
	tengu = { -1.36, 5.02, -0.36, 0.37, -0.63, 0.63, -0.98, 0.98, -0.34, 0.34, -0.01, 0.49, 0.19, 0.64 },
	xibalba = { -1.04, 4.53, -0.14, 0.14, -0.84, 0.84, -0.99, 0.99, -0.63, 0.63, -0.57, 0.57, -0.49, 0.49 },
	ygg = { -2.98, 3.97, -0.12, 0.24, -0.38, 0.38, -0.38, 0.38, -0.38, 0.38, -1.81, 1.81, -1.65, 1.65 },
	labrys = { -1.61, 4.8, -0.14, 0.14, -0.2, 0.2, -0.2, 0.2, -1.72, 1.72, -1.78, 1.78, -1.69, 1.69 },
	arash = { -2.97, 2.97, -0.29, 0.43, -0.77, 1.36, -1.32, 2.76, -1.32, 2.76, -0.77, 1.28, -0.29, 0.91 },
	kama = { -2.9, 3.77, -0.14, 0.34, -0.2, 0.2, -0.28, 0.28, -0.28, 0.28, -1.19, 2.62, -1.16, 2.46 },
	xingtian = { -1.66, 4.74, -0.24, 0.24, -0.24, 0.24, -0.1, 0.1, -0.93, 1.93, -1.45, 2, -1.04, 1.92 },
	scylla = { -1.15, 3.52, -0.19, 0.36, -0.31, 0.42, -0.73, 0.7, -0.49, 0.34, -0.5, 0.27, -0.22, 0.13 },
	dagda = { -2.08, 5.39, -0.26, 0.26, -0.26, 0.27, -0.24, 0.24, -1.05, 1.15, -1.37, 1.3, -1.27, 1.33 },
	gae = { -3.5, 5.5, -0.15, 0.15, -0.14, 0.14, -0.14, 0.14, -1.06, 1.06, -0.89, 0.89, -0.53, 0.53 },
	gram = { -1.24, 5.98, -0.29, 0.29, -1.33, 1.33, -1.39, 1.39, -0.88, 0.98, -0.52, 0.89, -0.36, 0.36 },
	pangu = { -2.2, 5.72, -0.18, 0.18, -0.23, 0.23, -1.06, 1.06, -2.07, 2.07, -2.14, 2.14, -1.93, 1.93 },
	dyrnwyn = { -0.98, 4.02, -0.22, 0.22, -0.73, 0.73, -0.79, 0.79, -0.27, 0.27, -0.32, 0.32, -0.31, 0.31 },
	stymph = { -2.61, 2.61, -0.53, 1.01, -0.81, 1.42, -1.16, 2.68, -1.16, 2.68, -0.81, 1.5, -0.52, 1.11 },
	serket = { -0.63, 2.96, -0.12, 0.21, -0.16, 0.21, -0.8, 0.8, -0.83, 0.83, -0.59, 0.94, -0.31, 0.92 },
	yuki = { -0.91, 5.06, -0.17, 0.17, -0.42, 0.42, -0.23, 0.23, -0.34, 0.14, -0.53, 0.02, -0.81, -0.19 },
	vasilisa = { -2.9, 4.27, -0.11, 0.23, -0.17, 0.1, -0.16, 0.17, -0.23, 0.17, -0.5, 0.79, -0.51, 1.08 },
	noon = { -2.87, 4.57, -0.11, 0.27, -0.16, 0.15, -0.15, 0.16, -0.15, 3.15, -0.59, 3.13, -1.29, 2.86 },
	sedna = { -3.35, 5.2, -0.15, 0.15, -0.23, 0.23, -0.37, 0.38, -1.11, 1.11, -1.5, 1.5, -0.52, 0.52 },
	doji = { -2.06, 5.94, -0.17, 0.26, -0.17, 0.17, -0.72, 0.72, -0.53, 0.53, -0.54, 0.07, -0.88, -0.16 },
	dokkae = { -1.75, 5.18, -0.19, 0.19, -0.18, 0.54, -0.18, 0.88, -0.89, 0.89, -1.09, 1.09, -1.09, 1.09 },
	carn = { -0.76, 2.9, -0.14, 0.17, -0.14, 0.17, -0.7, 0.7, -0.51, 0.32, -0.48, 0.32, -0.08, 0.24 },
	grendel = { -2.36, 1.97, -0.71, 0.71, -0.79, 0.79, -0.69, 0.54, -0.94, 0.55, -0.96, 0.53, -0.58, 0.63 },
	stag = { -2.6, 2.6, -0.53, 1.27, -0.81, 1.43, -1.16, 2.06, -1.16, 2.06, -0.81, 1.43, -0.52, 1.27 },
	oakfell = { -1.97, 4.61, -0.22, 0.22, -0.24, 0.24, -0.5, 0.5, -0.84, 1.61, -0.92, 1.76, -0.96, 1.71 },
	ankou = { -3.05, 4.05, -0.4, 0.4, -0.2, 0.2, -0.2, 0.2, -0.99, 0.73, -1, 2.79, -0.47, 2.41 },
	naga = { -3.35, 4.5, -0.14, 0.13, -0.22, 0.22, -0.41, 0.41, -0.99, 0.99, -1.58, 1.58, -1.62, 1.62 },
	calibur = { -1.09, 5.29, -0.22, 0.23, -0.99, 0.99, -1.49, 1.49, -1.55, 1.55, -0.35, 0.35, -0.35, 0.35 },
	gungnir = { -3.07, 5.51, -0.15, 0.15, -0.22, 0.22, -0.15, 0.15, -1.31, 1.31, -1.38, 1.38, -0.5, 0.5 },
	quetz = { -3.59, 5.11, -0.33, 0.33, -0.44, 0.56, -0.66, 0.6, -1.22, 1.22, -1.98, 1.77, -1.95, 1.14 },
	kalevi = { -0.92, 5.58, -0.21, 0.21, -0.9, 0.9, -0.81, 0.81, -0.57, 0.57, -0.57, 0.57, -0.62, 0.62 },
	kappa = { -2.13, 4.97, 0.12, 0.57, -0.13, 0.22, -0.68, 0.69, -0.55, 0.52, -0.13, 0.47, 0.04, 0.56 },
	catsith = { -1.58, 3.13, 0.1, 0.5, -0.14, 0.37, -0.39, 0.39, -0.49, 0.32, -0.46, 0.49, -0.02, 0.63 },
	nemea = { -2.25, 1.8, -0.85, 0.85, -1.09, 1.09, -1.15, 1.15, -1.1, 1.1, -0.53, 0.54, -0.53, 0.59 },
	rabbit = { -1.84, 5.11, -0.19, 0.19, -0.24, 0.24, -0.2, 0.2, -1.72, 1.72, -1.73, 1.73, -1.08, 1.08 },
	kronos = { -3.21, 4.15, -0.15, 0.35, -0.2, 0.2, -0.2, 0.2, -1.06, 2.84, -1.19, 2.86, -0.99, 2.62 },
	durandal = { -1.26, 6.05, -0.25, 0.25, -1.24, 1.24, -1.73, 1.73, -0.56, 0.56, -0.56, 0.56, -0.43, 0.43 },
	omukade = { -3.66, 3.66, -0.92, 0.47, -0.7, 1.34, -1.17, 2.68, -1.16, 2.68, -0.69, 1.34, -0.92, 0.47 },
	wukong = { -3.17, 5.63, -0.33, 0.32, -0.63, 0.63, -1.04, 1.04, -0.99, 0.99, -2.19, 2.19, -1.54, 1.54 },
	circe = { -2.79, 3.93, -0.15, 0.15, -0.15, 0.14, -0.37, 0.42, -0.37, 0.42, -0.84, 0.84, -0.82, 0.82 },
	skofnung = { -1.16, 5.54, -0.3, 0.43, -1.54, 1.54, -1.7, 1.7, -0.56, 0.56, -0.53, 0.53, -0.45, 0.45 },
	nue = { -2.1, 5.08, -0.15, 0.59, -0.12, 0.52, -0.76, 0.76, -0.59, 0.59, -0.14, 0.47, 0.04, 0.56 },
	sampo = { -1.86, 4.38, -0.21, 0.21, -0.24, 0.24, -0.24, 0.24, -1.56, 1.56, -1.56, 1.56, -1.56, 1.56 },
	nuada = { -2.38, 1.04, -0.89, 0.89, -0.98, 0.97, -0.94, 0.94, -0.75, 0.52, -0.85, 0.55, -0.52, 0.52 },
	nuhoko = { -3.55, 5.92, -0.15, 0.22, -0.19, 0.19, -0.19, 0.19, -1.23, 1.23, -1.24, 1.23, -0.21, 0.21 },
	ammit = { -2.98, 4.3, -0.19, 0.19, -0.21, 0.2, -0.2, 0.2, -1.03, 2.8, -1.44, 2.76, -1.5, 2.44 },
	kunpeng = { -1.43, 6.17, -0.23, 0.32, -1.56, 1.44, -1.51, 1.49, -0.63, 0.63, -0.64, 0.64, -0.55, 0.51 },
	moye = { -1.85, 4.28, -0.22, 0.22, -0.24, 0.24, -0.73, 0.73, -0.7, 0.7, -0.47, 0.29, -0.27, 0.27 },
	-- the plain weapons of the hotbar
	Sword = { -0.7, 3.6, -0.2, 0.2, -0.6, 0.6, -0.2, 0.2, -0.2, 0.2, -0.2, 0.2, -0.1, 0.1 },
	Greatsword = { -1.2, 4.5, -0.2, 0.2, -0.8, 0.8, -0.4, 0.4, -0.4, 0.4, -0.4, 0.4, -0.2, 0.2 },
	Spear = { -2.4, 4.5, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, -0.3, 0.3, -0.2, 0.2 },
	Staff = { -2.4, 3, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, -0.1, 0.1, -0.3, 0.3, -0.4, 0.4 },
}

-- The points of a weapon's outline in its own space (grip at the origin, blade +Y, broad side +-X): x1, y1, x2, y2 ...
local made: { [string]: { number } } = {}
function WeaponGuard.points(id: string): { number }?
	local o = OUTLINE[id]
	if made[id] or not o then
		return made[id]
	end
	local low, high = o[1], o[2]
	local out = { 0, low, 0, high }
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

local function inside(p: Vector3, blocks: { Block }, room: number): boolean
	for _, b in blocks do
		local q, half = b.cf:PointToObjectSpace(p), b.half
		if math.abs(q.X) < half.X + room and math.abs(q.Y) < half.Y + room and math.abs(q.Z) < half.Z + room then
			return true
		end
	end
	return false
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

-- A blade dragged by one hand at `grip`: it trails toward `way` (level) with its edge down until its lowest point rests on
-- the floor. Gives the hold and that point. Everything in Torso space.
local STEEP, RISE = math.rad(32), math.rad(-25)
function WeaponGuard.trail(
	grip: Vector3,
	way: Vector3,
	points: { number },
	floor: Floor,
	roll: number
): (CFrame, Vector3)
	local n = floor.normal
	local ahead = (way - n * way:Dot(n)).Unit
	local function at(angle: number): (CFrame, number, Vector3)
		local up = ahead * math.cos(angle) - n * math.sin(angle)
		local right = ahead * math.sin(angle) + n * math.cos(angle)
		local cf = CFrame.fromMatrix(grip, right, up) * CFrame.Angles(0, roll, 0)
		local low, where = math.huge, grip
		for i = 1, #points, 2 do
			local p = cf * Vector3.new(points[i], points[i + 1], 0)
			local h = n:Dot(p) - floor.at
			if h < low then
				low, where = h, p
			end
		end
		return cf, low, where
	end
	local high, low = RISE, STEEP
	for _ = 1, 10 do
		local mid = (high + low) / 2
		local _, h = at(mid)
		if h > 0.03 then
			high = mid
		else
			low = mid
		end
	end
	local cf, _, where = at(high)
	return cf, where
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
	local plan = GuardTurns[id] and GuardTurns[id][side]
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

return WeaponGuard
