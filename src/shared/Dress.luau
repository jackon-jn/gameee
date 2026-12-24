--!strict
-- Puts a Looks.Look and a bloodline's colour on an R6 rig. The server dresses the real character with it and the tome
-- menu dresses its portrait, so the portrait is what the player gets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.Looks)

local PIECES = "LookPieces" -- the folder with everything this module added to a rig
local LEATHER = Color3.fromRGB(88, 58, 36)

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

-- The classic Shirt or Pants object of the rig, made when missing; no image means no template.
local function clothing(model: Model, class: string, property: string, image: string)
	local item = model:FindFirstChildOfClass(class) or Instance.new(class)
	local template = item :: any
	template[property] = image
	item.Parent = model
end

-- A face layer of the head's Front that this module owns, replaced on every call.
local function layer(head: BasePart, name: string, image: string, zIndex: number)
	local old = head:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	if image ~= "" then
		local decal = Instance.new("Decal")
		decal.Name = name
		decal.Face = Enum.NormalId.Front
		decal.ZIndex = zIndex
		decal.Texture = image
		decal.Parent = head
	end
end

local function accessory(pieces: Instance, torso: BasePart, head: BasePart?, id: string, shirt: Color3, accent: Color3)
	if id == "Sash" then
		local tilt = CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(42))
		piece(pieces, torso, "Sash", Vector3.new(0.26, 2.2, 1.05), tilt, accent)
	elseif id == "Scarf" then
		piece(pieces, torso, "Scarf", Vector3.new(1.4, 0.3, 1.15), CFrame.new(0, 0.85, 0), accent)
		local tail = CFrame.new(0.45, 0.25, -0.56) * CFrame.Angles(0, 0, math.rad(-6))
		piece(pieces, torso, "ScarfTail", Vector3.new(0.35, 1.1, 0.12), tail, accent)
	elseif id == "Cape" then
		-- Tilted so the hem swings away from the legs; the top edge stays behind the torso.
		local sheet = CFrame.new(0, -0.5, 0.72) * CFrame.Angles(math.rad(-6), 0, 0)
		piece(pieces, torso, "Cape", Vector3.new(1.9, 3, 0.05), sheet, shirt:Lerp(Color3.new(), 1 / 3))
		piece(pieces, torso, "CapeTrim", Vector3.new(1.9, 0.15, 0.07), sheet * CFrame.new(0, -1.43, 0.01), accent)
	elseif id == "Satchel" then
		local strap = CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.rad(-42))
		piece(pieces, torso, "Strap", Vector3.new(0.18, 2.3, 1.08), strap, LEATHER)
		piece(pieces, torso, "Bag", Vector3.new(0.7, 0.65, 0.3), CFrame.new(-0.55, -1.05, -0.65), LEATHER)
		piece(pieces, torso, "BagFlap", Vector3.new(0.72, 0.22, 0.32), CFrame.new(-0.55, -0.85, -0.66), accent)
	elseif id == "Circlet" and head then
		piece(pieces, head, "Circlet", Vector3.new(1.3, 0.12, 1.3), CFrame.new(0, 0.3, 0), accent)
	end
end

-- Safe to call again on the same rig: the old pieces go first. `blood` is nil before the first roll.
return function(model: Model, look: Looks.Look, blood: Color3?)
	local skin = Looks.find("skin", look.skin).color :: Color3
	local shirtColor = Looks.find("shirtColor", look.shirtColor).color :: Color3
	local trousersColor = Looks.find("trousersColor", look.trousersColor).color :: Color3
	local accent = Looks.find("accent", look.accent).color :: Color3
	local hairColor = Looks.find("hairColor", look.hairColor).color :: Color3?
	local shirt = Looks.find("shirt", look.shirt) :: Looks.Option
	local hair = Looks.find("hair", look.hair) :: Looks.Option

	local old = model:FindFirstChild(PIECES)
	if old then
		old:Destroy()
	end
	local pieces = Instance.new("Folder")
	pieces.Name = PIECES

	local colors = model:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	local bodyColors = colors :: any
	local limbs: { [string]: Color3 } = {
		Head = skin,
		Torso = shirtColor,
		["Left Arm"] = skin,
		["Right Arm"] = skin,
		["Left Leg"] = trousersColor,
		["Right Leg"] = trousersColor,
	}
	for name, color in limbs do
		bodyColors[`{string.gsub(name, " ", "")}Color3`] = color
		local limb = model:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			limb.Color = color
		end
	end
	colors.Parent = model
	clothing(model, "Shirt", "ShirtTemplate", shirt.image :: string)
	clothing(model, "Pants", "PantsTemplate", (Looks.find("trousers", look.trousers) :: Looks.Option).image :: string)

	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		-- The rig's own decal is the eyes; ours are named, so they are never taken for it.
		for _, child in head:GetChildren() do
			if child:IsA("Decal") and child.Name ~= "Mouth" and child.Name ~= "Mark" then
				child.Texture = (Looks.find("eyes", look.eyes) :: Looks.Option).image :: string
				child.ZIndex = 1
				break
			end
		end
		layer(head, "Mouth", (Looks.find("mouth", look.mouth) :: Looks.Option).image :: string, 2)
		layer(head, "Mark", (Looks.find("mark", look.mark) :: Looks.Option).image :: string, 3)
		if hair.mesh ~= "" then
			-- R6 heads carry their HairAttachment 0.6 above the centre.
			local at = hair.at :: Vector3
			local part =
				piece(pieces, head, "Hair", Vector3.one, CFrame.new(Vector3.yAxis * 0.6 - at), Color3.new(1, 1, 1))
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.FileMesh
			mesh.MeshId = hair.mesh :: string
			mesh.Scale = hair.scale :: Vector3
			if hairColor then
				mesh.TextureId = "" -- a plain colour, not the painted texture
				part.Color = hairColor
			else
				mesh.TextureId = hair.texture :: string
			end
			mesh.Parent = part
		end
	end

	local torso = model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		if shirt.belt then
			piece(pieces, torso, "Belt", Vector3.new(2.06, 0.24, 1.06), CFrame.new(0, -0.82, 0), accent)
		end
		if shirt.collar then
			piece(pieces, torso, "Collar", Vector3.new(1.3, 0.16, 1.06), CFrame.new(0, 0.94, 0), accent)
		end
		accessory(
			pieces,
			torso,
			if head and head:IsA("BasePart") then head else nil,
			look.accessory,
			shirtColor,
			accent
		)
	end
	local long = shirt.sleeve == "Long"
	for _, side in { "Left", "Right" } do
		local arm = model:FindFirstChild(`{side} Arm`)
		if arm and arm:IsA("BasePart") then
			if long then
				piece(pieces, arm, "Sleeve", Vector3.new(1.05, 1.75, 1.05), CFrame.new(0, 0.2, 0), shirtColor)
				piece(pieces, arm, "Cuff", Vector3.new(1.08, 0.1, 1.08), CFrame.new(0, -0.66, 0), accent)
			elseif shirt.sleeve == "Short" then
				piece(pieces, arm, "Sleeve", Vector3.new(1.05, 1.1, 1.05), CFrame.new(0, 0.48, 0), shirtColor)
			end
			if blood then -- the bloodline's mark: a lit band on each wrist, below the cuff of a long sleeve
				local hue, saturation, value = blood:ToHSV()
				local deep = Color3.fromHSV(hue, math.min(1, saturation * 1.3), value * 0.75) -- pale neon blooms to white
				local at = CFrame.new(0, if long then -0.77 else -0.5, 0)
				local band = piece(pieces, arm, "BloodBand", Vector3.new(1.05, 0.1, 1.05), at, deep)
				band.Material = Enum.Material.Neon
			end
		end
	end
	pieces.Parent = model
end
