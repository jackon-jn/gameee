--!strict
-- The sand under who holds the Sun Spear: a turning disc carries the body (CharacterAnims lifts it), sand runs down from
-- its edge all round the feet and spreads on the ground, and a trail stays behind where it glides. A full staff has more
-- of all of it, a column under the disc and wisps at the sides. Not carried (first person, a crouch): a little sand
-- creeps round the feet.
-- Cosmetic and local.
local Kit = require(script.Parent.Parent.FireballFx.Kit)

local SandFloat = {}

local TAN, PALE, DEEP = Color3.fromRGB(246, 200, 128), Color3.fromRGB(255, 232, 180), Color3.fromRGB(214, 156, 88)
local FALL = 13 -- studs a second each second: how fast the sand runs down
local FEET = 3 -- studs from the root down to the soles of an R6 body
local SIDE = 1.75 -- studs from the middle to the wisps
local TRAIL = 2.6 -- studs of the way that get sand in one frame: shorter breaks into single puffs when the game runs slowly
local LINGER = 1.2 -- seconds until the last grain is gone

type Flow = { emitter: ParticleEmitter, rate: number }
type Piece = { part: Part, flows: { Flow }, turn: number }
type Sand = {
	all: { Piece },
	ring: Piece,
	disc: Piece,
	neck: Piece,
	fall: Piece,
	base: Piece,
	wisps: { Piece },
	trail: Piece,
	t: number,
	idle: number,
}

local live: { [Model]: Sand } = {}

local function cloud(alpha: number, locked: boolean, life: { number }, speed: { number }): Kit.Spec
	return {
		texture = "rbxassetid://528256032", -- a soft sheet of dust, as in the Sandstorm
		flipbook = false,
		size = { 0.7, 1, 1.2 },
		life = life,
		speed = speed,
		spread = 20,
		rot = { -14, 10 },
		emission = 0.12,
		brightness = 2.2,
		shades = { 0.1, 0, -0.12 },
		alpha = { 1, alpha, alpha + 0.15, 1 },
		locked = locked,
	}
end

local function grain(accel: number): Kit.Spec
	return {
		texture = Kit.T.dot,
		size = { 0.12, 0.1, 0.03 },
		life = { 0.45, 0.95 },
		speed = { 0.8, 3 },
		spread = 14,
		accel = Vector3.new(0, accel, 0),
		emission = 0.2,
		brightness = 1.6,
		shades = { 0.2, 0, -0.2 },
		alpha = { 0, 0, 0.2, 1 },
	}
end

local function piece(all: { Piece }, size: Vector3, turn: number): Piece
	local made: Piece = { part = Kit.part("SandFloat"), flows = {}, turn = turn }
	made.part.Size = size
	table.insert(all, made)
	return made
end

local function flow(to: Piece, spec: Kit.Spec, color: Color3, lump: number, rate: number, round: boolean, edge: boolean)
	local emitter = Kit.emitter(spec, color, lump)
	emitter.Shape = if round then Enum.ParticleEmitterShape.Cylinder else Enum.ParticleEmitterShape.Box
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.ShapeStyle = if edge then Enum.ParticleEmitterShapeStyle.Surface else Enum.ParticleEmitterShapeStyle.Volume
	emitter.LightInfluence = 0.4 -- as in the Sandstorm: without it the sand is white at night
	emitter.Rate, emitter.Enabled, emitter.Parent = 0, true, to.part
	table.insert(to.flows, { emitter = emitter, rate = rate })
end

local function disc(
	all: { Piece },
	wide: number,
	thick: number,
	turn: number,
	lump: number,
	rate: number,
	alpha: number,
	colors: { Color3 }
): Piece
	local made = piece(all, Vector3.new(2 * wide, thick, 2 * wide), turn)
	for i, color in colors do
		flow(made, cloud(alpha, true, { 0.5, 0.9 }, { 0.1, 0.5 }), color, lump, rate / #colors, true, i > 1)
		made.flows[i].emitter.Squash = NumberSequence.new(-0.9) -- flat
	end
	return made
end

local function build(): Sand
	local all: { Piece } = {}
	local ring = disc(all, 1.5, 0.2, 2.2, 0.7, 16, 0.35, { TAN, PALE })
	flow(ring, grain(-1), TAN, 0.6, 30, true, false)
	local top = disc(all, 1.25, 0.25, 9, 0.7, 60, 0.05, { TAN, PALE, DEEP })
	flow(top, grain(-7), PALE, 1, 50, true, false)
	local neck = disc(all, 0.7, 0.35, 12, 0.6, 40, 0.08, { TAN, DEEP })
	local base = disc(all, 1.8, 0.2, 4, 0.75, 16, 0.45, { TAN, PALE })
	local fall = piece(all, Vector3.new(2.7, 0.15, 2.7), 3) -- the hem of the disc
	local sheet = cloud(0.1, false, { 0.36, 0.5 }, { 0, 0.3 })
	sheet.size, sheet.accel = { 0.4, 0.55, 0.7 }, Vector3.new(0, -FALL, 0)
	for i, color in { TAN, DEEP } do
		flow(fall, sheet, color, 0.7, 60, true, true)
		fall.flows[i].emitter.Squash = NumberSequence.new(0.5) -- higher than wide
	end
	local grains = grain(-FALL)
	grains.speed, grains.life, grains.stretch = { 0, 0.5 }, { 0.4, 0.6 }, 1.2 -- threads of sand, longer than wide
	flow(fall, grains, PALE, 1.1, 170, true, true)
	flow(fall, grains, DEEP, 0.9, 110, true, true)
	local wisps = {}
	for _ = 1, 2 do
		local wisp = piece(all, Vector3.new(0.5, 0.2, 1.5), 0)
		flow(wisp, cloud(0.5, false, { 0.6, 1 }, { 2.5, 4.5 }), PALE, 0.4, 9, false, false)
		flow(wisp, grain(1.5), TAN, 1, 26, false, false)
		table.insert(wisps, wisp)
	end
	local trail = piece(all, Vector3.new(1.3, 0.4, TRAIL), 0)
	flow(trail, cloud(0.2, false, { 0.45, 0.8 }, { 0.2, 1 }), TAN, 0.85, 60, false, false)
	flow(trail, cloud(0.25, false, { 0.35, 0.65 }, { 0.2, 1 }), DEEP, 0.6, 30, false, false)
	for _, each in trail.flows do
		each.emitter.Squash = NumberSequence.new(-0.35) -- longer than high, so that the puffs run into one another
	end
	flow(trail, grain(-4), PALE, 1, 70, false, false)
	return {
		all = all,
		ring = ring,
		disc = top,
		neck = neck,
		fall = fall,
		base = base,
		wisps = wisps,
		trail = trail,
		t = 0,
		idle = 0,
	}
end

local function clear(char: Model)
	local sand = live[char]
	live[char] = nil
	if sand then
		for _, one in sand.all do
			one.part:Destroy()
		end
	end
end

-- Every frame for every character. `calm` and `carried` (0..1): how much sand creeps round the feet and how much carries
-- the body, `full` (0..1): the staff holds a Sandstorm, `lift`: how many studs the body is up, `move` (0..1): how much it
-- glides.
function SandFloat.step(
	char: Model,
	root: BasePart,
	calm: number,
	carried: number,
	full: number,
	lift: number,
	move: number,
	dt: number,
	scale: number
)
	for other in live do
		if not other:IsDescendantOf(workspace) then
			clear(other)
		end
	end
	local sand = live[char]
	if not sand then
		if calm <= 0 and carried <= 0 then
			return
		end
		sand = build()
		live[char] = sand
	end
	sand.idle = if calm > 0 or carried > 0 then 0 else sand.idle + dt
	if sand.idle > LINGER or sand.disc.part.Parent == nil then
		clear(char)
		return
	end
	sand.t += dt
	local at = root.Position
	local feet = at.Y - FEET
	local hit = Kit.floor(Vector3.new(at.X, feet + 1, at.Z))
	local ground, normal = Vector3.new(at.X, feet, at.Z), Vector3.yAxis
	if hit and math.abs(hit.position.Y - feet) < 2 then
		ground, normal = hit.position, hit.normal
	end
	local flat = CFrame.fromRotationBetweenVectors(Vector3.yAxis, normal)
	local facing = root.CFrame.Rotation
	local function put(one: Piece, frame: CFrame, share: number, amount: number?)
		one.part.CFrame = frame * CFrame.Angles(0, one.turn * sand.t, 0)
		for _, each in one.flows do
			each.emitter.Rate = each.rate * share * (amount or scale)
		end
	end
	local sole = Vector3.new(at.X, feet + lift, at.Z)
	put(sand.ring, CFrame.new(ground + 0.3 * normal) * flat, calm)
	put(sand.disc, CFrame.new(sole - Vector3.new(0, 0.15, 0)), carried * (0.6 + 0.4 * full), 1) -- what carries the body shows in full on every machine
	put(sand.neck, CFrame.new(sole:Lerp(ground, 0.45)), carried * (0.25 + 0.75 * full), 1)
	put(sand.fall, CFrame.new(sole - Vector3.new(0, 0.1, 0)), carried * (0.7 + 0.3 * full) * (1 - 0.5 * move), 1)
	put(sand.base, CFrame.new(ground + 0.35 * normal) * flat, carried * (1 - 0.6 * move))
	for i, wisp in sand.wisps do
		local side = if i == 1 then -SIDE else SIDE
		put(
			wisp,
			CFrame.new(sole) * facing * CFrame.new(side, -0.5, 0.2),
			carried * (0.25 + 0.75 * full) * (1 - 0.5 * move)
		)
	end
	local way = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	local along = if way.Magnitude > 1 then CFrame.lookAlong(Vector3.zero, way) else facing
	put(sand.trail, CFrame.new(sole:Lerp(ground, 0.5)) * along * CFrame.new(0, 0, TRAIL / 2 - 0.4), carried * move)
end

return SandFloat
