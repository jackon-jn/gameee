--!strict
-- Picks the visual quality tier (Ultra, Balanced, Performance) from the saved graphics level, then steps it down or up
-- by the measured frame time. Publishes it as the LocalPlayer attribute `QualityTier` (Ambience and Rays read it) and
-- owns the depth-of-field effect, which is on only for Ultra.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)

local WARMUP = 10 -- seconds after join before frame times count (loading spikes are not the machine's speed)

local Quality = {}

local function startingIndex(): number
	local ok, level = pcall(function()
		return UserSettings().GameSettings.SavedQualityLevel.Value
	end)
	-- Automatic is 0; Roblox levels run 1..10
	if not ok or level == 0 or level >= 8 then
		return 1
	end
	return if level >= 4 then 2 else 3
end

function Quality.start()
	local player = Players.LocalPlayer
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "QualityDof"
	dof.FarIntensity = 0.08
	dof.FocusDistance = 120
	dof.InFocusRadius = 90
	dof.NearIntensity = 0
	dof.Parent = Lighting

	local index = startingIndex()
	local function apply()
		local name = VisualDirection.TIER_ORDER[index]
		player:SetAttribute("QualityTier", name)
		dof.Enabled = VisualDirection.TIERS[name].dof
	end
	apply()

	local elapsed, sum, count = 0, 0, 0
	local slow, fast = 0, 0 -- consecutive whole seconds the mean frame time was over / under its limit
	local dropped: { [number]: boolean } = {} -- tiers this machine could not hold; never climbed back to (no ping-pong)
	RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		if elapsed < WARMUP then
			return
		end
		sum += dt
		count += 1
		if sum < 1 then
			return
		end
		local mean = sum / count
		sum, count = 0, 0
		slow = if mean > VisualDirection.STEP_DOWN_FRAME then slow + 1 else 0
		fast = if mean < VisualDirection.STEP_UP_FRAME then fast + 1 else 0
		if slow >= VisualDirection.STEP_DOWN_SECONDS and index < #VisualDirection.TIER_ORDER then
			dropped[index] = true
			index += 1
			slow, fast = 0, 0
			apply()
		elseif fast >= VisualDirection.STEP_UP_SECONDS and index > 1 and not dropped[index - 1] then
			index -= 1
			slow, fast = 0, 0
			apply()
		end
	end)
end

return Quality
