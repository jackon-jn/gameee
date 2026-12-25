--!strict
-- The cuts of Zero Second. Frozen ones are cold, hard and do not move: moments of the blade left hanging behind it, the
-- crescent of a swing, a line through the one who was hit. When time moves on they land: hot for a blink, then they
-- break into dashes that fly along their own length.
local DebrisService = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Stage = require(script.Parent.Stage)

local Cut = {}

local rng = Random.new()
local WHITE = Color3.new(1, 1, 1)

-- Slivers of the moment: thrown out, they stop dead in the air and hang there.
local SLIVER: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.34, 0.3, 0 },
	life = { 0.3, 0.75 },
	speed = { 0, 0 },
	drag = 13,
	spread = 24,
	orient = Enum.ParticleOrientation.VelocityParallel,
	stretch = 2.2,
	alpha = { 0, 0, 0.3 },
	shades = { 0.55, 0, -0.2 },
	emission = 0.75,
	brightness = 2.4,
}
-- What flies off when a cut lands: nothing holds it back any more.
local DASH: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.27, 0.2, 0 },
	life = { 0.14, 0.32 },
	speed = { 0, 0 },
	drag = 3,
	spread = 12,
	orient = Enum.ParticleOrientation.VelocityParallel,
	stretch = 2.8,
	alpha = { 0, 0, 0.4 },
	shades = { 0.7, 0, -0.25 },
	emission = 0.8,
	brightness = 2.6,
}
local PUFF: Kit.Spec = {
	texture = "rbxasset://textures/particles/smoke_main.dds",
	size = { 0.7, 1.7, 2.3 },
	life = { 0.25, 0.5 },
	speed = { 2, 6 },
	drag = 4,
	alpha = { 0.55, 0.75, 1 },
	rot = { 0, 360 },
	tint = WHITE,
	emission = 0.2,
	brightness = 1,
}

-- Throws `amount` slivers from `at` along `way` (its length is their speed).
function Cut.slivers(at: Vector3, way: Vector3, amount: number, spread: number?)
	local spec = SLIVER
	if spread then
		spec = table.clone(SLIVER)
		spec.spread = spread
	end
	local speed = way.Magnitude
	Kit.shoot(spec, Kit.facing(at, way.Unit), Stage.GLOW, math.ceil(amount), speed * 0.25, speed)
end

function Cut.dashes(at: Vector3, way: Vector3, amount: number, spread: number?)
	local spec = DASH
	if spread then
		spec = table.clone(DASH)
		spec.spread = spread
	end
	local speed = way.Magnitude
	Kit.shoot(spec, Kit.facing(at, way.Unit), Stage.LANDED, math.ceil(amount), speed * 0.4, speed)
end

function Cut.puff(at: Vector3, amount: number, scale: number)
	Kit.burst(PUFF, CFrame.new(at), WHITE, scale, math.ceil(amount))
end

-- A four-pointed star for a blink, turned to the camera; `hot` for one that lands.
function Cut.star(at: Vector3, size: number, hot: boolean, calm: number?)
	local slow = calm or 1
	local piece = Stage.take(if hot then "Flare" else "Spark")
	if not piece then
		return
	end
	local tilt = rng:NextNumber(-0.4, 0.4)
	Stage.run(0.17 * slow, function(t)
		t /= slow
		local open = Stage.ease(t, -0.03, 0.04)
		local thin = 1 - Stage.ease(t, 0.05, 0.17)
		local eye = workspace.CurrentCamera.CFrame.Position
		local frame = CFrame.lookAt(at, eye) * CFrame.Angles(0, 0, tilt)
		-- small right before the eye, or it would fill the view
		local wide = size * math.clamp(((at - eye).Magnitude - 1.5) / 8, 0.05, 1)
		piece.part.CFrame = Stage.stretch(
			piece,
			frame,
			Vector3.new(wide * open * thin, wide * (0.7 + 0.5 * open) * thin ^ 0.5, wide * 0.3)
		)
	end, function()
		Stage.give(piece)
	end)
end

-- The body of `target` in one flat colour: hot for a blink, or cold for `seconds` while time stands still.
function Cut.flash(target: Model, seconds: number?, strong: boolean?)
	local light = Instance.new("Highlight")
	light.Name = "CutFlash"
	light.FillColor = if seconds then Stage.GLOW else Stage.LANDED
	light.FillTransparency = if seconds then 0.62 elseif strong then 0.3 else 0.5
	light.OutlineTransparency = 1
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = Souls.bodyOf(target)
	light.Parent = Kit.folder()
	local fade = 0.13
	TweenService
		:Create(light, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, seconds or 0), {
			FillTransparency = 1,
		})
		:Play()
	DebrisService:AddItem(light, (seconds or 0) + fade + 0.05)
end

-- Middle and size of a body. A person is measured by their root part: the box of the whole character would hold the weapon
-- in their hand too, and every cut would land beside them.
function Cut.box(target: Model): (Vector3, Vector3)
	local body = Souls.bodyOf(target)
	local root = body:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local tall = root.Size.Y * 2.5
		return root.Position - Vector3.yAxis * tall * 0.1, Vector3.new(tall * 0.8, tall, tall * 0.4)
	end
	local frame, size = body:GetBoundingBox()
	return frame.Position, size
end

-- The crescent -------------------------------------------------------------------------------------------------------

type Plane = { way: number, roll: number, pitch: number, radius: number, side: number, high: number }

-- For each stroke, seen from the wielder: `way` 1 runs right to left, `roll` lifts its right end, `pitch` shows its
-- face to a camera behind them. Read off the way the tip takes in the clips.
local PLANES: { { Plane } } = {
	{ { way = 1, roll = 34, pitch = 27, radius = 5.9, side = 0, high = -0.1 } },
	{ { way = -1, roll = 36, pitch = 28, radius = 6.1, side = 0, high = 0 } },
	{ { way = 1, roll = -6, pitch = 24, radius = 7, side = 0, high = -1.1 } },
	{
		{ way = -1, roll = -64, pitch = 30, radius = 6.4, side = 0.4, high = 0.3 },
		{ way = -1, roll = 30, pitch = 26, radius = 6.8, side = 1.4, high = -0.4 },
	},
	{ { way = 1, roll = 50, pitch = 28, radius = 7.4, side = 0.6, high = 0.2 } },
	{ { way = -1, roll = 16, pitch = 25, radius = 7.6, side = 0, high = -0.7 } },
}
local PARTS = 6
local STILL = 0.15 -- seconds a crescent hangs
local FOLLOWS = 0.05 -- seconds it still moves with the wielder

-- The way the last stroke of blow `step` crosses whoever it hits, in the world.
function Cut.across(root: BasePart, step: number): Vector3
	local list = PLANES[step] or PLANES[1]
	local plane = list[#list]
	return root.CFrame:VectorToWorldSpace((CFrame.Angles(0, 0, math.rad(plane.roll))).XVector * -plane.way)
end

-- The crescent of stroke `index` of blow `step`: it is there as fast as the blade passes, stands still in one piece, and
-- then breaks into six slivers that slide on along its own curve. `eyes`: seen from the wielder's own eyes, where it is
-- slimmer and further out. `grown`: larger against someone tall.
function Cut.arc(root: BasePart, step: number, index: number, rate: number, eyes: boolean, grown: number)
	local list = PLANES[step]
	local plane = list and list[index]
	if not plane then
		return
	end
	local whole: { Stage.Piece }, shards: { Stage.Piece } = {}, {}
	local function done()
		for i = 1, PARTS do
			Stage.give(whole[i])
			Stage.give(shards[i])
		end
	end
	for i = 1, PARTS do
		local solid, sliver = Stage.take(`Slash{i}`), Stage.take(`Shard{i}`)
		if not solid or not sliver then
			return -- the model is not loaded, so there is none of them
		end
		whole[i], shards[i] = solid, sliver
	end
	local radius = plane.radius * grown * (if eyes then 1.2 else 1)
	local flat = if eyes then 0.6 else 1
	local turned = CFrame.new(plane.side, plane.high, 0)
		* CFrame.Angles(0, 0, math.rad(plane.roll))
		* CFrame.Angles(math.rad(plane.pitch * flat), 0, 0)
	local ahead, along = -turned.ZVector, turned.XVector * plane.way
	local aim = CFrame.fromMatrix(turned.Position, along, ahead:Cross(along), ahead)
	local base = root.CFrame * aim
	local sweep = 0.075 / rate
	local free = sweep + STILL / rate
	local gone = free + 0.2 / rate
	local thrown = false
	Stage.run(gone, function(t)
		if t < FOLLOWS and root.Parent then
			base = root.CFrame * aim
		end
		local apart = math.clamp((t - free) / (gone - free), 0, 1)
		if apart > 0 and not thrown then
			thrown = true
			for i = 2, PARTS, 2 do
				local a = (i - 0.5) / PARTS * 2.6 - 1.3
				local out = Vector3.new(-math.sin(a), 0, math.cos(a)) -- from +X over +Z to -X
				local at = base * (out * radius * 0.93)
				Cut.slivers(at, base:VectorToWorldSpace(Vector3.new(-math.cos(a), 0, -math.sin(a))) * 26, 3)
			end
		end
		-- the part the blade is in now: a sliver, so that the front of the cut is always a point
		local front = math.min(math.floor(t / sweep * PARTS) + 1, PARTS + 1)
		for i = 1, PARTS do
			local solid, sliver = whole[i].part, shards[i].part
			solid.Transparency = if i < front and apart == 0 then 0 else 1
			sliver.Transparency = if i == front or apart > 0 then 0 else 1
			if apart == 0 then
				local size = Vector3.new(radius, radius * flat, radius)
				solid.CFrame = Stage.stretch(whole[i], base, size)
				sliver.CFrame = Stage.stretch(shards[i], base, size)
			else
				-- the front ones run furthest, and all thin out to nothing
				local thin = (1 - apart) ^ 1.4
				local slide = (1 - (1 - apart) ^ 2) * (0.05 + 0.06 * i)
				sliver.CFrame = Stage.stretch(
					shards[i],
					base * CFrame.Angles(0, -slide, 0),
					Vector3.new(radius, radius * flat * math.max(thin, 0.03), radius)
				)
				sliver.Size *= math.max(thin, 0.03)
			end
		end
	end, done)
end

-- Moments of the blade -----------------------------------------------------------------------------------------------

local FLAT = math.rad(48) -- how far from flat a moment of the blade may be seen

-- How much of a moment of the blade at `frame` may be seen, 0 to 1: beside the camera it would be a slab across the view.
function Cut.clear(frame: CFrame, size: number): number
	local eye = workspace.CurrentCamera.CFrame.Position
	local along = math.clamp(frame:PointToObjectSpace(eye).Y, 0, 6.2 * size)
	return math.clamp(((frame * Vector3.new(0, along, 0) - eye).Magnitude - 7) / 4, 0, 1)
end

-- One frozen moment of the blade: `life` seconds at `frame`, then it closes along its length.
function Cut.ghost(frame: CFrame, size: number, veil: number, life: number)
	local piece = Stage.take("Echo")
	if not piece then
		return
	end
	-- seen on its edge it would be a lumpy string: such a one turns a little of its flat side to the eye
	local eye = frame:PointToObjectSpace(workspace.CurrentCamera.CFrame.Position)
	local aside = (math.atan2(eye.X, eye.Z) + math.pi / 2) % math.pi - math.pi / 2
	frame *= CFrame.Angles(0, math.sign(aside) * math.max(math.abs(aside) - FLAT, 0), 0)
	piece.part.CFrame = Stage.at(piece, frame, size)
	Stage.run(life + 0.1, function(t)
		piece.part.Transparency = 1 - (1 - veil) * Cut.clear(frame, size)
		local shut = Stage.ease(t, life, life + 0.1)
		if shut > 0 then
			piece.part.CFrame = Stage.stretch(
				piece,
				frame * CFrame.new(0, 5 * size * shut, 0),
				Vector3.new(size * (1 - shut * 0.7), size * (1 - shut), size)
			)
		end
	end, function()
		Stage.give(piece)
	end)
end

-- Leaves moments of the blade in the air while `handle` goes through a stroke of `seconds`: one for each `every` radians.
function Cut.moments(handle: BasePart, seconds: number, every: number, linger: number, most: number)
	local last = handle.CFrame
	local count = 0
	Stage.run(seconds, function(t)
		if not handle.Parent then
			return
		end
		local now = handle.CFrame
		local turn = math.acos(math.clamp(last.YVector:Dot(now.YVector), -1, 1))
		local steps = math.min(math.floor(turn / every), 3)
		if steps < 1 then
			return
		end
		for i = 1, steps do
			if count < most then
				count += 1
				local there = last:Lerp(now, i / steps)
				-- the first ones let go first, so the fan closes after the blade
				if Cut.clear(there, 0.96) > 0 then
					Cut.ghost(there, 0.96, 0.34, linger + 0.02 * count - (seconds - t) * 0.2)
				end
			end
		end
		last = now
	end)
end

-- A long cut -----------------------------------------------------------------------------------------------------------

-- 1 for a cut far from the camera, down to 0.1 for one that runs right past it, so that none fills the view. One that
-- points at the camera is thinner too: seen along its length it would be a plank and not a cut.
function Cut.away(at: Vector3, way: Vector3, half: number): number
	local eye = workspace.CurrentCamera.CFrame.Position
	local nearest = at + way * math.clamp((eye - at):Dot(way), -half, half)
	local far = eye - at
	local pointed = if far.Magnitude > 0.1 then math.abs(far.Unit:Dot(way)) else 0
	return math.clamp(((nearest - eye).Magnitude - 0.8) / 10, 0.1, 1)
		* (1 - 0.65 * math.clamp((pointed - 0.35) / 0.45, 0, 1))
end

-- A cut that waits and lands: `length` studs along `way` (a unit vector), its middle at `middle()`. It shoots out, hangs
-- until `lands` seconds from now, turns hot and breaks into dashes.
function Cut.debt(middle: () -> Vector3, way: Vector3, length: number, width: number, lands: number, amount: number)
	local line = Stage.take("Line")
	if not line then
		return
	end
	local spin = rng:NextNumber(0, math.pi)
	local at = middle()
	local function place(piece: Stage.Piece, center: Vector3, long: number, wide: number)
		wide *= Cut.away(center, way, long * 0.5)
		piece.part.CFrame =
			Stage.stretch(piece, Kit.facing(center, way) * CFrame.Angles(0, spin, 0), Vector3.new(wide, long, wide * 2))
	end
	Stage.run(lands, function(t)
		at = middle()
		local out = Stage.ease(t, -0.02, 0.06)
		local wide = width * (1 + 1.6 * (1 - Stage.ease(t, 0, 0.1)))
		place(line, at - way * length * 0.5 * (1 - out), length * math.max(out, 0.05), wide)
	end, function()
		Stage.give(line)
		Cut.land(at, way, length, width, spin, amount)
	end)
end

-- The cut lands: hot and wide for a blink, then five dashes of it fly on along its own line. `calm` makes it last.
function Cut.land(at: Vector3, way: Vector3, length: number, width: number, spin: number, amount: number, calm: number?)
	local scars = {}
	for i = 1, 5 do
		local piece = Stage.take("Scar")
		if not piece then
			return
		end
		scars[i] = piece
		if i > 1 then
			piece.part.Transparency = 1
		end
	end
	Cut.dashes(at + way * length * 0.2, way * 46, amount)
	Cut.dashes(at - way * length * 0.2, way * -46, amount)
	local turn = Kit.facing(Vector3.zero, way) * CFrame.Angles(0, spin, 0)
	local WHOLE, LIFE = 0.055 * (calm or 1), 0.22 * (calm or 1)
	Stage.run(LIFE, function(t)
		if t < WHOLE then
			local wide = width * (4.2 - 1.6 * t / WHOLE) * Cut.away(at, way, length * 0.5)
			scars[1].part.CFrame = Stage.stretch(scars[1], turn + at, Vector3.new(wide, length * 1.08, wide * 2))
			return
		end
		local u = (t - WHOLE) / (LIFE - WHOLE)
		local fly = 1 - (1 - u) ^ 2
		for i, piece in scars do
			local s = (i - 3) / 2 -- -1..1 along the cut
			local place = at + way * length * (s * 0.4 + (if s == 0 then 0 else math.sign(s)) * 0.32 * fly)
			local wide = width * 1.25 * (1 - u) * Cut.away(place, way, length * 0.1)
			piece.part.Transparency = 0
			piece.part.CFrame = Stage.stretch(
				piece,
				turn + place,
				Vector3.new(wide, length * 0.17 * (1 - u * 0.75) * (1 - 0.3 * math.abs(s)), wide * 2)
			)
		end
	end, function()
		for _, piece in scars do
			Stage.give(piece)
		end
	end)
end

return Cut
