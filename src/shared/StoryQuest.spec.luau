--!strict
-- Headless spec for StoryQuest data (`lune run test`).
local StoryQuest = require(script.Parent.StoryQuest)

return function()
	assert(#StoryQuest.STEPS == 4 and StoryQuest.DONE == 5, "four steps")
	local total = 0
	for _, step in StoryQuest.STEPS do
		assert(step.title ~= "" and step.hint ~= "", "step text")
		assert(step.gold > 0 and step.gold % 1 == 0, "whole gold reward")
		total += step.gold
	end
	assert(total <= 500, "the intro pays a small sum")
	assert(StoryQuest.clamp(nil) == 1 and StoryQuest.clamp(0) == 1 and StoryQuest.clamp(99) == 5, "clamped")
	assert(StoryQuest.clamp(0 / 0) == 1 and StoryQuest.clamp(2.7) == 2, "NaN and fractions")
end
