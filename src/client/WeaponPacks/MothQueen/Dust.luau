--!strict
-- Wing dust: what everything of the Moth Queen comes apart into, and what stays on an enemy who was hit. A coat of it
-- grows with every hit, and moths come to circle it.
local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Stage = require(script.Parent.Stage)

local Dust = {}

local GLOW = Stage.GLOW
local G4 = Enum.ParticleFlipbookLayout.Grid4x4
local ALONG = Enum.ParticleOrientation.VelocityParallel

local SCALE: Kit.Spec = { -- one scale of a wing: a fleck that glitters and sinks
	texture = Kit.T.dot,
	size = { 0, 0.2, 0.13, 0 },
	life = { 0.45, 1.1 },
	speed = { 2, 9 },
	spread = 180,
	accel = Vector3.new(0, -3.5, 0),
	drag = 3.5,
	emission = 0.9,
	brightness = 2.6,
	shades = { 0.6, 0, -0.15 },
	alpha = { 0, 0, 0.15, 1 },
}
local FALL: Kit.Spec = { -- the same, let go by a wing or a blade
	texture = Kit.T.dot,
	size = { 0, 0.13, 0.1, 0 },
	life = { 0.6, 1.2 },
	speed = { 0.2, 0.9 },
	spread = 180,
	accel = Vector3.new(0, -1.6, 0),
	drag = 1.5,
	emission = 0.9,
	brightness = 2.4,
	shades = { 0.5, 0 },
	alpha = { 0, 0, 0.2, 1 },
}
local COAT: Kit.Spec = { -- lying on a body
	texture = Kit.T.dot,
	size = { 0, 0.3, 0.24, 0 },
	life = { 0.5, 1 },
	speed = { 0, 0.15 },
	spread = 180,
	locked = true,
	emission = 0.9,
	brightness = 3,
	shades = { 0.5, 0.1, 0 },
	alpha = { 0, 0, 0.1, 1 },
	zOffset = 0.3,
}
local HAZE: Kit.Spec = { -- a breath of dust: soft, dark at its end so it can be read on bright grass
	texture = "rbxassetid://13013256540",
	grid = G4,
	size = { 0.7, 1.7, 2.1 },
	life = { 0.35, 0.65 },
	speed = { 1.5, 4 },
	spread = 180,
	drag = 3,
	rot = { 0, 360 },
	emission = 0.35,
	brightness = 1.2,
	shades = { 0.1, -0.2, -0.6 },
	alpha = { 0.55, 0.65, 1 },
	zOffset = -0.6,
}
local STAR: Kit.Spec = { -- the moment of a hit
	texture = "rbxassetid://13711999895",
	size = { 0.8, 3.7, 0 },
	life = { 0.16, 0.2 },
	speed = { 0, 0 },
	spread = 0,
	rot = { 20, 70 },
	emission = 1,
	brightness = 1.7,
	shades = { 0.4, -0.1 },
	alpha = { 0, 0, 0.3 },
	zOffset = 2,
}
local LINES: Kit.Spec = { -- flecks thrown along a cut
	texture = "rbxassetid://15287960804",
	size = { 0.8, 0.5, 0 },
	life = { 0.16, 0.34 },
	speed = { 24, 52 },
	spread = 38,
	drag = 4,
	orient = ALONG,
	emission = 1,
	brightness = 2.6,
	shades = { 0.55, 0 },
	alpha = { 0, 0.1, 1 },
}
Dust.FALL = FALL

-- A puff the size of a moth.
function Dust.puff(at: Vector3, scale: number)
	Kit.burst(SCALE, CFrame.new(at), GLOW, 0.8 * scale, 5)
end

-- `amount` scales thrown from `at` along `way` (its length: studs a second).
function Dust.spill(at: Vector3, way: Vector3, amount: number, spread: number?)
	if way.Magnitude < 0.1 then
		Kit.burst(SCALE, CFrame.new(at), GLOW, 1, amount)
		return
	end
	local spec = SCALE
	if spread then
		spec = table.clone(SCALE)
		spec.spread = spread
	end
	Kit.shoot(spec, Kit.facing(at, way.Unit), GLOW, amount, way.Magnitude * 0.35, way.Magnitude)
end

function Dust.haze(at: Vector3, scale: number, amount: number)
	Kit.burst(HAZE, CFrame.new(at), GLOW, scale, amount)
end

-- A burst that throws `amount` scales out of a ball around `at` and lets them sink.
function Dust.burst(at: Vector3, speed: number, amount: number, scale: number)
	Kit.shoot(SCALE, CFrame.new(at), GLOW, amount, speed * 0.2, speed)
	Dust.haze(at, scale, math.ceil(amount / 12))
end

function Dust.star(at: Vector3, scale: number, way: Vector3?, amount: number)
	Kit.burst(STAR, CFrame.new(at), GLOW, scale, 1)
	if way and way.Magnitude > 0.1 then
		Kit.burst(LINES, Kit.facing(at, way.Unit), GLOW, 1, amount)
	end
end

-- The coat on a body ---------------------------------------------------------------------------------------------------

type Coat = { level: number, fresh: number, emitters: { ParticleEmitter }, moths: number }

local coats: { [Model]: Coat } = {}
local MOST = 6
local STAYS = 2.4 -- seconds until a coat that gets no more dust is gone

-- The largest visible parts of the body that is seen for `target`.
function Dust.partsOf(target: Model, most: number): { BasePart }
	local list: { BasePart } = {}
	for _, part in Souls.bodyOf(target):GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 and part.Size.Magnitude > 0.6 then
			table.insert(list, part)
		end
	end
	table.sort(list, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	return table.move(list, 1, math.min(most, #list), 1, {})
end

-- The middle and the size of what is seen for `target`.
function Dust.box(target: Model): (Vector3, Vector3)
	local frame, size = Souls.bodyOf(target):GetBoundingBox()
	return frame.Position, size
end

-- More dust on `target`; its level (0 to 6) and whether it is a new coat.
function Dust.coat(target: Model, more: number, scale: number): (number, boolean)
	local coat = coats[target]
	if coat then
		coat.level = math.min(coat.level + more, MOST)
		coat.fresh = os.clock()
		return coat.level, false
	end
	local made: Coat = { level = more, fresh = os.clock(), emitters = {}, moths = 0 }
	coats[target] = made
	for _, part in Dust.partsOf(target, 6) do
		local emitter = Kit.emitter(COAT, GLOW, 1)
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emitter.Rate, emitter.Enabled = 0, true
		emitter.Parent = part
		table.insert(made.emitters, emitter)
	end
	task.spawn(function()
		while target.Parent and made.level > 0 do
			for _, emitter in made.emitters do
				emitter.Rate = made.level * 5 * math.max(scale, 0.5)
			end
			local dt = task.wait(0.15)
			if os.clock() - made.fresh > 0.9 then
				made.level -= dt * MOST / STAYS
			end
		end
		coats[target] = nil
		for _, emitter in made.emitters do
			emitter.Enabled = false
		end
		task.wait(1.1)
		for _, emitter in made.emitters do
			emitter:Destroy()
		end
	end)
	return more, true
end

function Dust.level(target: Model): number
	local coat = coats[target]
	return if coat and target.Parent then coat.level else 0
end

return Dust
