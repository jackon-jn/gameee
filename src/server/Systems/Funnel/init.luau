--!strict
-- Logs the onboarding funnel (steps in src/shared/FunnelConfig.luau) through AnalyticsService, once per player per step.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FunnelConfig = require(ReplicatedStorage.Shared.FunnelConfig)
local Net = require(ReplicatedStorage.Shared.Net)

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

function Funnel.start()
	-- The client says when its title screen and cinematic are over; a step is logged once, so a lie gains nothing. Only
	-- after a bloodline is rolled (the title screen's Begin needs one). The IntroDone attribute is the server's copy,
	-- for Referral; the client sets its own the same way.
	Net.on("Funnel.IntroDone", {
		check = function(player, ...)
			local bloodline = player:GetAttribute("Bloodline")
			return select("#", ...) == 0 and type(bloodline) == "string" and bloodline ~= ""
		end,
		perSecond = 1,
	}, function(player)
		player:SetAttribute("IntroDone", true)
		Funnel.log(player, "IntroDone")
	end)
end

return Funnel
