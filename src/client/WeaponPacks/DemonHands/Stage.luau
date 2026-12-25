--!strict
-- What the show of the Demon Hands stands on: copies of the uploaded pieces that belong to no hand (arms, fists, stone),
-- kept for reuse, and a clock for things that last a while.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponModels = require(Client.WeaponModels)

local Stage = {}

Stage.GLOW = Color3.fromRGB(232, 38, 63)
Stage.EMBER = Color3.fromRGB(255, 122, 46)
Stage.DEEP = Color3.fromRGB(58, 8, 22)

local ID = "DemonHands"
local NAMES = { "Arm", "ArmL", "Fist", "FistL", "Digit", "Talon", "Fangs", "Shard", "Tail" }
local WORN = { "Gauntlet", "GauntletL" } -- what is on the fists: only shown here to have their skins drawn in time
-- spare copies made at the start, so that the storm need not make them all in one frame
local STORE: { [string]: number } =
	{ Fist = 16, FistL = 16, Shard = 40, Digit = 26, Talon = 26, Fangs = 7, Arm = 3, ArmL = 3 }
local KEEP = 60 -- spare copies of one piece

export type Piece = { name: string, part: MeshPart, middle: Vector3, full: Vector3, size: number }

local templates: { [string]: Piece } = {}
local spare: { [string]: { Piece } } = {}

local function build(): boolean
	if next(templates) then
		return true
	end
	local only: { [string]: boolean } = {}
	for _, list in { NAMES, WORN } do
		for _, name in list do
			only[name] = true
		end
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

-- How strong the weapon's lights are at this hour: full at night, none by day, where they would only paint the ground orange.
-- At low graphics quality the engine smears a light over far more ground than its range, so there it is a third as strong.
function Stage.dusk(): number
	local night = math.clamp(math.abs(Lighting.ClockTime - 12) - 5.2, 0, 1)
	return if Players.LocalPlayer:GetAttribute("QualityTier") == "Ultra" then night else night * 0.3
end

-- The cracks and eyes of the skins burn brighter at night (`EmissiveStrength` in Skins.model.json is for the day). Only
-- they do: the rest of a skin has no light of its own.
local BURN = { 2.1, 7 }
local burning: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
function Stage.burn(part: BasePart)
	local night = math.clamp((math.abs(Lighting.ClockTime - 12) - 5.4) / 0.8, 0, 1)
	local want = BURN[1] + (BURN[2] - BURN[1]) * night
	if math.abs((burning[part] or BURN[1]) - want) < 0.1 then
		return
	end
	local skin = part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		burning[part], skin.EmissiveStrength = want, want
	end
end

-- A soft red light, so that the dark skins can be read at night.
function Stage.light(host: BasePart | Terrain, offset: Vector3, range: number): PointLight
	local spot = Instance.new("Attachment")
	spot.Name, spot.Position = "DemonLight", offset
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 128, 112), range, 0, false
	light.Parent = spot
	spot.Parent = host
	return light
end

local AWAY = CFrame.new(0, 3000, 0)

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
	Stage.burn(got.part)
	got.part.CFrame = AWAY -- until its user places it: a spare piece still stands where it was used last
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

-- Whether something at `position` leaves the view free. A skin is either there or gone: half see-through it looks like
-- cut glass.
function Stage.clear(position: Vector3, least: number): boolean
	return (position - workspace.CurrentCamera.CFrame.Position).Magnitude > least
end

-- Draws one of each of `names` before the eye for a while, as good as invisible: a skin that was never drawn is plain
-- white for its first second.
function Stage.show(names: { string }, seconds: number)
	local shown: { Piece } = {}
	for _, name in names do
		local piece = Stage.take(name)
		if piece then
			piece.part.Transparency = 0.98
			table.insert(shown, piece)
		end
	end
	Stage.run(seconds, function()
		for i, piece in shown do
			piece.part.CFrame = workspace.CurrentCamera.CFrame * CFrame.new((i - #shown / 2) * 0.9, 0, -6)
		end
	end, function()
		for _, piece in shown do
			Stage.give(piece)
		end
	end)
end

-- The skins of the two gauntlets, a moment before they are put on.
function Stage.ready()
	Stage.show(WORN, 1.5)
end

-- Loads everything early and fills the store, one copy a frame.
function Stage.warm()
	if not WeaponModels.load(ID) then
		return
	end
	Stage.show(NAMES, 8)
	Stage.show(WORN, 8)
	for name, many in STORE do
		for _ = 1, many do
			local from = templates[name]
			if from then
				table.insert(spare[name], {
					name = name,
					part = from.part:Clone(),
					middle = from.middle,
					full = from.full,
					size = 1,
				})
			end
			task.wait()
		end
	end
end

return Stage
