--!strict
-- VistaReveal (client): when the server announces a freshly found waystone (Waystones.Unlocked), every part tagged
-- VistaLandmark whose RevealBy is that stone's id gets a soft gold shaft of light and a Label + Hint billboard for 10 s.
-- Saved stones loading in at join announce nothing, so a returning player sees no replay.
-- A landmark that streams in during the 10 s window is shown when it arrives. Nothing is sent to the server.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HubLayout = require(ReplicatedStorage.Shared.HubLayout)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local CameraShot = require(script.Parent.Parent.CameraShot)
local LightShaft = require(script.Parent.Parent.LightShaft)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)
local ViewAngle = require(script.Parent.Parent.ViewAngle)
local Chronicler = require(script.Parent.Chronicler)

local TAG = "VistaLandmark"
local SHOW = 10 -- seconds a reveal lasts
local FADE = 1.5
local PILLAR_HEIGHT = 900
local READ_FROM = 1500 -- studs the label can be read from
local PLAY_PITCH = 10 -- degrees the arrival shot ends looking down, at the usual distance
local PLAY_DISTANCE = 12.5
local INPUT_GRACE = 0.4 -- s; a key still down from the menu does not end the shot
local LINE_AT = 2 -- s into the shot: the narrator's first sentence starts while the camera comes down

local VistaReveal = {}

local active: { [string]: number } = {} -- revealed WaystoneId -> os.clock() when its window ends

local function show(part: BasePart, seconds: number)
	local pillar = LightShaft.host("VistaPillar", workspace)
	local shaft = LightShaft.shaft(pillar, Theme.GOLD, 0.5)
	local ring = LightShaft.ring(pillar, Theme.GOLD, 0.5)
	local foot = part.Position
	local camera = workspace.CurrentCamera
	local away = if camera then (camera.CFrame.Position - foot).Magnitude else 0
	local width = math.max(10, away * 0.02) -- wider from afar, so its soft core still shows on a phone at 1,500 studs
	LightShaft.place(shaft, foot, foot + Vector3.new(0, PILLAR_HEIGHT, 0), width, width / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local ground = workspace:Raycast(foot + Vector3.new(0, 20, 0), Vector3.new(0, -400, 0), params)
	LightShaft.placeRing(ring, (if ground then ground.Position else foot) + Vector3.new(0, 1, 0), 20, Vector3.yAxis)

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

	local function fade(light: number, textTo: number)
		local info = TweenInfo.new(FADE)
		LightShaft.fade(shaft, light, FADE)
		LightShaft.fade(ring, light, FADE)
		TweenService:Create(name, info, { TextTransparency = textTo }):Play()
		TweenService:Create(hint, info, { TextTransparency = textTo }):Play()
	end
	fade(0.6, 0)
	task.delay(math.max(seconds - FADE, 0), function()
		fade(0, 1)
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

-- First arrival (server sets FirstArrival): once the title screen is gone, one shot from above and behind looks up the
-- Book Tower, comes down to the lake, the market and the wall, then eases into the normal play camera. The first
-- input ends it with a short ease (CameraShot), and so does the end of the arrival (a friend's invite moves the body).
local function revealArrival(player: Player)
	while not (player:GetAttribute("FirstArrival") and player:GetAttribute("IntroDone")) do
		player.AttributeChanged:Wait()
	end
	task.wait(0.1) -- after Intro has handed the camera back
	local character = player.Character
	while player:GetAttribute("FirstArrival") and not (character and character:GetAttribute("OnHill")) do
		task.wait(0.1) -- the server is still moving them from the pads, and may give them a new body meanwhile
		character = player.Character
	end
	local root = character and character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	local missed = not player:GetAttribute("FirstArrival") -- over before the shot began
	if missed or not root or not root:IsA("BasePart") or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		Chronicler.say("firstSteps") -- no shot, but the story still begins
		return
	end

	local shot = HubLayout.REVEAL
	local flat = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local eye = root.Position - flat * shot.back + Vector3.yAxis * (shot.up - 3) -- the root stands 3 above the ground
	local level = CFrame.lookAlong(eye, flat)
	local high = level * CFrame.Angles(math.rad(shot.tilt), 0, 0)
	local from = level * CFrame.Angles(math.rad(shot.low), 0, 0)
	-- the play camera behind the body where it stands now, not where the shot began
	local function playView(): CFrame
		local _, yaw = root.CFrame:ToOrientation()
		return CFrame.new(root.Position + Vector3.new(0, 1.5, 0))
			* CFrame.fromOrientation(-math.rad(PLAY_PITCH), yaw, 0)
			* CFrame.new(0, 0, PLAY_DISTANCE)
	end

	local fov = ViewAngle.base()
	local function eased(seconds: number, over: number): number
		local share = math.clamp(seconds / over, 0, 1)
		return TweenService:GetValue(share, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	end
	task.delay(LINE_AT, Chronicler.say, "firstSteps") -- also after a skip: the sentence is not part of the camera
	CameraShot.play({
		name = "Arrival",
		seconds = shot.hold + shot.drop + shot.rest + shot.ease,
		view = function(at: number): (CFrame, number)
			local clock = at - shot.hold
			local away = eased(clock - shot.drop - shot.rest, shot.ease)
			local where = if clock < shot.drop
				then high:Lerp(from, eased(clock, shot.drop))
				else from:Lerp(playView(), away)
			return where, shot.fov + (fov - shot.fov) * away
		end,
		home = function(): CFrame?
			return if root.Parent then playView() else nil
		end,
		over = function(at: number): boolean
			-- a key or thumbstick held since before the shot fires no input event
			local walking = at >= INPUT_GRACE and humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0
			return walking or not root.Parent or not player:GetAttribute("FirstArrival")
		end,
	})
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
