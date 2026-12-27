--!strict
-- A sheet held up in one hand (the world map, the Memory Book): the camera eases into the head, the sheet rises from
-- below in a blocky right hand in the character's arm colour and stays put, low in the view, with the world clear above
-- and beside it. Dragging beside the sheet, the right mouse button or the right stick turns the view; the sheet trails
-- behind the turn like something with weight and sways with walking. A sheet made with a paper colour also unrolls when
-- taken out and rolls up when put away: a SurfaceGui cannot bend, so blank strips stand in for it, then the ink fades in.
-- Owners build their UI in `surface` (a canvas pixel is about a screen pixel) and call setOpen. While any sheet is out
-- the HUD under it fades away (HudFade) and the local player's `Reading` attribute is set (Movement walks at half speed); the
-- server hears which sheet it is, so other players see it. If another system takes the camera, or the character goes,
-- every sheet closes at once.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local HudFade = require(script.Parent.HudFade)
local Theme = require(script.Parent.Theme)

local DISTANCE = 1.6 -- studs from the eye to the sheet
local FILL_X, FILL_Y = 0.84, 0.74 -- most of the free screen (below Roblox's top bar) the sheet may cover
local FILL_X_SMALL, FILL_Y_SMALL, SMALL = 0.88, 0.82, 500 -- on a free screen under SMALL px high (phones) it takes more
local BOTTOM_GAP, BOTTOM_GAP_SMALL = 0.13, 0.09 -- of the free height, left under the sheet: it sits in the middle
local LIFT_IN, LIFT_OUT = 0.35, 0.22 -- s to raise the sheet and to lower it
local LIFT_OUT_ROLLED = 0.5 -- s to lower a sheet that rolls up on the way
local UNROLL, ROLL = 0.5, 0.3 -- s to flatten the paper and to roll it up
local INK_IN, INK_OUT = 0.3, 0.08 -- s for the drawing to fade in on the flat paper, and out before it rolls
local STRIPS, BEND = 14, math.rad(420) -- strips the bent paper is made of, and how far its loose end turns
local EYE_HEIGHT = 1.5 -- studs above the root: where the head is
local EYE_PITCH = math.rad(-4) -- the head looks a little down at the sheet
-- How a sheet leans in the hand (rad): top away, right side nearer, a slight roll. Under 5 degrees in all for the map and
-- under 3 for the book, whose small print must stay straight; pointed at, a sheet flattens.
local TILT_MAP = Vector3.new(math.rad(-4.5), math.rad(-2), math.rad(0.6))
local TILT_BOOK = Vector3.new(math.rad(-2.7), math.rad(-1), math.rad(0.4))
local TILT_SHIFT = 0.5 -- sheet widths to the left per rad of yaw, so the nearer (larger) right side still centres it
local FLATTEN = 7 -- 1/s: how fast a sheet flattens under the pointer and leans back after
local FLAT_SLACK = 40 -- px the pointer may leave a flat sheet by, or the moving edge would flutter under it
local DROP, DROP_BACK, DROP_PITCH = 1.15, 0.3, math.rad(-55) -- lowered: sheet heights down and back, tipped away
local DROP_SIDE, DROP_ROLL = -0.25, math.rad(18) -- lowered: a little to the left, right side up (it swings in)
local TURN_MOUSE = Vector2.new(1, 0.77) * math.rad(0.5) -- view turn per px, the same as Roblox's own camera
local TURN_TOUCH = Vector2.new(1, 0.66) * math.rad(1)
local TURN_STICK = Vector2.new(1, 0.77) * math.rad(150) -- per second at full tilt
local STICK_DEAD = 0.15
local PITCH_MIN, PITCH_MAX = math.rad(-60), math.rad(55)
local LAG, LAG_MAX = 0.35, math.rad(3) -- share of a view turn the sheet trails by, and the most it may trail
local LAG_SPRING, LAG_DAMP = 110, 13 -- pulls it back, with one small overshoot
local TELL_WAIT = 0.2 -- s a sheet must stay out (or away) before the server hears of it
local HUD_BELOW = 16 -- our screens under this display order (HUD, the zone banner) hide while a sheet is out
local STICK_ZONE = Vector2.new(150, 130) -- px of the bottom left corner that still walks while a sheet is out
local SKIN = Color3.fromRGB(234, 184, 146) -- hands when the character has no arm colour
local BACKING = Theme.WOOD_DARK -- the opaque board behind the sheet's UI (it hides the sun's rays)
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
	hand: Hand,
	strips: { BoxHandleAdornment }, -- the bent paper; empty for a sheet that does not roll (the book)
	veil: Frame?, -- blank paper over the drawing while it fades in
	colour: Color3,
	curl: number, -- 1 rolled up, 0 flat
	blank: number, -- 1 blank paper, 0 drawing fully inked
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
HeldPaper.endTalk = nil :: (() -> ())? -- set by Dialogue, which this module cannot require (it requires the Memory Book)

local sheets: { Sheet } = {}
local active = false
local lastCamera: CFrame? = nil
local backLocal = CFrame.identity -- the camera before the sheet came out, relative to the head and the way it faced
local yaw, pitch = 0, 0 -- where the head looks
local lag, lagSpeed = Vector2.zero, Vector2.zero -- how far (rad) the sheet trails the view: X pitch, Y yaw
local looking: InputObject? = nil -- the press that is turning the view
local lookWatch: { RBXScriptConnection } = {}
local mouseWas = Enum.MouseBehavior.Default
local toldServer = ""
local pointed, flatness = false, 0 -- the pointer or a finger is on a sheet, and how far that has flattened it (0..1)
local shrink = 1 -- < 1 when a wall is closer than the sheet: the rig moves toward the eye
local phase = 0
local hiddenBody: { [BasePart]: number } = {} -- each body part's LocalTransparencyModifier before the sheet came out
local stickZone: GuiObject? = nil -- the touch thumbstick's area, cut down to STICK_ZONE while a sheet is out
local stickPosition, stickSize = UDim2.new(), UDim2.new()
local promptsWere = true
local mouseGui: ScreenGui? = nil
local mouseFree: TextButton? = nil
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

-- Where the sheet sits for the free screen: its canvas size (capped at maxCanvas, the sheet then shows it larger), its
-- size in studs at the eye distance and the height of its centre.
local function measure(camera: Camera, aspect: number?, maxCanvas: Vector2?): (Vector2, number, number, number)
	local viewport = camera.ViewportSize
	local top = GuiService:GetGuiInset().Y
	local free = Vector2.new(viewport.X, math.max(viewport.Y - top, 1))
	local small = free.Y < SMALL
	local most = free * Vector2.new(if small then FILL_X_SMALL else FILL_X, if small then FILL_Y_SMALL else FILL_Y)
	local gap = if small then BOTTOM_GAP_SMALL else BOTTOM_GAP
	local ratio = aspect or most.X / most.Y
	local height = math.min(most.Y, most.X / ratio)
	local studsPerPixel = 2 * DISTANCE * math.tan(math.rad(camera.FieldOfView) / 2) / viewport.Y
	local centreY = (viewport.Y / 2 - (viewport.Y - gap * free.Y - height / 2)) * studsPerPixel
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

-- The right hand at the sheet's bottom right corner: thumb over the paper, palm and arm behind it.
local function placeHand(hand: Hand, frame: CFrame, width: number, height: number, k: number)
	local corner = Vector3.new(width / 2, -height / 2, 0)
	hand.palm.Size = Vector3.new(0.2, 0.2, 0.08) * height * k
	hand.palm.CFrame = frame * CFrame.new((corner + Vector3.new(0, 0.05, -0.06) * height) * k)
	hand.thumb.Size = Vector3.new(0.2, 0.085, 0.07) * height * k
	hand.thumb.CFrame = frame
		* CFrame.new((corner + Vector3.new(-0.035, 0.07, 0.045) * height) * k)
		* CFrame.Angles(0, math.rad(-8), math.rad(-14))
	hand.arm.Size = Vector3.new(0.2, 0.7, 0.2) * height * k
	hand.arm.CFrame = frame
		* CFrame.new((corner + Vector3.new(0.13, -0.32, 0.02) * height) * k)
		* CFrame.Angles(math.rad(-20), 0, math.rad(20))
end

-- Lays the strips along the bent paper: held flat at the hand, turning ever tighter toward the loose left end.
local function placeStrips(sheet: Sheet, width: number, height: number)
	local bend = TweenService:GetValue(sheet.curl, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut) * BEND
	local long = width / STRIPS
	local at = Vector3.new(width / 2, 0, 0)
	for i, strip in sheet.strips do
		local turn = bend * ((i - 0.5) / STRIPS) ^ 1.6
		local along = Vector3.new(-math.cos(turn), 0, math.sin(turn)) * long
		strip.CFrame = FLIP * CFrame.new(at + along / 2) * CFrame.Angles(0, turn, 0)
		strip.Size = Vector3.new(long * 1.05, height, 0.008)
		strip.Color3 = sheet.colour:Lerp(BACKING, 0.3 * (1 - math.cos(turn)))
		at += along
	end
end

-- Moves a rolling sheet's paper one frame on: it flattens, then the drawing inks in; put away, the other way round.
local function roll(sheet: Sheet, dt: number)
	if GuiService.ReducedMotionEnabled then
		sheet.curl, sheet.blank = 0, 0
	elseif sheet.open then
		sheet.curl = math.max(0, sheet.curl - dt / UNROLL)
		if sheet.curl == 0 then
			sheet.blank = math.max(0, sheet.blank - dt / INK_IN)
		end
	else
		sheet.blank = math.min(1, sheet.blank + dt / INK_OUT)
		if sheet.blank == 1 then
			sheet.curl = math.min(1, sheet.curl + dt / ROLL)
		end
	end
end

local function setBody(amount: number)
	for part, was in hiddenBody do
		part.LocalTransparencyModifier = math.max(was, amount)
	end
end

local function turn(by: Vector2)
	local settings = UserSettings():GetService("UserGameSettings")
	local up = settings:GetCameraYInvertValue()
	local before = Vector2.new(pitch, yaw)
	yaw -= by.X
	pitch = math.clamp(pitch - by.Y * up, PITCH_MIN, PITCH_MAX)
	if not GuiService.ReducedMotionEnabled then
		local trail = lag - (Vector2.new(pitch, yaw) - before) * LAG
		lag = Vector2.new(math.clamp(trail.X, -LAG_MAX, LAG_MAX), math.clamp(trail.Y, -LAG_MAX, LAG_MAX))
	end
end

local function overSheet(screen: Vector2, slack: number): boolean
	for _, sheet in sheets do
		local at = if sheet.open then sheet.paper.toCanvas(screen) else nil
		local canvas = sheet.paper.surface.CanvasSize
		if at and at.X >= -slack and at.Y >= -slack and at.X <= canvas.X + slack and at.Y <= canvas.Y + slack then
			return true
		end
	end
	return false
end

-- The touch thumbstick answers to the whole lower left of the screen, which the sheet covers.
local function narrowStick()
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	local zone = touchGui and touchGui:FindFirstChild("DynamicThumbstickFrame", true)
	if not (zone and zone:IsA("GuiObject") and zone.Parent and zone.Parent:IsA("GuiObject")) then
		return
	end
	stickZone, stickPosition, stickSize = zone, zone.Position, zone.Size
	local from = zone.AbsolutePosition - zone.Parent.AbsolutePosition
	local bottom = from.Y + zone.AbsoluteSize.Y
	local top = zone.Parent.AbsoluteSize.Y - STICK_ZONE.Y
	zone.Position = UDim2.fromOffset(from.X, top)
	zone.Size = UDim2.fromOffset(STICK_ZONE.X - from.X, bottom - top)
end

local function widenStick()
	if stickZone then
		stickZone.Position, stickZone.Size = stickPosition, stickSize
	end
	stickZone = nil
end

-- Whether a screen point is on the touch thumbstick or the jump button.
function HeldPaper.onControls(screen: Vector2): boolean
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	if not touchGui then
		return false
	end
	for _, name in { "DynamicThumbstickFrame", "ThumbstickFrame", "JumpButton" } do
		local control = touchGui:FindFirstChild(name, true)
		if control and control:IsA("GuiObject") and control.Visible then
			local from = screen - control.AbsolutePosition
			local size = control.AbsoluteSize
			if from.X >= 0 and from.Y >= 0 and from.X <= size.X and from.Y <= size.Y then
				return true
			end
		end
	end
	return false
end

local function stopLooking()
	if not looking then
		return
	end
	looking = nil
	if mouseFree then
		mouseFree.Modal = true
	end
	UserInputService.MouseBehavior = mouseWas
end

-- The press that turns the view: the right button anywhere, or the left button or a finger beside the sheet.
local function watchLook()
	table.insert(
		lookWatch,
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			local kind = input.UserInputType
			local mouse = kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2
			if kind == Enum.UserInputType.Touch then -- stays flat until a finger lands beside the sheet
				pointed = overSheet(Vector2.new(input.Position.X, input.Position.Y), 0)
			end
			if looking or not (mouse or kind == Enum.UserInputType.Touch) then
				return
			end
			local at = Vector2.new(input.Position.X, input.Position.Y)
			local beside = not processed and not overSheet(at, 0) and not HeldPaper.onControls(at)
			if kind ~= Enum.UserInputType.MouseButton2 and not beside then
				return
			end
			looking = input
			mouseWas = UserInputService.MouseBehavior
			if mouse then
				if mouseFree then
					mouseFree.Modal = false
				end
				UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
			end
		end)
	)
	table.insert(
		lookWatch,
		UserInputService.InputChanged:Connect(function(input: InputObject)
			local held = looking
			if not held then
				return
			end
			local delta = Vector2.new(input.Delta.X, input.Delta.Y)
			if held.UserInputType == Enum.UserInputType.Touch then
				if input == held then
					turn(delta * TURN_TOUCH)
				end
			elseif input.UserInputType == Enum.UserInputType.MouseMovement then
				turn(delta * TURN_MOUSE)
			end
		end)
	)
	table.insert(
		lookWatch,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input == looking then
				stopLooking()
			end
		end)
	)
end

local function stick(): Vector2
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local tilt = Vector2.new(input.Position.X, -input.Position.Y)
			return if tilt.Magnitude > STICK_DEAD then tilt else Vector2.zero
		end
	end
	return Vector2.zero
end

-- Tells the server which sheet is in hand, once it has settled.
local function tell()
	task.delay(TELL_WAIT, function()
		local held = ""
		for _, sheet in sheets do
			if sheet.open then
				held = sheet.part.Name
			end
		end
		if held ~= toldServer then
			toldServer = held
			Net.fireServer("HeldPaper.Show", held)
		end
	end)
end

local function begin(camera: Camera, root: BasePart)
	active = true
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local facing = if flat.Magnitude > 1e-3 then flat else root.CFrame.LookVector
	yaw, pitch = math.atan2(-facing.X, -facing.Z), EYE_PITCH
	lag, lagSpeed = Vector2.zero, Vector2.zero
	local head = CFrame.new(root.Position + Vector3.new(0, EYE_HEIGHT, 0)) * CFrame.Angles(0, yaw, 0)
	backLocal = head:ToObjectSpace(camera.CFrame)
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
	HudFade.hide("Paper", HUD_BELOW)
	promptsWere = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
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
		mouseFree = free
		mouseGui = screen
	end
	(mouseGui :: ScreenGui).Parent = player:FindFirstChildOfClass("PlayerGui");
	(mouseGui :: ScreenGui).Enabled = true
	narrowStick()
	watchLook()
end

-- Puts back what begin changed; the camera only if nothing else has taken it. The HUD fades in unless `atOnce`.
local function finish(restoreCamera: boolean, atOnce: boolean)
	active = false
	lastCamera = nil
	RunService:UnbindFromRenderStep("HeldPaper")
	stopLooking()
	widenStick()
	for _, watch in lookWatch do
		watch:Disconnect()
	end
	table.clear(lookWatch)
	pointed, flatness = false, 0
	local camera = workspace.CurrentCamera
	if restoreCamera then
		camera.CameraType = Enum.CameraType.Custom
	end
	setBody(0)
	table.clear(hiddenBody)
	for _, sheet in sheets do
		sheet.part.Parent = nil
	end
	HudFade.show("Paper", atOnce)
	ProximityPromptService.Enabled = promptsWere
	if mouseGui then
		mouseGui.Parent = nil -- out of HudFade's sight, so a hide that stands cannot bring it back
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
		sheet.curl, sheet.blank = 1, 1
		if wasOpen then
			task.spawn(sheet.onLost)
		end
	end
	finish(restoreCamera, true)
	tell()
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
		finish(true, false)
		return
	end

	local eyeAt = root.Position + Vector3.new(0, EYE_HEIGHT, 0)
	local tilt = stick()
	if tilt ~= Vector2.zero then
		turn(tilt * TURN_STICK * dt)
	end
	local head = CFrame.new(eyeAt) * CFrame.Angles(0, yaw, 0)
	local eye = head * CFrame.Angles(pitch, 0, 0)
	local back = head * backLocal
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
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		pointed = overSheet(mouse, if pointed then FLAT_SLACK else 0)
	end
	flatness = if calm then 1 else flatness + ((if pointed then 1 else 0) - flatness) * math.min(1, dt * FLATTEN)
	local spring = math.min(dt, 1 / 30) -- a long frame must not fling the sheet
	lagSpeed += (lag * -LAG_SPRING - lagSpeed * LAG_DAMP) * spring
	lag += lagSpeed * spring

	for _, sheet in sheets do
		local shown = sheet.open or sheet.alpha > 0
		local rolls = #sheet.strips > 0
		if rolls and shown then
			roll(sheet, dt)
		end
		local bent = rolls and sheet.curl > 0
		local drawn = shown and not bent
		if sheet.paper.surface.Enabled ~= drawn then
			sheet.paper.surface.Enabled = drawn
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
			) * CFrame.Angles(0, 0, math.sin(phase) * math.rad(0.8) * stride + lag.Y * 0.5)
			local lean = (if rolls then TILT_MAP else TILT_BOOK) * (1 - flatness)
			local tipped = CFrame.Angles(lean.X, lean.Y, lean.Z)
			local held = CFrame.new(TILT_SHIFT * lean.Y * width, centreY, -DISTANCE) * sway * tipped
			local lowered = CFrame.new(DROP_SIDE * height, centreY - DROP * height, -DISTANCE + DROP_BACK * height)
				* tipped
				* CFrame.Angles(DROP_PITCH, 0, DROP_ROLL)
			local pose = lowered:Lerp(held, sheet.alpha)
			local k = shrink
			local trail = view * CFrame.Angles(lag.X, lag.Y, 0)
			local frame = trail * CFrame.new(pose.Position * k) * pose.Rotation
			local size = Vector3.new(width * k, height * k, 0.02)
			if (sheet.part.Size - size).Magnitude > 1e-4 then
				sheet.part.Size = size
			end
			sheet.part.CFrame = frame * FLIP
			sheet.part.Transparency = if bent then 1 else 0
			for _, strip in sheet.strips do
				strip.Visible = bent
			end
			if bent then
				placeStrips(sheet, size.X, size.Y)
			end
			if sheet.veil then
				sheet.veil.BackgroundTransparency = 1 - sheet.blank
			end
			placeHand(sheet.hand, frame, width, height, k)
		end
	end
end

-- A new sheet; onLost runs when it has to shut without its owner asking (the owner then marks itself closed). A sheet
-- given its paper colour rolls up and unrolls; one without (the book) only rises and lowers.
function HeldPaper.new(name: string, onLost: () -> (), rolls: Color3?): Paper
	local part = block(name, workspace.CurrentCamera)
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
	surface.AlwaysOnTop = true -- the sheet is 1.6 studs out, and tall grass stands between it and the eye
	surface.ClipsDescendants = true
	surface.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	surface.ResetOnSpawn = false
	surface.Enabled = false
	surface.Parent = player:WaitForChild("PlayerGui")
	local backing = Instance.new("TextButton") -- keeps a click on bare paper from swinging what is in hand
	backing.Name = "Backing" -- a button, since on a SurfaceGui an Active frame lets the click through
	backing.Size = UDim2.fromScale(1, 1)
	backing.BackgroundTransparency = 1
	backing.Text = ""
	backing.Selectable = false
	backing.ZIndex = -1
	backing.Parent = surface

	local hand: Hand = { palm = block("Palm", part), thumb = block("Thumb", part), arm = block("Arm", part) }
	local strips: { BoxHandleAdornment } = {}
	local veil: Frame? = nil
	if rolls then
		for _ = 1, STRIPS do
			local strip = Instance.new("BoxHandleAdornment")
			strip.Adornee = part
			strip.Visible = false
			strip.Parent = part
			table.insert(strips, strip)
		end
		local cover = Instance.new("Frame")
		cover.Name = "Blank"
		cover.Size = UDim2.fromScale(1, 1)
		cover.BackgroundColor3 = rolls
		cover.BorderSizePixel = 0
		cover.ZIndex = 1000
		cover.Parent = surface
		veil = cover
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
				task.defer(onLost) -- no hand to hold it: the owner, still opening, must not stay marked open
				return
			end
			local now = os.clock()
			sheet.from = ease(sheet, now)
			sheet.started = now
			sheet.open = open
			sheet.duration = if GuiService.ReducedMotionEnabled
				then 0
				elseif open then LIFT_IN
				elseif rolls then LIFT_OUT_ROLLED
				else LIFT_OUT
			tell()
			if open then
				local colour = armColour()
				hand.palm.Color, hand.thumb.Color, hand.arm.Color = colour, colour, colour
				if not active then
					if HeldPaper.endTalk then
						HeldPaper.endTalk() -- before the HUD fades: its close shows the hotbar and vitals again
					end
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
		hand = hand,
		strips = strips,
		veil = veil,
		colour = rolls or BACKING,
		curl = 1,
		blank = 1,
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
