--!strict
-- Wind sway: MeshParts tagged WindSway within RANGE of the camera lean gently around their bottom centre, 30 times a
-- second, moved in one BulkMoveTo. The resting pose is stored when a part is first seen and restored when it is out of
-- range or over budget; parts that stream in or out are handled by the tag signals. The quality tier sets how many near
-- parts sway per step (the first ones in set order); lean and speed follow workspace.GlobalWind, which Ambience raises
-- in rain and storms.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TaggedSet = require(script.Parent.Parent.TaggedSet)
local VisualDirection = require(ReplicatedStorage.Shared.VisualDirection)
local WeatherConfig = require(ReplicatedStorage.Shared.WeatherConfig)

local RANGE = 180 -- studs from the camera
local STEP = 1 / 30
local AMPLITUDE = math.rad(2.2) -- peak lean
local SPEED = 1.1 -- radians per second of the main sway

local WindSway = {}

local rest: { [BasePart]: CFrame } = {}
local swaying: { [BasePart]: boolean } = {}

local function pose(part: BasePart, base: CFrame, t: number, gust: number): CFrame
	local p = base.Position
	local phase = (p.X + p.Z) * 0.05
	local lean = AMPLITUDE * gust * (0.5 + 0.5 * math.clamp(part.Size.Y / 20, 0, 1)) -- tall things lean more
	local ax = math.sin(t * SPEED + phase) * lean
	local az = math.sin(t * SPEED * 0.73 + phase * 1.3 + 1.7) * lean
	local h = part.Size.Y / 2
	return base * CFrame.new(0, -h, 0) * CFrame.Angles(ax, 0, az) * CFrame.new(0, h, 0)
end

function WindSway.start()
	local set = TaggedSet.watch("WindSway", function(part)
		rest[part] = part.CFrame
	end, function(part)
		rest[part] = nil
		swaying[part] = nil
	end)
	local acc = 0
	local t = 0 -- runs faster in wind; accumulated, so a gust never makes the pose jump
	local calm = VisualDirection.WIND.Magnitude
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		local elapsed = acc
		acc = 0
		local camera = workspace.CurrentCamera
		if not camera or #set.parts == 0 then
			return
		end
		local origin = camera.CFrame.Position
		local gust, speed = WeatherConfig.sway(workspace.GlobalWind.Magnitude / calm)
		t += elapsed * speed
		local tier = VisualDirection.TIERS[Players.LocalPlayer:GetAttribute("QualityTier") :: string]
			or VisualDirection.TIERS.Ultra
		local parts: { BasePart } = {}
		local frames: { CFrame } = {}
		local swayed = 0
		-- Distance checks are cheap, moves are not: scan every part, move at most the tier's share of near ones per step.
		for _, part in set.parts do
			local base = rest[part]
			if base and part.Anchored then
				if swayed < tier.sway and (base.Position - origin).Magnitude <= RANGE then
					swayed += 1
					swaying[part] = true
					table.insert(parts, part)
					table.insert(frames, pose(part, base, t, gust))
				elseif swaying[part] then -- out of range, or near but past the budget: back to rest
					swaying[part] = nil
					table.insert(parts, part)
					table.insert(frames, base)
				end
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return WindSway
