--!strict
-- The glowing spirits of the best weapons: real 3D creatures (Client.WeaponModels, so nothing is uploaded) that rise out
-- of a power, strike, and break into flame. Only tiers 9 and 10 have one, and no two are alike. Cosmetic and local.
-- `prepare` is called every frame while such a weapon is in hand; the models stay loaded for a while after that.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Parent.FireballFx.Kit)
local WeaponModels = require(script.Parent.Parent.WeaponModels)

local Spirits = {}

-- Models face +Z. `lower` is a jaw that turns about `hinge` (studs at scale 1).
type Spirit = { upper: string, lower: string?, hinge: Vector3? }
Spirits.OF = {
	doji = { upper = "oni_skull", lower = "oni_jaw", hinge = Vector3.new(0, -0.28, -0.02) }, -- Shuten-doji's head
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

type Rig = { folder: Folder, upper: Model, lower: Model? }
local rigs: { [string]: Rig } = {}
local making: { [string]: boolean } = {}
local used: { [string]: number } = {}

local function make(id: string, spirit: Spirit)
	if not WeaponModels.load(spirit.upper) or (spirit.lower and not WeaponModels.load(spirit.lower)) then
		return -- not allowed here: the power goes on without its spirit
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
	rigs[id] = { folder = folder, upper = upper, lower = lower }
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

local RISE, GAPE = 0.8, 0.2 -- seconds before the bite: the head starts to rise; it begins to fall
local HOLD, BREAK = 0.2, 0.3 -- seconds after the bite: the jaws stay shut; then it falls apart

-- A giant head rises out of the ground beyond `center`, opens its jaws and falls on `center`, biting shut `land`
-- seconds from now. It looks back at the wielder (`look` is the wielder's way), so its face is always seen.
function Spirits.bite(
	id: string,
	center: Vector3,
	look: Vector3,
	size: number,
	land: number,
	color: Color3,
	scale: number
)
	local spirit = Spirits.OF[id]
	task.delay(land - RISE, function()
		local rig = rigs[id]
		local hinge = spirit and spirit.hinge
		if not (hinge and rig and rig.lower) then
			return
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
					part.Parent = model
					table.insert(pieces, { part = part, size = part.Size, jaw = from == rig.lower })
				end
			end
		end
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows = color, 2, 24, false
		light.Parent = pieces[1].part
		model.Parent = Kit.folder()

		local ground = Kit.ground(center)
		local far = ground + look * size * 2.2
		local flames: { Kit.Unit } = {}
		for _ = 1, 3 do
			table.insert(flames, Kit.stream(FLAME, CFrame.new(far), color, size / 3, 26 * scale))
		end
		local head = CFrame.new(far)
		local t = 0
		local dissolved = false
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt)
			t += dt
			local rise = smooth(t / (RISE - GAPE - 0.1))
			local fall = math.clamp((t - (RISE - GAPE)) / GAPE, 0, 1)
			fall = fall * fall
			local over = math.max(t - RISE - HOLD, 0) / BREAK
			if over >= 1 then
				connection:Disconnect()
				model:Destroy()
				return
			end
			-- up out of the ground, leaning back to gape, then forward and down on the prey
			local up = far + Vector3.new(0, size * (4.2 * rise - 1.6), 0)
			local down = ground + look * size * 0.7 + Vector3.new(0, size * 1.5, 0)
			local at = up:Lerp(down, fall) + Vector3.new(0, math.sin(fall * math.pi) * size * 0.35, 0)
			local pitch = -14 * rise * (1 - fall) + 24 * fall
			head = CFrame.lookAt(at, at + look) * CFrame.Angles(math.rad(pitch), 0, 0)
			local open = 46 * smooth((t - 0.12) / 0.4) * (1 - smooth((fall - 0.55) / 0.45))
			local s = size * (0.35 + 0.65 * rise) * (1 + over * 0.18)
			local jaw = CFrame.new(hinge * s) * CFrame.Angles(math.rad(open), 0, 0) * CFrame.new(-hinge * s)
			for _, piece in pieces do
				piece.part.Size = piece.size * s
				piece.part.CFrame = if piece.jaw then head * jaw else head
				piece.part.Transparency = math.max(over, 1 - rise * 3)
			end
			light.Brightness = 2 * (1 - over)
			for i, flame in flames do -- the mane burns
				flame.attachment.WorldCFrame = head
					* CFrame.new((i - 2) * s * 1.1, s * (1.5 - math.abs(i - 2) * 0.7), -s * 0.6)
			end
			if over > 0 and not dissolved then
				dissolved = true
				for _, flame in flames do
					Kit.finish(flame)
				end
				for i = -1, 1 do
					local spot = head * CFrame.new(i * s * 0.9, s * (0.7 - math.abs(i) * 0.4), 0)
					Kit.burst(ASH, spot, color, size / 4, math.ceil(14 * scale))
					Kit.burst(SPARK, spot, color, 1, math.ceil(26 * scale))
				end
			end
		end)
	end)
end

return Spirits
