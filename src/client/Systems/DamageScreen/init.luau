--!strict
-- A red edge flashes on the screen when you lose health; bigger hits and hits in a row are stronger. Image and numbers
-- from Arczi's pack (docs/CREDITS.md).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.Theme)

local IMAGE = "rbxassetid://176533208"
local MAX_OPACITY = 0.6
local MIN_FLASH = 0.45 -- share of MAX_OPACITY for even a small scratch
local FULL_DAMAGE = 35 -- one hit of this much flashes at full strength
local FADE_IN, HOLD, FADE_OUT = 0.08, 0.12, 0.9 -- seconds

local player = Players.LocalPlayer
local DamageScreen = {}

function DamageScreen.start()
	local screen = Theme.screen("DamageScreen", 50)
	screen.IgnoreGuiInset = true
	local image = Instance.new("ImageLabel")
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(1.3, 1.3)
	image.BackgroundTransparency = 1
	image.Image = IMAGE
	image.ImageColor3 = Color3.new(1, 0, 0)
	image.ImageTransparency = 1
	image.Parent = screen

	local ticket = 0
	local function flash(damage: number)
		ticket += 1
		local mine = ticket
		local now = (1 - image.ImageTransparency) / MAX_OPACITY
		local strength = math.min(now + math.clamp(damage / FULL_DAMAGE, MIN_FLASH, 1), 1)
		local rise = TweenInfo.new(FADE_IN, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(image, rise, { ImageTransparency = 1 - strength * MAX_OPACITY }):Play()
		task.delay(FADE_IN + HOLD, function()
			if ticket == mine then
				local fall = TweenInfo.new(FADE_OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
				TweenService:Create(image, fall, { ImageTransparency = 1 }):Play()
			end
		end)
	end

	local function watch(char: Model)
		local hum = char:WaitForChild("Humanoid", 10)
		if not hum or not hum:IsA("Humanoid") then
			return
		end
		local last = hum.Health
		hum.HealthChanged:Connect(function(health: number)
			if health < last then
				flash(last - health)
			end
			last = health
		end)
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

return DamageScreen
