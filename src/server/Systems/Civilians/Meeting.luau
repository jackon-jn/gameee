--!strict
-- The thing at each village's meeting spot (docs/MVP-SPEC.md "Village people"): built from shared/MeetingThings,
-- another one each morning. Its T prompt carries the line; the client only shows it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Body = require(script.Parent.Body)
local Config = require(ReplicatedStorage.Shared.CivilianConfig)
local MeetingThings = require(ReplicatedStorage.Shared.MeetingThings)
local Villages = require(ReplicatedStorage.Shared.Villages)
local WorldClock = require(ReplicatedStorage.Shared.WorldClock)

local Meeting = {}

local function build(thing: MeetingThings.Thing, at: Vector3): Model
	local model = Instance.new("Model")
	model.Name = thing.name
	local base = CFrame.new(at)
	for i, piece in thing.pieces do
		local part = Instance.new("Part")
		part.Shape = (Enum.PartType :: any)[piece.shape or "Block"]
		part.Size = piece.size
		part.CFrame = base * piece.at
		part.Color = piece.color
		part.Material = (Enum.Material :: any)[piece.material]
		part.Anchored = true
		part.CastShadow = i == 1
		part.Parent = model
		model.PrimaryPart = model.PrimaryPart or part
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.ActionText = "Look"
	prompt.ObjectText = thing.name
	prompt.MaxActivationDistance = Config.TALK_RANGE
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Line", thing.line)
	prompt.Parent = model.PrimaryPart
	return model
end

function Meeting.start(folder: Folder)
	local spots: { [string]: Vector3 } = {}
	for id, village in Villages do
		local at = Body.land(village.meeting)
		if at then
			spots[id] = at
		else
			warn(`Civilians: no ground at the meeting spot of {id}`)
		end
	end
	task.spawn(function()
		local standing: { Model } = {}
		while true do
			-- the day turns over at this server's dawn; counting from 1970 keeps two servers from agreeing on day one
			local start = tonumber(workspace:GetAttribute("CycleStart")) or 0
			local elapsed = workspace:GetServerTimeNow() - start
			for _, model in standing do
				model:Destroy()
			end
			table.clear(standing)
			for id, at in spots do
				local things = MeetingThings.BY_VILLAGE[id]
				local model = build(things[MeetingThings.index(start + elapsed, #things)], at)
				model.Parent = folder
				table.insert(standing, model)
			end
			task.wait(WorldClock.CYCLE - elapsed % WorldClock.CYCLE + 1)
		end
	end)
end

return Meeting
