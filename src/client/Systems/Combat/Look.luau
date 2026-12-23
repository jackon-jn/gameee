--!strict
-- What a styled weapon (Shared.WeaponStyles) wears in the hand: its drawn model (WeaponModels), the soul light that runs
-- along the blade, and the parts that come and go: the light it forms from, the souls that fill its hollow (the Tool's
-- `Charge`), and the huge blade of the sixth blow. Cosmetic, on this client only; Systems/Combat owns it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponGuard = require(ReplicatedStorage.Shared.WeaponGuard)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponFx = require(Client.WeaponFx)
local WeaponModels = require(Client.WeaponModels)

local Look = {}

type Piece = { part: BasePart, size: Vector3, high: number, foot: number, weld: Weld } -- high, foot: as modelled
export type Look = {
	id: string,
	folder: Folder,
	root: BasePart, -- the handle: +Y is the blade
	lights: { Instance }, -- lights, particles and beams that go with the blade
	lit: boolean, -- they are on
	solid: { BasePart }, -- the real sword
	souls: { BasePart }, -- what fills the hollow, from the guard to the point
	form: Piece?, -- the blade of light it forms from
	great: { Piece }, -- the huge blade: outside, inside
	veiled: { BasePart }, -- hidden for real until the first frame: the camera script clears LocalTransparencyModifier once
	fill: number, -- how many souls are seen in it, eased
	feed: (number) -> (), -- the light of the blade for a fill of 0..1
	circle: ((dt: number, seen: number) -> ())?, -- moves the lost souls around the blade
}

local FILL_SPEED = 7 -- souls per second
local GREAT_ALPHA = { 0.42, 0.8 } -- how solid the outside and the inside of the huge blade are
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

local function fades(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, peak),
		NumberSequenceKeypoint.new(0.7, peak + 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- The light along the blade: two soft strips, mist and motes, faint while the sword is empty and stronger with each soul.
local function aura(root: BasePart, id: string, scale: number, folder: Instance): ({ Instance }, (number) -> ())
	local style = WeaponStyles.DATA[id]
	local top = WeaponGuard.top(id) or style.reach
	local box = unseen("Aura", Vector3.new(0.9, top - FOOT, 0.35))
	weld(root, box, CFrame.new(0, (top + FOOT) / 2, 0))
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.CFrame = CFrame.fromMatrix(Vector3.new(0, -box.Size.Y / 2, 0), Vector3.yAxis, Vector3.zAxis)
	high.CFrame = CFrame.fromMatrix(Vector3.new(0, box.Size.Y / 2 + 0.4, 0), Vector3.yAxis, Vector3.zAxis)
	low.Parent, high.Parent = box, box
	local strips: { Beam } = {}
	for i = 1, 2 do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.FaceCamera = true
		beam.Texture = Kit.T.ray
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength, beam.TextureSpeed = 3 + i, 0.8 + i * 0.6
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.55, 0, 1.6
		beam.Color = if i == 1
			then ColorSequence.new(style.deep:Lerp(style.glow, 0.35), style.deep)
			else ColorSequence.new(style.glow, style.deep:Lerp(style.glow, 0.6))
		beam.Parent = box
		table.insert(strips, beam)
	end
	local function emitter(texture: string): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.Shape = Enum.ParticleEmitterShape.Box
		e.EmissionDirection = Enum.NormalId.Top
		e.LightInfluence = 0
		e.Parent = box
		return e
	end
	local mist = emitter(Kit.T.smoke)
	mist.Lifetime = NumberRange.new(0.4, 0.8)
	mist.Speed = NumberRange.new(0.4, 1.6)
	mist.VelocityInheritance = 0.25
	mist.Rotation, mist.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-70, 70)
	mist.LightEmission, mist.Brightness = 0.7, 1.4
	mist.Color = ColorSequence.new(style.glow, style.deep)
	mist.Size = NumberSequence.new(0.4, 1)
	mist.Transparency = fades(0.72)
	local motes = emitter(Kit.T.dot)
	motes.Lifetime = NumberRange.new(0.5, 1.1)
	motes.Speed = NumberRange.new(0.6, 2.4)
	motes.SpreadAngle = Vector2.new(50, 50)
	motes.Acceleration = Vector3.new(0, 3, 0)
	motes.LightEmission, motes.Brightness = 0.9, 2.5
	motes.Color = ColorSequence.new(style.glow:Lerp(Color3.new(1, 1, 1), 0.3), style.glow)
	motes.Size = NumberSequence.new(0.14, 0)
	local light = Instance.new("PointLight")
	light.Color, light.Shadows, light.Range = style.glow, false, 9
	light.Parent = box
	box.Parent = folder
	return { strips[1], strips[2], mist, motes, light } :: { Instance },
		function(k: number)
			for i, beam in strips do
				local wide = (if i == 1 then 1.5 else 0.7) * (0.7 + 0.7 * k)
				beam.Width0, beam.Width1 = wide, wide * 0.45 -- it closes to a point
				beam.Transparency = fades((if i == 1 then 0.72 else 0.6) - 0.35 * k)
			end
			mist.Rate = (8 + 26 * k) * scale
			motes.Rate = (7 + 30 * k) * scale
			light.Brightness = 0.35 + 1.1 * k
		end
end

-- `piece` stretched to `share` of its length from the guard, and `wide` times as broad.
local function stretch(piece: Piece, share: number, wide: number)
	local long = math.max(piece.size.Y * share, 0.05)
	piece.part.Size = Vector3.new(piece.size.X * wide, long, piece.size.Z * wide)
	piece.weld.C0 = CFrame.new(0, FOOT - piece.foot * long / piece.high, 0)
end

-- One frame of the sword. `formed` (0..1): the light runs out to the point, then the steel comes through it.
-- `great` (0..1): the huge blade. `near` (first person) turns the lights and particles off, `bare` (on the back) too.
function Look.show(look: Look, tool: Tool, dt: number, formed: number, great: number, near: boolean, bare: boolean)
	local steel = math.clamp((formed - 0.55) / 0.45, 0, 1)
	for _, part in look.veiled do
		part.Transparency = 0 -- from here on LocalTransparencyModifier hides it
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
			stretch(form, math.min(formed / 0.55, 1), 1)
		end
	end

	local charge = tool:GetAttribute("Charge")
	local goal = if type(charge) == "number" then charge else 0
	if bare then
		goal *= 0.25 -- it sleeps on the back
	end
	if math.abs(goal - look.fill) > 1e-3 then
		local step = FILL_SPEED * dt
		look.fill += math.clamp(goal - look.fill, -step * 2, step)
		look.feed(math.clamp(look.fill / (WeaponPowers.DATA[look.id].burst.every - 1), 0, 1))
	end
	local filled = look.fill * #look.souls / (WeaponPowers.DATA[look.id].burst.every - 1)
	for i, part in look.souls do
		part.LocalTransparencyModifier = 1 - 0.85 * steel * math.clamp(filled - i + 1, 0, 1)
	end

	for i, piece in look.great do
		piece.part.LocalTransparencyModifier = 1 - GREAT_ALPHA[i] * great
		if great > 0 then
			stretch(piece, 0.45 + 0.55 * great, 0.6 + 0.4 * great)
		end
	end

	local lit = formed > 0.5 and not near and not bare
	if look.circle then
		look.circle(dt, if lit then steel * (1 - great) else 0)
	end
	if look.lit ~= lit then
		look.lit = lit
		for _, item in look.lights do
			(item :: any).Enabled = lit
		end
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
	local lights, feed = aura(handle, id, scale, folder)
	feed(0)
	local look: Look = {
		id = id,
		folder = folder,
		root = handle,
		lights = lights,
		lit = true,
		solid = {},
		souls = {},
		great = {},
		veiled = {},
		fill = 0,
		feed = feed,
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
		local model = if loaded then WeaponModels.attach(id, handle, CFrame.new(), folder) else nil
		if not model then
			look.solid = standIn(style, handle, folder)
		else
			for _, part in model:GetChildren() do
				local name = part.Name
				if not part:IsA("BasePart") then
					continue
				elseif name == "metal" or name == "glow" then
					table.insert(look.solid, part)
				end
				part.Transparency = 1
				table.insert(look.veiled, part)
			end
			for _, name in { "soula", "soulb", "soulc", "sould" } do
				table.insert(look.souls, model:FindFirstChild(name) :: BasePart)
			end
			local function piece(part: BasePart): Piece
				local joint = part:FindFirstChildOfClass("Weld") :: Weld
				local foot = part:GetAttribute("Foot") :: number
				return { part = part, size = part.Size, high = part.Size.Y, foot = foot, weld = joint }
			end
			local outside, inside = model:FindFirstChild("great") :: BasePart, model:FindFirstChild("core") :: BasePart
			look.great = { piece(outside), piece(inside) }
			-- the light it forms from is the same blade at the size of the sword
			local light = inside:Clone()
			light.Name = "form"
			table.insert(look.veiled, light)
			light.Parent = model
			local form = piece(light)
			form.size = Vector3.new(0.8, style.reach - FOOT, 0.16)
			look.form = form
		end
		if WeaponModels.load("Soul") and folder.Parent then
			look.circle = WeaponFx.souls.circle(handle, id, folder)
		end
		if not folder.Parent then
			return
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
	end
end

return Look
