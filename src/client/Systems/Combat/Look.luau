--!strict
-- What a recipe-tree weapon looks like in someone's hands: its model (Client.WeaponModels) on the Tool's unseen handle,
-- a second one on the left hand for pairs, and light that drifts off it by tier. Local to each client. Where the mesh
-- API is not allowed a plain blade in the weapon's colours stands in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponFx = require(Client.WeaponFx)
local Voice = require(script.Parent.Voice)
local WeaponModels = require(Client.WeaponModels)

local Look = {}

export type Look = { left: BasePart?, folder: Folder }

local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- Tools already shown off once

local function unseen(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Massless = false, false, false, false, true
	return part
end

local function weld(root: BasePart, part: BasePart, at: CFrame)
	part.CFrame = root.CFrame * at
	local joint = Instance.new("Weld")
	joint.Part0, joint.Part1, joint.C0 = root, part, at
	joint.Parent = part
end

-- The hold of a left-hand weapon: its +Y is the blade, like the Tool handle in the right hand.
local function leftHandle(char: Model, reach: number, wrist: number, folder: Instance): BasePart?
	local arm = char:FindFirstChild("Left Arm")
	if not (arm and arm:IsA("BasePart")) then
		return nil
	end
	local handle = unseen("LeftHandle", Vector3.new(0.2, 1, 0.2))
	weld(arm, handle, WeaponAnims.grip(wrist))
	local marks: { [string]: number } = { Base = 0.6, TipIn = reach * 0.6, Tip = reach }
	for name, y in marks do
		local mark = Instance.new("Attachment")
		mark.Name = name
		mark.Position = Vector3.new(0, y, 0)
		mark.Parent = handle
	end
	handle.Parent = folder
	return handle
end

local function standIn(style: WeaponStyles.Style, root: BasePart, folder: Instance)
	local function piece(size: Vector3, y: number, color: Color3, material: Enum.Material)
		local part = unseen("Look", size)
		part.Transparency = 0
		part.Color = color
		part.Material = material
		weld(root, part, CFrame.new(0, y, 0))
		part.Parent = folder
	end
	if style.kind == "Book" then
		piece(Vector3.new(1.5, 1.9, 0.4), 0, style.deep, Enum.Material.SmoothPlastic)
		return
	end
	piece(Vector3.new(0.22, 1.1, 0.22), 0, Color3.fromRGB(70, 48, 32), Enum.Material.Wood)
	piece(Vector3.new(0.8, 0.16, 0.3), 0.6, Color3.fromRGB(214, 170, 84), Enum.Material.Metal)
	piece(
		Vector3.new(0.4, style.reach - 0.7, 0.12),
		0.7 + (style.reach - 0.7) / 2,
		style.glow:Lerp(Color3.new(1, 1, 1), 0.35),
		Enum.Material.Metal
	)
end

-- Soft lights that rise off the blade; the higher the tier the more of them, then mist, then a glow on the holder.
local function aura(style: WeaponStyles.Style, root: BasePart, folder: Instance, scale: number)
	local band = WeaponStyles.band(style.tier)
	local long = math.max(style.reach - 0.6, 0.6)
	local box = unseen("Aura", Vector3.new(0.5, long, 0.5))
	weld(root, box, CFrame.new(0, 0.6 + long / 2, 0))
	local function emitter(texture: string, rate: number, life: number, size: { number }, alpha: number, color: Color3)
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate = rate * scale
		e.Lifetime = NumberRange.new(life * 0.6, life)
		e.Speed = NumberRange.new(0.2, 0.9)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, 1.6, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Brightness = 2
		e.Color = ColorSequence.new(color)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size[1]),
			NumberSequenceKeypoint.new(1, size[2]),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, alpha),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = box
	end
	emitter(Kit.T.dot, 2 + band * band * 1.5, 0.9, { 0.12 + band * 0.03, 0.03 }, 0.1, style.glow)
	if band >= 3 then
		emitter(Kit.T.smoke, 5 * (band - 2), 0.8, { 0.5, 1.3 }, 0.82, style.deep:Lerp(style.glow, 0.5))
	end
	if band >= 2 then
		local light = Instance.new("PointLight")
		light.Color = style.glow
		light.Brightness = 0.3 * band
		light.Range = 4 + band * 2
		light.Shadows = false
		light.Parent = box
	end
	box.Parent = folder
end

-- Dresses `tool`, just taken in hand by `char`; the model follows when it is loaded.
function Look.wear(char: Model, tool: Tool, id: string, scale: number): Look?
	local style = WeaponStyles.DATA[id]
	local handle = tool:FindFirstChild("Handle")
	local set = WeaponAnims.SETS[id]
	if not (style and set and handle and handle:IsA("BasePart")) then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "Worn"
	folder.Parent = tool
	local left = if set.leftWrist then leftHandle(char, style.reach, set.leftWrist, folder) else nil
	local hands: { BasePart } = {}
	if not set.leftOnly then
		table.insert(hands, handle)
	end
	if left then
		table.insert(hands, left)
	end
	for _, hand in hands do
		aura(style, hand, folder, scale / #hands)
	end
	local fresh = not seen[tool]
	seen[tool] = true
	task.spawn(function()
		local loaded = WeaponModels.load(id)
		if not folder.Parent then
			return -- put away meanwhile
		end
		for _, hand in hands do
			-- the left one is turned about, so a pair mirrors
			local turn = if hand == left and not set.leftOnly then CFrame.Angles(0, math.pi, 0) else CFrame.new()
			if not (loaded and WeaponModels.attach(id, hand, turn, folder)) then
				standIn(style, hand, folder)
			end
		end
		if fresh then
			WeaponFx.reveal(char, id, scale)
			Voice.reveal(id, char:GetPivot().Position)
		end
	end)
	return { left = left, folder = folder }
end

function Look.drop(look: Look?)
	if look then
		look.folder:Destroy()
	end
end

return Look
