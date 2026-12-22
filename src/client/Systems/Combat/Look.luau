--!strict
-- What a recipe-tree weapon looks like in someone's hands: its model (Client.WeaponModels) on the Tool's unseen handle,
-- a second one on the left hand for pairs, and light that drifts off it by tier. Local to each client. Where the mesh
-- API is not allowed a plain blade in the weapon's colours stands in.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeaponAnims = require(ReplicatedStorage.Shared.WeaponAnims)
local WeaponPowers = require(ReplicatedStorage.Shared.WeaponPowers)
local WeaponStyles = require(ReplicatedStorage.Shared.WeaponStyles)

local Client = script.Parent.Parent.Parent
local Kit = require(Client.FireballFx.Kit)
local WeaponFx = require(Client.WeaponFx)
local Voice = require(script.Parent.Voice)
local WeaponModels = require(Client.WeaponModels)

local Look = {}

export type Look = {
	left: BasePart?,
	folder: Folder,
	root: BasePart, -- the handle its sounds come from
	sparks: { ParticleEmitter }, -- one burst of sparkles along each blade
	lit: boolean, -- its lights and particles are on
}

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

-- The aura of a tier 10 weapon, on the weapon alone: a skin of light, a dust of stars and two ribbons that wind about
-- the blade, all sliding through the colours of a sunrise.
local DAWN = {
	Color3.fromRGB(255, 196, 70),
	Color3.fromRGB(255, 92, 120),
	Color3.fromRGB(178, 96, 255),
	Color3.fromRGB(90, 200, 255),
}
local function dawn(t: number): Color3
	local i = math.floor(t) % #DAWN
	return DAWN[i + 1]:Lerp(DAWN[(i + 1) % #DAWN + 1], t % 1)
end
local function legend(root: BasePart, box: BasePart, long: number, scale: number)
	local function emitter(texture: string, rate: number, life: number, size: number, alpha: number, stays: boolean)
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate = rate * scale
		e.Lifetime = NumberRange.new(life * 0.6, life)
		e.Speed = if stays then NumberRange.new(0) else NumberRange.new(0.4, 1.8)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.LockedToPart = stays
		e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, if stays then 1.5 else 5
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * (if stays then 0.8 else 0)),
			NumberSequenceKeypoint.new(0.3, size),
			NumberSequenceKeypoint.new(1, if stays then size * 1.2 else 0),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, alpha),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = box
		return e
	end
	local skin = emitter(Kit.T.dot, 14, 0.7, 1.5, 0.82, true)
	local stars = emitter(Kit.T.impactStar, 16, 0.9, 0.5, 0, false)
	local dust = emitter(Kit.T.dot, 34, 1.1, 0.16, 0, false)
	local ring = unseen("Ribbons", Vector3.new(0.1, 0.1, 0.1))
	weld(root, ring, CFrame.new())
	local joint = ring:FindFirstChildOfClass("Weld") :: Weld
	local ribbons: { Trail } = {}
	for i = 1, 2 do
		local side = if i == 1 then 0.55 else -0.55
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(side, 0.09, 0), Vector3.new(side, -0.09, 0)
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.FaceCamera = true
		trail.LightEmission, trail.LightInfluence, trail.Brightness = 1, 0, 3
		trail.Lifetime = 0.4
		trail.Transparency = NumberSequence.new(0.15, 1)
		trail.WidthScale = NumberSequence.new(1, 0)
		a0.Parent, a1.Parent, trail.Parent = ring, ring, ring
		table.insert(ribbons, trail)
	end
	ring.Parent = box
	local light = box:FindFirstChildOfClass("PointLight")
	local was = box.Position
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		if not box:IsDescendantOf(workspace) then
			if not box.Parent then
				connection:Disconnect()
			end
			return
		end
		local t = os.clock()
		local now, soon, late = dawn(t * 0.5), dawn(t * 0.5 + 1), dawn(t * 0.5 + 2)
		skin.Color = ColorSequence.new(now, soon)
		stars.Color = ColorSequence.new(Color3.new(1, 1, 1), soon)
		dust.Color = ColorSequence.new(now, late)
		ribbons[1].Color, ribbons[2].Color = ColorSequence.new(now, soon), ColorSequence.new(late, now)
		if light then
			light.Color = now
		end
		-- up and down the blade, round and round
		local up = 0.8 + (long - 0.4) * (0.5 - 0.5 * math.cos(t * 2.4))
		joint.C0 = CFrame.new(0, up, 0) * CFrame.Angles(0, t * 11, 0)
		-- a swung blade would pull the ribbons into straight-edged zigzags: they only wind about a blade at rest
		if (box.Position - was).Magnitude > 22 * dt then
			ribbons[1]:Clear()
			ribbons[2]:Clear()
		end
		was = box.Position
	end)
end

-- The aura of the Oni-Cutter: dark red fire that licks along the blade, with a few bright sparks. It grows with every
-- blow counted towards the power (the Tool's attribute `Charge`).
local BLAZE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 104, 60)),
	ColorSequenceKeypoint.new(0.3, Color3.fromRGB(224, 20, 34)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 0, 18)),
})
local function blaze(box: BasePart, tool: Tool, id: string, scale: number)
	local function emitter(texture: string): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.Shape = Enum.ParticleEmitterShape.Box
		e.EmissionDirection = Enum.NormalId.Top
		e.LightInfluence = 0
		return e
	end
	-- the body of the fire: soft strips of light that run from the guard to the point (flame pictures read as red cones)
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Position, high.Position = Vector3.new(0, -box.Size.Y / 2 - 0.2, 0), Vector3.new(0, box.Size.Y / 2 + 0.7, 0)
	low.Parent, high.Parent = box, box
	local strips: { Beam } = {}
	for i, wide in { 2.3, 1.2 } do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.FaceCamera = true
		beam.Texture = Kit.T.ray
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength, beam.TextureSpeed = 3 + i, 1 + i * 0.7
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.6, 0, 3
		beam.Color = if i == 1
			then ColorSequence.new(Color3.fromRGB(200, 10, 34), Color3.fromRGB(110, 0, 26))
			else ColorSequence.new(Color3.fromRGB(255, 70, 50), Color3.fromRGB(230, 16, 36))
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.12, 0.05),
			NumberSequenceKeypoint.new(0.75, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam:SetAttribute("Wide", wide)
		beam.Parent = box
		table.insert(strips, beam)
	end
	local haze = emitter(Kit.T.smoke) -- the soft body of the fire, under the flames
	haze.VelocityInheritance = 0.3
	haze.Lifetime = NumberRange.new(0.3, 0.6)
	haze.Speed = NumberRange.new(0.5, 2)
	haze.Rotation, haze.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-90, 90)
	haze.LightEmission, haze.Brightness = 0.8, 2
	haze.Color = BLAZE
	haze.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	local sparks = emitter(Kit.T.dot)
	sparks.Lifetime = NumberRange.new(0.4, 0.9)
	sparks.Speed = NumberRange.new(1, 4)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.Acceleration = Vector3.new(0, 5, 0)
	sparks.LightEmission, sparks.Brightness = 1, 5
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 170, 120), Color3.fromRGB(255, 30, 40))
	sparks.Size = NumberSequence.new(0.13, 0)
	local light = box:FindFirstChildOfClass("PointLight")
	local every = WeaponPowers.DATA[id].burst.every
	local function feed()
		local charge = tool:GetAttribute("Charge")
		local k = if type(charge) == "number" then math.clamp(charge / (every - 1), 0, 1) else 0
		for _, beam in strips do
			local wide = (beam:GetAttribute("Wide") :: number) * (0.7 + 0.6 * k)
			beam.Width0, beam.Width1 = wide, wide * 0.35 -- it closes to a point
		end
		haze.Rate = (24 + 24 * k) * scale
		sparks.Rate = (12 + 30 * k) * scale
		local size = 0.35 + 0.3 * k
		haze.Size = NumberSequence.new(size, size * 2)
		if light then
			light.Range = 7
			light.Brightness = 0.4 + 0.8 * k
		end
	end
	feed()
	haze.Parent, sparks.Parent = box, box
	local connection = tool:GetAttributeChangedSignal("Charge"):Connect(feed)
	box.Destroying:Once(function()
		connection:Disconnect()
	end)
end

-- Soft lights that rise off the blade; the higher the tier the more of them, then mist, then a glow on the holder.
local function aura(tool: Tool, id: string, root: BasePart, folder: Instance, scale: number)
	local style = WeaponStyles.DATA[id]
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
	local burning = id == "doji"
	if not burning then
		emitter(Kit.T.dot, 2 + band * band * 1.5, 0.9, { 0.12 + band * 0.03, 0.03 }, 0.1, style.glow)
	end
	if band >= 3 and not burning then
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
	if burning then
		blaze(box, tool, id, scale)
	elseif style.tier == 10 then
		legend(root, box, long, scale)
	end
end

-- Lights strewn along the whole weapon when it forms or fades; emits only when told.
local function sparkLine(style: WeaponStyles.Style, root: BasePart, folder: Instance): ParticleEmitter
	local pole = style.kind == "Spear" or style.kind == "Staff"
	local long = if pole then style.reach * 1.7 else style.reach
	local box = unseen("Sparks", Vector3.new(0.4, long, 0.4))
	weld(root, box, CFrame.new(0, style.reach - long / 2, 0))
	local e = Instance.new("ParticleEmitter")
	e.Texture = Kit.T.dot
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.35, 0.9)
	e.Speed = NumberRange.new(0.3, 1.6)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, 2, 0)
	e.Drag = 2
	e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, 4
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), style.glow)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	e.Parent = box
	box.Parent = folder
	return e
end

function Look.sparkle(look: Look?, amount: number)
	if look then
		for _, e in look.sparks do
			e:Emit(amount)
		end
	end
end

-- How solid the weapon is (0..1), for this client only; `near` (first person) turns its lights and particles off.
function Look.fade(tool: Tool, look: Look?, shown: number, near: boolean)
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1 - shown
		end
	end
	local lit = shown > 0.5 and not near
	if look and look.lit ~= lit then
		look.lit = lit
		for _, item in look.folder:GetDescendants() do
			if (item:IsA("ParticleEmitter") and item.Rate > 0) or item:IsA("Light") or item:IsA("Trail") then
				(item :: any).Enabled = lit
			end
		end
	end
end

-- Dresses `tool`, just taken in hand by `char`; the model follows when it is loaded.
function Look.wear(char: Model, tool: Tool, id: string, scale: number, summoned: () -> ()): Look?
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
	local sparks: { ParticleEmitter } = {}
	for _, hand in hands do
		table.insert(sparks, sparkLine(style, hand, folder))
		aura(tool, id, hand, folder, scale / #hands)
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
			WeaponFx.reveal(char, id, hands[1], scale, function()
				summoned()
				Voice.reveal(id, char:GetPivot().Position)
			end)
		else
			WeaponFx.draw(id, hands[1], scale)
		end
	end)
	return { left = left, folder = folder, root = hands[1], sparks = sparks, lit = true }
end

function Look.drop(look: Look?)
	if look then
		look.folder:Destroy()
	end
end

return Look
