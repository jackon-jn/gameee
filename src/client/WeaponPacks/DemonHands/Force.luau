--!strict
-- What a demon fist does to the air, to a body and to the ground: the wind behind it, a crown of pressure where it
-- lands, black splinters, cracked ground and fangs of black stone.
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Stage = require(script.Parent.Stage)

local Force = {}

local ALONG = Enum.ParticleOrientation.VelocityParallel
local INK = Color3.fromRGB(20, 18, 31)
local PALE = Color3.fromRGB(255, 196, 170)
local BREATH = Color3.fromRGB(150, 24, 44)
local rng = Random.new()

local STAR: Kit.Spec = { -- the moment of contact
	texture = "rbxassetid://13711999895",
	size = { 1.2, 4.4, 0 },
	life = { 0.12, 0.16 },
	speed = { 0, 0 },
	spread = 0,
	rot = { 10, 80 },
	emission = 1,
	brightness = 2,
	shades = { 0.55, 0.1 },
	alpha = { 0, 0, 0.3 },
	zOffset = 2,
}
local LINES: Kit.Spec = { -- streaks thrown out by a blow
	texture = "rbxassetid://15287960804",
	size = { 1.1, 0.7, 0 },
	life = { 0.14, 0.3 },
	speed = { 26, 60 },
	spread = 42,
	drag = 4,
	orient = ALONG,
	emission = 1,
	brightness = 2.4,
	shades = { 0.4, 0 },
	alpha = { 0, 0.1, 1 },
}
local EMBERS: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.2, 0.16, 0 },
	life = { 0.35, 0.8 },
	speed = { 8, 26 },
	spread = 70,
	accel = Vector3.new(0, -14, 0),
	drag = 2.5,
	stretch = 0.6,
	orient = ALONG,
	emission = 1,
	brightness = 2.6,
	alpha = { 0, 0, 1 },
}
local PUFF: Kit.Spec = { -- the demon's breath, pushed along the ground
	texture = "rbxasset://textures/particles/smoke_main.dds",
	size = { 1.2, 3.2, 4.2 },
	life = { 0.3, 0.6 },
	speed = { 14, 26 },
	spread = 16,
	drag = 5,
	rot = { 0, 360 },
	emission = 0.5,
	alpha = { 0.6, 0.75, 1 },
}

-- Seen from behind the wielder a blow is hidden by their own back, so its light is drawn before them.
local OVER = 6
local STAR_OVER, LINES_OVER = table.clone(STAR), table.clone(LINES)
STAR_OVER.zOffset, LINES_OVER.zOffset = OVER, OVER

local function over(at: Vector3, size: number, spec: Kit.Spec, ahead: Kit.Spec): Kit.Spec
	return if size < 1.5 and (at - workspace.CurrentCamera.CFrame.Position).Magnitude > OVER * 1.7 then ahead else spec
end

export type Follow = () -> CFrame?

-- The wind a fist drags behind it: follows `frame` (a wrist) for `seconds`, then lets go and thins out.
function Force.gust(frame: Follow, size: number, seconds: number, long: number)
	local piece = Stage.take("Gust")
	if not piece then
		return
	end
	local last = frame() or CFrame.new(0, -50, 0)
	local fade = 0.1
	Stage.run(seconds + fade, function(t)
		if t < seconds then
			last = frame() or last
		end
		local leave = Stage.ease(t, seconds * 0.6, seconds + fade)
		local wide = size * (0.85 + 0.35 * leave)
		piece.part.CFrame =
			Stage.stretch(piece, last, Vector3.new(wide, size * long * (0.5 + 0.7 * Stage.ease(t, 0, seconds)), wide))
		piece.part.Transparency = 1 - 0.4 * (1 - leave) * Stage.clear(last.Position)
	end, function()
		Stage.give(piece)
	end)
end

-- A crown of pressure at `at` that opens round `way`.
function Force.crown(at: Vector3, way: Vector3, size: number, life: number)
	local piece = Stage.take("Wave")
	if not piece then
		return
	end
	local frame = Kit.facing(at, way) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	local far = (at - workspace.CurrentCamera.CFrame.Position).Magnitude / size
	local most = 0.38 * math.clamp((far - 0.8) / 1.6, 0, 1) -- one that would fill the view is hardly there
	Stage.run(life, function(t)
		local u = t / life
		local open = 1 - (1 - u) ^ 3
		local wide = size * (0.35 + 0.75 * open)
		piece.part.CFrame = Stage.stretch(piece, frame, Vector3.new(wide, size * (1.5 - 1.25 * u), wide))
		piece.part.Transparency = 1 - most * (1 - u) ^ 1.3
	end, function()
		Stage.give(piece)
	end)
end

-- Splinters of black stone that fly along `way` and fall.
function Force.shards(at: Vector3, way: Vector3, amount: number, speed: number, size: number)
	local list = {}
	for _ = 1, math.ceil(amount) do
		local piece = Stage.take("Shard")
		if piece then
			local out = (way.Unit + rng:NextUnitVector() * 0.75).Unit * speed * rng:NextNumber(0.5, 1.1)
			table.insert(list, {
				piece = piece,
				out = out,
				turn = CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
				spin = rng:NextNumber(4, 14),
				size = size * rng:NextNumber(0.5, 1.25),
			})
		end
	end
	Stage.run(0.75, function(t)
		local fall = Vector3.new(0, -34 * t * t, 0)
		local small = 1 - Stage.ease(t, 0.35, 0.75)
		for _, one in list do
			local place = at + one.out * (1 - math.exp(-2.4 * t)) / 2.4 + fall
			local frame = CFrame.new(place) * one.turn * CFrame.Angles(one.spin * t, 0, 0)
			one.piece.part.CFrame = Stage.at(one.piece, frame, one.size * small)
			one.piece.part.Transparency = 1
				- math.clamp((place - workspace.CurrentCamera.CFrame.Position).Magnitude / 4 - 1.25, 0, 1)
		end
	end, function()
		for _, one in list do
			Stage.give(one.piece)
		end
	end)
end

-- Where a fist met something. `side` is away from the camera's line so the star is not hidden by the wielder.
function Force.contact(at: Vector3, way: Vector3, size: number, scale: number)
	Force.crown(at, way, size, 0.25)
	Force.star(at, size * 1.2)
	Kit.burst(over(at, size, LINES, LINES_OVER), Kit.facing(at, way), Stage.GLOW, size, math.ceil(9 * scale))
	Kit.burst(EMBERS, Kit.facing(at, way), Stage.EMBER, size, math.ceil(7 * scale))
	Force.shards(at, way + Vector3.new(0, 0.5, 0), 4 * scale, 26, size)
end

function Force.star(at: Vector3, size: number)
	Kit.burst(over(at, size, STAR, STAR_OVER), CFrame.new(at), PALE, size, 1)
end

function Force.embers(at: Vector3, way: Vector3, amount: number, size: number)
	Kit.burst(EMBERS, Kit.facing(at, way), Stage.EMBER, size, math.ceil(amount))
end

function Force.crack(at: Vector3, size: number, life: number)
	local floor = Kit.floor(at)
	if floor then
		Kit.mark(floor, Kit.T.crack, size, life, INK, 0.1)
	end
	return floor
end

-- Fangs of black stone burst out of the ground, stand for `life` seconds and sink.
function Force.fangs(at: Vector3, turn: number, size: number, life: number)
	local piece = Stage.take("Fangs")
	if not piece then
		return
	end
	local ground = Kit.ground(at)
	local frame = CFrame.new(ground) * CFrame.Angles(0, turn, 0)
	Stage.run(life, function(t)
		local up = 1 - (1 - math.clamp(t / 0.09, 0, 1)) ^ 3
		local down = Stage.ease(t, life - 0.35, life)
		local grown = size * (0.55 + 0.45 * up)
		piece.part.CFrame = Stage.at(piece, frame * CFrame.new(0, -2.4 * size * (1 - up + down), 0), grown)
		piece.part.Transparency = down * down
	end, function()
		Stage.give(piece)
	end)
end

-- A heavy blow on the ground: cracks, a crown lying flat and a ring of pushed air.
function Force.ground(at: Vector3, size: number, scale: number, life: number)
	local floor = Force.crack(at, 7 * size, life)
	local ground = if floor then floor.position else at
	Force.crown(ground + Vector3.new(0, 0.35, 0), Vector3.yAxis, 1.25 * size, 0.28)
	Kit.burst(LINES, CFrame.new(ground), Stage.GLOW, size, math.ceil(10 * scale))
	Kit.burst(EMBERS, CFrame.new(ground), Stage.EMBER, size, math.ceil(14 * scale))
	local turns = math.ceil(10 * math.max(scale, 0.5))
	for i = 1, turns do
		local a = i / turns * math.pi * 2
		local way = Vector3.new(math.cos(a), 0.12, math.sin(a))
		Kit.burst(PUFF, Kit.facing(ground + way * size + Vector3.new(0, 0.5, 0), way), BREATH, size * 0.6, 1)
	end
end

-- The middle and the size of what is really seen of a target (the body of a creature is drawn apart from its root).
function Force.box(target: Model): (Vector3, Vector3)
	local frame, size = Souls.bodyOf(target):GetBoundingBox()
	return frame.Position, size
end

local lit: { [Model]: Highlight } = {}

-- The struck body lights up red for a blink.
function Force.flash(target: Model, seconds: number)
	local body = Souls.bodyOf(target)
	local old = lit[body]
	if old then
		old:Destroy()
	end
	local light = Instance.new("Highlight")
	light.FillColor, light.OutlineColor = Stage.GLOW, Stage.EMBER
	light.FillTransparency, light.OutlineTransparency = 0.45, 0.4
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee, light.Parent = body, Kit.folder()
	lit[body] = light
	TweenService:Create(light, TweenInfo.new(seconds), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	task.delay(seconds, function()
		if lit[body] == light then
			lit[body] = nil
		end
		light:Destroy()
	end)
end

return Force
