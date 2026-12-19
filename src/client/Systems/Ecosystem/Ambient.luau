--!strict
-- Client-only ambient life round the camera: bird flocks, daytime butterflies over grass, night fireflies at lake
-- rims and river banks, the spin of parts tagged SpitRoast and sparks on parts tagged ForgeSparks. Time of day is
-- Lighting.ClockTime. Everything is local and cheap: a few dozen small parts, none of them replicated.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Eco = require(ReplicatedStorage.Shared.Ecosystem)
local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)

local A = Eco.AMBIENT
local DAY_FROM, DAY_TO = 6.0, 18.5

type Mote = { part: Part, home: Vector3, seed: number, speed: number, retry: number }

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }

local function isDay(): boolean
	local t = Lighting.ClockTime
	return t >= DAY_FROM and t < DAY_TO
end

local function dot(color: Color3, material: Enum.Material, size: Vector3): Part
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, material
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	return p
end

local function segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local len2 = ab:Dot(ab)
	local t = if len2 > 0 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
	return (p - (a + ab * t)).Magnitude
end

local function nearWater(x: number, z: number): boolean
	local p = Vector2.new(x, z)
	for _, lake in WorldLayout.LAKES do
		if math.abs((p - lake.c).Magnitude - lake.r) < A.waterMargin then
			return true
		end
	end
	for _, river in WorldLayout.RIVERS do
		for i = 2, #river.points do
			if segDist(p, river.points[i - 1], river.points[i]) < river.width / 2 + A.waterMargin then
				return true
			end
		end
	end
	return false
end

-- A ground point within `range` of `around` (outside the hub square), optionally only where `accept` says yes.
local function groundNear(around: Vector3, range: number, accept: ((Vector3, RaycastResult) -> boolean)?): Vector3?
	for _ = 1, 8 do
		local a, d = math.random() * math.pi * 2, range * math.sqrt(math.random())
		local x, z = around.X + math.cos(a) * d, around.Z + math.sin(a) * d
		if math.abs(x) > HubLayout.HALF or math.abs(z) > HubLayout.HALF then
			local hit = workspace:Raycast(Vector3.new(x, around.Y + 400, z), Vector3.new(0, -900, 0), terrainOnly)
			if hit and hit.Material ~= Enum.Material.Water and (accept == nil or accept(hit.Position, hit)) then
				return hit.Position
			end
		end
	end
	return nil
end

local Ambient = {}

-- The wyvern before the World Tree: five dark parts re-posed every frame (body, head, tail, two flapping wings). Built
-- on the client so it shows from the spawn, past the streaming radius.
local function wyvern(parent: Instance): (CFrame, number) -> ()
	local s = A.wyvern.span / 90
	local function piece(size: Vector3): Part
		local p = dot(Color3.fromRGB(46, 34, 40), Enum.Material.SmoothPlastic, size * s)
		p.Parent = parent
		return p
	end
	local body, head, tail = piece(Vector3.new(9, 8, 34)), piece(Vector3.new(5, 5, 12)), piece(Vector3.new(3, 3, 30))
	local wingL, wingR = piece(Vector3.new(42, 1.5, 22)), piece(Vector3.new(42, 1.5, 22))
	return function(cf: CFrame, flap: number)
		body.CFrame = cf
		head.CFrame = cf * CFrame.new(0, 3 * s, -22 * s)
		tail.CFrame = cf * CFrame.new(0, 0, 30 * s) * CFrame.Angles(0.15, 0, 0)
		wingL.CFrame = cf * CFrame.new(-4 * s, 2 * s, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(-21 * s, 0, 0)
		wingR.CFrame = cf * CFrame.new(4 * s, 2 * s, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(21 * s, 0, 0)
	end
end

function Ambient.start()
	local folder = Instance.new("Folder")
	folder.Name = "EcosystemAmbient"
	folder.Parent = workspace

	local birds: { Mote } = {}
	local flies: { Mote } = {} -- butterflies by day, fireflies by night, one pool
	for _ = 1, A.birdFlocks * A.birdsPerFlock do
		local p = dot(Color3.fromRGB(40, 40, 46), Enum.Material.SmoothPlastic, Vector3.new(2.4, 0.3, 0.9))
		p.Parent = folder
		table.insert(
			birds,
			{ part = p, home = Vector3.zero, seed = math.random() * 100, speed = 0.15 + math.random() * 0.1, retry = 0 }
		)
	end
	for _ = 1, A.fireflies do
		local p = dot(Color3.fromRGB(255, 240, 150), Enum.Material.Neon, Vector3.new(0.5, 0.5, 0.5))
		p.Parent = folder
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color = 6, 1, p.Color
		light.Parent = p
		table.insert(flies, { part = p, home = Vector3.zero, seed = math.random() * 100, speed = 0, retry = 0 })
	end

	local poseWyvern = wyvern(folder)
	local wasDay: boolean? = nil
	local flockCentre = Vector3.zero
	local nextHome = 0
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if cam == nil then
			return
		end
		local camPos, now = cam.CFrame.Position, os.clock()
		local day = isDay()
		-- the mote pool changes look with the hour: butterflies (first A.butterflies) by day, fireflies by night
		if day ~= wasDay then
			wasDay = day
			for i, m in flies do
				m.home = Vector3.zero
				local butterfly = i <= A.butterflies
				m.part.Size = if day then Vector3.new(0.9, 0.1, 0.7) else Vector3.new(0.5, 0.5, 0.5)
				m.part.Color = if day then Color3.fromHSV(math.random(), 0.7, 1) else Color3.fromRGB(255, 240, 150)
				m.part.Material = if day then Enum.Material.SmoothPlastic else Enum.Material.Neon
				local light = m.part:FindFirstChildOfClass("PointLight")
				if light then
					light.Enabled = not day
				end
				m.part.Parent = if (day and butterfly) or not day then folder else nil
			end
		end
		-- a mote whose home is out of range (or unset) moves its home to a fresh spot round the camera; with no spot
		-- (no water near at night, an island in the sky) it waits a second before 8 more raycasts
		for _, m in flies do
			local away = m.home == Vector3.zero or (m.home - camPos).Magnitude > A.moteRange * 1.4
			if m.part.Parent and away and now >= m.retry then
				local home = groundNear(camPos, A.moteRange, function(pos)
					return if day then true else nearWater(pos.X, pos.Z)
				end)
				m.home = if home then home + Vector3.new(0, 3 + math.random() * 5, 0) else Vector3.zero
				m.part.Transparency = if home then 0 else 1
				m.retry = if home then 0 else now + 1
			end
			if m.home ~= Vector3.zero then
				local t = now * 0.6 + m.seed
				local at = m.home + Vector3.new(math.sin(t * 1.3) * 5, math.sin(t * 2.1) * 1.5, math.cos(t * 0.9) * 5)
				local flap = if day then math.sin(now * 14 + m.seed) * 0.7 else 0
				m.part.CFrame = CFrame.new(at) * CFrame.Angles(flap, t, 0)
			end
		end
		-- bird flocks glide in wide circles high above a spot that follows the camera
		if now >= nextHome then
			nextHome = now + 25
			flockCentre = camPos
				+ Vector3.new(math.random(-1, 1) * A.birdRange * 0.5, 0, math.random(-1, 1) * A.birdRange * 0.5)
		end
		do
			-- the wyvern glides in a circle, banked into the turn, beating its wings in bursts
			local a = now * A.wyvern.omega
			local centre = WorldLayout.POI.worldTree * A.wyvern.along
			local at = Vector3.new(
				centre.X + math.cos(a) * A.wyvern.radius,
				A.wyvern.altitude + math.sin(now * 0.3) * 40,
				centre.Y + math.sin(a) * A.wyvern.radius
			)
			local heading = Vector3.new(-math.sin(a), 0, math.cos(a))
			local beat = 0.3 + 0.7 * math.max(0, math.sin(now * 0.25))
			poseWyvern(CFrame.lookAt(at, at + heading) * CFrame.Angles(0, 0, -0.35), math.sin(now * 3) * 0.45 * beat)
		end
		for i, b in birds do
			b.part.Parent = if day then folder else nil
			local flock = (i - 1) // A.birdsPerFlock
			local a = now * b.speed + flock * 2.1 + (i % A.birdsPerFlock) * 0.12
			local at = flockCentre
				+ Vector3.new(math.cos(a) * 120, 90 + flock * 18 + math.sin(b.seed + now) * 3, math.sin(a) * 120)
			b.part.CFrame = CFrame.new(at) * CFrame.Angles(math.sin(now * 6 + b.seed) * 0.4, -a, 0)
		end
	end)

	-- SpitRoast parts spin; ForgeSparks parts get an emitter (both only near the camera)
	local emitters: { [Instance]: ParticleEmitter } = {}
	local function sparks(inst: Instance)
		if inst:IsA("BasePart") and not emitters[inst] then
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(255, 190, 80), Color3.fromRGB(255, 90, 20))
			e.LightEmission = 1
			e.Rate, e.Lifetime = 18, NumberRange.new(0.6, 1.2)
			e.Speed, e.SpreadAngle = NumberRange.new(6, 12), Vector2.new(35, 35)
			e.Acceleration = Vector3.new(0, -12, 0)
			e.Size = NumberSequence.new(0.35, 0)
			e.Enabled = false
			e.Parent = inst
			emitters[inst] = e
		end
	end
	for _, inst in CollectionService:GetTagged(Eco.TAGS.sparks) do
		sparks(inst)
	end
	CollectionService:GetInstanceAddedSignal(Eco.TAGS.sparks):Connect(sparks)
	CollectionService:GetInstanceRemovedSignal(Eco.TAGS.sparks):Connect(function(inst: Instance)
		local e = emitters[inst] -- streamed out or untagged: drop it so the map does not grow as the player travels
		if e then
			emitters[inst] = nil
			e:Destroy()
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if cam == nil then
			return
		end
		local camPos = cam.CFrame.Position
		for _, inst in CollectionService:GetTagged(Eco.TAGS.spit) do
			if inst:IsA("BasePart") and (inst.Position - camPos).Magnitude < A.spinRange then
				inst.CFrame *= CFrame.Angles(0, A.spitSpeed * dt, 0)
			end
		end
		for inst, e in emitters do
			local part = inst :: BasePart
			e.Enabled = part:IsDescendantOf(workspace) and (part.Position - camPos).Magnitude < A.spinRange
		end
	end)
end

return Ambient
