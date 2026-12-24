--!strict
-- Builds one herb from small parts (docs/MVP-SPEC.md "Gathering"). Twins share colours and size and differ in shape
-- only; the veins stay invisible here, the client shows them by lantern light (one straight, or two crossed: poison).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HerbData = require(ReplicatedStorage.Shared.HerbData)

local Plants = {}

local rgb = Color3.fromRGB
local rad = math.rad
local STEM = rgb(88, 102, 64)
local LEAF = rgb(96, 120, 72)
local PETAL = rgb(172, 176, 198)
local ROOT = rgb(130, 84, 62)
local THORN = rgb(78, 56, 46)
local CAP = rgb(148, 118, 98)
local PALE_STEM = rgb(182, 170, 146)
local SPOT = rgb(66, 50, 52)
local VEIN = rgb(226, 222, 196)

type Add = (name: string, size: Vector3, at: CFrame, color: Color3, round: boolean?) -> Part

-- The middle of a flat piece of `length` that starts `height` above the ground and points `yaw`, raised by `pitch`.
local function blade(base: CFrame, height: number, yaw: number, pitch: number, length: number): CFrame
	return base
		* CFrame.new(0, height, 0)
		* CFrame.Angles(0, rad(yaw), 0)
		* CFrame.Angles(rad(pitch), 0, 0)
		* CFrame.new(0, 0, -length / 2)
end

local function veins(add: Add, on: CFrame, length: number, poison: boolean)
	local turns: { number } = if poison then { -35, 35 } else { 0 }
	for _, turn in turns do
		local vein = add("Vein", Vector3.new(0.05, 0.03, length), on * CFrame.Angles(0, rad(turn), 0), VEIN)
		vein.Transparency = 1
	end
end

-- Each returns the PrimaryPart.
local BUILD: { [string]: (add: Add, base: CFrame, poison: boolean) -> Part } = {}

function BUILD.WildHerb(add, base, poison)
	local stem = add("Stem", Vector3.new(0.14, 1.8, 0.14), base * CFrame.new(0, 0.9, 0), STEM)
	if poison then
		-- two diamonds in a row make a toothed edge
		for i, side in { 0, 180 } do
			local height = if i == 1 then 0.8 else 1.4
			for j, width in { 0.44, 0.34 } do
				local out = blade(base, height, side, 20, if j == 1 then 0.65 else 1.35)
				add("Leaf", Vector3.new(width, 0.08, width), out * CFrame.Angles(0, rad(45), 0), LEAF)
			end
		end
		for _, height in { 0.45, 1.15 } do
			add("Spot", Vector3.new(0.12, 0.14, 0.12), base * CFrame.new(0, height, -0.06), SPOT, true)
		end
		veins(add, blade(base, 0.8, 0, 20, 0.65) * CFrame.new(0, 0.06, 0), 0.5, true)
	else
		for _, side in { 0, 180 } do
			add("Leaf", Vector3.new(0.46, 0.12, 0.95), blade(base, 0.8, side, 20, 0.95), LEAF, true)
			add("Leaf", Vector3.new(0.36, 0.1, 0.7), blade(base, 1.45, side + 90, 25, 0.7), LEAF, true)
		end
		veins(add, blade(base, 0.8, 0, 20, 0.95) * CFrame.new(0, 0.07, 0), 0.7, false)
	end
	return stem
end

function BUILD.Moonpetal(add, base, poison)
	local height = if poison then 1.8 else 1.6
	local pitch = if poison then -60 else 40
	local petals = if poison then 4 else 5
	local stem = add("Stem", Vector3.new(0.12, height, 0.12), base * CFrame.new(0, height / 2, 0), STEM)
	add("Leaf", Vector3.new(0.3, 0.08, 0.7), blade(base, 0.6, 45, 25, 0.7), LEAF, true)
	for i = 0, petals - 1 do
		add("Petal", Vector3.new(0.38, 0.09, 0.65), blade(base, height, i * 360 / petals, pitch, 0.65), PETAL, true)
	end
	veins(add, blade(base, height, 0, pitch, 0.65) * CFrame.new(0, 0.055, 0), 0.45, poison)
	return stem
end

function BUILD.Emberroot(add, base, poison)
	local heart = base * CFrame.new(0, 0.4, 0)
	local root = add("Root", Vector3.new(1, 0.9, 1), heart, ROOT, true)
	add("Stem", Vector3.new(0.12, 1, 0.12), base * CFrame.new(0, 1.3, 0), STEM)
	for _, side in { 90, 270 } do
		add("Leaf", Vector3.new(0.3, 0.08, 0.6), blade(base, 1.7, side, 30, 0.6), LEAF, true)
	end
	if poison then
		for _, side in { 75, 180, 285 } do
			local out = heart * CFrame.Angles(0, rad(side), 0) * CFrame.Angles(rad(-75), 0, 0)
			add("Thorn", Vector3.new(0.09, 0.32, 0.09), out * CFrame.new(0, 0.6, 0), THORN)
		end
	end
	veins(add, heart * CFrame.Angles(rad(-45), 0, 0) * CFrame.new(0, 0.49, 0), 0.55, poison)
	return root
end

function BUILD.Glowcap(add, base, poison)
	local stem = add("Stem", Vector3.new(0.3, 1.35, 0.3), base * CFrame.new(0, 0.675, 0), PALE_STEM)
	if poison then
		add("Cap", Vector3.new(0.75, 0.2, 0.75), base * CFrame.new(0, 1.35, 0), CAP, true)
		-- upturned lobes round a low middle
		for i = 0, 4 do
			local rim = base * CFrame.new(0, 1.35, 0) * CFrame.Angles(0, rad(i * 72), 0) * CFrame.new(0, 0, -0.25)
			add("Cap", Vector3.new(0.6, 0.18, 0.6), blade(rim, 0, 0, 35, 0.6), CAP, true)
		end
		veins(add, base * CFrame.new(0, 1.46, 0), 0.55, true)
	else
		add("Cap", Vector3.new(1.5, 0.9, 1.5), base * CFrame.new(0, 1.45, 0), CAP, true)
		veins(add, base * CFrame.new(0, 1.9, 0), 0.7, false)
	end
	return stem
end

function Plants.build(species: string, ground: CFrame, seed: number): Model
	local info = HerbData.SPECIES[species]
	local model = Instance.new("Model")
	model.Name = "Herb"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local function add(name: string, size: Vector3, at: CFrame, color: Color3, round: boolean?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = at
		part.Color = color
		part.Material = Enum.Material.Fabric
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
		if round then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		part.Parent = model
		return part
	end

	local base = ground * CFrame.Angles(0, Random.new(seed):NextNumber(0, 2 * math.pi), 0)
	-- the builders are keyed by the harmless one of each pair
	local build = BUILD[if info.poison then info.twin else species]
	local primary = build(add, base, info.poison)
	primary.PivotOffset = primary.CFrame:ToObjectSpace(ground)
	model.PrimaryPart = primary
	model:SetAttribute("Species", species)
	return model
end

return Plants
