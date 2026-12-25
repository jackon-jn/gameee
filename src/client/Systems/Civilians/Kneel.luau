--!strict
-- A player the Watch has taken down kneels on every screen while the server says so (player attribute `Kneeling`).
-- Writes Motor6D.Transform after the Animator, as R6Pose does; the server does the holding, this only draws it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- One knee down, head bowed, hands behind. R6 hips and shoulders swing about their Z; RootJoint's Z is up.
local POSE: { [string]: CFrame } = {
	RootJoint = CFrame.new(0, 0, -1) * CFrame.Angles(0.15, 0, 0),
	Neck = CFrame.Angles(0.45, 0, 0),
	["Right Hip"] = CFrame.Angles(0, 0, 1.5),
	["Left Hip"] = CFrame.Angles(0, 0, 0.2),
	["Right Shoulder"] = CFrame.Angles(0, 0, -0.6),
	["Left Shoulder"] = CFrame.Angles(0, 0, 0.6),
}

local function pose()
	for _, player in Players:GetPlayers() do
		local character = if player:GetAttribute("Kneeling") then player.Character else nil
		if character then
			for _, joint in character:GetDescendants() do
				if joint:IsA("Motor6D") and POSE[joint.Name] then
					joint.Transform = POSE[joint.Name]
				end
			end
		end
	end
end

local Kneel = {}

function Kneel.start()
	RunService.PreSimulation:Connect(function()
		task.defer(pose) -- after every other writer of this frame's joints
	end)
end

return Kneel
