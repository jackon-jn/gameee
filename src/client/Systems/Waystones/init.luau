--!strict
-- Waystones client: the travel panel, the stepped ascent / aerial pan / descent camera, and what everyone near sees of a
-- departure, an arrival or a stone just found.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local EffectBudget = require(ReplicatedStorage.Shared.EffectBudget)
local Net = require(ReplicatedStorage.Shared.Net)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local Rules = require(ReplicatedStorage.Shared.Waystones)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)
local Banners = require(script.Parent.Banners)
local Beams = require(script.Beams)
local CameraShot = require(script.Parent.Parent.CameraShot)
local LightShaft = require(script.Parent.Parent.LightShaft)
local MenuKeys = require(script.Parent.Parent.MenuKeys)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local ViewAngle = require(script.Parent.Parent.ViewAngle)
local WindLines = require(script.Parent.Parent.WindLines)

local STEP_HEIGHTS = { 30, 90, 240 } -- studs above the stone, per rise
local STEP_BACK = { 0.8, 0.35, 0 } -- how far behind the stone the camera sits, as a share of the height
local TOP = 240
local SHAKE = 0.6 -- studs of random camera shake while rising
local NEAR_LANDING = 25 -- studs; the character must be this close before the last drop
local LANDING_WAIT = 3 -- seconds the descent may wait for the character
local LENS_STEP = "WaystoneLens"
local LENS_ADD, LENS_OUT, LENS_IN = 12, 0.35, 0.25 -- degrees wider just before the wipe, seconds out and back
local FAR_BURST = 300 -- studs; farther bursts are skipped
local BURST_SECONDS = 1.5 -- until all of a burst is gone
local RING_FROM, RING_TO, RING_SECONDS = 2, 12, 0.5 -- radius in studs: opens at a departure, closes in at an arrival
local RING_LIGHT = 0.8
local STREAK_SECONDS = 0.4
local FLARE_HEIGHT, FLARE_SECONDS = 120, 1.2 -- the light that shoots up from a stone just found
local ROW_HEIGHT = 44

local gui: ScreenGui? = nil
local restoreTrip: (() -> ())? = nil

local function closePanel()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

local function section(list: Instance, text: string, order: number)
	local title = Theme.label(list, text, { size = 18, title = true, color = Theme.PARCHMENT })
	title.LayoutOrder = order
	title.Size = UDim2.new(1, -6, 0, 28)
end

local function line(list: Instance, text: string, order: number, color: Color3?)
	local entry = Theme.label(list, text, { size = 15, color = color or Theme.TEXT })
	entry.LayoutOrder = order
	entry.Size = UDim2.new(1, -6, 0, 24)
end

local function openPanel(fromId: string, stones: { any }, events: { string }, friends: { any })
	if Players.LocalPlayer:GetAttribute("Cinematic") then -- no window opens in a camera shot
		return
	end
	Theme.claimPanel(closePanel) -- closes whichever panel was open, this one included
	local screen = Theme.screen("Waystones", 16)
	gui = screen
	-- The server refuses travel past USE_RANGE, so the panel closes when the player walks away from the stone.
	for _, stone in stones do
		if stone.id == fromId and typeof(stone.position) == "Vector3" then
			local at: Vector3 = stone.position
			local conn: RBXScriptConnection
			conn = RunService.Heartbeat:Connect(function()
				local character = Players.LocalPlayer.Character
				local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
				if gui ~= screen then
					conn:Disconnect()
				elseif not (root and root:IsA("BasePart")) or (root.Position - at).Magnitude > Rules.USE_RANGE + 2 then
					closePanel()
				end
			end)
		end
	end
	local panel = Theme.panel(screen, "Panel")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.86, 0.86)
	panel.Active = true
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(260, 220)
	limit.MaxSize = Vector2.new(460, 520)
	limit.Parent = panel

	local title = Theme.label(panel, "Waystones", { size = Theme.TEXT_TITLE, title = true, color = Theme.PARCHMENT })
	title.Position = UDim2.fromOffset(14, 10)
	title.Size = UDim2.new(1, -72, 0, 36)
	MenuKeys.window(Theme.sealButton(panel), closePanel)
	Theme.ornaments(panel)

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(14, 54)
	list.Size = UDim2.new(1, -28, 1, -64)
	list.ScrollBarThickness = 3
	list.ScrollBarImageColor3 = Theme.GOLD
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = list
	Theme.rowInset(list)
	list.Parent = panel

	local order = 0
	local labels: { [string]: string } = {}
	for _, stone in stones do
		order += 1
		labels[stone.id] = stone.label
		if not stone.unlocked then
			line(list, "Undiscovered", order, Theme.MUTED)
		elseif stone.id == fromId then
			line(list, `You are here: {stone.label}`, order, Theme.GOLD)
		else
			local button = Theme.button(list, `Travel to {stone.label}`, 16)
			button.LayoutOrder = order
			button.Size = UDim2.new(1, -6, 0, ROW_HEIGHT)
			button.Activated:Connect(function()
				Net.fireServer("Waystones.Travel", stone.id)
				closePanel()
			end)
		end
	end
	order += 1
	section(list, "Happening now", order)
	if #events == 0 then
		order += 1
		line(list, "All quiet", order, Theme.MUTED)
	end
	for _, text in events do
		order += 1
		line(list, text, order)
	end
	order += 1
	section(list, "Friends here", order)
	if #friends == 0 then
		order += 1
		line(list, "No friends in this server", order, Theme.MUTED)
	end
	for _, friend in friends do
		order += 1
		local near = if friend.nearId then labels[friend.nearId] else nil
		line(list, `{friend.name} - near {near or "the wilds"}`, order)
	end
end

-- Hover-camera `height` studs above `at`, pulled `back` of that height along the flat unit vector `away`.
-- Straight down (back 0), the top of the screen points opposite `away`, so it faces the way the trip goes.
local function viewOf(at: Vector3, height: number, back: number, away: Vector3): CFrame
	local position = at + Vector3.new(0, height, 0) + away * height * back
	local up = if back == 0 then -away else Vector3.yAxis
	return CFrame.lookAt(position, at, up)
end

-- The move controls' public switch (`Enabled`), as in Intro: the engine runs PlayerModule from StarterPlayer.
local function getControls(): any
	local ok, controls = pcall(function(): any
		local module = game:GetService("StarterPlayer"):FindFirstChild("PlayerModule")
		return if module and module:IsA("ModuleScript") then (require(module) :: any).ControlModule else nil
	end)
	return if ok then controls else nil
end

local function runTrip(from: Vector3, to: Vector3, startAt: number, facing: Vector3?)
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera :: Camera
	local controls = getControls()
	local still = GuiService.ReducedMotionEnabled -- no shake and no change of the view angle
	local wide = Instance.new("NumberValue") -- degrees the trip wants on top of the view angle ...
	local added = 0 -- ... and has on it now
	local lensOff: RBXScriptConnection? = nil
	local rig = Instance.new("CFrameValue")
	local wipeGui: ScreenGui? = nil
	local shakeConn: RBXScriptConnection? = nil
	local removedConn: RBXScriptConnection? = nil
	-- Own post effects on the camera: Ambience rewrites Lighting's Atmosphere every few frames, so tweening that would fight it.
	local blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Parent = camera
	local thin = Instance.new("ColorCorrectionEffect")
	thin.Parent = camera
	local startLook = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	local riseBack = if startLook.Magnitude > 0.01 then -startLook.Unit else Vector3.zAxis
	-- Drop in behind where the character will face, so the last move to the shoulder never swings round.
	local ahead = (facing or (to - from)) * Vector3.new(1, 0, 1)
	local dropBack = if ahead.Magnitude > 0.01 then -ahead.Unit else riseBack
	local aborted = false
	local finished = false
	local shake = 0

	-- On only while a frame is drawn: a weapon's lens or a ride moving the same angle must not take our degrees for its own.
	local function setView(degrees: number)
		if degrees ~= added then
			ViewAngle.setBase(ViewAngle.base() - added + degrees)
			added = degrees
		end
	end

	local function restore()
		if finished then
			return
		end
		finished = true
		restoreTrip = nil
		CameraShot.release("Waystone") -- the HUD comes back on every way out
		pcall(function()
			if lensOff then
				RunService:UnbindFromRenderStep(LENS_STEP)
				lensOff:Disconnect()
			end
			setView(0)
			if shakeConn then
				shakeConn:Disconnect()
			end
			if removedConn then
				removedConn:Disconnect()
			end
			-- An aborted trip (death) leaves the straight-down hover view: the default camera's pitch maths turns NaN
			-- on it and errors every frame, so level it first.
			local at = camera.CFrame.Position
			if math.abs(camera.CFrame.LookVector.Y) > 0.98 then
				camera.CFrame = CFrame.lookAt(at, at - dropBack - Vector3.new(0, 0.5, 0))
			end
			camera.CameraType = Enum.CameraType.Custom
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
			if controls then
				controls.Enabled = true
			end
			blur:Destroy()
			thin:Destroy()
			if wipeGui then
				wipeGui:Destroy()
			end
			rig:Destroy()
			wide:Destroy()
		end)
	end
	restoreTrip = restore

	local ok, err = pcall(function(): any
		CameraShot.take("Waystone") -- no HUD over the camera shot
		if controls then
			controls.Enabled = false
		end
		removedConn = player.CharacterRemoving:Connect(function()
			aborted = true
			restore()
		end)
		local wipeScreen = Theme.screen("WaystoneWipe", 100)
		wipeScreen.ScreenInsets = Enum.ScreenInsets.None
		wipeScreen:SetAttribute("ShotScreen", true) -- part of the shot: HudFade leaves it
		wipeGui = wipeScreen
		local wipe = Instance.new("Frame")
		wipe.BackgroundColor3 = Theme.PARCHMENT
		wipe.BackgroundTransparency = 1
		wipe.BorderSizePixel = 0
		wipe.Size = UDim2.fromScale(1, 1)
		wipe.ZIndex = 100
		wipe.Parent = wipeScreen

		camera.CameraType = Enum.CameraType.Scriptable
		rig.Value = camera.CFrame
		shakeConn = RunService.RenderStepped:Connect(function()
			local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * shake
			camera.CFrame = rig.Value * CFrame.new(jitter)
		end)
		-- inside the cloud breach's own (Last + 1, off in PreAnimation), which only takes back an angle it finds unchanged
		RunService:BindToRenderStep(LENS_STEP, Enum.RenderPriority.Last.Value, function()
			setView(wide.Value)
		end)
		lensOff = RunService.PreSimulation:Connect(function()
			setView(0)
		end)

		local function waitUntil(serverTime: number)
			while not aborted and workspace:GetServerTimeNow() < serverTime do
				task.wait()
			end
		end
		local function move(target: CFrame, seconds: number, style: Enum.EasingStyle, direction: Enum.EasingDirection)
			TweenService:Create(rig, TweenInfo.new(seconds, style, direction), { Value = target }):Play()
		end
		local function fade(transparency: number, seconds: number)
			TweenService
				:Create(wipe, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = transparency })
				:Play()
		end

		local function air(blurSize: number, saturation: number, brightness: number, seconds: number)
			local info = TweenInfo.new(seconds, Enum.EasingStyle.Sine)
			TweenService:Create(blur, info, { Size = blurSize }):Play()
			TweenService:Create(thin, info, { Saturation = saturation, Brightness = brightness }):Play()
		end

		local function widen(degrees: number, seconds: number)
			if not still then
				TweenService:Create(wide, TweenInfo.new(seconds), { Value = degrees }):Play()
			end
		end

		-- Ascent: three rises, a shake and a whoosh each, the air thinning and going pale.
		local stepSeconds = Rules.ASCENT / 3
		Sounds.duck(Rules.ASCENT + Rules.PAN)
		air(6, -0.35, 0.08, Rules.ASCENT)
		for i, height in STEP_HEIGHTS do
			waitUntil(startAt + (i - 1) * stepSeconds)
			if aborted then
				return nil
			end
			shake = if still then 0 else SHAKE
			move(
				viewOf(from, height, STEP_BACK[i], riseBack),
				stepSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
			Sounds.play("Reveal", nil, 0.5)
		end
		waitUntil(startAt + Rules.ASCENT - LENS_OUT)
		widen(LENS_ADD, LENS_OUT)
		waitUntil(startAt + Rules.ASCENT)
		shake = 0

		-- Pan: high above, from the start to the target, with the cloud wipe at its middle.
		move(viewOf(to, TOP, 0, dropBack), Rules.PAN, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		fade(0, Rules.PAN / 2)
		waitUntil(startAt + Rules.ASCENT + Rules.PAN / 2)
		fade(1, Rules.PAN / 2)
		waitUntil(startAt + Rules.ASCENT + Rules.PAN)
		if aborted then
			return nil
		end
		air(0, 0, 0, Rules.DESCENT)
		widen(0, LENS_IN)

		-- Descent: wait for the character to arrive, then three drops, the last behind the shoulder.
		local deadline = os.clock() + LANDING_WAIT
		while not aborted and os.clock() < deadline do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and (root.Position - to).Magnitude <= NEAR_LANDING then
				break
			end
			task.wait()
		end
		if not aborted then
			task.delay(0.6, Sounds.play, "QuestChime", nil, 0.5) -- the harp, just after the arrival crystal; the traveller only
		end
		local drop = Rules.DESCENT / 3
		move(viewOf(to, STEP_HEIGHTS[2], STEP_BACK[2], dropBack), drop, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.wait(drop)
		move(viewOf(to, STEP_HEIGHTS[1], STEP_BACK[1], dropBack), drop, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		task.wait(drop)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not aborted and root and root:IsA("BasePart") then
			local cf = root.CFrame
			move(
				CFrame.lookAt((cf * CFrame.new(2, 3, 10)).Position, root.Position + cf.LookVector * 20),
				drop,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
			task.wait(drop)
		end
		return nil
	end)
	if not ok then
		warn(`[Waystones] {err}`)
	end
	restore()
end

-- The open ground under a burst: a trip is told from the middle of the stone or of the body that leaves.
local function groundUnder(position: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	for _, player in Players:GetPlayers() do
		if player.Character then
			params:AddToFilter(player.Character)
		end
	end
	for _, stone in CollectionService:GetTagged("Waystone") do
		if stone:GetAttribute("Hub") ~= true then -- the hub's broad pedestal is the ground there
			params:AddToFilter(stone.Parent or stone)
		end
	end
	local hit = workspace:Raycast(position + Vector3.yAxis, Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else position
end

-- "Depart": a gold ring opens over the ground and streaks fly up. "Arrive": the ring closes in on the spot. "Find", on
-- the finder's own screen: the ring opens at the stone's foot, streaks fly up round it and light shoots from its top.
-- Under reduced motion the ring and the light only show and fade.
local function burst(position: Vector3, kind: string)
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - position).Magnitude > FAR_BURST then
		return
	end
	Sounds.play(if kind == "Depart" then "StarFall" else "ShardTake", position)
	local still = GuiService.ReducedMotionEnabled

	local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
		or VisualDirection.TIERS.Ultra
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local scale = WeatherConfig.particleScale(tier.weather, touch)
	-- shortcut: the world's god rays give way at their next look (0.5 s), so a phone may show 3 beams over its 20 till
	-- then; let Rays keep 3 free if that ever shows
	local room = EffectBudget.godRays(LightShaft.count(), scale)
	local color = if kind == "Depart" then Theme.GOLD else Theme.PARCHMENT
	local ground = groundUnder(position)
	local host = LightShaft.host("WaystoneBurst", workspace)
	host.CFrame = CFrame.new(ground + Vector3.yAxis) -- over the stone's base and small bumps
	Debris:AddItem(host, BURST_SECONDS)

	if room >= 1 then
		local ring, began = LightShaft.ring(host, color, 0.5), os.clock()
		local drawing: RBXScriptConnection
		drawing = RunService.PreRender:Connect(function()
			local t = math.min(1, (os.clock() - began) / RING_SECONDS)
			local eased = 1 - (1 - t) ^ 2
			local open = if still then 0.5 elseif kind == "Arrive" then 1 - eased else eased
			LightShaft.placeRing(ring, Vector3.zero, math.lerp(RING_FROM, RING_TO, open), Vector3.yAxis)
			LightShaft.show(ring, RING_LIGHT * (1 - open)) -- bright when small, gone when wide
			if t == 1 then
				drawing:Disconnect()
				LightShaft.fade(ring, 0, 0.2)
			end
		end)
	end
	if kind ~= "Arrive" and not still then
		host.Size = Vector3.new(9, 1, 9)
		local streaks = WindLines(host, color)
		streaks.EmissionDirection = Enum.NormalId.Top
		streaks.Lifetime = NumberRange.new(STREAK_SECONDS)
		streaks.Speed = NumberRange.new(35, 60)
		streaks.LightInfluence = 0 -- light of its own, by night too
		streaks:Emit(math.round(EffectBudget.pick(EffectBudget.WARP, scale)))
	end
	if kind == "Find" and room >= 3 then
		local flare = LightShaft.shaft(host, color, 0.5)
		local tip = position + Beams.TIP - host.Position
		LightShaft.place(flare, tip, tip + Vector3.new(0, FLARE_HEIGHT, 0), 6, 3)
		LightShaft.show(flare, 0.6)
		LightShaft.fade(flare, 0, FLARE_SECONDS)
	end
end

local Waystones = {}

function Waystones.start()
	Beams.start()
	Net.onClient("Waystones.Open", openPanel)
	Net.onClient("Waystones.Unlocked", function(label: string)
		Banners.toast(`Waystone unlocked: {label}`, nil, Theme.GOLD)
		for _, stone in CollectionService:GetTagged("Waystone") do
			if stone:IsA("BasePart") and stone:GetAttribute("Label") == label then
				burst(stone.Position, "Find")
			end
		end
	end)
	Net.onClient("Waystones.Refused", function(reason: string)
		Banners.toast(reason)
	end)
	Net.onClient("Waystones.Go", function(targetId: string, from: Vector3, to: Vector3, startAt: number)
		local facing: Vector3? = nil
		for _, stone in CollectionService:GetTagged("Waystone") do
			if stone:IsA("BasePart") and stone:GetAttribute("WaystoneId") == targetId then
				facing = stone.CFrame.LookVector -- the server turns the character this way on landing
			end
		end
		if restoreTrip then
			restoreTrip()
		end
		task.spawn(runTrip, from, to, startAt, facing)
	end)
	Net.onClient("Waystones.Burst", burst)
end

return Waystones
