--!strict
-- Onboarding funnel steps (AnalyticsService:LogOnboardingFunnelStepEvent), in order: the join, then one step per
-- StoryQuest step (the first shares the bloodline roll). The intro's end is client-only, so it is not a step.
-- The server system Funnel logs them.
local FunnelConfig = {}

FunnelConfig.STEPS = {
	{ id = "Joined", name = "Joined" },
	{ id = "Bloodline", name = "BloodlineRolled" },
	{ id = "IntroDone", name = "IntroFinished" }, -- title screen and cinematic over (client says so)
	{ id = "WindSlash", name = "WindSlashLearned" },
	{ id = "Dummies", name = "DummiesHit" },
	{ id = "Mount", name = "MountClaimed" }, -- the chapter 1 reward
	{ id = "Wood", name = "TimberGathered" },
	{ id = "Ore", name = "IronOreGathered" },
	{ id = "Tool", name = "IronToolForged" },
} :: { { id: string, name: string } }

return FunnelConfig
