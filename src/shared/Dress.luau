--!strict
-- Puts a Looks.Look and a bloodline's colour on an R6 rig. The server dresses the real character with it and the tome
-- menu dresses its portrait, so the portrait is what the player gets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.Looks)

local PIECES = "LookPieces" -- the folder with everything this module added to a rig

-- A small part welded onto `limb` at `offset`.
local function piece(parent: Instance, limb: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Plastic -- as the body, or the same colour reads far darker
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = limb.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = limb
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = parent
	return part
end

-- Safe to call again on the same rig: the old pieces go first. `blood` is nil before the first roll.
return function(model: Model, look: Looks.Look, blood: Color3?)
	local skin = Looks.find("skin", look.skin) :: Looks.Skin
	local face = Looks.find("face", look.face) :: Looks.Face
	local hair = Looks.find("hair", look.hair) :: Looks.Hair
	local outfit = Looks.find("outfit", look.outfit) :: Looks.Outfit

	local old = model:FindFirstChild(PIECES)
	if old then
		old:Destroy()
	end
	local pieces = Instance.new("Folder")
	pieces.Name = PIECES

	local colors = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	local bodyColors = colors :: any
	local limbs: { [string]: Color3 } = {
		Head = skin.color,
		Torso = outfit.shirt,
		["Left Arm"] = skin.color,
		["Right Arm"] = skin.color,
		["Left Leg"] = outfit.trousers,
		["Right Leg"] = outfit.trousers,
	}
	for name, color in limbs do
		bodyColors[`{string.gsub(name, " ", "")}Color3`] = color
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			limb.Color = color
		end
	end
	colors.Parent = model

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local decal = head:FindFirstChildOfClass("Decal")
		if decal then
			decal.Texture = face.image
		end
		if hair.mesh ~= "" then
			-- R6 heads carry their HairAttachment 0.6 above the centre.
			local part =
				piece(pieces, head, "Hair", Vector3.one, CFrame.new(Vector3.yAxis * 0.6 - hair.at), Color3.new(1, 1, 1))
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = hair.mesh
			mesh.TextureId = hair.texture
			mesh.Scale = hair.scale
			mesh.Parent = part
		end
	end

	local torso = model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		piece(pieces, torso, "Belt", Vector3.new(2.06, 0.24, 1.06), CFrame.new(0, -0.82, 0), outfit.trim)
		piece(pieces, torso, "Collar", Vector3.new(1.3, 0.16, 1.06), CFrame.new(0, 0.94, 0), outfit.trim)
		if outfit.sash then
			local tilt = CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(42))
			piece(pieces, torso, "Sash", Vector3.new(0.26, 2.2, 1.05), tilt, outfit.trim)
		end
	end
	for _, side in { "Left", "Right" } do
		local arm = model:FindFirstChild(`{side} Arm`)
		if arm and arm:IsA("BasePart") then
			piece(pieces, arm, "Sleeve", Vector3.new(1.05, 1.1, 1.05), CFrame.new(0, 0.48, 0), outfit.shirt)
			if blood then -- the bloodline's mark: a lit band on each wrist
				local hue, saturation, value = blood:ToHSV()
				local deep = Color3.fromHSV(hue, math.min(1, saturation * 1.3), value * 0.75) -- pale neon blooms to white
				local band = piece(pieces, arm, "BloodBand", Vector3.new(1.05, 0.1, 1.05), CFrame.new(0, -0.5, 0), deep)
				band.Material = Enum.Material.Neon
			end
		end
	end
	pieces.Parent = model
end
