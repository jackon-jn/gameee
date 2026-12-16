--!strict
-- VistaReveal (client): when the LocalPlayer's WaystonesUnlocked gains an id, every part tagged VistaLandmark whose
-- RevealBy is that id gets a gold light pillar and a Label + Hint billboard for 10 s. The first read at join is ignored.
-- A landmark that streams in during the 10 s window is shown when it arrives. Nothing is sent to the server.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ZoneRules = require(ReplicatedStorage.Shared.ZoneDiscovery)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local TAG = "VistaLandmark"
local SHOW = 10 -- seconds a reveal lasts
local FADE = 1.5
local PILLAR_HEIGHT = 900
local READ_FROM = 1500 -- studs the label can be read from

local player = Players.LocalPlayer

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

function VistaReveal.start()
	local known = ZoneRules.decode(player:GetAttribute("WaystonesUnlocked"))
	player:GetAttributeChangedSignal("WaystonesUnlocked"):Connect(function()
		for id in ZoneRules.decode(player:GetAttribute("WaystonesUnlocked")) do
			if known[id] then
				continue
			end
			known[id] = true
			active[id] = os.clock() + SHOW
			for _, inst in CollectionService:GetTagged(TAG) do
				landmarkAdded(inst)
			end
			Sounds.play("ShardTake", nil, 0.6)
		end
	end)
	CollectionService:GetInstanceAddedSignal(TAG):Connect(landmarkAdded)
end

return VistaReveal
