--!strict
-- What the show of Zero Second stands on: copies of the uploaded pieces that belong to no hand (cuts, echoes, stones),
-- kept for reuse, and a clock for things that last a while.
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponModels = require(Client.WeaponModels)

local Stage = {}

Stage.GLOW = Color3.fromRGB(150, 235, 255) -- a second that stands still
Stage.LANDED = Color3.fromRGB(255, 62, 104) -- and the instant it lands

local ID = "ZeroSecond"
local NAMES = { "Line", "Scar", "Spark", "Flare", "Echo", "Blade", "Hilt", "Shoulder", "Stone1", "Stone2", "Stone3" }
for i = 1, 6 do
	table.insert(NAMES, `Slash{i}`)
	table.insert(NAMES, `Shard{i}`)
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
	if not WeaponModels.load(ID) then
		return
	end
	local shown: { Piece } = {}
	for _, name in
		{ "Slash3", "Shard3", "Line", "Scar", "Spark", "Flare", "Echo", "Stone1", "Blade", "Hilt", "Shoulder" }
	do
		local piece = Stage.take(name)
		if piece then
			piece.part.Transparency = 0.98
			piece.part.CFrame = Stage.at(piece, CFrame.new(), 0.2)
			table.insert(shown, piece)
		end
	end
	Stage.run(8, function()
		for i, piece in shown do
			piece.part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new((i - 6) * 0.5, 0, -6)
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
