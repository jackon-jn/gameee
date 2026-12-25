--!strict
-- What the show of Heaven's Harp stands on: copies of the uploaded pieces that belong to no hand (waves, rings, the wall), kept
-- for reuse, and a clock for things that last a while.
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponModels = require(Client.WeaponModels)

local Stage = {}

Stage.GLOW = Color3.fromRGB(63, 224, 240)
Stage.DEEP = Color3.fromRGB(11, 90, 120)
Stage.PALE = Color3.fromRGB(206, 250, 252)
Stage.IVORY = Color3.fromRGB(255, 240, 226)
Stage.GOLD = Color3.fromRGB(255, 184, 72) -- the second colour: what a note strikes, never the strings
Stage.AMBER = Color3.fromRGB(134, 66, 12) -- under the gold, as DEEP is under the cyan

local ID = "HeavensHarp"
local NAMES = { "Surf", "SurfStrings", "Fork", "Belly", "Post", "Arc", "Yoke", "Hoop", "HoopTrim" }
for _, name in { "Strand1", "Strand2", "Strand3", "Strand4", "Body", "WingR", "WingL", "GlassTop", "GlassLow", "Eye" } do
	table.insert(NAMES, name)
end
local KEEP = 60 -- spare copies of one piece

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

-- A copy of piece `name`, shown, in its own colour or in `color`; nil while the weapon's model is not loaded.
function Stage.take(name: string, color: Color3?): Piece?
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
	got.part.Color = color or templates[name].part.Color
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

-- A struck string between two points: it swings in 1 to 4 bellies, is thick in the middle and runs out to a point at both
-- ends, with a deep one behind it that keeps it readable on bright grass.
export type Strand = { bright: Piece, dark: Piece }

function Stage.strand(bellies: number, color: Color3?): Strand?
	local name = `Strand{bellies}`
	local bright, dark = Stage.take(name, color), Stage.take(name, Stage.DEEP)
	if bright and dark then
		return { bright = bright, dark = dark }
	end
	return nil
end

-- Hangs it from `a` to `b`, `wide` studs of swing from side to side and `bend` studs bowed towards `up`; small numbers make
-- a thin straight line. `shown` is 0 to 1.
function Stage.lay(strand: Strand, a: Vector3, b: Vector3, up: Vector3, wide: number, bend: number, shown: number)
	local long = (b - a).Magnitude
	if long < 0.1 or shown < 0.02 then
		strand.bright.part.Transparency, strand.dark.part.Transparency = 1, 1
		return
	end
	local frame = CFrame.lookAt((a + b) / 2, b, up)
	local by = Vector3.new(math.max(wide, 0.25), math.max(bend, 0.25), long)
	strand.bright.part.CFrame = Stage.stretch(strand.bright, frame, by)
	strand.dark.part.CFrame = Stage.stretch(strand.dark, frame, by * Vector3.new(1.16, 1.13, 0.98))
	strand.bright.part.Transparency = 1 - shown
	strand.dark.part.Transparency = 1 - 0.7 * shown
end

function Stage.cut(strand: Strand)
	Stage.give(strand.bright)
	Stage.give(strand.dark)
end

-- How far a struck string still swings: 1 at `age` 0, nothing after `life`, never quite flat in between.
function Stage.ring(age: number, life: number): number
	return (0.45 + 0.55 * math.abs(math.cos(age * 30))) * (1 - math.clamp(age / life, 0, 1)) ^ 1.4
end

-- Loads the pieces early and draws one of each before the eye, as good as invisible: a skin that was never drawn is plain
-- white for the first seconds, and a mesh is a block.
function Stage.warm()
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
			piece.part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(i % 7 - 3, 0, -6)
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

return Stage
