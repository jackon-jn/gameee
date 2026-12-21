--!strict
-- A sheet held up in both hands (the world map, the Memory Book): the camera eases into the head, the sheet rises from
-- below into two blocky hands in the character's arm colour, tilts a little, sways with walking, and a depth-of-field
-- blur softens the world behind it. Owners build their UI in `surface` (a canvas pixel is about a screen pixel) and call
-- setOpen. While any sheet is out the HUD under it is hidden and the local player's `Reading` attribute is set (Movement
-- walks at half speed). If another system takes the camera, or the character goes, every sheet closes at once.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local DISTANCE = 1.6 -- studs from the eye to the sheet
local FILL = 0.8 -- most of the free screen (below Roblox's top bar) the sheet may cover, tilt and sway included
local FILL_SMALL, SMALL = 0.86, 500 -- on a free screen under SMALL px high (phones) the sheet takes more of it
local LIFT_IN, LIFT_OUT = 0.35, 0.22 -- s to raise the sheet and to lower it
local EYE_HEIGHT = 1.5 -- studs above the root: where the head is
local EYE_PITCH = math.rad(-4) -- the head looks a little down at the sheet
local TILT = CFrame.Angles(math.rad(-7), math.rad(-4), math.rad(1.5)) -- top away, right side nearer, a slight roll
local TILT_SHIFT = -0.035 -- sheet widths to the left, so the nearer (larger) right side still centres the sheet
local DROP, DROP_BACK, DROP_PITCH = 1.15, 0.3, math.rad(-55) -- lowered: sheet heights down and back, tipped away
local DROP_SIDE, DROP_ROLL = -0.25, math.rad(18) -- lowered: a little to the left, right side up (it swings in)
local BLUR = 1 -- far intensity of the blur behind the sheet
local HUD_BELOW = 16 -- our screens under this display order (HUD, the zone banner) hide while a sheet is out
local SKIN = Color3.fromRGB(234, 184, 146) -- hands when the character has no arm colour
local BACKING = Color3.fromRGB(64, 42, 26) -- the opaque board behind the sheet's UI (it hides the sun's rays)
local FLIP = CFrame.Angles(0, math.pi, 0) -- the part's front face (where the SurfaceGui is) turned to the eye

export type Paper = {
	surface: SurfaceGui,
	setOpen: (open: boolean) -> (),
	setShape: (aspect: number?, maxCanvas: Vector2?) -> (),
	toCanvas: (screen: Vector2) -> Vector2?,
}

type Hand = { palm: BasePart, thumb: BasePart, arm: BasePart }

type Sheet = {
	paper: Paper,
	part: BasePart,
	hands: { Hand },
	aspect: number?,
	maxCanvas: Vector2?,
	open: boolean,
	alpha: number, -- 0 lowered (camera behind), 1 held (camera in the head); the Back ease overshoots a little
	from: number,
	started: number,
	duration: number,
	onLost: () -> (),
}

local player = Players.LocalPlayer
local HeldPaper = {}

local sheets: { Sheet } = {}
local active = false
local lastCamera: CFrame? = nil
local backRotation = CFrame.identity
local backOffset = Vector3.zero
local yaw = CFrame.identity
local shrink = 1 -- < 1 when a wall is closer than the sheet: the rig moves toward the eye
local phase = 0
local hiddenHud: { ScreenGui } = {}
local hiddenBody: { [BasePart]: number } = {} -- each body part's LocalTransparencyModifier before the sheet came out
local promptsWere = true
local blur: DepthOfFieldEffect? = nil
-- Other depth-of-field effects (Quality's), off while a sheet is out because only one is drawn; true = put it back on.
-- ponytail: one its owner turns off while the sheet is out still comes back on; watch Enabled if that ever matters.
local otherBlurs: { [DepthOfFieldEffect]: boolean } = {}
local otherBlurWatch: { RBXScriptConnection } = {}
local mouseGui: ScreenGui? = nil
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function near(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 0.01 and a.LookVector:Dot(b.LookVector) > 0.9999
end

local function rootOf(): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil, nil
end

local function armColour(): Color3
	local character = player.Character
	local colours = character and character:FindFirstChildOfClass("BodyColors")
	if colours then
		return colours.RightArmColor3
	end
	local arm = character and (character:FindFirstChild("Right Arm") or character:FindFirstChild("RightHand"))
	return if arm and arm:IsA("BasePart") then arm.Color else SKIN
end

local function block(name: string, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Where the sheet sits for the free screen: its canvas size (capped at maxCanvas, the sheet then shows it larger) and its
-- size in studs at the eye distance.
local function measure(camera: Camera, aspect: number?, maxCanvas: Vector2?): (Vector2, number, number, number)
	local viewport = camera.ViewportSize
	local top = GuiService:GetGuiInset().Y
	local free = Vector2.new(viewport.X, math.max(viewport.Y - top, 1))
	local ratio = aspect or free.X / free.Y
	local fill = if free.Y < SMALL then FILL_SMALL else FILL
	local height = math.min(free.Y * fill, free.X * fill / ratio)
	local studsPerPixel = 2 * DISTANCE * math.tan(math.rad(camera.FieldOfView) / 2) / viewport.Y
	local centreY = -(top + free.Y / 2 - viewport.Y / 2) * studsPerPixel
	local fit = if maxCanvas then math.min(1, maxCanvas.X / (height * ratio), maxCanvas.Y / height) else 1
	local canvas = Vector2.new(math.round(height * ratio * fit), math.round(height * fit))
	return canvas, height * ratio * studsPerPixel, height * studsPerPixel, centreY
end

local function ease(sheet: Sheet, now: number): number
	if sheet.duration <= 0 then
		return if sheet.open then 1 else 0
	end
	local t = math.clamp((now - sheet.started) / sheet.duration, 0, 1)
	local eased = if sheet.open
		then TweenService:GetValue(t, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		else TweenService:GetValue(t, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	return sheet.from + ((if sheet.open then 1 else 0) - sheet.from) * eased
end

local function placeHands(sheet: Sheet, frame: CFrame, width: number, height: number, k: number)
	for i, hand in sheet.hands do
		local side = if i == 1 then -1 else 1
		local corner = Vector3.new(side * (width / 2 - 0.07 * height), -height / 2, 0)
		hand.palm.Size = Vector3.new(0.13, 0.2, 0.07) * height * k
		hand.palm.CFrame = frame * CFrame.new((corner + Vector3.new(0, 0.05 * height, -0.05 * height)) * k)
		hand.thumb.Size = Vector3.new(0.05, 0.12, 0.045) * height * k
		hand.thumb.CFrame = frame
			* CFrame.new((corner + Vector3.new(-side * 0.035 * height, 0.09 * height, 0.03 * height)) * k)
			* CFrame.Angles(0, 0, side * math.rad(22))
		hand.arm.Size = Vector3.new(0.15, 0.6, 0.15) * height * k
		hand.arm.CFrame = frame
			* CFrame.new((corner + Vector3.new(side * 0.06 * height, -0.3 * height, 0.06 * height)) * k)
			* CFrame.Angles(math.rad(-25), 0, side * math.rad(18))
	end
end

local function setBody(amount: number)
	for part, was in hiddenBody do
		part.LocalTransparencyModifier = math.max(was, amount)
	end
end

local function quietOtherBlurs(camera: Camera)
	for _, holder in { Lighting :: Instance, camera } do
		for _, other in holder:GetChildren() do
			if other:IsA("DepthOfFieldEffect") and other ~= blur then
				local function quiet()
					if other.Enabled then
						otherBlurs[other] = true
						other.Enabled = false
					end
				end
				quiet()
				table.insert(otherBlurWatch, other:GetPropertyChangedSignal("Enabled"):Connect(quiet))
			end
		end
	end
end

local function begin(camera: Camera, root: BasePart)
	active = true
	table.clear(otherBlurs)
	quietOtherBlurs(camera)
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	yaw = if flat.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, flat) else root.CFrame.Rotation
	backRotation = camera.CFrame.Rotation
	backOffset = camera.CFrame.Position - (root.Position + Vector3.new(0, EYE_HEIGHT, 0))
	camera.CameraType = Enum.CameraType.Scriptable
	lastCamera = nil
	shrink = 1
	local character = player.Character
	table.clear(hiddenBody)
	if character then
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") then
				hiddenBody[d] = d.LocalTransparencyModifier
			end
		end
		rayParams.FilterDescendantsInstances = { character, camera }
	end
	table.clear(hiddenHud)
	for _, gui in player:WaitForChild("PlayerGui"):GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and gui.DisplayOrder < HUD_BELOW and gui.Name ~= "TouchGui" then
			gui.Enabled = false
			table.insert(hiddenHud, gui)
		end
	end
	promptsWere = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	if not blur then
		local effect = Instance.new("DepthOfFieldEffect")
		effect.Name = "HeldPaperBlur"
		effect.NearIntensity = 0
		blur = effect
	end
	local effect = blur :: DepthOfFieldEffect
	effect.FarIntensity = 0
	effect.Parent = camera
	effect.Enabled = true
	if not mouseGui then
		local screen = Instance.new("ScreenGui") -- a Modal button keeps the mouse free under shift lock
		screen.Name = "HeldPaperMouse"
		screen.DisplayOrder = HUD_BELOW
		screen.ResetOnSpawn = false
		local free = Instance.new("TextButton")
		free.Modal = true
		free.Text = ""
		free.BackgroundTransparency = 1
		free.Size = UDim2.fromOffset(0, 0)
		free.Parent = screen
		mouseGui = screen
	end
	(mouseGui :: ScreenGui).Parent = player:FindFirstChildOfClass("PlayerGui");
	(mouseGui :: ScreenGui).Enabled = true
end

-- Puts back what begin changed; the camera only if nothing else has taken it.
local function finish(restoreCamera: boolean)
	active = false
	lastCamera = nil
	RunService:UnbindFromRenderStep("HeldPaper")
	local camera = workspace.CurrentCamera
	if restoreCamera then
		camera.CameraType = Enum.CameraType.Custom
	end
	setBody(0)
	table.clear(hiddenBody)
	for _, sheet in sheets do
		sheet.part.Parent = nil
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for _, gui in hiddenHud do
		if gui.Parent == playerGui then
			gui.Enabled = true
		end
	end
	table.clear(hiddenHud)
	ProximityPromptService.Enabled = promptsWere
	if blur then
		blur.Enabled = false
	end
	for _, watch in otherBlurWatch do
		watch:Disconnect()
	end
	table.clear(otherBlurWatch)
	for other in otherBlurs do
		other.Enabled = true
	end
	table.clear(otherBlurs)
	if mouseGui then
		mouseGui.Enabled = false
	end
	for _, sheet in sheets do
		sheet.paper.surface.Enabled = false
	end
	player:SetAttribute("Reading", nil)
end

-- Every sheet shuts at once and its owner hears of it (the camera was taken, or the character is gone).
local function lose(restoreCamera: boolean)
	for _, sheet in sheets do
		local wasOpen = sheet.open
		sheet.open, sheet.alpha, sheet.from, sheet.duration = false, 0, 0, 0
		if wasOpen then
			task.spawn(sheet.onLost)
		end
	end
	finish(restoreCamera)
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if lastCamera and not near(camera.CFrame, lastCamera :: CFrame) then
		lose(false)
		return
	end
	local root = rootOf()
	if not root then
		lose(true)
		return
	end
	local now = os.clock()
	local cameraAlpha, anyOpen = 0, false
	for _, sheet in sheets do
		sheet.alpha = ease(sheet, now)
		cameraAlpha = math.max(cameraAlpha, math.clamp(sheet.alpha, 0, 1))
		anyOpen = anyOpen or sheet.open
	end
	if not anyOpen and cameraAlpha <= 0 then
		finish(true)
		return
	end

	local eyeAt = root.Position + Vector3.new(0, EYE_HEIGHT, 0)
	local eye = CFrame.new(eyeAt) * yaw * CFrame.Angles(EYE_PITCH, 0, 0)
	local back = CFrame.new(eyeAt + backOffset) * backRotation
	local view = back:Lerp(eye, TweenService:GetValue(cameraAlpha, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
	camera.CFrame = view
	lastCamera = camera.CFrame
	setBody(math.clamp((cameraAlpha - 0.35) / 0.4, 0, 1))

	local hit = workspace:Raycast(eyeAt, eye.LookVector * (DISTANCE + 0.4), rayParams)
	local want = if hit then math.clamp((hit.Distance - 0.2) / DISTANCE, 0.3, 1) else 1
	shrink += (want - shrink) * math.min(1, dt * 12)

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local calm = GuiService.ReducedMotionEnabled
	phase += dt * speed * 0.9
	local stride = if calm then 0 else math.clamp(speed / 8, 0, 1)
	local breath = if calm then 0 else math.sin(now * 1.7)

	for _, sheet in sheets do
		local shown = sheet.open or sheet.alpha > 0
		if sheet.paper.surface.Enabled ~= shown then
			sheet.paper.surface.Enabled = shown
		end
		local parent = if shown then camera else nil
		if sheet.part.Parent ~= parent then
			sheet.part.Parent = parent
		end
		if shown then
			local pixels, width, height, centreY = measure(camera, sheet.aspect, sheet.maxCanvas)
			if sheet.paper.surface.CanvasSize ~= pixels then
				sheet.paper.surface.CanvasSize = pixels
			end
			local sway = CFrame.new(
				math.sin(phase) * 0.012 * height * stride,
				(math.abs(math.sin(phase)) * 0.025 * stride + breath * 0.004) * height,
				0
			) * CFrame.Angles(0, 0, math.sin(phase) * math.rad(0.8) * stride)
			local held = CFrame.new(TILT_SHIFT * width, centreY, -DISTANCE) * sway * TILT
			local lowered = CFrame.new(DROP_SIDE * height, centreY - DROP * height, -DISTANCE + DROP_BACK * height)
				* TILT
				* CFrame.Angles(DROP_PITCH, 0, DROP_ROLL)
			local pose = lowered:Lerp(held, sheet.alpha)
			local k = shrink
			local frame = view * CFrame.new(pose.Position * k) * pose.Rotation
			local size = Vector3.new(width * k, height * k, 0.02)
			if (sheet.part.Size - size).Magnitude > 1e-4 then
				sheet.part.Size = size
			end
			sheet.part.CFrame = frame * FLIP
			placeHands(sheet, frame, width, height, k)
		end
	end
	local effect = blur :: DepthOfFieldEffect
	effect.FocusDistance = DISTANCE * shrink
	effect.InFocusRadius = 0.6 * shrink
	effect.FarIntensity = BLUR * cameraAlpha
end

-- A new sheet; onLost runs when it has to shut without its owner asking (the owner then marks itself closed).
function HeldPaper.new(name: string, onLost: () -> ()): Paper
	local part = block(name .. "Sheet", workspace.CurrentCamera)
	part.Parent = nil -- under the camera only while shown
	part.Color = BACKING -- opaque, so screen effects such as sun rays stay behind the sheet
	part.CanQuery = true -- the SurfaceGui takes clicks through it
	local surface = Instance.new("SurfaceGui")
	surface.Name = name
	surface.Adornee = part
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize = Vector2.new(800, 500)
	surface.LightInfluence = 0
	surface.ClipsDescendants = true
	surface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	surface.ResetOnSpawn = false
	surface.Enabled = false
	surface.Parent = player:WaitForChild("PlayerGui")

	local hands: { Hand } = {}
	for _, side in { "Left", "Right" } do
		table.insert(hands, {
			palm = block(side .. "Palm", part),
			thumb = block(side .. "Thumb", part),
			arm = block(side .. "Arm", part),
		})
	end

	local sheet: Sheet
	local paper: Paper = {
		surface = surface,
		setOpen = function(open: boolean)
			if open == sheet.open then
				return
			end
			local camera = workspace.CurrentCamera
			local root = rootOf()
			if open and not root then
				return
			end
			local now = os.clock()
			sheet.from = ease(sheet, now)
			sheet.started = now
			sheet.open = open
			sheet.duration = if GuiService.ReducedMotionEnabled then 0 elseif open then LIFT_IN else LIFT_OUT
			if open then
				local colour = armColour()
				for _, hand in hands do
					hand.palm.Color, hand.thumb.Color, hand.arm.Color = colour, colour, colour
				end
				if not active then
					begin(camera, root :: BasePart)
					RunService:BindToRenderStep("HeldPaper", Enum.RenderPriority.Camera.Value + 1, step)
				end
				player:SetAttribute("Reading", true)
			else
				local anyOpen = false
				for _, other in sheets do
					anyOpen = anyOpen or other.open
				end
				if not anyOpen then
					player:SetAttribute("Reading", nil)
				end
			end
		end,
		-- nil aspect = the free screen's; maxCanvas caps the layout size on big screens
		setShape = function(aspect: number?, maxCanvas: Vector2?)
			sheet.aspect, sheet.maxCanvas = aspect, maxCanvas
		end,
		-- A UserInputService position (below the top bar) to canvas pixels on the sheet, or nil off it.
		toCanvas = function(screen: Vector2): Vector2?
			if not part.Parent then
				return nil
			end
			local ray = workspace.CurrentCamera:ScreenPointToRay(screen.X, screen.Y)
			local normal = part.CFrame.LookVector
			local along = ray.Direction:Dot(normal)
			if math.abs(along) < 1e-4 then
				return nil
			end
			local face = part.CFrame.Position + normal * part.Size.Z / 2
			local hit = ray.Origin + ray.Direction * ((face - ray.Origin):Dot(normal) / along)
			local at = part.CFrame:PointToObjectSpace(hit)
			local canvas = surface.CanvasSize
			return Vector2.new((0.5 - at.X / part.Size.X) * canvas.X, (0.5 - at.Y / part.Size.Y) * canvas.Y)
		end,
	}
	sheet = {
		paper = paper,
		part = part,
		hands = hands,
		aspect = nil,
		maxCanvas = nil,
		open = false,
		alpha = 0,
		from = 0,
		started = 0,
		duration = 0,
		onLost = onLost,
	}
	table.insert(sheets, sheet)
	return paper
end

return HeldPaper
