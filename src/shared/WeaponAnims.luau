--!strict
-- R6 weapon poses as pure data and math (specs: docs/anims/). Client.Systems.Combat samples these each
-- frame and writes them into the joints after CharacterAnims' movement pose. A key row is, in degrees:
--   t (seconds), right arm pitch / out / roll / wrist, left arm pitch / out / roll, body lean / twist / roll, stance,
-- then the whole body: spin (+ turns left), lift (studs up), flip (+ forward); a clip ends on full turns.
-- Arm pitch + swings the arm forward, out + lifts it away from the body (at pitch 90 it sweeps sideways), roll turns
-- it about its own length. The wrist tips the held blade toward the arm line (+) or back toward the shoulder (-).
-- Lean + bends forward, twist + turns the chest left, body roll + tips right, stance + puts the left foot forward.
-- Between keys a monotone cubic never overshoots; the first and last keys ease in and out.

local WeaponAnims = {}

local rad = math.rad

export type Row = { number }
export type Clip = {
	keys: { Row },
	trail: { number }?,
	-- only the clips of Shared.StyleClips have the rest
	more: { { number } }?, -- further strokes: from, to, hit, side (-1 = left hand)
	rip: number?, -- a blow without a stroke of its own between the two: the stuck blade is torn free
	left: boolean?, -- the first stroke is the left hand's
	slam: boolean?, -- ends on the ground
	hit: number?,
	gap: number?, -- seconds until the next click may cut the clip short
	done: number?, -- seconds until the fighter has recovered; the settled pose follows
	windup: number?, -- seconds the pose blends over from the last blow, so a combo flows
	shape: string?, -- hit box: "cut" | "thrust" | "round" | "shot"
	power: number?,
	step: number?, -- studs the attack carries the fighter forward
	body: string?, -- a Shared.MoveAnims clip moves the whole body; the keys only hold the weapon
}
export type Hold = {
	idle: Row, -- same columns as a key, without t
	run: Row,
	swing: number, -- right arm swing (degrees) with the stride while moving
	leftFree: boolean, -- the stride swings the left arm unless a clip moves it
	twoHand: number?, -- left hand this far along the blade/shaft from the right hand (studs); nil = one hand
	drag: boolean?, -- running: one hand only, the blade trails along the ground
	float: boolean?, -- the weapon floats by the shoulder (Book) instead of sitting in the hand
}
export type Set = {
	hold: Hold,
	combo: { Clip },
	skill: Clip?,
	block: string?, -- the guard (Shared.WeaponBlocks), a Shared.MoveAnims clip: up, held, down
	summon: Clip?, -- a tier 10 weapon drawn for the first time
	draw: Clip?, -- drawn again later
	away: Clip?, -- put away
	length: number?,
	wrist: number?, -- the right wrist stays at this angle (gauntlets are worn, not held)
	leftWrist: number?, -- the left hand holds one too, at this wrist angle
	leftOnly: boolean?, -- and the right hand holds nothing (a bow)
	stance: string?, -- a looping Shared.MoveAnims clip: how the fighter stands with the weapon out
}

WeaponAnims.CHANNELS = 14
WeaponAnims.FADE_IN, WeaponAnims.FADE_OUT = 0.05, 0.14 -- seconds a clip blends in from and out to the hold

local SHOULDER = Vector3.new(1, 0.5, 0) -- right shoulder pivot in Torso space (left mirrors x)
local HAND = Vector3.new(0.5, -1.5, 0) -- grip point from the right shoulder pivot with the arm hanging
local HIP = Vector3.new(1, -1, 0)
local HIP_CENTER = CFrame.new(0, -1, 0)
local REACH = HAND.Magnitude
local MAX_SHIFT = 0.5 -- studs the left shoulder may slide toward an out-of-reach two-hand target

-- Fritsch-Butland tangent at an inner key (zero at turns and flat runs, so no overshoot).
local function tangent(h0: number, h1: number, d0: number, d1: number): number
	if d0 * d1 <= 0 then
		return 0
	end
	return 3 * (h0 + h1) / ((2 * h1 + h0) / d0 + (h1 + 2 * h0) / d1)
end

-- Channel values of a clip at time t (seconds).
function WeaponAnims.sample(keys: { Row }, t: number): Row
	local n = #keys
	local out = table.create(WeaponAnims.CHANNELS, 0) :: Row
	if t <= keys[1][1] or n == 1 then
		table.move(keys[1], 2, WeaponAnims.CHANNELS + 1, 1, out)
		return out
	end
	if t >= keys[n][1] then
		table.move(keys[n], 2, WeaponAnims.CHANNELS + 1, 1, out)
		return out
	end
	local i = 1
	while keys[i + 1][1] < t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local h = b[1] - a[1]
	local s = (t - a[1]) / h
	local s2, s3 = s * s, s * s * s
	local h00, h10, h01, h11 = 2 * s3 - 3 * s2 + 1, s3 - 2 * s2 + s, -2 * s3 + 3 * s2, s3 - s2
	local prev, nxt = keys[i - 1], keys[i + 2]
	for c = 2, WeaponAnims.CHANNELS + 1 do
		local d = (b[c] - a[c]) / h
		local m0 = if prev then tangent(a[1] - prev[1], h, (a[c] - prev[c]) / (a[1] - prev[1]), d) else 0
		local m1 = if nxt then tangent(h, nxt[1] - b[1], d, (nxt[c] - b[c]) / (nxt[1] - b[1])) else 0
		out[c - 1] = h00 * a[c] + h10 * h * m0 + h01 * b[c] + h11 * h * m1
	end
	return out
end

function WeaponAnims.length(clip: Clip): number
	return clip.keys[#clip.keys][1]
end

function WeaponAnims.lerpRow(a: Row, b: Row, w: number): Row
	local out = table.create(WeaponAnims.CHANNELS, 0) :: Row
	for i = 1, WeaponAnims.CHANNELS do
		out[i] = a[i] + (b[i] - a[i]) * w
	end
	return out
end

-- The hold row while moving (move 0..1) at stride phase 0..1.
function WeaponAnims.holdRow(hold: Hold, move: number, phase: number): Row
	local row = WeaponAnims.lerpRow(hold.idle, hold.run, move)
	local swing = hold.swing * move * math.sin(2 * math.pi * phase)
	row[1] += swing
	row[5] -= swing -- the left arm counter-swings (used when the hold, not the stride, owns it)
	return row
end

-- Clip weight at time t: blends in from the hold, and back out at the end.
function WeaponAnims.clipWeight(clip: Clip, t: number): number
	local len = WeaponAnims.length(clip)
	local x = math.clamp(math.min(t / WeaponAnims.FADE_IN, (len - t) / WeaponAnims.FADE_OUT), 0, 1)
	return x * x * (3 - 2 * x)
end

-- Arm pose about its shoulder pivot in Torso space; side 1 = right, -1 = left. Degrees, out + away from the body.
function WeaponAnims.arm(side: number, pitch: number, out: number, roll: number): CFrame
	local axis = CFrame.new(0.5 * side, 0, 0)
	return CFrame.Angles(rad(pitch), 0, 0)
		* CFrame.Angles(0, 0, rad(out * side))
		* axis
		* CFrame.Angles(0, rad(roll * side), 0)
		* axis:Inverse()
end

-- Grip point (Torso space) of an arm pose.
function WeaponAnims.hand(side: number, pose: CFrame): Vector3
	return Vector3.new(SHOULDER.X * side, SHOULDER.Y, 0) + pose:PointToWorldSpace(Vector3.new(HAND.X * side, HAND.Y, 0))
end

-- Direction the held blade points (Torso space) for a right arm pose and wrist angle (degrees).
function WeaponAnims.blade(pose: CFrame, wrist: number): Vector3
	return pose:VectorToWorldSpace(Vector3.new(0, -math.sin(rad(wrist)), -math.cos(rad(wrist))))
end

-- Grip weld C0 in the right arm for a wrist angle (the arm has no wrist joint; the held tool turns instead).
function WeaponAnims.grip(wrist: number): CFrame
	return CFrame.new(0, -1, 0) * CFrame.Angles(rad(-wrist) - math.pi / 2, 0, 0)
end

-- Studs from the hand back along the shaft (away from the blade) to the body, math.huge when the line misses it.
local BODY = Vector3.new(1.1, 1.1, 0.65) -- half the torso plus the shaft's thickness
function WeaponAnims.buttRoom(hand: Vector3, blade: Vector3): number
	local enter, leave = 0, math.huge
	for _, axis in { "X", "Y", "Z" } do
		local from, dir, half = (hand :: any)[axis], -(blade :: any)[axis], (BODY :: any)[axis]
		if math.abs(dir) < 1e-6 then
			if math.abs(from) > half then
				return math.huge
			end
		else
			local a, b = (-half - from) / dir, (half - from) / dir
			enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
		end
	end
	return if enter < leave then enter else math.huge
end

-- Left arm pose that puts the left hand on a Torso-space point: shortest turn from hanging, and the shoulder slides
-- up to MAX_SHIFT toward a point out of reach.
function WeaponAnims.leftReach(target: Vector3): CFrame
	local pivot = Vector3.new(-SHOULDER.X, SHOULDER.Y, 0)
	local rest = Vector3.new(-HAND.X, HAND.Y, 0)
	local d = target - pivot
	local shift = Vector3.zero
	if d.Magnitude > REACH then
		shift = d.Unit * math.min(d.Magnitude - REACH, MAX_SHIFT)
		d -= shift
	end
	local a, b = rest.Unit, d.Unit
	local axis = a:Cross(b)
	local turn = if axis.Magnitude < 1e-5
		then CFrame.identity
		else CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(a:Dot(b), -1, 1)))
	return CFrame.new(shift) * turn
end

-- Body turn in Torso space about the hip centre (rotation only) for lean, twist and roll (degrees).
function WeaponAnims.body(lean: number, twist: number, roll: number): CFrame
	return HIP_CENTER
		* CFrame.Angles(0, rad(twist), 0)
		* CFrame.Angles(rad(-lean), 0, rad(-roll))
		* HIP_CENTER:Inverse()
end

-- The whole body's spin, lift and flip, legs included.
function WeaponAnims.whole(row: Row): CFrame
	return CFrame.new(0, row[13], 0) * CFrame.Angles(0, rad(row[12]), 0) * CFrame.Angles(rad(-row[14]), 0, 0)
end

-- Hip pose (Torso space) that undoes a body turn, so the legs keep their place while the chest moves.
function WeaponAnims.hipCounter(side: number, body: CFrame): CFrame
	local h = CFrame.new(HIP.X * side, HIP.Y, 0)
	return h:Inverse() * body:Inverse() * h
end

-- How far the body drops so split legs (stance, degrees) still reach the floor.
function WeaponAnims.stanceDrop(stance: number): number
	return 2 * (1 - math.cos(rad(stance / 2)))
end

-- Degrees brought into -180..180.
function WeaponAnims.wrap(degrees: number): number
	return (degrees + 180) % 360 - 180
end

-- A clip's pose laid over the hold with weight `w`. Whole turns are the same pose, so a finished spin or a rolled
-- wrist does not unwind.
function WeaponAnims.over(hold: Row, row: Row, w: number): Row
	if w < 1 then
		row[3] = hold[3] + WeaponAnims.wrap(row[3] - hold[3])
		row[12], row[14] = WeaponAnims.wrap(row[12]), WeaponAnims.wrap(row[14])
	end
	return WeaponAnims.lerpRow(hold, row, w)
end

-- A clip's pose while it takes over from the pose `from` of the clip it cut short; k 0..1. Spins go the short way.
function WeaponAnims.takeOver(from: Row, row: Row, k: number): Row
	local start = table.clone(from)
	for _, channel in { 3, 12, 14 } do
		start[channel] = row[channel] + WeaponAnims.wrap(from[channel] - row[channel])
	end
	return WeaponAnims.lerpRow(start, row, k * k * (3 - 2 * k))
end

-- Where the blade tip is (Torso space) for a row, with the body turn applied: for specs and for the trail check.
-- `side` -1 = the left hand's; `wrist` replaces the row's own angle (the left hand has none).
function WeaponAnims.tip(row: Row, bladeLength: number, side: number?, wrist: number?): Vector3
	local left = side == -1
	local pose = if left
		then WeaponAnims.arm(-1, row[5], row[6], row[7])
		else WeaponAnims.arm(1, row[1], row[2], row[3])
	local hand = WeaponAnims.hand(if left then -1 else 1, pose)
	local body = WeaponAnims.whole(row) * WeaponAnims.body(row[8], row[9], row[10])
	return body:PointToWorldSpace(hand + WeaponAnims.blade(pose, wrist or row[4]) * bladeLength)
end

-- The drawn weapons (nothing under the clip solvers, which stub `require`); bare hands have clips of their own.
WeaponAnims.SETS = ((require(script.Parent.StyleMoves) :: any).SETS or {}) :: { [string]: Set }

-- Every clip that moves the weapon, in the order Shared.GuardTurns has them: the combo, then summon, draw and away.
function WeaponAnims.clips(set: Set): { Clip }
	local clips = table.clone(set.combo)
	for _, clip in { set.summon or false, set.draw or false, set.away or false } do
		if clip then
			table.insert(clips, clip :: any)
		end
	end
	return clips
end

return WeaponAnims
