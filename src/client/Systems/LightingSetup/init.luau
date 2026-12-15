--!strict
-- Rare shooting-star weather: on Starfall.Fall a few thin neon streaks cross the sky. The existing Ambience system
-- already drives the golden-hour lighting; this adds only the extra streak burst, and does not touch the clock.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)

local STREAKS = 5
local LIFE = 1.4 -- seconds a streak lives
local SKY_HEIGHT = 900 -- studs above the camera the streaks start at

local LightingSetup = {}

local function streak()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local from = camera.CFrame.Position
		+ Vector3.new(math.random(-900, 900), SKY_HEIGHT + math.random(0, 300), math.random(-900, 900))
	local to = from + Vector3.new(math.random(-500, 500), -(350 + math.random(0, 200)), math.random(-500, 500))
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 236, 190)
	part.Size = Vector3.new(1.4, 1.4, 90)
	part.CFrame = CFrame.lookAt(from, to)
	part.Transparency = 0.1
	part.Parent = workspace
	TweenService:Create(part, TweenInfo.new(LIFE, Enum.EasingStyle.Quad), {
		CFrame = CFrame.lookAt(to, to + (to - from)),
		Transparency = 1,
	}):Play()
	Debris:AddItem(part, LIFE + 0.2)
end

function LightingSetup.start()
	Net.onClient("Starfall.Fall", function()
		for i = 1, STREAKS do
			task.delay((i - 1) * 0.35 + math.random() * 0.2, streak)
		end
	end)
end

return LightingSetup
