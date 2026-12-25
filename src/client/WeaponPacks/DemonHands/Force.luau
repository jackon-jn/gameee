--!strict
-- What a demon fist does to the air, to a body and to the ground: the torn air behind it, claw marks where it lands,
-- black splinters, cracked ground and fangs of black stone.
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local ViewAngle = require(Client.ViewAngle)
local Souls = require(Client.WeaponFx.Souls)

local Stage = require(script.Parent.Stage)

local Force = {}

-- With this orientation a negative `stretch` lies along the way a particle flies, a positive one lies across it.
local ALONG = Enum.ParticleOrientation.VelocityParallel
local INK = Color3.fromRGB(20, 18, 31)
local PALE = Color3.fromRGB(255, 196, 170)
local BREATH = Color3.fromRGB(150, 24, 44)
local TORN = Color3.fromRGB(150, 16, 36)
local rng = Random.new()

local STAR: Kit.Spec = { -- the one flash of the heaviest blows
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
	brightness = 1.8,
	shades = { 0.12, -0.1 },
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
	stretch = -0.6,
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

local RIP: Kit.Spec = { -- torn air: a dark streak, thin at both ends
	texture = Kit.T.dot,
	size = { 0.5, 1.15, 0.7 },
	life = { 0.09, 0.15 },
	speed = { 3, 7 },
	spread = 4,
	stretch = -2.2,
	orient = ALONG,
	emission = 0.2,
	brightness = 1.1,
	shades = { 0, -0.35 },
	alpha = { 0.15, 0.1, 1 },
}
local BACKWASH = table.clone(RIP)
BACKWASH.speed, BACKWASH.spread, BACKWASH.drag, BACKWASH.life = { 16, 30 }, 78, 5, { 0.1, 0.17 }
local BACKFLAT = table.clone(BACKWASH) -- the same, low over the ground
BACKFLAT.spread = 9
local CLAW: Kit.Spec = { -- one mark of a claw, drawn from one end to the other
	texture = Kit.T.dot,
	size = { 0.5, 1.7, 1.5 },
	life = { 0.17, 0.19 },
	speed = { 8, 8 },
	spread = 0,
	drag = 9,
	stretch = -2.3,
	orient = ALONG,
	emission = 0.7,
	brightness = 1.8,
	shades = { 0, -0.2 },
	alpha = { 0, 0, 1 },
	zOffset = 6, -- seen from behind the wielder a blow is hidden by their own back, so it is drawn before them
}
local CORE = table.clone(CLAW) -- the light in the middle of it
CORE.size, CORE.stretch, CORE.zOffset = { 0.3, 1.1, 0.8 }, -2.7, 6.3
CORE.emission, CORE.brightness, CORE.shades, CORE.alpha = 1, 2, { 0.1 }, { 0, 0.1, 1 }

local LINES_OVER = table.clone(LINES)
LINES_OVER.zOffset = 6

-- In the middle of the view, where nothing may hide the enemy from the wielder's own eyes.
local function central(at: Vector3): boolean
	local eye = workspace.CurrentCamera.CFrame
	local to = at - eye.Position
	return to.Magnitude < 0.1 or eye.LookVector:Dot(to.Unit) > 0.86
end

export type Follow = () -> CFrame?

-- The air a fist tears on its way: for `seconds` short dark streaks stay behind along the path of `frame` (a wrist).
-- Before the wielder's own eyes only at the edges of the view.
function Force.gust(frame: Follow, size: number, seconds: number, many: number)
	local due, last = 0, nil :: Vector3?
	Stage.run(seconds, function(t)
		local now = frame()
		if not now or t < due then
			return
		end
		due = t + 0.018
		local at = now.Position
		local way = if last then at - last else Vector3.zero
		last = at
		if way.Magnitude < 0.25 * size then
			return -- it hardly moves
		end
		-- seen from the end a streak would keep its full length and point anywhere: the more it flies away, the smaller
		local look = workspace.CurrentCamera.CFrame.LookVector
		local shown = math.sqrt(math.max(1 - look:Dot(way.Unit) ^ 2, 0))
		if shown < 0.35 then
			return
		end
		for _ = 1, math.ceil(many) do
			local a = rng:NextNumber(0, math.pi * 2)
			local spot = Kit.facing(at - way * rng:NextNumber(0, 1), way)
				* CFrame.new(math.cos(a) * 0.8 * size, 0, math.sin(a) * 0.8 * size)
			if not (ViewAngle.first() and central(spot.Position)) then
				Kit.burst(RIP, spot, TORN, math.min(size, 1.3) * shown, 1)
			end
		end
	end)
end

-- The air thrown back from `at`, in a wide cone round `way`.
function Force.crown(at: Vector3, way: Vector3, size: number)
	Kit.burst(BACKWASH, Kit.facing(at, way), TORN, size, 8)
end

-- Three claw marks torn across what was struck. `turn`: degrees from upright, as the camera sees it.
function Force.claw(at: Vector3, size: number, turn: number)
	local eye = workspace.CurrentCamera.CFrame
	local a = math.rad(turn)
	local along = eye.RightVector * math.sin(a) + eye.UpVector * math.cos(a)
	local across = eye.RightVector * math.cos(a) - eye.UpVector * math.sin(a)
	for i = -1, 1 do
		local long = size * (1 - 0.22 * math.abs(i))
		local spot = Kit.facing(at + across * i * 0.62 * size - along * (0.7 + 0.25 * i) * size, along)
		Kit.burst(CLAW, spot, Stage.GLOW, long, 1)
		Kit.burst(CORE, spot, PALE, long, 1)
	end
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

-- Where a fist met something. `turn` is the lean of the claw marks.
-- `mark`: where the claw marks are torn, beside `at`, so that the wielder does not stand before them.
function Force.contact(at: Vector3, way: Vector3, size: number, scale: number, turn: number, mark: Vector3)
	local out = Kit.facing(at, way)
	Force.claw(at + mark, size, turn)
	Force.crown(at, way, size)
	Kit.burst(if size < 1.5 then LINES_OVER else LINES, out, Stage.GLOW, size, math.ceil(7 * scale))
	Kit.burst(EMBERS, out, Stage.EMBER, size, math.ceil(7 * scale))
	Force.shards(at, way + Vector3.new(0, 0.5, 0), 4 * scale, 26, size)
end

function Force.star(at: Vector3, size: number)
	Kit.burst(STAR, CFrame.new(at), PALE, size, 1)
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
		piece.part.CFrame = Stage.at(piece, frame * CFrame.new(0, -2.8 * size * (1 - up + down), 0), grown)
	end, function()
		Stage.give(piece)
	end)
end

-- A heavy blow on the ground: cracks, and dust and torn air driven outwards along it.
function Force.ground(at: Vector3, size: number, scale: number, life: number)
	local floor = Force.crack(at, 7 * size, life)
	local ground = if floor then floor.position else at
	Kit.burst(LINES, CFrame.new(ground), Stage.GLOW, size, math.ceil(10 * scale))
	Kit.burst(EMBERS, CFrame.new(ground), Stage.EMBER, size, math.ceil(14 * scale))
	local turns = math.ceil(8 * math.max(scale, 0.5))
	for i = 1, turns do
		local a = i / turns * math.pi * 2
		local way = Vector3.new(math.cos(a), 0.12, math.sin(a))
		Kit.burst(PUFF, Kit.facing(ground + way * size + Vector3.new(0, 0.5, 0), way), BREATH, size * 0.6, 1)
		Kit.burst(BACKFLAT, Kit.facing(ground + way * size + Vector3.new(0, 0.3, 0), way), TORN, size, 1)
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
