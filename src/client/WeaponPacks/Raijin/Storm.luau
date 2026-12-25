--!strict
-- What the effects of Raijin are drawn with: thick lightning with hard corners, bursts, split ground, torn waves and
-- cut slashes, all of them beams with own pictures (art/raijin/paint.py), and the clock that moves them.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Storm = {}

Storm.GOLD = Color3.fromRGB(255, 196, 84)
Storm.PALE = Color3.fromRGB(255, 240, 190)
Storm.VIOLET = Color3.fromRGB(122, 74, 232)

export type Kind = "bolt" | "slash" | "burst" | "scorch" | "wave"
-- More than one: no two side by side are the same. Bolts and slashes stand upright, their head at the end of the way.
local PICTURES: { [string]: { string } } = {
	bolt = { "rbxassetid://101154851014014", "rbxassetid://137326928678068", "rbxassetid://134713681158188" },
	slash = { "rbxassetid://106073644358000" }, -- its gold edge on the outside of the swing
	burst = { "rbxassetid://129882295254269", "rbxassetid://139909527807111" },
	scorch = { "rbxassetid://126054892872755" },
	wave = { "rbxassetid://140508602263809" },
}
local CLOUD = "rbxassetid://92896501134387"
local SHARD = "rbxassetid://129157615853048"
-- LightEmission and Brightness; the violet keeps its own colour in daylight
local LIGHT = {
	bolt = { 0.3, 2 },
	slash = { 0.2, 1.7 },
	burst = { 0.3, 1.9 },
	scorch = { 0.2, 1.7 },
	wave = { 0.35, 1.8 },
}

local function pick(kind: Kind): string
	local list = PICTURES[kind]
	return list[math.random(#list)]
end

-- One drawn thing: a beam and its two ends, in world space.
export type Piece = { from: Attachment, to: Attachment, beam: Beam, last: number, soft: boolean? }

function Storm.ease(t: number, from: number, to: number): number
	local s = math.clamp((t - from) / (to - from), 0, 1)
	return s * s * (3 - 2 * s)
end

-- Calls `step(t, dt)` every frame for `life` seconds or until it answers false, then `done`.
function Storm.run(life: number, step: (t: number, dt: number) -> boolean?, done: (() -> ())?)
	local t = 0
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt: number)
		t += dt
		if t >= life or step(t, dt) == false then
			link:Disconnect()
			if done then
				done()
			end
		end
	end)
end

-- The unseen part that carries the pieces of one effect; destroy it and they are gone.
function Storm.host(): Part
	local host = Kit.part("Storm")
	host.CFrame = CFrame.identity
	return host
end

-- `soft`: its two ends melt away, for a piece whose picture is cut off square.
function Storm.piece(host: BasePart, kind: Kind, color: Color3?, soft: boolean?): Piece
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	local beam = Instance.new("Beam")
	local light = (LIGHT :: { [string]: { number } })[kind]
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Texture = pick(kind)
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength, beam.TextureSpeed = 1, 0
	beam.FaceCamera = true
	beam.Segments = if soft then 12 else 1
	beam.LightInfluence = 0
	beam.LightEmission, beam.Brightness = light[1], light[2]
	beam.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	beam.Transparency = NumberSequence.new(1)
	beam.Enabled = false
	from.Parent, to.Parent, beam.Parent = host, host, host
	return { from = from, to = to, beam = beam, last = 1, soft = soft }
end

-- `clear` 0 is fully drawn, 1 is gone.
function Storm.fade(piece: Piece, clear: number)
	if math.abs(piece.last - clear) > 0.01 or (clear >= 1) ~= (piece.last >= 1) then
		piece.last = clear
		piece.beam.Enabled = clear < 0.99
		local seen = math.clamp(clear, 0, 1)
		piece.beam.Transparency = if piece.soft
			then NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, seen),
				NumberSequenceKeypoint.new(0.6, seen),
				NumberSequenceKeypoint.new(1, 1),
			})
			else NumberSequence.new(seen)
	end
end

-- A straight one, `wide` studs at its end (and `tail` at its start), turned to the camera.
function Storm.line(piece: Piece, from: Vector3, to: Vector3, wide: number, clear: number, tail: number?)
	Storm.fade(piece, clear)
	piece.from.Position, piece.to.Position = from, to
	piece.beam.Width0, piece.beam.Width1 = tail or wide, wide
end

-- A picture `size` studs tall, always seen from the front; `turn` in radians, `wide` its share of width.
function Storm.star(piece: Piece, at: Vector3, size: number, clear: number, turn: number?, wide: number?)
	local view = workspace.CurrentCamera.CFrame
	local angle = turn or 0
	local up = (view.UpVector * math.cos(angle) + view.RightVector * math.sin(angle)) * (size / 2)
	Storm.line(piece, at - up, at + up, size * (wide or 1), if size < 0.03 then 1 else clear)
end

-- One that lies still in the world, `size` studs square, spread along `forward` and `right`.
function Storm.flat(piece: Piece, at: Vector3, forward: Vector3, right: Vector3, size: number, clear: number)
	Storm.fade(piece, clear)
	piece.beam.FaceCamera = false
	piece.beam.Width0, piece.beam.Width1 = size, size
	piece.from.CFrame = CFrame.fromMatrix(at - forward * (size / 2), forward, right)
	piece.to.CFrame = CFrame.fromMatrix(at + forward * (size / 2), forward, right)
end

-- A flat piece of a circle of `radius` in the XY plane of `frame`, from angle `from` to `to` (up to about 170 degrees),
-- `inner` studs wide at the start and `wide` at the end, its line outside.
function Storm.arc(
	piece: Piece,
	frame: CFrame,
	radius: number,
	from: number,
	to: number,
	inner: number,
	wide: number,
	clear: number
)
	Storm.fade(piece, clear)
	local beam = piece.beam
	beam.FaceCamera = false
	beam.Segments = 40
	local curve = 4 / 3 * math.tan(math.max(to - from, 0) / 4)
	for index, angle in { from, to } do
		local out = frame:VectorToWorldSpace(Vector3.new(math.cos(angle), math.sin(angle), 0))
		local along = frame:VectorToWorldSpace(Vector3.new(-math.sin(angle), math.cos(angle), 0))
		local width = if index == 1 then inner else wide
		local reach = radius - width / 2
		local node = if index == 1 then piece.from else piece.to
		node.CFrame = CFrame.fromMatrix(frame.Position + out * reach, along, out)
		if index == 1 then
			beam.Width0, beam.CurveSize0 = width, reach * curve
		else
			beam.Width1, beam.CurveSize1 = width, reach * curve
		end
	end
end

-- A band runs out to a point at both ends: two pieces, the wide place at two thirds of its way.
export type Band = { tail: Piece, head: Piece }

function Storm.band(host: BasePart, kind: Kind, color: Color3?): Band
	return { tail = Storm.piece(host, kind, color), head = Storm.piece(host, kind, color) }
end

function Storm.sweep(band: Band, frame: CFrame, radius: number, from: number, to: number, wide: number, clear: number)
	local knee = from + (to - from) * 0.68
	Storm.arc(band.tail, frame, radius, from, knee, 0.02, wide, clear)
	Storm.arc(band.head, frame, radius, knee, to, wide, 0.02, clear)
end

local function carried(): boolean
	for _, player in Players:GetPlayers() do
		if player.Character and player.Character:FindFirstChild("Raijin") then
			return true
		end
	end
	return false
end

-- Draws every picture almost unseen before the camera, in the first seconds and while anyone carries the spear:
-- one that was not drawn for a while is forgotten, and comes back as a solid white shape.
function Storm.warm()
	local host = Storm.host()
	local pieces = {}
	for kind, list in PICTURES do
		for _, picture in list do
			local piece = Storm.piece(host, kind :: Kind)
			piece.beam.Texture = picture
			table.insert(pieces, piece)
		end
	end
	for _, picture in { CLOUD, SHARD } do
		local piece = Storm.piece(host, "wave")
		piece.beam.Texture = picture
		table.insert(pieces, piece)
	end
	local needed, asked = true, 0
	Storm.run(math.huge, function(t)
		if t - asked > 1 then
			needed, asked = t < 12 or carried(), t
		end
		local at = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
		for index, piece in pieces do
			local side = at.RightVector * (index - 6) * 0.4
			Storm.line(
				piece,
				at.Position + side,
				at.Position + side + at.UpVector * 0.4,
				0.3,
				if needed then 0.97 else 1
			)
		end
		return true
	end)
end

-- The struck body lights up for a moment.
function Storm.struck(target: Model, strong: boolean)
	local light = Instance.new("Highlight")
	light.Name = "CutFlash"
	light.FillColor, light.OutlineTransparency = Storm.PALE, 1
	light.FillTransparency = if strong then 0.4 else 0.6
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = Souls.bodyOf(target)
	light.Parent = Kit.folder()
	TweenService:Create(light, TweenInfo.new(if strong then 0.2 else 0.13), { FillTransparency = 1 }):Play()
	Debris:AddItem(light, 0.25)
end

-- The middle of the target's visible body and its height.
function Storm.bodyBox(target: Model): (Vector3, number)
	local frame, size = Souls.bodyOf(target):GetBoundingBox()
	return frame.Position, size.Y
end

-- Lightning from `from` to `to`, which may move: there at once, it changes its shape twice, thins and is gone. `wide`
-- is the height of its zigzag.
type Spot = Vector3 | (() -> Vector3)
local function where(spot: Spot): Vector3
	return if typeof(spot) == "Vector3" then spot else (spot :: () -> Vector3)()
end

function Storm.bolt(from: Spot, to: Spot, wide: number, life: number, least: number?)
	local host = Storm.host()
	local bolt = Storm.piece(host, "bolt")
	local shapes = PICTURES.bolt
	local shape, start = 0, math.random(#shapes)
	Storm.run(life, function(t)
		local now = math.floor(t / 0.055)
		if now ~= shape and now <= 3 then
			shape = now
			bolt.beam.Texture = shapes[(start + shape) % #shapes + 1]
		end
		local open = 0.75 + 0.25 * math.min(t / 0.03, 1)
		local close = Storm.ease(t, life * 0.4, life)
		local flicker = if shape % 2 == 1 then 0.18 else 0
		Storm.line(
			bolt,
			where(from),
			where(to),
			wide * open * (1 - close * 0.75),
			math.max(least or 0, flicker, close * close)
		)
		return true
	end, function()
		host:Destroy()
	end)
end

-- A star of tapered streaks that is there at once and tears outward.
function Storm.burst(at: Vector3, size: number, life: number, least: number?)
	local host = Storm.host()
	local star, under = Storm.piece(host, "burst"), Storm.piece(host, "burst", Storm.VIOLET)
	local lean = math.random() * math.pi * 2
	Storm.run(life, function(t)
		local open = 1 - (1 - math.min(t / 0.07, 1)) ^ 3
		local close = Storm.ease(t, life * 0.3, life)
		Storm.star(under, at, size * (0.6 + 0.65 * open), math.max(least or 0, 0.25, close), lean + 0.5)
		Storm.star(star, at, size * (0.45 + 0.55 * open) * (1 - close * 0.45), math.max(least or 0, close), lean)
		return true
	end, function()
		host:Destroy()
	end)
end

-- Torn teeth that run outward from the middle in the plane of `frame` (its X and Y), as the skin of a drum throws them.
function Storm.wave(frame: CFrame, size: number, life: number, least: number?)
	local host = Storm.host()
	local wave = Storm.piece(host, "wave")
	local lean = math.random() * math.pi * 2
	Storm.run(life, function(t)
		local open = 1 - (1 - t / life) ^ 3
		local turned = frame * CFrame.Angles(0, 0, lean + open * 0.35)
		Storm.flat(
			wave,
			frame.Position,
			turned.UpVector,
			turned.RightVector,
			size * (0.3 + 0.7 * open),
			math.max(least or 0, Storm.ease(t, life * 0.3, life))
		)
		return true
	end, function()
		host:Destroy()
	end)
end

-- The ground splits in zigzags that glow and go out.
function Storm.scorch(at: Vector3, size: number, life: number)
	local host = Storm.host()
	local crack = Storm.piece(host, "scorch")
	local turn = math.random() * math.pi * 2
	local forward = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local right = Vector3.new(-forward.Z, 0, forward.X)
	Storm.run(life, function(t)
		local open = 1 - (1 - math.min(t / 0.1, 1)) ^ 3
		local flicker = if t < life * 0.5 and math.floor(t / 0.07) % 3 == 1 then 0.25 else 0
		Storm.flat(
			crack,
			at + Vector3.new(0, 0.3, 0),
			forward,
			right,
			size * (0.35 + 0.65 * open),
			math.max(flicker, Storm.ease(t, life * 0.5, life))
		)
		return true
	end, function()
		host:Destroy()
	end)
end

local SHARDS: Kit.Spec = {
	texture = SHARD,
	size = { 1.5, 0.9, 0 },
	life = { 0.18, 0.4 },
	speed = { 26, 58 },
	spread = 42,
	drag = 5,
	orient = Enum.ParticleOrientation.VelocityParallel,
	emission = 0.5,
	brightness = 2,
	shades = { 0.4, 0, 0 },
}
local CLOUDS: Kit.Spec = {
	texture = CLOUD,
	size = { 0.9, 2.3, 2.6, 0.4 },
	life = { 0.3, 0.6 },
	speed = { 5, 15 },
	spread = 180,
	drag = 5,
	rot = { 0, 360 },
	rotSpeed = { -60, 60 },
	emission = 0.05,
	brightness = 1.4,
	shades = { 0, 0, 0 },
	alpha = { 0, 0, 0.15, 1 },
}

-- Pointed splinters of light that fly on along `way`.
function Storm.shards(at: Vector3, way: Vector3, amount: number, scale: number)
	if way.Magnitude > 0.01 then
		local frame = CFrame.new(at) * CFrame.lookAt(Vector3.zero, way).Rotation
		Kit.burst(SHARDS, frame, Storm.GOLD, scale, amount)
	end
end

-- Small storm clouds with a gold edge that roll apart.
function Storm.clouds(at: Vector3, amount: number, scale: number)
	Kit.burst(CLOUDS, CFrame.new(at), Color3.new(1, 1, 1), scale, amount)
end

return Storm
