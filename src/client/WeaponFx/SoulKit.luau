--!strict
-- What the soul sword's magic is made of: the light and smoke on the blade, the shroud on the one who holds it (smoke,
-- a broken king's crown over the head), the wisp (a spirit of smoke) and the bursts of a hit and of the drain.
-- Everything worn has one level, 0..1, so it comes and goes softly. Cosmetic and local.
local DebrisService = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local SoulKit = {}

local G4 = Enum.ParticleFlipbookLayout.Grid4x4
local ALONG = Enum.ParticleOrientation.VelocityParallel

local function asset(id: number): string
	return `rbxassetid://{id}`
end

SoulKit.GLOW = Color3.fromRGB(110, 255, 205)
SoulKit.TEAL = Color3.fromRGB(28, 176, 146)
SoulKit.DEEP = Color3.fromRGB(8, 74, 66)
SoulKit.INK = Color3.fromRGB(6, 16, 16)
SoulKit.FLECK = Color3.fromRGB(150, 255, 120)
local GLOW, TEAL, DEEP, INK, FLECK = SoulKit.GLOW, SoulKit.TEAL, SoulKit.DEEP, SoulKit.INK, SoulKit.FLECK

-- Particles ----------------------------------------------------------------------------------------------------------

local SMOKE: Kit.Spec = { -- soft licks of smoke that climb what they come from
	texture = asset(13013256540),
	grid = G4,
	size = { 0.7, 1.35, 0.9 },
	life = { 0.9, 1.5 },
	speed = { 0.5, 1.3 },
	spread = 25,
	accel = Vector3.new(0, 1.6, 0),
	rot = { -20, 20 },
	emission = 0.55,
	brightness = 1.4,
	shades = { 0.25, 0, -0.5 },
	alpha = { 1, 0.45, 0.6, 1 },
	zOffset = -0.6,
}
local INKSMOKE: Kit.Spec = { -- the same, black
	texture = asset(13013256540),
	grid = G4,
	size = { 0.6, 1.5, 1.1 },
	life = { 1, 1.7 },
	speed = { 0.4, 1.1 },
	spread = 30,
	accel = Vector3.new(0, 1.2, 0),
	rot = { -30, 30 },
	emission = 0,
	brightness = 1,
	shades = { 0, 0 },
	alpha = { 1, 0.35, 0.6, 1 },
	zOffset = -1,
}
local FLAME: Kit.Spec = { -- tall thin tongues of smoke
	texture = asset(16924869176),
	grid = G4,
	size = { 0.5, 1.1, 0.5 },
	life = { 0.6, 1.1 },
	speed = { 1.2, 2.6 },
	spread = 12,
	rot = { -12, 12 },
	emission = 0.8,
	brightness = 1.8,
	shades = { 0.35, 0, -0.4 },
	alpha = { 1, 0.35, 0.55, 1 },
}
local SPECK: Kit.Spec = { -- small sparks that hang in the air
	texture = asset(13816054573),
	size = { 0, 0.13, 0.09, 0 },
	life = { 0.8, 1.9 },
	speed = { 0.6, 2.2 },
	spread = 70,
	accel = Vector3.new(0, 1.8, 0),
	drag = 0.6,
	emission = 1,
	brightness = 3,
	shades = { 0.3, 0 },
	alpha = { 0, 0, 1 },
}
local STREAK: Kit.Spec = { -- thin lines of light that rise
	texture = asset(15264805172),
	size = { 0, 0.32, 0 },
	life = { 0.5, 0.9 },
	speed = { 2.5, 5 },
	spread = 8,
	orient = ALONG,
	emission = 1,
	brightness = 2,
	shades = { 0.2, 0 },
	alpha = { 1, 0.25, 1 },
}
local SPIRE: Kit.Spec = { -- pointed flames that shoot up round a body: the aura of a fighter who powers up
	texture = asset(6954174382), -- on black, so it must glow: with emission 0 it is a dark square
	size = { 1, 3.8, 2.4, 0.3 },
	life = { 0.3, 0.5 },
	speed = { 6, 11 },
	spread = 10,
	accel = Vector3.new(0, 12, 0),
	rot = { -90, -90 },
	orient = ALONG,
	locked = true,
	emission = 1,
	brightness = 1.6,
	shades = { 0.2, 0, -0.3 },
	alpha = { 1, 0.2, 0.4, 1 },
	zOffset = -1.2, -- behind the body, so it shows as a rim round it
}
local SHADE: Kit.Spec = { -- the dark smoke under those flames, so they can be read on bright grass
	texture = asset(16924869176),
	grid = G4,
	size = { 1.6, 3.4, 1.6 },
	life = { 0.4, 0.6 },
	speed = { 5, 8 },
	spread = 8,
	rot = { -12, 12 },
	locked = true,
	emission = 0,
	shades = { 0, 0, -0.3 },
	alpha = { 1, 0.45, 0.6, 1 },
	zOffset = -1.6,
}
local WAVE: Kit.Spec = { -- a ring of wind that runs out over the floor
	texture = asset(6805553497),
	size = { 0.5, 5, 7.5 },
	life = { 0.4, 0.55 },
	speed = { 0.2, 0.2 },
	spread = 0,
	rot = { 0, 360 },
	orient = Enum.ParticleOrientation.VelocityPerpendicular,
	emission = 1,
	brightness = 1.6,
	shades = { 0.2, 0, -0.3 },
	alpha = { 0.6, 0.15, 1 },
}
local GLINT: Kit.Spec = { -- a four-pointed star
	texture = asset(13711999895),
	size = { 0, 1, 0 },
	life = { 0.25, 0.4 },
	speed = { 0, 0 },
	rot = { -10, 10 },
	locked = true,
	emission = 1,
	brightness = 3,
	shades = { 0.6, 0.3 },
	alpha = { 0, 0, 0.6 },
	zOffset = 0.4,
}
local HAZE: Kit.Spec = { -- a soft glow round the blade
	texture = Kit.T.dot,
	size = { 0.9, 1.5, 0.9 },
	life = { 0.5, 0.8 },
	speed = { 0, 0.1 },
	locked = true,
	emission = 0.9,
	brightness = 1,
	shades = { 0, -0.2 },
	alpha = { 1, 0.86, 1 },
	zOffset = -0.5,
}

-- Bursts, used with Kit.burst and Kit.shoot.
SoulKit.ENERGY = { -- crackling cursed energy
	texture = asset(126057477044712),
	grid = G4,
	size = { 1.4, 2.6, 2 },
	life = { 0.18, 0.34 },
	speed = { 0, 9 },
	rot = { 0, 360 },
	emission = 1,
	brightness = 1.8,
	shades = { 0.15, 0, -0.3 },
	alpha = { 0, 0, 0.4 },
	zOffset = 1,
} :: Kit.Spec
SoulKit.IMPACT = { -- a dusty splash
	texture = asset(10198439352),
	grid = G4,
	size = { 3, 5.5, 6 },
	life = { 0.25, 0.4 },
	speed = { 0, 2 },
	rot = { 0, 360 },
	emission = 0.6,
	brightness = 1.8,
	shades = { 0.5, 0, -0.5 },
	alpha = { 0.1, 0.2, 1 },
	zOffset = 1,
} :: Kit.Spec
SoulKit.STAR = {
	texture = asset(13711999895),
	size = { 1, 6, 0 },
	life = { 0.22, 0.3 },
	speed = { 0, 0 },
	rot = { -20, 20 },
	emission = 1,
	brightness = 2.2,
	shades = { 0.45, 0 },
	alpha = { 0, 0, 0.3 },
	zOffset = 2,
} :: Kit.Spec
SoulKit.LINES = { -- sparks drawn out by their speed
	texture = asset(15287960804),
	size = { 0.9, 0.6, 0 },
	life = { 0.18, 0.42 },
	speed = { 28, 62 },
	spread = 70,
	drag = 4,
	accel = Vector3.new(0, -25, 0),
	orient = ALONG,
	emission = 1,
	brightness = 3,
	shades = { 0.5, 0 },
	alpha = { 0, 0, 1 },
} :: Kit.Spec
SoulKit.INKBURST = { -- black smoke pushed away
	texture = asset(13013256540),
	grid = G4,
	size = { 1.5, 4, 4.6 },
	life = { 0.6, 1.1 },
	speed = { 5, 14 },
	spread = 180,
	drag = 4,
	rot = { 0, 360 },
	rotSpeed = { -40, 40 },
	emission = 0,
	brightness = 1,
	shades = { 0, 0 },
	alpha = { 0.3, 0.5, 1 },
	zOffset = -0.5,
} :: Kit.Spec
SoulKit.WAKE = { -- what a cut leaves in the air
	texture = asset(13013256540),
	grid = G4,
	size = { 0.7, 1.7, 2 },
	life = { 0.3, 0.55 },
	speed = { 0.5, 2.5 },
	spread = 180,
	drag = 3,
	rot = { 0, 360 },
	rotSpeed = { -50, 50 },
	emission = 0,
	brightness = 1,
	shades = { 0, 0 },
	alpha = { 0.35, 0.6, 1 },
	zOffset = -0.6,
} :: Kit.Spec
SoulKit.PUFF = { -- pale smoke pushed away
	texture = asset(13013256540),
	grid = G4,
	size = { 1, 2.8, 3.4 },
	life = { 0.5, 1 },
	speed = { 3, 10 },
	spread = 180,
	drag = 4,
	rot = { 0, 360 },
	rotSpeed = { -40, 40 },
	emission = 0.5,
	brightness = 1.1,
	shades = { 0, -0.2, -0.6 },
	alpha = { 0.4, 0.6, 1 },
} :: Kit.Spec
SoulKit.BREATH = { -- smoke torn out of a face or a body, straight along the frame's up axis
	texture = asset(13013256540),
	grid = G4,
	size = { 0.5, 1.6, 2.2 },
	life = { 0.5, 0.9 },
	speed = { 4, 8 },
	spread = 14,
	drag = 1.5,
	rot = { 0, 360 },
	rotSpeed = { -60, 60 },
	emission = 0.75,
	brightness = 1.8,
	shades = { 0.5, 0, -0.5 },
	alpha = { 0.35, 0.5, 1 },
} :: Kit.Spec
SoulKit.SPECK = SPECK

-- Lines --------------------------------------------------------------------------------------------------------------

local function fade(level: number, foot: number, middle: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1 - (1 - foot) * level),
		NumberSequenceKeypoint.new(0.4, 1 - (1 - middle) * level),
		NumberSequenceKeypoint.new(1, 1),
	})
end

type Line = { beam: Beam, from: Attachment, to: Attachment, level: number, foot: number, middle: number }

-- A bent line between two attachments, invisible until `show`.
local function line(
	from: Instance,
	to: Instance,
	color: ColorSequence,
	dark: boolean,
	foot: number,
	middle: number
): Line
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = from, to
	beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments = a, b, true, 16
	beam.Color, beam.LightInfluence = color, 0
	beam.LightEmission, beam.Brightness = if dark then 0 else 1, if dark then 1 else 2
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = from
	return { beam = beam, from = a, to = b, level = 0, foot = foot, middle = middle }
end

local function show(l: Line, level: number)
	if math.abs(level - l.level) > 0.015 or (level == 0 and l.level ~= 0) then
		l.level = level
		l.beam.Transparency = fade(level, l.foot, l.middle)
	end
end

-- The worn things -----------------------------------------------------------------------------------------------------

type Rated = { emitter: ParticleEmitter, rate: number }

local function wear(list: { Rated }, on: Instance, spec: Kit.Spec, color: Color3, scale: number, rate: number)
	local emitter = Kit.emitter(spec, color, scale)
	if on:IsA("BasePart") then
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	end
	emitter.Rate = 0
	emitter.Parent = on
	table.insert(list, { emitter = emitter, rate = rate })
end

local function rates(list: { Rated }, level: number)
	for _, item in list do
		item.emitter.Rate = item.rate * level
		item.emitter.Enabled = level > 0.03
	end
end

export type Worn = {
	step: (dt: number, goal: number, power: number) -> (), -- `goal` 0..1 is where the level goes, `power` 0..1 how full
	drop: () -> (), -- fades out and removes itself
}

local IN, OUT = 0.35, 0.5 -- seconds a worn thing needs to come and to go

local function ease(level: number, goal: number, dt: number): number
	return if goal > level then math.min(level + dt / IN, goal) else math.max(level - dt / OUT, goal)
end

-- Light veils that widen along the blade, smoke that leaves it, sparks, and glints at the guard and the point.
-- `box` lies along the blade (+Y to the point).
function SoulKit.blade(box: BasePart, scale: number): Worn
	local long = box.Size.Y
	local list: { Rated } = {}
	wear(list, box, SMOKE, TEAL, 0.8, 16 * scale)
	wear(list, box, INKSMOKE, INK, 0.75, 9 * scale)
	wear(list, box, FLAME, GLOW, 0.9, 11 * scale)
	wear(list, box, HAZE, TEAL, 1, 9)
	wear(list, box, SPECK, FLECK, 0.9, 12 * scale)
	wear(list, box, STREAK, GLOW, 1, 5 * scale)
	local ends: { Attachment } = {}
	for i, y in { -long / 2, long / 2 - 0.1 } do
		local at = Instance.new("Attachment")
		at.Position = Vector3.new(0, y, 0)
		at.Parent = box
		ends[i] = at
		wear(list, at, GLINT, GLOW, if i == 1 then 1 else 0.8, 1.1)
	end
	-- the veils: { picture, width at the guard, width at the point, transparency }
	local veils: { { line: Line, foot: number, top: number } } = {}
	for i, row in
		{
			{ 133860736415104, 0.5, 1.9, 0.55 },
			{ 14397689597, 0.35, 1.5, 0.4 },
			{ 108170985018134, 0.7, 2.5, 0.8 },
		}
	do
		local color = ColorSequence.new(if i == 2 then GLOW else TEAL, if i == 3 then DEEP else TEAL)
		local l = line(box, box, color, false, 1, row[4])
		l.from.CFrame = CFrame.fromMatrix(Vector3.new(0, -long / 2, 0), Vector3.yAxis, Vector3.zAxis)
		l.to.CFrame = CFrame.fromMatrix(Vector3.new(0, long / 2 + 0.55, 0), Vector3.yAxis, Vector3.zAxis)
		l.beam.Texture = asset(row[1])
		l.beam.TextureMode, l.beam.TextureLength, l.beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0.5 + 0.2 * i
		l.beam.Brightness = 1.3
		l.beam.ZOffset = -0.2
		table.insert(veils, { line = l, foot = row[2], top = row[3] })
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = TEAL, 9, 0, false
	light.Parent = box
	local level, t, last = 0, 0, -1
	return {
		step = function(dt, goal, power)
			t += dt
			level = ease(level, goal, dt)
			local loud = level * (0.6 + 0.4 * power)
			if math.abs(loud - last) > 0.02 or (loud == 0 and last ~= 0) then
				last = loud
				rates(list, loud)
				light.Brightness = 1.3 * loud
			end
			for i, veil in veils do
				show(veil.line, loud)
				local breath = 1 + 0.12 * math.sin(t * (2.1 + i) + i * 2)
				veil.line.beam.Width0 = veil.foot
				veil.line.beam.Width1 = veil.top * (0.75 + 0.35 * power) * breath
			end
		end,
		drop = function() end, -- it goes with the blade
	}
end

-- The crown (WeaponModels.SoulCrown) floats above the head, its three long shards over the brow. Model front is -Z.
local CROWN_AT = CFrame.new(0, 1.1, 0) * CFrame.Angles(math.rad(-6), 0, 0)

type Halo = { step: (dt: number, level: number) -> () }

local function still(name: string, size: Vector3, to: BasePart, at: CFrame): (Part, Weld)
	local part, weld = Instance.new("Part"), Instance.new("Weld")
	part.Name, part.Size, part.Transparency = name, size, 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.Massless = false, false, false, false, true
	part.CFrame = to.CFrame * at
	weld.Part0, weld.Part1, weld.C0, weld.Parent = to, part, at, part
	return part, weld
end

-- A ring of `count` crescents of light that chase each other round `air`, each with a small soul flame at its head.
-- `turn` is turns a second (its sign is the way round); `at` places and tilts the ring.
local function halo(
	list: { Rated },
	air: BasePart,
	at: CFrame,
	radius: number,
	count: number,
	turn: number,
	width: number,
	picture: number,
	souls: number
): Halo
	local hub, weld = still("SoulHalo", Vector3.new(0.1, 0.1, 0.1), air, at)
	hub.Parent = air
	local arc = 0.86 * 2 * math.pi / count
	local way = math.sign(turn)
	local lines: { Line } = {}
	for i = 1, count do
		-- the head first: `fade` is brightest at the start of a line
		local head = (i - 1) * 2 * math.pi / count
		local tail = head - way * arc
		for _, dark in { true, false } do
			local color = if dark then ColorSequence.new(INK) else ColorSequence.new(GLOW, DEEP)
			local l = line(hub, hub, color, dark, if dark then 0.45 else 0.05, if dark then 0.6 else 0.35)
			for a, angle in { head, tail } do
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local along = Vector3.new(math.sin(angle), 0, -math.cos(angle)) * way
				local point = if a == 1 then l.from else l.to
				point.CFrame = CFrame.fromMatrix(out * radius, along, Vector3.yAxis)
			end
			local bend = 4 / 3 * math.tan(arc / 4) * radius
			l.beam.CurveSize0, l.beam.CurveSize1 = bend, bend
			l.beam.Width0, l.beam.Width1 = if dark then width * 0.7 else width, 0
			if not dark then
				l.beam.Texture = asset(picture)
				l.beam.TextureMode, l.beam.TextureLength = Enum.TextureMode.Stretch, 1
				l.beam.TextureSpeed, l.beam.Brightness = 0.6, 4.5
			end
			l.beam.ZOffset = if dark then -0.05 else 0
			table.insert(lines, l)
			if not dark and souls > 0 then
				wear(list, l.from, FLAME, GLOW, 0.34, souls)
				wear(list, l.from, SPECK, FLECK, 0.5, souls * 0.4)
			end
		end
	end
	local angle = 0
	return {
		step = function(dt, level)
			angle += turn * 2 * math.pi * dt
			weld.C0 = at * CFrame.Angles(0, -angle, 0)
			for _, l in lines do
				show(l, level)
			end
		end,
	}
end

-- Ribbons of soul light that climb from the foot of the crown and curl round it as they rise.
local function curls(air: BasePart, radius: number, height: number, count: number): Halo
	local hub, weld = still("SoulCurls", Vector3.new(0.1, 0.1, 0.1), air, CFrame.new())
	hub.Parent = air
	local lines: { Line } = {}
	for i = 1, count do
		local foot = (i - 1) * 2 * math.pi / count
		local top = foot + math.rad(105)
		local l = line(hub, hub, ColorSequence.new(TEAL, GLOW), false, 1, 0.3)
		local function out(angle: number): Vector3
			return Vector3.new(math.cos(angle), 0, math.sin(angle))
		end
		local along = Vector3.new(-math.sin(foot), 0.35, math.cos(foot)).Unit
		l.from.CFrame = CFrame.fromMatrix(out(foot) * radius, along, out(foot))
		l.to.CFrame = CFrame.fromMatrix(out(top) * radius * 0.7 + Vector3.new(0, height, 0), Vector3.yAxis, out(top))
		l.beam.CurveSize0, l.beam.CurveSize1 = radius * 1.1, height * 0.6
		l.beam.Width0, l.beam.Width1, l.beam.Brightness = 0.95, 0.5, 4.5
		l.beam.Texture = asset(if i % 2 == 0 then 133860736415104 else 113083314207224)
		l.beam.TextureMode, l.beam.TextureLength, l.beam.TextureSpeed = Enum.TextureMode.Stretch, 1, 0.9
		table.insert(lines, l)
	end
	local t = 0
	return {
		step = function(dt, level)
			t += dt
			weld.C0 = CFrame.Angles(0, t * 0.9, 0)
			for i, l in lines do
				-- each ribbon comes and goes on its own, so the crown never looks like a cage
				show(l, level * (0.55 + 0.45 * math.sin(t * 1.7 + i * 2.2)))
			end
		end,
	}
end

local function shine(crown: Model?, level: number)
	if not crown then
		return
	end
	for _, part in crown:GetChildren() do
		local mesh = part :: BasePart
		mesh.Transparency = 1 - level
	end
end

-- The moment the sword is out: the aura shoots up once, a ring runs over the floor, and only the weak aura stays.
function SoulKit.flare(char: Model, scale: number)
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local feet = root.Position - Vector3.new(0, 2.8, 0)
	for i = 1, 10 do
		local side = CFrame.new(feet) * CFrame.Angles(0, i * math.pi / 5, 0) * CFrame.new(0, 0, 2)
		Kit.burst(SPIRE, side * CFrame.Angles(0.22, 0, 0), TEAL, 1.9, 1)
	end
	Kit.burst(WAVE, CFrame.new(feet + Vector3.new(0, 0.4, 0)), GLOW, 1.5, 2)
	Kit.burst(STREAK, CFrame.new(feet + Vector3.new(0, 1, 0)), GLOW, 2.4, math.ceil(10 * scale))
	Kit.flash(root.Position, TEAL, 14)
end

-- The shroud on the one who holds the sword. Nil when the body is not there yet.
function SoulKit.person(char: Model, scale: number): Worn?
	local torso, head = char:FindFirstChild("Torso"), char:FindFirstChild("Head")
	if not (torso and torso:IsA("BasePart") and head and head:IsA("BasePart")) then
		return nil
	end
	local list: { Rated } = {}
	local made: { Instance } = {}
	for _, name in { "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local limb = char:FindFirstChild(name)
		if not (limb and limb:IsA("BasePart")) then
			continue
		end
		local much = if name == "Torso" then 1.5 elseif name:find("Arm") then 1 else 0.6
		wear(list, limb, SMOKE, TEAL, 1.25, 11 * much * scale)
		wear(list, limb, INKSMOKE, INK, 1.3, 9 * much * scale)
		wear(list, limb, SPECK, FLECK, 0.8, 3 * much * scale)
		if name ~= "Torso" then
			wear(list, limb, FLAME, TEAL, 1.1, 6 * much * scale)
		else
			wear(list, limb, STREAK, GLOW, 1.2, 4 * scale)
		end
	end
	for _, item in list do
		table.insert(made, item.emitter)
	end
	-- A weak aura of flames from the feet to over the head. They start on a ring round the body and lean out a little:
	-- a box throws them up through the body, where nobody sees them, and a cylinder throws them sideways.
	local shell = still("SoulAura", Vector3.one, torso, CFrame.new(0, -1.4, 0))
	shell.Parent = char
	table.insert(made, shell)
	for i = 1, 8 do
		local spot = Instance.new("Attachment")
		spot.CFrame = CFrame.Angles(0, i * math.pi / 4, 0)
			* CFrame.new(0, if i % 2 == 0 then -0.9 else 0.5, 1.5)
			* CFrame.Angles(0.14, 0, 0)
		spot.Parent = shell
		wear(list, spot, SPIRE, TEAL, 1, 8 * scale)
		if i % 2 == 0 then
			wear(list, spot, SHADE, DEEP, 1, 6 * scale)
		else
			wear(list, spot, SPIRE, GLOW, 0.6, 4 * scale)
		end
	end
	-- the air of the crown: the blade's own smoke, light and sparks, smaller
	local air, weld = still("SoulCrownAir", Vector3.new(1.95, 0.4, 1.65), head, CROWN_AT)
	air.Parent = char
	table.insert(made, air)
	wear(list, air, SMOKE, TEAL, 0.72, 18 * scale)
	wear(list, air, INKSMOKE, INK, 0.8, 11 * scale)
	wear(list, air, FLAME, GLOW, 1.15, 20 * scale)
	for i = #list - 2, #list do
		list[i].emitter.LockedToPart = true -- the fire of the crown stays on it when its wearer runs
	end
	wear(list, air, HAZE, TEAL, 0.65, 8 * scale)
	wear(list, air, SPECK, FLECK, 0.6, 12 * scale)
	wear(list, air, STREAK, GLOW, 0.6, 5 * scale)
	for i, at in { Vector3.new(0, 1.2, -0.83), Vector3.new(-0.6, 0.85, -0.6), Vector3.new(0.6, 0.85, -0.6) } do
		local tip = Instance.new("Attachment") -- the points of the three long shards
		tip.Position, tip.Parent = at, air
		wear(list, tip, GLINT, GLOW, if i == 1 then 0.7 else 0.45, 0.7)
	end
	local rings = {
		halo(
			list,
			air,
			CFrame.new(0, 0.05, 0) * CFrame.Angles(math.rad(7), 0, math.rad(5)),
			1.2,
			3,
			0.42,
			0.45,
			133860736415104,
			14 * scale
		),
		halo(
			list,
			air,
			CFrame.new(0, 0.62, 0) * CFrame.Angles(math.rad(-9), 0, math.rad(-8)),
			0.95,
			2,
			-0.6,
			0.35,
			113083314207224,
			0
		),
		curls(air, 1.05, 1.35, 5),
	}
	local crown: Model? = nil
	task.spawn(function()
		if WeaponModels.load("SoulCrown") and air.Parent then
			crown = WeaponModels.attach("SoulCrown", air, CFrame.new(), air)
			shine(crown, 0)
		end
	end)
	local level, t, last = 0, math.random() * 9, -1
	local function step(dt: number, goal: number, power: number)
		t += dt
		level = ease(level, goal, dt)
		if math.abs(level * (0.7 + 0.3 * power) - last) > 0.02 or (level == 0 and last ~= 0) then
			last = level * (0.7 + 0.3 * power)
			rates(list, last)
		end
		shine(crown, level)
		for _, ring in rings do
			ring.step(dt, level * (0.8 + 0.2 * power))
		end
		-- it sinks to its place as the shroud comes, then floats and sways a little
		weld.C0 = CROWN_AT
			* CFrame.new(0, 0.05 * math.sin(t * 1.8) + 0.5 * (1 - level), 0)
			* CFrame.Angles(0.03 * math.sin(t * 1.3), 0, 0.03 * math.sin(t * 1.1))
	end
	return {
		step = step,
		drop = function()
			rates(list, 0)
			local connection: RBXScriptConnection
			connection = RunService.PreRender:Connect(function(dt)
				step(dt, 0, 0)
				if level <= 0 or not char.Parent then
					connection:Disconnect()
					for _, item in made do
						DebrisService:AddItem(item, 2) -- the last smoke may drift off
					end
				end
			end)
		end,
	}
end

-- Tendrils out of the ground that hold `at()` fast; `goal` as for the worn things.
function SoulKit.roots(at: () -> Vector3, ground: Vector3, wide: number): Worn
	local anchor = Kit.part("SoulRoots")
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(ground)
	local lines: { Line } = {}
	for i = 1, 6 do
		local dark = i % 3 ~= 0
		local color = if dark then ColorSequence.new(INK, DEEP) else ColorSequence.new(TEAL, GLOW)
		local l = line(anchor, anchor, color, dark, 0.05, 0.1)
		l.beam.Transparency = NumberSequence.new(1)
		l.beam.Width0, l.beam.Width1 = 0.42, 0.06
		table.insert(lines, l)
	end
	local level, t = 0, 0
	local function step(dt: number, goal: number, power: number)
		t += dt
		level = ease(level, goal, dt * 2)
		local middle = at() - ground
		for i, l in lines do
			show(l, level)
			local turn = i / #lines * math.pi * 2 + 0.4
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local side = Vector3.new(-out.Z, 0, out.X)
			local high = middle.Y * (0.55 + 0.4 * (i % 3) / 2)
			l.from.CFrame = CFrame.fromMatrix(out * wide, (Vector3.yAxis + side * 0.5).Unit, out)
			-- they wrap round it, tighter while it is drained
			local grip = Vector3.new(middle.X, high * level, middle.Z) + side * (0.9 - 0.4 * power) - out * 0.4
			l.to.CFrame = CFrame.fromMatrix(grip, (side - out * 0.6).Unit, Vector3.yAxis)
			l.beam.CurveSize0 = high * 0.9 + 0.3 * math.sin(t * 5 + i)
			l.beam.CurveSize1 = wide * 0.9
		end
	end
	return {
		step = step,
		drop = function()
			anchor:Destroy()
		end,
	}
end

-- Strands of soul between two places that move, `width` studs wide at most, brighter in beats.
function SoulKit.strands(count: number): { step: (Vector3, Vector3, number, number) -> (), drop: () -> () }
	local anchor = Kit.part("SoulStrands")
	anchor.Transparency = 1
	local lines: { Line } = {}
	for i = 1, count do
		local l = line(anchor, anchor, ColorSequence.new(GLOW, TEAL), false, 0.15, 0.1)
		l.beam.Texture, l.beam.TextureMode = Kit.T.ray, Enum.TextureMode.Static
		l.beam.TextureLength, l.beam.TextureSpeed = 2.5 + i * 0.5, 3 + i * 0.7
		l.beam.Transparency = NumberSequence.new(0.15)
		table.insert(lines, l)
	end
	return {
		step = function(from: Vector3, to: Vector3, wide: number, t: number)
			anchor.CFrame = CFrame.new(from)
			local way = to - from
			local ahead = if way.Magnitude > 1e-3 then way.Unit else Vector3.yAxis
			local frame =
				CFrame.lookAlong(from, ahead, if math.abs(ahead.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
			for i, l in lines do
				local turn = i / #lines * math.pi * 2 + t * 1.8
				local out = frame.XVector * math.cos(turn) + frame.YVector * math.sin(turn)
				l.from.WorldCFrame = CFrame.fromMatrix(
					from + out * 0.3,
					(ahead * 0.5 + out).Unit,
					frame:VectorToWorldSpace(-Vector3.zAxis)
				)
				l.to.WorldCFrame =
					CFrame.fromMatrix(to, (ahead - out * 0.8).Unit, frame:VectorToWorldSpace(-Vector3.zAxis))
				local bow = way.Magnitude * (0.35 + 0.12 * math.sin(t * 3 + i * 2))
				l.beam.CurveSize0, l.beam.CurveSize1 = bow, bow
				local beat = 1 + 0.6 * math.max(math.sin(t * math.pi * 4 - i * 0.8), 0)
				l.beam.Width0, l.beam.Width1 = wide * beat, wide * 0.45 * beat
			end
		end,
		drop = function()
			anchor:Destroy()
		end,
	}
end

-- The wisp -------------------------------------------------------------------------------------------------------------

local WISP: Kit.Spec = { -- its cloth: pale smoke that thins out behind it
	texture = asset(13013256540),
	grid = G4,
	size = { 1.1, 1.35, 0.5 },
	life = { 0.35, 0.6 },
	speed = { 0, 0.8 },
	spread = 180,
	rot = { 0, 360 },
	rotSpeed = { -90, 90 },
	emission = 0.75,
	brightness = 1.7,
	shades = { 0.55, 0, -0.5 },
	alpha = { 0.55, 0.62, 1 },
}
SoulKit.WISP = WISP
local HEART: Kit.Spec = { -- the dark place where a face would be
	texture = Kit.T.dot,
	size = { 0.62, 0.4 },
	life = { 0.06, 0.1 },
	speed = { 0, 0 },
	emission = 0,
	brightness = 1,
	tint = INK,
	shades = { 0, 0 },
	alpha = { 0.35, 0.7 },
	zOffset = 0.3,
}

-- A spirit of smoke along `path` (0..1 over `seconds`): a pale shroud round a dark heart, and three thin tails that curl.
-- `done` runs where it ends.
function SoulKit.wisp(color: Color3, size: number, seconds: number, path: (number) -> Vector3, done: ((Vector3) -> ())?)
	local at = path(0)
	local cloth = Kit.stream(WISP, CFrame.new(at), color, size, 46)
	local heart = Kit.stream(HEART, CFrame.new(at), INK, size, 40)
	local tails: { Part } = {}
	for i = 1, 3 do
		tails[i] = Kit.trail(at, if i == 2 then color:Lerp(GLOW, 0.4) else color, size * 0.22, 0.32 + 0.08 * i)
	end
	local t, last = 0, at
	local side, up = Vector3.xAxis, Vector3.yAxis
	local step: RBXScriptConnection
	step = RunService.PreRender:Connect(function(dt)
		t += dt
		local k = math.min(t / seconds, 1)
		at = path(k)
		local way = at - last
		last = at
		if way.Magnitude > 1e-3 then
			local across = way.Unit:Cross(Vector3.yAxis)
			if across.Magnitude > 0.05 then
				side = across.Unit
				up = side:Cross(way.Unit)
			end
		end
		cloth.attachment.WorldPosition = at
		heart.attachment.WorldPosition = at + up * 0.1 * size
		for i, tail in tails do
			local turn = t * (9 + i * 2) + i * 2.1
			tail.Position = at + (side * math.cos(turn) + up * math.sin(turn)) * 0.34 * size * (1 - k * 0.7)
		end
		if k >= 1 then
			step:Disconnect()
			Kit.finish(cloth)
			Kit.finish(heart)
			for _, tail in tails do
				Kit.dropTrail(tail)
			end
			if done then
				done(at)
			end
		end
	end)
end

return SoulKit
