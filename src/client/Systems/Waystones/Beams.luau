--!strict
-- Light beams over every waystone the player has not found yet: tall and visible from far away, fading out as the
-- player walks up to the stone, gone once it is unlocked (the server's WaystonesUnlocked attribute lists the found ones).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GlowConfig = require(ReplicatedStorage.Shared.GlowConfig)

local BEAM_HEIGHT = { Overworld = 700, Underground = 140 }
local BEAM_WIDTH = GlowConfig.WAYSTONE_BEAM.width
local BEAM_COLOR = GlowConfig.WAYSTONE_BEAM.color
local FAR_TRANSPARENCY = GlowConfig.WAYSTONE_BEAM.farTransparency -- seen from far away
local FADE_FROM = 400 -- studs: the beam starts to fade here
local FADE_TO = 60 -- studs: fully gone
local STEP = 0.2 -- seconds between updates

local player = Players.LocalPlayer
local beams: { [BasePart]: Part } = {}

local Beams = {}

local function unlockedSet(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	local list = player:GetAttribute("WaystonesUnlocked")
	if type(list) == "string" then
		for id in string.gmatch(list, "[^,]+") do
			set[id] = true
		end
	end
	return set
end

local function refresh()
	local found = unlockedSet()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	for _, stone in CollectionService:GetTagged("Waystone") do
		if stone:IsA("BasePart") and stone:GetAttribute("Hub") ~= true then
			local id = stone:GetAttribute("WaystoneId")
			local beam = beams[stone]
			if found[id :: string] then
				if beam then
					beam:Destroy()
					beams[stone] = nil
				end
			else
				if not beam then
					local layer = stone:GetAttribute("Layer")
					local height = BEAM_HEIGHT[if type(layer) == "string" then layer else "Overworld"]
						or BEAM_HEIGHT.Overworld
					local fresh = Instance.new("Part")
					fresh.Name = "WaystoneBeam"
					fresh.Anchored = true
					fresh.CanCollide = false
					fresh.CanQuery = false
					fresh.CanTouch = false
					fresh.CastShadow = false
					fresh.Material = Enum.Material.Neon
					fresh.Color = BEAM_COLOR
					fresh.Size = Vector3.new(BEAM_WIDTH, height, BEAM_WIDTH)
					fresh.CFrame = CFrame.new(stone.Position + Vector3.new(0, height / 2, 0))
					fresh.Parent = workspace
					beam = fresh
					beams[stone] = beam
				end
				local distance = (stone.Position - camera.CFrame.Position).Magnitude
				local near = math.clamp((distance - FADE_TO) / (FADE_FROM - FADE_TO), 0, 1)
				beam.Transparency = 1 - (1 - FAR_TRANSPARENCY) * near
			end
		end
	end
	for stone, beam in beams do
		if stone.Parent == nil then
			beam:Destroy()
			beams[stone] = nil
		end
	end
end

function Beams.start()
	task.spawn(function()
		while true do
			refresh()
			task.wait(STEP)
		end
	end)
end

return Beams
