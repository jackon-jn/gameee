--!strict
-- Second pass against the owner's reference images (2026-12-15), from a fresh reviewer's side-by-side: the town wall
-- read as a thin cream band (the references show heavy grey stone with wooden catwalks and arrow slits, brief zone F),
-- the altar's top tier had no water (the references show a fountain basin around the book's pedestal, brief zone B),
-- and the forge read as a closed box (brief zone D: open-air, smoking chimney, glowing furnace). Run once through
-- Studio MCP execute_luau in Edit, after unwritten_match_refs.luau. The forge's south wall moves to
-- ServerStorage.MapArchive.SpawnHubRefs2; never deletes.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")

local hub = (workspace :: any).Map.SpawnHub
assert(hub:GetAttribute("RefsMatched"), "run unwritten_match_refs.luau first")
assert(not hub:GetAttribute("RefsPass2"), "already done")
local archiveRoot = SS:FindFirstChild("MapArchive") :: Folder
assert(archiveRoot, "MapArchive missing")
local rng = Random.new(1216)
local counts: { [string]: number } = {}
local function bump(key: string, n: number?)
	counts[key] = (counts[key] or 0) + (n or 1)
end
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local function jitter(c: Color3, n: number): Color3
	return rgb(
		math.clamp(c.R * 255 + rng:NextInteger(-n, n), 0, 255),
		math.clamp(c.G * 255 + rng:NextInteger(-n, n), 0, 255),
		math.clamp(c.B * 255 + rng:NextInteger(-n, n), 0, 255)
	)
end
local function newPart(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end
-- Dressing: never in the way, never hit by a ray or touched.
local function trim(props: { [string]: any }, parent: Instance): BasePart
	props.CanCollide, props.CanQuery, props.CanTouch = false, false, false
	return newPart(props, parent)
end
local function folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local WOOD = rgb(110, 76, 48)
local SLIT = rgb(38, 34, 30)

-- 1. Town wall: grey stone, as in every reference.
local fg = hub.FortifiedGates
local STONE = rgb(150, 146, 138)
for _, d in fg:GetDescendants() do
	if d:IsA("BasePart") and d.Material == Enum.Material.Limestone and d.BrickColor.Name == "Cashmere" then
		d.Color = jitter(STONE, 5)
		bump("stone")
	end
end

-- 2. Catwalks along the inner face at the wall-walk height, braced underneath, railed on the town side; arrow slits on
-- both faces. A segment is skipped where anything solid (the wall stair, a roof, terrain) sits under its catwalk.
-- The club banners stood in the east catwalk's space (x 192-197); all four move 2.5 west so their spacing holds.
for _, p in hub.LandscapingAndProps:GetChildren() do
	if p:IsA("BasePart") and p.Name:match("^ClubBanner%d") then
		p.Position -= Vector3.new(2.5, 0, 0)
		bump("bannersMoved")
	end
end
local walks = folder("Catwalks", fg)
local slits = folder("ArrowSlits", fg)
local overlap = OverlapParams.new()
local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.FilterDescendantsInstances = { workspace.Terrain }
for _, w in fg:GetChildren() do
	if not (w:IsA("BasePart") and w.Name == "Wall") then
		continue
	end
	local alongX = w.Size.X > w.Size.Z
	local length = alongX and w.Size.X or w.Size.Z
	local half = (alongX and w.Size.Z or w.Size.X) / 2
	local c = w.Position
	local thin = alongX and c.Z or c.X
	local inward = thin > 0 and -1 or 1
	local top = c.Y + w.Size.Y / 2 + 0.6 -- coping
	local function at(along: number, t: number, y: number): Vector3
		return alongX and Vector3.new(c.X + along, y, t) or Vector3.new(t, y, c.Z + along)
	end
	local function size(a: number, y: number, t: number): Vector3
		return alongX and Vector3.new(a, y, t) or Vector3.new(t, y, a)
	end

	for _, face in { -1, 1 } do
		for _, k in { -0.25, 0.25 } do
			trim({
				Name = "ArrowSlit",
				Size = size(0.7, 3.6, 0.12),
				Position = at(k * length, thin + face * (half + 0.06), c.Y + 9),
				Material = Enum.Material.SmoothPlastic,
				Color = SLIT,
			}, slits)
			bump("slits")
		end
	end

	local walkT = thin + inward * (half + 0.3 + 1.5)
	local check = CFrame.new(at(0, walkT, top - 2.7))
	local blocked = false
	for _, p in workspace:GetPartBoundsInBox(check, size(length, 5.4, 3), overlap) do
		if p.CanCollide and not (p:IsDescendantOf(fg) and not p.Name:match("^WallStair")) then
			blocked = true
			break
		end
	end
	for a = -length / 2 + 1, length / 2 - 1, 6 do
		if workspace:Raycast(at(a, walkT, top + 10), Vector3.new(0, -15, 0), terrainOnly) then
			blocked = true
		end
	end
	if blocked then
		bump("walkSkipped")
		continue
	end
	newPart({
		Name = "Catwalk",
		Size = size(length, 0.6, 3),
		Position = at(0, walkT, top - 0.3),
		Material = Enum.Material.WoodPlanks,
		Color = jitter(WOOD, 6),
	}, walks)
	newPart({
		Name = "CatwalkRail",
		Size = size(length, 0.3, 0.3),
		Position = at(0, walkT + inward * 1.35, top + 2.4),
		Material = Enum.Material.Wood,
		Color = WOOD,
	}, walks)
	for a = -length / 2 + 1.5, length / 2 - 1, 7 do
		trim({
			Name = "CatwalkPost",
			Size = size(0.35, 2.4, 0.35),
			Position = at(a, walkT + inward * 1.35, top + 1.2),
			Material = Enum.Material.Wood,
			Color = WOOD,
		}, walks)
		-- 45-degree brace from the wall face down to the catwalk's outer edge
		local brace = trim(
			{ Name = "CatwalkBrace", Size = Vector3.new(0.5, 4, 0.5), Material = Enum.Material.Wood, Color = WOOD },
			walks
		)
		local axis = alongX and Vector3.xAxis or Vector3.zAxis
		local tilt = inward * (alongX and 1 or -1) * math.rad(45)
		brace.CFrame = CFrame.new(at(a, thin + inward * (half + 1.4), top - 2)) * CFrame.fromAxisAngle(axis, tilt)
	end
	bump("catwalks")
end

-- 3. Altar fountain: a shallow basin on the top tier around the pedestal, with a rim, lilies and a jet.
local alt = hub.CentralAltar
local tier3 = alt.Tier3 :: BasePart
local tierTop = tier3.Position.Y + tier3.Size.X / 2
local fountain = folder("Fountain", alt)
trim({
	Name = "FountainWater",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(0.5, 22, 22),
	CFrame = CFrame.new(0, tierTop + 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
	Material = Enum.Material.Glass,
	Color = rgb(88, 170, 190),
	Transparency = 0.35,
	Reflectance = 0.1,
}, fountain)
for i = 0, 23 do
	local a = i / 24 * math.pi * 2
	newPart({
		Name = "FountainRim",
		Size = Vector3.new(3.2, 1, 1.2),
		CFrame = CFrame.new(math.cos(a) * 11.6, tierTop + 0.5, math.sin(a) * 11.6)
			* CFrame.Angles(0, -a + math.pi / 2, 0),
		Material = Enum.Material.Sandstone,
		Color = jitter(rgb(214, 200, 170), 4),
	}, fountain)
	bump("rim")
end
for _ = 1, 5 do
	local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(5, 10)
	trim({
		Name = "Lily",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 1.6, 1.6),
		CFrame = CFrame.new(math.cos(a) * r, tierTop + 0.48, math.sin(a) * r) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.SmoothPlastic,
		Color = rgb(80, 140, 70),
	}, fountain)
end
local basinFx = (alt :: Instance):FindFirstChild("Basin")
local sample = basinFx and basinFx:FindFirstChildWhichIsA("ParticleEmitter", true)
assert(sample, "no basin emitter to copy")
local jet = Instance.new("Attachment")
jet.Name = "FountainJet"
jet.Position = Vector3.new(0, alt.Pedestal.Size.Y / 2 + 0.2, 0)
jet.Parent = alt.Pedestal
local spray = sample:Clone()
spray.SpreadAngle = Vector2.new(25, 25)
spray.Parent = jet

-- 4. Forge: open the south side on timber posts, light the furnace, smoke from the chimney.
local fm = hub.ForgeAndMarket
local wallS = fm.ForgeWallS :: BasePart
local archive = folder("SpawnHubRefs2", archiveRoot)
local wMin, wMax = wallS.Position - wallS.Size / 2 - Vector3.one, wallS.Position + wallS.Size / 2 + Vector3.one
local moving: { Instance } = { wallS }
for _, p in fm.ForgeFrame:GetChildren() do
	if p:IsA("BasePart") then
		local q = p.Position
		if q.X > wMin.X and q.X < wMax.X and q.Y > wMin.Y and q.Y < wMax.Y and q.Z > wMin.Z and q.Z < wMax.Z then
			table.insert(moving, p)
		end
	end
end
local timber = fm.ForgeFrame:FindFirstChild("Timber") :: BasePart
for _, inst in moving do
	inst:SetAttribute("ArchivedFrom", inst:GetFullName())
	local tags = CS:GetTags(inst)
	if #tags > 0 then
		inst:SetAttribute("ArchivedTags", table.concat(tags, ","))
		for _, t in tags do
			CS:RemoveTag(inst, t)
		end
	end
	inst.Parent = archive
	bump("archived")
end
local postY = wallS.Position.Y
for _, x in { wallS.Position.X - wallS.Size.X / 2 + 1, wallS.Position.X, wallS.Position.X + wallS.Size.X / 2 - 1 } do
	newPart({
		Name = "ForgePost",
		Size = Vector3.new(1.6, wallS.Size.Y, 1.6),
		Position = Vector3.new(x, postY, wallS.Position.Z),
		Material = timber.Material,
		Color = timber.Color,
	}, fm.ForgeFrame)
	bump("posts")
end
trim({
	Name = "ForgeBeam",
	Size = Vector3.new(wallS.Size.X, 1.4, 1.8),
	Position = Vector3.new(wallS.Position.X, postY + wallS.Size.Y / 2 - 0.7, wallS.Position.Z),
	Material = timber.Material,
	Color = timber.Color,
}, fm.ForgeFrame)
local mouth = fm.FurnaceMouth :: BasePart
if not mouth:FindFirstChildOfClass("PointLight") then
	local glow = Instance.new("PointLight")
	glow.Color = rgb(255, 140, 60)
	glow.Range = 18
	glow.Brightness = 2.5
	glow.Shadows = false
	glow.Parent = mouth
end
local chimney = fm.Chimney :: BasePart
local smokeAt = Instance.new("Attachment")
smokeAt.Name = "SmokeTop"
smokeAt.Position = Vector3.new(0, chimney.Size.Y / 2 + 0.5, 0)
smokeAt.Parent = chimney
local smoke = Instance.new("ParticleEmitter")
smoke.Name = "ChimneySmoke"
smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
smoke.Color = ColorSequence.new(rgb(120, 116, 112), rgb(175, 172, 168))
smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 7) })
smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
smoke.Lifetime = NumberRange.new(5, 7)
smoke.Rate = 6
smoke.Speed = NumberRange.new(4, 6)
smoke.SpreadAngle = Vector2.new(8, 8)
smoke.Acceleration = Vector3.new(1.5, 1, 0)
smoke.RotSpeed = NumberRange.new(-20, 20)
smoke.Rotation = NumberRange.new(0, 360)
smoke.Parent = smokeAt

hub:SetAttribute("RefsPass2", true)
local keys = {}
for k, v in counts do
	table.insert(keys, k .. "=" .. v)
end
table.sort(keys)
return table.concat(keys, " ")
