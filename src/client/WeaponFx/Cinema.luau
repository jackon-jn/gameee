--!strict
-- The camera work of an anime finishing blow, for the one who strikes only: speed lines at the edges and a kick of the
-- lens. `hush` (the world loses its colour) and `impact` (a black and white frame) are not for weapons: the picture
-- stays clear in a weapon fight. They wait for the abilities.
-- Nothing here plays with reduced motion on.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ViewAngle = require(script.Parent.Parent.ViewAngle)

local Cinema = {}

local player = Players.LocalPlayer
local LINES = 34

local function mine(char: Model): boolean
	return char == player.Character and not GuiService.ReducedMotionEnabled
end

local function grade(name: string): ColorCorrectionEffect
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name = name
	effect.Parent = Lighting
	return effect
end

-- The whole screen glows for a blink, softer than a white-out.
function Cinema.flash(char: Model, color: Color3, strength: number)
	if not mine(char) then
		return
	end
	local effect = grade("WeaponFlash")
	effect.Brightness = 0.22 * strength
	effect.Contrast = 0.3 * strength
	effect.TintColor = Color3.new(1, 1, 1):Lerp(color, 0.35)
	local fade = TweenService:Create(
		effect,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }
	)
	fade.Completed:Once(function()
		effect:Destroy()
	end)
	fade:Play()
end

-- The world goes quiet and grey for `seconds`, so only the light of the cuts is left.
function Cinema.hush(char: Model, seconds: number)
	if not mine(char) then
		return
	end
	local effect = grade("WeaponHush")
	TweenService:Create(
		effect,
		TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Saturation = -0.75, Brightness = -0.14, Contrast = 0.22, TintColor = Color3.fromRGB(214, 220, 255) }
	):Play()
	task.delay(seconds, effect.Destroy, effect)
end

-- One frame of ink: hard black and white, then the colour comes back.
function Cinema.impact(char: Model)
	if not mine(char) then
		return
	end
	for _, name in { "WeaponHush", "WeaponImpact" } do
		local old = Lighting:FindFirstChild(name) -- two grey filters add up past grey and turn the colours inside out
		if old then
			old:Destroy()
		end
	end
	local effect = grade("WeaponImpact")
	effect.Saturation = -1
	effect.Contrast = 1
	effect.Brightness = -0.05
	task.delay(0.07, function()
		local fade = TweenService:Create(
			effect,
			TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Saturation = 0, Contrast = 0, Brightness = 0 }
		)
		fade.Completed:Once(function()
			effect:Destroy()
		end)
		fade:Play()
	end)
end

-- Thin strokes rushing in from the edges of the screen; the middle stays clear.
function Cinema.lines(char: Model, color: Color3, seconds: number)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not (mine(char) and gui) then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "WeaponLines"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = -10 -- under the HUD
	screen.Parent = gui
	local view = workspace.CurrentCamera.ViewportSize
	local far = view.Magnitude / 2
	local out = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for i = 1, LINES do
		local angle = (i + math.random() * 0.8) / LINES * math.pi * 2
		local dir = Vector2.new(math.cos(angle), math.sin(angle))
		local long = far * (0.22 + math.random() * 0.24)
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = Color3.new(1, 1, 1):Lerp(color, math.random() * 0.6)
		line.Size = UDim2.fromOffset(long, math.random(1, 3))
		line.Rotation = math.deg(angle)
		local function place(from: number): UDim2
			return UDim2.new(0.5, dir.X * from, 0.5, dir.Y * from)
		end
		line.Position = place(far * 0.82)
		local soft = Instance.new("UIGradient") -- fades to nothing towards the middle of the screen
		soft.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 0.6),
		})
		soft.Parent = line
		line.Parent = screen
		TweenService:Create(line, out, { Position = place(far * 1.15), BackgroundTransparency = 1 }):Play()
	end
	task.delay(seconds, screen.Destroy, screen)
end

-- The lens: narrows by `pull` degrees over `hold` seconds, snaps `kick` degrees wide and settles.
local lens = 0 -- degrees now on the normal view angle
local turnOf = 0
function Cinema.lens(char: Model, pull: number, hold: number, kick: number)
	if not mine(char) then
		return
	end
	turnOf += 1
	local turn, start = turnOf, os.clock()
	local link: RBXScriptConnection
	link = RunService.PreRender:Connect(function()
		if turn ~= turnOf then
			link:Disconnect() -- a newer blow took the lens over, degrees and all
			return
		end
		local t = os.clock() - start
		local goal = if t < hold then -pull * math.sin(t / hold * math.pi / 2) else kick * math.exp(-9 * (t - hold))
		if t > hold + 0.7 then
			goal = 0
			link:Disconnect()
		end
		ViewAngle.setBase(ViewAngle.base() - lens + goal)
		lens = goal
	end)
end

return Cinema
