--!strict
-- Broken glass: what everything of the Glass Rose comes apart into. Large shards are real pieces that fly, turn and fall;
-- the small ones are particles, each a facet of its own. Also the marks of a hit.
local DebrisService = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local ViewAngle = require(Client.ViewAngle)
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Stage = require(script.Parent.Stage)

local Glass = {}

local GLOW = Stage.GLOW
local LAMP = Color3.fromRGB(214, 140, 255)
local FLASH = Color3.fromRGB(255, 150, 178)
local G4 = Enum.ParticleFlipbookLayout.Grid4x4
local ALONG = Enum.ParticleOrientation.VelocityParallel
local rng = Random.new()

local SPLINTERS = "rbxassetid://132471122739360" -- sixteen splinters on one sheet (art/glassrose/splinters.py)

local SPLINTER: Kit.Spec = { -- thrown out of a break: it turns, glitters and falls
	texture = SPLINTERS,
	grid = G4,
	flipbook = false,
	size = { 0.5, 0.42, 0.3, 0 },
	life = { 0.35, 0.85 },
	speed = { 4, 14 },
	spread = 180,
	accel = Vector3.new(0, -26, 0),
	drag = 2.2,
	rot = { 0, 360 },
	rotSpeed = { -420, 420 },
	emission = 0.35,
	brightness = 1.6,
	shades = { 0.45, 0, -0.45 },
	alpha = { 0, 0, 0.1, 0.6 },
}
local NEEDLE: Kit.Spec = { -- long ones along a blow
	texture = SPLINTERS,
	grid = G4,
	flipbook = false,
	size = { 0.62, 0.5, 0 },
	life = { 0.2, 0.42 },
	speed = { 24, 50 },
	spread = 30,
	drag = 5,
	orient = ALONG,
	stretch = 0.7,
	emission = 0.7,
	brightness = 2.2,
	shades = { 0.6, 0.1, -0.2 },
	alpha = { 0, 0, 0.5 },
}
local LOOSE: Kit.Spec = { -- lifting off an edge: they hang and slowly turn
	texture = SPLINTERS,
	grid = G4,
	flipbook = false,
	size = { 0, 0.2, 0.16, 0 },
	life = { 0.7, 1.4 },
	speed = { 0.2, 0.7 },
	spread = 180,
	accel = Vector3.new(0, 0.9, 0),
	drag = 1,
	rot = { 0, 360 },
	rotSpeed = { -90, 90 },
	emission = 0.4,
	brightness = 1.8,
	shades = { 0.5, 0.05, -0.2 },
	alpha = { 0, 0, 0.1, 0.4 },
}
local GLINT: Kit.Spec = { -- the light in it
	texture = "rbxassetid://13711999895",
	size = { 0, 0.6, 0.3, 0 },
	life = { 0.2, 0.5 },
	speed = { 3, 12 },
	spread = 180,
	drag = 3,
	accel = Vector3.new(0, -10, 0),
	emission = 1,
	brightness = 1.8,
	shades = { 0.7, 0.2 },
	alpha = { 0, 0, 0.3 },
}
local STAR: Kit.Spec = { -- the moment of a hit
	texture = "rbxassetid://13711999895",
	size = { 0.8, 3.6, 0 },
	life = { 0.15, 0.19 },
	speed = { 0, 0 },
	spread = 0,
	rot = { 0, 45 },
	emission = 1,
	brightness = 1.8,
	shades = { 0.5, 0 },
	alpha = { 0, 0, 0.3 },
	zOffset = 2,
}
local POINT: Kit.Spec = { -- and its hot middle
	texture = Kit.T.dot,
	size = { 0.8, 0.45, 0 },
	life = { 0.09, 0.12 },
	speed = { 0, 0 },
	spread = 0,
	emission = 1,
	brightness = 2.2,
	shades = { 0.8 },
	alpha = { 0, 0, 0.3 },
	zOffset = 2.2,
}

local STAR_HERE, POINT_HERE = table.clone(STAR), table.clone(POINT) -- for the wielder's own eyes
STAR_HERE.zOffset, POINT_HERE.zOffset = 0, 0

-- Kit turns the pages of a sheet over a particle's life; a splinter keeps the page it began with. Glass is matter: it
-- takes some of the light of the place.
local function settle(emitter: ParticleEmitter)
	emitter.FlipbookFramerate = NumberRange.new(0)
	emitter.LightInfluence = 0.3
end

local NEAR, CLEAR, LEAST = 2, 11, 0.3 -- studs from the eye: nearer ones are smaller, so none fills the screen

local function throw(
	spec: Kit.Spec,
	frame: CFrame,
	scale: number,
	amount: number,
	slow: number?,
	fast: number?,
	color: Color3?
)
	local away = (frame.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
	local small = math.clamp((away - NEAR) / (CLEAR - NEAR), LEAST, 1)
	local unit = Kit.stream(spec, frame, color or GLOW, scale * small, 0)
	unit.carry = 0
	settle(unit.emitter)
	if slow and fast then
		unit.emitter.Speed = NumberRange.new(slow, fast)
	end
	unit.emitter:Emit(math.max(math.ceil(amount), 1))
	Kit.finish(unit)
end

-- What an edge loses all the time.
function Glass.trickle(): ParticleEmitter
	local emitter = Kit.emitter(LOOSE, GLOW, 1)
	settle(emitter)
	return emitter
end

-- `amount` splinters thrown from `at` along `way` (its length: studs a second), or all round without one.
function Glass.spill(at: Vector3, way: Vector3?, amount: number, spread: number?, color: Color3?)
	if not way or way.Magnitude < 0.1 then
		throw(SPLINTER, CFrame.new(at), 1, amount, nil, nil, color)
		return
	end
	local spec = SPLINTER
	if spread then
		spec = table.clone(SPLINTER)
		spec.spread = spread
	end
	throw(spec, Kit.facing(at, way.Unit), 1, amount, way.Magnitude * 0.3, way.Magnitude, color)
end

function Glass.needles(at: Vector3, way: Vector3, amount: number, scale: number)
	throw(NEEDLE, Kit.facing(at, way), scale, amount)
end

function Glass.glints(at: Vector3, speed: number, amount: number)
	Kit.shoot(GLINT, CFrame.new(at), GLOW, math.max(math.ceil(amount), 1), speed * 0.2, speed)
end

-- From his own eyes a star stands where it is, only a little nearer: Kit draws it nearer by ZOffset times its size,
-- which would be behind the eye. There it also never takes more than about half the height of the view.
function Glass.star(at: Vector3, scale: number)
	if ViewAngle.first() then
		local way = workspace.CurrentCamera.CFrame.Position - at
		local away = way.Magnitude
		at += way * 0.12
		scale = math.min(scale * math.clamp(away / 8, 0.2, 1), away * 0.24)
		Kit.burst(STAR_HERE, CFrame.new(at), GLOW, scale, 1)
		Kit.burst(POINT_HERE, CFrame.new(at), GLOW, scale, 1)
		return
	end
	Kit.burst(STAR, CFrame.new(at), GLOW, scale, 1)
	Kit.burst(POINT, CFrame.new(at), GLOW, scale, 1)
end

-- Light on what stands near. A strong one paints the grass brown and shows where it ends, so there is little of it: it
-- leans to violet, which green ground takes better than pink.
function Glass.light(at: Vector3, range: number)
	local clock = Lighting.ClockTime
	local dark = if clock < 6 or clock > 18 then 0.42 else 0.12
	Kit.flash(at, Color3.new():Lerp(LAMP, dark), range * 1.5)
end

-- The body of `target` lights up in one flat colour for a blink.
function Glass.flash(target: Model, strong: boolean)
	local light = Instance.new("Highlight")
	light.Name = "RoseFlash"
	light.FillColor = FLASH
	light.FillTransparency = if strong then 0.3 else 0.45
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = Souls.bodyOf(target)
	light.Parent = Kit.folder()
	local life = if strong then 0.17 else 0.12
	TweenService:Create(light, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
	}):Play()
	DebrisService:AddItem(light, life + 0.05)
end

-- The middle and the size of what is seen for `target`.
function Glass.box(target: Model): (Vector3, Vector3)
	local frame, size = Souls.bodyOf(target):GetBoundingBox()
	return frame.Position, size
end

-- The largest visible part of what is seen for `target`.
function Glass.core(target: Model): BasePart?
	local best: BasePart? = nil
	for _, part in Souls.bodyOf(target):GetDescendants() do
		if
			part:IsA("BasePart")
			and part.Transparency < 0.95
			and (not best or part.Size.Magnitude > (best :: BasePart).Size.Magnitude)
		then
			best = part
		end
	end
	return best or target.PrimaryPart
end

-- How see-through a piece at `at` has to be so that it never fills the view: near the eye it is gone, not half there.
function Glass.veil(at: Vector3, wide: number?): number
	local away = (at - workspace.CurrentCamera.CFrame.Position).Magnitude - (wide or 0) * 0.6
	return if ViewAngle.first()
		then 1 - math.clamp((away - 0.7) / 1.6, 0, 1)
		else 1 - math.clamp((away - 4) / 2.5, 0, 1)
end

-- Shards that are real pieces ------------------------------------------------------------------------------------------

export type Flight = {
	size: number?, -- of a loose shard
	life: number?,
	fall: number?, -- studs a second, every second
	drag: number?,
	spin: number?, -- radians a second
	floor: number?, -- they lie there instead of falling through
}
type Shard = {
	piece: Stage.Piece,
	frame: CFrame,
	way: Vector3,
	axis: Vector3,
	spin: number,
	size: Vector3,
	age: number,
	life: number,
	fall: number,
	drag: number,
	floor: number,
}

local shards: { Shard } = {}
local MOST = 260
local link: RBXScriptConnection? = nil

local function fly(dt: number)
	for i = #shards, 1, -1 do
		local shard = shards[i]
		shard.age += dt
		local u = shard.age / shard.life
		if u >= 1 then
			Stage.give(shard.piece)
			shards[i] = shards[#shards]
			shards[#shards] = nil
			continue
		end
		shard.way = shard.way * math.exp(-shard.drag * dt) - Vector3.new(0, shard.fall * dt, 0)
		local at = shard.frame.Position + shard.way * dt
		if at.Y < shard.floor and shard.way.Y < 0 then -- one small bounce, then it lies there and glitters out
			at = Vector3.new(at.X, shard.floor, at.Z)
			shard.way = Vector3.new(shard.way.X * 0.35, -shard.way.Y * 0.22, shard.way.Z * 0.35)
			shard.spin *= 0.3
		end
		shard.frame = CFrame.new(at) * CFrame.fromAxisAngle(shard.axis, shard.spin * dt) * shard.frame.Rotation
		local part = shard.piece.part
		part.Size = shard.size * math.max(1 - math.clamp((u - 0.55) / 0.45, 0, 1) ^ 2, 0.02) -- smaller, never faded
		part.CFrame = shard.frame
		part.Transparency = Glass.veil(at, part.Size.Y)
	end
	if #shards == 0 and link then
		link:Disconnect()
		link = nil
	end
end

-- Lets go of a piece that is already in the world: from where and as large as it is now it flies on along `way`, but
-- never into the eye.
function Glass.release(piece: Stage.Piece, way: Vector3, flight: Flight)
	Stage.shine(piece, 1.8) -- broken glass in the air would else be dark lumps
	if #shards >= MOST then
		Stage.give(piece)
		return
	end
	local toEye = workspace.CurrentCamera.CFrame.Position - piece.part.Position
	local closing = if toEye.Magnitude > 0.1 then way:Dot(toEye.Unit) else 0
	if closing > 0 then
		way -= toEye.Unit * closing * 1.5
	end
	local spin = flight.spin or 9
	piece.size = -1 -- so that Stage sizes it again
	table.insert(shards, {
		piece = piece,
		frame = piece.part.CFrame,
		way = way,
		axis = rng:NextUnitVector(),
		spin = rng:NextNumber(0.5, 1.2) * spin,
		size = piece.part.Size,
		age = 0,
		life = flight.life or 0.6,
		fall = flight.fall or 40,
		drag = flight.drag or 1,
		floor = flight.floor or -math.huge,
	})
	if not link then
		link = RunService.PreRender:Connect(fly)
	end
end

-- A long pointed splinter at `at` that flies point first along `way`; every third one is clear glass.
function Glass.splinter(at: Vector3, way: Vector3, long: number, flight: Flight)
	local piece = Stage.take(if rng:NextInteger(1, 3) == 1 then "SplinterClear" else "Splinter")
	if piece then
		piece.part.CFrame = Stage.at(piece, Kit.facing(at, way.Unit) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), long)
		Glass.release(piece, way, flight)
	end
end

-- A loose shard at `at`, turned anyhow.
function Glass.shard(at: Vector3, way: Vector3, flight: Flight)
	Glass.splinter(at, way + rng:NextUnitVector() * way.Magnitude * 0.5, (flight.size or 1) * 1.3, flight)
end

return Glass
