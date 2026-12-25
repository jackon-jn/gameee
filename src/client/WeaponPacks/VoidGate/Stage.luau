--!strict
-- What the show of the Void Gate stands on: copies of the uploaded pieces (doors, sky, cuts, and the scythe itself for
-- what comes out of a far door), kept for reuse, and a clock for things that last a while.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponModels = require(Client.WeaponModels)
local Pieces = require(script.Parent.Pieces)

local Stage = {}

Stage.GLOW = Color3.fromRGB(64, 230, 217)
-- what the doors throw on the ground: the turquoise of their rims would turn grass bright green
Stage.LIGHT = Color3.fromRGB(140, 104, 255)
Stage.DEEP = Color3.fromRGB(16, 22, 58)

local ID = "VoidGate"
-- The scythe in twelve pieces, the tip of the blade first.
Stage.SCYTHE = {
	"Blade6",
	"Blade5",
	"Blade4",
	"Blade3",
	"Blade2",
	"Blade1",
	"Head",
	"Orb",
	"Pane",
	"ShardA",
	"ShardB",
	"Haft",
}
local NAMES = { "Band", "Gate", "LidLeft", "LidRight", "Sky", "Splinter", "Door1", "Door2", "Door3", "Door4" }
table.move(Stage.SCYTHE, 1, #Stage.SCYTHE, #NAMES + 1, NAMES)
for i = 1, 8 do
	table.insert(NAMES, `Cut{i}`)
	table.insert(NAMES, `Ring{i}`)
end
local KEEP = 160 -- spare copies of one piece
local DOORS = 12 -- copies of a door made ready early: seven stand round one enemy, more for the others

export type Piece = { name: string, part: MeshPart, middle: Vector3, full: Vector3, size: number, veil: number }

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
			local veil = (part:GetAttribute("Veil") :: number?) or 0
			templates[part.Name] =
				{ name = part.Name, part = part, middle = middle, full = part.Size, size = 1, veil = veil }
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
		piece = {
			name = name,
			part = from.part:Clone(),
			middle = from.middle,
			full = from.full,
			size = 1,
			veil = from.veil,
		}
	end
	local got = piece :: Piece
	got.part.Transparency = got.veil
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

-- The pictures of one moving thing, all taken at once: a piece that is put back into the world is not drawn in its first
-- frame, so swapping them by take and give flickers.
function Stage.reel(name: string, amount: number): { Piece }
	local reel: { Piece } = {}
	for i = 1, amount do
		local piece = Stage.take(`{name}{i}`)
		if piece then
			table.insert(reel, piece)
		end
	end
	return reel
end

-- Picture `now` of a reel; the others wait at `at` as specks nobody can see.
function Stage.show(reel: { Piece }, now: number, at: CFrame): Piece?
	for i, piece in reel do
		if i ~= now then
			piece.part.CFrame = Stage.at(piece, at, 0)
		end
	end
	return reel[now]
end

-- Loads the pieces early and draws one of each before the eye, as good as invisible: a skin that was never drawn is plain
-- white for the first seconds.
function Stage.warm()
	-- The loader fetches one piece after the other, which took 20 s for these 38. Asked for all at once they are here in
	-- about a second, and the loader finds them ready.
	for _, piece in Pieces do
		task.spawn(pcall, function()
			AssetService
				:CreateMeshPartAsync(
					Content.fromAssetId(piece.mesh),
					{ CollisionFidelity = Enum.CollisionFidelity.Box }
				)
				:Destroy()
		end)
	end
	for _, skin in ((script.Parent :: any).Skins :: Instance):GetChildren() do
		task.spawn(pcall, function()
			ContentProvider:PreloadAsync({ skin })
		end)
	end
	if not (WeaponModels.load(ID) and build()) then
		return
	end
	local shown: { Piece } = {}
	for _, name in NAMES do
		for _ = 1, if name == "Sky" or string.find(name, "^Door") then DOORS else 1 do
			local piece = Stage.take(name)
			if piece then
				piece.part.Transparency = 0.98
				table.insert(shown, piece)
			end
		end
	end
	Stage.run(12, function()
		for i, piece in shown do
			local place = CFrame.new(i % 12 * 0.5 - 2.7, i // 12 * 0.4 - 1.5, -7)
			piece.part.CFrame = Stage.at(piece, workspace.CurrentCamera.CFrame * place, 0.15)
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
