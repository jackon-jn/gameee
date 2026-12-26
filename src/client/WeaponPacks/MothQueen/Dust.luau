--!strict
-- Wing dust: what everything of the Moth Queen comes apart into, and what stays on an enemy who was hit. A coat of it
-- grows with every hit, and moths come to circle it.
local DebrisService = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Stage = require(script.Parent.Stage)

local Dust = {}

local GLOW = Stage.GLOW
local FLASH = Color3.fromRGB(214, 205, 255)
local G4 = Enum.ParticleFlipbookLayout.Grid4x4
local ALONG = Enum.ParticleOrientation.VelocityParallel

local SCALES = "rbxassetid://95390063073671" -- sixteen scales of a wing on one sheet (art/mothqueen/paint.py)
local COATED = "rbxassetid://120350295274589" -- a tile of scales, lying one over the other

local SCALE: Kit.Spec = { -- one scale of a wing: it turns, glitters and sinks
	texture = SCALES,
	grid = G4,
	flipbook = false,
	size = { 0.1, 0.42, 0.34, 0 },
	life = { 0.45, 1.05 },
	speed = { 2, 9 },
	spread = 180,
	accel = Vector3.new(0, -4.5, 0),
	drag = 3.5,
	rot = { 0, 360 },
	rotSpeed = { -260, 260 },
	emission = 0.45,
	brightness = 1.45,
	shades = { 0.1, -0.1, -0.35 },
	alpha = { 0, 0, 0.1, 1 },
}
local FALL: Kit.Spec = { -- the same, let go by a wing or a blade
	texture = SCALES,
	grid = G4,
	flipbook = false,
	size = { 0, 0.24, 0.2, 0 },
	life = { 0.6, 1.2 },
	speed = { 0.2, 0.9 },
	spread = 180,
	accel = Vector3.new(0, -1.8, 0),
	drag = 1.5,
	rot = { 0, 360 },
	rotSpeed = { -140, 140 },
	emission = 0.45,
	brightness = 1.8,
	shades = { 0.15, -0.15 },
	alpha = { 0, 0, 0.2, 1 },
}
local COAT: Kit.Spec = { -- coming loose from a coated body
	texture = SCALES,
	grid = G4,
	flipbook = false,
	size = { 0, 0.42, 0.36, 0 },
	life = { 0.5, 1 },
	speed = { 0.1, 0.8 },
	spread = 60,
	accel = Vector3.new(0, -1.2, 0),
	rot = { 0, 360 },
	rotSpeed = { -90, 90 },
	emission = 0.45,
	brightness = 1.5,
	shades = { 0.1, -0.1, -0.2 },
	alpha = { 0, 0, 0.1, 1 },
	zOffset = 0.3,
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

-- Kit turns the pages of a sheet over a particle's life; a scale keeps the page it began with. Dust is matter: it takes
-- some of the light of the place.
local function settle(emitter: ParticleEmitter)
	emitter.FlipbookFramerate = NumberRange.new(0)
	emitter.LightInfluence = 0.4
end

local NEAR, CLEAR, LEAST = 2, 12, 0.3 -- studs from the eye: scales thrown nearer are smaller, so none fills the screen

-- Throws `amount` scales; `slow` and `fast` in studs a second (else as in `spec`).
local function throw(spec: Kit.Spec, frame: CFrame, scale: number, amount: number, slow: number?, fast: number?)
	local away = (frame.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
	local small = math.clamp((away - NEAR) / (CLEAR - NEAR), LEAST, 1)
	local unit = Kit.stream(spec, frame, GLOW, scale * small, 0)
	unit.carry = 0
	settle(unit.emitter)
	if slow and fast then
		unit.emitter.Speed = NumberRange.new(slow, fast)
	end
	unit.emitter:Emit(amount)
	Kit.finish(unit)
end

-- The dust a wing or a blade loses all the time.
function Dust.trickle(): ParticleEmitter
	local emitter = Kit.emitter(FALL, GLOW, 1)
	settle(emitter)
	return emitter
end

-- A puff the size of a moth.
function Dust.puff(at: Vector3, scale: number)
	throw(SCALE, CFrame.new(at), 0.8 * scale, 5)
end

-- `amount` scales thrown from `at` along `way` (its length: studs a second).
function Dust.spill(at: Vector3, way: Vector3, amount: number, spread: number?)
	if way.Magnitude < 0.1 then
		throw(SCALE, CFrame.new(at), 1, amount)
		return
	end
	local spec = SCALE
	if spread then
		spec = table.clone(SCALE)
		spec.spread = spread
	end
	throw(spec, Kit.facing(at, way.Unit), 1, amount, way.Magnitude * 0.35, way.Magnitude)
end

function Dust.haze(at: Vector3, scale: number, amount: number)
	Kit.burst(HAZE, CFrame.new(at), GLOW, scale, amount)
end

-- A burst that throws `amount` scales out of a ball around `at` and lets them sink.
function Dust.burst(at: Vector3, speed: number, amount: number, scale: number)
	throw(SCALE, CFrame.new(at), 1.2, amount, speed * 0.2, speed)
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
	light.FillTransparency = if strong then 0.35 else 0.5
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

-- The coat on a body ---------------------------------------------------------------------------------------------------

type Coat = { level: number, fresh: number, emitters: { ParticleEmitter }, sheets: { Texture } }

local coats: { [Model]: Coat } = {}
local MOST = 6
local TILE = 2 -- studs
local SHEEN = Color3.fromRGB(205, 200, 255)
local rng = Random.new()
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
	local made: Coat = { level = more, fresh = os.clock(), emitters = {}, sheets = {} }
	coats[target] = made
	for _, part in Dust.partsOf(target, 6) do
		local emitter = Kit.emitter(COAT, GLOW, 1)
		emitter.Shape = Enum.ParticleEmitterShape.Box
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emitter.Rate, emitter.Enabled = 0, true
		settle(emitter)
		emitter.Parent = part
		table.insert(made.emitters, emitter)
		for _, face in Enum.NormalId:GetEnumItems() do -- the scales that stick to the skin
			local sheet = Instance.new("Texture")
			sheet.Texture = COATED
			sheet.Face = face
			sheet.StudsPerTileU, sheet.StudsPerTileV = TILE, TILE
			sheet.OffsetStudsU = rng:NextNumber(0, TILE)
			sheet.Color3 = SHEEN
			sheet.ZIndex = 3
			sheet.Transparency = 1
			sheet.Parent = part
			table.insert(made.sheets, sheet)
		end
	end
	task.spawn(function()
		local seen = 0 -- the coat thickens and thins softly
		while target.Parent and made.level > 0 do
			for _, emitter in made.emitters do
				emitter.Rate = made.level * 2.2 * math.max(scale, 0.5)
			end
			seen += (made.level / MOST - seen) * 0.5
			for _, sheet in made.sheets do
				sheet.Transparency = 1 - 0.8 * seen
			end
			local dt = task.wait(0.05)
			if os.clock() - made.fresh > 0.9 then
				made.level -= dt * MOST / STAYS
			end
		end
		coats[target] = nil
		for _, sheet in made.sheets do
			sheet:Destroy()
		end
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
