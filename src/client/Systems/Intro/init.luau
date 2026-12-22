--!strict
-- Opening on a player's first join (returning players, IntroSeen from the save, go straight in): the title screen with the bloodline roll (Title.luau), then fall into the book, page flash, view over the town, one narrator line, then hand control back.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Theme = require(script.Parent.Parent.Theme)
local Title = require(script.Title)

local Intro = {}

local SEEN_WAIT = 8 -- seconds to wait for the save's IntroSeen; past this the intro plays
local WAIT_LIMIT = 10 -- seconds to wait for the character and camera parts before skipping
local FALL_SECONDS = 2.2
local DOLLY_SECONDS = 2.8
local DOLLY_DISTANCE = 10
local TITLE_SWAY_SECONDS = 14 -- one slow sway of the camera behind the title screen
local LINE = "Every story needs a reader. This one has waited a long time for you."
local LINE_ANVIL = "Strike the anvil in the west forge. The sky decides what it becomes."
local ANVIL_SECONDS = 2.2
local ANVIL_OFFSET = Vector3.new(7, 6, 9) -- camera position relative to the anvil
local HINT_RANGE = 500 -- studs from the first spawn; past this the forge hint goes away (the anvil is about 100 away)
local ANVIL_REACHED = 12 -- studs from a ForgeAnvil; there the anvil's own prompt takes over from the hint
-- Handover on a hub pad: face the south-east vista (Meadowgate Waystone, cathedral and world tree beyond), nearly level
-- over the town rim. Custom puts the camera at focus - look * zoom.
local HANDOVER_ZOOM = 10
local VISTA_STONE = "Meadowgate" -- WorldLayout.WAYSTONES id the first view faces
local VISTA_PITCH = math.rad(3) -- just below level: the town rim, world tree and eastern rifts fill the frame
local HUB_AIM_RANGE = 120 -- studs from the hub Waystone; closer than this the handover faces the vista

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
		-- No cinematic to play, but the title and the first roll still come first, with the character held still.
		local module = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
		local ok, held: any = pcall(function(): any
			return if module and module:IsA("ModuleScript") then (require(module) :: any):GetControls() else nil
		end)
		if ok and held then
			held:Disable()
		end
		Title.show()
		if ok and held then
			held:Enable()
		end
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

		-- The title screen first, over a slow sway above the town.
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = steps[3].CFrame
		local sway = TweenService:Create(
			camera,
			TweenInfo.new(TITLE_SWAY_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ CFrame = steps[3].CFrame * CFrame.Angles(0, math.rad(6), 0) }
		)
		sway:Play()
		Title.show()
		sway:Cancel()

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
		-- The caption is a floating parchment page with the narrator's name on its top edge.
		line.BackgroundColor3 = Color3.fromRGB(226, 211, 176)
		line.BackgroundTransparency = 0.05
		line.TextColor3 = Color3.fromRGB(58, 42, 28)
		line.TextStrokeTransparency = 1
		line.Visible = false
		Theme.corner(line, 3)
		Theme.stroke(line, Theme.GOLD, 2, 0.15)
		local tag = Theme.label(line, "THE NARRATOR", { size = 13, bold = true, color = Color3.fromRGB(120, 84, 40) })
		tag.Position = UDim2.fromOffset(0, -18)
		tag.Size = UDim2.new(1, 0, 0, 16)
		tag.TextStrokeTransparency = 1
		local inset = Instance.new("UIPadding")
		inset.PaddingTop = UDim.new(0, 20)
		inset.PaddingLeft = UDim.new(0, 12)
		inset.PaddingRight = UDim.new(0, 12)
		inset.Parent = line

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
			line.Visible = true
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
			line.Visible = false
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
			-- Custom keeps the current look direction: on a hub pad, face the vista (and turn the body to it), not the anvil.
			local focus = root.Position + Vector3.new(0, 1.5, 0)
			local look = root.CFrame.LookVector
			local vista: Vector2? = nil
			for _, entry in WorldLayout.WAYSTONES do
				if entry.id == VISTA_STONE then
					vista = entry.at
				end
			end
			for _, stone in CollectionService:GetTagged("Waystone") do
				local flat = if stone:IsA("BasePart") then (stone.Position - focus) * Vector3.new(1, 0, 1) else nil
				if vista and flat and stone:GetAttribute("Hub") == true and flat.Magnitude < HUB_AIM_RANGE then
					local toVista = Vector3.new(vista.X - focus.X, 0, vista.Y - focus.Z).Unit
					look = toVista * math.cos(VISTA_PITCH) - Vector3.yAxis * math.sin(VISTA_PITCH)
					root.CFrame = CFrame.lookAt(root.Position, root.Position + toVista)
				end
			end
			camera.CFrame = CFrame.lookAt(focus - look * HANDOVER_ZOOM, focus)
			-- Custom starts at the pinned zoom, then the player's own zoom range comes back (min first: max >= min).
			local minZoom, maxZoom = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
			player.CameraMaxZoomDistance = HANDOVER_ZOOM
			player.CameraMinZoomDistance = HANDOVER_ZOOM
			task.delay(0.2, function()
				player.CameraMinZoomDistance = minZoom
				player.CameraMaxZoomDistance = maxZoom
			end)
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
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	-- above the hotbar and the CombatHud vitals on it (Vitals.layout)
	local bar = CombatUIConfig.HOTBAR
	local above = (if touch then bar.touchBottom + bar.touchSlot else bar.bottom + bar.slot)
		+ bar.gap
		+ CombatUIConfig.SIZES.vitalsHeight
		+ bar.gap
	panel.Position = UDim2.new(0.5, 0, 1, -above)
	panel.Size = UDim2.fromOffset(420, 32)
	local text = Theme.label(
		panel,
		"Find the Forge to the west, then take the north-east gate",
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

-- True when the server's save says this player already went through the title and cinematic.
local function seenBefore(): boolean
	local player = Players.LocalPlayer
	local deadline = os.clock() + SEEN_WAIT
	while player:GetAttribute("IntroSeen") == nil and os.clock() < deadline do
		task.wait(0.1)
	end
	return player:GetAttribute("IntroSeen") == true
end

function Intro.start()
	if not seenBefore() then
		run()
		showHint()
	end
	Players.LocalPlayer:SetAttribute("IntroDone", true) -- Banners waits for this
	Net.fireServer("Funnel.IntroDone")
end

return Intro
