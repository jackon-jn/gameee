--!strict
-- Logs the onboarding funnel (steps in src/shared/FunnelConfig.luau) through AnalyticsService, once per player per step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FunnelConfig = require(ReplicatedStorage.Shared.FunnelConfig)

local Funnel = {}

local sent: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any

-- Logs step `id` once per player per session; analytics never breaks the caller.
function Funnel.log(player: Player, id: string)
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

return Funnel
