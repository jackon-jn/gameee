--!strict
-- The death screen: the world loses its colour and blurs, two lines count down on a dim veil, then the screen fades
-- to white and back as the new character appears. Timing from Arczi's pack (docs/CREDITS.md); the server half (limp
-- body, death count, respawn time) is Server.Systems.Death. Your own body also gets a small tumble.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local Feel = require(script.Parent.Parent.Feel)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local player = Players.LocalPlayer
local Death = {}

local effects: { PostEffect } = {}
local screen: ScreenGui
local white: Frame
local group: CanvasGroup? = nil -- the death screen while it shows
local ticket = 0

local function tween(object: Instance, seconds: number, goal: { [string]: any }, direction: Enum.EasingDirection?)
	TweenService
		:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
		:Play()
end

local function block(parent: Instance, color: Color3, position: UDim2, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	return frame
end

local function line(parent: Instance, words: string, size: number, title: boolean, y: number): TextLabel
	local label = Theme.label(parent, words, { size = size, title = title, alignX = Enum.TextXAlignment.Center })
	label.TextStrokeTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.new(0.5, 0, 0.42, y) -- a little above the middle, clear of the jump button and the top bar
	label.Size = UDim2.new(1, -32, 0, size + 8)
	return label
end

local function setWorld(dead: boolean, seconds: number)
	local color, blur = effects[1], effects[2]
	tween(color, seconds, {
		Saturation = if dead then -1 else 0,
		Brightness = if dead then -0.15 else 0,
		Contrast = if dead then 0.15 else 0,
	})
	tween(blur, seconds, { Size = if dead then 18 else 0 })
end

local function hide()
	ticket += 1
	if group then
		group:Destroy()
		group = nil
	end
	setWorld(false, 0)
	tween(white, BodyConfig.DEATH_FADE, { BackgroundTransparency = 1 })
end

local function show()
	ticket += 1
	local mine = ticket
	if group then
		group:Destroy()
	end
	local canvas = Instance.new("CanvasGroup")
	canvas.Name = "Death"
	canvas.BackgroundColor3 = Color3.fromRGB(10, 5, 5)
	canvas.BackgroundTransparency = 0.25
	canvas.BorderSizePixel = 0
	canvas.GroupTransparency = 1
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.Parent = screen
	group = canvas
	line(canvas, "You died", 26, true, -16)
	local countdown = line(canvas, "", 16, false, 20)

	tween(canvas, 0.5, { GroupTransparency = 0 })
	setWorld(true, 0.6)
	task.spawn(function()
		local ends = os.clock() + BodyConfig.DEATH_SCREEN
		while ticket == mine and os.clock() < ends do
			-- The server counts, so the death's number may arrive a moment after the death itself.
			countdown.Text =
				`Respawning in {math.ceil(ends - os.clock())} · death {player:GetAttribute("Deaths") or 1}`
			task.wait(0.1)
		end
		if ticket == mine then
			tween(white, BodyConfig.DEATH_FADE, { BackgroundTransparency = 0 }, Enum.EasingDirection.In)
		end
	end)
end

local function onDied(char: Model)
	show()
	Feel.shake(0.6)
	Sounds.duck(BodyConfig.DEATH_SCREEN)
	Sounds.play("MoveBodyFall", nil, 0.6, nil, 0.6)
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		-- A small push forward and over, so the limp body does not drop straight down.
		root:ApplyImpulse((root.CFrame.LookVector * 10 + Vector3.new(0, 6, 0)) * root.AssemblyMass)
		root:ApplyAngularImpulse(-root.CFrame.RightVector * root.AssemblyMass * 12)
	end
end

local function watch(char: Model)
	local hum = char:WaitForChild("Humanoid", 10)
	if hum and hum:IsA("Humanoid") then
		hum.Died:Once(function()
			onDied(char)
		end)
	end
end

function Death.start()
	screen = Theme.screen("Death", 1000)
	screen.IgnoreGuiInset = true
	screen.ScreenInsets = Enum.ScreenInsets.None -- the veil covers a phone's notch strips too
	white = block(screen, Color3.new(1, 1, 1), UDim2.new(), UDim2.fromScale(1, 1))
	white.BackgroundTransparency = 1
	white.ZIndex = 10
	-- Under the camera, not in Lighting: only this player sees them, and the shared Lighting stays untouched.
	local color, blur = Instance.new("ColorCorrectionEffect"), Instance.new("BlurEffect")
	blur.Size = 0
	effects = { color, blur }
	for _, effect in effects do
		effect.Parent = workspace.CurrentCamera
	end
	player.CharacterAdded:Connect(function(char)
		hide()
		watch(char)
	end)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

return Death
