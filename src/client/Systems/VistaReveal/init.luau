--!strict
-- VistaReveal (client): when the server announces a freshly found waystone (Waystones.Unlocked), every part tagged
-- VistaLandmark whose RevealBy is that stone's id gets a gold light pillar and a Label + Hint billboard for 10 s.
-- Saved stones loading in at join announce nothing, so a returning player sees no replay.
-- A landmark that streams in during the 10 s window is shown when it arrives. Nothing is sent to the server.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local TAG = "VistaLandmark"
local SHOW = 10 -- seconds a reveal lasts
local FADE = 1.5
local PILLAR_HEIGHT = 900
local READ_FROM = 1500 -- studs the label can be read from
local TILT = math.rad(16) -- camera pitch on first arrival
local TILT_DISTANCE = 14 -- studs behind the character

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
		size = 26,
		title = true,
		color = Theme.PARCHMENT,
		alignX = Enum.TextXAlignment.Center,
	})
	name.Size = UDim2.fromScale(1, 0.55)
	name.TextTransparency = 1
	name.TextStrokeTransparency = 1
	local hint = Theme.label(gui, tostring(part:GetAttribute("Hint") or ""), {
		size = 17,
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

-- First arrival (server sets FirstArrival): once the title screen is gone, tilts the camera up a single time so the
-- whole Book Tower fits above the city. Nothing is locked: the player's first drag or turn takes over.
local function tiltOnArrival(player: Player)
	while not (player:GetAttribute("FirstArrival") and player:GetAttribute("IntroDone")) do
		player.AttributeChanged:Wait()
	end
	task.wait(0.1) -- after Intro has handed the camera back
	local character = player.Character or player.CharacterAdded:Wait()
	while not character:GetAttribute("OnHill") do
		character.AttributeChanged:Wait() -- the server is still moving them from the pads
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local camera = workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local look = flat.Unit * math.cos(TILT) + Vector3.yAxis * math.sin(TILT)
	local focus = root.Position + Vector3.new(0, 1.5, 0)
	camera.CFrame = CFrame.lookAt(focus - look * TILT_DISTANCE, focus)
end

function VistaReveal.start()
	task.spawn(tiltOnArrival, Players.LocalPlayer)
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
