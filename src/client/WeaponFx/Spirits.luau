--!strict
-- The glowing spirits of the best weapons: real 3D creatures (Client.WeaponModels, so nothing is uploaded) that rise out
-- of a power, strike, and break into flame. Only tiers 9 and 10 have one, and no two are alike. Cosmetic and local.
-- `prepare` is called every frame while such a weapon is in hand; the models stay loaded for a while after that.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local Spirits = {}

-- Models face +Z. `lower` is a jaw that turns about `hinge` (studs at scale 1).
type Spirit = { upper: string, lower: string?, hinge: Vector3?, stone: string? } -- `stone`: what it breaks out of the ground
Spirits.OF = {
	doji = { upper = "oni_skull", lower = "oni_jaw", hinge = Vector3.new(0, -0.02, -0.12), stone = "rock" }, -- Shuten-doji's head
} :: { [string]: Spirit }
-- Loose things a weapon throws: loaded the same way, but plain matter and no creature.
Spirits.THROWN = {
	baize = { upper = "page" },
} :: { [string]: Spirit }

local KEPT = 30 -- seconds the models stay loaded after the weapon was last in hand
local SPARE_AFTER = 3 -- seconds after which a spirit may go when mesh memory is full
local WARM = Color3.new(1, 0.86, 0.82) -- laid over the model's own colours, so horns and teeth do not wash out

local FLAME: Kit.Spec = {
	texture = Kit.T.flameLoop,
	size = { 2.2, 3.6, 0.8 },
	life = { 0.3, 0.6 },
	speed = { 5, 14 },
	spread = 32,
	accel = Vector3.new(0, 14, 0),
	rot = { -20, 20 },
	emission = 0.7,
	brightness = 2.5,
	shades = { 0.25, 0, -0.55 },
	alpha = { 0.6, 0.15, 1 },
	flipbook = false,
}
Spirits.FLAME = FLAME
local ASH: Kit.Spec = { -- what is left of it, blown apart: many small soft puffs
	texture = Kit.T.smoke,
	size = { 1.4, 2.6, 3.4 },
	life = { 0.3, 0.7 },
	speed = { 6, 20 },
	spread = 180,
	drag = 4,
	accel = Vector3.new(0, 8, 0),
	rot = { 0, 360 },
	rotSpeed = { -60, 60 },
	emission = 0.6,
	brightness = 1.8,
	shades = { 0.1, -0.2, -0.6 },
	alpha = { 0.35, 0.65, 1 },
}
local SPARK: Kit.Spec = {
	texture = Kit.T.dot,
	size = { 0.35, 0.22, 0 },
	life = { 0.4, 1 },
	speed = { 14, 44 },
	spread = 180,
	drag = 3,
	accel = Vector3.new(0, 6, 0),
	emission = 1,
	brightness = 5,
}

type Rig = { folder: Folder, upper: Model, lower: Model?, stone: Model? }
local rigs: { [string]: Rig } = {}
local making: { [string]: boolean } = {}
local used: { [string]: number } = {}

local function make(id: string, spirit: Spirit)
	if not WeaponModels.load(spirit.upper) or (spirit.lower and not WeaponModels.load(spirit.lower)) then
		return -- not allowed here: the power goes on without its spirit
	end
	if spirit.stone then
		WeaponModels.load(spirit.stone) -- without it there are simply no stones
	end
	-- a copy that stays in the game keeps WeaponModels from forgetting the meshes
	local folder = Instance.new("Folder")
	folder.Name = `Spirit_{id}`
	local root = Instance.new("Part")
	root.Anchored = true
	root.Parent = folder
	folder.Parent = ReplicatedStorage
	local upper = WeaponModels.attach(spirit.upper, root, CFrame.new(), folder)
	local lower = if spirit.lower then WeaponModels.attach(spirit.lower, root, CFrame.new(), folder) else nil
	if not upper or (spirit.lower and not lower) then
		folder:Destroy()
		return
	end
	local stone = if spirit.stone then WeaponModels.attach(spirit.stone, root, CFrame.new(), folder) else nil
	rigs[id] = { folder = folder, upper = upper, lower = lower, stone = stone }
	while os.clock() - used[id] < KEPT and rigs[id] do
		task.wait(1)
	end
	rigs[id] = nil
	folder:Destroy()
end

-- Mesh memory is full: the spirit that waited longest goes, unless its weapon was in hand a moment ago.
WeaponModels.spare = function(): boolean
	local oldest: string? = nil
	for id in rigs do
		if os.clock() - used[id] > SPARE_AFTER and (not oldest or used[id] < used[oldest]) then
			oldest = id
		end
	end
	if not oldest then
		return false
	end
	rigs[oldest].folder:Destroy()
	rigs[oldest] = nil
	used[oldest] = -math.huge -- it may be made again at the next draw
	return true
end

-- Loads the spirit of weapon `id`, if it has one.
function Spirits.prepare(id: string)
	local spirit = Spirits.OF[id] or Spirits.THROWN[id]
	if not spirit then
		return
	end
	used[id] = os.clock()
	if making[id] then
		return
	end
	making[id] = true
	task.spawn(function()
		make(id, spirit)
		if used[id] and os.clock() - used[id] < KEPT then
			return -- could not be made: never try again
		end
		making[id] = nil
	end)
end

-- True once the spirit of weapon `id` can be shown, or when it has none.
function Spirits.ready(id: string): boolean
	return Spirits.OF[id] == nil or rigs[id] ~= nil
end

-- A loose broken stone about one stud across, for the caller to colour, move and destroy.
function Spirits.stone(id: string): MeshPart?
	local rig = rigs[id]
	local from = rig and rig.stone and rig.stone:FindFirstChildWhichIsA("MeshPart")
	if not from then
		return nil
	end
	local stone = from:Clone()
	stone:ClearAllChildren()
	stone.Anchored = true
	stone.CastShadow = false
	stone.Material = Enum.Material.Slate
	return stone
end

-- A copy of what weapon `id` throws, `size` times its own size, for the caller to move (PivotTo) and destroy.
function Spirits.copy(id: string, size: number): Model?
	local rig = rigs[id]
	if not rig then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Thrown"
	model.WorldPivot = CFrame.new()
	for _, child in rig.upper:GetChildren() do
		if child:IsA("MeshPart") then
			local part = child:Clone()
			part:ClearAllChildren()
			part.Anchored = true
			part.Size *= size
			part.CFrame = CFrame.new()
			part.Parent = model
		end
	end
	model.Parent = Kit.folder()
	return model
end

type Piece = { part: MeshPart, size: Vector3, jaw: boolean }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- A see-through copy of a spirit's head. `pose` puts it at `frame`, `s` studs a unit, its jaw `open` degrees and `clear`
-- see-through; `gone` moves the jaw away from the head (studs) when the head was cut in two.
type Head = {
	pose: (frame: CFrame, s: number, open: number, clear: number, gone: Vector3?) -> (),
	light: PointLight,
	destroy: () -> (),
}
local function raise(id: string, color: Color3): Head?
	local spirit, rig = Spirits.OF[id], rigs[id]
	local hinge = spirit and spirit.hinge
	if not (hinge and rig and rig.lower) then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Spirit"
	local pieces: { Piece } = {}
	for _, from in { rig.upper, rig.lower } do
		for _, child in from:GetChildren() do
			if child:IsA("MeshPart") then
				local part = child:Clone()
				part:ClearAllChildren()
				part.Anchored = true
				part.CastShadow = false
				part.Material = Enum.Material.Neon
				part.Color = WARM
				part.Transparency = 1
				part.Parent = model
				table.insert(pieces, { part = part, size = part.Size, jaw = from == rig.lower })
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = color, 0, 26, false
	light.Parent = pieces[1].part
	model.Parent = Kit.folder()
	return {
		light = light,
		pose = function(frame, s, open, clear, gone)
			local jaw = frame * CFrame.new(hinge * s) * CFrame.Angles(math.rad(open), 0, 0) * CFrame.new(-hinge * s)
			if gone then
				jaw += gone
			end
			for _, piece in pieces do
				piece.part.Size = piece.size * s
				piece.part.CFrame = if piece.jaw then jaw else frame
				piece.part.Transparency = clear
			end
		end,
		destroy = function()
			model:Destroy()
		end,
	}
end

local function dissolve(head: CFrame, s: number, color: Color3, scale: number)
	for i = -1, 1 do
		local spot = head * CFrame.new(i * s * 0.9, s * (0.7 - math.abs(i) * 0.4), 0)
		Kit.burst(ASH, spot, color, s / 4, math.ceil(14 * scale))
		Kit.burst(SPARK, spot, color, 1, math.ceil(26 * scale))
	end
end

local PREY_TAGS = { "Enemy", "TrainingDummy" }

-- Everyone a head may swallow within `range` of `center`, nearest first; never the player at this screen.
local function preyNear(center: Vector3, range: number): { Model }
	local me = Players.LocalPlayer.Character
	local found: { Model } = {}
	local far: { [Model]: number } = {}
	local function try(model: Instance?)
		if model and model:IsA("Model") and model ~= me and not far[model] and model:IsDescendantOf(workspace) then
			local gap = (model:GetPivot().Position - center) * Vector3.new(1, 0.5, 1)
			if gap.Magnitude <= range then
				far[model] = gap.Magnitude
				table.insert(found, model)
			end
		end
	end
	for _, tag in PREY_TAGS do
		for _, model in CollectionService:GetTagged(tag) do
			try(model)
		end
	end
	for _, player in Players:GetPlayers() do
		try(player.Character)
	end
	table.sort(found, function(a, b)
		return far[a] < far[b]
	end)
	return found
end

local inside: { [Instance]: boolean } = {} -- parts hidden in a mouth now

-- Hides `model` on this screen while it is inside a closed mouth: at most `seconds`, and only while it stays within
-- `range` of where it was taken. Its real body stays where it is.
local function swallow(model: Model, seconds: number, range: number)
	local before: { [BasePart]: number } = {}
	for _, item in model:GetDescendants() do
		if (item:IsA("BasePart") or item:IsA("Decal")) and not inside[item] then
			local seen = item :: BasePart -- a decal has the same property
			before[seen] = seen.LocalTransparencyModifier
			seen.LocalTransparencyModifier = 1
			inside[seen] = true
		end
	end
	local from, began = model:GetPivot().Position, os.clock()
	task.spawn(function()
		while os.clock() - began < seconds and model.Parent do
			if (model:GetPivot().Position - from).Magnitude > range then
				break
			end
			task.wait()
		end
		for item, value in before do
			inside[item] = nil
			item.LocalTransparencyModifier = value
		end
	end)
end

local FORM = 1.15 -- seconds before the jaws shut that the head starts to gather in the air
local DROP, SCOOP = 0.24, 0.42 -- it falls behind the prey with its jaw on the ground; it slides over the prey and shuts
local GULP, BREAK = 0.75, 0.35 -- seconds after: it throws its head back and swallows; then it bursts
local GHOST, SOLID = 0.4, 0.16 -- how much of the world shows through it: gathering, and shut round its prey
local GAPE = 68 -- degrees the upper head tilts back while the jaw lies on the ground

-- A giant ghostly head gathers in the air beyond the prey nearest to `center`, opens its mouth, falls behind the prey
-- with its jaw along the ground, slides the prey onto its tongue and shuts `land` seconds from now. The prey is gone
-- inside while the head tips back and swallows; then the head bursts and the prey is there again. The head looks back at
-- the wielder (`look` is the wielder's way), so the open mouth is seen, and it never comes between wielder and camera.
function Spirits.engulf(
	id: string,
	center: Vector3,
	look: Vector3,
	size: number,
	land: number,
	color: Color3,
	scale: number
)
	task.delay(land - FORM, function()
		local spirit = raise(id, color)
		if not spirit then
			return
		end
		local range = size * 1.1
		local nearest = preyNear(center, size * 2.6)[1]
		local ground = Kit.ground(if nearest then nearest:GetPivot().Position else center)
		local up = Vector3.yAxis
		local high = ground + look * size * 2 + up * size * 3
		local behind = ground + look * size * 1.75 + up * size * 1.12
		local over = ground + look * size * 0.62 + up * size * 1.12
		local flames: { Kit.Unit } = {}
		for _ = 1, 3 do
			table.insert(flames, Kit.stream(FLAME, CFrame.new(high), color, size / 3.4, 24 * scale))
		end
		local t = 0
		local shut, done = false, false
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt)
			t += dt
			local gather = FORM - DROP - SCOOP
			local form = smooth(t / gather)
			local drop = math.clamp((t - gather) / DROP, 0, 1) ^ 2
			local scoop = math.clamp((t - gather - DROP) / SCOOP, 0, 1)
			local gulp = math.clamp((t - FORM) / GULP, 0, 1)
			local gone = math.max(t - FORM - GULP, 0) / BREAK
			if gone >= 1 then
				connection:Disconnect()
				spirit.destroy()
				return
			end
			-- the mouth: wide open in the air, wider on the ground, snapped shut at the end of the slide
			local bite = 1 - smooth((scoop - 0.45) / 0.55)
			local gape = GAPE * smooth((t - 0.08) / 0.4) * bite
			local back = 34 * smooth(gulp / 0.45) * (1 - 0.6 * smooth((gulp - 0.6) / 0.4)) -- head thrown back
			local at = high:Lerp(behind, drop):Lerp(over, scoop * scoop) + up * size * 0.75 * smooth(gulp / 0.5)
			local frame = CFrame.lookAt(at, at + look)
				* CFrame.Angles(math.rad(16 * form * (1 - drop) - gape * 0.9 - back), 0, 0)
			local swell = if shut then math.sin(gulp * math.pi * 3) * 0.05 * (1 - gulp) else 0
			local s = size * (0.5 + 0.5 * form) * (1 + swell + gone * 0.25)
			local clear = GHOST + (SOLID - GHOST) * scoop
			clear += (1 - clear) * math.max(gone, 1 - form)
			spirit.pose(frame, s, gape, clear)
			spirit.light.Brightness = (1.5 + (if shut then 4 * (1 - gulp) else 0)) * form * (1 - gone)
			for i, flame in flames do -- its hair burns, and streams behind it in the fall
				flame.attachment.WorldCFrame = frame
					* CFrame.new((i - 2) * s * 1.1, s * (1.4 - math.abs(i - 2) * 0.7), -s * 1.1)
			end
			if not shut and scoop > 0.86 then
				shut = true
				for _, model in preyNear(ground, range) do
					swallow(model, SCOOP * 0.14 + GULP + 0.06, range)
				end
				Kit.burst(SPARK, CFrame.new(ground + up * size * 0.6), color, 1, math.ceil(24 * scale))
			end
			if gone > 0 and not done then
				done = true
				for _, flame in flames do
					Kit.finish(flame)
				end
				Kit.burst(FLAME, CFrame.new(ground), color, size / 3, math.ceil(16 * scale))
				dissolve(frame, s, color, scale)
			end
		end)
	end)
end

local SPLIT = 0.6 -- seconds the two halves take to fall apart

-- The head rises out of the ground at `ground`, looks at the wielder and roars; `cut` seconds from now it is cut in two
-- and its halves slide apart as they burn away. `look` is the wielder's way.
function Spirits.behead(
	id: string,
	ground: Vector3,
	look: Vector3,
	size: number,
	cut: number,
	color: Color3,
	scale: number
)
	local spirit = raise(id, color)
	if not spirit then
		return
	end
	local side = look:Cross(Vector3.yAxis)
	local flame = Kit.stream(FLAME, CFrame.new(ground), color, size / 3.4, 40 * scale)
	local t, fallen = 0, false
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local rise = 1 - (1 - math.clamp(t / (cut * 0.55), 0, 1)) ^ 3
		local gone = math.max(t - cut, 0) / SPLIT
		if gone >= 1 then
			connection:Disconnect()
			spirit.destroy()
			return
		end
		local roar = smooth((t - cut * 0.4) / 0.25)
		local shake = roar * (1 - math.min(gone * 4, 1)) * size * 0.025
		local slide = 1 - (1 - gone) ^ 2
		local at = ground
			+ Vector3.new(0, size * (-1.6 + 3 * rise), 0)
			+ side * math.sin(t * 70) * shake
			+ (side * 0.5 + Vector3.new(0, 0.28, 0)) * size * slide
		local frame = CFrame.lookAt(at, at + look) * CFrame.Angles(math.rad(-22 * roar), 0, math.rad(-14 * slide))
		local jawGone = (side * -1.1 + Vector3.new(0, -0.7, 0)) * size * slide
		spirit.pose(frame, size, 58 * roar, 1 - (1 - GHOST) * math.min(rise * 1.3, 1) * (1 - gone), jawGone)
		spirit.light.Brightness = 3 * rise * (1 - gone)
		flame.attachment.WorldCFrame = frame * CFrame.new(0, size * 0.9, -size)
		if gone > 0 and not fallen then
			fallen = true
			Kit.finish(flame)
			dissolve(frame, size, color, scale)
		end
	end)
end

return Spirits
