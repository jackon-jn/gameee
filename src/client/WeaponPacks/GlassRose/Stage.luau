--!strict
-- What the show of the Glass Rose stands on: copies of the uploaded pieces that belong to no hand (thorns, stems, roses,
-- petals, panes, shards), kept for reuse, and a clock for things that last a while.
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponModels = require(Client.WeaponModels)

local Stage = {}

Stage.GLOW = Color3.fromRGB(255, 128, 160)
Stage.DEEP = Color3.fromRGB(94, 9, 42)
Stage.STEM = Color3.fromRGB(12, 62, 46)

local ID = "GlassRose"
local NAMES = {
	"Frame",
	"PaneRose",
	"PaneWine",
	"PaneClear",
	"Stem",
	"StemTip",
	"Bud",
	"Bloom",
	"PetalA",
	"PetalB",
	"PetalC",
	"PetalEdge",
	"Splinter",
	"SplinterClear",
}
for i = 1, 6 do
	table.insert(NAMES, `Lance{i}`)
end
local SHINE = 1.4 -- EmissiveStrength in Skins.model.json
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
	Stage.tint(got, Color3.new(1, 1, 1))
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
	for _, skin in (script.Parent :: any).Skins:GetChildren() do -- one task each: together they wait for one another
		task.spawn(pcall, ContentProvider.PreloadAsync, ContentProvider, { skin })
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
	Stage.run(20, function()
		for i, piece in shown do
			local place = workspace.CurrentCamera.CFrame * CFrame.new((i % 8 - 3.5) * 0.7, i // 8 - 1.2, -7)
			piece.part.CFrame = Stage.at(piece, place, 0.4)
		end
	end, function()
		for _, piece in shown do
			Stage.give(piece)
		end
	end)
end

-- Colours the glass of a piece; white gives it its own colour back.
function Stage.tint(piece: Piece, color: Color3)
	local skin = piece.part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		skin.Color = color
	end
end

-- How brightly a piece shines: 1 is its own skin.
function Stage.shine(piece: Piece, level: number)
	local skin = piece.part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		skin.EmissiveStrength = SHINE * level
	end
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
