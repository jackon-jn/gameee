--!strict
-- Cel flame fire and two-layer lights for the map builders and the WorldHearth pass (numbers: Shared.VisualDirection
-- FIRE and FILL_LIGHT, flame colour: Shared.GlowConfig.FLAME).
--   Hearth.flame(part, size)  three looping cel flipbook layers (core, flame, smoke) on an attachment at the part's
--                             centre, sized like a legacy Fire of that Size; re-running replaces them
--   Hearth.fill(light)        makes a PointLight the short bright core of a two-layer light and adds a wide, dim,
--                             shadowless FillLight sibling with the same colour; a second call does nothing
local RS = game:GetService("ReplicatedStorage")

-- clones: an Edit-mode run never reads a stale require cache
local VD: any = (require :: any)((RS :: any).Shared.VisualDirection:Clone())
local Glow: any = (require :: any)((RS :: any).Shared.GlowConfig:Clone())

local Hearth = {}

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()

local function curve(values: { number }, scale: number): NumberSequence
	local points = {}
	for i, v in values do
		table.insert(points, NumberSequenceKeypoint.new((i - 1) / (#values - 1), v * scale))
	end
	return NumberSequence.new(points)
end

local function emitter(name: string, layer: any, texture: string, scale: number, color: ColorSequence): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = texture
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
	e.FlipbookFramerate = NumberRange.new(24)
	e.FlipbookStartRandom = true
	e.Rate = layer.rate
	e.Lifetime = NumberRange.new(layer.life[1], layer.life[2])
	e.Speed = NumberRange.new(layer.speed[1] * scale, layer.speed[2] * scale)
	e.Size = curve(layer.size, scale)
	e.Transparency = curve(layer.alpha, 1)
	e.LightEmission = layer.emission
	e.Brightness = layer.brightness
	e.ZOffset = layer.zOffset
	e.Color = color
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(-12, 12)
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	return e
end

local function shades(base: Color3, lighter: number, darker: number): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, base:Lerp(WHITE, lighter)),
		ColorSequenceKeypoint.new(0.5, base),
		ColorSequenceKeypoint.new(1, base:Lerp(BLACK, darker)),
	})
end

function Hearth.flame(part: BasePart, size: number)
	local F = VD.FIRE
	local scale = size / F.REF_SIZE
	local old = part:FindFirstChild("Hearth")
	if old then
		old:Destroy()
	end
	local at = Instance.new("Attachment")
	at.Name = "Hearth"

	local core = emitter("Core", F.core, F.FLAME_TEXTURE, scale, shades(Glow.FLAME, 0.7, 0.2))
	core.LightInfluence = 0
	core.SpreadAngle = Vector2.new(6, 6)
	core.Acceleration = Vector3.new(0, F.RISE * scale, 0)
	core.Parent = at

	local flame = emitter("Flame", F.flame, F.FLAME_TEXTURE, scale, shades(Glow.FLAME, 0.35, 0.55))
	flame.LightInfluence = 0
	flame.SpreadAngle = Vector2.new(10, 10)
	flame.Acceleration = Vector3.new(0, F.RISE * scale, 0)
	flame.Parent = at

	local smoke = emitter("Smoke", F.smoke, F.SMOKE_TEXTURE, scale, ColorSequence.new(F.SMOKE_COLOR))
	smoke.LightInfluence = 1 -- lit by the scene: grey by day, dark at night
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-30, 30)
	smoke.Drag = 0.6
	smoke.WindAffectsDrag = true -- drifts with workspace.GlobalWind
	smoke.Acceleration = Vector3.new(0, 1.5 * scale, 0)
	smoke.Parent = at

	at.Parent = part
end

function Hearth.fill(light: PointLight): PointLight?
	if light.Name == "FillLight" or light:GetAttribute("HearthBase") ~= nil then
		return nil
	end
	local L = VD.FILL_LIGHT
	local brightness, range = light.Brightness, light.Range
	light:SetAttribute("HearthBase", `{brightness},{range}`) -- the light's look before the pass
	light.Brightness = brightness * L.CORE_BRIGHTNESS
	light.Range = range * L.CORE_RANGE

	local fill = Instance.new("PointLight")
	fill.Name = "FillLight"
	fill.Color = light.Color
	fill.Brightness = brightness * L.FILL_BRIGHTNESS
	fill.Range = math.min(L.MAX_RANGE, range * L.FILL_RANGE)
	fill.Shadows = false
	fill.Enabled = light.Enabled -- untagged: TorchFlicker flickers only the core, the wide spill stays steady
	fill.Parent = light.Parent -- a sibling, so NightGlow switches it with the core
	return fill
end

-- Pocket hall dressing (Ice Guy's interior tips): a carved screen across the hall's middle, so from the door the altar
-- and chest are found by walking round it, not seen at once, with a sconce lighting its door side; and soft dark strips
-- along every wall foot and both screen feet as a fake contact shadow (Roblox has no bounce light). The hall lies along
-- Z with its door at +Z (WorldPortals). Looks are copied from the hall's own Column and AltarInlay. Once per hall.
local SCREEN_W, SCREEN_H, SCREEN_T = 18, 10, 1.6
local SHADE_DEPTH, SHADE_ALPHA = 7, 0.45 -- studs out from the wall foot; transparency at the wall
local SCONCE_RANGE, SCONCE_BRIGHTNESS = 20, 1.2

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, look: BasePart?, collide: boolean)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if look then
		p.Material = look.Material
		p.MaterialVariant = look.MaterialVariant
		p.Color = look.Color
	end
	p.CanCollide = collide
	p.CanQuery = collide
	p.CanTouch = false
	p.Parent = parent
	return p
end

-- a flat strip on the floor, darkest at `from` (a wall foot) and clear SHADE_DEPTH studs toward the room
local function shade(parent: Instance, from: Vector3, along: Vector3, into: Vector3, length: number)
	local centre = from + into * (SHADE_DEPTH / 2)
	local p = Instance.new("Part")
	p.Name = "HallShade"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(length, 0.05, SHADE_DEPTH)
	-- local X runs along the wall, local -Z points at the wall, so the top face's gradient starts there
	p.CFrame = CFrame.fromMatrix(centre, along, Vector3.yAxis, into)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 4 -- a soft gradient needs no detail: keeps the texture tiny
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new()
	frame.BorderSizePixel = 0
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90 -- top (the wall side) to bottom (the room side)
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, SHADE_ALPHA),
		NumberSequenceKeypoint.new(0.6, 0.85),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = frame
	frame.Parent = gui
	gui.Parent = p
	p.Parent = parent
end

function Hearth.hall(model: Instance, floor: BasePart): boolean
	if model:FindFirstChild("HallScreen") then
		return false
	end
	local column = model:FindFirstChild("Column") :: BasePart?
	local inlay = model:FindFirstChild("AltarInlay") :: BasePart?
	local flame = model:FindFirstChild("Flame") :: BasePart?
	local glow = flame and flame:FindFirstChildOfClass("PointLight")
	local c = floor.Position
	local top = c.Y + floor.Size.Y / 2

	-- wall feet: rays at knee height find the inner faces of the side walls and the altar wall (the door wall is
	-- skipped: its arrival step covers the floor there). The altar wall ray runs down the side aisle, past the altar.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { model }
	local aisle = floor.Size.X * 0.375
	for _, ray in
		{
			{ Vector3.xAxis, Vector3.zero },
			{ -Vector3.xAxis, Vector3.zero },
			{ -Vector3.zAxis, Vector3.new(aisle, 0, 0) },
		}
	do
		local dir, offset = ray[1], ray[2]
		local hit = workspace:Raycast(Vector3.new(c.X, top + 1.5, c.Z) + offset, dir * 80, params)
		if hit then
			local wall = if dir.Z ~= 0
				then Vector3.new(c.X, top + 0.03, hit.Position.Z)
				else Vector3.new(hit.Position.X, top + 0.03, c.Z)
			local along = Vector3.new(dir.Z, 0, -dir.X) -- up x dir: runs along the wall
			local length = if dir.Z ~= 0 then floor.Size.X else floor.Size.Z
			shade(model, wall, along, -dir, length)
		end
	end

	block(
		model,
		"HallScreen",
		Vector3.new(SCREEN_W, SCREEN_H, SCREEN_T),
		CFrame.new(c.X, top + SCREEN_H / 2, c.Z),
		column,
		true
	)
	block(
		model,
		"HallScreenCap",
		Vector3.new(SCREEN_W + 1, 0.6, SCREEN_T + 0.6),
		CFrame.new(c.X, top + SCREEN_H + 0.3, c.Z),
		inlay,
		false
	)
	local sconce = block(
		model,
		"Sconce",
		Vector3.new(0.9, 0.9, 0.9),
		CFrame.new(c.X, top + SCREEN_H * 0.65, c.Z + SCREEN_T / 2 + 0.5),
		flame,
		false
	)
	sconce.Shape = Enum.PartType.Ball
	sconce.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = if glow then glow.Color else Color3.fromRGB(255, 214, 140)
	light.Range = SCONCE_RANGE
	light.Brightness = SCONCE_BRIGHTNESS
	light.Shadows = false
	light.Parent = sconce

	-- both feet of the screen
	for _, side in { 1, -1 } do
		local foot = Vector3.new(c.X, top + 0.03, c.Z + side * SCREEN_T / 2)
		shade(model, foot, Vector3.xAxis, Vector3.zAxis * side, SCREEN_W)
	end
	return true
end

return Hearth
