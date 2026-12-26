--!strict
-- One arm of the demon: a forearm torn off below the elbow with five fingers that really open and close. An arm's frame
-- sits at the wrist, Y to the knuckles and Z out of the back of the hand; the elbow is ELBOW below it.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)

local Stage = require(script.Parent.Stage)

local Arms = {}

Arms.ELBOW = 3
Arms.KNUCKLES = 1.35 -- from the wrist to the front of a closed fist

local rad = math.rad

type Joint = { at: Vector3, yaw: number, roll: number, size: number }
-- as in art/demonhands/build.py, for the right hand; the last one is the thumb
local JOINTS: { Joint } = {
	{ at = Vector3.new(-0.45, 1, 0.05), yaw = -10, roll = 0, size = 1 },
	{ at = Vector3.new(-0.155, 1.08, 0.08), yaw = -3, roll = 0, size = 1.1 },
	{ at = Vector3.new(0.15, 1.05, 0.07), yaw = 4, roll = 0, size = 1.05 },
	{ at = Vector3.new(0.43, 0.94, 0.03), yaw = 12, roll = 0, size = 0.9 },
	{ at = Vector3.new(-0.5, 0.3, -0.12), yaw = -52, roll = -58, size = 1.16 },
}
local DIGIT = 0.5 -- from the knuckle to the next joint
-- bend at the knuckle and at the next joint, in degrees: spread wide, a claw at rest, a fist
local WIDE = { { -6, 10 }, { -8, 12 }, { -8, 12 }, { -6, 10 }, { -8, 8 } }
local CLAW = { { 12, 30 }, { 4, 34 }, { 6, 34 }, { 14, 32 }, { 6, 26 } }
local FIST = { { 84, 96 }, { 88, 98 }, { 87, 98 }, { 84, 96 }, { 42, 62 } }

local FIRE: Kit.Spec = { -- what the torn end burns off
	texture = "rbxassetid://16924869176",
	grid = Enum.ParticleFlipbookLayout.Grid4x4,
	size = { 0.9, 1.5, 0.5 },
	life = { 0.3, 0.55 },
	speed = { 1, 3.5 },
	spread = 24,
	accel = Vector3.new(0, 4, 0),
	drag = 2,
	rot = { -25, 25 },
	emission = 0.55,
	brightness = 1.5,
	shades = { 0.25, 0, -0.55 },
	alpha = { 0.5, 0.15, 1 },
}
local SPARK: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.12, 0.1, 0 },
	life = { 0.4, 0.9 },
	speed = { 1, 4 },
	spread = 50,
	accel = Vector3.new(0, 5, 0),
	drag = 1,
	emission = 1,
	brightness = 2.4,
	alpha = { 0, 0, 1 },
}

export type Arm = {
	side: number, -- 1 right, -1 left
	fore: Stage.Piece,
	digits: { Stage.Piece },
	talons: { Stage.Piece },
	parts: { BasePart },
	frames: { CFrame },
	fire: Kit.Unit?,
	sparks: Kit.Unit?,
	burns: number,
	frame: CFrame, -- of the wrist, as last posed
	size: number,
	there: number, -- 1 solid, 0 gone; it crosses in a blink
}

-- The frame of a wrist at `at` whose fist points along `way`, with the back of the hand towards `back`.
function Arms.look(at: Vector3, way: Vector3, back: Vector3): CFrame
	local y = way.Unit
	local z = back - y * back:Dot(y)
	z = if z.Magnitude > 1e-3 then z.Unit else y:Cross(Vector3.xAxis).Unit
	return CFrame.fromMatrix(at, y:Cross(z), y, z)
end

-- `burns` (0 none) is how strongly the torn end smoulders.
function Arms.make(side: number, burns: number): Arm?
	local fore = Stage.take(if side > 0 then "Arm" else "ArmL")
	if not fore then
		return nil
	end
	local arm: Arm = {
		side = side,
		fore = fore,
		digits = {},
		talons = {},
		parts = { fore.part },
		frames = {},
		frame = CFrame.new(),
		size = 1,
		burns = burns,
		there = 1,
	}
	for i = 1, #JOINTS do
		local digit, talon = Stage.take("Digit"), Stage.take("Talon")
		if digit and talon then
			arm.digits[i], arm.talons[i] = digit, talon
			table.insert(arm.parts, digit.part)
			table.insert(arm.parts, talon.part)
		end
	end
	if burns > 0 then
		arm.fire = Kit.stream(FIRE, CFrame.new(0, -50, 0), Stage.GLOW, 1, 14 * burns)
		arm.sparks = Kit.stream(SPARK, CFrame.new(0, -50, 0), Stage.EMBER, 1, 5 * burns)
	end
	return arm
end

local function bend(i: number, curl: number): (number, number)
	local from, to, u = CLAW[i], FIST[i], curl
	if curl < 0 then
		to, u = WIDE[i], -curl
	end
	return from[1] + (to[1] - from[1]) * u, from[2] + (to[2] - from[2]) * u
end

local BLINK = 0.05 -- seconds between solid and gone

-- `curl`: 1 a fist, 0 a claw, -1 spread wide. `veil`: how far one sees through it. `hidden`: it stands in the eye.
function Arms.pose(arm: Arm, frame: CFrame, size: number, curl: number, veil: number, hidden: boolean?, dt: number?)
	local change = (dt or 1) / BLINK
	arm.there = math.clamp(arm.there + (if hidden then -change else change), 0, 1)
	veil = 1 - (1 - veil) * arm.there
	size = math.max(size, 0.02)
	arm.frame, arm.size = frame, size
	local frames = arm.frames
	frames[1] = Stage.at(arm.fore, frame, size)
	for i, joint in JOINTS do
		local digit, talon = arm.digits[i], arm.talons[i]
		if not digit then
			continue
		end
		-- an open hand is never still: a slow wave runs through its fingers
		local alive = 0.14 * (1 - math.max(curl, 0)) * math.sin(os.clock() * 6 - i * 0.8)
		local knuckle, tip = bend(i, math.clamp(curl + alive, -1, 1))
		local k = joint.size * size
		local wide = if curl < 0 then 1 - 0.9 * curl else 1 -- spread fingers stand further apart
		local base = frame
			* CFrame.new(joint.at.X * arm.side * size, joint.at.Y * size, joint.at.Z * size)
			* CFrame.Angles(0, 0, rad(-joint.yaw * arm.side * (if i < 5 then wide else 1)))
			* CFrame.Angles(0, rad(joint.roll * arm.side), 0)
			* CFrame.Angles(rad(-knuckle), 0, 0)
		frames[i * 2] = Stage.at(digit, base, k)
		frames[i * 2 + 1] = Stage.at(talon, base * CFrame.new(0, DIGIT * k, 0) * CFrame.Angles(rad(-tip), 0, 0), k)
	end
	for _, part in arm.parts do
		part.Transparency = veil
	end
	workspace:BulkMoveTo(arm.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	local torn = frame * CFrame.new(0, -Arms.ELBOW * size, 0) * CFrame.Angles(math.pi, 0, 0)
	local function burn(unit: Kit.Unit?, rate: number)
		if unit then
			unit.attachment.WorldCFrame = torn
			unit.rate = if veil > 0.7 then 0 else rate * arm.burns
		end
	end
	burn(arm.fire, 14)
	burn(arm.sparks, 5)
end

function Arms.drop(arm: Arm)
	Stage.give(arm.fore)
	for i, digit in arm.digits do
		Stage.give(digit)
		Stage.give(arm.talons[i])
	end
	if arm.fire then
		Kit.finish(arm.fire)
	end
	if arm.sparks then
		Kit.finish(arm.sparks)
	end
end

return Arms
