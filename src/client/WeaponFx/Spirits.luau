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

local FORM, DIVE = 0.75, 0.24 -- seconds before the jaws shut: the head gathers in the air; it begins to dive
local HOLD, BREAK = 0.32, 0.35 -- seconds after: the prey is inside the closed head; then the head bursts
local GHOST = 0.42 -- how much of the world shows through it

-- A giant ghostly head gathers in the air beyond `center`, gapes, dives and takes in all that stands there: the jaws
-- shut round it `land` seconds from now, and it burns inside until the head bursts. The head looks back at the wielder
-- (`look` is the wielder's way), so its face is always seen, and it never comes between the wielder and the camera.
function Spirits.engulf(
	id: string,
	center: Vector3,
	look: Vector3,
	size: number,
	land: number,
	color: Color3,
	scale: number
)
	local spirit = Spirits.OF[id]
	task.delay(land - FORM, function()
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

		local ground = Kit.ground(center)
		local high = ground + look * size * 1.7 + Vector3.new(0, size * 3.3, 0)
		local low = ground + look * size * 0.15 + Vector3.new(0, size * 1.05, 0) -- the prey stands in its mouth
		local flames: { Kit.Unit } = {}
		for _ = 1, 3 do
			table.insert(flames, Kit.stream(FLAME, CFrame.new(high), color, size / 3, 26 * scale))
		end
		local t = 0
		local shut, dissolved = false, false
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt)
			t += dt
			local form = smooth(t / (FORM - DIVE))
			local dive = math.clamp((t - (FORM - DIVE)) / DIVE, 0, 1)
			dive *= dive
			local over = math.max(t - FORM - HOLD, 0) / BREAK
			if over >= 1 then
				connection:Disconnect()
				model:Destroy()
				return
			end
			-- it draws back and gapes, then falls mouth first; the jaws close only when the prey is inside
			local at = high:Lerp(low, dive) + Vector3.new(0, size * 0.35 * form * (1 - dive), 0)
			local pitch = 34 * form * (1 - dive) + 6 * dive
			local head = CFrame.lookAt(at, at + look) * CFrame.Angles(math.rad(pitch), 0, 0)
			local open = 62 * smooth((t - 0.1) / 0.35) * (1 - smooth((dive - 0.72) / 0.28))
			local chew = if shut then math.sin((t - FORM) * 40) * 0.02 * (1 - over) else 0
			local s = size * (0.5 + 0.5 * form) * (1 + chew + over * 0.25)
			local jaw = CFrame.new(hinge * s) * CFrame.Angles(math.rad(open), 0, 0) * CFrame.new(-hinge * s)
			local clear = GHOST + (1 - GHOST) * math.max(over, 1 - form)
			for _, piece in pieces do
				piece.part.Size = piece.size * s
				piece.part.CFrame = if piece.jaw then head * jaw else head
				piece.part.Transparency = clear
			end
			light.Brightness = (1.5 + (if shut then 3 else 0)) * form * (1 - over)
			for i, flame in flames do -- the mane burns, and streams behind it in the dive
				flame.attachment.WorldCFrame = head
					* CFrame.new((i - 2) * s * 1.1, s * (1.5 - math.abs(i - 2) * 0.7), -s * 0.6)
			end
			if t >= FORM and not shut then -- fire fills the mouth
				shut = true
				Kit.burst(FLAME, CFrame.new(ground), color, size / 3, math.ceil(16 * scale))
				Kit.burst(SPARK, CFrame.new(low), color, 1, math.ceil(24 * scale))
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
