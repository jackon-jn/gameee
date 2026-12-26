--!strict
-- Picks the visual quality tier (Ultra, Balanced, Performance) from the saved graphics level, then steps it down or up
-- by the measured frame time. Publishes it as the LocalPlayer attribute `QualityTier` (Ambience and Rays read it) and
-- owns the depth-of-field effect, which is on only for Ultra. Also sets this client's grass and water and runs FarCull.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local FarCull = require(script.FarCull)

local WARMUP = 10 -- seconds after join before frame times count (loading spikes are not the machine's speed)

local Quality = {}

local manual = false -- true after the player picks a tier by hand: the frame-time stepping stops
local cycleHook: (() -> string)? = nil
local chosen = "Auto"

local function startingIndex(): number
	local ok, level = pcall(function()
		return UserSettings().GameSettings.SavedQualityLevel.Value
	end)
	-- Automatic is 0; Roblox levels run 1..10
	if not ok or level == 0 or level >= 8 then
		-- a phone or tablet starts in the middle and climbs if its frame times allow
		return if UserInputService.PreferredInput == Enum.PreferredInput.Touch then 2 else 1
	end
	return if level >= 4 then 2 else 3
end

-- Steps the tier for the settings button; returns the new setting's name ("Auto" or a tier).
function Quality.cycle(): string
	return if cycleHook then cycleHook() else "Auto"
end

-- The tier the player chose, or "Auto".
function Quality.tier(): string
	return chosen
end

-- The setting this session restored from: the panel saves to the same one, whatever input is in hand later.
local saveKey = "QualityPc"

function Quality.savedKey(): string
	return saveKey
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
	local terrain = workspace.Terrain
	local wave, reflect = terrain.WaterWaveSize, terrain.WaterReflectance -- the place's own water
	-- A game script may not write Terrain.Decoration, but it may move a material slot off Grass: LeafyGrass in the same
	-- colour has no blades, and steps, surfing and the breeze already read it as grass.
	local grassSlots: { [number]: boolean } = {} -- the slots the place built on Grass
	local function setBlades(on: boolean)
		local want = if on then Enum.Material.Grass else Enum.Material.LeafyGrass
		for slot = 2, 63 do
			local base, variant, color = (terrain :: any):GetMaterialSlot(slot)
			if base == Enum.Material.Grass and variant == "" then
				grassSlots[slot] = true
			end
			if grassSlots[slot] and base ~= want then
				(terrain :: any):SetMaterialSlot(slot, want, "", color)
			end
		end
	end
	local function apply()
		local tier = VisualDirection.TIERS[player:GetAttribute("QualityTier") :: string]
		if not tier then
			return
		end
		dof.Enabled = tier.dof
		terrain.WaterWaveSize = if tier.flatWater then 0 else wave
		terrain.WaterReflectance = if tier.flatWater then reflect / 2 else reflect
		local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		FarCull.set(tier.cull, VisualDirection.treeCull(tier, touch))
		setBlades(VisualDirection.blades(tier, touch))
	end
	FarCull.start()
	-- from the attribute, so tools/perf/measure.luau can force a tier by setting it
	player:GetAttributeChangedSignal("QualityTier"):Connect(apply)
	local function pick()
		player:SetAttribute("QualityTier", VisualDirection.TIER_ORDER[index])
	end
	pick()
	-- The choice saved for this kind of device (server Settings): 1, 2, 3 = the tier in TIER_ORDER, 0 or missing = Auto.
	-- It arrives after the data loads; once the player has pressed the button, their press wins.
	local pressed = false
	saveKey = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "QualityPhone" else "QualityPc"
	local key = "Setting_" .. saveKey
	local function restore()
		local saved = player:GetAttribute(key)
		local name = if type(saved) == "number" then VisualDirection.TIER_ORDER[saved] else nil
		if name and not pressed then
			index, manual = saved :: number, true
			chosen = VisualDirection.TIER_NAMES[name]
			pick()
		end
	end
	player:GetAttributeChangedSignal(key):Connect(restore)
	restore()
	cycleHook = function(): string
		pressed = true
		-- Auto -> Ultra -> Balanced -> Performance -> Auto
		if not manual then
			manual, index = true, 1
		elseif index < #VisualDirection.TIER_ORDER then
			index += 1
		else
			manual = false
		end
		pick()
		chosen = if manual then VisualDirection.TIER_NAMES[VisualDirection.TIER_ORDER[index]] else "Auto"
		return chosen
	end

	local elapsed, sum, count = 0, 0, 0
	local slow, fast = 0, 0 -- consecutive whole seconds the mean frame time was over / under its limit
	local dropped: { [number]: boolean } = {} -- tiers this machine could not hold; never climbed back to (no ping-pong)
	RunService.RenderStepped:Connect(function(dt: number)
		elapsed += dt
		if elapsed < WARMUP or manual then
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
			pick()
		elseif fast >= VisualDirection.STEP_UP_SECONDS and index > 1 and not dropped[index - 1] then
			index -= 1
			slow, fast = 0, 0
			pick()
		end
	end)
end

return Quality
