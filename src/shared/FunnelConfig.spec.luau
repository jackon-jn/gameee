--!strict
-- Headless spec for FunnelConfig (`lune run test`).
local FunnelConfig = require(script.Parent.FunnelConfig)
local StoryQuest = require(script.Parent.StoryQuest)

return function()
	local ids: { [string]: boolean } = {}
	for _, step in FunnelConfig.STEPS do
		assert(not ids[step.id] and #step.name > 0, "unique ids, named steps")
		ids[step.id] = true
	end
	assert(FunnelConfig.STEPS[1].id == "Joined", "first step is the join")
	for n = 2, #StoryQuest.STEPS do
		assert(ids[StoryQuest.STEPS[n].id], `story step {n} is in the funnel`)
	end
	assert(ids.IntroDone, "the end of the intro is a step")
	assert(#FunnelConfig.STEPS == #StoryQuest.STEPS + 2, "join, intro, and one per story step (bloodline shared)")
end
