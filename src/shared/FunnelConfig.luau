--!strict
-- Onboarding funnel steps (AnalyticsService:LogOnboardingFunnelStepEvent), in order. Step 3 "IntroDone" is skipped:
-- only the client knows the intro finished. Story steps follow StoryQuest.STEPS 2..4; step 1 shares the bloodline roll.
local FunnelConfig = {}

FunnelConfig.STEPS = {
	{ id = "Joined", name = "Joined" },
	{ id = "Bloodline", name = "BloodlineRolled" },
	{ id = "WindSlash", name = "WindSlashLearned" },
	{ id = "Dummies", name = "DummiesHit" },
	{ id = "Mount", name = "MountClaimed" }, -- last: the chapter 1 reward
} :: { { id: string, name: string } }

local sent: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- Server only. Logs step `id` once per player per session; analytics never breaks the caller.
function FunnelConfig.log(player: Player, id: string)
	if sent[player] and sent[player][id] then
		return
	end
	for index, step in FunnelConfig.STEPS do
		if step.id == id then
			sent[player] = sent[player] or {}
			sent[player][id] = true
			local ok, err = pcall(function()
				game:GetService("AnalyticsService"):LogOnboardingFunnelStepEvent(player, index, step.name)
			end)
			if not ok then
				warn(`[Funnel] {step.name}: {err}`)
			end
			return
		end
	end
end

return FunnelConfig
