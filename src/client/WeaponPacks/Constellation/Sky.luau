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
local ViewAngle = require(Client.ViewAngle)

local Sky = {}

Sky.GOLD = Color3.fromRGB(255, 214, 120) -- only for the horns
Sky.PALE = Color3.fromRGB(222, 238, 255)
Sky.CYAN = Color3.fromRGB(120, 214, 255)
Sky.NIGHT = Color3.fromRGB(58, 70, 190)

export type Kind = "star" | "lance" | "night" | "veil" | "link" | "chain" | "crack" | "ring"
-- All but the stars, the crack and the ring stand upright: their top lies at the start of the way.
local PICTURES = {
	star = "rbxassetid://94112121059776",
	lance = "rbxassetid://135772955620597", -- a pointed blade of night sky, its head at the end of the way
	night = "rbxassetid://86489654037479", -- a line of light along its upper edge
	veil = "rbxassetid://124434170415137",
	link = "rbxassetid://93621909864693",
	chain = "rbxassetid://132349496995883", -- a thin thread with small stars on it
	crack = "rbxassetid://83795433963574", -- broken ground with the night sky below
	ring = "rbxassetid://82196523825494", -- torn rays round an empty middle
}
-- No two stars side by side are the same.
local STARS = { PICTURES.star, "rbxassetid://136459597392937", "rbxassetid://135436649979793" }
-- LightEmission and Brightness: stars and lines shine, the night sky keeps its own blue in daylight
local LIGHT = {
	star = { 0.6, 2 },
	lance = { 0.3, 1.7 },
	night = { 0.3, 1.9 },
	veil = { 0.25, 1.8 },
	link = { 0.5, 1.25 },
	chain = { 0.5, 1.5 },
	crack = { 0.2, 1.6 },
	ring = { 0.5, 1.6 },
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
	beam.Texture = if kind == "star" then STARS[math.random(#STARS)] else (PICTURES :: { [string]: string })[kind]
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

-- A bent one: it leaves `from` along `out` and arrives at `to` along `into`.
function Sky.bend(piece: Piece, from: Vector3, out: Vector3, to: Vector3, into: Vector3, wide: number, clear: number)
	local view = workspace.CurrentCamera.CFrame.LookVector
	Sky.fade(piece, clear)
	local beam = piece.beam
	local reach = (to - from).Magnitude * 0.42
	beam.Segments = 16
	beam.Width0, beam.Width1 = wide, wide
	beam.CurveSize0, beam.CurveSize1 = reach, reach
	for index, way in { out, into } do
		local side = way:Cross(view)
		local node = if index == 1 then piece.from else piece.to
		node.CFrame =
			CFrame.fromMatrix(if index == 1 then from else to, way, if side.Magnitude > 0.05 then side.Unit else view)
	end
end

-- The head of the bull, filled with night sky between its stars: a face and two horns that sweep out and up.
export type Skull = { face: Piece, veil: Piece, left: Piece, right: Piece }

function Sky.skull(host: BasePart): Skull
	return {
		face = Sky.piece(host, "night"),
		veil = Sky.piece(host, "veil"),
		left = Sky.piece(host, "lance"),
		right = Sky.piece(host, "lance"),
	}
end

-- Between horn tip, brow, muzzle, brow and horn tip.
function Sky.head(skull: Skull, spots: { Vector3 }, clear: number)
	local brow = (spots[2] + spots[4]) / 2
	local long, across = brow - spots[3], spots[4] - spots[2]
	local wide = across.Magnitude
	if long.Magnitude < 0.05 or wide < 0.05 then
		clear = 1
	end
	local top, bottom = brow + long * 0.3, spots[3] - long * 0.12
	Sky.line(skull.veil, top, bottom, wide * 0.75, 0.15 + 0.85 * clear, wide * 1.35)
	Sky.line(skull.face, top, bottom, wide * 0.5, clear, wide * 1.05)
	if clear < 1 then
		local up, right = long.Unit, across.Unit
		Sky.bend(skull.left, spots[2] + across * 0.12, -right, spots[1], (up - right * 0.15).Unit, wide * 0.5, clear)
		Sky.bend(skull.right, spots[4] - across * 0.12, right, spots[5], (up + right * 0.15).Unit, wide * 0.5, clear)
	else
		Sky.fade(skull.left, 1)
		Sky.fade(skull.right, 1)
	end
end

-- One that lies still in the world, `size` studs square, spread along `forward` and `right`.
function Sky.flat(piece: Piece, at: Vector3, forward: Vector3, right: Vector3, size: number, clear: number)
	Sky.fade(piece, clear)
	piece.beam.FaceCamera = false
	piece.beam.Width0, piece.beam.Width1 = size, size
	piece.from.CFrame = CFrame.fromMatrix(at - forward * (size / 2), forward, right)
	piece.to.CFrame = CFrame.fromMatrix(at + forward * (size / 2), forward, right)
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
	for _, picture in STARS do
		local piece = Sky.piece(host, "star")
		piece.beam.Texture = picture
		table.insert(pieces, piece)
	end
	local needed, asked = true, 0
	Sky.run(math.huge, function(t)
		if t - asked > 1 then
			needed, asked = t < 12 or carried(), t
		end
		local at = workspace.CurrentCamera.CFrame * CFrame.new(0, 0, -6)
		for index, piece in pieces do
			local side = at.RightVector * (index - 6) * 0.4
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
	size = { 0, 1.1, 0.6, 0 },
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
	Kit.burst(LINES, frame, Sky.PALE, scale, amount)
	Kit.burst(GLINT, frame, Sky.PALE, scale, math.ceil(amount * 0.7))
	Kit.burst(GLINT, frame, Sky.CYAN, scale * 0.8, math.ceil(amount * 0.3))
end

Sky.GLINT = GLINT

-- A star that opens at once and closes softly: a tall one and a smaller one across.
function Sky.flash(at: Vector3, size: number, life: number)
	local host = Sky.host()
	local tall, cross = Sky.piece(host, "star"), Sky.piece(host, "star", Sky.CYAN)
	local lean = (math.random() - 0.5) * 0.5
	Sky.run(life, function(t)
		local open = math.min(t / 0.05, 1)
		local close = Sky.ease(t, life * 0.3, life)
		Sky.star(tall, at, size * open * (1 - close * 0.6), close, lean)
		Sky.star(cross, at, size * 0.6 * open * (1 + close * 0.3), 0.25 + 0.75 * close, lean + math.pi / 4)
		return true
	end, function()
		host:Destroy()
	end)
end

-- Torn rays that fly apart round an empty middle: the mark of a hard contact.
function Sky.ring(at: Vector3, size: number, life: number)
	local host = Sky.host()
	local rays, late = Sky.piece(host, "ring"), Sky.piece(host, "ring", Sky.CYAN)
	local lean = math.random() * math.pi
	-- right before the eyes the same rays would fill the screen
	local full = if ViewAngle.first() then size * 0.45 else size
	Sky.run(life, function(t)
		local open = 1 - (1 - t / life) ^ 4
		local close = Sky.ease(t, life * 0.35, life)
		Sky.star(rays, at, full * (0.3 + 0.7 * open), close, lean)
		Sky.star(late, at, full * (0.15 + 0.6 * open), 0.3 + 0.7 * close, lean + 0.9)
		return true
	end, function()
		host:Destroy()
	end)
end

-- One short bright line through a struck body, the way the blow went.
function Sky.pierce(at: Vector3, way: Vector3, size: number)
	local host = Sky.host()
	local line, heart = Sky.piece(host, "lance", Sky.PALE), Sky.piece(host, "link")
	Sky.run(0.2, function(t)
		local go = 1 - (1 - math.min(t / 0.09, 1)) ^ 2
		local close = Sky.ease(t, 0.08, 0.2)
		local from, to = at + way * size * (-0.7 + close * 0.9), at + way * size * (-0.5 + 1.5 * go)
		Sky.line(line, from, to, size * 0.2 * (1 - close * 0.7), close)
		Sky.line(heart, from, to, size * 0.09, close)
		return true
	end, function()
		host:Destroy()
	end)
end

-- The ground breaks open like a star, with the night sky below.
function Sky.crack(at: Vector3, size: number, life: number)
	local host = Sky.host()
	local crack = Sky.piece(host, "crack")
	local turn = math.random() * math.pi * 2
	local forward = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local right = Vector3.new(-forward.Z, 0, forward.X)
	Sky.run(life, function(t)
		local open = 1 - (1 - math.min(t / 0.12, 1)) ^ 3
		Sky.flat(
			crack,
			at + Vector3.new(0, 0.35, 0),
			forward,
			right,
			size * (0.35 + 0.65 * open),
			Sky.ease(t, life * 0.55, life)
		)
		return true
	end, function()
		host:Destroy()
	end)
end

-- Broad blades of night sky that shoot up and outward from the ground round `at`.
function Sky.blades(at: Vector3, count: number, scale: number)
	local host = Sky.host()
	local blades = {}
	for index = 1, count do
		local turn = (index + math.random() * 0.6) / count * math.pi * 2
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		blades[index] = {
			piece = Sky.piece(host, "lance"),
			root = at + out * scale * 0.7,
			way = (out * (0.45 + math.random() * 0.5) + Vector3.new(0, 1, 0)).Unit,
			long = scale * (3.6 + math.random() * 2.6),
			late = math.random() * 0.04,
		}
	end
	Sky.run(0.6, function(t)
		for _, blade in blades do
			local own = math.max(t - blade.late, 0)
			local up = 1 - (1 - math.min(own / 0.12, 1)) ^ 3
			local close = Sky.ease(own, 0.18, 0.52)
			local tip = blade.root + blade.way * blade.long * (up + close * 0.25)
			Sky.line(
				blade.piece,
				blade.root + blade.way * blade.long * close * 0.6,
				tip,
				scale * 1.5 * (1 - close * 0.6),
				close
			)
		end
		return true
	end, function()
		host:Destroy()
	end)
end

-- The struck body lights up for a moment.
function Sky.struck(target: Model, strong: boolean)
	local light = Instance.new("Highlight")
	light.Name = "CutFlash"
	light.FillColor, light.OutlineTransparency = Sky.CYAN, 1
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
