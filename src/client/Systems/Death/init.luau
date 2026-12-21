--!strict
-- The death screen: the world loses its colour and blurs, a pixel "YOU DIED" box with a skull counts down, then the
-- screen fades to white and back as the new character appears. Look and timing from Arczi's pack (docs/CREDITS.md); the
-- server half (limp body, death count, respawn time) is Server.Systems.Death. Your own body also gets a small tumble.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BodyConfig = require(ReplicatedStorage.Shared.BodyConfig)
local Feel = require(script.Parent.Parent.Feel)
local PixelArt = require(script.Parent.Parent.PixelArt)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local FONT = Enum.Font.Arcade
local RED = Color3.fromRGB(198, 40, 40)
local BLOOD = Color3.fromRGB(150, 15, 15)
local BONE = Color3.fromRGB(235, 235, 235)
local GREY = Color3.fromRGB(150, 150, 150)
local GLITCH_TIME = 0.6
local DRIPS = 14
local BRACKET, BRACKET_THICK = 40, 6
local SKULL = {
	"00111100",
	"01111110",
	"11211211",
	"11211211",
	"11111111",
	"01122110",
	"00111100",
	"01011010",
}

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

local function text(parent: Instance, words: string, size: number, color: Color3, y: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = FONT
	label.Text = words
	label.TextColor3 = color
	label.TextSize = size
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, size + 8)
	label.Parent = parent
	return label
end

local function brackets(parent: Instance)
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		for _, size in { Vector2.new(BRACKET, BRACKET_THICK), Vector2.new(BRACKET_THICK, BRACKET) } do
			local bar = block(parent, RED, UDim2.fromScale(corner.X, corner.Y), UDim2.fromOffset(size.X, size.Y))
			bar.AnchorPoint = corner
		end
	end
end

local function drips(parent: Instance)
	for _ = 1, DRIPS do
		local drip = block(parent, BLOOD, UDim2.fromScale(math.random(1, 99) / 100, 0), UDim2.fromOffset(6, 0))
		task.delay(math.random() * 0.4, function()
			tween(drip, 0.8 + math.random() * 0.8, { Size = UDim2.fromOffset(6, math.random(20, 90)) })
		end)
	end
end

local function ember(parent: Instance)
	local size = math.random(3, 6)
	local x = math.random(1, 99) / 100
	local orange = Color3.fromRGB(255, math.random(90, 150), 30)
	local spark = block(parent, orange, UDim2.new(x, 0, 1, 10), UDim2.fromOffset(size, size))
	local life = 2 + math.random() * 2
	tween(spark, life, { Position = UDim2.new(x, 0, 1, -math.random(150, 320)), BackgroundTransparency = 1 })
	task.delay(life, spark.Destroy, spark)
end

-- The title with a cyan and a red copy that jitter around it for a moment.
local function title(parent: Instance)
	local cyan = text(parent, "YOU DIED", 26, Color3.fromRGB(60, 220, 255), 88)
	local red = text(parent, "YOU DIED", 26, Color3.fromRGB(255, 50, 50), 88)
	text(parent, "YOU DIED", 26, BONE, 88)
	cyan.TextTransparency, red.TextTransparency = 0.3, 0.3
	local passed = 0
	local link: RBXScriptConnection
	link = RunService.Heartbeat:Connect(function(dt)
		passed += dt
		if passed >= GLITCH_TIME or cyan.Parent == nil or GuiService.ReducedMotionEnabled then
			link:Disconnect()
			cyan:Destroy()
			red:Destroy()
			return
		end
		local jitter = 4 * (1 - passed / GLITCH_TIME)
		for _, copy in { cyan, red } do
			copy.Position = UDim2.fromOffset((math.random() * 2 - 1) * jitter, 88 + (math.random() * 2 - 1) * jitter)
		end
	end)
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
	brackets(canvas)
	drips(canvas)

	local box = block(canvas, Color3.fromRGB(20, 20, 26), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(460, 220))
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.BackgroundTransparency = 0.05
	Theme.stroke(box, RED, 4, 0)
	local fit = Instance.new("UIScale") -- the box stays inside a phone screen
	fit.Scale = math.min(1, workspace.CurrentCamera.ViewportSize.X / 520)
	fit.Parent = box
	local skull = PixelArt.draw(box, SKULL, 8, { ["1"] = BONE, ["2"] = RED })
	skull.AnchorPoint = Vector2.new(0.5, 0)
	skull.Position = UDim2.new(0.5, 0, 0, 14)
	title(box)
	local countdown = text(box, "", 12, Color3.fromRGB(210, 210, 210), 140)
	local deaths = text(box, "", 12, GREY, 170)
	-- The server counts, so the number may arrive a moment after the death itself.
	local function showDeaths()
		deaths.Text = `Deaths: {player:GetAttribute("Deaths") or 1}`
	end
	showDeaths()
	local counted = player:GetAttributeChangedSignal("Deaths"):Connect(showDeaths)

	tween(canvas, 0.5, { GroupTransparency = 0 })
	setWorld(true, 0.6)
	task.spawn(function()
		local ends = os.clock() + BodyConfig.DEATH_SCREEN
		while ticket == mine and os.clock() < ends do
			countdown.Text = `Respawning in {math.ceil(ends - os.clock())}...`
			ember(canvas)
			task.wait(0.1 + math.random() * 0.15)
		end
		counted:Disconnect()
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
