--!strict
-- What a styled weapon (Shared.WeaponStyles) wears in the hand: its model (WeaponModels) and what lives on it, stronger
-- with each hit it has stored (the Tool's `Charge`): the soul fire along the sword (WeaponFx.SoulKit) and the blade of
-- light it forms from, or the sand and ribbons of the staff (WeaponFx.SandKit).
-- Cosmetic, on this client only; Systems/Combat owns it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent.Parent
local SandKit = require(Client.WeaponFx.SandKit)
local SoulKit = require(Client.WeaponFx.SoulKit)
local WeaponModels = require(Client.WeaponModels)
local WeaponPacks = require(Client.WeaponPacks)

local Back = require(script.Parent.Back)

local Look = {}

type Piece = { part: BasePart, size: Vector3, weld: Weld } -- size: as modelled
export type Look = {
	id: string,
	folder: Folder,
	root: BasePart, -- the handle: +Y is the blade
	left: BasePart?, -- the handle in the left hand, for a pair or a bow (WeaponPacks.Pack.left)
	hold: Weld?, -- what joins that one to the torso
	solid: { BasePart }, -- the real sword
	form: Piece?, -- the blade of light it forms from
	veiled: { BasePart }, -- hidden for real until the first frame: the camera script clears LocalTransparencyModifier once
	fill: number, -- how many souls are seen in it, eased
	aura: SoulKit.Worn?, -- what lives on it; the staff's comes with its model
}

local FILL_SPEED = 7 -- souls per second
local FOOT = 0.45 -- studs above the grip where the blade begins

local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- Tools already shown off once

local function unseen(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Transparency = 1
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow, part.Massless = false, false, false, false, true
	return part
end

local function weld(root: BasePart, part: BasePart, at: CFrame): Weld
	part.CFrame = root.CFrame * at
	local joint = Instance.new("Weld")
	joint.Part0, joint.Part1, joint.C0 = root, part, at
	joint.Parent = part
	return joint
end

-- Where the mesh API is not allowed: a plain blade, so the hand is not empty.
local function standIn(style: WeaponStyles.Style, root: BasePart, folder: Instance): { BasePart }
	local parts: { BasePart } = {}
	local function piece(size: Vector3, y: number, color: Color3)
		local part = unseen("Look", size)
		part.Transparency = 0
		part.Color = color
		part.Material = Enum.Material.Metal
		weld(root, part, CFrame.new(0, y, 0))
		part.Parent = folder
		table.insert(parts, part)
	end
	piece(Vector3.new(0.22, 1.1, 0.22), 0, Color3.fromRGB(40, 48, 62))
	piece(Vector3.new(0.8, 0.16, 0.3), 0.6, Color3.fromRGB(150, 160, 170))
	piece(Vector3.new(0.4, style.reach - 0.7, 0.12), 0.7 + (style.reach - 0.7) / 2, style.deep)
	return parts
end

-- The soul fire along the blade.
local function aura(root: BasePart, id: string, scale: number, folder: Instance): SoulKit.Worn
	local top = WeaponGuard.top(id) or WeaponStyles.DATA[id].reach
	local box = unseen("Aura", Vector3.new(0.9, top - FOOT, 0.35))
	weld(root, box, CFrame.new(0, (top + FOOT) / 2, 0))
	box.Parent = folder
	return SoulKit.blade(box, scale)
end

-- How full of souls the sword looks, 0 to 1.
function Look.power(look: Look): number
	return math.clamp(look.fill / (WeaponPowers.DATA[look.id].burst.every - 1), 0, 1)
end

-- One frame of the sword. `formed` (0..1): the light runs out to the point, then the steel comes through it.
-- `near` (first person) and `bare` (on the back) put the soul fire out.
-- `pose`: where it and its owner are this frame, if that is known.
function Look.show(
	look: Look,
	tool: Tool,
	dt: number,
	formed: number,
	near: boolean,
	bare: boolean,
	pose: SoulKit.Pose?
)
	local steel = math.clamp((formed - 0.55) / 0.45, 0, 1)
	for _, part in look.veiled do
		part.Transparency = (part:GetAttribute("Veil") :: number?) or 0 -- from here on LocalTransparencyModifier hides it
	end
	table.clear(look.veiled)
	for _, part in look.solid do
		part.LocalTransparencyModifier = 1 - steel
	end
	local form = look.form
	if form then
		local on = formed > 0 and formed < 1
		form.part.LocalTransparencyModifier = if on then 0.25 + 0.75 * steel else 1
		if on then
			local long = math.max(form.size.Y * math.min(formed / 0.55, 1), 0.05)
			form.part.Size = Vector3.new(form.size.X, long, form.size.Z)
			form.weld.C0 = CFrame.new(0, FOOT + long / 2, 0)
		end
	end

	local charge = tool:GetAttribute("Charge")
	local goal = if type(charge) == "number" then charge else 0
	if bare then
		goal *= 0.25 -- it sleeps on the back
	end
	local step = FILL_SPEED * dt
	look.fill += math.clamp(goal - look.fill, -step * 2, step)
	if look.aura then
		-- soul fire would blind in first person, sand does not
		local pack = WeaponPacks.of(look.id)
		local seenNear = not near or look.id == SandKit.ID or (pack ~= nil and pack.eyes == true)
		look.aura.step(dt, if formed > 0.5 and seenNear and not bare then 1 else 0, Look.power(look), pose)
	end
end

-- The one in the left hand: it hangs on the torso, and `second` moves it.
local function leftOne(look: Look, id: string, char: Instance?): Model?
	local torso = char and char:FindFirstChild("Torso")
	if not (torso and torso:IsA("BasePart")) then
		return nil
	end
	local root = unseen("LeftHandle", Vector3.one * 0.2)
	look.hold = weld(torso, root, CFrame.new())
	root.Parent = look.folder
	look.left = root
	return WeaponModels.attach(id, root, CFrame.new(), look.folder, "left")
end

-- Puts the left one into the hand of `leftArm` (Torso space), or on the back crossed with the right one, which is at
-- `right`: `backed` 0..1 says how far it is on the way.
function Look.second(look: Look, leftArm: CFrame, wrist: number, right: CFrame, backed: number)
	local pack, hold = WeaponPacks.of(look.id), look.hold
	if pack and pack.left and hold then
		local at = leftArm * WeaponAnims.grip(wrist) * pack.left
		hold.C0 = if backed > 0 then at:Lerp(Back.mirror(right), backed) else at
	end
end

-- Dresses `tool`, just taken in hand; the model follows when it is loaded, then `ready(first)` runs, where `first` says
-- that this Tool was never drawn before.
function Look.wear(tool: Tool, id: string, scale: number, ready: (first: boolean) -> ()): Look?
	local style = WeaponStyles.DATA[id]
	local handle = tool:FindFirstChild("Handle")
	if not (style and handle and handle:IsA("BasePart")) then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "Worn"
	folder.Parent = tool
	local look: Look = {
		id = id,
		folder = folder,
		root = handle,
		solid = {},
		veiled = {},
		fill = 0,
		aura = if id == SandKit.ID or WeaponPacks.of(id) then nil else aura(handle, id, scale, folder),
	}
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") and part ~= handle then
			table.insert(look.solid, part)
		end
	end
	task.defer(function() -- never at once: a cached model would call `ready` before the caller holds this look
		local loaded = WeaponModels.load(id)
		if not folder.Parent then
			return -- put away meanwhile
		end
		local pack = WeaponPacks.of(id)
		local model = if loaded then WeaponModels.attach(id, handle, CFrame.new(), folder, "right") else nil
		local second = if loaded and pack and pack.left then leftOne(look, id, tool.Parent) else nil
		if not model then
			look.solid = standIn(style, handle, folder)
		else
			local parts = model:GetChildren()
			if second then
				table.move(second:GetChildren(), 1, #second:GetChildren(), #parts + 1, parts)
			end
			for _, part in parts do
				if part:IsA("BasePart") then
					part.Transparency = 1
					table.insert(look.solid, part)
					table.insert(look.veiled, part)
				end
			end
			local blade = model:FindFirstChild("Blade")
			if id == SandKit.ID then
				look.aura = SandKit.wear(model, handle)
			elseif pack and pack.wear and tool.Parent and tool.Parent:IsA("Model") then
				look.aura =
					pack.wear({ char = tool.Parent, root = handle, left = look.left, scale = scale }, model, second)
			end
			if id ~= SandKit.ID and blade and blade:IsA("BasePart") then
				local light = blade:Clone()
				light:ClearAllChildren()
				light.Name = "Form"
				light.Material, light.Color, light.CastShadow =
					Enum.Material.Neon, if pack then pack.form or style.glow else SoulKit.TEAL, false
				look.form = { part = light, size = light.Size, weld = weld(handle, light, CFrame.new()) }
				light.Parent = model
				table.insert(look.veiled, light)
			end
		end
		local first = not seen[tool]
		seen[tool] = true
		ready(first)
	end)
	return look
end

function Look.drop(look: Look?)
	if look then
		look.folder:Destroy()
		if look.aura then
			look.aura.drop() -- what an aura hangs outside the model
		end
	end
end

return Look
