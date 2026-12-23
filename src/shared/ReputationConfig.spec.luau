--!strict
-- Headless spec for score, bounty and fines (`lune run test`).
local ReputationConfig = require(script.Parent.ReputationConfig)

return function()
	local score, bounty = ReputationConfig.afterHit(0, 0)
	assert(ReputationConfig.standing(score, bounty) == "Neutral", "one blow is a warning, not a chase")
	score, bounty = ReputationConfig.afterHit(score, bounty)
	assert(ReputationConfig.standing(score, bounty) == "Wanted", "the second blow is")
	for _ = 1, 100 do
		score, bounty = ReputationConfig.afterHit(score, bounty)
	end
	assert(score == ReputationConfig.MIN and bounty == ReputationConfig.MAX_BOUNTY, "both stop at their limits")
	assert(ReputationConfig.standing(score, 0) == "Shady", "paying up clears the bounty, not the name")
	assert(ReputationConfig.standing(ReputationConfig.MAX, ReputationConfig.WANTED_AT) == "Wanted", "heroes too")

	local rescues, name = 0, 0
	while ReputationConfig.standing(name, 0) ~= "Hero" do
		name = ReputationConfig.afterRescue(name)
		rescues += 1
	end
	assert(rescues >= 5 and rescues <= 20, `a hero after {rescues} rescues`)
	assert(ReputationConfig.afterRescue(ReputationConfig.MAX) == ReputationConfig.MAX, "score cap")
	assert(ReputationConfig.RESCUE_GOLD * 3600 / ReputationConfig.RESCUE_COOLDOWN <= 1000, "rescues pay modestly")

	assert(ReputationConfig.fine(75, 1000) == 75 and ReputationConfig.fine(75, 20.9) == 20, "fine")
	assert(ReputationConfig.fine(75, 0) == 0 and ReputationConfig.fine(75, -5) == 0, "never below nothing")
	assert(ReputationConfig.clean("x", 0, 10) == 0 and ReputationConfig.clean(0 / 0, 0, 10) == 0, "bad saves")
	assert(ReputationConfig.clean(99.5, 0, 10) == 10, "clamped")
end
