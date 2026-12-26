--!strict
-- Star points: what the edges of a door, a cut and a seam come apart into. They are small, clean and sink or are drawn
-- back into a door; with them the hit star, the flecks along a cut and a breath of night.
local DebrisService = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Stage = require(script.Parent.Stage)

local Dust = {}

local GLOW = Stage.GLOW
local ROSE = Color3.fromRGB(255, 122, 170)
local FLASH = Color3.fromRGB(150, 245, 235)
local G4 = Enum.ParticleFlipbookLayout.Grid4x4
local ALONG = Enum.ParticleOrientation.VelocityParallel

local POINT: Kit.Spec = { -- a star point, thrown
	texture = "rbxassetid://13711999895",
	size = { 0.1, 0.46, 0.3, 0 },
	life = { 0.4, 0.95 },
	speed = { 2, 9 },
	spread = 180,
	accel = Vector3.new(0, -7, 0),
	drag = 3.5,
	rot = { 0, 90 },
	emission = 0.8,
	brightness = 1.9,
	shades = { 0.55, 0.1, 0 },
	alpha = { 0, 0, 0.15, 1 },
}
local FALL: Kit.Spec = { -- the same, let go by the cutting edge
	texture = "rbxassetid://13711999895",
	size = { 0, 0.26, 0.2, 0 },
	life = { 0.35, 0.8 },
	speed = { 0.1, 0.5 },
	spread = 180,
	accel = Vector3.new(0, -1.4, 0),
	rot = { 0, 90 },
	emission = 0.8,
	brightness = 1.8,
	shades = { 0.5, 0.1 },
	alpha = { 0, 0, 0.2, 1 },
}
local EDGE: Kit.Spec = { -- the soft light that lies on the cutting edge and goes with it
	texture = Kit.T.dot,
	size = { 0.3, 0.75, 0.3 },
	life = { 0.35, 0.6 },
	speed = { 0, 0.15 },
	spread = 180,
	emission = 0.9,
	brightness = 1.3,
	shades = { 0.2, -0.1 },
	alpha = { 1, 0.68, 1 },
}
local GLINT: Kit.Spec = { -- a few that catch the light
	texture = Kit.T.dot,
	size = { 0, 0.16, 0.1, 0 },
	life = { 0.3, 0.7 },
	speed = { 2, 9 },
	spread = 180,
	drag = 3,
	emission = 1,
	brightness = 2.6,
	shades = { 0.6, 0 },
	alpha = { 0, 0, 0.2, 1 },
}
local HAZE: Kit.Spec = { -- a breath of night out of a door: soft, dark at its end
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
	size = { 0.12, 0.8, 0.5, 0 }, -- small at first: all of them start in one place and would melt into a white bar
	life = { 0.16, 0.34 },
	speed = { 24, 52 },
	spread = 38,
	drag = 4,
	orient = ALONG,
	emission = 1,
	brightness = 2,
	shades = { 0.55, 0 },
	alpha = { 0, 0.1, 1 },
}

local NEAR, CLEAR, LEAST = 2, 12, 0.3 -- studs from the eye: points thrown nearer are smaller, so none fills the screen

-- Throws `amount` points; `slow` and `fast` in studs a second (else as in `spec`).
local function throw(frame: CFrame, scale: number, amount: number, spread: number?, slow: number?, fast: number?)
	local away = (frame.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
	local small = math.clamp((away - NEAR) / (CLEAR - NEAR), LEAST, 1)
	local spec = POINT
	if spread then
		spec = table.clone(POINT)
		spec.spread = spread
	end
	-- one in four is the rose of the edge's far end
	for colour, count in { [GLOW] = math.ceil(amount * 0.75), [ROSE] = amount // 4 } do
		if count == 0 then
			continue
		end
		local unit = Kit.stream(spec, frame, colour, scale * small, 0)
		unit.carry = 0
		if slow and fast then
			unit.emitter.Speed = NumberRange.new(slow, fast)
		end
		unit.emitter:Emit(count)
		Kit.finish(unit)
	end
end

-- The points the edge of the blade loses all the time.
function Dust.trickle(): ParticleEmitter
	return Kit.emitter(FALL, GLOW, 1)
end

-- The light on the cutting edge itself.
function Dust.edge(): ParticleEmitter
	local edge = Kit.emitter(EDGE, GLOW, 1)
	edge.Shape = Enum.ParticleEmitterShape.Box
	edge.LockedToPart = true
	return edge
end

-- `amount` points thrown from `at` along `way` (its length: studs a second).
function Dust.spill(at: Vector3, way: Vector3, amount: number, spread: number?)
	if way.Magnitude < 0.1 then
		throw(CFrame.new(at), 1, amount)
	else
		throw(Kit.facing(at, way.Unit), 1, amount, spread, way.Magnitude * 0.35, way.Magnitude)
	end
end

function Dust.haze(at: Vector3, scale: number, amount: number)
	Kit.burst(HAZE, CFrame.new(at), Stage.DEEP, scale, amount)
end

-- A burst that throws `amount` points out of a ball around `at`.
function Dust.burst(at: Vector3, speed: number, amount: number, scale: number)
	throw(CFrame.new(at), 1.2, amount, nil, speed * 0.2, speed)
	Kit.shoot(GLINT, CFrame.new(at), GLOW, math.ceil(amount / 4), speed * 0.3, speed * 1.2)
	Dust.haze(at, scale, math.ceil(amount / 12))
end

function Dust.star(at: Vector3, scale: number, way: Vector3?, amount: number)
	Kit.burst(STAR, CFrame.new(at), GLOW, scale, 1)
	if way and way.Magnitude > 0.1 then
		Kit.burst(LINES, Kit.facing(at, way.Unit), GLOW, 1, amount)
	end
end

-- The body of `target` lights up in one flat colour for a blink.
function Dust.flash(target: Model, strong: boolean)
	local light = Instance.new("Highlight")
	light.Name = "CutFlash"
	light.FillColor = FLASH
	local _, size = Dust.box(target)
	-- a giant filled like a person would be one flat sheet of colour
	light.FillTransparency = if size.Magnitude > 14 then 0.75 elseif strong then 0.35 else 0.5
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = Souls.bodyOf(target)
	light.Parent = Kit.folder()
	local life = if strong then 0.16 else 0.12
	TweenService:Create(light, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
	}):Play()
	DebrisService:AddItem(light, life + 0.05)
end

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

-- How far the body of `target` reaches from its middle along `way`.
function Dust.half(target: Model, way: Vector3): number
	local frame, size = Souls.bodyOf(target):GetBoundingBox()
	local on = frame:VectorToObjectSpace(way)
	return (math.abs(on.X) * size.X + math.abs(on.Y) * size.Y + math.abs(on.Z) * size.Z) / 2
end

return Dust
