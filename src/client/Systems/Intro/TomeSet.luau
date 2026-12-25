--!strict
-- The study behind the tome menu: a wooden desk with the closed cloth-bound tome and drifting gold dust. Built
-- on this client only, far outside the map, and destroyed with the menu. TomeMenu drives it.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Parent.Theme)
local TomeArt = require(script.Parent.TomeArt)

local HOME = CFrame.new(-7000, 200, -7000) -- outside every zone and the skyline's reach
local W, L, T = 4.4, 6, 0.8 -- the closed book: width, length and thickness in studs
local COVER = 0.12 -- thickness of a cover board
local FOV = 40
local HOVER_TILT = math.rad(5) -- how far the cover lifts under the pointer
local OPEN_SECONDS = 1.1
local SHEETS = 5 -- loose pages that follow the cover over
local GOLD = Theme.GOLD
local CLOTH = TomeArt.CLOTH
local PAPER = Color3.fromRGB(150, 134, 100) -- darker than the page art: the lamps lift it to the same tan
local KEY = 0.6 -- the room's fill light; the pool on the book comes from the spot
local POOL = 1.6

export type Set = {
	hover: (on: boolean) -> (),
	open: () -> (), -- yields until the book lies open
	pause: (on: boolean) -> (), -- the stage takes the camera: lights and dust off, the camera loop leaves it alone
	bookRect: () -> (Vector2, Vector2), -- position and size of the closed cover, in ScreenGui space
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
		part("Wall", wall[1], CFrame.new(wall[2]), Color3.fromRGB(11, 8, 6), Enum.Material.SmoothPlastic)
	end
	for i = -4, 4 do
		local tone = Color3.fromRGB(96, 68, 52):Lerp(Color3.fromRGB(70, 48, 38), (i % 3) * 0.3)
		part("Plank", Vector3.new(40, 1, 2.96), CFrame.new(0, -0.5, i * 3), tone, Enum.Material.Wood)
	end
	part("DeskUnder", Vector3.new(40, 0.8, 28), CFrame.new(0, -0.62, 0), Color3.fromRGB(24, 16, 10), Enum.Material.Wood)
	-- The desk darkens toward its edges: four dark-to-clear strips on a pane just above the planks (no light, no shadow).
	local pane =
		part("DeskShade", Vector3.new(40, 0.05, 27), CFrame.new(0, 0.03, 0), Color3.new(), Enum.Material.SmoothPlastic)
	pane.Transparency = 1
	local shade = Instance.new("SurfaceGui")
	shade.Face = Enum.NormalId.Top
	shade.LightInfluence = 0
	shade.Parent = pane
	for _, edge in { { 0, 0, 0 }, { 1, 0, 180 }, { 0, 0, 90 }, { 0, 1, 270 } } do -- x, y anchor and gradient angle
		local strip = Instance.new("Frame")
		strip.AnchorPoint = Vector2.new(edge[1], edge[2])
		strip.BackgroundColor3 = Color3.new()
		strip.BorderSizePixel = 0
		strip.Position = UDim2.fromScale(edge[1], edge[2])
		strip.Size = if edge[3] % 180 == 0 then UDim2.fromScale(0.42, 1) else UDim2.fromScale(1, 0.46)
		strip.Parent = shade
		local fade = Instance.new("UIGradient")
		fade.Rotation = edge[3]
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.7, 0.4), -- about where a wide window ends
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = strip
	end

	-- The book: back board, spine and page block stay; the front cover swings on the spine edge (x = -W / 2).
	local half = Vector3.new(W, COVER, L)
	part("Back", half, CFrame.new(0, COVER / 2, 0), CLOTH, Enum.Material.SmoothPlastic)
	local spine = part(
		"Spine",
		Vector3.new(L, T, T),
		CFrame.new(-W / 2, T / 2, 0) * CFrame.Angles(0, math.rad(90), 0),
		CLOTH,
		Enum.Material.Leather -- smooth plastic shows a grey shine along the round spine
	)
	spine.Shape = Enum.PartType.Cylinder
	part(
		"Pages",
		Vector3.new(W - 0.22, T - COVER * 2, L - 0.3),
		CFrame.new(0, T / 2, 0),
		PAPER,
		Enum.Material.SmoothPlastic
	)
	for i = 1, 4 do -- the page edges
		local y = COVER + (T - COVER * 2) * i / 5
		part(
			"Leaf",
			Vector3.new(W - 0.2, 0.015, L - 0.28),
			CFrame.new(0, y, 0),
			PAPER:Lerp(Theme.WOOD_DARK, 0.4),
			Enum.Material.SmoothPlastic
		)
	end
	for _, z in { -0.42, -0.34, 0.34, 0.42 } do -- a pair of raised bands near each end of the spine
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
	local board = part("Cover", half, CFrame.new(0, T - COVER / 2, 0), CLOTH, Enum.Material.SmoothPlastic)
	onCover(board)
	local endpaper = part(
		"Endpaper",
		Vector3.new(W - 0.24, 0.02, L - 0.3),
		CFrame.new(0, T - COVER - 0.005, 0),
		PAPER,
		Enum.Material.SmoothPlastic
	)
	onCover(endpaper)
	for _, sz in { -1, 1 } do
		-- A gold corner on the open edge, in layers that catch the lamp: a flat triangle plate, a smaller raised plate in
		-- darker gold, a bright trim along the raised plate's long edge and two rivets. The right angle is in the book's corner.
		local up, back = Vector3.new(-1, 0, 0), Vector3.new(0, 0, sz)
		local function plate(name: string, side: number, inset: number, lift: number, thick: number, color: Color3)
			local wedge = Instance.new("WedgePart")
			wedge.Name = name
			wedge.Size = Vector3.new(thick, side, side)
			local at = Vector3.new(W / 2 - inset - side / 2, T + lift, sz * (L / 2 - inset - side / 2))
			wedge.CFrame = HOME * CFrame.fromMatrix(at, up:Cross(back), up, back)
			wedge.Color = color
			wedge.Material = Enum.Material.Metal
			wedge.Anchored = true
			wedge.CanCollide = false
			wedge.CanQuery = false
			wedge.CanTouch = false
			wedge.Parent = folder
			onCover(wedge)
		end
		plate("Corner", 1.3, 0.02, 0.03, 0.12, GOLD)
		plate("CornerInner", 0.9, 0.12, 0.1, 0.1, GOLD:Lerp(Theme.WOOD_DARK, 0.35))
		-- No Reflectance on any of it: the room's grey sky would turn the gold to silver.
		onCover(
			part(
				"CornerTrim",
				Vector3.new(1.18, 0.04, 0.05),
				CFrame.new(W / 2 - 0.57, T + 0.16, sz * (L / 2 - 0.57)) * CFrame.Angles(0, sz * math.rad(45), 0),
				GOLD:Lerp(Color3.new(1, 1, 1), 0.25),
				Enum.Material.Metal
			)
		)
		for _, rivet in { { 0.4, 0.68 }, { 0.68, 0.4 } } do
			local ball = part(
				"Rivet",
				Vector3.one * 0.14,
				CFrame.new(W / 2 - rivet[1], T + 0.17, sz * (L / 2 - rivet[2])),
				GOLD:Lerp(Color3.new(1, 1, 1), 0.2),
				Enum.Material.Metal
			)
			ball.Shape = Enum.PartType.Ball
			onCover(ball)
		end
	end

	-- The printed face of the cover.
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
	TomeArt.picture(canvas, TomeArt.COVER)
	local function gilt(text: string, y: number, height: number, size: number)
		local label = Theme.label(canvas, text, {
			size = size,
			title = true,
			color = Theme.GOLD:Lerp(Theme.TEXT, 0.25),
			alignX = Enum.TextXAlignment.Center,
		})
		label.Position = UDim2.fromScale(0.2, y)
		label.Size = UDim2.fromScale(0.6, height)
		label.TextScaled = true
	end
	gilt("AEVRATHOS", 0.69, 0.095, 90)
	gilt("THE UNWRITTEN ERA", 0.795, 0.05, 36)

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
	local key = light(Vector3.new(-3, 8, 4), Color3.fromRGB(255, 240, 220), KEY, 26)
	local candle = light(Vector3.new(4.4, 5, -3), Color3.fromRGB(255, 208, 160), 1, 20)
	local rim = light(Vector3.new(0, 2.6, 0), Theme.GOLD, 0, 9) -- rises under the pointer
	local poolHolder = part("Lamp", Vector3.one * 0.2, CFrame.new(0, 9, 0), Color3.new(), Enum.Material.SmoothPlastic)
	poolHolder.Transparency = 1
	local pool = Instance.new("SpotLight") -- the pool of light on the book
	pool.Color = Color3.fromRGB(255, 226, 184)
	pool.Brightness = POOL
	pool.Angle = 50
	pool.Range = 18
	pool.Face = Enum.NormalId.Bottom
	pool.Parent = poolHolder

	local air = part("Air", Vector3.new(12, 0.2, 9), CFrame.new(0, 0.6, 0), GOLD, Enum.Material.SmoothPlastic)
	air.Transparency = 1
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(255, 226, 150))
	dust.LightEmission = 1
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, 0.1),
		NumberSequenceKeypoint.new(1, 0),
	})
	dust.Transparency = NumberSequence.new(0.08)
	dust.Lifetime = NumberRange.new(4, 7)
	dust.Rate = if still then 0 else 12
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
			PAPER,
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
			local wait = i * 0.07 -- each sheet leaves after the one before it, so none passes through the cover
			local t = math.clamp((opened.Value - wait) / (1 - wait), 0, 1)
			sheet.Transparency = if t > 0 then 0 else 1
			local at = HOME * CFrame.new(-W / 2, T - COVER + i * 0.004, 0)
			sheet.CFrame = at * CFrame.Angles(0, 0, t * math.pi * 0.985) * CFrame.new(W / 2 - 0.05, 0, 0)
		end
	end

	local camera = workspace.CurrentCamera :: Camera
	local player = Players.LocalPlayer
	local oldFov = camera.FieldOfView
	-- Far enough back to fit the open book on narrow windows too. The closed book sits a little high: the hint goes under it.
	local function view(): CFrame
		local size = camera.ViewportSize
		local aspect = size.X / math.max(size.Y, 1)
		local t = opened.Value
		local distance = math.max(10.8, 9.6 * 1.45 / math.max(aspect, 0.4)) * (1 + 0.2 * t)
		local focus = Vector3.new(-W / 2 * t, 0.4, 0.3 * (1 - t))
		return HOME * CFrame.lookAt(focus + Vector3.new(0, 0.94, 0.34) * distance, focus)
	end
	folder.Parent = workspace
	player:SetAttribute("InTome", true) -- Ambience keeps its rain and motes out of the study
	local paused = false
	local loop = RunService.RenderStepped:Connect(function(dt: number)
		if paused then
			return
		end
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
		-- A faint candle flicker. It also has to change: a lamp built while the camera was still far away in the world is
		-- not drawn until one of its properties changes.
		local flicker = math.sin(now * 5.1) * 0.02 + math.sin(now * 8.3) * 0.015
		key.Brightness = KEY + flicker
		candle.Brightness = 1 + flicker
		pool.Brightness = POOL + flicker
		pose()
	end)

	local lamps: { Light } = { key, candle, rim, pool }
	local set = {}
	function set.hover(on: boolean)
		liftGoal = if on then HOVER_TILT else 0
	end
	-- While the hero stage uses the camera: no lights, no dust, and the camera is left alone.
	function set.pause(on: boolean)
		paused = on
		for _, lamp in lamps do
			lamp.Enabled = not on
		end
		dust.Enabled = not on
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
				local at = camera:WorldToScreenPoint((HOME * CFrame.new(sx * W / 2, T, sz * L / 2)).Position)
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
