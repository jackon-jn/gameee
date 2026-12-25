--!strict
-- What every effect of Constellation is drawn with: four-pointed stars, the lines that link them and bands of night
-- sky, all of them beams with own pictures (art/constellation/paint.py), and the clock that moves them.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local Souls = require(Client.WeaponFx.Souls)

local Sky = {}

Sky.GOLD = Color3.fromRGB(255, 214, 120)
Sky.PALE = Color3.fromRGB(255, 244, 214)
Sky.CYAN = Color3.fromRGB(120, 214, 255)
Sky.NIGHT = Color3.fromRGB(58, 70, 190)

export type Kind = "star" | "thrust" | "night" | "veil" | "link"
local PICTURES = {
	star = "rbxassetid://109625444667390",
	thrust = "rbxassetid://114186250442394", -- all but the star stand upright: their top lies at the start of the way
	night = "rbxassetid://114503262788470", -- a line of star gold along its upper edge
	veil = "rbxassetid://74956320124647",
	link = "rbxassetid://93621909864693",
}
-- LightEmission and Brightness: stars and lines shine, the night sky keeps its own blue in daylight
local LIGHT = {
	star = { 0.6, 1.6 },
	thrust = { 0.5, 1.5 },
	night = { 0.3, 1.9 },
	veil = { 0.25, 1.8 },
	link = { 0.55, 1.6 },
}

-- One drawn thing: a beam and its two ends, in world space.
export type Piece = { from: Attachment, to: Attachment, beam: Beam, last: number }

function Sky.ease(t: number, from: number, to: number): number
	local s = math.clamp((t - from) / (to - from), 0, 1)
	return s * s * (3 - 2 * s)
end

-- Calls `step(t, dt)` every frame for `life` seconds or until it answers false, then `done`.
function Sky.run(life: number, step: (t: number, dt: number) -> boolean?, done: (() -> ())?)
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
function Sky.host(): Part
	local host = Kit.part("Night")
	host.CFrame = CFrame.identity
	return host
end

function Sky.piece(host: BasePart, kind: Kind, color: Color3?): Piece
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	local beam = Instance.new("Beam")
	local light = (LIGHT :: { [string]: { number } })[kind]
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Texture = (PICTURES :: { [string]: string })[kind]
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureLength, beam.TextureSpeed = 1, 0
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission, beam.Brightness = light[1], light[2]
	beam.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	beam.Transparency = NumberSequence.new(1)
	beam.Enabled = false
	from.Parent, to.Parent, beam.Parent = host, host, host
	return { from = from, to = to, beam = beam, last = 1 }
end

-- `clear` 0 is fully drawn, 1 is gone.
function Sky.fade(piece: Piece, clear: number)
	if math.abs(piece.last - clear) > 0.01 or (clear >= 1) ~= (piece.last >= 1) then
		piece.last = clear
		piece.beam.Enabled = clear < 0.99
		piece.beam.Transparency = NumberSequence.new(math.clamp(clear, 0, 1))
	end
end

-- A straight one, `wide` studs at its end (and `tail` at its start), turned to the camera.
function Sky.line(piece: Piece, from: Vector3, to: Vector3, wide: number, clear: number, tail: number?)
	Sky.fade(piece, clear)
	piece.from.Position, piece.to.Position = from, to
	piece.beam.Width0, piece.beam.Width1 = tail or wide, wide
end

-- A star `size` studs tall, always seen from the front; `turn` in radians, `wide` its share of width.
function Sky.star(piece: Piece, at: Vector3, size: number, clear: number, turn: number?, wide: number?)
	local view = workspace.CurrentCamera.CFrame
	local angle = turn or 0
	local up = (view.UpVector * math.cos(angle) + view.RightVector * math.sin(angle)) * (size / 2)
	Sky.line(piece, at - up, at + up, size * (wide or 1), if size < 0.03 then 1 else clear)
end

-- A flat piece of a circle of `radius` in the XY plane of `frame`, from angle `from` to `to` (up to about 170 degrees),
-- `inner` studs wide at the start and `wide` at the end, its line outside.
function Sky.arc(
	piece: Piece,
	frame: CFrame,
	radius: number,
	from: number,
	to: number,
	inner: number,
	wide: number,
	clear: number
)
	Sky.fade(piece, clear)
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

function Sky.band(host: BasePart, kind: Kind, color: Color3?): Band
	return { tail = Sky.piece(host, kind, color), head = Sky.piece(host, kind, color) }
end

function Sky.sweep(band: Band, frame: CFrame, radius: number, from: number, to: number, wide: number, clear: number)
	local knee = from + (to - from) * 0.68
	Sky.arc(band.tail, frame, radius, from, knee, 0.02, wide, clear)
	Sky.arc(band.head, frame, radius, knee, to, wide, 0.02, clear)
end

local function carried(): boolean
	for _, player in Players:GetPlayers() do
		if player.Character and player.Character:FindFirstChild("Constellation") then
			return true
		end
	end
	return false
end

-- Draws every picture almost unseen before the camera, in the first seconds and while anyone carries the spear:
-- one that was not drawn for a while is forgotten, and comes back as a solid white shape.
function Sky.warm()
	local host = Sky.host()
	local pieces = {}
	for kind in PICTURES :: { [string]: string } do
		table.insert(pieces, Sky.piece(host, kind :: Kind))
	end
	local needed, asked = true, 0
	Sky.run(math.huge, function(t)
		if t - asked > 1 then
			needed, asked = t < 12 or carried(), t
		end
		local at = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
		for index, piece in pieces do
			local side = at.RightVector * (index - 3) * 0.4
			Sky.line(piece, at.Position + side, at.Position + side + at.UpVector * 0.4, 0.3, if needed then 0.97 else 1)
		end
		return true
	end, function()
		host:Destroy()
	end)
end

-- Effects drawn: sparks ------------------------------------------------------------------------------------------------

local LINES: Kit.Spec = {
	texture = "rbxassetid://15287960804",
	size = { 0.9, 0.55, 0 },
	life = { 0.16, 0.34 },
	speed = { 24, 52 },
	spread = 36,
	drag = 4,
	orient = Enum.ParticleOrientation.VelocityParallel,
	emission = 1,
	brightness = 2.4,
	alpha = { 0, 0.1, 1 },
}
local GLINT: Kit.Spec = {
	texture = PICTURES.star,
	size = { 0, 0.75, 0.4, 0 },
	life = { 0.35, 0.9 },
	speed = { 2, 9 },
	spread = 180,
	drag = 3,
	rot = { -12, 12 },
	emission = 0.8,
	brightness = 2.2,
}

-- Lines that fly on along `way`, and small stars that hang in the air for a moment.
function Sky.sparks(at: Vector3, way: Vector3, amount: number, scale: number)
	if way.Magnitude < 0.01 then
		return
	end
	local frame = CFrame.new(at) * CFrame.lookAt(Vector3.zero, way).Rotation
	Kit.burst(LINES, frame, Sky.GOLD, scale, amount)
	Kit.burst(GLINT, frame, Sky.PALE, scale, math.ceil(amount * 0.7))
	Kit.burst(GLINT, frame, Sky.CYAN, scale * 0.8, math.ceil(amount * 0.3))
end

Sky.GLINT = GLINT

-- A star that opens at once and closes softly: a tall one and a smaller one across.
function Sky.flash(at: Vector3, size: number, life: number)
	local host = Sky.host()
	-- a blue star with a small pale heart: a pale one of this size would only be a white blot
	local tall, cross = Sky.piece(host, "star", Sky.CYAN), Sky.piece(host, "star")
	local lean = (math.random() - 0.5) * 0.5
	Sky.run(life, function(t)
		local open = math.min(t / 0.05, 1)
		local close = Sky.ease(t, life * 0.3, life)
		Sky.star(tall, at, size * open * (1 - close * 0.6), close, lean, 0.62 * (1 - close * 0.5))
		Sky.star(cross, at, size * 0.5 * open * (1 + close * 0.3), 0.25 + 0.75 * close, lean + math.pi / 4)
		return true
	end, function()
		host:Destroy()
	end)
end

-- The struck body lights up in gold for a moment.
function Sky.struck(target: Model, strong: boolean)
	local light = Instance.new("Highlight")
	light.Name = "CutFlash"
	light.FillColor, light.OutlineTransparency = Sky.GOLD, 1
	light.FillTransparency = if strong then 0.4 else 0.6
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = Souls.bodyOf(target)
	light.Parent = Kit.folder()
	TweenService:Create(light, TweenInfo.new(if strong then 0.2 else 0.13), { FillTransparency = 1 }):Play()
	Debris:AddItem(light, 0.25)
end

-- The middle of the target's visible body and its height.
function Sky.bodyBox(target: Model): (Vector3, number)
	local frame, size = Souls.bodyOf(target):GetBoundingBox()
	return frame.Position, size.Y
end

return Sky
