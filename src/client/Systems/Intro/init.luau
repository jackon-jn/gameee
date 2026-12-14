--!strict
-- Opening cinematic on every join: fall into the book, page flash, view over the town, one narrator line, then hand control back.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Theme)

local Intro = {}

local WAIT_LIMIT = 10 -- seconds to wait for the character and camera parts before skipping
local FALL_SECONDS = 2.2
local DOLLY_SECONDS = 2.8
local DOLLY_DISTANCE = 10
local LINE = "Every story needs a reader. This one has waited a long time for you."
local LINE_ANVIL = "Strike the anvil in the west forge. The sky decides what it becomes."
local ANVIL_SECONDS = 2.2
local ANVIL_OFFSET = Vector3.new(7, 6, 9) -- camera position relative to the anvil
local HINT_RANGE = 500 -- studs from the first spawn; past this the forge hint goes away (the anvil is about 100 away)
local ANVIL_REACHED = 12 -- studs from a ForgeAnvil; there the anvil's own prompt takes over from the hint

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
		screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- Skip and the line stay out of notches
		gui = screen
		-- The page flash covers the whole screen, so it lives in its own ungapped gui.
		local flashGui = Theme.screen("IntroFlash", 49)
		flashGui.ScreenInsets = Enum.ScreenInsets.None
		flashGui.Parent = screen

		local flash = Instance.new("Frame")
		flash.Name = "Flash"
		flash.BackgroundColor3 = Color3.new(1, 1, 1)
		flash.BackgroundTransparency = 1
		flash.BorderSizePixel = 0
		flash.Size = UDim2.fromScale(1, 1)
		flash.ZIndex = 1
		flash.Parent = flashGui

		local skip = Theme.button(screen, "Skip", 16)
		skip.AnchorPoint = Vector2.new(1, 1)
		skip.Position = UDim2.new(1, -16, 1, -16)
		skip.Size = UDim2.fromOffset(112, 44) -- a thumb-sized target on phones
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
		-- Types `text` over `seconds`, then holds for 0.5 s.
		local function say(text: string, seconds: number)
			line.Text = text
			local count = utf8.len(text) or #text
			local perChar = seconds / count
			for i = 1, count do
				if skipped then
					break
				end
				line.MaxVisibleGraphemes = i
				task.wait(perChar)
			end
			hold(0.5)
		end
		say(LINE, DOLLY_SECONDS - 0.4)
		dolly:Cancel()
		if skipped then
			return nil
		end

		-- Last shot: the anvil.
		local anvil: BasePart? = nil
		for _, instance in CollectionService:GetTagged("ForgeAnvil") do
			if instance:IsA("BasePart") then
				anvil = instance
				break
			end
		end
		if anvil then
			local target = anvil.Position
			TweenService:Create(
				camera,
				TweenInfo.new(1.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ CFrame = CFrame.lookAt(target + ANVIL_OFFSET, target) }
			):Play()
		end
		line.MaxVisibleGraphemes = 0
		say(LINE_ANVIL, ANVIL_SECONDS)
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
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			-- Custom keeps the current look direction: hand over on the Spawn Terrace facing the town, not the anvil.
			local look = root.CFrame.LookVector
			camera.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 4, 0) - look * 12, root.Position + look * 40)
		end
		camera.CameraType = Enum.CameraType.Custom
		if controls then
			controls:Enable()
		end
	end)
end

-- Small persistent hint until the local player's first forge starts (Forge.Begin goes only to the forger).
local function showHint()
	local screen = Theme.screen("ForgeHint", 10)
	local panel = Theme.panel(screen, "Hint")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -72)
	panel.Size = UDim2.fromOffset(420, 32)
	local text = Theme.label(
		panel,
		"Follow the gold line to the Forge, then the north gate",
		{ size = 16, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center }
	)
	text.Size = UDim2.fromScale(1, 1)
	local conn: RBXScriptConnection
	conn = Net.onClient("Forge.Begin", function()
		conn:Disconnect()
		screen:Destroy()
	end)
	-- The hint goes once the player stands at the anvil, or skips the forge and heads out into the Wilds.
	local function atAnvil(position: Vector3): boolean
		for _, anvil in CollectionService:GetTagged("ForgeAnvil") do
			if anvil:IsA("BasePart") and (anvil.Position - position).Magnitude < ANVIL_REACHED then
				return true
			end
		end
		return false
	end
	task.spawn(function()
		local start: Vector3? = nil
		while screen.Parent do
			local character = Players.LocalPlayer.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				start = start or root.Position
				if (root.Position - (start :: Vector3)).Magnitude > HINT_RANGE or atAnvil(root.Position) then
					conn:Disconnect()
					screen:Destroy()
				end
			end
			task.wait(1)
		end
	end)
end

function Intro.start()
	run()
	showHint()
	Players.LocalPlayer:SetAttribute("IntroDone", true) -- Banners waits for this
end

return Intro
