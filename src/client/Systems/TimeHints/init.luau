--!strict
-- Time hints: when the world clock crosses into night or day, the Chronicler says so, and near the night boss's lair a
-- distant howl sounds at nightfall. Reads only the CycleStart attribute and server time; nothing is sent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bosses = require(ReplicatedStorage.Shared.Bosses)
local OpenWorld = require(ReplicatedStorage.Shared.OpenWorld)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)
local WorldLayout = require(ReplicatedStorage.Shared.WorldLayout)
local Sounds = require(script.Parent.Parent.Sounds)
local Chronicler = require(script.Parent.Chronicler)

local CHECK_EVERY = 1 -- seconds

local TimeHints = {}

local function readNight(): boolean?
	local start = workspace:GetAttribute("CycleStart")
	if type(start) ~= "number" then
		return nil
	end
	local _, night = WorldClock.phaseAt(workspace:GetServerTimeNow() - start)
	return night
end

-- True when the local character is within the howl range of a night-only boss's home.
local function nearLair(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return false
	end
	for _, boss in WorldLayout.MINIBOSSES do
		local spec = Bosses.MINI[boss.id]
		if spec and spec.nightOnly then
			local flat = Vector2.new(root.Position.X, root.Position.Z)
			if (flat - boss.home).Magnitude <= OpenWorld.NOTICES.stirRange then
				return true
			end
		end
	end
	return false
end

function TimeHints.start()
	task.spawn(function()
		local last: boolean? = nil
		while true do
			local night = readNight()
			if night ~= nil then
				if last ~= nil and night ~= last then -- never on the first read after join
					if night then
						Chronicler.say(OpenWorld.NOTICES.night)
						if nearLair() then
							Sounds.play("DistantHowl")
						end
					else
						Chronicler.say(OpenWorld.NOTICES.dawn)
					end
				end
				last = night
			end
			task.wait(CHECK_EVERY)
		end
	end)
end

return TimeHints
