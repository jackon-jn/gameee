--!strict
-- Camera shots (docs/MVP-SPEC.md, "Shots, cards and narrator lines"): the one owner of `Cinematic` on the local player,
-- which CombatHud hides the HUD on, and the runner of every short film: bars, a skip on any input, and an eased way back
-- to the play camera. With reduced motion the camera stays the player's and only the bars fade in and out. `thinBars` is
-- the soft version, for a moment that must leave the player the camera, the HUD and the controls.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local ShotRules = require(ReplicatedStorage.Shared.ShotRules)
local Theme = require(script.Parent.Theme)
local ViewAngle = require(script.Parent.ViewAngle)

local BAR = 0.09 -- of the screen height, each
local BARS_IN, BARS_OUT = 0.4, 0.6
local THIN, THIN_UP = 0.04, 1 -- a thin bar, and the seconds until it goes again
local INPUT_GRACE = 0.4 -- s; a click or key still down from before does not end the shot
local BACK = 0.4 -- s from wherever a cut-short shot stands to the play camera; less near the end of the shot
local FAR = 120 -- studs: a body carried this far during the shot (a friend's invite) gets a cut, not a flight
local STICK = 0.2
local STEP, HOLD_STEP = "CameraShot", "CameraShotHold"
local ORDER = 62 -- over the HUD, the hint screens and the tome menu; under Settings (70)
local THIN_ORDER = -1 -- under the HUD and the touch controls, which stay in use

export type Shot = {
	name: string, -- the holder of `Cinematic`
	seconds: number, -- `view` has reached the play camera by then; no shot lasts longer, cut short or not
	view: (at: number) -> (CFrame, number), -- where the camera stands `at` seconds in, and its field of view
	home: () -> CFrame?, -- the play camera now; nil once the body is gone
	over: ((at: number) -> boolean)?, -- true ends the shot early
	still: boolean?, -- the body stands still until the shot ends; a held key counts again right after
}

local player = Players.LocalPlayer
local holders: { [string]: true } = {}
local running = false
local bars: { Frame } = {}
local barsGui: ScreenGui? = nil

local CameraShot = {}

local function hold(name: string, on: boolean)
	player:SetAttribute("Cinematic", if ShotRules.hold(holders, name, on) then true else nil)
end

function CameraShot.take(name: string)
	hold(name, true)
end

-- Safe on every way out, also when `name` holds nothing.
function CameraShot.release(name: string)
	hold(name, false)
end

local function showBars(on: boolean, thin: boolean?)
	local gui = barsGui or Theme.screen("ShotBars", ORDER)
	if not barsGui then
		barsGui = gui
		gui:SetAttribute("ShotScreen", true) -- HudFade leaves it alone
		gui.ScreenInsets = Enum.ScreenInsets.None -- to the glass edge, past a notch and the top bar
		for y = 0, 1 do
			local bar = Instance.new("Frame")
			bar.Name = if y == 0 then "Top" else "Bottom"
			bar.AnchorPoint = Vector2.new(0, y)
			bar.Position = UDim2.fromScale(0, y)
			bar.Size = UDim2.fromScale(1, 0)
			bar.BackgroundColor3 = Color3.new(0, 0, 0)
			bar.BorderSizePixel = 0
			bar.Parent = gui
			table.insert(bars, bar)
		end
	end
	gui.DisplayOrder = if thin then THIN_ORDER else ORDER
	local tall = if thin then THIN else BAR
	local reduced = GuiService.ReducedMotionEnabled
	for _, bar in bars do
		if on then
			bar.Size = UDim2.fromScale(1, if reduced then tall else 0)
			bar.BackgroundTransparency = if reduced then 1 else 0
		end
		local goal: { [string]: any } = if reduced
			then { BackgroundTransparency = if on then 0 else 1 }
			else { Size = UDim2.fromScale(1, if on then tall else 0) }
		TweenService:Create(bar, TweenInfo.new(if on then BARS_IN else BARS_OUT, Enum.EasingStyle.Quad), goal):Play()
	end
end

-- Shows only the thin bars and returns when they are gone. Nothing, while a shot runs.
function CameraShot.thinBars()
	if running then
		return
	end
	running = true
	showBars(true, true)
	task.wait(THIN_UP)
	showBars(false, true)
	task.wait(BARS_OUT)
	running = false
end

-- Plays one shot and returns when the camera is the player's again. False: another script or shot has the camera.
function CameraShot.play(shot: Shot): boolean
	local camera = workspace.CurrentCamera
	local firstHome = shot.home()
	if running or not firstHome or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return false
	end
	running = true
	local fov = ViewAngle.base() -- without a sprint's extra degrees: CameraFeel adds those again by itself
	local moves = not GuiService.ReducedMotionEnabled
	local started = os.clock()
	local barsUp = true
	local skipped, done = false, false
	local cutAt: number? = nil -- when a shot cut short began its way back ...
	local cutFrom, cutFov, back = CFrame.identity, fov, BACK -- ... from where, and how long that takes
	local connections: { RBXScriptConnection } = {}

	local function lowerBars()
		if barsUp then
			barsUp = false
			showBars(false)
		end
	end
	local function finish()
		if done then
			return
		end
		done = true
		RunService:UnbindFromRenderStep(STEP)
		RunService:UnbindFromRenderStep(HOLD_STEP)
		for _, connection in connections do
			connection:Disconnect()
		end
		lowerBars()
		running = false
		CameraShot.release(shot.name)
		if moves then
			camera.FieldOfView = fov
			if next(holders) == nil then -- else a waystone trip has the camera by now
				camera.CameraType = Enum.CameraType.Custom
				camera.CFrame = shot.home() or camera.CFrame
			end
		end
	end
	local function skip()
		if os.clock() - started >= INPUT_GRACE then
			skipped = true
		end
	end

	-- A stick skips only when it is pushed anew: one held from before belongs to somebody walking towards the boss.
	local pushed: { [Enum.KeyCode]: boolean } = {}
	local function stick(input: InputObject)
		local code = input.KeyCode
		if code == Enum.KeyCode.Thumbstick1 or code == Enum.KeyCode.Thumbstick2 then
			local out = input.Position.Magnitude > STICK
			if out and not pushed[code] then
				skip()
			end
			pushed[code] = out
		end
	end

	showBars(true) -- first, so HudFade never meets the bars unmarked
	CameraShot.take(shot.name)
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		stick(input) -- inside the grace, so this only notes what is held
	end
	table.insert(connections, UserInputService.InputBegan:Connect(skip))
	table.insert(connections, UserInputService.InputChanged:Connect(stick))
	if moves then
		camera.CameraType = Enum.CameraType.Scriptable
		if shot.still then -- after the control script's own Move, so a held key walks on by itself afterwards
			RunService:BindToRenderStep(HOLD_STEP, Enum.RenderPriority.Input.Value + 1, function()
				if not cutAt then
					player:Move(Vector3.zero)
				end
			end)
		end
	end
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
		if ShotRules.shared(holders, shot.name) then
			finish()
			return
		end
		local at = os.clock() - started
		if not cutAt then
			if at >= shot.seconds then
				finish()
				return
			end
			if at >= shot.seconds - BARS_OUT then
				lowerBars()
			end
			if not (skipped or (shot.over ~= nil and shot.over(at))) then
				if moves then
					camera.CFrame, camera.FieldOfView = shot.view(at)
				end
				return
			end
			lowerBars()
			cutAt, cutFrom, cutFov = os.clock(), camera.CFrame, camera.FieldOfView
			back = math.min(BACK, shot.seconds - at)
		end
		local home = shot.home()
		local share = (os.clock() - (cutAt :: number)) / back
		if not moves or share >= 1 or not home or (home.Position - firstHome.Position).Magnitude > FAR then
			finish()
			return
		end
		local eased = TweenService:GetValue(share, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		camera.CFrame = cutFrom:Lerp(home, eased)
		camera.FieldOfView = cutFov + (fov - cutFov) * eased
	end)
	while not done and os.clock() - started < shot.seconds + BACK + 1 do
		task.wait()
	end
	finish() -- a step that failed must not keep the camera or the HUD
	return true
end

return CameraShot
