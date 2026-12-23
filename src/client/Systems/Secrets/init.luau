--!strict
-- Rune toasts, the golden-hour glow, the secret door fade and the gold rune aura (docs/MVP-SPEC.md, Secrets).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local LightingPresetConfig = require(ReplicatedStorage.Shared.LightingPresetConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local Banners = require(script.Parent.Banners)
local Theme = require(script.Parent.Parent.Theme)

local NEEDED = 7
local GOLDEN_FROM = LightingPresetConfig.GOLDEN_FROM -- GoldenHour runes wake with the golden light
local GOLDEN_TO = 18 -- and stay awake until the sun is nearly down
local GLOW_CHECK = 0.25 -- seconds between clock checks
local DOOR_TRANSPARENCY = 0.85
local DOOR_FADE = 1.5

local player = Players.LocalPlayer

local lit: { [BasePart]: boolean } = {}
local dimMaterial: { [BasePart]: Enum.Material } = {}

local function goldenHourNow(): boolean
	local start = workspace:GetAttribute("CycleStart")
	if type(start) ~= "number" then
		return false
	end
	local clockTime = WorldClock.phaseAt(workspace:GetServerTimeNow() - start)
	return clockTime >= GOLDEN_FROM and clockTime <= GOLDEN_TO
end

local function decorateRune(rune: Instance)
	if not rune:IsA("BasePart") or rune:GetAttribute("GoldenHour") ~= true or rune:FindFirstChild("RuneGlow") then
		return
	end
	dimMaterial[rune] = rune.Material
	lit[rune] = false
	local light = Instance.new("PointLight")
	light.Name = "RuneGlow"
	light.Color = Theme.GOLD
	light.Range = 12
	light.Brightness = 2
	light.Enabled = false
	light.Parent = rune
end

local function updateGlow()
	local now = goldenHourNow()
	for _, rune in CollectionService:GetTagged("HiddenRune") do
		local light = if rune:IsA("BasePart") then rune:FindFirstChild("RuneGlow") else nil
		if rune:IsA("BasePart") and light and light:IsA("PointLight") and lit[rune] ~= now then
			lit[rune] = now
			light.Enabled = now
			rune.Material = if now then Enum.Material.Neon else dimMaterial[rune] or rune.Material
		end
	end
end

local function openDoor(door: Instance)
	if not door:IsA("BasePart") then
		return
	end
	door.CanCollide = false
	TweenService:Create(door, TweenInfo.new(DOOR_FADE), { Transparency = DOOR_TRANSPARENCY }):Play()
end

local function refreshDoors()
	local found = player:GetAttribute("RunesFound")
	if type(found) == "number" and found >= NEEDED then
		for _, door in CollectionService:GetTagged("RuneDoor") do
			openDoor(door)
		end
	end
end

local function refreshAura(other: Player)
	local character = other.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local existing = root:FindFirstChild("RuneAura")
	if other:GetAttribute("RuneAura") ~= true then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "RuneAura"
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(Theme.GOLD)
	emitter.LightEmission = 0.8
	emitter.Size = NumberSequence.new(0.35, 0)
	emitter.Transparency = NumberSequence.new(0.5, 1)
	emitter.Lifetime = NumberRange.new(1.2, 1.8)
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.Rate = 4
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = attachment
	attachment.Parent = root
end

local function watchPlayer(other: Player)
	other:GetAttributeChangedSignal("RuneAura"):Connect(function()
		refreshAura(other)
	end)
	other.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		refreshAura(other)
	end)
	refreshAura(other)
end

local Secrets = {}

function Secrets.start()
	Net.onClient("Secrets.Rune", function(index: number, found: number, total: number)
		if type(index) ~= "number" or type(found) ~= "number" or type(total) ~= "number" then
			return
		end
		if found >= total then
			Banners.toast("The page remembers you", `Rune {found} of {total}`, Theme.GOLD, true)
		else
			Banners.toast(`Rune {found} of {total}`, nil, Theme.GOLD)
		end
	end)
	Net.onClient("Secrets.Hint", function(text: string)
		if type(text) == "string" then
			Banners.toast(text, nil, Theme.MUTED)
		end
	end)

	for _, rune in CollectionService:GetTagged("HiddenRune") do
		decorateRune(rune)
	end
	CollectionService:GetInstanceAddedSignal("HiddenRune"):Connect(decorateRune)
	CollectionService:GetInstanceRemovedSignal("HiddenRune"):Connect(function(rune)
		lit[rune :: BasePart] = nil
		dimMaterial[rune :: BasePart] = nil
	end)
	task.spawn(function()
		while true do
			updateGlow()
			for _, other in Players:GetPlayers() do
				refreshAura(other) -- a far character has no root until it streams in
			end
			task.wait(GLOW_CHECK)
		end
	end)

	player:GetAttributeChangedSignal("RunesFound"):Connect(refreshDoors)
	CollectionService:GetInstanceAddedSignal("RuneDoor"):Connect(refreshDoors)
	refreshDoors()

	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	Players.PlayerAdded:Connect(watchPlayer)
end

return Secrets
