--!strict
-- Vista pass for the gazebo concept image (2026-12-15), on the Week 1 far landmarks:
-- a waterfall down the Solarian Citadel's front stair, a lava cap, smoke plume and embers on the Draconic Volcano,
-- and a golden World Tree (recoloured leaves, floating rock isles, gold motes).
-- Run once through Studio MCP execute_luau in Edit; it sets VistaUpgrade on the Vistas folder and skips if set.
-- Each recoloured tree part keeps its old colour in the attribute OrigColor.

local SS = game:GetService("ServerStorage")

local KIT = SS:WaitForChild("GameeeKit")
local world = (workspace :: any).Map.Week1_MythWorld :: Folder
assert(world:GetAttribute("Owner") == "jackon-jn", "Week1_MythWorld is not ours to change")
local vistas = world:FindFirstChild("Vistas") :: Folder
if vistas:GetAttribute("VistaUpgrade") then
	return "VistaUpgrade already done"
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function emitter(props: { [string]: any }, parent: Instance): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- far scenery: every client keeps it
	m.Parent = vistas
	return m
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end

-- Citadel waterfall: the stair profile at x 72, read by raycasts (z, y): keep door, stair foot, terrace, base tier, snow.
local falls = model("CitadelFalls")
local X, WIDTH = 72, 140 -- 56 was ~20 px wide from the plaza (Gate 2); 140 still fits between the front towers
local PROFILE = {
	Vector2.new(-2618, 850),
	Vector2.new(-2495, 731),
	Vector2.new(-2491, 690),
	Vector2.new(-2442, 648),
	Vector2.new(-2438, 597),
}
local WATER, FOAM = rgb(110, 185, 230), rgb(225, 242, 255)
for i = 1, #PROFILE - 1 do
	local a = Vector3.new(X, PROFILE[i].Y, PROFILE[i].X)
	local b = Vector3.new(X, PROFILE[i + 1].Y, PROFILE[i + 1].X)
	local along = CFrame.lookAt((a + b) / 2, b)
	local len = (b - a).Magnitude
	local sheet = part({
		Name = "Sheet" .. i,
		Size = Vector3.new(WIDTH, 1, len + 2),
		CFrame = along + along.UpVector * 1.5, -- just above the stone, on its outward side
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.15,
		Color = WATER,
		Transparency = 0.05,
	}, falls)
	part({ -- a pale streak down the middle reads as flow from far away
		Name = "Flow" .. i,
		Size = Vector3.new(WIDTH * 0.45, 0.4, len + 2),
		CFrame = along + along.UpVector * 2.1,
		Material = Enum.Material.Neon,
		Color = FOAM,
		Transparency = 0.2,
	}, falls)
	emitter({
		Name = "Glints",
		Rate = math.floor(len / 3),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(2, 6),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -30, 0),
		Size = seq(6, 10),
		Transparency = seq(0.3, 1),
		Color = ColorSequence.new(FOAM),
		LightEmission = 0.5,
	}, sheet)
	part({
		Name = "Foam" .. i,
		Size = Vector3.new(WIDTH + 4, 2.5, 5),
		CFrame = CFrame.new(b + along.UpVector * 1.8),
		Material = Enum.Material.Neon,
		Color = FOAM,
		Transparency = 0.25,
	}, falls)
end
part({ -- the gold spout on the keep face the water pours from
	Name = "Spout",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(4, 34, 34),
	CFrame = CFrame.new(X, PROFILE[1].Y + 16, PROFILE[1].X) * CFrame.Angles(0, math.rad(90), 0),
	Material = Enum.Material.Metal,
	Color = rgb(214, 170, 72),
}, falls)
for _, at in { PROFILE[3], PROFILE[5] } do
	local base = part({
		Name = "Mist",
		Size = Vector3.new(WIDTH, 4, 20),
		CFrame = CFrame.new(X, at.Y + 2, at.X + 8),
		Transparency = 1,
	}, falls)
	emitter({
		Name = "Mist",
		Texture = SMOKE,
		Rate = 6,
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(6, 12),
		SpreadAngle = Vector2.new(40, 40),
		Size = seq(30, 70),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Color = ColorSequence.new(FOAM),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-10, 10),
	}, base)
end

-- Volcano: the summit plateau is about y 1430-1460 around (2320, -2600) (raycast grid on the kit mesh).
local volcano = model("VolcanoFx")
local SUMMIT = Vector3.new(2320, 1452, -2600)
part({
	Name = "LavaCap",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(6, 90, 90),
	CFrame = CFrame.new(SUMMIT) * CFrame.Angles(0, 0, math.rad(90)),
	Material = Enum.Material.Neon,
	Color = rgb(255, 110, 30),
}, volcano)
local vent = part({
	Name = "Vent",
	Size = Vector3.new(80, 10, 80),
	CFrame = CFrame.new(SUMMIT + Vector3.new(0, 30, 0)),
	Transparency = 1,
}, volcano)
emitter({
	Name = "Smoke",
	Texture = SMOKE,
	Rate = 2.5,
	Lifetime = NumberRange.new(22, 30),
	Speed = NumberRange.new(25, 40),
	SpreadAngle = Vector2.new(12, 12),
	EmissionDirection = Enum.NormalId.Top,
	Acceleration = Vector3.new(6, 1, 2),
	Size = seq(120, 420),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.7, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Color = ColorSequence.new(rgb(55, 50, 50), rgb(130, 125, 120)),
	Rotation = NumberRange.new(0, 360),
	RotSpeed = NumberRange.new(-10, 10),
}, vent)
emitter({
	Name = "Embers",
	Rate = 12,
	Lifetime = NumberRange.new(3, 5),
	Speed = NumberRange.new(40, 70),
	SpreadAngle = Vector2.new(30, 30),
	EmissionDirection = Enum.NormalId.Top,
	Acceleration = Vector3.new(0, -12, 0),
	Size = seq(10, 2),
	Color = ColorSequence.new(rgb(255, 170, 60), rgb(255, 80, 20)),
	LightEmission = 1,
}, vent)

-- World Tree: gold leaves on the kit mesh and on its low-quality impostor, rock isles around the crown, gold motes.
local tree = vistas:FindFirstChild("WorldTree") :: Model
local GOLD_LEAF: { [string]: Color3 } = {
	Leaf = rgb(255, 226, 70), -- saturated: haze at ~2,800 studs greys out a softer gold
	LeafDark = rgb(248, 188, 30),
	NeonMint = rgb(255, 214, 130),
}
local recoloured = 0
for _, p in tree:GetDescendants() do
	if p:IsA("BasePart") then
		local new = GOLD_LEAF[p.Name:match("_(%a+)$") or p.Name] -- kit meshes are named by suffix alone (Leaf)
		if
			not new
			and p:IsDescendantOf(tree:FindFirstChild("Impostor") :: Instance)
			and p.Material == Enum.Material.Grass
		then
			new = rgb(225, 180, 78)
		end
		if new then
			p:SetAttribute("OrigColor", p.Color)
			p.Color = new
			if p.Material == Enum.Material.LeafyGrass then -- its texture washes the gold out to grey
				p:SetAttribute("OrigMaterial", p.Material.Name)
				p.Material = Enum.Material.SmoothPlastic
			end
			recoloured += 1
		end
	end
end
local isles = model("WorldTreeIsles")
local CROWN = Vector3.new(-1900, 0, -2100)
local rng = Random.new(15)
for k = 0, 5 do
	local isle = (KIT:FindFirstChild(if k % 2 == 0 then "FloatIsle_A" else "FloatIsle_B") :: Model):Clone()
	isle.Name = "Isle" .. (k + 1)
	isle:ScaleTo(rng:NextNumber(2.6, 3.8))
	local a = math.rad(k * 60 + 15)
	local r = rng:NextNumber(430, 490)
	isle:PivotTo(
		CFrame.new(CROWN + Vector3.new(math.cos(a) * r, rng:NextNumber(820, 1280), math.sin(a) * r))
			* CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
	)
	isle.Parent = isles
end
local motes = part({
	Name = "Motes",
	Size = Vector3.new(700, 500, 700),
	CFrame = CFrame.new(CROWN + Vector3.new(0, 1180, 0)),
	Transparency = 1,
}, isles)
emitter({
	Name = "GoldMotes",
	Rate = 25,
	Lifetime = NumberRange.new(6, 10),
	Speed = NumberRange.new(2, 6),
	SpreadAngle = Vector2.new(180, 180),
	Size = seq(14, 0),
	Color = ColorSequence.new(rgb(255, 214, 120)),
	LightEmission = 1,
}, motes)

vistas:SetAttribute("VistaUpgrade", true)
return `falls {#falls:GetChildren()} parts, volcano {#volcano:GetChildren()}, tree recoloured {recoloured}, isles {#isles:GetChildren()}`
