--!strict
-- The scenery of the hero stage: a granite platform with a rune circle in a broken ruin, braziers, a mist-wrapped far
-- backdrop and every light and particle emitter HeroStage drives. Built on this client only; all in one Model.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PBRMaterialRegistry = require(ReplicatedStorage.Shared.PBRMaterialRegistry)
local Theme = require(script.Parent.Parent.Parent.Theme)

local SEED = 7
local CIRCLE_SIZE = 13 -- studs across
local CIRCLE = { -- painted by tools/book/paint_circle.py; degrees a second at rest
	{ image = "rbxassetid://87889798954421", speed = 5 },
	{ image = "rbxassetid://122834640287053", speed = -8 },
}
local GLOW = "rbxassetid://105530148096311"
local SLABS = PBRMaterialRegistry.LOOKS.Flagstone
local MASONRY = PBRMaterialRegistry.LOOKS.DarkAshlar
local MOON = Color3.fromRGB(176, 200, 255)
local WARM = Color3.fromRGB(240, 232, 228)
local STONE = Color3.fromRGB(132, 128, 122)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

export type Ring = { image: ImageLabel, speed: number }
export type Wave = { part: Part, stroke: UIStroke }
export type Handles = {
	rings: { Ring }, -- the rune circle's layers, turned with ImageLabel.Rotation
	lights: { { light: Light, base: number } }, -- every light with its resting brightness
	floor: PointLight,
	wisps: ParticleEmitter,
	gather: ParticleEmitter,
	sparks: ParticleEmitter,
	streaks: ParticleEmitter,
	pillar: Beam, -- dark until HeroStage raises its Brightness
	waves: { Wave },
	tint: (color: Color3) -> (), -- recolours rings, floor light, aura and sparks
	aura: (on: boolean) -> (),
	tall: { Part }, -- ruins the orbit camera can meet; HeroStage fades the ones in its way
}

local function emitter(parent: Instance, texture: string, color: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(color)
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = parent
	return e
end

return function(home: CFrame): (Model, Handles)
	local model = Instance.new("Model")
	model.Name = "HeroStage"
	local rng = Random.new(SEED)
	local lights: { { light: Light, base: number } } = {}
	local tall: { Part } = {}

	local function part(shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Shape = shape
		p.Size = size
		p.CFrame = home * at
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local function stone(p: Part, look: PBRMaterialRegistry.Look): Part
		p.Material = (Enum.Material :: any)[look.material]
		p.MaterialVariant = look.variant or ""
		return p
	end
	local function block(size: Vector3, at: CFrame, color: Color3): Part
		return stone(part(Enum.PartType.Block, size, at, color, Enum.Material.Granite), MASONRY)
	end
	local upright = CFrame.Angles(0, 0, math.rad(90)) -- a Cylinder's axis is X
	local function column(diameter: number, height: number, at: Vector3, color: Color3): Part
		return stone(
			part(
				Enum.PartType.Cylinder,
				Vector3.new(height, diameter, diameter),
				CFrame.new(at + Vector3.new(0, height / 2, 0)) * upright,
				color,
				Enum.Material.Granite
			),
			MASONRY
		)
	end
	local function hidden(at: CFrame): Part
		local p = part(Enum.PartType.Block, Vector3.one * 0.2, at, Color3.new(), Enum.Material.SmoothPlastic)
		p.Transparency = 1
		return p
	end
	local function addLight(light: Light, base: number)
		table.insert(lights, { light = light, base = base })
	end
	local function spot(at: Vector3, target: Vector3, color: Color3, brightness: number, shadows: boolean)
		local p = hidden(CFrame.lookAt(at, target))
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Color = color
		s.Brightness = brightness
		s.Range = 40
		s.Angle = 75
		s.Shadows = shadows
		s.Parent = p
		addLight(s, brightness)
	end

	-- The platform and its two lower steps; the top of the platform is y = 0.
	column(34, 1.2, Vector3.new(0, -3.6, 0), STONE:Lerp(Color3.new(), 0.45))
	column(30, 1.2, Vector3.new(0, -2.4, 0), STONE:Lerp(Color3.new(), 0.3))
	stone(column(26, 1.2, Vector3.new(0, -1.2, 0), STONE), SLABS)
	for _ = 1, 8 do -- worn flagstones
		local angle, radius = rng:NextNumber(0, math.pi * 2), rng:NextNumber(7, 11.5)
		local height = rng:NextNumber(0.08, 0.2)
		block(
			Vector3.new(rng:NextNumber(2.4, 4.2), height, rng:NextNumber(2.2, 3.6)),
			CFrame.new(math.sin(angle) * radius, height / 2 - 0.01, math.cos(angle) * radius)
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
			STONE:Lerp(rng:NextNumber() < 0.5 and Color3.new() or Color3.new(1, 1, 1), rng:NextNumber(0.04, 0.2))
		)
	end

	-- The rune circle: two painted layers and the aura's glow on one flat face, all tinted in the bloodline's colour.
	local function floorGui(size: number, height: number): (Part, SurfaceGui)
		local flat = part(
			Enum.PartType.Block,
			Vector3.new(size, 0.05, size),
			CFrame.new(0, height, 0),
			Color3.new(),
			Enum.Material.SmoothPlastic
		)
		flat.Transparency = 1
		local face = Instance.new("SurfaceGui")
		face.Face = Enum.NormalId.Top
		face.CanvasSize = Vector2.new(1024, 1024)
		face.LightInfluence = 0
		face.Parent = flat
		return flat, face
	end
	local _, circleFace = floorGui(CIRCLE_SIZE, 0.2)
	local function floorImage(image: string): ImageLabel
		local label = Instance.new("ImageLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Image = image
		label.Parent = circleFace
		return label
	end
	local aura = floorImage(GLOW)
	aura.ImageTransparency = 1
	local rings: { Ring } = {}
	for _, entry in CIRCLE do
		table.insert(rings, { image = floorImage(entry.image), speed = entry.speed })
	end
	local floorHolder = hidden(CFrame.new(0, 0.8, 0))
	local floor = Instance.new("PointLight")
	floor.Color = Theme.GOLD
	floor.Brightness = 0.8
	floor.Range = 14
	floor.Parent = floorHolder
	addLight(floor, 0.8)

	-- The broken arch behind the figure, its opening framing them.
	local archDepth = 7
	local before = #model:GetChildren()
	block(Vector3.new(2.2, 9, 2.2), CFrame.new(-3.6, 4.5, archDepth), STONE)
	block(
		Vector3.new(2.2, 6.2, 2.2),
		CFrame.new(3.6, 3.1, archDepth) * CFrame.Angles(0, 0.1, 0),
		STONE:Lerp(Color3.new(), 0.1)
	)
	block(Vector3.new(5.4, 1.5, 2.2), CFrame.new(-1.6, 9.4, archDepth) * CFrame.Angles(0, 0, -0.14), STONE)
	block(
		Vector3.new(2.4, 1.2, 2.0),
		CFrame.new(2.3, 6.7, archDepth) * CFrame.Angles(0.1, 0.3, 0.4),
		STONE:Lerp(Color3.new(), 0.2)
	)
	block(Vector3.new(2.6, 1.4, 2), CFrame.new(6.2, 0.7, archDepth - 2.5) * CFrame.Angles(0.2, 0.7, 0.1), STONE)
	for i = 1, 6 do -- pillars of different broken heights in a half circle
		local angle = math.rad(-78 + (i - 1) * 31.2)
		local radius = rng:NextNumber(11, 14)
		column(
			rng:NextNumber(1.8, 2.6),
			rng:NextNumber(3, 11),
			Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius),
			STONE:Lerp(Color3.new(), rng:NextNumber(0.05, 0.3))
		)
	end
	for _ = 1, 4 do -- fallen drum pieces
		local at = Vector3.new(rng:NextNumber(-9, 9), 0, rng:NextNumber(-2, 10))
		at = at.Unit * math.max(at.Magnitude, 8) -- clear of the figure and the braziers
		stone(
			part(
				Enum.PartType.Cylinder,
				Vector3.new(rng:NextNumber(1.2, 2), 2, 2),
				CFrame.new(at.X, 1, at.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0),
				STONE:Lerp(Color3.new(), 0.15),
				Enum.Material.Granite
			),
			MASONRY
		)
	end
	for i, child in model:GetChildren() do
		if i > before and child:IsA("Part") then
			table.insert(tall, child)
		end
	end
	for _, side in { -1, 1 } do -- iron braziers
		local iron = Color3.fromRGB(34, 32, 32)
		column(0.5, 2.4, Vector3.new(side * 4.6, 0, 4), iron).Material = Enum.Material.Metal
		column(1.8, 0.6, Vector3.new(side * 4.6, 2.4, 4), iron).Material = Enum.Material.Metal
		local holder = hidden(CFrame.new(side * 4.6, 3.3, 4))
		local flame = emitter(holder, "rbxasset://textures/particles/fire_main.dds", Color3.fromRGB(255, 150, 60))
		flame.LightEmission = 1
		flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
		flame.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		flame.Lifetime = NumberRange.new(0.7, 1.1)
		flame.Rate = 22
		flame.Speed = NumberRange.new(1.5, 2.5)
		flame.Acceleration = Vector3.new(0, 3, 0)
		flame.SpreadAngle = Vector2.new(12, 12)
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 160, 80)
		glow.Brightness = 0.6
		glow.Range = 11
		glow.Parent = holder
		addLight(glow, 0.6)
	end

	-- The far backdrop: ruins and hills the haze turns into pale shapes.
	for i = 1, 8 do
		local angle = math.rad(-95 + (i - 1) * 27)
		local hill = i % 3 == 0
		local far = rng:NextNumber(480, 720)
		local height = if hill then rng:NextNumber(160, 260) else rng:NextNumber(90, 170)
		local width = if hill then height else rng:NextNumber(14, 30)
		part(
			if hill then Enum.PartType.Ball else Enum.PartType.Block,
			Vector3.new(width, height, width),
			CFrame.new(math.sin(angle) * far, if hill then -0.42 * height else -30, math.cos(angle) * far)
				* CFrame.Angles(0, rng:NextNumber(0, 3), rng:NextNumber(-0.06, 0.06)),
			Color3.fromRGB(60, 68, 88),
			Enum.Material.SmoothPlastic
		)
	end

	-- Mist low around the platform's edge and below it, and far away; none of it is seen from beneath.
	for _, mist in
		{
			{ 46, -2.2, 24, 1.5, 0.78 },
			{ 84, -6, 38, 1.2, 0.82 },
			{ 420, -34, 80, 1, 0.85 },
		}
	do
		local holder = part(
			Enum.PartType.Block,
			Vector3.new(mist[1], 1, mist[1]),
			CFrame.new(0, mist[2], 0),
			Color3.new(),
			Enum.Material.SmoothPlastic
		)
		holder.Transparency = 1
		local e = emitter(holder, SMOKE, Color3.fromRGB(128, 140, 164))
		e.Size = NumberSequence.new(mist[3])
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, mist[5]),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(8, 10)
		e.Rate = mist[4]
		e.Speed = NumberRange.new(0.3, 0.8)
		e.RotSpeed = NumberRange.new(-3, 3)
		e.LightInfluence = 0.6
	end
	local dustHolder = part(
		Enum.PartType.Block,
		Vector3.new(30, 10, 30),
		CFrame.new(0, 5, 0),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	dustHolder.Transparency = 1
	local dust = emitter(dustHolder, SPARKLE, Color3.fromRGB(255, 214, 140))
	dust.LightEmission = 1
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.12),
		NumberSequenceKeypoint.new(1, 0),
	})
	dust.Transparency = NumberSequence.new(0.3)
	dust.Lifetime = NumberRange.new(5, 8)
	dust.Rate = 8
	dust.Speed = NumberRange.new(0.2, 0.5)

	-- Light on the figure: moon rims from inside the arch, one soft key at the front left. Only the high rim casts shadows.
	local head = Vector3.new(0, 4, 0)
	spot(Vector3.new(-1.5, 10, 5.2), head, MOON, 2, true)
	spot(Vector3.new(6, 7, 4), head, MOON, 1.1, false)
	spot(Vector3.new(-5, 6.5, -9), head, WARM, 0.7, false)
	spot(Vector3.new(2.5, 5, -10), head, WARM, 1.2, false) -- the camera's side: the face is never left black

	-- The aura: a glow on the floor and slow wisps rising from it; both off until a bloodline is known.
	local wispHolder = part(
		Enum.PartType.Block,
		Vector3.new(4.4, 0.1, 4.4),
		CFrame.new(0, 0.1, 0),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	wispHolder.Transparency = 1
	local wisps = emitter(wispHolder, SMOKE, Theme.GOLD)
	wisps.LightEmission = 0.8
	wisps.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	wisps.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	wisps.Lifetime = NumberRange.new(2.5, 3.5)
	wisps.Rate = 5
	wisps.Speed = NumberRange.new(1.2, 2)
	wisps.Enabled = false

	-- Effects for the pick, the roll and the reveal.
	local gatherHolder =
		part(Enum.PartType.Ball, Vector3.one * 16, CFrame.new(0, 3, 0), Color3.new(), Enum.Material.SmoothPlastic)
	gatherHolder.Transparency = 1
	local gather = emitter(gatherHolder, SPARKLE, Theme.GOLD)
	gather.Shape = Enum.ParticleEmitterShape.Sphere
	gather.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	gather.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	gather.LightEmission = 1
	gather.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	gather.Lifetime = NumberRange.new(1.2, 1.5)
	gather.Speed = NumberRange.new(5, 7)
	gather.Rate = 28
	gather.Enabled = false
	local sparkHolder = hidden(CFrame.new(0, 0.3, 0))
	local sparks = emitter(sparkHolder, SPARKLE, Theme.GOLD)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.8, 1.4)
	sparks.Speed = NumberRange.new(7, 13)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.Acceleration = Vector3.new(0, -18, 0)
	sparks.Rate = 0
	local streakHolder = part(
		Enum.PartType.Block,
		Vector3.new(16, 1, 16),
		CFrame.new(0, 34, 0),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	streakHolder.Transparency = 1
	local streaks = emitter(streakHolder, SPARKLE, Color3.new(1, 1, 1))
	streaks.LightEmission = 1
	streaks.Size = NumberSequence.new(0.5)
	streaks.Lifetime = NumberRange.new(0.8, 1)
	streaks.Speed = NumberRange.new(0, 0)
	streaks.Acceleration = Vector3.new(0, -90, 0)
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Rate = 0
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Position, high.Position = Vector3.new(0, -23, 0), Vector3.new(0, 33, 0)
	low.Parent, high.Parent = floorHolder, floorHolder
	local pillar = Instance.new("Beam") -- a shaft of light: the soft dot stretched along its height
	pillar.Attachment0, pillar.Attachment1 = low, high
	pillar.Texture = GLOW
	pillar.TextureSpeed = 0
	pillar.FaceCamera = true
	pillar.LightEmission = 1
	pillar.LightInfluence = 0
	pillar.Brightness = 0
	pillar.Transparency = NumberSequence.new(0)
	pillar.Parent = floorHolder
	local waves: { Wave } = {}
	for _ = 1, 2 do -- a ring is a Frame's stroke on the face of a flat part
		local flat, face = floorGui(2, 0.24)
		face.Enabled = false
		local circle = Instance.new("Frame")
		circle.BackgroundTransparency = 1
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromScale(0.95, 0.95)
		circle.Parent = face
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = circle
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 14
		stroke.Color = Theme.GOLD
		stroke.Parent = circle
		table.insert(waves, { part = flat, stroke = stroke })
	end

	local handles: Handles = {
		rings = rings,
		lights = lights,
		floor = floor,
		wisps = wisps,
		gather = gather,
		sparks = sparks,
		streaks = streaks,
		pillar = pillar,
		waves = waves,
		tall = tall,
		tint = function(color: Color3)
			aura.ImageColor3 = color
			for _, ring in rings do
				ring.image.ImageColor3 = color:Lerp(Color3.new(1, 1, 1), 0.15)
			end
			floor.Color = color
			wisps.Color = ColorSequence.new(color)
			sparks.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.3))
			gather.Color = ColorSequence.new(color)
			pillar.Color = ColorSequence.new(color)
			for _, wave in waves do
				wave.stroke.Color = color:Lerp(Color3.new(1, 1, 1), 0.2)
			end
		end,
		aura = function(on: boolean)
			aura.ImageTransparency = if on then 0.45 else 1
			wisps.Enabled = on
		end,
	}
	return model, handles
end
