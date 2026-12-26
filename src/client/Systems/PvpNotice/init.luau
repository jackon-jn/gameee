--!strict
-- Tells the local player when they step off the arrival pads and the first-arrival hill, where players can hurt each
-- other, and back onto them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pvp = require(ReplicatedStorage.Shared.Pvp)
local Banners = require(script.Parent.Banners)
local Theme = require(script.Parent.Parent.Theme)

local CHECK_GAP = 0.25 -- seconds between checks

local PvpNotice = {}

function PvpNotice.start()
	local was: boolean? = nil -- nil without a character, so that appearing somewhere says nothing
	while true do
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local safe: boolean? = nil
		if root and root:IsA("BasePart") then
			safe = Pvp.safe(root.Position)
			if was ~= nil and safe ~= was then
				if safe then
					Banners.toast("Safe ground", "No player can hurt you here", Theme.MUTED)
				else
					Banners.toast(
						"Player fights are on",
						"Other players can attack you, and you them",
						Theme.GOLD,
						nil,
						nil,
						"Safe ground"
					)
				end
			end
		end
		was = safe
		task.wait(CHECK_GAP)
	end
end

return PvpNotice
