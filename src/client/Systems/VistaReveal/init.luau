--!strict
-- VistaReveal (client): when the server announces a freshly found waystone (Waystones.Unlocked), every part tagged
-- VistaLandmark whose RevealBy is that stone's id gets a gold light pillar and a Label + Hint billboard for 10 s.
-- Saved stones loading in at join announce nothing, so a returning player sees no replay.
-- A landmark that streams in during the 10 s window is shown when it arrives. Nothing is sent to the server.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local TAG = "VistaLandmark"
local SHOW = 10 -- seconds a reveal lasts
local FADE = 1.5
local PILLAR_HEIGHT = 900
local READ_FROM = 1500 -- studs the label can be read from
local PLAY_PITCH = 10 -- degrees the arrival shot ends looking down, at the usual distance
local PLAY_DISTANCE = 12.5
local STEP = "ArrivalReveal"
local INPUT_GRACE = 0.4 -- s; a click or key still down from the menu does not end the shot

local VistaReveal = {}

local active: { [string]: number } = {} -- revealed WaystoneId -> os.clock() when its window ends

local function show(part: BasePart, seconds: number)
	local pillar = Instance.new("Part")
	pillar.Name = "VistaPillar"
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanTouch = false
	pillar.CanQuery = false
	pillar.CastShadow = false
	pillar.Material = Enum.Material.Neon
	pillar.Color = Theme.GOLD
	pillar.Transparency = 1
	pillar.Size = Vector3.new(3, PILLAR_HEIGHT, 3)
	pillar.Position = part.Position + Vector3.new(0, PILLAR_HEIGHT / 2, 0)
	pillar.Parent = workspace

	local gui = Instance.new("BillboardGui")
	gui.Name = "VistaLabel"
	gui.Adornee = part
	gui.AlwaysOnTop = true
	gui.MaxDistance = READ_FROM
	gui.Size = UDim2.fromOffset(300, 80)
	gui.StudsOffset = Vector3.new(0, 60, 0)
	gui.Parent = part
	local name = Theme.label(gui, tostring(part:GetAttribute("Label") or ""), {
		size = Theme.TEXT_TITLE,
		title = true,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	name.Size = UDim2.fromScale(1, 0.55)
	name.TextTransparency = 1
	name.TextStrokeTransparency = 1
	local hint = Theme.label(gui, tostring(part:GetAttribute("Hint") or ""), {
		size = Theme.TEXT_BODY,
		color = Theme.GOLD,
		alignX = Enum.TextXAlignment.Center,
	})
	hint.Position = UDim2.fromScale(0, 0.55)
	hint.Size = UDim2.fromScale(1, 0.45)
	hint.TextTransparency = 1
	hint.TextStrokeTransparency = 1

	local function fade(pillarTo: number, textTo: number)
		local info = TweenInfo.new(FADE)
		TweenService:Create(pillar, info, { Transparency = pillarTo }):Play()
		TweenService:Create(name, info, { TextTransparency = textTo }):Play()
		TweenService:Create(hint, info, { TextTransparency = textTo }):Play()
	end
	fade(0.45, 0)
	task.delay(math.max(seconds - FADE, 0), function()
		fade(1, 1)
		task.wait(FADE)
		pillar:Destroy()
		gui:Destroy()
	end)
end

local function landmarkAdded(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local id = inst:GetAttribute("RevealBy")
	local endsAt = if type(id) == "string" then active[id] else nil
	if endsAt and endsAt > os.clock() then
		show(inst, endsAt - os.clock())
	end
end

local function reveal(id: string)
	active[id] = os.clock() + SHOW
	local any = false
	for _, inst in CollectionService:GetTagged(TAG) do
		any = any or inst:GetAttribute("RevealBy") == id
		landmarkAdded(inst)
	end
	if any then
		Sounds.play("ShardTake", nil, 0.6)
	end
end

-- The top of the built Book Tower: the highest mesh of the far landmark standing on its axis (the beam and the cloud
-- are plain parts).
local function towerTop(): number?
	local tower = HubLayout.BOOK_TOWER
	local top: number? = nil
	for _, inst in CollectionService:GetTagged("Skyline") do
		if inst:IsA("Model") then
			local at = inst:GetPivot().Position
			if (Vector2.new(at.X, at.Z) - tower.c).Magnitude < tower.baseR then
				for _, part in inst:GetDescendants() do
					if part:IsA("MeshPart") then
						top = math.max(top or 0, part.Position.Y + part.Size.Y / 2)
					end
				end
			end
		end
	end
	return top
end

-- First arrival (server sets FirstArrival): once the title screen is gone, one shot from above and behind looks up the
-- whole Book Tower, comes down to the lake, the market and the wall, then eases into the normal play camera. The first
-- input ends it at once.
local function revealArrival(player: Player)
	while not (player:GetAttribute("FirstArrival") and player:GetAttribute("IntroDone")) do
		player.AttributeChanged:Wait()
	end
	task.wait(0.1) -- after Intro has handed the camera back
	local character = player.Character
	while not (character and character:GetAttribute("OnHill")) do
		task.wait(0.1) -- the server is still moving them from the pads, and may give them a new body meanwhile
		character = player.Character
	end
	local root = (character :: Model):WaitForChild("HumanoidRootPart", 10)
	local camera = workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end

	local shot = HubLayout.REVEAL
	local flat = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local at = root.Position - flat * shot.back + Vector3.yAxis * (shot.up - 3) -- the root stands 3 above the ground
	local tilt = shot.tilt
	local top = towerTop()
	if top then
		local forward = (HubLayout.BOOK_TOWER.c - Vector2.new(at.X, at.Z)):Dot(Vector2.new(flat.X, flat.Z))
		tilt = HubLayout.revealTilt(forward, top - at.Y, shot.fov, shot.air)
	end
	local level = CFrame.lookAlong(at, flat)
	local high = level * CFrame.Angles(math.rad(tilt), 0, 0)
	local from = level * CFrame.Angles(math.rad(shot.low), 0, 0)
	local down = math.rad(PLAY_PITCH)
	local look = flat * math.cos(down) - Vector3.yAxis * math.sin(down)
	local focus = root.Position + Vector3.new(0, 1.5, 0)
	local goal = CFrame.lookAt(focus - look * PLAY_DISTANCE, focus)

	local fov, started = camera.FieldOfView, os.clock()
	local connections: { RBXScriptConnection } = {}
	local done = false
	local function finish()
		if done then
			return
		end
		done = true
		RunService:UnbindFromRenderStep(STEP)
		player:SetAttribute("Cinematic", nil)
		for _, connection in connections do
			connection:Disconnect()
		end
		camera.CFrame = goal
		camera.FieldOfView = fov
		camera.CameraType = Enum.CameraType.Custom
	end
	camera.CameraType = Enum.CameraType.Scriptable
	player:SetAttribute("Cinematic", true) -- the HUD hides on this: the near water sits low in the frame
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
		local clock = os.clock() - started - shot.hold
		local function eased(seconds: number, over: number): number
			local share = math.clamp(seconds / over, 0, 1)
			return TweenService:GetValue(share, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
		local t = math.clamp((clock - shot.drop - shot.rest) / shot.ease, 0, 1)
		local away = eased(t, 1)
		camera.CFrame = if clock < shot.drop then high:Lerp(from, eased(clock, shot.drop)) else from:Lerp(goal, away)
		camera.FieldOfView = shot.fov + (fov - shot.fov) * away
		if t >= 1 or not root.Parent then
			finish()
		end
	end)
	local function cancel()
		if os.clock() - started >= INPUT_GRACE then
			finish()
		end
	end
	table.insert(connections, UserInputService.InputBegan:Connect(cancel))
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input)
			local stick = input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2
			if stick and input.Position.Magnitude > 0.2 then
				cancel()
			end
		end)
	)
end

function VistaReveal.start()
	task.spawn(revealArrival, Players.LocalPlayer)
	-- Waystones.Unlocked fires only for a fresh find, never for saved stones loading in, and names the stone's label.
	Net.onClient("Waystones.Unlocked", function(label: string)
		for _, stone in WorldLayout.WAYSTONES do
			if stone.label == label then
				reveal(stone.id)
			end
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(landmarkAdded)
end

return VistaReveal
