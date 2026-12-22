--!strict
-- The study behind the tome menu: a wooden desk with the closed leather tome, a candle and drifting gold dust. Built
-- on this client only, far outside the map, and destroyed with the menu. TomeMenu drives it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local MapArt = require(script.Parent.Parent.Parent.MapArt)
local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)

local HOME = CFrame.new(-7000, 200, -7000) -- outside every zone and the skyline's reach
local W, L, T = 4.4, 6, 0.8 -- the closed book: width, length and thickness in studs
local COVER = 0.12 -- thickness of a cover board
local FOV = 40
local HOVER_TILT = math.rad(5) -- how far the cover lifts under the pointer
local OPEN_SECONDS = 1.1
local SHEETS = 5 -- loose pages that follow the cover over
local GOLD = Theme.GOLD
local LEATHER = Color3.fromRGB(79, 41, 27) -- darker than Theme.LEATHER: the study lamps lift it

export type Set = {
	hover: (on: boolean) -> (),
	open: () -> (), -- yields until the book lies open
	bookRect: () -> (Vector2, Vector2), -- viewport position and size of the closed cover
	destroy: () -> (),
}

local TomeSet = {}

function TomeSet.new(): Set
	local still = GuiService.ReducedMotionEnabled
	local folder = Instance.new("Folder")
	folder.Name = "TomeStudy"

	local function part(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = HOME * at
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
		return p
	end

	-- A dark room, so neither sky nor sun reaches the desk.
	for _, wall in
		{
			{ Vector3.new(60, 1, 60), Vector3.new(0, 24, 0) },
			{ Vector3.new(60, 1, 60), Vector3.new(0, -12, 0) },
			{ Vector3.new(1, 40, 60), Vector3.new(-30, 6, 0) },
			{ Vector3.new(1, 40, 60), Vector3.new(30, 6, 0) },
			{ Vector3.new(60, 40, 1), Vector3.new(0, 6, -30) },
			{ Vector3.new(60, 40, 1), Vector3.new(0, 6, 30) },
		}
	do
		part("Wall", wall[1], CFrame.new(wall[2]), Color3.fromRGB(20, 14, 10), Enum.Material.SmoothPlastic)
	end
	for i = -4, 4 do
		local tone = Theme.WOOD:Lerp(Theme.WOOD_DARK, 0.35 + (i % 3) * 0.12)
		part("Plank", Vector3.new(40, 1, 2.96), CFrame.new(0, -0.5, i * 3), tone, Enum.Material.Wood)
	end
	part("DeskUnder", Vector3.new(40, 0.8, 28), CFrame.new(0, -0.62, 0), Color3.fromRGB(24, 16, 10), Enum.Material.Wood)

	-- The book: back board, spine and page block stay; the front cover swings on the spine edge (x = -W / 2).
	local half = Vector3.new(W, COVER, L)
	part("Back", half, CFrame.new(0, COVER / 2, 0), LEATHER, Enum.Material.Leather)
	local spine = part(
		"Spine",
		Vector3.new(L, T, T),
		CFrame.new(-W / 2, T / 2, 0) * CFrame.Angles(0, math.rad(90), 0),
		LEATHER,
		Enum.Material.Leather
	)
	spine.Shape = Enum.PartType.Cylinder
	part(
		"Pages",
		Vector3.new(W - 0.22, T - COVER * 2, L - 0.3),
		CFrame.new(0, T / 2, 0),
		Theme.PAPER_SHADE,
		Enum.Material.SmoothPlastic
	)
	for i = 1, 4 do -- the page edges
		local y = COVER + (T - COVER * 2) * i / 5
		part(
			"Leaf",
			Vector3.new(W - 0.2, 0.015, L - 0.28),
			CFrame.new(0, y, 0),
			Theme.INK_MUTED,
			Enum.Material.SmoothPlastic
		)
	end
	for _, z in { -0.36, -0.12, 0.12, 0.36 } do -- raised bands on the spine
		local band = part(
			"Band",
			Vector3.new(0.12, T + 0.08, T + 0.08),
			CFrame.new(-W / 2, T / 2, z * L) * CFrame.Angles(0, math.rad(90), 0),
			GOLD,
			Enum.Material.Metal
		)
		band.Shape = Enum.PartType.Cylinder
	end

	local cover: { [BasePart]: CFrame } = {} -- cover part -> its place relative to the hinge
	local hinge = CFrame.new(-W / 2, T, 0)
	local function onCover(p: BasePart)
		cover[p] = (HOME * hinge):ToObjectSpace(p.CFrame)
	end
	local board = part("Cover", half, CFrame.new(0, T - COVER / 2, 0), LEATHER, Enum.Material.Leather)
	onCover(board)
	local endpaper = part(
		"Endpaper",
		Vector3.new(W - 0.24, 0.02, L - 0.3),
		CFrame.new(0, T - COVER - 0.005, 0),
		Theme.PAPER_SHADE,
		Enum.Material.SmoothPlastic
	)
	onCover(endpaper)
	local top = T + 0.02
	for _, sx in { -1, 1 } do
		onCover(
			part(
				"Rim",
				Vector3.new(0.07, 0.05, L - 0.36),
				CFrame.new(sx * (W / 2 - 0.18), top, 0),
				GOLD,
				Enum.Material.Metal
			)
		)
		onCover(
			part(
				"Rim",
				Vector3.new(W - 0.36, 0.05, 0.07),
				CFrame.new(0, top, sx * (L / 2 - 0.18)),
				GOLD,
				Enum.Material.Metal
			)
		)
		for _, sz in { -1, 1 } do
			-- A triangular gold corner: a wedge laid flat, its right angle in the book's corner.
			local wedge = Instance.new("WedgePart")
			wedge.Name = "Corner"
			wedge.Size = Vector3.new(0.12, 1, 1)
			local up, back = Vector3.new(-sx, 0, 0), Vector3.new(0, 0, sz)
			local at = Vector3.new(sx * (W / 2 - 0.48), T + 0.03, sz * (L / 2 - 0.48))
			wedge.CFrame = HOME * CFrame.fromMatrix(at, up:Cross(back), up, back)
			wedge.Color = GOLD
			wedge.Material = Enum.Material.Metal
			wedge.Anchored = true
			wedge.CanCollide = false
			wedge.CanQuery = false
			wedge.CanTouch = false
			wedge.Parent = folder
			onCover(wedge)
			local stud = part(
				"Stud",
				Vector3.new(0.2, 0.2, 0.2),
				CFrame.new(sx * (W / 2 - 0.36), T + 0.1, sz * (L / 2 - 0.36)),
				Theme.WAX,
				Enum.Material.Glass
			)
			stud.Shape = Enum.PartType.Ball
			onCover(stud)
		end
	end

	-- The embossed face of the cover.
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Top
	face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	face.PixelsPerStud = 130
	face.LightInfluence = 0.35
	face.Parent = board
	local canvas = Instance.new("Frame")
	canvas.BackgroundTransparency = 1
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.Size = UDim2.fromOffset(W * 130, L * 130)
	canvas.Rotation = 90 -- a Top face runs its canvas along the part's Z
	canvas.Parent = face
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = 1
	inner.Position = UDim2.fromScale(0.14, 0.11)
	inner.Size = UDim2.fromScale(0.72, 0.78)
	inner.Parent = canvas
	Theme.stroke(inner, GOLD, 3, 0.25)
	local function gilt(text: string, y: number, height: number, size: number): TextLabel
		local label = Theme.label(canvas, text, {
			size = size,
			title = true,
			color = Theme.GOLD:Lerp(Theme.TEXT, 0.25),
			alignX = Enum.TextXAlignment.Center,
		})
		label.Position = UDim2.fromScale(0.16, y)
		label.Size = UDim2.fromScale(0.68, height)
		label.TextScaled = true
		label.TextStrokeTransparency = 0.35
		return label
	end
	gilt("AEVRATHOS", 0.17, 0.14, 100)
	gilt("The Unwritten Era", 0.77, 0.07, 40)
	for _, y in { 0.33, 0.74 } do
		local rule = MapArt.divider(canvas, 250)
		rule.Position = UDim2.fromScale(0.5, y)
	end
	local glow = MapArt.image(canvas, "glow", 420)
	glow.Position = UDim2.fromScale(0.5, 0.53)
	glow.ImageColor3 = Theme.GOLD
	glow.ImageTransparency = 0.75
	local seal = MapArt.image(canvas, "compass", 230)
	seal.Position = UDim2.fromScale(0.5, 0.53)

	-- Candle and inkwell.
	local wax = part(
		"Candle",
		Vector3.new(1.5, 0.7, 0.7),
		CFrame.new(4.6, 0.75, -2.6) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(196, 176, 140),
		Enum.Material.SmoothPlastic
	)
	wax.Shape = Enum.PartType.Cylinder
	local dish = part(
		"Dish",
		Vector3.new(0.12, 1.5, 1.5),
		CFrame.new(4.6, 0.06, -2.6) * CFrame.Angles(0, 0, math.rad(90)),
		GOLD,
		Enum.Material.Metal
	)
	dish.Shape = Enum.PartType.Cylinder
	local flame = part(
		"Flame",
		Vector3.new(0.2, 0.42, 0.2),
		CFrame.new(4.6, 1.72, -2.6),
		Color3.fromRGB(255, 150, 60),
		Enum.Material.Neon
	)
	local flameMesh = Instance.new("SpecialMesh")
	flameMesh.MeshType = Enum.MeshType.Sphere
	flameMesh.Parent = flame
	local well = part(
		"Inkwell",
		Vector3.new(0.8, 0.9, 0.9),
		CFrame.new(-4.4, 0.4, -2.3) * CFrame.Angles(0, 0, math.rad(90)),
		Theme.INK,
		Enum.Material.Glass
	)
	well.Shape = Enum.PartType.Cylinder
	part(
		"Quill",
		Vector3.new(0.04, 3, 0.26),
		CFrame.new(-4.75, 1.6, -2.7) * CFrame.Angles(math.rad(-22), 0, math.rad(20)),
		Color3.fromRGB(176, 164, 140),
		Enum.Material.SmoothPlastic
	)

	local function light(at: Vector3, color: Color3, brightness: number, range: number): PointLight
		local holder = part("Lamp", Vector3.one * 0.2, CFrame.new(at), color, Enum.Material.SmoothPlastic)
		holder.Transparency = 1
		local lamp = Instance.new("PointLight")
		lamp.Color = color
		lamp.Brightness = brightness
		lamp.Range = range
		lamp.Parent = holder
		return lamp
	end
	light(Vector3.new(-3, 8, 4), Color3.fromRGB(255, 230, 196), 0.8, 26)
	local candle = light(Vector3.new(4.4, 2.6, -2.4), Color3.fromRGB(255, 160, 80), 2, 16)
	local rim = light(Vector3.new(0, 2.6, 0), Theme.GOLD, 0, 9) -- rises under the pointer

	local air = part("Air", Vector3.new(12, 0.2, 9), CFrame.new(0, 0.6, 0), GOLD, Enum.Material.SmoothPlastic)
	air.Transparency = 1
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(255, 214, 130))
	dust.LightEmission = 1
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.07),
		NumberSequenceKeypoint.new(1, 0),
	})
	dust.Transparency = NumberSequence.new(0.25)
	dust.Lifetime = NumberRange.new(4, 7)
	dust.Rate = if still then 0 else 9
	dust.Speed = NumberRange.new(0.15, 0.5)
	dust.SpreadAngle = Vector2.new(40, 40)
	dust.Rotation = NumberRange.new(0, 360)
	dust.Parent = air

	-- Loose sheets inside the book; they follow the cover over when it opens.
	local sheets: { Part } = {}
	for _ = 1, SHEETS do
		local sheet = part(
			"Sheet",
			Vector3.new(W - 0.24, 0.015, L - 0.32),
			CFrame.new(0, T - COVER - 0.03, 0),
			Theme.PAPER,
			Enum.Material.SmoothPlastic
		)
		sheet.Transparency = 1
		table.insert(sheets, sheet)
	end

	local lift, liftGoal = 0, 0
	local opened = Instance.new("NumberValue") -- 0 closed .. 1 lying open; tweened by open()
	opened.Parent = folder
	local function pose()
		local swing = opened.Value * math.pi + lift * (1 - opened.Value)
		local turn = HOME * hinge * CFrame.Angles(0, 0, swing)
		for p, place in cover do
			p.CFrame = turn * place
		end
		for i, sheet in sheets do
			local t = math.clamp(opened.Value * 1.5 - i * 0.09, 0, 1)
			sheet.Transparency = if t > 0 then 0 else 1
			local at = HOME * CFrame.new(-W / 2, T - COVER + i * 0.004, 0)
			sheet.CFrame = at * CFrame.Angles(0, 0, t * math.pi * 0.985) * CFrame.new(W / 2 - 0.05, 0, 0)
		end
	end

	local camera = workspace.CurrentCamera :: Camera
	local player = Players.LocalPlayer
	local oldFov = camera.FieldOfView
	-- Far enough back to fit the open book on narrow windows too.
	local function view(): CFrame
		local size = camera.ViewportSize
		local aspect = size.X / math.max(size.Y, 1)
		local t = opened.Value
		local distance = math.max(9.6, 9.6 * 1.45 / math.max(aspect, 0.4)) * (1 + 0.35 * t)
		local focus = Vector3.new(-W / 2 * t, 0.4, 0)
		return HOME * CFrame.lookAt(focus + Vector3.new(0, 0.94, 0.34) * distance, focus)
	end
	folder.Parent = workspace
	player:SetAttribute("InTome", true) -- Ambience keeps its rain and motes out of the study
	local loop = RunService.RenderStepped:Connect(function(dt: number)
		-- set every frame: a respawn hands the camera back to Roblox's own scripts
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = FOV
		local now = os.clock()
		local drift = if still
			then CFrame.new()
			else CFrame.Angles(math.sin(now * 0.31) * 0.006, 0, math.sin(now * 0.23) * 0.006)
		camera.CFrame = view() * drift
		lift += (liftGoal - lift) * math.min(1, dt * 9)
		rim.Brightness = lift / HOVER_TILT * 2.2
		glow.ImageTransparency = 0.75 - lift / HOVER_TILT * 0.25
		if not still then
			candle.Brightness = 2 + math.noise(now * 3) * 0.7
		end
		pose()
	end)

	local set = {}
	function set.hover(on: boolean)
		liftGoal = if on then HOVER_TILT else 0
	end
	function set.open()
		Sounds.play("PageTurn", nil, 0.7)
		if still then
			opened.Value = 1
			return
		end
		dust:Emit(40)
		local swing = TweenService:Create(
			opened,
			TweenInfo.new(OPEN_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Value = 1 }
		)
		swing:Play()
		task.delay(OPEN_SECONDS * 0.5, function()
			if folder.Parent then
				Sounds.play("PaperRustle", nil, 0.5)
			end
		end)
		task.wait(OPEN_SECONDS)
	end
	function set.bookRect(): (Vector2, Vector2)
		local low, high = Vector2.one * math.huge, Vector2.one * -math.huge
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local at = camera:WorldToViewportPoint((HOME * CFrame.new(sx * W / 2, T, sz * L / 2)).Position)
				low = low:Min(Vector2.new(at.X, at.Y))
				high = high:Max(Vector2.new(at.X, at.Y))
			end
		end
		return low, high - low
	end
	function set.destroy()
		loop:Disconnect()
		camera.FieldOfView = oldFov
		player:SetAttribute("InTome", nil)
		folder:Destroy()
	end
	return set
end

return TomeSet
