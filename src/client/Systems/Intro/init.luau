--!strict
-- Opening cinematic on every join: fall into the book, page flash, vista, one narrator line, then hand control back.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Parent.Theme)

local Intro = {}

local WAIT_LIMIT = 10 -- seconds to wait for the character and camera parts before skipping
local FALL_SECONDS = 2.6
local DOLLY_SECONDS = 3.4
local DOLLY_DISTANCE = 10
local LINE = "Every story needs a reader. This one has waited a long time for you."

local function findSteps(): { [number]: BasePart }?
	local steps: { [number]: BasePart } = {}
	for _, instance in CollectionService:GetTagged("IntroCamera") do
		local step = instance:GetAttribute("Step")
		if instance:IsA("BasePart") and type(step) == "number" then
			steps[step] = instance
		end
	end
	if steps[1] and steps[2] and steps[3] then
		return steps
	end
	return nil
end

local function run()
	local player = Players.LocalPlayer
	local deadline = os.clock() + WAIT_LIMIT
	local steps = findSteps()
	while (not steps or not player.Character) and os.clock() < deadline do
		task.wait(0.2)
		steps = steps or findSteps()
	end
	if not steps or not player.Character then
		return
	end

	local camera = workspace.CurrentCamera :: Camera
	local controls: any = nil
	local gui: ScreenGui? = nil
	local skipped = false

	local ok, err = pcall(function(): any
		local playerModule = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
		if playerModule and playerModule:IsA("ModuleScript") then
			controls = (require(playerModule) :: any):GetControls()
			controls:Disable()
		end

		local screen = Theme.screen("Intro", 50)
		screen.IgnoreGuiInset = true
		gui = screen

		local flash = Instance.new("Frame")
		flash.Name = "Flash"
		flash.BackgroundColor3 = Color3.new(1, 1, 1)
		flash.BackgroundTransparency = 1
		flash.BorderSizePixel = 0
		flash.Size = UDim2.fromScale(1, 1)
		flash.ZIndex = 1
		flash.Parent = screen

		local skip = Theme.button(screen, "Skip", 16)
		skip.AnchorPoint = Vector2.new(1, 1)
		skip.Position = UDim2.new(1, -16, 1, -16)
		skip.Size = UDim2.fromOffset(84, 34)
		skip.ZIndex = 3
		skip.Activated:Connect(function()
			skipped = true
		end)

		local line = Theme.label(screen, "", { size = 24, title = true, alignX = Enum.TextXAlignment.Center })
		line.AnchorPoint = Vector2.new(0.5, 1)
		line.Position = UDim2.new(0.5, 0, 1, -48)
		line.Size = UDim2.fromScale(0.7, 0.16)
		line.ZIndex = 2

		-- Waits `seconds`, or less if Skip was pressed.
		local function hold(seconds: number)
			local untilAt = os.clock() + seconds
			while os.clock() < untilAt and not skipped do
				task.wait()
			end
		end

		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = steps[1].CFrame
		local fall = TweenService:Create(
			camera,
			TweenInfo.new(FALL_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = steps[2].CFrame }
		)
		fall:Play()
		hold(FALL_SECONDS - 0.3)
		if not skipped then
			TweenService:Create(flash, TweenInfo.new(0.3), { BackgroundTransparency = 0 }):Play()
			hold(0.3)
		end
		fall:Cancel()
		if skipped then
			return nil
		end

		camera.CFrame = steps[3].CFrame
		TweenService:Create(flash, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
		local dolly = TweenService:Create(
			camera,
			TweenInfo.new(DOLLY_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
			{ CFrame = steps[3].CFrame * CFrame.new(0, 0, -DOLLY_DISTANCE) }
		)
		dolly:Play()
		line.Text = LINE
		local count = utf8.len(LINE) or #LINE
		local perChar = (DOLLY_SECONDS - 0.4) / count
		for i = 1, count do
			if skipped then
				break
			end
			line.MaxVisibleGraphemes = i
			task.wait(perChar)
		end
		hold(0.5 + (DOLLY_SECONDS - 0.4) - count * perChar)
		dolly:Cancel()
		return nil
	end)
	if not ok then
		warn(`[Intro] {err}`)
	end

	-- Always give the player their camera and controls back.
	pcall(function()
		if gui then
			gui:Destroy()
		end
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
		if controls then
			controls:Enable()
		end
	end)
end

function Intro.start()
	run()
end

return Intro
