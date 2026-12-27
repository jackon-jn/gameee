--!strict
-- The way into the game on every join: the tome menu (TomeMenu.luau), then the camera and controls go back to the player
-- on the arrival pad, facing the way the pad faces. First-timers also get the forge hint.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Minimap = require(script.Parent.Minimap)
local Theme = require(script.Parent.Parent.Theme)
local TomeMenu = require(script.TomeMenu)

local Intro = {}

local HINT_RANGE = 500 -- studs from the first spawn; past this the forge hint goes away (the anvil is about 330 away)
local ANVIL_REACHED = 12 -- studs from a ForgeAnvil; there the anvil's own prompt takes over from the hint
-- Handover on an arrival pad: out of the gatehouse, over the plaza to the Book Tower. Custom puts the camera at focus - look * zoom.
local HANDOVER_ZOOM = 10

-- Gives the camera and controls back, with the player looking the way the pad faces.
local function handOver(controls: any)
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera :: Camera
	pcall(function()
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid then
			camera.CameraSubject = humanoid
		end
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			-- Custom keeps the current look direction, so look where the pad turned the body, not wherever the menu last looked.
			local focus = root.Position + Vector3.new(0, 1.5, 0)
			local look = root.CFrame.LookVector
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
			controls.Enabled = true
		end
	end)
end

-- The public switch of the current PlayerModule: ControlModule.Enabled. The engine runs that module from StarterPlayer;
-- there is no copy in PlayerScripts and no GetControls any more (read in Studio, 2026-12-23).
local function getControls(): any
	local module = game:GetService("StarterPlayer"):WaitForChild("PlayerModule", 10)
	return if module and module:IsA("ModuleScript") then (require(module) :: any).ControlModule else nil
end

-- Small persistent hint until the local player's first forge starts (Forge.Begin goes only to the forger).
local function showHint()
	local screen = Theme.screen("ForgeHint", 10)
	local panel = Theme.panel(screen, "Hint")
	panel.AnchorPoint = Vector2.new(0.5, 1)
	local text = Theme.label(panel, "", { size = 16, color = Theme.PARCHMENT, alignX = Enum.TextXAlignment.Center })
	text.Size = UDim2.fromScale(1, 1)
	local function place()
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		-- A short phone has room for one slim line between the quest card and the health bar.
		text.Text = "Find the Forge"
		text.TextSize = if touch then 14 else 16
		local up = CombatUIConfig.lineTop(touch)
		panel.Position = UDim2.new(0.5, 0, 1, -up)
		-- 260: wide enough for the words, and clear of the Bag button in a small window (872 px).
		panel.Size = if touch then UDim2.fromOffset(230, 20) else UDim2.fromOffset(260, 32)
		local centre, width = Minimap.lineSpan(screen.AbsoluteSize.X)
		if touch and centre then
			panel.Position = UDim2.new(0, centre, 1, -up)
			panel.Size = UDim2.fromOffset(math.min(230, width), 20)
		end
		-- On a phone a tracked quest's card needs that line, and the player has already picked a goal.
		-- The panel, not the screen: the Bag hides whole screens, and a resize must not bring this one back.
		local goal = not Players.LocalPlayer:GetAttribute("FirstArrival") -- not on the arrival hill
			and (not touch or (Players.LocalPlayer:GetAttribute("TrackedQuest") or "") == "")
		-- One goal at a time: while this shows, StoryQuest hides its card and turns its light to the forge.
		Players.LocalPlayer:SetAttribute("ForgeHint", if goal then true else nil)
		-- The narrator's paper and the dialogue box stand on the same line.
		panel.Visible = goal
			and not Players.LocalPlayer:GetAttribute("ProseUp")
			and not Players.LocalPlayer:GetAttribute("DialogueUp")
	end
	place()
	local placing = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	local tracking = Players.LocalPlayer:GetAttributeChangedSignal("TrackedQuest"):Connect(place)
	local arriving = Players.LocalPlayer:GetAttributeChangedSignal("FirstArrival"):Connect(place)
	local reading = Players.LocalPlayer:GetAttributeChangedSignal("ProseUp"):Connect(place)
	local talking = Players.LocalPlayer:GetAttributeChangedSignal("DialogueUp"):Connect(place)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(place) -- goes with the screen
	screen.Destroying:Once(function()
		placing:Disconnect()
		tracking:Disconnect()
		arriving:Disconnect()
		reading:Disconnect()
		talking:Disconnect()
		Players.LocalPlayer:SetAttribute("ForgeHint", nil)
	end)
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
			if root and root:IsA("BasePart") and not Players.LocalPlayer:GetAttribute("FirstArrival") then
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
	local player = Players.LocalPlayer
	-- In its own thread: the menu covers the screen at once, not after the player module has loaded.
	local controls: any = nil
	local entered = false
	task.spawn(function()
		local ok, found = pcall(getControls)
		if ok and found and not entered then
			controls = found
			controls.Enabled = false
		end
	end)
	TomeMenu.show(function()
		entered = true
		handOver(controls)
	end)
	if player:GetAttribute("IntroSeen") ~= true then
		showHint()
	end
	player:SetAttribute("IntroDone", true) -- Banners waits for this
	-- The server takes this only from a player with a bloodline. After a very late save that can be later than now: when
	-- the save lands, or at the player's first roll at the shrine.
	while (player:GetAttribute("Bloodline") or "") == "" do
		player:GetAttributeChangedSignal("Bloodline"):Wait()
	end
	Net.fireServer("Funnel.IntroDone")
end

return Intro
