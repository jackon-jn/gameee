--!strict
-- What the player sees above the clouds: a huge globe whose top is the cloud sea, painted cloud sheets and standing
-- cumulus on it, a glowing ring on its horizon and aurora curtains. Built on the first climb, taken out of the world
-- below the clouds. Just above the clouds it all stands still. Higher up everything but the globe is a small copy near
-- the camera that looks the same: at low graphics quality the engine does not draw things thousands of studs away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.CloudAtmosphereConfig)
local Cumulus = require(script.Parent.Cumulus)

local P = Config.PLANET
-- as high as the whiteout is still full: the globe comes and goes unseen, and its flat facets never cut the view
local TOP = Config.CLOUD_TOP_Y - Config.EDGE
local CENTRE = Vector3.new(0, TOP - P.radius, 0)
local SHEET = 8000 -- width of one painted cloud sheet
local PLATE = 2000 -- a part's largest useful size; a mesh scales it up, and culling still sees a large part
local RING_EDGE = 0.8 -- the ring's bright line, as a share of the image's half-width (tools/make_sky_textures.py)
local SMALL = 0.1 -- the copy's scale: at 0.25 graphics level 8 still leaves out the ring and the cumulus
local SMALL_FROM = 250 -- studs above the cloud sea: the last of the whiteout hides far clouds coming in
local TOWER_REACH, TOWER_FROM = 1500, 850 -- near the Book Tower wait until its crown is well below, or the copy hides it
local FOLLOW = "HighSkyFollow"
local SEA_DAY = Color3.fromRGB(214, 212, 232)
local SEA_SPACE = Color3.fromRGB(88, 104, 196)

local Planet = {}

local folder: Folder? = nil
local globe: { BasePart } = {}
local ring: BasePart? = nil
local ringMesh: SpecialMesh? = nil
local ringDecal: Decal? = nil
local aurora: BasePart? = nil
local far: { BasePart } = {} -- cloud sheets and cumulus
local farAt: { CFrame } = {} -- where each stands at full size
local farNow: { CFrame } = {} -- reused every frame
local small = false
local seaMix = -1
local floor: Folder? = nil
local floorMix = -1

local function part(name: string, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- A flat square carrying `texture` on its upper side, `width` studs wide.
local function plate(name: string, parent: Instance, texture: string, width: number): (Part, SpecialMesh, Decal)
	local p = part(name, parent)
	p.Size = Vector3.new(PLATE, 1, PLATE)
	p.Transparency = 1
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Brick
	mesh.Scale = Vector3.new(width / PLATE, 1, width / PLATE)
	mesh.Parent = p
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Top
	decal.Texture = texture
	decal.Parent = p
	return p, mesh, decal
end

local function buildAurora(parent: Instance): BasePart
	local holder = part("Aurora", parent)
	holder.Size = Vector3.one
	holder.Transparency = 1
	-- built small: it only ever shows in space
	local n, distance = Config.AURORA.curtains, Config.AURORA.distance * SMALL
	local span = distance * 0.075
	for i = 1, n do
		local a = i * 0.075 + math.sin(i * 0.5) * 0.05
		local r = distance * (1 + math.sin(i * 0.9) * 0.1)
		local foot = Vector3.new(math.cos(a) * r, distance * (0.05 + math.sin(i * 0.8) * 0.023), math.sin(a) * r)
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		low.Position = foot
		high.Position = foot + Vector3.new(0, distance * (0.214 + 0.071 * math.sin(i * 1.7)), 0)
		low.Parent, high.Parent = holder, holder
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = high, low -- the image's top is drawn at Attachment0
		beam.Width0, beam.Width1 = span * 2.7, span * 2.4 -- the texture's sides are clear: neighbours overlap
		beam.FaceCamera = true
		beam.Segments = 6
		beam.LightEmission, beam.LightInfluence = 1, 0
		beam.Texture = Config.TEXTURES.aurora
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = 0 -- it scrolls by default
		beam.Color = ColorSequence.new(Color3.fromRGB(130, 90, 255), Color3.fromRGB(80, 255, 170))
		beam.Parent = holder
	end
	return holder
end

local function build(low: boolean): Folder
	local made = Instance.new("Folder")
	made.Name = "HighSky"
	-- the engine draws a ball mesh with few sides: copies turned against each other round off its outline
	for i = 1, 9 do
		local ball = part("Globe", made)
		ball.Size = Vector3.one * 1000
		ball.CFrame = CFrame.new(CENTRE) * CFrame.Angles(math.rad(i * 5.3), math.rad(i * 37), math.rad(i * 8.7))
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.one * P.radius * 2 / 1000
		mesh.Parent = ball
		table.insert(globe, ball)
	end
	for i = 0, 6 do
		local lean = if i == 0
			then CFrame.identity
			else CFrame.Angles(0, i * math.pi / 3 + 0.3, 0) * CFrame.Angles(math.rad(13), 0, 0)
		local sheet = plate("CloudSheet", made, Config.TEXTURES.planetClouds, SHEET)
		-- each a little higher than the last, so crossing sheets never flicker
		sheet.CFrame = CFrame.new(CENTRE)
			* lean
			* CFrame.new(0, P.radius + 20 + i * 6, 0)
			* CFrame.Angles(0, i * 1.9, 0)
		table.insert(far, sheet)
		table.insert(farAt, sheet.CFrame)
	end
	local rng = Random.new(7)
	local count = if low then P.clouds // 2 else P.clouds
	for i = 1, count do
		local width = rng:NextNumber(P.cloudSize.X, P.cloudSize.Y)
		local cloud = Cumulus.make(rng, width)
		if not cloud then
			break
		end
		-- a sunflower spread: even, with no rows to notice
		local r, a = math.sqrt((i - 0.5) / count) * P.cloudReach, i * 2.39996
		local x, z = math.cos(a) * r, math.sin(a) * r
		local y = CENTRE.Y + math.sqrt(P.radius ^ 2 - x * x - z * z)
		cloud.CFrame = CFrame.new(x, y + cloud.Size.Y * 0.3, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		cloud.Parent = made
		table.insert(far, cloud)
		table.insert(farAt, cloud.CFrame)
	end
	local p, mesh, decal = plate("HorizonGlow", made, Config.TEXTURES.horizonRing, PLATE)
	ring, ringMesh, ringDecal = p, mesh, decal
	aurora = buildAurora(made)
	return made
end

-- The glow lies on the circle where the line of sight touches the globe.
local function placeRing(eye: Vector3, scale: number)
	local glow, mesh = ring, ringMesh
	local up = eye - CENTRE
	local away = up.Magnitude
	if not (glow and mesh) or away <= P.radius then
		return
	end
	local ratio = P.radius / away
	local width = 2 * P.radius * math.sqrt(1 - ratio * ratio) / RING_EDGE * scale
	mesh.Scale = Vector3.new(width / PLATE, 1, width / PLATE)
	local axis = up / away
	local centre = CENTRE + axis * P.radius * ratio
	glow.CFrame = CFrame.fromMatrix(eye + (centre - eye) * scale, axis:Cross(Vector3.zAxis).Unit, axis)
end

-- Every frame, or the small copy would visibly swim against the globe.
local function follow()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	for i, at in farAt do
		farNow[i] = at.Rotation + (eye + (at.Position - eye) * SMALL)
	end
	Workspace:BulkMoveTo(far, farNow, Enum.BulkMoveMode.FireCFrameChanged)
	placeRing(eye, SMALL)
	local curtains = aurora
	if curtains then
		curtains.CFrame = CFrame.new(eye) * CFrame.Angles(0, math.sin(os.clock() * 0.02) * 0.1, 0)
	end
end

local function setSmall(on: boolean)
	if on == small then
		return
	end
	small = on
	local factor = if on then SMALL else 1 / SMALL
	for _, item in far do
		local mesh = item:FindFirstChildOfClass("SpecialMesh")
		if mesh then
			mesh.Scale = Vector3.new(mesh.Scale.X * factor, 1, mesh.Scale.Z * factor)
		else
			item.Size *= factor
		end
	end
	if on then
		-- after every camera script, the breach's shake included
		RunService:BindToRenderStep(FOLLOW, Enum.RenderPriority.Last.Value, follow)
		follow()
	else
		RunService:UnbindFromRenderStep(FOLLOW)
		Workspace:BulkMoveTo(far, farAt, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- The copy may not come between the camera and the player, so a camera zoomed far out switches higher up.
local function wantSmall(eye: Vector3): boolean
	local camera = Workspace.CurrentCamera
	local zoom = if camera then (camera.CFrame.Position - camera.Focus.Position).Magnitude else 0
	local from = math.max(SMALL_FROM, (zoom + 10) / SMALL)
	if Vector2.new(eye.X, eye.Z).Magnitude < TOWER_REACH then
		from = math.max(from, TOWER_FROM)
	end
	return eye.Y - TOP > (if small then from - 40 else from) -- the 40 keeps it from flapping at the edge
end

-- The cloud floor between the land and the cloud layer, while the eye is over it and still under the whiteout.
function Planet.floor(y: number, over: boolean)
	local share = if over then 0 else Config.floorShare(y)
	if share == floorMix then
		return
	end
	floorMix = share
	if share == 0 then
		if floor then
			floor.Parent = nil
		end
		return
	end
	local home = floor
	if not home then
		local made = Instance.new("Folder")
		made.Name = "CloudFloor"
		local F = Config.FLOOR
		local base = part("Base", made)
		base.Size = Vector3.new(PLATE, 1, PLATE)
		base.Position = Vector3.new(0, F.y - 20, 0)
		base.Color = SEA_DAY
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Brick
		mesh.Scale = Vector3.new(F.base / PLATE, 1, F.base / PLATE)
		mesh.Parent = base
		for i = 0, 8 do
			local sheet = plate("CloudSheet", made, Config.TEXTURES.planetClouds, F.sheet)
			-- each a little higher than the last, so overlapping sheets never flicker
			sheet.CFrame = CFrame.new((i % 3 - 1) * F.step, F.y + i * 8, (i // 3 - 1) * F.step)
				* CFrame.Angles(0, i * 1.9, 0)
		end
		floor = made
		home = made
	end
	for _, item in (home :: Folder):GetDescendants() do
		if item:IsA("Decal") or item.Name == "Base" then
			(item :: any).Transparency = 1 - share
		end
	end
	(home :: Folder).Parent = Workspace
end

-- `space` 0 to 1.
function Planet.update(eye: Vector3, space: number, low: boolean)
	local home = folder
	if eye.Y <= TOP then
		if home and home.Parent then
			setSmall(false)
			home.Parent = nil
		end
		return
	end
	if not home then
		home = build(low)
		folder = home
	end
	if not (home :: Folder).Parent then
		(home :: Folder).Parent = Workspace
	end
	setSmall(wantSmall(eye))
	if math.abs(space - seaMix) > 0.01 then
		seaMix = space
		for _, ball in globe do
			ball.Color = SEA_DAY:Lerp(SEA_SPACE, space)
		end
	end

	local decal = ringDecal
	if decal then
		decal.Transparency = if eye.Y > Config.CLOUD_TOP_Y then 0.75 * (1 - space) else 1
	end
	if not small then
		placeRing(eye, 1)
	end

	local curtains = aurora
	if curtains then
		local show = space > 0.02 and not low
		for i, beam in curtains:GetChildren() do
			if beam:IsA("Beam") then
				beam.Enabled = show
				if show then
					local clear = 1 - space * (0.65 + 0.2 * math.sin(os.clock() * 0.6 + i * 0.35))
					-- one value: a beam this large is not drawn when the sequence ends at 1, so the texture fades it
					beam.Transparency = NumberSequence.new(clear)
				end
			end
		end
	end
end

return Planet
