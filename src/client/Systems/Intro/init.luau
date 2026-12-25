--!strict
-- The way into the game on every join: the tome menu (TomeMenu.luau), then the camera and controls go back to the player
-- on the hub pad, facing the vista. First-timers also get the forge hint.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local CombatUIConfig = require(ReplicatedStorage.Shared.CombatUIConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Theme = require(script.Parent.Parent.Theme)
local CombatHud = require(script.Parent.CombatHud)
local TomeMenu = require(script.TomeMenu)

local Intro = {}

local HINT_RANGE = 500 -- studs from the first spawn; past this the forge hint goes away (the anvil is about 100 away)
local ANVIL_REACHED = 12 -- studs from a ForgeAnvil; there the anvil's own prompt takes over from the hint
-- Handover on a hub pad: face the south-east vista (Meadowgate Waystone, cathedral and world tree beyond), nearly level
-- over the town rim. Custom puts the camera at focus - look * zoom.
local HANDOVER_ZOOM = 10
local VISTA_STONE = "Meadowgate" -- WorldLayout.WAYSTONES id the first view faces
local VISTA_PITCH = math.rad(3) -- just below level: the town rim, world tree and eastern rifts fill the frame
local HUB_AIM_RANGE = 120 -- studs from the hub Waystone; closer than this the handover faces the vista

-- Gives the camera and controls back, with the player looking out from the hub.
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
			-- Custom keeps the current look direction: on a hub pad, face the vista (and turn the body to it), not whatever it last saw.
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
		text.Text = if touch
			then "Find the Forge to the west"
			else "Find the Forge to the west, then take the north-east gate"
		text.TextSize = if touch then 14 else 16
		local up = CombatUIConfig.stackTop(touch)
		if not touch and screen.AbsoluteSize.X / 2 - 210 < CombatHud.reach() then
			up += CombatUIConfig.SIZES.skill + CombatUIConfig.HOTBAR.gap -- a narrow window: over the lifted skills
		end
		panel.Position = UDim2.new(0.5, 0, 1, -up)
		panel.Size = if touch then UDim2.fromOffset(230, 20) else UDim2.fromOffset(420, 32)
		-- On a phone a tracked quest's card needs that line, and the player has already picked a goal.
		-- The panel, not the screen: the Bag hides whole screens, and a resize must not bring this one back.
		panel.Visible = not touch or (Players.LocalPlayer:GetAttribute("TrackedQuest") or "") == ""
	end
	place()
	local placing = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	local tracking = Players.LocalPlayer:GetAttributeChangedSignal("TrackedQuest"):Connect(place)
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(place) -- goes with the screen
	screen.Destroying:Once(function()
		placing:Disconnect()
		tracking:Disconnect()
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
