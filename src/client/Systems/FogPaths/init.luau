--!strict
-- Fades the ghost bridge in and out with the Fog weather, flickers it before the fog ends, and tells the player about the veil blessing (docs/MVP-SPEC.md, FogPaths).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Banners = require(script.Parent.Banners)
local Sounds = require(script.Parent.Parent.Sounds)
local Theme = require(script.Parent.Parent.Theme)

local DEFAULT_REVEAL = 0.4
local FADE_SECONDS = 3
local FLICKER_SECONDS = 10 -- before WeatherEndsAt
local FLICKER_STEP = 0.25
local FLICKER_DIM = 0.4 -- extra transparency on the dim half of a flicker
local GLOW_NAME = "FogGlow"
local GLOW_COLOR = Color3.fromRGB(150, 190, 255)
local PALE = Color3.fromRGB(190, 215, 255)

local bridges: { [Instance]: boolean } = {}
local fogOn = false
local token = 0 -- changes with every weather change, so an old loop stops

local function eachPart(instance: Instance, fn: (BasePart) -> ())
	if instance:IsA("BasePart") then
		fn(instance)
		return
	end
	for _, child in instance:GetDescendants() do
		if child:IsA("BasePart") then
			fn(child)
		end
	end
end

local function reveal(bridge: Instance): number
	local value = bridge:GetAttribute("RevealTransparency")
	return if type(value) == "number" then math.clamp(value, 0, 1) else DEFAULT_REVEAL
end

-- A faint cold glow so the bridge reads as ghostly; added once per part.
local function addGlow(part: BasePart)
	if part:FindFirstChild(GLOW_NAME) then
		return
	end
	local glow = Instance.new("SurfaceLight")
	glow.Name = GLOW_NAME
	glow.Face = Enum.NormalId.Top
	glow.Color = GLOW_COLOR
	glow.Brightness = 0.8
	glow.Range = 10
	glow.Parent = part
end

local function removeGlow(part: BasePart)
	local glow = part:FindFirstChild(GLOW_NAME)
	if glow then
		glow:Destroy()
	end
end

-- Moves every bridge part to `transparency`; `seconds` 0 sets it at once.
local function fadeTo(bridge: Instance, transparency: number, seconds: number)
	eachPart(bridge, function(part)
		if seconds <= 0 then
			part.Transparency = transparency
		else
			TweenService:Create(part, TweenInfo.new(seconds), { Transparency = transparency }):Play()
		end
	end)
end

local function setFog(bridge: Instance, on: boolean, seconds: number)
	if on then
		eachPart(bridge, addGlow)
		fadeTo(bridge, reveal(bridge), seconds)
	else
		fadeTo(bridge, 1, seconds)
	end
end

local function flicker(mine: number)
	local dim = false
	while token == mine and fogOn do
		local left = (workspace:GetAttribute("WeatherEndsAt") :: number? or 0) - workspace:GetServerTimeNow()
		if left <= 0 then
			return
		end
		if left > FLICKER_SECONDS then
			if dim then -- the fog was forced again during the flicker
				dim = false
				for bridge in bridges do
					fadeTo(bridge, reveal(bridge), 0)
				end
			end
			task.wait(math.min(left - FLICKER_SECONDS, 1))
		else
			dim = not dim
			for bridge in bridges do
				fadeTo(bridge, math.min(1, reveal(bridge) + if dim then FLICKER_DIM else 0), 0)
			end
			task.wait(FLICKER_STEP)
		end
	end
end

local function register(bridge: Instance)
	bridges[bridge] = true
	-- A bridge that appears while fog is on, or a player joining mid-fog, shows at once.
	setFog(bridge, fogOn, 0)
end

local function onWeather(first: boolean)
	local now = workspace:GetAttribute("Weather") == "Fog"
	if now == fogOn and not first then
		return
	end
	fogOn = now
	token += 1
	local mine = token
	local seconds = if first then 0 else FADE_SECONDS
	for bridge in bridges do
		setFog(bridge, now, seconds)
	end
	if now then
		task.defer(flicker, mine) -- WeatherEndsAt is written just after Weather
	else
		task.delay(seconds, function()
			if token == mine then
				for bridge in bridges do
					eachPart(bridge, removeGlow)
				end
			end
		end)
	end
end

local FogPaths = {}

function FogPaths.start()
	Net.onClient("FogPaths.Blessed", function(ok: boolean, message: string)
		if type(message) ~= "string" then
			return
		end
		if ok then
			Banners.toast("The veil candle burns", message, PALE)
			Sounds.play("ShardTake")
		else
			Banners.toast(message, nil, Theme.MUTED)
		end
	end)
	onWeather(true)
	for _, bridge in CollectionService:GetTagged("FogBridge") do
		register(bridge)
	end
	CollectionService:GetInstanceAddedSignal("FogBridge"):Connect(register)
	CollectionService:GetInstanceRemovedSignal("FogBridge"):Connect(function(bridge)
		bridges[bridge] = nil
	end)
	workspace:GetAttributeChangedSignal("Weather"):Connect(function()
		onWeather(false)
	end)
end

return FogPaths
