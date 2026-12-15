--!strict
-- Lava (client): hops the local character up when the server says its feet are in lava (Lava.Bounce). The burn
-- itself is the server's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Lava = {}

function Lava.start()
	Net.onClient("Lava.Bounce", function(speed: unknown)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if type(speed) == "number" and root and root:IsA("BasePart") then
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(v.X, speed, v.Z)
		end
	end)
end

return Lava
