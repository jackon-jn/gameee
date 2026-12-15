--!strict
-- Camera shake for the Stone Golem's stomp: on RoamingBoss.Stomp the camera jolts for a moment, scaled by distance
-- (Bosses.shakeScale, nothing beyond shakeRange). The server owns the stomp; this is only feel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local Net = require(ReplicatedStorage.Shared.Net)

local DURATION = 0.9 -- seconds
local MAX_SHAKE = 1.1 -- studs of camera offset at full strength
local STEP_NAME = "RoamingBossShake"

local shaking = false

local function shake(strength: number)
	if shaking then
		return
	end
	shaking = true
	local started = os.clock()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		local t = (os.clock() - started) / DURATION
		if t >= 1 then
			RunService:UnbindFromRenderStep(STEP_NAME)
			shaking = false
			return
		end
		local amount = MAX_SHAKE * strength * (1 - t)
		local camera = workspace.CurrentCamera
		if camera then
			local jitter = Vector3.new(math.noise(t * 40, 1) * amount, math.noise(t * 40, 2) * amount, 0)
			camera.CFrame = camera.CFrame * CFrame.new(jitter)
		end
	end)
end

local RoamingBoss = {}

function RoamingBoss.start()
	Net.onClient("RoamingBoss.Stomp", function(center, _radius)
		local root = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if typeof(center) ~= "Vector3" or not (root and root:IsA("BasePart")) then
			return
		end
		local strength = Bosses.shakeScale((root.Position - center).Magnitude, Bosses.GOLEM.shakeRange)
		if strength > 0 then
			shake(strength)
		end
	end)
end

return RoamingBoss
