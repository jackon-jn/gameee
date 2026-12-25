--!strict
-- Headless spec for StoryQuest data (`lune run test`).
local HubLayout = require(script.Parent.HubLayout)
local Items = require(script.Parent.Items)
local StoryQuest = require(script.Parent.StoryQuest)

return function()
	assert(StoryQuest.DONE == #StoryQuest.STEPS + 1, "DONE is the step after the last")
	-- A save holds the place in the list, so a step never moves.
	for i, id in { "Bloodline", "WindSlash", "Dummies", "Mount", "Wood", "Ore", "Tool" } do
		assert(StoryQuest.STEPS[i].id == id, `step {i} is {id}`)
	end
	assert(#HubLayout.STORY == #StoryQuest.STEPS, "the light has a place for every step")
	local total = 0
	for _, step in StoryQuest.STEPS do
		assert(step.title ~= "" and step.hint ~= "", "step text")
		assert(step.gold > 0 and step.gold % 1 == 0, "whole gold reward")
		if step.item then
			assert(Items[step.item] and step.goal and step.goal > 0, "a real item and how many of it")
		end
		total += step.gold
	end
	assert(total <= 500, "the intro pays a small sum")
	assert(
		StoryQuest.clamp(nil) == 1 and StoryQuest.clamp(0) == 1 and StoryQuest.clamp(99) == StoryQuest.DONE,
		"clamped"
	)
	assert(StoryQuest.clamp(0 / 0) == 1 and StoryQuest.clamp(2.7) == 2, "NaN and fractions")
end
