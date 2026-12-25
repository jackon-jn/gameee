--!strict
-- What the Fate Cards' show stands on: copies of the uploaded pieces that belong to no hand (cards, chips, the great card
-- and its shards), kept for reuse, one clock for everything that flies, and the gold it all comes apart into.
local ContentProvider = game:GetService("ContentProvider")
local DebrisService = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local Souls = require(Client.WeaponFx.Souls)
local WeaponModels = require(Client.WeaponModels)

local Stage = {}

Stage.GOLD = Color3.fromRGB(255, 172, 58)
Stage.EMBER = Color3.fromRGB(255, 134, 30) -- the same light where it is hottest: stars and ribbons stay gold in daylight
Stage.DEEP = Color3.fromRGB(30, 24, 78)
Stage.VIOLET = Color3.fromRGB(122, 62, 236)
Stage.CARDS = { "Sun", "Moon", "Star", "Tower", "Wheel" }

local ID = "FateCards"
local NAMES = { "Block", "Leaf", "Brow", "Great", "Eyeball", "LidTop", "LidLow" }
for _, name in Stage.CARDS do
	table.insert(NAMES, name)
end
for i = 1, 9 do
	table.insert(NAMES, `Shard{i}`)
end
for i = 1, 4 do
	table.insert(NAMES, `Chip{i}`)
end
local KEEP = 160 -- spare copies of one piece

export type Piece = { name: string, part: MeshPart, middle: Vector3, full: Vector3, size: number }

local templates: { [string]: Piece } = {}
local spare: { [string]: { Piece } } = {}

local function build(): boolean
	if next(templates) then
		return true
	end
	local only: { [string]: boolean } = {}
	for _, name in NAMES do
		only[name] = true
	end
	local root = Instance.new("Part")
	local look = WeaponModels.attach(ID, root, CFrame.new(), Instance.new("Folder"), only)
	if not look then
		return false
	end
	for _, part in look:GetChildren() do
		if part:IsA("MeshPart") then
			local weld = part:FindFirstChildOfClass("Weld")
			if weld then
				weld:Destroy()
			end
			part.Anchored, part.CastShadow = true, false
			local middle = part:GetAttribute("Middle") :: Vector3
			templates[part.Name] = { name = part.Name, part = part, middle = middle, full = part.Size, size = 1 }
			spare[part.Name] = {}
		end
	end
	return true
end

-- A copy of piece `name`, shown; nil while the weapon's model is not loaded.
function Stage.take(name: string): Piece?
	if not build() then
		return nil
	end
	local piece = table.remove(spare[name])
	if not piece then
		local from = templates[name]
		piece = { name = name, part = from.part:Clone(), middle = from.middle, full = from.full, size = 1 }
	end
	local got = piece :: Piece
	got.part.Transparency = 0
	got.part.Parent = Kit.folder()
	return got
end

function Stage.give(piece: Piece)
	-- one that died with its folder cannot be used again
	if piece.part.Parent and #spare[piece.name] < KEEP then
		piece.part.Parent = nil
		table.insert(spare[piece.name], piece)
	else
		piece.part:Destroy()
	end
end

-- Sizes a piece and says where its part goes when the piece's own origin is at `frame`.
function Stage.at(piece: Piece, frame: CFrame, size: number): CFrame
	if math.abs(piece.size - size) > 0.004 then
		piece.size = size
		piece.part.Size = piece.full * math.max(size, 0.01)
	end
	return frame * CFrame.new(piece.middle * size)
end

-- The same with another size along each of its own axes.
function Stage.stretch(piece: Piece, frame: CFrame, by: Vector3): CFrame
	piece.size = -1 -- so that `at` sizes it again
	piece.part.Size = piece.full * by:Max(Vector3.one * 0.01)
	return frame * CFrame.new(piece.middle * by)
end

-- Loads the pieces early and draws one of each before the eye, as good as invisible: a skin that was never drawn is plain
-- white for the first seconds.
function Stage.warm()
	for _, skin in ((script.Parent :: any).Skins :: Instance):GetChildren() do -- one task each: in a row they take 20 s
		task.spawn(pcall, function()
			ContentProvider:PreloadAsync({ skin })
		end)
	end
	if not WeaponModels.load(ID) then
		return
	end
	local shown: { Piece } = {}
	for _, name in NAMES do
		local piece = Stage.take(name)
		if piece then
			piece.part.Transparency = 0.98
			table.insert(shown, piece)
		end
	end
	Stage.run(8, function()
		for i, piece in shown do
			piece.part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(i % 8 - 3.5, i // 8 - 1.5, -7)
		end
	end, function()
		for _, piece in shown do
			Stage.give(piece)
		end
	end)
end

-- Runs `step(seconds so far, dt)` every frame for `life` seconds, then `done`.
function Stage.run(life: number, step: (t: number, dt: number) -> (), done: (() -> ())?)
	local t = 0
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function(dt)
		t += dt
		if t >= life then
			link:Disconnect()
			if done then
				done()
			end
		else
			step(t, dt)
		end
	end)
end

-- 0 at `from`, 1 at `to`, soft at both ends.
function Stage.ease(t: number, from: number, to: number): number
	local x = math.clamp((t - from) / (to - from), 0, 1)
	return x * x * (3 - 2 * x)
end

-- Everything that flies ------------------------------------------------------------------------------------------------

type Flyer = { piece: Piece, t: number, life: number, step: (t: number) -> (CFrame?, number) }

local flyers: { Flyer } = {}
local MOST = 240
local EYE = 5 -- studs: what flies nearer to the eye shrinks

RunService.PreRender:Connect(function(dt)
	if #flyers == 0 then
		return
	end
	local parts, frames = {}, {}
	local eye = workspace.CurrentCamera.CFrame.Position
	for i = #flyers, 1, -1 do
		local flyer = flyers[i]
		flyer.t += dt
		local frame: CFrame?, size = nil, 0
		if flyer.t < flyer.life then
			frame, size = flyer.step(flyer.t)
		end
		if frame then
			size *= math.clamp(((frame.Position - eye).Magnitude - 1) / EYE, 0.05, 1)
			table.insert(parts, flyer.piece.part)
			table.insert(frames, Stage.at(flyer.piece, frame, size))
		else
			Stage.give(flyer.piece)
			flyers[i] = flyers[#flyers]
			table.remove(flyers)
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)

-- A copy of piece `name` for `life` seconds; `step` says where it is and how big (nil ends it).
function Stage.fly(name: string, life: number, step: (t: number) -> (CFrame?, number))
	if #flyers >= MOST then
		return
	end
	local piece = Stage.take(name)
	if piece then
		piece.part.CFrame = CFrame.new(0, -400, 0) -- until its first frame
		table.insert(flyers, { piece = piece, t = 0, life = life, step = step })
	end
end

local rng = Random.new()

-- Torn gold leaf: `amount` pieces thrown along `way` (its length: studs a second) that turn, slow down and sink; gone
-- after `lasts` seconds at most.
function Stage.leaf(at: Vector3, way: Vector3, amount: number, spread: number, scale: number, lasts: number?)
	local speed = way.Magnitude
	for _ = 1, amount do
		local out = (way / math.max(speed, 0.01) + rng:NextUnitVector() * spread).Unit
		local push = out * speed * rng:NextNumber(0.35, 1)
		local axis, spin = rng:NextUnitVector(), rng:NextNumber(5, 13)
		local size, life = scale * rng:NextNumber(0.6, 1.25), (lasts or 1.1) * rng:NextNumber(0.5, 1)
		local start = CFrame.fromAxisAngle(rng:NextUnitVector(), rng:NextNumber(0, 6))
		Stage.fly(`Chip{rng:NextInteger(1, 4)}`, life, function(t)
			local gone = (1 - math.exp(-3.2 * t)) / 3.2
			local place = at + push * gone - Vector3.new(0, 3.4 * t * t, 0)
			return CFrame.new(place) * CFrame.fromAxisAngle(axis, spin * t) * start,
				size * (1 - Stage.ease(t, life * 0.55, life))
		end)
	end
end

local GLITTER: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.12, 0.3, 0 },
	life = { 0.25, 0.7 },
	speed = { 3, 14 },
	spread = 180,
	accel = Vector3.new(0, -7, 0),
	drag = 3,
	emission = 0.7,
	brightness = 2,
	shades = { 0.35, 0, -0.25 },
	alpha = { 0, 0, 1 },
}
local SPARKS = table.clone(SoulKit.LINES) -- gold to the tip: its own are white by day
SPARKS.shades, SPARKS.brightness, SPARKS.emission = { 0.15, 0, -0.15 }, 2, 0.6
local GLOW: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 2.4, 3.4, 0.6 },
	life = { 0.12, 0.2 },
	speed = { 0, 0 },
	emission = 0.8,
	brightness = 1.1,
	shades = { -0.1 },
	alpha = { 0.35, 0.6, 1 },
	zOffset = 0.5,
}

function Stage.glitter(at: Vector3, amount: number, scale: number)
	Kit.burst(GLITTER, CFrame.new(at), Stage.GOLD, scale, amount)
end

-- The bright moment of a blow: a star, and sparks along `way`.
function Stage.star(at: Vector3, scale: number, way: Vector3?, amount: number)
	Kit.burst(GLOW, CFrame.new(at), Stage.EMBER, scale, 1)
	Kit.burst(SoulKit.STAR, CFrame.new(at), Stage.EMBER, scale * 0.75, 1)
	if way and way.Magnitude > 0.1 and amount > 0 then
		Kit.burst(SPARKS, Kit.facing(at, way.Unit), Stage.GOLD, 1, amount)
	end
end

-- A gold line runs round the body of `target` for a blink; its own colours stay.
function Stage.flash(target: Model, strong: boolean)
	local light = Instance.new("Highlight")
	light.Name = "CutFlash"
	light.FillColor = Color3.fromRGB(255, 206, 110)
	light.OutlineColor = light.FillColor
	light.FillTransparency, light.OutlineTransparency = 0.86, if strong then 0 else 0.25
	light.DepthMode = Enum.HighlightDepthMode.Occluded
	light.Adornee = Souls.bodyOf(target)
	light.Parent = Kit.folder()
	local life = if strong then 0.17 else 0.12
	TweenService:Create(light, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		FillTransparency = 1,
		OutlineTransparency = 1,
	}):Play()
	DebrisService:AddItem(light, life + 0.05)
end

-- The middle and the size of what is seen for `target`; hidden parts do not count.
function Stage.box(target: Model): (Vector3, Vector3)
	local body = Souls.bodyOf(target)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in body:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 then
			local frame, half = part.CFrame, part.Size / 2
			local x, y, z = frame.XVector * half.X, frame.YVector * half.Y, frame.ZVector * half.Z
			local reach = x:Abs() + y:Abs() + z:Abs()
			low, high = low:Min(frame.Position - reach), high:Max(frame.Position + reach)
		end
	end
	if low.X > high.X then
		local frame, size = body:GetBoundingBox()
		return frame.Position, size
	end
	return (low + high) / 2, high - low
end

return Stage
